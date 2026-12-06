local R=MortoizesRaidHelper
function R:LinkOpenNative()
 if self.nativeActive or #self.nativeQueue>0 or not self:NativeReady() then return self:Result(false,"NATIVE_BUSY") end
 local info=self:NativeInfo();if not info or info.calendarType~="GUILD_EVENT" or not info.editable or not self:CanOrganize() then return self:Result(false,"PERMISSION") end
 if info.marker or info.description:find("[MRH",1,true) then return self:Result(false,"MARKER_CONFLICT") end
 local e=self:NewEvent();e.creator=info.creator;e.title=info.title;e.start=self:Copy(info.start);e.invite=self:AddMinutes(e.start,-self.profile.inviteMinutes);e.deadline=self:AddMinutes(e.start,-self.profile.deadlineMinutes);e.description=info.description;e.nativeLinkFingerprint=self:Digest(info)
 self:OpenEventEditor(e);return self:Result(true,nil,e)
end

function R:RecoverNative(id,callback)
 local journal=self.db.journal[id];local e=journal and journal.event or self.data.events[id];if not e then return self:Result(false,"EVENT_MISSING") end
 if journal and journal.kind=="delete" then self:NativeConfirmDeleted(e,function(ok,why)
  if ok then self:FinishEventDeletion(e,true) elseif why=="NATIVE_EVENT_STILL_EXISTS" then self.db.journal[id]=nil end
  if callback then callback(ok,why) end
 end);return self:Result(true,"QUEUED") end
 local function recovered(ok,why,info)
  if ok and info then e.nativeRecord=self:NativeRecordKey(info) end
  local current=self.data.events[id]
  if ok and journal and journal.frozenBase and (current and current.revision or nil)~=journal.baseRevision then if callback then callback(false,"CONFLICT") end;return end
  if ok and journal and (not self:CanOrganize(e,nil,true) or e.coordinator~=self.name) then if callback then callback(false,"PERMISSION") end;return end
  if ok and journal and journal.expectedProjection and self:Digest(self:NativeProjection(info))~=self:Digest(journal.expectedProjection) then
   self:NativeTrace("mismatch:"..self:NativeProjectionMismatch(journal.expectedProjection,self:NativeProjection(info)),"NATIVE_EVENT_CHANGED")
   local unchanged=journal.beforeProjection and self:Digest(self:NativeProjection(info))==self:Digest(journal.beforeProjection)
   if unchanged then self.db.journal[id]=nil;self.db.nativeOperations[id]={scope=self.scope,kind=journal.kind,status="NOT_APPLIED",operationID=journal.operationID} end
   if callback then callback(false,unchanged and "NATIVE_NOT_APPLIED" or "NATIVE_EVENT_CHANGED",info) end;return
  end
  if ok and journal and journal.kind~="publication" and journal.kind~="anchor" and journal.kind~="transfer" and self:NativeHeaderChanged(e,info) then
   local current=self.data.events[id]
   if current and not self:NativeHeaderChanged(current,info) and info.marker.epoch==current.epoch and info.marker.publicDigest==current.publicDigest then self.db.journal[id]=nil;why="NATIVE_NOT_APPLIED" else why="NATIVE_EVENT_CHANGED" end
   if callback then callback(false,why,info) end;return
  end
  if ok and info.marker.epoch==e.epoch and info.marker.publicDigest==e.publicDigest then
   if journal and journal.kind~="publication" then self.data.events[id]=self:Copy(e);self.data.signups[id]=self.data.signups[id] or {};self.db.journal[id]=nil;self.db.localEventDrafts[id]=nil;self:Send("EVENT_COMMIT",e,"GUILD");self:ScheduleReminders();self:Changed() end
  end;if callback then callback(ok,why,info) end
 end
 if journal and journal.kind=="create" then self:NativeEnqueue({kind="recoverCreate",event=self:Copy(e),callback=recovered}) else self:NativeVerify(e,recovered) end;return self:Result(true,"QUEUED")
end

function R:PreviewNativeRestore(id,callback)
 local e=self.data and self.data.events[id]
 if not e or not self:CanOrganize(e,nil,true) or e.coordinator~=self.name then callback(self:Result(false,"PERMISSION"));return end
 local scope=self.scope;local base=e.revision;local tomb=self:Digest(self.data.tombstones[id] or {})
 self:NativeVerify(e,function(ok,why,info)
  if not ok then callback(R:Result(false,why));return end
  local current=R.scope==scope and R.data.events[id]
  if not current or current.revision~=base or R:Digest(R.data.tombstones[id] or {})~=tomb then callback(R:Result(false,"CONFLICT"));return end
  if info.marker.epoch~=current.epoch or info.marker.coordinator~=current.coordinator or info.marker.bindingEpoch~=(current.bindingEpoch or 1) then callback(R:Result(false,"MARKER_CONFLICT"));return end
  local restored=R:Copy(current);local delta=R:Civil(info.start)-R:Civil(current.start)
  restored.title=R:Literal(info.title);R:AdoptNativeDescription(restored,info);restored.start=R:Copy(info.start)
  for _,key in ipairs({"invite","deadline","finish"}) do if restored[key] then restored[key]=R:AddMinutes(restored[key],delta) end end
  restored.epoch=R:Revision(math.max(current.epoch,info.marker.epoch));restored.bindingEpoch=R:Revision(math.max(current.bindingEpoch or 1,info.marker.bindingEpoch or 1));restored.revision=R:Revision(current.revision)
  restored.state="published";restored.signupState=info.locked and "closed" or "open";restored.reconfirm=true;restored.requireReconfirmRevision=restored.revision
  restored.compNeedsReview=(current.publishedRevision or 0)>0 or nil
  callback(R:Result(true,nil,{event=restored,scope=scope,baseRevision=base,tombDigest=tomb,fingerprint=R:Digest(R:NativeProjection(info))}))
 end)
end
function R:RestoreNativeEvent(preview,callback)
 local e=preview and preview.event;local old=e and self.data and self.data.events[e.id]
 if not old or preview.scope~=self.scope or old.revision~=preview.baseRevision or self:Digest(self.data.tombstones[e.id] or {})~=preview.tombDigest then return self:Result(false,"CONFLICT") end
 if not self:CanOrganize(old,nil,true) or old.coordinator~=self.name then return self:Result(false,"PERMISSION") end
 local valid,why=self:ValidateEvent(e,true);if not valid then return self:Result(false,why) end
 local key=self.scope..":"..e.id;local quarantine=self.db.nativeQuarantine[key] or {scope=self.scope,eventID=e.id}
 quarantine.previousJournal=self:Copy(self.db.journal[e.id]);quarantine.previousFence=self:Copy(self.data.tombstones[e.id]);self.db.nativeQuarantine[key]=quarantine
 self.db.journal[e.id]=nil;local restored=self:Copy(e);restored.nativeRestoreFingerprint=preview.fingerprint;local scope=self.scope
 self:NativeWrite("restore",restored,function(ok,code)
  if ok and R.scope==scope then
   R.data.events[e.id]=R:PublicEvent(restored);R.data.tombstones[e.id]=nil;R.db.nativeQuarantine[key]=nil
   R.db.nativeHidden[key]=nil;R:Send("EVENT_RESTORE",{event=R:PublicEvent(restored)},"GUILD");R:Changed()
  elseif not R.db.journal[e.id] then R.db.journal[e.id]=R:Copy(quarantine.previousJournal) end
  if callback then callback(ok,code) end
 end);return self:Result(true,"QUEUED")
end
function R:ReceiveEventRestore(payload,sender)
 local e=type(payload)=="table" and payload.event;local old=type(e)=="table" and self.data.events[e.id]
 if not old or not self:ValidateEvent(e,true) or e.epoch<=old.epoch or (e.bindingEpoch or 1)<=(old.bindingEpoch or 1) or e.creator~=old.creator or e.coordinator~=old.coordinator or self:NameKey(sender)~=self:NameKey(old.coordinator) or not self:CanOrganize(old,sender,true) then return false end
 local base=old.revision;local scope=self.scope
 self:NativeVerify(e,function(ok,why,info)
  local current=R.scope==scope and R.data.events[e.id]
  if not ok or not current or current.revision~=base or info.marker.epoch~=e.epoch or info.marker.bindingEpoch~=e.bindingEpoch or info.marker.coordinator~=e.coordinator or R:NativeHeaderChanged(e,info) then return end
  R.data.events[e.id]=R:PublicEvent(e);R.data.tombstones[e.id]=nil;R.db.nativeQuarantine[scope..":"..e.id]=nil;R.db.nativeHidden[scope..":"..e.id]=nil
  R:Send("GET",{eventID=e.id,projection="signups"},"WHISPER",e.coordinator);R:Changed()
 end,sender);return true
end
function R:HideMissingLocally(id,hidden)
 local key=self.scope..":"..id
 if not self.data.events[id] or not self.db.nativeQuarantine[key] then return self:Result(false,"EVENT_MISSING") end
 self.db.nativeHidden[key]=hidden and true or nil
 if not hidden and self.db.nativeQuarantine[key].reason=="NATIVE_FOUND" then self.db.nativeQuarantine[key]=nil end
 self:Changed();return self:Result(true)
end
function R:NativeFound(id)
 local key=self.scope..":"..id;local q=self.db.nativeQuarantine[key]
 if q and (q.reason=="NATIVE_MISSING_UNCONFIRMED" or q.reason=="NATIVE_FOUND") then
  if self.db.nativeHidden[key] then q.reason="NATIVE_FOUND" else self.db.nativeQuarantine[key]=nil end
 end
end

function R:NativeConfirmDeleted(e,callback,authorizedDelete)
 if not self:NativeReady() then callback(false,"NATIVE_MISSING");return end
 local operation=authorizedDelete or self.db.nativeOperations[e.id]
 if not operation or operation.status~="SUBMITTED" and operation.status~="VERIFIED" or not operation.pendingCleared or operation.kind~="delete" or operation.scope~=self.scope or operation.epoch~=e.epoch or operation.bindingEpoch~=(e.bindingEpoch or 1) then operation=nil end
 self:NativeEnqueue({kind="verifyDeleted",event=self:Copy(e),callback=callback,authorizedDelete=operation})
end

function R:PreviewNativeReconcile(e,callback)
 e=self.data.events[e.id] or e
 if not self:Coordinator(e) or self.db.journal[e.id] then callback(self:Result(false,"PERMISSION"));return end
 self:NativeVerify(e,function(ok,why,info)
  if not ok then callback(R:Result(false,why));return end
  if not R:NativeHeaderChanged(e,info) then callback(R:Result(false,"NO_NATIVE_CHANGES"));return end
  local nextEvent=R:Copy(e);local delta=R:Civil(info.start)-R:Civil(e.start)
  nextEvent.start=R:Copy(info.start);nextEvent.title=e.state=="cancelled" and e.title or R:Literal(info.title);R:AdoptNativeDescription(nextEvent,info);nextEvent.nativeRecord=R:NativeRecordKey(info);nextEvent.signupState=info.locked and "closed" or "open"
  for _,k in ipairs({"invite","deadline","finish"}) do if nextEvent[k] then nextEvent[k]=R:AddMinutes(nextEvent[k],delta) end end
  local valid,code=R:ValidateEvent(nextEvent,true);if not valid then callback(R:Result(false,code));return end
  callback(R:Result(true,nil,{event=nextEvent,baseRevision=e.revision,fingerprint=R:Digest(info)}))
 end)
end

function R:ApplyNativeReconcile(preview,callback)
 local e=self.data.events[preview.event.id]
 if not e or not self:Coordinator(e) or e.revision~=preview.baseRevision or self.db.journal[e.id] then return self:Result(false,"CONFLICT") end
 self:NativeVerify(e,function(ok,why,info)
  if not ok or self:Digest(info)~=preview.fingerprint or R.data.events[e.id].revision~=preview.baseRevision then if callback then callback(false,why or "CONFLICT") end;return end
  local nextEvent=self:PublicEvent(preview.event);nextEvent.revision=self:Revision(e.revision);nextEvent.requireReconfirmRevision=nextEvent.revision;nextEvent.reconfirm=true;nextEvent.compNeedsReview=(e.publishedRevision or 0)>0 or nil
  self.data.events[e.id]=nextEvent;self.db.authority[e.id].nativeChanged=nil;self:Send("EVENT_COMMIT",nextEvent,"GUILD");self:ScheduleReminders();self:Changed();if callback then callback(true) end
 end);return self:Result(true,"QUEUED")
end

function R:DiscoverCalendar(callback)
 if not self:NativeReady() or self:NativeUIBusy() then return self:Result(false,"NATIVE_BUSY") end
 self:NativeEnqueue({kind="discoverList",scope=self.scope,callback=function(ok,why)if ok then R:DiscoverCalendarList(callback) elseif callback then callback(false,why) end end});return self:Result(true,"QUEUED")
end

function R:DiscoverCalendarList(callback)
 local now=self:ServerDate();local month,year=CalendarGetMonth(0);local list={}
 for delta=-self.profile.retentionPast,self.profile.retentionFuture do local t=self:AddMinutes(now,delta*1440);local offset=(t.year-year)*12+t.month-month
  for i=1,CalendarGetNumDayEvents(offset,t.day) do local title,_,_,kind=CalendarGetDayEvent(offset,t.day,i);if kind=="GUILD_EVENT" or kind=="GUILD" then list[#list+1]={offset=offset,day=t.day,index=i,title=title,date=t} end end
 end
 -- Discovery reads are serialized alongside writes and never claim event metadata without its coordinator.
 local index=0;local function nextEvent()
  index=index+1;local loc=list[index];if not loc then self:Changed();if callback then callback(true) end;return end
  self:NativeEnqueue({kind="discover",locator=loc,scope=self.scope,callback=function(ok,_,info)
   local marker=ok and info and info.marker
   if marker then local old=self.db.authority[marker.id];local conflict=old and old.date and old.epoch==marker.epoch and old.coordinator~=marker.coordinator
    self.db.authority[marker.id]={verified=not conflict,conflict=conflict,scope=self.scope,epoch=marker.epoch,coordinator=marker.coordinator,creator=info.creator,publicDigest=marker.publicDigest,publishedRevision=marker.publishedRevision,date=info.start,locator=loc,checked=self:Now()}
    local journal=self.db.journal[marker.id]
    if marker.coordinator==self.name and journal and journal.kind=="create" and journal.scope==self.scope and journal.event and journal.event.creator==info.creator then
     self:RecoverNative(marker.id,function()R:Changed();nextEvent()end);return
    elseif self:Member(marker.coordinator) and marker.coordinator~=self.name then self:Send("GET",{eventID=marker.id,projection="event"},"WHISPER",marker.coordinator) end
   end;nextEvent()
  end})
 end;nextEvent();return self:Result(true,"QUEUED")
end
function R:PreviewOpenNativeRelink(id)
 local old=self.data.events[id];local info=self:NativeInfo()
 if self.nativeActive or #self.nativeQueue>0 then return self:Result(false,"NATIVE_BUSY") end
 if not old or self:IsEventDeleted(id) or old.coordinator~=self.name or not self:CanOrganize(old,nil,true) then return self:Result(false,"PERMISSION") end
 if not info or not info.editable or info.calendarType~="GUILD_EVENT" or self:NameKey(info.creator)~=self:NameKey(old.creator) then return self:Result(false,"PERMISSION") end
 if CalendarEventHaveSettingsChanged and CalendarEventHaveSettingsChanged() then return self:Result(false,"NATIVE_UNSAVED_EDITOR") end
 if info.legacyMarker and info.marker.id~=id then return self:Result(false,"NATIVE_RECORD_AMBIGUOUS") end
 local key=self:NativeRecordKey(info)
 for other,event in pairs(self.data.events) do if other~=id and event.nativeRecord==key and not self:IsEventDeleted(other) then return self:Result(false,"NATIVE_RECORD_AMBIGUOUS") end end
 local event=self:Copy(old);local delta=self:Civil(info.start)-self:Civil(old.start)
 event.title=self:Literal(info.title);event.start=self:Copy(info.start);event.nativeRecord=key;self:AdoptNativeDescription(event,info)
 event.bindingEpoch=self:Revision(old.bindingEpoch or 1);event.revision=self:Revision(old.revision);event.reconfirm=true;event.requireReconfirmRevision=event.revision;event.compNeedsReview=(old.publishedRevision or 0)>0 or nil;event.signupState=info.locked and "closed" or "open"
 for _,name in ipairs({"invite","deadline","finish"}) do if event[name] then event[name]=self:AddMinutes(event[name],delta) end end
 local instance=self:NativeInstanceProjection(event);if instance and (instance.eventType~=info.eventType or instance.texture and instance.texture~=info.texture) then return self:Result(false,"NATIVE_INSTANCE_MISSING") end
 local valid,why=self:ValidateEvent(event,true);if not valid then return self:Result(false,why) end
 return self:Result(true,nil,{event=event,baseRevision=old.revision,scope=self.scope,fingerprint=self:Digest(self:NativeProjection(info))})
end
function R:ApplyOpenNativeRelink(preview,callback)
 local e=preview and preview.event;local old=e and self.data.events[e.id]
 if not old or preview.scope~=self.scope or old.revision~=preview.baseRevision or e.coordinator~=self.name or not self:CanOrganize(old,nil,true) then return self:Result(false,"CONFLICT") end
 self:NativeEnqueue({kind="relink",event=self:Copy(e),frozenBase=true,baseRevision=old.revision,restoreFingerprint=preview.fingerprint,callback=function(ok,why,info)
  if ok and R.scope==preview.scope then
   e.nativeRecord=R:NativeRecordKey(info);R.data.events[e.id]=R:PublicEvent(e);R.db.nativeQuarantine[R.scope..":"..e.id]=nil;R.db.nativeHidden[R.scope..":"..e.id]=nil;R:Send("EVENT_COMMIT",R:PublicEvent(e),"GUILD");R:Changed()
  end
  if callback then callback(ok,why) end
 end});return self:Result(true,"QUEUED")
end

