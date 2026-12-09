-- Independent server, list cache and editor buffer. No MRH domain implementation.
native.month=11;native.year=2026;native.cache={};native.recordSerial=0
function NativeClone(value)
 if type(value)~="table" then return value end;local out={};for k,v in pairs(value)do out[k]=NativeClone(v)end;return out
end
function CalendarSetAbsMonth(month,year)native.month=month;native.year=year end
function CalendarGetMonth(offset)
 local m=native.month+(offset or 0);local y=native.year
 while m>12 do m=m-12;y=y+1 end;while m<1 do m=m+12;y=y-1 end
 local days=({31,28,31,30,31,30,31,31,30,31,30,31})[m];if m==2 and y%4==0 and (y%100~=0 or y%400==0)then days=29 end
 return m,y,days,1
end
function NativeSnapshot()
 for _,e in ipairs(native.events)do if not e.recordID then native.recordSerial=native.recordSerial+1;e.recordID=native.recordSerial end end
 native.cache=NativeClone(native.events)
end
function NativeDay(offset,day,index)
 local m,y=CalendarGetMonth(offset);local n=0
 for _,e in ipairs(native.cache)do if e.start.month==m and e.start.year==y and e.start.day==day then n=n+1;if n==index then return e end end end
end
function NativeServerRecord(id)
 for i,e in ipairs(native.events)do if e.recordID==id then return e,i end end
end
function CalendarGetNumDayEvents(offset,day)
 local m,y=CalendarGetMonth(offset);local n=0
 for _,e in ipairs(native.cache)do if e.start.month==m and e.start.year==y and e.start.day==day then n=n+1 end end;return n
end
function CalendarGetDayEvent(offset,day,index)local e=NativeDay(offset,day,index);if e then return e.title,e.start.hour,e.start.minute,"GUILD_EVENT" end end
function CalendarGetEventIndex()if native.selectedIndex then return unpack(native.selectedIndex)end end
function CalendarIsActionPending()return native.pending and true or false end
function CalendarCloseEvent()native.current=nil;native.selectedIndex=nil;Notify("CALENDAR_CLOSE_EVENT")end
function CalendarOpenEvent(offset,day,index)
 local record=NativeDay(offset,day,index)
 native.current=record and NativeClone(NativeServerRecord(record.recordID) or record);native.selectedIndex={offset,day,index}
 Notify("CALENDAR_OPEN_EVENT","GUILD_EVENT")
end
function CalendarNewGuildEvent()
 native.current={title="",description="",creator=player,start={year=2026,month=11,day=30,hour=12,minute=0},status=2,locked=false,eventType=5,repeatOption=1,autoApprove=false};native.selectedIndex=nil
end
function CalendarGetEventInfo()
 local e=native.current;if not e then return end
 return e.title,e.description,e.creator,e.eventType or 1,e.repeatOption or 1,25,e.textureID or 0,1,e.start.month,e.start.day,e.start.year,e.start.hour,e.start.minute,nil,nil,nil,nil,nil,nil,e.locked,e.autoApprove or false,false,(e.responses and e.responses[player]) or (player==e.creator and e.status or CALENDAR_INVITESTATUS_NOT_SIGNEDUP),2,"GUILD_EVENT"
end
function NativeDetach()
 for _,e in ipairs(native.events)do if e==native.current then native.current=NativeClone(e);break end end
end
function CalendarEventSetTitle(v)NativeDetach();native.current.title=v end
function CalendarEventSetDescription(v)NativeDetach();native.current.description=v end
function CalendarEventSetDate(m,d,y)NativeDetach();native.current.start.month=m;native.current.start.day=d;native.current.start.year=y end
function CalendarEventSetTime(h,m)NativeDetach();native.current.start.hour=h;native.current.start.minute=m end
function CalendarEventSetType(v)NativeDetach();native.current.eventType=v end
function CalendarEventSetTextureID(v)NativeDetach();native.current.textureID=v end
function CalendarEventSetRepeatOption(v)NativeDetach();native.current.repeatOption=v end
function CalendarEventSetAutoApprove()NativeDetach();native.current.autoApprove=true end
function CalendarEventClearAutoApprove()NativeDetach();native.current.autoApprove=false end
function CalendarEventSetLocked()NativeDetach();native.current.locked=true end
function CalendarEventClearLocked()NativeDetach();native.current.locked=false end
function CalendarEventHaveSettingsChanged()return native.current~=nil end
function CalendarCanAddEvent()return native.canAdd~=false and native.current and (native.current.eventType~=1 or native.current.textureID~=nil) end
local function write()
 if not hardwareInput then native.blockedWrites=native.blockedWrites+1;return false end
 native.writes=native.writes+1
 if native.rejectCode then Notify("CALENDAR_UPDATE_ERROR",native.rejectCode);return false end
 return not native.errors and not native.pending
end
function CalendarAddEvent()
 if not write()then return end
 native.recordSerial=native.recordSerial+1;local e=NativeClone(native.current);e.recordID=native.recordSerial
 native.pending=true;Notify("CALENDAR_ACTION_PENDING",true)
 native.events[#native.events+1]=e;native.current.recordID=e.recordID
 native.pending=false;Notify("CALENDAR_ACTION_PENDING",false)
 Notify("CALENDAR_NEW_EVENT",false);if not native.dropCreateList then Notify("CALENDAR_UPDATE_EVENT_LIST")end
end
function CalendarUpdateEvent()
 if not write()then return end
 local old,index=NativeServerRecord(native.current.recordID)
 if not index and #native.events==1 and not native.current.recordID then index=1 end
 native.pending=true;Notify("CALENDAR_ACTION_PENDING",true)
 if index then native.events[index]=NativeClone(native.current);native.events[index].recordID=old and old.recordID or 1 end
 native.pending=false;Notify("CALENDAR_ACTION_PENDING",false)
 Notify("CALENDAR_UPDATE_EVENT")
end
function CalendarContextSelectEvent(offset,day,index)local e=NativeDay(offset,day,index);native.contextID=e and e.recordID end
function CalendarContextEventCanEdit()return isAdmin end
function CalendarContextEventRemove()
 if not hardwareInput then write();return end
 native.deletes=(native.deletes or 0)+1
 if not write()then return end
 native.pending=true;Notify("CALENDAR_ACTION_PENDING",true)
 local _,index=NativeServerRecord(native.contextID);if index then table.remove(native.events,index)end
 native.pending=false;Notify("CALENDAR_ACTION_PENDING",false)
 native.current=nil;Notify("CALENDAR_UPDATE_EVENT_LIST")
end
function OpenCalendar()native.refreshes=(native.refreshes or 0)+1;NativeSnapshot();Notify("CALENDAR_UPDATE_EVENT_LIST")end
function SetNativeResponse(value)
 local e=native.current;e.status=value;e.responses=e.responses or {};e.responses[player]=value
 local stored=NativeServerRecord(e.recordID);if stored then stored.responses=NativeClone(e.responses);stored.status=value end
 Notify("CALENDAR_UPDATE_INVITE_LIST")
end
