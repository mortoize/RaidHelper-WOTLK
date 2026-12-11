local R=MortoizesRaidHelper
local smallSend=R.Send
local preparedSend,bindSend
local private={DRAFT_PROPOSAL=true,DRAFT_COMMIT=true,PUBLISH_PROPOSAL=true}
local allowed={OWN_REQUEST=true,OWN_ACK=true,OWN_REJECT=true,PAGE=true,PUBLIC_PAGE=true,PUBLIC_REVOKE=true,DRAFT_PROPOSAL=true,DRAFT_COMMIT=true,PUBLISH_PROPOSAL=true,EVENT_COMMIT=true,EVENT_DELETE=true,EVENT_RESTORE=true,SIGNUP_COMMIT=true,CANCEL=true,POLICY=true,POLICY_SNAPSHOT=true}
local function sendPage(self,kind,data,channel,target,original,eventID,notify,valid)
 local before=self:SendQueueTail();local ok,why=smallSend(self,kind,data,channel,target)
 if ok and private[original] then for i=before+1,self:SendQueueTail() do self.sendQueue[i].kind=original;self.sendQueue[i].eventID=eventID end end
 if ok and notify and bindSend then bindSend(self,before+1,self:SendQueueTail(),notify,valid) end
 return ok,why
end
-- The 120 s wire assembly bound is per requested page. A 64 KiB logical object
-- needs several pages at 360 bytes/s; sending it as one assembly could never finish.
local function send(self,kind,data,channel,target)
 local body=self:Encode({version=self.protocolVersion,scope=self.scope,kind=kind,data=data},65536)
 if not body then return false,"CODEC_LIMIT" end
 if #body<=10000 then
  if preparedSend then return preparedSend(self,kind,data,channel,target,body) end
  return smallSend(self,kind,data,channel,target)
 end
 if not allowed[kind] then return false,"PAGING_KIND" end
 local eventID=data.eventID or data.id or data.event and data.event.id;local e=eventID and self.data.events[eventID]
 if private[kind] and (channel~="WHISPER" or not e or not self:CanOrganize(e) or not self:CanOrganize(e,target)) then return false,"PRIVATE_ACL" end
 self.logicalExports=self.logicalExports or {};local count=0;for _ in pairs(self.logicalExports) do count=count+1 end;if count>=8 then return false,"QUEUE_LIMIT" end
 local id=self:NextID("t");local header={id=id,eventID=eventID,kind=kind,projection=data.projection,generation=data.generation,bytes=#body,pages=math.ceil(#body/10000),digest=self:SHA256(body)}
 local t={header=header,body=body,target=channel=="WHISPER" and self:NameKey(target) or nil,at=self:Now(),scope=self.scope,generation=data.generation,phase="queued"}
 self.logicalExports[id]=t
 local function valid()return self.logicalExports and self.logicalExports[id]==t and self.scope==t.scope end
 self:Later("logicalExport:"..id,120,function()R:ExpireLogicalExport(id,t)end);t.expiryJob=self.jobs["logicalExport:"..id]
 local ok,why=sendPage(self,"TRANSFER",header,channel,target,kind,eventID,function(phase,at)
  if not valid() then return end
  if phase=="cancel" then self:DropLogicalExport(id,t)
  else t.at=at;t.phase=phase=="complete" and "ready" or "sending" end
 end,valid)
 if not ok then self:DropLogicalExport(id,t) end
 return ok,why
end
R:_InstallPagingSender(function(original,prepared,binder)
 smallSend,preparedSend,bindSend=original,prepared,binder
 return send
end)
function R:DropLogicalExport(id,token)
 if not self.logicalExports or self.logicalExports[id]~=token then return end
 self.logicalExports[id]=nil
 local key="logicalExport:"..id;if self.jobs[key]==token.expiryJob then self.jobs[key]=nil end;token.expiryJob=nil
end
function R:ExpireLogicalExport(id,token)
 local t=self.logicalExports and self.logicalExports[id];if not t or token and token~=t then return end
 local remaining=120-(self:Now()-t.at)
 if remaining<=0 then self:DropLogicalExport(id,t)
 else self:Later("logicalExport:"..id,remaining,function()R:ExpireLogicalExport(id,t)end);t.expiryJob=self.jobs["logicalExport:"..id] end
end
function R:DropLogicalImport(key,token)
 if not self.logicalImports or self.logicalImports[key]~=token then return end
 self.logicalImports[key]=nil
 local job="logicalImport:"..key;if self.jobs[job]==token.expiryJob then self.jobs[job]=nil end;token.expiryJob=nil
end
function R:ExpireLogicalImport(key,token)
 local t=self.logicalImports and self.logicalImports[key];if not t or token and token~=t then return end
 local remaining=120-(self:Now()-t.at)
 if remaining<=0 then self:DropLogicalImport(key,t)
 else self:Later("logicalImport:"..key,remaining,function()R:ExpireLogicalImport(key,t)end);t.expiryJob=self.jobs["logicalImport:"..key] end
end
local function requestPage(self,key,t,page,sender)
 t.phase="queued";t.at=self:Now()
 self:Later("logicalImport:"..key,120,function()R:ExpireLogicalImport(key,t)end);t.expiryJob=self.jobs["logicalImport:"..key]
 local function valid()return self.logicalImports and self.logicalImports[key]==t and self.scope==t.scope and t.nextPage==page end
 local ok,why=sendPage(self,"TARGETGET",{transfer=t.header.id,page=page},"WHISPER",sender,nil,nil,function(phase,at)
  if not valid() then return end
  if phase=="cancel" then self:DropLogicalImport(key,t)
  elseif phase=="complete" then
   t.at=at;t.phase="waiting"
   self:Later("logicalImport:"..key,120,function()R:ExpireLogicalImport(key,t)end);t.expiryJob=self.jobs["logicalImport:"..key]
  end
 end,valid)
 if not ok then self:DropLogicalImport(key,t) end
 return ok,why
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
   if (d.kind=="OWN_ACK" or d.kind=="OWN_REJECT") and (channel~="WHISPER" or not e or not self:SignupCoordinator(e,sender)) then return false end
   self.logicalImports=self.logicalImports or {};local key=self:NameKey(sender)..":"..d.id;local total,from,reserved=0,0,0
   for _,v in pairs(self.logicalImports) do total=total+1;reserved=reserved+v.header.bytes;if v.sender==self:NameKey(sender) then from=from+1 end end
   if self.logicalImports[key] or total>=8 or from>=2 or reserved+d.bytes>393216 then return false end
   local t={header=self:Copy(d),sender=self:NameKey(sender),parts={},nextPage=1,at=self:Now(),scope=self.scope};self.logicalImports[key]=t
   if d.kind=="PAGE" and d.projection=="signups" and d.generation then local pageKey=d.eventID..":"..d.generation;self:Later("pages:"..pageKey,120,function()if R.signupPages then R.signupPages[pageKey]=nil end end) end
   return requestPage(self,key,t,1,sender)
  elseif kind=="TARGETGET" then
   local t=self.logicalExports and self.logicalExports[d.transfer]
   if channel~="WHISPER" or not t or t.scope~=self.scope or t.target and t.target~=self:NameKey(sender) or type(d.page)~="number" or d.page%1~=0 or d.page<1 or d.page>t.header.pages then return false end
   if self:Now()-t.at>=120 then self:DropLogicalExport(d.transfer,t);return false end
   local e=t.header.eventID and self.data.events[t.header.eventID]
   if private[t.header.kind] and (not self:CanOrganize(e) or not self:CanOrganize(e,sender)) then return false end
   local function valid()return self.logicalExports and self.logicalExports[d.transfer]==t and self.scope==t.scope end
   local function progress(phase,at)
    if not valid() or phase=="cancel" then return end
    t.at=at;if t.generation and self.signupSnapshots then local p=self.signupSnapshots[t.header.eventID..":"..t.generation];if p then p.at=at end end
   end
   local ok,why=sendPage(self,"TRANSFER_PAGE",{transfer=d.transfer,page=d.page,fragment=t.body:sub((d.page-1)*10000+1,d.page*10000)},"WHISPER",sender,t.header.kind,t.header.eventID,progress,valid)
   if ok then progress("queued",self:Now()) end;return ok,why
  elseif kind=="TRANSFER_PAGE" then
   local key=self:NameKey(sender)..":"..tostring(d.transfer);local t=self.logicalImports and self.logicalImports[key]
   if channel~="WHISPER" or not t or t.scope~=self.scope or d.page~=t.nextPage or type(d.fragment)~="string" or #d.fragment>10000 or d.page<t.header.pages and #d.fragment~=10000 then return false end
   if self:Now()-t.at>=120 then self:DropLogicalImport(key,t);return false end
   local e=t.header.eventID and self.data.events[t.header.eventID]
   if private[t.header.kind] and (not self:CanOrganize(e) or not self:CanOrganize(e,sender)) then self:DropLogicalImport(key,t);return false end
   t.parts[d.page]=d.fragment;t.nextPage=d.page+1;t.at=self:Now()
   if t.header.kind=="PAGE" and t.header.projection=="signups" and t.header.generation then local pageKey=t.header.eventID..":"..t.header.generation;self:Later("pages:"..pageKey,120,function()if R.signupPages then R.signupPages[pageKey]=nil end end) end
   if d.page<t.header.pages then return requestPage(self,key,t,d.page+1,sender) end
   self:DropLogicalImport(key,t);local body=table.concat(t.parts)
   if #body~=t.header.bytes or self:SHA256(body)~=t.header.digest then return false end
   local message=self:Decode(body);if not message or message.scope~=self.scope or message.version~=self.protocolVersion or message.kind~=t.header.kind or type(message.data)~="table" then return false end
   return handle(self,message.kind,message.data,"WHISPER",sender)
  end
  return handle(self,kind,d,channel,sender)
 end
end
