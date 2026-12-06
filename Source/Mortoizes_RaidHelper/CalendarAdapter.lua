-- Compatibility facade; all native work uses the single owned session.
local R=MortoizesRaidHelper
function R:NativeWrite(kind,e,callback)
 if self.nativeActive and self.nativeActive.event and self.nativeActive.event.id==e.id then if callback then callback(false,"NATIVE_BUSY") end;return end
 for _,queued in ipairs(self.nativeQueue) do if queued.event and queued.event.id==e.id then if callback then callback(false,"NATIVE_BUSY") end;return end end
 if not self.profile.enabled then if callback then callback(false,"DISABLED") end;return end
 local ready,why=self:NativeReady();if not ready then if callback then callback(false,why or "NATIVE_MISSING") end;return end
 if self.db.journal[e.id] and (self.db.journal[e.id].uncertain or self.db.journal[e.id].phase=="submitted") then if callback then callback(false,"NATIVE_UNCERTAIN") end;return end
 if kind~="delete" then local ok,code=self:PrepareCalendarDescription(e);if not ok then if callback then callback(false,code) end;return end end
 self:NativeEnqueue({kind=kind,event=self:Copy(e),nativeFingerprint=e.nativeLinkFingerprint,restoreFingerprint=e.nativeRestoreFingerprint,callback=function(ok,code,info)
  if ok and info then e.nativeRecord=self:NativeRecordKey(info) end
  if callback then callback(ok,code,info) end
 end,frozenBase=true,baseRevision=self.data.events[e.id] and self.data.events[e.id].revision})
end

function R:NativeVerify(e,callback,witness)
 local ready,why=self:NativeReady();if not ready then callback(false,why or "NATIVE_MISSING");return end
 self:NativeEnqueue({kind="verify",event=self:Copy(e),callback=callback,witness=witness})
end

function R:NativeRSVP(e,response,callback)
 if not self:NativeReady() then callback(false,"NATIVE_MISSING");return end
 self:NativeEnqueue({kind="rsvp",event=self:Copy(e),response=response,callback=callback})
end

