local R=MortoizesRaidHelper
local f=CreateFrame("Frame");R.driver=f
local function initialized()
 if not R:Init(MortoizesRaidHelperDB,MortoizesRaidHelperCharDB) then R:Notice(R:ErrorText(R.blocked));return end
 MortoizesRaidHelperDB=R.db;MortoizesRaidHelperCharDB={schemaVersion=2,profile=R.profile}
 if not ElvUI then R:Notice(R:ErrorText("NO_ELVUI"));return end
 R:InstallOptions();R:InitLauncher();R:MRCBridge();R:NativeReady();R:ScheduleReminders();R:PruneCache()
 if R.scope and GuildRoster then GuildRoster() end
 SLASH_MORTOIZESRAIDHELPER1="/mrh";if not _G.SLASH_RAIDHELPER1 then SLASH_MORTOIZESRAIDHELPER2="/raidhelper" end;SlashCmdList.MORTOIZESRAIDHELPER=function(msg)R:Slash(msg)end
 for _,event in ipairs({"CHAT_MSG_ADDON","GUILD_ROSTER_UPDATE","PLAYER_GUILD_UPDATE","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","ADDON_LOADED","CALENDAR_OPEN_EVENT","CALENDAR_NEW_EVENT","CALENDAR_UPDATE_EVENT","CALENDAR_UPDATE_EVENT_LIST","CALENDAR_UPDATE_INVITE_LIST","CALENDAR_UPDATE_ERROR","CALENDAR_CLOSE_EVENT","CALENDAR_ACTION_PENDING","PLAYER_LOGOUT","DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED"}) do f:RegisterEvent(event) end
 if hooksecurefunc and GuildControlSetRank then hooksecurefunc("GuildControlSetRank",function(rank)R.selectedNativeRank=rank end) end
 local E=ElvUI[1];if E and hooksecurefunc and E.UpdateMedia then hooksecurefunc(E,"UpdateMedia",function()R:ProfileChanged()end) end
 R:Later("initialSync",2+math.random()*3,function()R:RequestSync()end)
 for _,item in pairs(R.outbox or {}) do if item.state~="ack" then item.attempts=0;R:Later("retry:"..item.request.operationID,5+math.random()*3,function()R:RetryOwn(item)end) end end
 -- Journals are displayed for explicit reconciliation. Native writes never resume on login.
 if next(R.db.journal) then R:Notice(R:T("A native/publication result needs reconciliation in Organizing.","Natív/kihirdetési eredmény egyeztetésre vár a Szervezés fülön.")) end
end
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent",function(_,event,...)
 if event=="PLAYER_LOGIN" then initialized();return end;if not R.db or R.blocked then return end
 if event=="CHAT_MSG_ADDON" then R:ReceivePacket(...)
 elseif event=="GUILD_ROSTER_UPDATE" then R:QueueRosterRefresh()
 elseif event=="PLAYER_GUILD_UPDATE" then
  local scope=R.scope;local nativeGuild=GetGuildInfo("player")
  local realm=GetRealmName and GetRealmName() or "";local faction=UnitFactionGroup and UnitFactionGroup("player") or ""
  local nativeScope=nativeGuild and realm..":"..faction..":"..nativeGuild or nil
  -- Metadata notifications for an unchanged scope share the existing fresh-reader job.
  if nativeGuild==R.guild and nativeScope==scope then R:QueueRosterRefresh();return end
  if nativeGuild~=R.guild and R.nativeActive then R:NativeFinish(false,"EVENT_SCOPE") end
  if nativeGuild~=R.guild then for _,window in pairs(R.windows) do if window.dirty and window.saveLocal then window.saveLocal() end;window.dirty=nil;window:Hide() end end
  R:RefreshScope();if scope~=R.scope then R.nativeQueue={};R.sendQueue={};R.assemblies={};R.nativeActive=nil;R.signupPages={};R.logicalImports={};R.logicalExports={};R.indexBuilds={};for key in pairs(R.jobs) do if key~="settings" and key~="performanceSample" and key~="guildRosterRefresh" then R.jobs[key]=nil end end;R:RequestSync() end;R:Changed()
 elseif event=="PLAYER_REGEN_ENABLED" then R:Later("transport",.5+math.random(),function()R:TransportTick();R:NativePump()end);R:ScheduleReminders()
 elseif event=="ADDON_LOADED" then R:MRCBridge();R:UpdateLauncher()
 elseif event=="PLAYER_LOGOUT" then R:PruneCache()
 elseif event=="DISPLAY_SIZE_CHANGED" or event=="UI_SCALE_CHANGED" then R:ProfileChanged()
 else R:NativeEvent(event,...) end
end)
