-- Server data already exists, but a newly logged-in client has no calendar list.
-- Delivery and event details are independent asynchronous C/API boundaries.
native.cacheReady=false;native.current=nil;native.selectedIndex=nil
native.refreshes=nil;native.openCalls=nil
native.refreshDelay=1.1;native.openDelay=.8;native.deliverySerial=0
local countEvents,dayEvent=CalendarGetNumDayEvents,CalendarGetDayEvent
local function deliver(delay,fn)
 native.deliverySerial=native.deliverySerial+1
 MortoizesRaidHelper:Later("fixtureCalendar:"..native.deliverySerial,delay,fn)
end
function CalendarGetNumDayEvents(offset,day)if not native.cacheReady then return 0 end;return countEvents(offset,day)end
function CalendarGetDayEvent(offset,day,index)if not native.cacheReady then return end;return dayEvent(offset,day,index)end
function OpenCalendar()
 native.refreshes=(native.refreshes or 0)+1
 if native.dropRefresh then return end
 deliver(native.refreshDelay,function()NativeSnapshot();native.cacheReady=true;Notify("CALENDAR_UPDATE_EVENT_LIST")end)
end
function CalendarOpenEvent(offset,day,index)
 native.openCalls=(native.openCalls or 0)+1
 if native.dropOpen then return end
 deliver(native.openDelay,function()
  local record=NativeDay(offset,day,index);native.current=record and NativeClone(NativeServerRecord(record.recordID) or record);native.selectedIndex={offset,day,index}
  Notify("CALENDAR_OPEN_EVENT")
 end)
end
function CalendarGetEventIndex()if native.selectedIndex then return unpack(native.selectedIndex)end end
