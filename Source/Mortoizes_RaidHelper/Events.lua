local R=MortoizesRaidHelper
R.capacities={ICC={10,25},RS={10,25},NAXX={10,25},OS={10,25},EOE={10,25},ULDUAR={10,25},TOC={10,25},ONY={10,25},VOA={10,25},KARA={10},ZA={10},AQ20={20},MC={40},BWL={40},AQ40={40},OTHER={10,20,25,40}}
R.eventFields={"id","scope","creator","coordinator","epoch","bindingEpoch","nativeRecord","revision","title","instance","capacity","difficulty","goal","start","finish","invite","deadline","minimumLevel","waitlist","description","calendarDescription","meeting","organizers","publishers","signupState","state","reconfirm","requireReconfirmRevision","compNeedsReview","referenceID","referenceVersion","publishedRevision","publicDigest"}
function R:PublicEvent(e)local record=self:Pick(e,self.eventFields);for _,key in ipairs({"title","goal","description","calendarDescription","meeting"}) do record[key]=self:Literal(record[key]) end;return record end
function R:IsEventDeleted(id)local t=self.data and self.data.tombstones and self.data.tombstones[id];return t and t.kind=="delete" end
function R:FinishEventDeletion(e,announce)
 local proof=self.db.nativeOperations[e.id]
 if not proof or not proof.pendingCleared or proof.scope~=self.scope or proof.status~="VERIFIED" or proof.kind~="delete" or proof.epoch~=e.epoch or proof.bindingEpoch~=(e.bindingEpoch or 1) then return false end
 local current=self.data.events[e.id];if not current or current.epoch~=e.epoch or current.revision>=e.revision then return false end
 local archived=self:PublicEvent(current);archived.state="archived";archived.signupState="closed";archived.revision=e.revision
 self.data.events[e.id]=archived;self.data.tombstones[e.id]={kind="delete",epoch=e.epoch,revision=e.revision,coordinator=e.coordinator,creator=e.creator,bindingEpoch=e.bindingEpoch or 1,at=self:ServerNow()}
 self.db.journal[e.id]=nil;self.db.authority[e.id]=nil;self.db.localEventDrafts[e.id]=nil
 for _,item in pairs(self.outbox or {}) do if item.request.eventID==e.id and item.state~="ack" then item.state="rejected";item.error="EVENT_DELETED";self.jobs["retry:"..item.request.operationID]=nil end end
 if announce then self:Send("EVENT_DELETE",{event=archived,proof=self:PublicDeleteProof(e.id)},"GUILD") end
 if self.selectedID==e.id then self.selectedID=nil end
 for _,name in ipairs({"Signup","SignupBuild","Publish","Pending","Coordination","Guest"}) do local f=self.windows[name];if f and f.event and f.event.id==e.id then f.dirty=nil;f:Hide() end end
 self:ScheduleReminders();self:Changed();return true
end
function R:DeleteEvent(e,callback)
 local current=self.data.events[e.id]
 if self:IsEventDeleted(e.id) then return self:Result(false,"EVENT_DELETED") end
 if not current or current.revision~=e.revision then return self:Result(false,"CONFLICT") end
 local denied=self:OrganizerError(current);if denied then return self:Result(false,denied) end
 local removed=self:Copy(current);removed.revision=self:Revision(current.revision)
 self:NativeWrite("delete",removed,function(ok,why)if ok then self:FinishEventDeletion(removed,true) end;if callback then callback(ok,why) end end)
 return self:Result(true,"QUEUED")
end
function R:RefreshNativeEvent(e,callback)
 local current=e and self.data and self.data.events[e.id]
 if not current or current.scope~=self.scope or not self:Member(self.name) then return self:Result(false,"EVENT_SCOPE") end
 if not self:NativeReady() then return self:Result(false,"NATIVE_MISSING") end
 if self:IsEventDeleted(e.id) then return self:Result(false,"EVENT_DELETED") end
 local base=current.revision;local epoch=current.epoch;local scope=self.scope
 self.status=self:T("Refreshing native Calendar...","Natív naptár frissítése...");self:Changed()
 self:NativeEnqueue({kind="inspect",event=self:Copy(current),callback=function(ok,why,info)
  local latest=R.scope==scope and R.data.events[current.id]
  if not latest or latest.revision~=base or latest.epoch~=epoch then if callback then callback(false,"CONFLICT") end;return end
  if ok then R:NativeFound(current.id) end
  if why=="NATIVE_MISSING_UNCONFIRMED" then
   R.db.nativeQuarantine[R.scope..":"..current.id]={scope=R.scope,eventID=current.id,reason=why,at=R:ServerNow()}
   R:Notice(R:ErrorText(why));if callback then callback(false,why) end
  elseif ok and R.db.journal[current.id] then
   local journal=R.db.journal[current.id]
   local function done(success,code)R:Notice(success and R:T("Native result reconciled.","Natív eredmény egyeztetve.") or R:ErrorText(code));if callback then callback(success,code) end end
   if journal.kind=="publication" then R:RecoverPublication(current.id,done) else R:RecoverNative(current.id,done) end
  else R:Notice(ok and (R:NativeHeaderChanged(latest,info) and R:T("Native event found; its changes need review in Coordination.","A natív esemény megvan; változásai a Koordináció alatt egyeztethetők.") or R:T("Native Calendar refreshed.","Natív naptár frissítve.")) or R:ErrorText(why));if callback then callback(ok,why,info) end end
 end});return self:Result(true,"QUEUED")
end
function R:RefreshCurrentCalendar(event)
 self:RefreshRoster();local e=event or self:SelectedEvent()
 if e then local r=self:RefreshNativeEvent(e);if not r.ok then self:Notice(r.userMessage) end;return r end
 self:RequestSync(true);self:Notice(self:T("Refreshing native Calendar...","Natív naptár frissítése..."));local result=self:DiscoverCalendar(function(ok,why)R:Notice(ok and R:T("Native Calendar refreshed.","Natív naptár frissítve.") or R:ErrorText(why))end);if not result.ok then self:Notice(result.userMessage) end;return result
end
function R:NewEvent()
 local now=self:ServerDate();if not now then return nil,"NATIVE_NOT_READY" end
 local start=self:AddMinutes(now,1440);start.hour=20;start.minute=0
 return {id=self:NextID("e"),scope=self.scope,creator=self.name,coordinator=self.name,epoch=1,bindingEpoch=1,revision=0,title="",instance="ICC",capacity=25,difficulty="Normal",goal="",start=start,invite=self:AddMinutes(start,-self.profile.inviteMinutes),deadline=self:AddMinutes(start,-self.profile.deadlineMinutes),minimumLevel=80,waitlist=true,description="",meeting="",organizers={self.name},publishers={self.name},signupState="open",state="localDraft",publishedRevision=0}
end
function R:ValidateEvent(e,pastAllowed)
 if type(e)~="table" or type(e.id)~="string" or #e.id>48 or not e.id:match("^[%w%-_]+$") or e.scope~=self.scope then return false,"EVENT_SCOPE" end
 if e.bindingEpoch~=nil and (not self:Revision(e.bindingEpoch) or e.bindingEpoch<1) then return false,"EVENT_BINDING" end
 for field,limit in pairs({title=80,goal=160,description=1024,meeting=120}) do if not self:ValidText(e[field],limit) then return false,"FIELD_"..field end end
 if e.calendarDescription~=nil and not self:ValidText(e.calendarDescription,255) then return false,"FIELD_description" end
 if e.nativeRecord~=nil and (type(e.nativeRecord)~="string" or #e.nativeRecord~=64 or not e.nativeRecord:match("^%x+$")) then return false,"EVENT_BINDING" end
 if #e.title==0 or not self:ValidDate(e.start) or not self:ValidDate(e.invite) or not self:ValidDate(e.deadline) then return false,"DATE" end
 if not ({localDraft=true,publishing=true,published=true,cancelled=true,archived=true})[e.state] or not ({open=true,closed=true})[e.signupState] or type(e.waitlist)~="boolean" then return false,"EVENT_STATE" end
 local start=self:Civil(e.start);if (not pastAllowed and self:ServerNow() and start<=self:ServerNow()) or self:Civil(e.invite)>start or self:Civil(e.deadline)>start then return false,"TIME_ORDER" end
 if e.finish and (not self:ValidDate(e.finish) or self:Civil(e.finish)<=start or self:Civil(e.finish)-start>1440) then return false,"END_TIME" end
 local size=false;for _,n in ipairs(self.capacities[e.instance] or {}) do if n==e.capacity then size=true end end
 if not size or not ({Normal=true,Heroic=true,Mixed=true,Custom=true})[e.difficulty] then return false,"CAPACITY_DIFFICULTY" end
 if not pastAllowed and not self.data.events[e.id] and self:ServerNow() and (self:Civil(e.invite)<self:ServerNow() or self:Civil(e.deadline)<self:ServerNow()) then return false,"PAST_DEFAULT_TIME" end
 if type(e.minimumLevel)~="number" or e.minimumLevel%1~=0 or e.minimumLevel<0 or e.minimumLevel>80 then return false,"LEVEL" end
 if type(e.organizers)~="table" or #e.organizers>20 then return false,"ORGANIZERS" end
 for _,name in ipairs(e.organizers) do if not self:Member(name) then return false,"ORGANIZERS" end end
 if not self:Dense(e.publishers or {e.creator},20) then return false,"PUBLISHERS" end
 for _,name in ipairs(e.publishers or {e.creator}) do if not self:Member(name) then return false,"PUBLISHERS" end end
 for _,k in ipairs({"epoch","revision","publishedRevision"}) do if not self:Revision(e[k] or 0) then return false,"REVISION" end end
 return true
end
function R:SaveLocalEvent(e)self.db.localEventDrafts[e.id]=self:Copy(e);return self:Result(true,nil,e)end
function R:CommitEvent(e,callback)
 if self:IsEventDeleted(e.id) then return self:Result(false,"EVENT_DELETED") end
 e=self:Copy(e);for _,key in ipairs({"title","goal","description","meeting"}) do e[key]=self:Literal(e[key]) end
 if not self:CanOrganize(e) then return self:Result(false,"PERMISSION") end
 local old=self.data.events[e.id];if old and (old.revision~=e.revision or not self:Coordinator(old)) then return self:Result(false,"CONFLICT") end
 if not old or old.description~=e.description then e.calendarDescription=nil end
 if not old and not self:CanAnnounce() then return self:Result(false,"PERMISSION") end
 if old and old.state=="cancelled" then return self:Result(false,"CANCELLED") end
 if old and old.state=="archived" then return self:Result(false,"ARCHIVED") end
 local ok,why=self:ValidateEvent(e);if not ok then return self:Result(false,why) end
 local nextEvent=self:PublicEvent(e);nextEvent.revision=self:Revision(e.revision);nextEvent.state="published"
 if old then nextEvent.publishedRevision=old.publishedRevision;nextEvent.publicDigest=old.publicDigest;nextEvent.coordinator=old.coordinator;nextEvent.creator=old.creator;nextEvent.epoch=old.epoch end
 if old and self:Civil(old.start)~=self:Civil(e.start) then nextEvent.reconfirm=true end
 if old and (old.minimumLevel~=e.minimumLevel or old.capacity~=e.capacity or old.instance~=e.instance or old.difficulty~=e.difficulty or self:Civil(old.start)~=self:Civil(e.start)) then nextEvent.requireReconfirmRevision=nextEvent.revision;nextEvent.reconfirm=true end
 if old and (old.publishedRevision or 0)>0 and (old.capacity~=e.capacity or old.instance~=e.instance or old.difficulty~=e.difficulty or self:Civil(old.start)~=self:Civil(e.start)) then nextEvent.compNeedsReview=true end
 self:SaveLocalEvent(e)
 nextEvent.nativeLinkFingerprint=e.nativeLinkFingerprint
 self:NativeWrite(old and "update" or e.nativeLinkFingerprint and "link" or "create",nextEvent,function(success,code)
  if success then nextEvent=self:PublicEvent(nextEvent);self.data.events[e.id]=nextEvent;self.data.signups[e.id]=self.data.signups[e.id] or {};self.db.localEventDrafts[e.id]=nil;self:Send("EVENT_COMMIT",nextEvent,"GUILD");self:ScheduleReminders();self:Changed() end
  if callback then callback(success,code) end
 end)
 return self:Result(true,"QUEUED")
end
function R:ArchiveEvent(e)
 e=self.data.events[e.id] or e
 if not self:Coordinator(e) then return self:Result(false,"PERMISSION") end
 if e.state=="archived" then return self:Result(true) end
 if e.state~="cancelled" and (self:ServerNow() or 0)<self:Civil(e.finish or e.start) then return self:Result(false,"EVENT_NOT_FINISHED") end
 local base=e.revision;self:NativeVerify(e,function(ok)
  local current=self.data.events[e.id];if not ok or not current or current.revision~=base or not self:Coordinator(current) then return end
  local archived=self:Copy(current);archived.state="archived";archived.signupState="closed";archived.revision=self:Revision(base);self.data.events[e.id]=archived;self:Send("EVENT_COMMIT",self:PublicEvent(archived),"GUILD");self:Changed()
 end);return self:Result(true,"QUEUED")
end
function R:RepeatEvents(e,count,callback)
 if count~=1 and count~=4 and count~=8 then return self:Result(false,"REPEAT_COUNT") end
 local result={completed={},failed={},pending={}};local i=1
 local function step()
  if i>count then if callback then callback(result) end;return end
  local copy=self:Copy(e);if i>1 then copy.id=self:NextID("e");copy.creator=self.name;copy.nativeLinkFingerprint=nil;copy.revision=0;copy.publishedRevision=0;copy.publicDigest=nil end
  for _,k in ipairs({"start","finish","invite","deadline"}) do if copy[k] then copy[k]=self:AddMinutes(copy[k],(i-1)*10080) end end
  local id=copy.id;local queued=self:CommitEvent(copy,function(ok,why)
   if ok then result.completed[#result.completed+1]=id;i=i+1;step() else result.failed[#result.failed+1]={id=id,code=why};for n=i+1,count do result.pending[#result.pending+1]=n end;if callback then callback(result) end end
  end)
  if not queued.ok then result.failed[#result.failed+1]={id=id,code=queued.errorCode};if callback then callback(result) end end
 end;step();return self:Result(true,nil,result)
end
function R:CancelEvent(e,callback)
 local current=self.data.events[e.id];if current and current.revision~=e.revision then return self:Result(false,"CONFLICT") end;e=current or e
 if not current then return self:Result(false,"EVENT_MISSING") end
 local denied=self:OrganizerError(e);if denied then return self:Result(false,denied) end
 if e.state=="archived" then return self:Result(false,"ARCHIVED") end
 if e.state=="cancelled" then if callback then callback(true) end;return self:Result(true) end
 local c=self:Copy(e);c.state="cancelled";c.signupState="closed";c.revision=self:Revision(e.revision)
 self:NativeWrite("cancel",c,function(ok,why)
  if ok then self.data.events[e.id]=c;self.data.tombstones[e.id]={epoch=c.epoch,revision=c.revision,kind="cancel"};self:Send("CANCEL",c,"GUILD");self:Changed() end;if callback then callback(ok,why) end
 end);return self:Result(true,"QUEUED")
end
function R:TransferCoordinator(e,name)
 local current=self.data.events[e.id];if current and current.revision~=e.revision then return self:Result(false,"CONFLICT") end;e=current or e
 if not self:CanOrganize(e) or not self:CanOrganize(e,name) then return self:Result(false,"PERMISSION") end
 local c=self:Copy(e);c.coordinator=name;c.epoch=self:Revision(e.epoch);c.revision=self:Revision(e.revision)
 self:NativeWrite("transfer",c,function(ok,why)if ok then self.data.events[e.id]=c;self:PrivateState(c);self:Send("EVENT_COMMIT",c,"GUILD") end;self:Notice(ok and self:T("Coordinator transferred. Review the last known private branch before continuing.","Koordinátor átadva. Folytatás előtt ellenőrizd az utolsó ismert privát ágat.") or self:ErrorText(why)) end);return self:Result(true,"QUEUED")
end
function R:EventList(query,own)
 local out={};query=tostring(query or ""):lower();local key=self:NameKey(self.name)
 for id,e in pairs(self.data and self.data.events or {}) do local mine=false
  if own then for _,s in pairs(self.data.signups[id] or {}) do if s.characters and s.characters[key] or s.origin==self.name then mine=true;break end end end
  if not self:IsEventDeleted(id) and not self.db.nativeHidden[self.scope..":"..id] and (not own or mine) and (query=="" or (e.title.." "..e.instance):lower():find(query,1,true)) then out[#out+1]=e end
 end;table.sort(out,function(a,b)local aa,bb=self:Civil(a.start),self:Civil(b.start);if aa==bb then return a.id<b.id end;return aa<bb end);return out
end

function R:PublicDeleteProof(id)
 local proof=self.db.nativeOperations[id]
 local event=self.data and self.data.events[id]
 if not proof or not proof.pendingCleared or not event or proof.scope~=self.scope or proof.epoch~=event.epoch or proof.bindingEpoch~=(event.bindingEpoch or 1) or proof.kind~="delete" or proof.status~="VERIFIED" then return nil end
 return self:Pick(proof,{"scope","kind","status","epoch","bindingEpoch","operationID","pendingCleared"})
end
