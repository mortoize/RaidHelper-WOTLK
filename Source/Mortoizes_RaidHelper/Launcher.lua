local function __m(value) local L=_G["Mortoizes_RaidHelper_DocumentationLocale"];return L and L:Source(value)or value end
local R=MortoizesRaidHelper
function R:RunAction(action)
 if action=="calendar" then self:OpenCalendar(true) elseif action=="settings" then self:OpenSettings() elseif action=="signup" then
  for _,e in ipairs(self:EventList()) do local s=self:OwnWorkingCopy(e);if e.state=="published" and self:Civil(e.start)>=(self:ServerNow() or 0) and s.revision>0 and s.response~="no" then self:OpenSignupEditor(e);return end end
  self.profile.ownFilter=true;self:OpenCalendar()
 elseif action=="new" then self:OpenEventEditor() elseif action=="sync" then self:RequestSync() elseif action=="help" then self:OpenSettings("help") end
end
function R:LauncherClick(button,mouse)
 if button.dragging or self:Now()<(button.suppress or 0) then return end
 local shift=IsShiftKeyDown and IsShiftKeyDown();local alt=IsAltKeyDown and IsAltKeyDown();local ctrl=IsControlKeyDown and IsControlKeyDown()
 if (shift and 1 or 0)+(alt and 1 or 0)+(ctrl and 1 or 0)>1 or ctrl then return end
 local key=shift and mouse=="LeftButton" and "shift" or alt and mouse=="LeftButton" and "alt" or not shift and not alt and ({LeftButton="left",RightButton="right",MiddleButton="middle"})[mouse]
 if key then self:RunAction(self.profile.bindings[key]) end
end
function R:LauncherTooltip(t)
 t:SetText(__m("|cff76b8e7Mortoize's|r |cffd7b56dRaid Helper|r | ")..self.version,unpack(self.gold))
 local names={calendar=self:T("Calendar","Naptár"),settings=self:T("Settings","Beállítások"),signup=self:T("My signup","Saját jelentkezésem"),new=self:T("New event","Új esemény"),sync=self:T("Sync","Szinkron"),help=self:T("Help","Súgó"),none="-"}
 for _,pair in ipairs({{"left","Left click","Bal kattintás"},{"right","Right click","Jobb kattintás"},{"shift","Shift + left","Shift + bal"},{"alt","Alt + left","Alt + bal"},{"middle","Middle click","Középső gomb"}}) do t:AddLine(self:T(pair[2],pair[3])..": "..tostring(names[self.profile.bindings[pair[1]]]),.85,.87,.9) end
 for _,e in ipairs(self:EventList()) do local own,s=self:OwnEvent(e);if own and self:Civil(e.start)>(self:ServerNow() or 0) then t:AddLine(e.title.." | "..self:DateText(e.start),unpack(self.blue));t:AddLine(s and self:ResponseText(s.response) or self:T("Published comp","Kihirdetett comp"));break end end
 t:AddLine(self:T("Drag to move. Server time.","Húzás: mozgatás. Szerveridő."),.75,.78,.8)
end
function R:PlaceMinimap()
 local b=self.minimapButton;if not b or b:GetParent()~=Minimap then return end
 local angle=math.rad(self.profile.angle);local radius=math.max(Minimap:GetWidth(),Minimap:GetHeight())/2+8
 b:ClearAllPoints();b:SetPoint("CENTER",Minimap,"CENTER",math.cos(angle)*radius,math.sin(angle)*radius)
end
function R:InitLauncher()
 if self.minimapButton then self:UpdateLauncher();return end
 local b=CreateFrame("Button","MortoizesRaidHelperMinimapButton",Minimap);b:SetSize(32,32);b:SetFrameStrata("MEDIUM");b:EnableMouse(true);b:RegisterForClicks("LeftButtonUp","RightButtonUp","MiddleButtonUp");b:RegisterForDrag("LeftButton")
 b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetAllPoints();b.icon:SetTexture(self.icon);b.icon:SetTexCoord(0,1,0,1)
 b:SetScript("OnClick",function(_,mouse)R:LauncherClick(b,mouse)end)
 b:SetScript("OnEnter",function()GameTooltip:SetOwner(b,"ANCHOR_LEFT");R:LauncherTooltip(GameTooltip);GameTooltip:Show()end);b:SetScript("OnLeave",function()GameTooltip:Hide()end)
 b:SetScript("OnDragStart",function()
  if b:GetParent()~=Minimap then return end;b.dragging=true;b:SetScript("OnUpdate",function()
   local x,y=GetCursorPosition();local cx,cy=Minimap:GetCenter();local scale=Minimap:GetEffectiveScale();local atan=math.atan2 or atan2
   R.profile.angle=math.deg(atan(y/scale-cy,x/scale-cx));R:PlaceMinimap()
  end)
 end)
 b:SetScript("OnDragStop",function()b.dragging=nil;b.suppress=R:Now()+.3;b:SetScript("OnUpdate",nil)end)
 self.minimapButton=b;self:PlaceMinimap()
 local L=LibStub and LibStub("LibDataBroker-1.1",true)
 if L then self.broker=L:NewDataObject("Mortoizes_RaidHelper",{type="launcher",text="|cff76b8e7Mortoize's|r |cffd7b56dRaid Helper|r",icon=self.icon,OnClick=function(frame,mouse)R:LauncherClick(frame,mouse)end,OnTooltipShow=function(t)R:LauncherTooltip(t)end}) end
 -- Carbonite collects this same named button. There is one frame/position owner, no second icon.
 if hooksecurefunc then hooksecurefunc(b,"SetParent",function()if b:GetParent()==Minimap then R:Later("minimapRestore",.1,function()R:PlaceMinimap()end) end end) end
 self:UpdateLauncher()
end
function R:UpdateLauncher()
 if not self.minimapButton then return end
 if self.profile.enabled then if self:SendQueueSize()>0 then self:Later("transport",.2,function()R:TransportTick()end) end;if #self.nativeQueue>0 then self:Later("nativeNext",.2,function()R:NativePump()end) end end
 if self.profile.minimap and self.profile.enabled then self.minimapButton:Show() else self.minimapButton:Hide() end
 local C=MortoizeCarboniteRevisited;local dock=C and C.MinimapDock
 if dock and dock.enabled and dock.RegisterButton then dock:RegisterButton(self.minimapButton);dock:RequestLayout() end
end
function R:Slash(text)
 local command=tostring(text or ""):lower():match("^%s*(%S*)")
 if command=="preview" then self:OpenCompPreview() elseif command=="perf" then self:StartPerformanceSample() elseif command=="recovery" then self:OpenCalendarRecovery() elseif command=="debug" then self:OpenNativeDiagnostics() elseif command=="" then self:RunAction("calendar") elseif command=="calendar" then self:OpenCalendar() elseif ({signup=true,new=true,settings=true,help=true,sync=true})[command] then self:RunAction(command) else self:Notice("/mrh [calendar|signup|new|settings|help|sync|perf|preview]") end
end
