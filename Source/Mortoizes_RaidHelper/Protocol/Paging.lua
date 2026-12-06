local R=MortoizesRaidHelper
local smallSend=R.Send
local private={DRAFT_PROPOSAL=true,DRAFT_COMMIT=true,PUBLISH_PROPOSAL=true}
local allowed={OWN_REQUEST=true,PAGE=true,PUBLIC_PAGE=true,PUBLIC_REVOKE=true,DRAFT_PROPOSAL=true,DRAFT_COMMIT=true,PUBLISH_PROPOSAL=true,EVENT_COMMIT=true,EVENT_DELETE=true,EVENT_RESTORE=true,SIGNUP_COMMIT=true,CANCEL=true,POLICY=true,POLICY_SNAPSHOT=true}
local function sendPage(self,kind,data,channel,target,original,eventID)
 local before=#self.sendQueue;local ok,why=smallSend(self,kind,data,channel,target)
 if ok and private[original] then for i=before+1,#self.sendQueue do self.sendQueue[i].kind=original;self.sendQueue[i].eventID=eventID end end
 return ok,why
end
-- The 120 s wire assembly bound is per requested page. A 64 KiB logical object
-- needs several pages at 360 bytes/s; sending it as one assembly could never finish.
function R:Send(kind,data,channel,target)
 local body=self:Encode({version=self.protocolVersion,scope=self.scope,kind=kind,data=data},65536)
 if not body then return false,"CODEC_LIMIT" end
 if #body<=10000 then return smallSend(self,kind,data,channel,target) end
 if not allowed[kind] then return false,"PAGING_KIND" end
 local eventID=data.eventID or data.id or data.event and data.event.id;local e=eventID and self.data.events[eventID]
 if private[kind] and (channel~="WHISPER" or not e or not self:CanOrganize(e) or not self:CanOrganize(e,target)) then return false,"PRIVATE_ACL" end
 self.logicalExports=self.logicalExports or {};local count=0;for _ in pairs(self.logicalExports) do count=count+1 end;if count>=8 then return false,"QUEUE_LIMIT" end
 local id=self:NextID("t");local header={id=id,eventID=eventID,kind=kind,projection=data.projection,generation=data.generation,bytes=#body,pages=math.ceil(#body/10000),digest=self:SHA256(body)}
 self.logicalExports[id]={header=header,body=body,target=channel=="WHISPER" and self:NameKey(target) or nil,at=self:Now(),scope=self.scope,generation=data.generation}
 self:Later("logicalExport:"..id,120,function()R:ExpireLogicalExport(id)end)
 return sendPage(self,"TRANSFER",header,channel,target,kind,eventID)
end
function R:ExpireLogicalExport(id)
 local t=self.logicalExports and self.logicalExports[id];if not t then return end
 if self:Now()-t.at>=120 then self.logicalExports[id]=nil else self:Later("logicalExport:"..id,120,function()R:ExpireLogicalExport(id)end) end
end
function R:InstallPagingReceiver()
 if self.pagingInstalled then return end;self.pagingInstalled=true;local handle=self.HandleMessage
 self.HandleMessage=function(self,kind,d,channel,sender)
  if kind=="TRANSFER" then
   if not allowed[d.kind] or type(d.id)~="string" or #d.id>48 or type(d.bytes)~="number" or d.bytes<=10000 or d.bytes>65536 or d.pages~=math.ceil(d.bytes/10000) or type(d.digest)~="string" or #d.digest~=64 then return false end
   local e=d.eventID and self.data.events[d.eventID]
   if (d.kind=="POLICY" or d.kind=="POLICY_SNAPSHOT") and not self:Admin(sender) then return false end
   if private[d.kind] and (channel~="WHISPER" or not e or not self:CanOrganize(e) or not self:CanOrganize(e,sender)) then return false end
   if d.kind=="OWN_REQUEST" and (not e or not self:Coordinator(e)) then return false end
   self.logicalImports=self.logicalImports or {};local key=self:NameKey(sender)..":"..d.id;local total,from,reserved=0,0,0
   for _,v in pairs(self.logicalImports) do total=total+1;reserved=reserved+v.header.bytes;if v.sender==self:NameKey(sender) then from=from+1 end end
   if self.logicalImports[key] or total>=8 or from>=2 or reserved+d.bytes>393216 then return false end
   self.logicalImports[key]={header=self:Copy(d),sender=self:NameKey(sender),parts={},nextPage=1,at=self:Now(),scope=self.scope}
   if d.kind=="PAGE" and d.projection=="signups" and d.generation then local pageKey=d.eventID..":"..d.generation;self:Later("pages:"..pageKey,120,function()if R.signupPages then R.signupPages[pageKey]=nil end end) end
   self:Later("logicalImport:"..key,120,function()R.logicalImports[key]=nil end)
   return smallSend(self,"TARGETGET",{transfer=d.id,page=1},"WHISPER",sender)
  elseif kind=="TARGETGET" then
   local t=self.logicalExports and self.logicalExports[d.transfer]
   if channel~="WHISPER" or not t or t.scope~=self.scope or t.target and t.target~=self:NameKey(sender) or type(d.page)~="number" or d.page%1~=0 or d.page<1 or d.page>t.header.pages then return false end
   local e=t.header.eventID and self.data.events[t.header.eventID]
   if private[t.header.kind] and (not self:CanOrganize(e) or not self:CanOrganize(e,sender)) then return false end
   t.at=self:Now();if t.generation and self.signupSnapshots then local p=self.signupSnapshots[t.header.eventID..":"..t.generation];if p then p.at=self:Now() end end
   return sendPage(self,"TRANSFER_PAGE",{transfer=d.transfer,page=d.page,fragment=t.body:sub((d.page-1)*10000+1,d.page*10000)},"WHISPER",sender,t.header.kind,t.header.eventID)
  elseif kind=="TRANSFER_PAGE" then
   local key=self:NameKey(sender)..":"..tostring(d.transfer);local t=self.logicalImports and self.logicalImports[key]
   if channel~="WHISPER" or not t or t.scope~=self.scope or d.page~=t.nextPage or type(d.fragment)~="string" or #d.fragment>10000 or d.page<t.header.pages and #d.fragment~=10000 then return false end
   local e=t.header.eventID and self.data.events[t.header.eventID]
   if private[t.header.kind] and (not self:CanOrganize(e) or not self:CanOrganize(e,sender)) then self.logicalImports[key]=nil;return false end
   t.parts[d.page]=d.fragment;t.nextPage=d.page+1;t.at=self:Now();self:Later("logicalImport:"..key,120,function()R.logicalImports[key]=nil end)
   if t.header.kind=="PAGE" and t.header.projection=="signups" and t.header.generation then local pageKey=t.header.eventID..":"..t.header.generation;self:Later("pages:"..pageKey,120,function()if R.signupPages then R.signupPages[pageKey]=nil end end) end
   if d.page<t.header.pages then return smallSend(self,"TARGETGET",{transfer=d.transfer,page=d.page+1},"WHISPER",sender) end
   self.logicalImports[key]=nil;local body=table.concat(t.parts)
   if #body~=t.header.bytes or self:SHA256(body)~=t.header.digest then return false end
   local message=self:Decode(body);if not message or message.scope~=self.scope or message.version~=self.protocolVersion or message.kind~=t.header.kind then return false end
   return handle(self,message.kind,message.data,"WHISPER",sender)
  end
  return handle(self,kind,d,channel,sender)
 end
end
