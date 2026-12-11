local R=MortoizesRaidHelper
local private={DRAFT_PROPOSAL=true,DRAFT_COMMIT=true,PUBLISH_PROPOSAL=true}
-- FIFO lanes contain whole wire messages. An active assembly finishes before
-- another message starts, so priority cannot stretch its 120 s wire lifetime.
local control={TARGETGET=true,TRANSFER=true,GET=true,MISSING=true,INDEX_NEXT=true,ERROR=true,SYNC_ERROR=true}
-- Keep ready business mutations in the same FIFO as page responses. Promoting
-- only pages could deliver an older queued proposal after the newer large one.
local stateful={OWN_REQUEST=true,OWN_ACK=true,OWN_REJECT=true,NATIVE_REPORT=true,IDENTITY=true,
 EVENT_COMMIT=true,EVENT_DELETE=true,EVENT_RESTORE=true,CANCEL=true,SIGNUP_COMMIT=true,PAGE=true,
 PUBLIC_PAGE=true,PUBLIC_REVOKE=true,DRAFT_PROPOSAL=true,DRAFT_COMMIT=true,PUBLISH_PROPOSAL=true,POLICY=true,POLICY_SNAPSHOT=true}
local nativeSending=false
local function link(queue,message)
 local lane=queue.lanes[message.lane] or {};queue.lanes[message.lane]=lane
 message.previous=lane.last;if lane.last then lane.last.following=message else lane.first=message end
 lane.last=message;message.queued=true
end
local function unlink(queue,message)
 if not message.queued then return end
 local lane=queue.lanes[message.lane]
 if message.previous then message.previous.following=message.following else lane.first=message.following end
 if message.following then message.following.previous=message.previous else lane.last=message.previous end
 message.previous=nil;message.following=nil;message.queued=nil
end
local function prepare(queue)
 -- Normal runtime queues start empty. This also accepts a replaced dense queue.
 if queue.size==nil and #queue>0 then
  queue.size=#queue;queue.first=1;queue.last=queue.size;queue.lanes={}
  for index=1,queue.size do
   local message={first=index,last=index,nextIndex=index,lane="bulk"}
   queue[index].message=message;link(queue,message)
  end
 end
 return queue
end
function R:SendQueueTail()return self.sendQueue.last or #self.sendQueue end
function R:SendQueueSize()return prepare(self.sendQueue).size or 0 end
local function empty(queue)
 queue.first=nil;queue.last=nil;queue.size=nil;queue.lanes=nil;queue.active=nil;queue.controls=nil;queue.lastData=nil
end
local function advance(queue)
 if queue.size==0 then empty(queue);return end
 while not queue[queue.first] do queue.first=queue.first+1 end
end
local function wake(self,delay)
 local job=self.jobs.transport
 if not job or job.at>self:Now()+delay then self:Later("transport",delay,function()R:TransportTick()end) end
end
local function finish(self,queue,message,reason,at)
 message.done=true;unlink(queue,message)
 if queue.active==message then queue.active=nil end
 if message.deadlineKey and self.jobs[message.deadlineKey]==message.deadlineJob then self.jobs[message.deadlineKey]=nil end
 local notify=message.notify;message.notify=nil;message.valid=nil;message.deadlineJob=nil
 if reason then self.lastTransportError={code=reason,kind=message.kind,at=self:Now()} end
 if notify then notify(reason and "cancel" or "complete",at or self:Now(),reason) end
end
local function cancel(self,queue,message,reason)
 if message.done then return end
 for index=message.nextIndex,message.last do
  if queue[index] and queue[index].message==message then queue[index]=nil;queue.size=queue.size-1 end
 end
 -- Detach before clearing an empty queue or calling a consumer.
 unlink(queue,message);if queue.active==message then queue.active=nil end
 advance(queue);finish(self,queue,message,reason)
 if self.sendQueue==queue and self:SendQueueSize()>0 then wake(self,.1) end
end
local function selectMessage(queue)
 if queue.active then return queue.active end
 local lanes=queue.lanes;local c=lanes.control and lanes.control.first
 local p=lanes.page and lanes.page.first;local b=lanes.bulk and lanes.bulk.first;local message
 if c and ((queue.controls or 0)<4 or not p and not b) then message=c;queue.controls=(queue.controls or 0)+1
 else
  queue.controls=0
  if p and (not b or queue.lastData~="page") then message=p;queue.lastData="page"
  else message=b;queue.lastData="bulk" end
 end
 unlink(queue,message);queue.active=message;return message
end
-- Exact newly appended wire-message binding, handed only to the TOC-local paging
-- closure. A public Send wrapper is still called; a nonstandard queue cannot bind.
local function bind(self,first,last,notify,valid)
 local queue=prepare(self.sendQueue);local packet=queue[first];local message=packet and packet.message
 if not message or message.first~=first or message.last~=last or message.done then return false end
 message.notify=notify;message.valid=valid;message.deadline=self:Now()+120
 message.deadlineKey="transportDeadline:"..tostring(message)
 self:Later(message.deadlineKey,120,function()
  if not message.done then cancel(self,queue,message,"QUEUE_DEADLINE") end
 end);message.deadlineJob=self.jobs[message.deadlineKey]
 return true
end
-- One immutable scope string at a time; body digests remain message-specific.
local cachedScope,cachedScopeTag
local function scopeTag(self)
 if cachedScopeTag==nil or cachedScope~=self.scope then
  local scope=self.scope;local tag=self:SHA256(scope):sub(1,8)
  cachedScope,cachedScopeTag=scope,tag
 end
 return cachedScopeTag
end
-- The encoded body is accepted only by the paging closure installed below.
-- Public Send callers still supply data; every enqueue keeps the native guards.
local function sendBody(self,kind,data,channel,target,body)
 if not self.scope or not self.profile.sync or not self.profile.enabled then return false,"SYNC_OFF" end
 if channel~="GUILD" and channel~="WHISPER" then return false,"CHANNEL" end
 if private[kind] then local e=self.data.events[data.eventID];if channel~="WHISPER" or not self:CanOrganize(e) or not self:CanOrganize(e,target) then return false,"PRIVATE_ACL" end end
 if channel=="WHISPER" and not self:Member(target) then return false,"MEMBER" end
 if not body then
  local envelope={version=self.protocolVersion,scope=self.scope,kind=kind,data=data};local why
  body,why=self:Encode(envelope,65536);if not body then return false,why end
 end
 local count=math.ceil(#body/128);if count>512 or self:SendQueueSize()+count>1024 then return false,"QUEUE_LIMIT" end
 self.sequence=(self.sequence+1)%16777216;local id=string.format("%08x",self.sequence);local digest=self:SHA256(body);local scope=scopeTag(self)
 local packets={}
 for i=1,count do
  local packet=table.concat({tostring(self.protocolVersion),id,scope,i,count,digest,body:sub((i-1)*128+1,i*128)},"|")
  if #self.prefix+1+#packet>240 then return false,"PACKET_SIZE" end;packets[i]=packet
 end
 local queue=prepare(self.sendQueue);local last=self:SendQueueTail()
 queue.first=queue.first or 1;queue.lanes=queue.lanes or {};queue.size=(queue.size or 0)+count
 local message={first=last+1,last=last+count,nextIndex=last+1,kind=kind,queuedAt=self:Now(),
  lane=(kind=="TRANSFER_PAGE" or stateful[kind]) and "page" or control[kind] and #body<=1024 and "control" or "bulk"}
 for i,packet in ipairs(packets) do
  queue[last+i]={packet=packet,channel=channel,target=target,kind=kind,eventID=data.eventID,scope=self.scope,message=message}
 end
 queue.last=last+count;link(queue,message);wake(self,.05+math.random()*.1);return true
end
local function transportSend(self,kind,data,channel,target)
 return sendBody(self,kind,data,channel,target)
end
R.Send=transportSend
-- One-time TOC-local handoff: do not expose an unchecked encoded-send API.
-- Preserve a Send wrapper installed before Paging by retaining its original path.
function R:_InstallPagingSender(factory)
 local original=self.Send
 self.Send=factory(original,original==transportSend and sendBody or nil,bind)
 self._InstallPagingSender=nil
end
function R:TransportTick()
 if nativeSending then return end
 if self:SendQueueSize()==0 then return end
 if not self.profile.enabled or not self.profile.sync then return end
 if self:Combat() then wake(self,1);return end
 local now=self:Now();local elapsed=math.max(0,now-(self.tokenAt or now));self.tokenAt=now;self.packetTokens=math.min(4,(self.packetTokens or 2)+elapsed*2);self.byteTokens=math.min(720,(self.byteTokens or 360)+elapsed*360)
 local queue=self.sendQueue;local message=selectMessage(queue);local index=message.nextIndex;local packet=queue[index]
 local reason=message.deadline and now>=message.deadline and "QUEUE_DEADLINE"
  or message.queuedAt and now<message.queuedAt and "CLOCK_REVERSED"
  or packet.scope~=self.scope and "STALE_SCOPE"
  or packet.channel=="WHISPER" and not self:Member(packet.target) and "NOT_MEMBER"
  or private[packet.kind] and not self:CanOrganize(self.data.events[packet.eventID],packet.target) and "PRIVATE_ACL"
  or message.valid and not message.valid() and "OWNER_CHANGED"
 if self.sendQueue~=queue or queue.active~=message then return end
 if reason then cancel(self,queue,message,reason)
 elseif self.packetTokens>=1 and self.byteTokens>=#packet.packet then
  if not SendAddonMessage then wake(self,1);return end
  nativeSending=true
  local ok,err=pcall(SendAddonMessage,self.prefix,packet.packet,packet.channel,packet.target)
  nativeSending=false
  if not ok then wake(self,.5);error(err,0) end
  self.packetTokens=self.packetTokens-1;self.byteTokens=self.byteTokens-#packet.packet
  -- A native hook may synchronously replace scope/queue. Never finish its owner
  -- against a new queue or consume the new queue's first packet.
  if self.sendQueue~=queue or queue.active~=message then return end
  if packet.scope~=self.scope then cancel(self,queue,message,"STALE_SCOPE");return end
  queue[index]=nil;queue.size=queue.size-1;message.nextIndex=index+1
  local sentAt=self:Now();local first=not message.startedAt;message.startedAt=message.startedAt or sentAt
  local complete=index==message.last
  if complete then queue.active=nil end
  advance(queue)
  if self:SendQueueSize()>0 then wake(self,.1) end
  if first and message.notify then message.notify("started",sentAt) end
  if complete then finish(self,queue,message,nil,sentAt) end
 end
 if self:SendQueueSize()>0 then wake(self,.1) end
end
function R:ExpireAssemblies()
 local now=self:Now();for key,a in pairs(self.assemblies) do if now-a.at>120 then self.assemblies[key]=nil end end
 if next(self.assemblies) then self:Later("assemblyExpiry",10,function()R:ExpireAssemblies()end) end
end
function R:ReceivePacket(prefix,packet,channel,sender)
 if prefix~=self.prefix or not self.data or not self.profile.enabled or not self.profile.sync or not self:Member(sender) or channel~="GUILD" and channel~="WHISPER" or type(packet)~="string" or #packet+#prefix+1>240 then return false end
 local version,id,scope,part,count,digest,fragment=packet:match("^(%d+)|(%x+)|(%x+)|(%d+)|(%d+)|(%x+)|(.*)$")
 part=tonumber(part);count=tonumber(count)
 if version~=tostring(self.protocolVersion) or #id~=8 or scope~=scopeTag(self) or #digest~=64 or not count or count<1 or count>512 or not part or part<1 or part>count or #fragment>128 or part<count and #fragment~=128 then return false end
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
