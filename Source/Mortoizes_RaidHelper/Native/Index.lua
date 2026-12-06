local R=MortoizesRaidHelper
function R:NativeFind(e)
 local j=self.nativeActive;local month,year=CalendarGetMonth(0);local offset=(e.start.year-year)*12+e.start.month-month
 local mutations={update=true,cancel=true,delete=true,anchor=true,transfer=true,restore=true}
 if j.kind=="inspect" or j.kind=="verifyDeleted" or j.kind=="relink" or mutations[j.initialKind] then self:NativeInspectFind(e,month,year);return end
 j.locators={};j.matches={};j.scan=0;j.phase="finding"
 for i=1,CalendarGetNumDayEvents(offset,e.start.day) do local _,_,_,kind=CalendarGetDayEvent(offset,e.start.day,i);if kind=="GUILD_EVENT" or kind=="GUILD" or kind=="PLAYER" then j.locators[#j.locators+1]={offset=offset,day=e.start.day,index=i,date=self:Copy(e.start)} end end
 -- Rescheduled records may still be at the last verified date.
 local old=self.db.authority[e.id];if old and old.date and (old.date.day~=e.start.day or old.date.month~=e.start.month or old.date.year~=e.start.year) then
  local off=(old.date.year-year)*12+old.date.month-month;for i=1,CalendarGetNumDayEvents(off,old.date.day) do j.locators[#j.locators+1]={offset=off,day=old.date.day,index=i,date=self:Copy(old.date)} end
 end
 self:NativeFindNext()
end

function R:NativeInspectFind(e,month,year)
 local j=self.nativeActive;local today=self:ServerDate();if not today then self:NativeFinish(false,"NATIVE_SCAN_LIMIT");return end
 local function boundary(fn,fallback)
  if not fn then return fallback end
  local ok,_,m,d,y=pcall(fn);local value={year=y,month=m,day=d,hour=0,minute=0};if ok and R:ValidDate(value) then return value end
 end
 local first=boundary(CalendarGetMinHistoryDate or CalendarGetMinDate,self:AddMinutes(today,-366*1440));local last=boundary(CalendarGetMaxCreateDate or CalendarGetMaxDate,self:AddMinutes(today,366*1440))
 if not first or not last then self:NativeFinish(false,"NATIVE_SCAN_LIMIT");return end
 first.hour=0;first.minute=0;last.hour=0;last.minute=0
 local from,to=self:Civil(first),self:Civil(last);local day=self:Copy(e.start);day.hour=0;day.minute=0
 if to<from or to-from>1100*1440 or self:Civil(day)<from or self:Civil(day)>to then self:NativeFinish(false,"NATIVE_SCAN_LIMIT");return end
 j.locators={};j.matches={};j.scan=0;j.phase="finding";j.rangeComplete=false;j.searchRange=true;j.scanStartedAt=self:Now();local seen={}
 local function add(date)
  local off=(date.year-year)*12+date.month-month
  for index=1,CalendarGetNumDayEvents(off,date.day) do
   local _,_,_,kind=CalendarGetDayEvent(off,date.day,index)
   if kind=="GUILD_EVENT" or kind=="GUILD" or kind=="PLAYER" then local key=off..":"..date.day..":"..index
    if not seen[key] then seen[key]=true;j.locators[#j.locators+1]={offset=off,day=date.day,index=index,date=self:Copy(date)} end
   end
  end
 end
 add(e.start);local old=self.db.authority[e.id];if old and old.date then add(old.date) end
 for stamp=from,to,1440 do add(self:AddMinutes(first,stamp-from));if #j.locators>512 then self:NativeFinish(false,"NATIVE_SCAN_LIMIT");return end end
 self:NativeFindNext()
end

function R:NativeOpen(locator,phase)
 local j=self.nativeActive;if not j then return end
 if self:NativeWait(j,function()R:NativeOpen(locator,phase)end) then return end
 self:NativeClose(j)
 j.locator=self:Copy(locator)
 if locator.date then local month,year=CalendarGetMonth(0);j.locator.offset=(locator.date.year-year)*12+locator.date.month-month;j.locator.day=locator.date.day end
 j.locator.generation=self.nativeGeneration or 0;j.phase=phase;j.opened=false;j.ownsContext=true
 if j.searchRange then if self:Now()-j.scanStartedAt>90 then self:NativeFinish(false,"NATIVE_SCAN_LIMIT");return end;self:NativeTimeout(j) end
 if not self:NativeCall("CalendarOpenEvent",j.locator.offset,j.locator.day,j.locator.index) then self:NativeFinish(false,"NATIVE_API_ERROR");return end
 if self.nativeActive==j then self:Later("nativeRead",.2,function()if R.nativeActive==j then R:NativeRead() end end) end
end

function R:NativeFindNext()
 local j=self.nativeActive;if not j then return end;j.scan=j.scan+1;local loc=j.locators[j.scan]
 if loc then self:NativeOpen(loc,"finding")
 elseif j.kind=="preflightCreate" then
  if #j.matches>0 then self:NativeFinish(false,"NATIVE_RECORD_AMBIGUOUS") else j.createChecked=true;self:NativeCreate(j) end
 elseif #j.matches>1 then self.db.authority[j.event.id]={conflict=true,scope=self.scope};self:NativeFinish(false,"MARKER_CONFLICT")
 elseif #j.matches==0 then
  if j.kind=="deleteReadback" and j.explicitDelete and j.deleteNotification and j.fresh and not self:NativeBusy() then
   -- A list alone cannot distinguish an optimistic empty cache from an ack.
   if not j.pendingCleared then self:NativeFinish(false,"NATIVE_UNCERTAIN");return end
   local current=self.data.events[j.event.id]
   if not current or j.frozenBase and current.revision~=j.baseRevision then self:NativeFinish(false,"CONFLICT");return end
   if not self:CanOrganize(current) then self:NativeFinish(false,"MRH_ORGANIZE_RIGHT");return end
   self.db.nativeOperations[j.event.id]={scope=self.scope,kind="delete",status="VERIFIED",epoch=j.event.epoch,bindingEpoch=j.event.bindingEpoch or 1,operationID=j.operationID,pendingCleared=true,at=self:ServerNow()}
   self:NativeFinish(true)
  elseif j.kind=="createdReadback" or j.kind=="writtenReadback" then
   j.readbackAttempts=(j.readbackAttempts or 0)+1
   if j.readbackAttempts>=4 then self:NativeFinish(false,"NATIVE_UNCERTAIN");return end
   self:Later("nativePoll",.5*2^(j.readbackAttempts-1),function()if R.nativeActive==j then R:NativeRefresh(j) end end)
  elseif j.kind=="verifyDeleted" and j.authorizedDelete and j.fresh then
   self.db.nativeOperations[j.event.id]={scope=self.scope,kind="delete",status="VERIFIED",epoch=j.event.epoch,bindingEpoch=j.event.bindingEpoch or 1,operationID=j.authorizedDelete.operationID,pendingCleared=true,at=self:ServerNow()}
   self:NativeFinish(true)
  elseif j.kind=="inspect" or j.kind=="verifyDeleted" or j.kind=="recoverCreate" then self:NativeFinish(false,"NATIVE_MISSING_UNCONFIRMED")
  else self:NativeFinish(false,"NATIVE_NOT_FOUND") end
 elseif j.kind=="deleteReadback" then self:NativeFinish(false,"NATIVE_EVENT_STILL_EXISTS")
 elseif j.kind=="verifyDeleted" then self:NativeFinish(false,"NATIVE_EVENT_STILL_EXISTS")
 else self:NativeOpen(j.matches[1],"selected") end
end

function R:NativeRefresh(j)
 if self:NativeWait(j,function()R:NativeRefresh(j)end) then return end
 j.phase="refreshing";j.opened=false;j.fresh=false;j.refreshGeneration=self.nativeGeneration or 0
 if not self:NativeCall("OpenCalendar") and self.nativeActive==j then self:NativeFinish(false,"NATIVE_API_ERROR") end
 if self.nativeActive==j and j.phase=="refreshing" then self:Later("nativeCache",.5,function()R:NativeCacheProbe(j)end) end
end
function R:NativeCacheProbe(j)
 if self.nativeActive~=j or j.scope~=self.scope or j.phase~="refreshing" then return end
 if self:NativeBusy() then self:Later("nativeCache",.5,function()R:NativeCacheProbe(j)end);return end
 local month,year,days=CalendarGetMonth(0);local positive=false
 if j.event then
  local date=j.event.start;local offset=(date.year-year)*12+date.month-month
  positive=CalendarGetNumDayEvents(offset,date.day)>0
 else
  local today=self:ServerDate();if not today then return end
  local past=math.min(366,math.max(0,tonumber(self.profile.retentionPast) or 30));local future=math.min(366,math.max(0,tonumber(self.profile.retentionFuture) or 60))
  for delta=-past,future do local date=self:AddMinutes(today,delta*1440);local offset=(date.year-year)*12+date.month-month
   if CalendarGetNumDayEvents(offset,date.day)>0 then positive=true;break end
  end
 end
 if not positive then return end -- an empty cache is never a completed refresh
 -- OpenCalendar can be silent for a warm list. Only positive candidates are
 -- used; every candidate still needs a separate Open/readback. No absence proof.
 j.usedCachedList=true;self:NativeTrace("cachedList","NATIVE_CACHE_READ")
 if j.kind=="discoverList" then self:NativeFinish(true) else self:NativeFind(j.event) end
end

