local R=MortoizesRaidHelper
function R:SignupGeneration(list,checkpoint)
 checkpoint=type(checkpoint)=="function" and checkpoint or nil
 local vector={};for _,s in ipairs(list) do vector[#vector+1]={playerKey=s.playerKey,revision=s.revision,digest=self:Digest(self:PublicSignup(s))};if checkpoint then checkpoint() end end;table.sort(vector,function(a,b)return a.playerKey<b.playerKey end);return self:Digest(vector)
end
function R:ExpireSignupSnapshot(key)
 local t=self.signupSnapshots and self.signupSnapshots[key];if not t then return end
 if self:Now()-t.at>=120 then self.signupSnapshots[key]=nil else self:Later("signupSnapshot:"..key,120,function()R:ExpireSignupSnapshot(key)end) end
end
function R:FreshAuthority(e,callback,witness)
 local a=self.db.authority[e.id]
 if a and a.verified and not a.conflict and a.scope==self.scope and (a.bindingEpoch or 1)==(e.bindingEpoch or 1) and a.epoch==e.epoch and a.coordinator==e.coordinator and (not e.nativeRecord or a.nativeRecord==e.nativeRecord and a.headerKey==self:NativeExpectedHeaderKey(e)) and self:Now()-a.checked<30 then callback(true,a);return end
 if #self.nativeQueue>=32 then callback(false);return end
 self:NativeVerify(e,function(ok)local authority=self.db.authority[e.id];callback(ok and authority and authority.scope==self.scope and authority.epoch==e.epoch and authority.coordinator==e.coordinator and (not e.nativeRecord or authority.nativeRecord==e.nativeRecord and authority.headerKey==self:NativeExpectedHeaderKey(e)) and (authority.bindingEpoch or 1)==(e.bindingEpoch or 1),authority)end,witness)
end
function R:Index(checkpoint)
 local list={}
 for id,t in pairs(self.data.tombstones) do
  if t.kind=="delete" and self.data.events[id] and self:PublicDeleteProof(id) then list[#list+1]={id=id,epoch=t.epoch,revision=t.revision,bindingEpoch=t.bindingEpoch or 1,coordinator=t.coordinator,deleted=true} end
 end
 for id,e in pairs(self.data.events) do if not self:IsEventDeleted(id) then list[#list+1]={id=e.id,epoch=e.epoch,revision=e.revision,publicRevision=e.publishedRevision or 0,publicDigest=e.publicDigest,signupGeneration=self:SignupGeneration(self:SignupRows(e),checkpoint),bindingEpoch=e.bindingEpoch or 1,coordinator=e.coordinator};if checkpoint then checkpoint() end end end
 if #list>2000 then return nil,"INDEX_LIMIT" end
 table.sort(list,function(a,b)return a.id<b.id end);return list
end
function R:ExpireIndexSnapshot(id)
 local snapshot=self.indexSnapshots and self.indexSnapshots[id];if not snapshot then return end
 if self:Now()-snapshot.at>=120 then self.indexSnapshots[id]=nil else self:Later("indexSnapshot:"..id,120,function()R:ExpireIndexSnapshot(id)end) end
end
function R:SendIndexPage(id,page,sender)
 local snapshot=self.indexSnapshots and self.indexSnapshots[id]
 if not snapshot or snapshot.scope~=self.scope or snapshot.target~=self:NameKey(sender) or type(page)~="number" or page%1~=0 or page<1 or page>snapshot.pages or page>snapshot.sent+1 then return false end
 if self:Now()-snapshot.at>=120 then self.indexSnapshots[id]=nil;return false end
 local rows={};for i=(page-1)*20+1,math.min(page*20,#snapshot.index) do rows[#rows+1]=snapshot.index[i] end
 snapshot.at=self:Now();snapshot.sent=math.max(snapshot.sent,page)
 return self:Send("INDEX",{index=rows,page=page,pages=snapshot.pages,snapshot=id},"WHISPER",sender)
end
function R:PublishIndexSnapshot(sender,index)
 self.indexSnapshots=self.indexSnapshots or {};local count,oldest=0
 for id,snapshot in pairs(self.indexSnapshots) do count=count+1;if not oldest or snapshot.at<self.indexSnapshots[oldest].at then oldest=id end end
 if count>=4 then self.indexSnapshots[oldest]=nil end
 local id=self:NextID("i");self.indexSnapshots[id]={scope=self.scope,target=self:NameKey(sender),index=index,pages=math.max(1,math.ceil(#index/20)),sent=0,at=self:Now()}
 self:Later("indexSnapshot:"..id,120,function()R:ExpireIndexSnapshot(id)end);self:SendIndexPage(id,1,sender)
end
function R:ResumeIndexWork(work)return coroutine.resume(work) end
function R:StartIndexSnapshot(sender)
 self.indexBuilds=self.indexBuilds or {};local key=self:NameKey(sender)
 if self.indexBuilds[key] then return end
 local count=0;for _ in pairs(self.indexBuilds) do count=count+1 end;if count>=4 then return end
 local scope=self.scope;local deadline=self:Now()+120;local token={};self.indexBuilds[key]=token
 local work=coroutine.create(function()
  local started=debugprofilestop and debugprofilestop();local operations=0
  return self:Index(function()
   operations=operations+1
   if operations>=4 or started and debugprofilestop()-started>=2 then coroutine.yield();operations=0;started=debugprofilestop and debugprofilestop() end
  end)
 end)
 local function step()
  if R.indexBuilds[key]~=token then return end
  if R.scope~=scope or not R.profile.enabled or not R:Member(sender) then R.indexBuilds[key]=nil;return end
  if R:Now()>=deadline then R.indexBuilds[key]=nil;R:Send("SYNC_ERROR",{code="INDEX_LIMIT"},"WHISPER",sender);return end
  local ok,index,why=R:ResumeIndexWork(work)
  if not ok then R.indexBuilds[key]=nil;R:Send("SYNC_ERROR",{code="INDEX_LIMIT"},"WHISPER",sender);return end
  if coroutine.status(work)~="dead" then R:Later("indexBuild:"..key,.05,step);return end
  R.indexBuilds[key]=nil
  if index then R:PublishIndexSnapshot(sender,index) else R:Send("SYNC_ERROR",{code=why},"WHISPER",sender) end
 end
 step()
end
function R:ReceiveEventDelete(payload,sender)
 local event=type(payload)=="table" and payload.event;local proof=type(payload)=="table" and payload.proof
 local old=type(event)=="table" and self.data.events[event.id]
 if not old or self:IsEventDeleted(event.id) or not self:ValidateEvent(event,true) or type(proof)~="table" then return false end
 if proof.pendingCleared~=true or proof.kind~="delete" or proof.status~="VERIFIED" or proof.scope~=self.scope or proof.epoch~=event.epoch or proof.bindingEpoch~=(event.bindingEpoch or 1) or type(proof.operationID)~="string" or #proof.operationID>48 then return false end
 if event.epoch~=old.epoch or (event.bindingEpoch or 1)~=(old.bindingEpoch or 1) or event.revision<=old.revision or event.coordinator~=old.coordinator or event.creator~=old.creator or self:NameKey(sender)~=self:NameKey(old.coordinator) or not self:CanOrganize(old,sender) then return false end
 local base=old.revision;local scope=self.scope
 self:NativeConfirmDeleted(old,function(ok)
  local current=R.scope==scope and R.data.events[event.id];if ok and current and current.revision==base and current.epoch==event.epoch and current.coordinator==event.coordinator then R:FinishEventDeletion(event,false) end
 end,proof);return true
end
function R:RequestSync(skipDiscovery)
 if not self.scope then return self:Result(false,"NO_GUILD") end
 if self.lastHello and self:Now()-self.lastHello<10 then return self:Result(false,"RATE_LIMIT") end
 self.lastHello=self:Now();self:Later("hello",math.random()*2,function()R:Send("HELLO",{version=R.version,protocolVersion=R.protocolVersion,policyRevision=R.data.policy.revision},"GUILD")end)
 if not skipDiscovery then self:DiscoverCalendar() end;return self:Result(true,"QUEUED")
end
function R:HandleMessage(kind,d,channel,sender)
 local e=d.eventID and self.data.events[d.eventID]
 if e and self:IsEventDeleted(e.id) and kind~="GET" and kind~="MISSING" then return false end
 if kind=="POLICY" then
  return self:ReceivePolicy(d,sender)
 elseif kind=="POLICY_SNAPSHOT" then return channel=="WHISPER" and self:ReceivePolicy(d.policy,sender,d.baseRevision,true) or false
 elseif kind=="HELLO" then
  if channel~="GUILD" or self:NameKey(sender)==self:NameKey(self.name) then return false end
  self:Later("index:"..self:NameKey(sender),1+math.random()*3,function()
   R:StartIndexSnapshot(sender)
   if R:Admin() and type(d.policyRevision)=="number" and d.policyRevision<R.data.policy.revision then R:Send("POLICY_SNAPSHOT",{baseRevision=d.policyRevision,policy=R:Copy(R.data.policy)},"WHISPER",sender) end
  end);return true
 elseif kind=="INDEX_NEXT" then
  if channel~="WHISPER" then return false end;return self:SendIndexPage(d.snapshot,d.page,sender)
 elseif kind=="SYNC_ERROR" then
  if channel~="WHISPER" then return false end;self:Notice(self:T("Calendar sync limit: ","Naptárszinkron korlát: ")..tostring(d.code));return true
 elseif kind=="INDEX" then
  if channel~="WHISPER" or not self:Dense(d.index,d.snapshot and 20 or 100) then return false end
  if d.snapshot and (type(d.snapshot)~="string" or #d.snapshot>48 or not self:Revision(d.page) or d.page<1 or not self:Revision(d.pages) or d.pages<d.page or d.pages>100) then return false end
  for _,h in ipairs(d.index) do
   if type(h.id)~="string" or #h.id>48 or not self:Revision(h.epoch) or not self:Revision(h.revision) or not self:Member(h.coordinator) then return false end
   if h.signupGeneration and (type(h.signupGeneration)~="string" or #h.signupGeneration~=64 or not h.signupGeneration:match("^%x+$")) then return false end
   if h.publicRevision and not self:Revision(h.publicRevision) or h.bindingEpoch and (not self:Revision(h.bindingEpoch) or h.bindingEpoch<1) then return false end
   local old=self.data.events[h.id];local tomb=self.data.tombstones[h.id]
   if h.deleted then
    if old and not self:IsEventDeleted(h.id) and h.epoch==old.epoch and h.revision>old.revision then self:Send("GET",{eventID=h.id,projection="event"},"WHISPER",old.coordinator) end
   elseif tomb and tomb.kind=="delete" then
    if h.epoch>tomb.epoch and (h.bindingEpoch or 1)>(tomb.bindingEpoch or 1) then self:Send("GET",{eventID=h.id,projection="restore"},"WHISPER",h.coordinator) end
   elseif not old or h.epoch>old.epoch or h.epoch==old.epoch and h.revision>old.revision or (h.bindingEpoch or 1)>(old.bindingEpoch or 1) then
    self:Send("GET",{eventID=h.id,projection="event"},"WHISPER",h.coordinator)
   elseif h.epoch==old.epoch and h.coordinator==old.coordinator then
    if h.signupGeneration and h.signupGeneration~=self:SignupGeneration(self:SignupRows(old)) then self:Send("GET",{eventID=h.id,projection="signups"},"WHISPER",old.coordinator) end
    local public=self.data.public[h.id]
    if (h.publicRevision or 0)>(public and public.publicRevision or 0) or h.publicDigest and h.publicDigest~=(public and self:Digest(public)) then self:Send("GET",{eventID=h.id,projection="public"},"WHISPER",old.coordinator) end
   end
  end
  if d.snapshot and d.page<d.pages then self:Send("INDEX_NEXT",{snapshot=d.snapshot,page=d.page+1},"WHISPER",sender) end
  return true
 elseif kind=="GET" or kind=="MISSING" then
  if channel~="WHISPER" or not e then return false end
  if self:IsEventDeleted(e.id) then if d.projection=="event" and self:NameKey(self.name)==self:NameKey(e.coordinator) then return self:Send("EVENT_DELETE",{event=self:PublicEvent(e),proof=self:PublicDeleteProof(e.id)},"WHISPER",sender) end;return false end
  if d.projection=="restore" and self:NameKey(self.name)==self:NameKey(e.coordinator) and (e.bindingEpoch or 1)>1 then self:Send("EVENT_RESTORE",{event=self:PublicEvent(e)},"WHISPER",sender)
  elseif d.projection=="event" then self:Send("PAGE",{eventID=e.id,projection="event",event=self:PublicEvent(e)},"WHISPER",sender)
  elseif d.projection=="signups" and self:SignupCoordinator(e) then
   self.signupSnapshots=self.signupSnapshots or {};local key=d.generation and e.id..":"..d.generation;local snapshot=key and self.signupSnapshots[key]
   if not snapshot then
    if d.generation then self:Send("ERROR",{eventID=e.id,code="SNAPSHOT_EXPIRED"},"WHISPER",sender);return false end
    local list=self:SignupRows(e);local generation=self:SignupGeneration(list);key=e.id..":"..generation
    local count=0;local oldest;for k,v in pairs(self.signupSnapshots) do count=count+1;if not oldest or v.at<self.signupSnapshots[oldest].at then oldest=k end end;if count>=2 then self.signupSnapshots[oldest]=nil end
    snapshot={list=self:Copy(list),generation=generation,at=self:Now(),groups={}};local group,size={},0
    for _,s in ipairs(snapshot.list) do local body=self:Encode(self:PublicSignup(s));local bytes=body and #body or 20000
     if #group>=4 or size+bytes>58000 then snapshot.groups[#snapshot.groups+1]=group;group={};size=0 end
     group[#group+1]=s;size=size+bytes
    end
    if #group>0 or #snapshot.groups==0 then snapshot.groups[#snapshot.groups+1]=group end;self.signupSnapshots[key]=snapshot
   end
   snapshot.at=self:Now();self:Later("signupSnapshot:"..key,120,function()R:ExpireSignupSnapshot(key)end)
   local list=snapshot.list;local pages=#snapshot.groups;local p=d.page or 1
   if type(p)~="number" or p%1~=0 or p<1 or p>pages then return false end
   local data={};for _,s in ipairs(snapshot.groups[p]) do data[#data+1]=self:PublicSignup(s) end
   self:Send("PAGE",{eventID=e.id,epoch=e.epoch,projection="signups",eventRevision=e.revision,generation=snapshot.generation,page=p,pages=pages,total=#list,signups=data},"WHISPER",sender)
  elseif d.projection=="public" then local public=self.data.public[e.id];if public then self:Send("PUBLIC_PAGE",public,"WHISPER",sender) end
  elseif d.projection=="private" and self:Coordinator(e) and self:CanOrganize(e,sender) then local p=self.db.organizerPrivate[e.id];if p and p.draft then self:Send("DRAFT_COMMIT",{eventID=e.id,epoch=e.epoch,revision=p.revision,draft=self:Copy(p.draft)},"WHISPER",sender) end
  else return false end;return true
 elseif kind=="EVENT_DELETE" then return self:ReceiveEventDelete(d,sender)
 elseif kind=="EVENT_RESTORE" then return self:ReceiveEventRestore(d,sender)
 elseif kind=="EVENT_COMMIT" or kind=="CANCEL" or kind=="PAGE" and d.projection=="event" then
  local event=d.event or d;local valid=self:ValidateEvent(event,true);if not valid or not self:Member(event.coordinator) then return false end
  local old=self.data.events[event.id];local tomb=self.data.tombstones[event.id];if tomb and tomb.kind=="delete" then return false end
  if event.nativeRecord and not old and event.coordinator~=event.creator and self:NameKey(sender)==self:NameKey(event.coordinator) then
   self:Send("GET",{eventID=event.id,projection="event"},"WHISPER",event.creator);return false
  end
  if old and (event.epoch<old.epoch or event.epoch==old.epoch and event.revision<=old.revision) or tomb and (event.epoch<tomb.epoch or event.epoch==tomb.epoch and event.revision<=tomb.revision) then return false end
  self:FreshAuthority(event,function(ok,a)
   if not ok or not a or a.epoch~=event.epoch or a.coordinator~=event.coordinator then return end
   local current=self:NameKey(sender)==self:NameKey(event.coordinator)
   local handover=old and event.epoch==old.epoch+1 and self:NameKey(sender)==self:NameKey(old.coordinator)
   local creatorCache=kind=="PAGE" and self:NameKey(sender)==self:NameKey(a.creator)
   if not current and not handover and not creatorCache or not self:CanOrganize(event,event.coordinator) then return end
   if old and old.epoch==event.epoch and old.coordinator~=event.coordinator then a.conflict=true;return end
   event.publishedRevision=a.publishedRevision or 0;event.publicDigest=a.publicDigest;self.data.events[event.id]=self:PublicEvent(event);self.data.signups[event.id]=self.data.signups[event.id] or {}
   if self:CanOrganize(event) then self:PrivateState(event) end
   if event.state=="cancelled" then self.data.tombstones[event.id]={epoch=event.epoch,revision=event.revision,kind="cancel"} end
   self:Send("GET",{eventID=event.id,projection="signups"},"WHISPER",event.coordinator)
   if (event.publishedRevision or 0)>0 then self:Send("GET",{eventID=event.id,projection="public"},"WHISPER",event.coordinator) end
   self:ScheduleReminders();self:Changed()
  end,sender);return true
 elseif kind=="OWN_REQUEST" then
  if not e or not self:SignupCoordinator(e) then return false end;return self:AcceptOwn(sender,d,self:Digest(d)).ok
 elseif kind=="NATIVE_REPORT" then return e and channel=="WHISPER" and self:RecordNativeResponse(e,sender,d) or false
 elseif kind=="OWN_ACK" or kind=="OWN_REJECT" then
  return e and channel=="WHISPER" and self:ApplyOwnReply(e,d,kind=="OWN_ACK",sender) or false
 elseif kind=="IDENTITY" then
  if not e or not self:Coordinator(e,sender) or d.epoch~=e.epoch or type(d.binding)~="table" then return false end
  local old=self.data.identities[d.sender];if old and old.revision>=d.binding.revision then return false end;self.data.identities[d.sender]=self:Pick(d.binding,{"playerKey","mainName","characters","revision","source","verifiedBy"});return true
 elseif kind=="SIGNUP_COMMIT" then
  if not e or not self:SignupCoordinator(e,sender) or d.epoch~=e.epoch or not self:ValidateSignup(e,d,nil,true) then return false end
  local list=self.data.signups[e.id] or {};local old=list[d.playerKey];if old and (old.revision>d.revision or old.revision==d.revision and (old.nativeRevision or 0)>=(d.nativeRevision or 0)) then return false end
  list[d.playerKey]=self:PublicSignup(d);self.data.signups[e.id]=list;self:ScheduleReminders();self:Changed();return true
 elseif kind=="PAGE" and d.projection=="signups" then
  if channel~="WHISPER" or not e or not self:SignupCoordinator(e,sender) or d.epoch~=e.epoch or d.eventRevision and d.eventRevision~=e.revision or not self:Dense(d.signups,4) or type(d.pages)~="number" or d.pages<1 or d.pages>200 or type(d.page)~="number" or d.page<1 or d.page>d.pages or type(d.total)~="number" or d.total>200 then return false end
  self.signupPages=self.signupPages or {};local key=e.id..":"..d.generation;local pages=self.signupPages[key]
  if not pages then pages={parts={},at=self:Now(),pages=d.pages,total=d.total};self.signupPages[key]=pages;self:Later("pages:"..key,120,function()R.signupPages[key]=nil end) end
  if pages.pages~=d.pages or pages.total~=d.total then return false end
  for _,s in ipairs(d.signups) do if not self:ValidateSignup(e,s,nil,true) then return false end end
  pages.parts[d.page]=d.signups;self:Later("pages:"..key,120,function()R.signupPages[key]=nil end)
  local all={};for i=1,pages.pages do if not pages.parts[i] then self:Send("GET",{eventID=e.id,projection="signups",page=i,generation=d.generation},"WHISPER",sender);return true end;for _,s in ipairs(pages.parts[i]) do all[#all+1]=s end end
  if #all~=pages.total or self:SignupGeneration(all)~=d.generation then self.signupPages[key]=nil;return false end
  local unique={};for _,s in ipairs(all) do if unique[s.playerKey] then self.signupPages[key]=nil;return false end;unique[s.playerKey]=true end
  local list=self.data.signups[e.id] or {};for _,s in ipairs(all) do local old=list[s.playerKey];if not old or old.revision<s.revision or old.revision==s.revision and (old.nativeRevision or 0)<(s.nativeRevision or 0) then list[s.playerKey]=self:PublicSignup(s) end end
  self.data.signups[e.id]=list;self.signupPages[key]=nil;self:Changed();return true
 elseif kind=="PUBLIC_HEADER" then
  if not e or not self:Coordinator(e,sender) or d.epoch~=e.epoch then return false end
  self:Send("GET",{eventID=e.id,projection="public"},"WHISPER",sender);return true
 elseif kind=="PUBLIC_PAGE" or kind=="PUBLIC_REVOKE" then return self:ReceivePublic(d,sender)
 elseif kind=="PUBLISH_PROPOSAL" then return channel=="WHISPER" and e and d.epoch==e.epoch and self:StagePublication(e,sender,d.preview) or false
 elseif kind=="DRAFT_PROPOSAL" or kind=="DRAFT_COMMIT" then
  if channel~="WHISPER" or not e or d.epoch~=e.epoch or not self:CanOrganize(e) or not self:CanOrganize(e,sender) then return false end
  local p=self:PrivateState(e);local bridge=self:MRCBridge();if not bridge then return false end
  if kind=="DRAFT_PROPOSAL" then
   if not self:Coordinator(e) or d.baseRevision~=(p.revision or 0) then return false end
   local preview=bridge.PreviewPrivateDraftImport(d);if not preview.ok then return false end
   p.proposal=self:Copy(d);p.proposedBy=sender -- explicit organizer acceptance in UI
  elseif self:Coordinator(e,sender) and type(d.revision)=="number" and d.revision>(p.revision or 0) then p.received=self:Copy(d);p.revision=d.revision;p.draft=self:Copy(d.draft)
  else return false end
  self.db.organizerPrivate[e.id]=p;self:Changed();return true
 end
 return false
end
function R:PruneCache()
 if not self.data then return end;local now=self:ServerNow();if not now then return end
 for id,item in pairs(self.outbox or {}) do if item.state=="ack" and item.savedAt and now-item.savedAt>180*1440 then self.outbox[id]=nil end end
 for id,operation in pairs(self.data.operations) do if operation.at and now-operation.at>180*1440 then self.data.operations[id]=nil end end
 local candidates,outside={},{};local referenced,pending
 for id,e in pairs(self.data.events) do local age=self:Civil(e.start)-now;local pinned=self.db.organizerPrivate[id] or self.db.journal[id] or self.db.nativeQuarantine[self.scope..":"..id]
  if self:NameKey(e.coordinator)==self:NameKey(self.name) and age>= -180*1440 then pinned=true end
  -- Build only for this call, after the same first-event reads as the old scan.
  -- Empty event sets do not inspect request bodies; pending rows never age out.
  if not referenced then
   referenced,pending={},{}
   for _,o in pairs(self.outbox) do local eventID=o.request.eventID
    if eventID~=nil and self.data.events[eventID] then referenced[eventID]=true;if o.state~="ack" then pending[eventID]=true end end
   end
  end
  if pending[id] or referenced[id] and age>= -180*1440 then pinned=true end
  if not pinned then
   local remove=age>self.profile.retentionFuture*1440 or age< -self.profile.retentionPast*1440
   candidates[#candidates+1]={id=id,time=self:Civil(e.start),outside=remove};if remove then outside[id]=true end
  end
 end
 table.sort(candidates,function(a,b)if a.outside~=b.outside then return a.outside end;return a.time<b.time end)
 local count,total,sizes=0,0,{}
 -- Outside-retention candidates are already certain to leave. Estimate only
 -- potential survivors, but apply no event deletion until every estimate succeeds.
 for id,e in pairs(self.data.events) do
  if not outside[id] then
  local body=self:Encode(self:PublicEvent(e));local size=body and #body or 65536
  local public=self.data.public[id];if public then local b=self:Encode(public);size=size+(b and #b or 65536) end
  for _,s in pairs(self.data.signups[id] or {}) do local b=self:Encode(self:PublicSignup(s));size=size+(b and #b or 16384) end
  sizes[id]=size;count=count+1;total=total+size
  end
 end
 for _,v in ipairs(candidates) do
  if v.outside or count>100 or total>16777216 then local e=self.data.events[v.id];self.data.tombstones[v.id]=self.data.tombstones[v.id] or {epoch=e.epoch,revision=e.revision,kind="cacheFence"};self.data.events[v.id]=nil;self.data.signups[v.id]=nil;self.data.public[v.id]=nil;if not v.outside then count=count-1;total=total-sizes[v.id] end end
 end
 self.cacheFull=total>16777216 or count>100;self.cacheBytes=total
end
