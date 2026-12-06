local R=MortoizesRaidHelper
function R:NativeUIBusy()
 for _,key in ipairs({"CalendarCreateEventFrame","CalendarViewEventFrame"}) do local f=_G[key];if f and (f.IsVisible and f:IsVisible() or not f.IsVisible and f:IsShown()) then return key end end
end

function R:NativeTimeout(j)
 self:Later("nativeTimeout",12,function()if R.nativeActive==j then R:NativeFinish(false,j.written and "NATIVE_UNCERTAIN" or j.phase=="waitingAPI" and "NATIVE_PENDING" or "NATIVE_UNCERTAIN") end end)
end

function R:NativeAwaitClick(j)
 if self.nativeActive~=j or j.phase=="awaitingClick" then return end
 j.resumePhase=j.phase;j.readyFingerprint=self:NativeInfo() and self:Digest(self:NativeInfo()) or nil
 if not j.frozenBase then j.baseRevision=self.data.events[j.event.id] and self.data.events[j.event.id].revision end
 j.phase="awaitingClick";self.jobs.nativeTimeout=nil;self.jobs.nativeRead=nil
 local f=self.windows.NativeCommit
 if not f then
  f=self:Window("NativeCommit",self:T("Save to Calendar","Mentés a naptárba"),560,280)
  f.message=self:Label(f,"",16,50,f:GetWidth()-32);f.message:SetHeight(130)
  f.confirm=self:Button(f,self:T("Save to Calendar","Mentés a naptárba"),16,210,310,function()R:NativeResumeClick(f.job)end)
  f.cancel=self:Button(f,self:T("Cancel","Mégse"),342,210,200,function()if R.nativeActive==f.job then R:NativeFinish(false,"NATIVE_CANCELLED") end end)
  f.close:SetScript("OnClick",function()R:UserAction(function()if R.nativeActive==f.job then R:NativeFinish(false,"NATIVE_CANCELLED") end end)end)
  f:HookScript("OnHide",function()if not f.mrhClosing and R.nativeActive==f.job then R:NativeFinish(false,"NATIVE_CANCELLED") end end)
 end
 local deleting=j.kind=="delete";f.title:SetText(deleting and self:T("Delete announced raid","Meghirdetett raid törlése") or self:T("Save to Calendar","Mentés a naptárba"));f.confirm:SetText(deleting and self:T("Delete raid","Raid törlése") or self:T("Save to Calendar","Mentés a naptárba"))
 f.job=j;f.message:SetText(j.event.title.."\n"..self:DateText(j.event.start).."\n\n"..(deleting and self:T("Remove this raid from the native Calendar and MRH? Signup history and saved MRC plans are kept locally. This cannot be undone.","Törlöd ezt a raidet a natív naptárból és az MRH-ból? A jelentkezési előzmények és a mentett MRC-tervek helyben megmaradnak. A törlés nem vonható vissza.") or self:T("Each separate Calendar save needs a click. Your local draft is kept until the server confirms the save.","Az önálló naptármentésekhez külön kattintás kell. A helyi vázlat a szerver visszaigazolásáig megmarad.")));f:SetFrameStrata("FULLSCREEN_DIALOG");f:Show();f:Raise()
end

function R:NativeResumeClick(j)
 if not j or self.nativeActive~=j or j.phase~="awaitingClick" or (self.userActionDepth or 0)<1 then return false end
 if j.scope~=self.scope then self:NativeFinish(false,"EVENT_SCOPE");return false end
 if not self.profile.enabled or self:Combat() then self:NativeFinish(false,self:Combat() and "COMBAT" or "DISABLED");return false end
 if self:NativeUIBusy() and not j.ownsContext and j.kind~="link" then self:NativeFinish(false,"NATIVE_BUSY");return false end
 if j.readyFingerprint and self:Digest(self:NativeInfo())~=j.readyFingerprint then self:NativeFinish(false,"NATIVE_EVENT_CHANGED");return false end
 local current=self.data.events[j.event.id];local info=self:NativeInfo()
 if (current and current.revision or nil)~=j.baseRevision then self:NativeFinish(false,"CONFLICT");return false end
 local permitted=self:CanOrganize(current or j.event,nil,j.kind=="restore")
 if j.kind=="create" then permitted=permitted and not current and self:CanAnnounce() and CanEditGuildEvent and CanEditGuildEvent()
 elseif j.kind=="restore" then permitted=permitted and current and current.coordinator==self.name and info and info.editable
 elseif j.kind~="link" then permitted=permitted and current and (j.kind=="transfer" and self:CanOrganize(current) or self:Coordinator(current)) and info and info.editable
 else permitted=permitted and info and info.editable end
 if not permitted then self:NativeFinish(false,"PERMISSION");return false end
 if j.kind=="delete" and (not CalendarContextSelectEvent or not CalendarContextEventRemove) then self:NativeFinish(false,"NATIVE_MISSING");return false end
 local publication=self.db.journal[j.event.id]
 if j.kind=="anchor" and publication and publication.kind=="publication" then
  if not self:CanPublish(current,publication.snapshot.publishedBy) then self:NativeFinish(false,"PERMISSION");return false end
  local valid,why=self:ValidatePublic(current,publication.snapshot,not publication.snapshot.revoked);if not valid then self:NativeFinish(false,why);return false end
 end
 local f=self.windows.NativeCommit;f.mrhClosing=true;f:Hide();f.mrhClosing=nil;j.phase=j.resumePhase
 
 self:NativeApply(true);return true
end

function R:NativeEnqueue(job)
 if #self.nativeQueue>=32 then if job.callback then job.callback(false,"QUEUE_LIMIT") end;return end
 job.scope=self.scope;self.nativeQueue[#self.nativeQueue+1]=job;self:NativePump()
end

function R:NativePump()
 if self.nativeActive or #self.nativeQueue==0 or not self.profile.enabled or self:Combat() then return end
 local j=table.remove(self.nativeQueue,1);self.nativeActive=j;j.startedAt=self:Now();j.initialKind=j.kind
 if j.scope~=self.scope then self:NativeFinish(false,"EVENT_SCOPE");return end
 if not self:NativeReady() then self:NativeFinish(false,"NATIVE_MISSING");return end
 j.phase="acquiring";self:NativeTimeout(j)
 local function start()
  if self.nativeActive~=j then return end
  if self:NativeWait(j,start) then return end
  if j.kind=="relink" then
   local info=self:NativeInfo()
   if not info or self:Digest(self:NativeProjection(info))~=j.restoreFingerprint or CalendarEventHaveSettingsChanged and CalendarEventHaveSettingsChanged() then self:NativeFinish(false,"NATIVE_EVENT_CHANGED");return end
  end
  local acquired,why=self:NativeAcquire(j);if not acquired then self:NativeFinish(false,why or "NATIVE_BUSY");return end
  if j.kind=="link" then
   local info=self:NativeInfo();if not info or not info.editable or info.calendarType~="GUILD_EVENT" or info.marker or self:Digest(info)~=j.nativeFingerprint or not self:CanOrganize(j.event) then self:NativeFinish(false,"MARKER_CONFLICT");return end
   j.ownsContext=true;j.beforeProjection=self:NativeProjection(info);self:NativeApply()
  elseif j.kind=="discover" then self:NativeOpen(j.locator,"discover")
  elseif j.kind=="create" then
   self:NativeCreate(j)
  else self:NativeRefresh(j) end
 end
 start()
end
function R:NativeCreate(j)
 if not self:CanOrganize(j.event) or not CanEditGuildEvent or not CanEditGuildEvent() then self:NativeFinish(false,"PERMISSION");return end
 if not self:NativeInstanceProjection(j.event) then self:NativeFinish(false,"NATIVE_INSTANCE_MISSING");return end
 if not j.createChecked then
  local month,year=CalendarGetMonth(0);local date=j.event.start;local offset=(date.year-year)*12+date.month-month
  if CalendarGetNumDayEvents(offset,date.day)>0 then j.kind="preflightCreate";self:NativeFind(j.event);return end
 end
 self:NativeClose(j);j.kind="create"
 self.db.journal[j.event.id]={kind="create",event=self:Copy(j.event),phase="prepared",scope=self.scope}
 j.phase="creating";j.ownsContext=true
 if not self:NativeCall("CalendarNewGuildEvent") then self:NativeFinish(false,"NATIVE_API_ERROR");return end
 self:NativeApply()
end

function R:NativeRead()
 local j=self.nativeActive;if not j or j.scope~=self.scope then return end
 if j.phase=="awaitingClick" or j.phase=="refreshing" or j.phase=="waitingAPI" or j.phase=="submitted" or j.phase=="deleting" then return end
 if j.locator and not j.opened then return end
 if j.locator and CalendarGetEventIndex then local offset,day,index=CalendarGetEventIndex();if offset~=j.locator.offset or day~=j.locator.day or index~=j.locator.index then return end end
 local info=self:NativeInfo();if not info then return end
 if j.phase=="finding" then
  if j.kind=="preflightCreate" and info.calendarType=="GUILD_EVENT" and self:NameKey(info.creator)==self:NameKey(j.event.creator) and not self:NativeHeaderChanged(j.event,info) or j.kind~="preflightCreate" and info.marker and info.marker.id==j.event.id then j.matches[#j.matches+1]=self:Copy(j.locator) end
  self:NativeFindNext();return
 end
 if j.phase=="creating" then return end
 if j.phase=="discover" then self:NativeFinish(true,nil,info);return end
 local marker=info.marker;local e=j.event
 if not marker or marker.id~=e.id or self:NameKey(info.creator)~=self:NameKey(e.creator) or info.calendarType~="GUILD_EVENT" then self:NativeFinish(false,"MARKER_CONFLICT");return end
 if j.kind=="createdReadback" or j.kind=="writtenReadback" then
  if not j.expectedProjection or self:Digest(self:NativeProjection(info))~=self:Digest(j.expectedProjection) then
   self:NativeTrace("mismatch:"..self:NativeProjectionMismatch(j.expectedProjection,self:NativeProjection(info)),"NATIVE_EVENT_CHANGED")
   local unchanged=j.beforeProjection and self:Digest(self:NativeProjection(info))==self:Digest(j.beforeProjection)
   self:NativeFinish(false,unchanged and "NATIVE_NOT_APPLIED" or "NATIVE_EVENT_CHANGED");return
  end
  local current=self.data.events[e.id]
  if j.frozenBase and (current and current.revision or nil)~=j.baseRevision then self:NativeFinish(false,"CONFLICT");return end
  if not self:CanOrganize(current or e,nil,j.initialKind=="restore") then self:NativeFinish(false,"MRH_ORGANIZE_RIGHT");return end
  self:NativeRemember(e,info)
  self.db.nativeOperations[e.id]={scope=self.scope,kind=j.initialKind,status="VERIFIED",operationID=j.operationID,projection=self:Digest(j.expectedProjection),at=self:ServerNow()}
  if j.initialKind~="anchor" then self.db.journal[e.id]=nil end
  self:NativeFinish(true,nil,info);return
 end
 if j.phase=="selected" then
  -- OPEN and GetEventIndex were checked immediately above; list readers may
  -- have emitted harmless notifications before this fresh selected read.
  j.locator.generation=self.nativeGeneration or 0
  local old=self.db.authority[e.id]
  if old and old.verified and (marker.epoch<old.epoch or marker.epoch==old.epoch and marker.coordinator~=old.coordinator or marker.bindingEpoch<(old.bindingEpoch or 1)) then self:NativeFinish(false,"MARKER_CONFLICT");return end
  local authority=self:NativeRemember(e,info);local expected=self.data.events[e.id]
  if expected then authority.nativeChanged=self:NativeHeaderChanged(expected,info) end
  if j.kind=="relink" then
   local current=self.data.events[e.id]
   if not current or current.revision~=j.baseRevision or e.coordinator~=self.name or not self:CanOrganize(current,nil,true) or not info.editable or self:Digest(self:NativeProjection(info))~=j.restoreFingerprint then self:NativeFinish(false,"CONFLICT");return end
   self:NativeRemember(e,info);self:NativeFinish(true,nil,info);return
  end
  if j.kind=="verify" or j.kind=="recoverCreate" or j.kind=="inspect" then self:NativeFinish(true,nil,info)
  elseif j.kind=="rsvp" then self:NativeRSVPApply(info)
  else
   local restoring=j.kind=="restore" and expected and self:CanOrganize(expected,nil,true) and expected.coordinator==self.name and j.restoreFingerprint==self:Digest(self:NativeProjection(info))
   if j.frozenBase and (expected and expected.revision or nil)~=j.baseRevision then self:NativeFinish(false,"CONFLICT");return end
   if not expected or marker.epoch~=expected.epoch or marker.coordinator~=expected.coordinator or marker.bindingEpoch~=(expected.bindingEpoch or 1) or not info.editable or not (restoring or j.kind=="transfer" and self:CanOrganize(expected) or self:Coordinator(expected)) then self:NativeFinish(false,"PERMISSION");return end
   if not restoring and self:NativeHeaderChanged(expected,info) then self:NativeFinish(false,"NATIVE_EVENT_CHANGED");return end
   j.beforeProjection=self:NativeProjection(info)
   if j.kind=="anchor" or j.kind=="transfer" then j.humanDescription=self:NativeHumanDescription(info) end
   self:NativeApply()
  end
 elseif j.phase=="rsvpReadback" or j.phase=="rsvpRemove" then self:NativeRSVPApply(info) end
end

function R:NativeApply(confirmed)
 local j=self.nativeActive;if not j then return end;local e=j.event
 if not self.profile.enabled then self:NativeFinish(false,"DISABLED");return end
 if self:Combat() then self:NativeFinish(false,"COMBAT");return end
 if self:NativeWait(j,function()j.phase=j.kind=="create" and "creating" or "selected";R:NativeApply()end) then return end
 if not j.ownsContext or self.nativeSession~=j then self:NativeFinish(false,"NATIVE_EVENT_CHANGED");return end
 if j.locator and j.locator.generation~=(self.nativeGeneration or 0) then self:NativeFinish(false,"NATIVE_EVENT_CHANGED");return end
 if not self:CanOrganize(self.data.events[e.id] or e,nil,j.kind=="restore") then self:NativeFinish(false,"PERMISSION");return end
 if (self.userActionDepth or 0)<1 or j.mustClick and not confirmed or j.kind=="delete" and not confirmed then self:NativeAwaitClick(j);return end
 if j.written then return end
 local current=self.data.events[e.id]
 if j.frozenBase and (current and current.revision or nil)~=j.baseRevision then self:NativeFinish(false,"CONFLICT");return end
 j.operationID=j.operationID or self:NextID("n");j.nonce=j.nonce or self:SHA256(j.operationID):sub(1,12)
 local function journal()
  local entry=self.db.journal[e.id] or {kind=j.initialKind,event=self:Copy(e)}
  entry.event=self:Copy(e)
  entry.phase="submitted";entry.scope=self.scope;entry.operationID=j.operationID;entry.nonce=j.nonce;entry.baseRevision=j.baseRevision;entry.frozenBase=j.frozenBase;entry.beforeProjection=self:Copy(j.beforeProjection);entry.expectedProjection=self:Copy(j.expectedProjection)
  self.db.journal[e.id]=entry
  self.db.nativeOperations[e.id]={scope=self.scope,kind=j.initialKind,status="SUBMITTED",operationID=j.operationID,epoch=e.epoch,bindingEpoch=e.bindingEpoch or 1}
  j.written=true;j.submittedAt=self:Now();self:NativeTimeout(j)
 end
 if j.kind=="delete" then
  if not j.locator or not CalendarContextSelectEvent or not CalendarContextEventRemove or not CalendarContextEventCanEdit then self:NativeFinish(false,"NATIVE_MISSING");return end
  if not CalendarContextEventCanEdit(j.locator.offset,j.locator.day,j.locator.index) then self:NativeFinish(false,"NATIVE_REMOVE_RIGHT");return end
  if not self:NativeCall("CalendarContextSelectEvent",j.locator.offset,j.locator.day,j.locator.index) then self:NativeFinish(false,"NATIVE_API_ERROR");return end
  j.explicitDelete=true;j.phase="deleting";journal()
  if not self:NativeCall("CalendarContextEventRemove") and self.nativeActive==j then self:NativeFinish(false,"NATIVE_API_ERROR") end;return
 end
 local required={"CalendarEventSetTitle","CalendarEventSetDescription","CalendarEventSetDate","CalendarEventSetTime","CalendarEventSetType","CalendarEventSetRepeatOption","CalendarEventSetLocked","CalendarEventClearLocked"}
 for _,name in ipairs(required) do if not _G[name] then self:NativeFinish(false,"NATIVE_MISSING");return end end
 if e.instance~="OTHER" and (not CalendarEventGetTextures or not CalendarEventSetTextureID) then self:NativeFinish(false,"NATIVE_MISSING");return end
 local desc=e.calendarDescription or j.humanDescription or e.description
 local nativeEdit=CalendarCreateEventDescriptionEdit;local limit=nativeEdit and nativeEdit.GetMaxLetters and nativeEdit:GetMaxLetters() or 255
 if not limit or limit<1 then limit=255 end
 local titleLimit=CalendarCreateEventTitleEdit and CalendarCreateEventTitleEdit.GetMaxLetters and CalendarCreateEventTitleEdit:GetMaxLetters() or 31
 local nativeTitle=self:NativeTitle(e)
 if #nativeTitle>(titleLimit or 31) then self:NativeFinish(false,"NATIVE_TITLE_LIMIT_"..tostring(titleLimit));return end
 if #desc>limit then self:NativeFinish(false,"NATIVE_DESCRIPTION_LIMIT_"..limit);return end
 if j.kind~="anchor" and j.kind~="transfer" then
  self:NativeCall("CalendarEventSetTitle",nativeTitle)
  self:NativeCall("CalendarEventSetDate",e.start.month,e.start.day,e.start.year);self:NativeCall("CalendarEventSetTime",e.start.hour,e.start.minute)
  local selected,instance=self:NativeSetInstance(e);if not selected then self:NativeFinish(false,"NATIVE_INSTANCE_MISSING");return end
  j.targetInstance=instance
 end
 self:NativeCall("CalendarEventSetDescription",desc)
 if j.kind=="create" then
  self:NativeCall("CalendarEventSetRepeatOption",1)
  if not CalendarEventClearAutoApprove then self:NativeFinish(false,"NATIVE_MISSING");return end
  self:NativeCall("CalendarEventClearAutoApprove")
 end
 self:NativeCall(e.signupState=="closed" and "CalendarEventSetLocked" or "CalendarEventClearLocked")
 if j.apiFailed then self:NativeFinish(false,"NATIVE_API_ERROR");return end
 j.settingFields=true;local info=self:NativeInfo();j.settingFields=nil
 local marker=self:NativeLogicalMarker(e)
 if not info or info.calendarType~="GUILD_EVENT" or self:NameKey(info.creator)~=self:NameKey(e.creator) or not info.marker or self:Digest(info.marker)~=self:Digest(marker) or self:NativeHeaderChanged(e,info) or j.targetInstance and (info.eventType~=j.targetInstance.eventType or j.targetInstance.texture and info.texture~=j.targetInstance.texture) or j.kind=="create" and (info.repeatOption~=1 or info.autoApprove) then self:NativeFinish(false,"NATIVE_PREPARE_FAILED");return end
 if j.kind~="create" and j.beforeProjection and (info.repeatOption~=j.beforeProjection.repeatOption or info.autoApprove~=j.beforeProjection.autoApprove) then self:NativeFinish(false,"NATIVE_PREPARE_FAILED");return end
 if j.kind=="create" and (not CalendarCanAddEvent or not CalendarCanAddEvent()) then self:NativeFinish(false,"NATIVE_NOT_READY");return end
 if j.kind~="create" and not info.editable then self:NativeFinish(false,"NATIVE_NOT_READY");return end
 e.nativeRecord=self:NativeRecordKey(info)
 if j.kind~="create" and j.beforeProjection and self:Digest(self:NativeProjection(info))==self:Digest(j.beforeProjection) then
  self:NativeRemember(e,info);if j.initialKind~="anchor" then self.db.journal[e.id]=nil end
  self.db.nativeOperations[e.id]={scope=self.scope,kind=j.initialKind,status="VERIFIED",metadataOnly=true,at=self:ServerNow()}
  self:NativeFinish(true,nil,info);return
 end
 if j.kind~="create" and (not CalendarEventHaveSettingsChanged or not CalendarEventHaveSettingsChanged()) then self:NativeFinish(false,"NATIVE_NOT_READY");return end
 j.expectedProjection=self:NativeProjection(info);j.phase="submitted";journal()
 if not self:NativeCall(j.kind=="create" and "CalendarAddEvent" or "CalendarUpdateEvent") and self.nativeActive==j then self:NativeFinish(false,"NATIVE_API_ERROR") end
end
function R:NativeReadback(j)
 if self.nativeActive~=j or j.scope~=self.scope then return end
 if self:NativeWait(j,function()R:NativeReadback(j)end) then return end
 self:NativeClose(j);j.verifying=true
 j.kind=j.initialKind=="create" and "createdReadback" or j.initialKind=="delete" and "deleteReadback" or "writtenReadback"
 self:NativeRefresh(j)
end

function R:NativeResponseState(status)
 if status==(CALENDAR_INVITESTATUS_ACCEPTED or 2) or status==(CALENDAR_INVITESTATUS_CONFIRMED or 4) or status==(CALENDAR_INVITESTATUS_SIGNEDUP or 7) then return "yes" end
 if status==(CALENDAR_INVITESTATUS_TENTATIVE or 9) or status==(CALENDAR_INVITESTATUS_STANDBY or 6) then return "maybe" end
 if status==(CALENDAR_INVITESTATUS_DECLINED or 3) or status==(CALENDAR_INVITESTATUS_OUT or 5) or status==(CALENDAR_INVITESTATUS_NOT_SIGNEDUP or 8) then return "no" end
end

function R:NativeRSVPApply(info)
 local j=self.nativeActive;local response=j.response=="late" and "yes" or j.response
 if self:NativeResponseState(info.status)==response then self:NativeFinish(true,nil,info);return end
 local signup=info.inviteType==(CALENDAR_INVITETYPE_SIGNUP or 2)
 if j.phase=="rsvpReadback" then return end
 if signup and info.status~=(CALENDAR_INVITESTATUS_NOT_SIGNEDUP or 8) then
  if j.phase=="rsvpRemove" then return end
  if self:NameKey(info.creator)==self:NameKey(self.name) then self:NativeFinish(false,"NATIVE_OWNER_RSVP");return end
  j.phase="rsvpRemove";CalendarRemoveEvent();return
 end
 j.phase="rsvpReadback"
 if j.response=="no" then if signup then self:NativeFinish(true,nil,info) else CalendarEventDecline() end
 elseif j.response=="maybe" then CalendarEventTentative()
 elseif signup then CalendarEventSignUp() else CalendarEventAvailable() end
end

function R:NativeEvent(event,...)
 if event=="CALENDAR_UPDATE_EVENT_LIST" then self.nativeGeneration=(self.nativeGeneration or 0)+1 end
 if event=="CALENDAR_CLOSE_EVENT" then self.nativeExternalContext=nil
 elseif event=="CALENDAR_NEW_EVENT" and not (...) and not self.nativeActive then self.nativeExternalContext=nil end
 self:NativeTrace(event)
 local j=self.nativeActive;if not j then return end
 if j.releasing then return end
 if j.written and not j.verifying then
  if self:NativeBusy() then j.pendingObserved=true
  elseif j.pendingObserved then j.pendingCleared=true end
  local operation=self.db.nativeOperations[j.event.id];if operation then operation.pendingObserved=j.pendingObserved;operation.pendingCleared=j.pendingCleared end
 end
 if event=="CALENDAR_ACTION_PENDING" then self:NativeWakePending(j);return end
 if event=="CALENDAR_CLOSE_EVENT" then
  j.opened=false
  if not j.expectedClose and not (j.written and not j.verifying) then j.ownsContext=nil;self:NativeFinish(false,"NATIVE_EVENT_CHANGED") end;return
 end
 if event=="CALENDAR_UPDATE_ERROR" then
  if j.written then self:NativeFinish(false,"NATIVE_SERVER_"..tostring((...))) end;return
 end
 if j.phase=="waitingAPI" then self:NativeWakePending(j);return end
 if j.phase=="refreshing" and event=="CALENDAR_UPDATE_EVENT_LIST" then
  j.fresh=true
  if j.kind=="discoverList" then self:NativeFinish(true) else self:NativeFind(j.event) end;return
 end
 if j.phase=="submitted" or j.phase=="deleting" then
  if event=="CALENDAR_NEW_EVENT" and (...) then return end
  if event=="CALENDAR_NEW_EVENT" or event=="CALENDAR_UPDATE_EVENT" or event=="CALENDAR_UPDATE_EVENT_LIST" then
   if j.initialKind=="delete" and event=="CALENDAR_UPDATE_EVENT_LIST" then j.deleteNotification=true end
   self:Later("nativeReadback",.15,function()R:NativeReadback(j)end)
  end;return
 end
 if j.phase=="awaitingClick" then return end
 if event=="CALENDAR_OPEN_EVENT" and j.locator then
  if CalendarGetEventIndex then local off,day,index=CalendarGetEventIndex();if off~=j.locator.offset or day~=j.locator.day or index~=j.locator.index then return end end
  j.opened=true
 end
 if event=="CALENDAR_OPEN_EVENT" or event=="CALENDAR_UPDATE_EVENT" or event=="CALENDAR_UPDATE_INVITE_LIST" then
  self:Later("nativeRead",.1,function()if R.nativeActive==j then R:NativeRead() end end)
 end
end

