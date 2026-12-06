local R=MortoizesRaidHelper

-- No event text, signup data or private draft enters this bounded trace.
function R:NativeTrace(action,code)
 local trace=self.db and self.db.nativeTrace;if not trace then return end
 local j=self.nativeActive
 if type(code)=="string" and code:match("^NATIVE_SERVER_") then code="NATIVE_SERVER_ERROR" end
 trace[#trace+1]={at=math.floor(self:Now()*1000),action=action,code=code,kind=j and (j.initialKind or j.kind),phase=j and j.phase,pending=CalendarIsActionPending and CalendarIsActionPending() and true or false,generation=self.nativeGeneration or 0,externalContext=self.nativeExternalContext,visibleEditor=self:NativeUIBusy()}
 while #trace>120 do table.remove(trace,1) end
end
function R:NativeCall(name,...)
 local fn=_G[name];if type(fn)~="function" then return false,"NATIVE_MISSING" end
 local function pack(...)return {n=select("#",...),...}end
 self.nativeAPIDepth=(self.nativeAPIDepth or 0)+1
 local result=pack(pcall(fn,...));self.nativeAPIDepth=self.nativeAPIDepth-1
 if not result[1] and self.nativeActive then self.nativeActive.apiFailed=true end
 local active=self.nativeActive
 if active and active.written and not active.verifying and self:NativeBusy() then active.pendingObserved=true;local operation=self.db.nativeOperations[active.event.id];if operation then operation.pendingObserved=true end end
 local traceError;if not result[1] then traceError="NATIVE_API_ERROR" end
 self:NativeTrace(name,traceError)
 return unpack(result,1,result.n)
end
function R:NativeBusy()
 return CalendarIsActionPending and CalendarIsActionPending() and true or false
end
function R:NativeWait(j,resume)
 if not self:NativeBusy() then return false end
 j.phase="waitingAPI";j.resume=resume;j.mustClick=true;self:NativeTrace("wait","NATIVE_PENDING")
 self.status=self:T("Calendar is busy. Waiting for the native operation.","A naptár foglalt. Várakozás a natív műveletre.");self:Changed()
 -- Bounded fallback for clients which omit ACTION_PENDING; never an idle poll.
 self:Later("nativePending",1,function()R:NativeWakePending(j)end)
 return true
end
function R:NativeWakePending(j)
 if self.nativeActive~=j or j.scope~=self.scope or j.phase~="waitingAPI" then return end
 if self:NativeBusy() then self:Later("nativePending",1,function()R:NativeWakePending(j)end);return end
 local resume=j.resume;j.resume=nil;if resume then resume() end
end
function R:NativeClose(j)
 if not j or self.nativeSession~=j or not j.ownsContext then return end
 j.expectedClose=true;j.ownsContext=nil
 if self:NativeCall("CalendarCloseEvent") then self.nativeExternalContext=nil end
 j.expectedClose=nil
end
function R:NativeAcquire(j)
 local reason=self.nativeSession and self.nativeSession~=j and "NATIVE_SESSION_BUSY"
 if not reason and j.kind~="link" and j.kind~="relink" then reason=self:NativeUIBusy() or self.nativeExternalContext end
 if reason then j.blockReason=reason;self:NativeTrace("blocked",reason);return false,"NATIVE_BUSY" end
 local date=self:ServerDate();if not date then return false,"NATIVE_NOT_READY" end
 if not j.sessionToken then
  -- CalendarGetEventIndex is a selection cursor, not an editor-open flag.
  -- It can survive Close or refer to a context-menu selection. Only a visible
  -- editor or an observed, still-unclosed foreign open reserves that context.
  self.nativeSessionSerial=(self.nativeSessionSerial or 0)+1;j.sessionToken=self.nativeSessionSerial
  self.nativeSession=j
 end
 if not j.monthReady then
  -- The initial query is optional: some clients have no month before SetAbsMonth.
  local known,month,year=pcall(CalendarGetMonth,0)
  if known and type(month)=="number" and month>=1 and month<=12 and type(year)=="number" and year>=2004 and year<=2100 then j.previousMonth=month;j.previousYear=year end
  if not self:NativeCall("CalendarSetAbsMonth",date.month,date.year) then return false,"NATIVE_API_ERROR" end
  local ok,m,y=pcall(CalendarGetMonth,0);if not ok or m~=date.month or y~=date.year then return false,"NATIVE_NOT_READY" end
  j.monthReady=true;j.baseMonth=m;j.baseYear=y
 end
 return true
end
function R:NativeInstallObservers()
 if self.nativeObservers or not hooksecurefunc then return end;self.nativeObservers=true
 for _,name in ipairs({"CalendarOpenEvent","CalendarNewGuildEvent","CalendarNewEvent","CalendarNewGuildAnnouncement","CalendarSetAbsMonth","CalendarContextSelectEvent","CalendarCloseEvent","CalendarAddEvent","CalendarUpdateEvent","CalendarContextEventRemove"}) do
  if type(_G[name])=="function" then local api=name;hooksecurefunc(api,function(month,year)
   if (R.nativeAPIDepth or 0)>0 then return end
   if api=="CalendarCloseEvent" then R.nativeExternalContext=nil
   elseif api=="CalendarOpenEvent" or api=="CalendarNewGuildEvent" or api=="CalendarNewEvent" or api=="CalendarNewGuildAnnouncement" then R.nativeExternalContext=api end
   local j=R.nativeActive;if not j then return end
   -- GRM's calendar reader sets and restores the current month on list updates.
   -- Reasserting the owned base month does not select another editor or record.
   if api=="CalendarSetAbsMonth" and month==j.baseMonth and year==j.baseYear then R:NativeTrace("sameMonth",api);return end
   if api=="CalendarCloseEvent" and (j.expectedClose or j.written and not j.verifying) then j.ownsContext=nil;return end
   j.ownsContext=nil;j.foreign=true;R:NativeTrace("foreignContext:"..api,"NATIVE_EVENT_CHANGED");R:NativeFinish(false,"NATIVE_EVENT_CHANGED")
  end) end
 end
end
function R:NativeFinish(ok,code,info)
 local j=self.nativeActive;if not j then return end
 if j.scope~=self.scope then ok=false;code="EVENT_SCOPE" end
 self:NativeTrace("finish",code or (ok and "VERIFIED" or "UNKNOWN"))
 j.releasing=true;self:NativeClose(j)
 if self.nativeSession==j and not j.foreign and j.monthReady and not self:NativeUIBusy() then
  local month,year=CalendarGetMonth(0)
  if month==j.baseMonth and year==j.baseYear and type(j.previousMonth)=="number" and type(j.previousYear)=="number" then self:NativeCall("CalendarSetAbsMonth",j.previousMonth,j.previousYear) end
 end
 self.nativeSession=nil;self.nativeActive=nil
 for _,key in ipairs({"nativeTimeout","nativeRead","nativePoll","nativePending","nativeReadback","nativeCache"}) do self.jobs[key]=nil end
 self.lastNativeResult={eventID=j.event and j.event.id,kind=j.initialKind or j.kind,phase=j.phase,seconds=self:Now()-(j.submittedAt or j.startedAt or self:Now()),code=code,blockReason=j.blockReason,written=j.written and true or false,verified=ok and true or false}
 local prompt=self.windows.NativeCommit;if prompt and prompt.job==j then prompt.mrhClosing=true;prompt:Hide();prompt.mrhClosing=nil;prompt.job=nil end
 if j.event then
  local journal=self.db.journal[j.event.id]
  if not ok and j.written and (code=="NATIVE_API_ERROR" or type(code)=="string" and code:match("^NATIVE_SERVER_")) then
   local operation=self.db.nativeOperations[j.event.id];if operation then operation.status="REJECTED";operation.pendingCleared=nil end
  end
  if not ok and j.written then journal=journal or {kind=j.initialKind,event=self:Copy(j.event)};journal.uncertain=true;self.db.journal[j.event.id]=journal end
  if not ok and not j.written and j.initialKind=="create" and journal and journal.phase=="prepared" then self.db.journal[j.event.id]=nil end
 end
 if j.callback then j.callback(ok,code,info) end
 self:Later("nativeNext",.2,function()R:NativePump()end)
end
