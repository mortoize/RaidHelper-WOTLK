local R=MortoizesRaidHelper
local private={DRAFT_PROPOSAL=true,DRAFT_COMMIT=true,PUBLISH_PROPOSAL=true}
function R:Send(kind,data,channel,target)
 if not self.scope or not self.profile.sync or not self.profile.enabled then return false,"SYNC_OFF" end
 if channel~="GUILD" and channel~="WHISPER" then return false,"CHANNEL" end
 if private[kind] then local e=self.data.events[data.eventID];if channel~="WHISPER" or not self:CanOrganize(e) or not self:CanOrganize(e,target) then return false,"PRIVATE_ACL" end end
 if channel=="WHISPER" and not self:Member(target) then return false,"MEMBER" end
 local envelope={version=self.protocolVersion,scope=self.scope,kind=kind,data=data};local body,why=self:Encode(envelope,65536);if not body then return false,why end
 local count=math.ceil(#body/128);if count>512 or #self.sendQueue+count>1024 then return false,"QUEUE_LIMIT" end
 self.sequence=(self.sequence+1)%16777216;local id=string.format("%08x",self.sequence);local digest=self:SHA256(body);local scope=self:SHA256(self.scope):sub(1,8)
 for i=1,count do local packet=table.concat({tostring(self.protocolVersion),id,scope,i,count,digest,body:sub((i-1)*128+1,i*128)},"|");if #self.prefix+1+#packet>240 then return false,"PACKET_SIZE" end
  self.sendQueue[#self.sendQueue+1]={packet=packet,channel=channel,target=target,kind=kind,eventID=data.eventID,scope=self.scope}
 end;self:Later("transport",.05+math.random()*.1,function()R:TransportTick()end);return true
end
function R:TransportTick()
 if #self.sendQueue==0 then return end
 if not self.profile.enabled then return end
 if self:Combat() then self:Later("transport",1,function()R:TransportTick()end);return end
 local now=self:Now();local elapsed=math.max(0,now-(self.tokenAt or now));self.tokenAt=now;self.packetTokens=math.min(4,(self.packetTokens or 2)+elapsed*2);self.byteTokens=math.min(720,(self.byteTokens or 360)+elapsed*360)
 local packet=self.sendQueue[1]
 if packet.scope~=self.scope or private[packet.kind] and not self:CanOrganize(self.data.events[packet.eventID],packet.target) then table.remove(self.sendQueue,1)
 elseif self.packetTokens>=1 and self.byteTokens>=#packet.packet then
  table.remove(self.sendQueue,1);self.packetTokens=self.packetTokens-1;self.byteTokens=self.byteTokens-#packet.packet
  if SendAddonMessage then SendAddonMessage(self.prefix,packet.packet,packet.channel,packet.target) end
 end
 if #self.sendQueue>0 then self:Later("transport",.1,function()R:TransportTick()end) end
end
function R:ExpireAssemblies()
 local now=self:Now();for key,a in pairs(self.assemblies) do if now-a.at>120 then self.assemblies[key]=nil end end
 if next(self.assemblies) then self:Later("assemblyExpiry",10,function()R:ExpireAssemblies()end) end
end
function R:ReceivePacket(prefix,packet,channel,sender)
 if prefix~=self.prefix or not self.data or not self.profile.enabled or not self.profile.sync or not self:Member(sender) or channel~="GUILD" and channel~="WHISPER" or type(packet)~="string" or #packet+#prefix+1>240 then return false end
 local version,id,scope,part,count,digest,fragment=packet:match("^(%d+)|(%x+)|(%x+)|(%d+)|(%d+)|(%x+)|(.*)$")
 part=tonumber(part);count=tonumber(count)
 if version~=tostring(self.protocolVersion) or #id~=8 or scope~=self:SHA256(self.scope):sub(1,8) or #digest~=64 or not count or count<1 or count>512 or not part or part<1 or part>count or #fragment>128 or part<count and #fragment~=128 then return false end
 self:ExpireAssemblies();local key=self:NameKey(sender)..":"..channel..":"..id..":"..scope;local a=self.assemblies[key]
 if not a then
  local total,from,bytes=0,0,0;for _,v in pairs(self.assemblies) do total=total+1;bytes=bytes+v.bytes;if v.sender==self:NameKey(sender) then from=from+1 end end
  if total>=8 or from>=2 or bytes+count*128>524288 then return false end
  a={sender=self:NameKey(sender),count=count,digest=digest,parts={},bytes=0,received=0,at=self:Now()};self.assemblies[key]=a
 end
 if a.count~=count or a.digest~=digest then self.assemblies[key]=nil;return false end
 if a.parts[part] then if a.parts[part]~=fragment then self.assemblies[key]=nil end;return false end
 a.parts[part]=fragment;a.received=a.received+1;a.bytes=a.bytes+#fragment
 if a.bytes>65536 then self.assemblies[key]=nil;return false end
 if a.received<count then self:Later("assemblyExpiry",10,function()R:ExpireAssemblies()end);return true end
 self.assemblies[key]=nil;local body=table.concat(a.parts);if self:SHA256(body)~=digest then return false end
 local message=self:Decode(body);if not message or message.version~=self.protocolVersion or message.scope~=self.scope or type(message.kind)~="string" or type(message.data)~="table" then return false end
 -- All parsers and consumers remain behind an exception boundary for malformed peers.
 local ok,result=pcall(self.HandleMessage,self,message.kind,message.data,channel,sender);if not ok then self.lastProtocolError=tostring(result);return false end;return result
end
