-- Offline C/UI primitives, never an implementation of MRH domain functions.
clock=0;player=player or "Leader";guild="TestGuild";combat=false;isAdmin=true;rankSelected=1
STANDARD_TEXT_FONT="Fonts\\FRIZQT__.TTF";UISpecialFrames={};SlashCmdList={};frames={};sent={};native={events={},current=nil,writes=0,errors=false,notifications=true}
hardwareInput=false;native.autoSubmitClicks=true;native.blockedWrites=0;native.userClicks=0
CALENDAR_EVENTTYPE_RAID=1;CALENDAR_EVENTTYPE_OTHER=5
CALENDAR_INVITETYPE_SIGNUP=2;CALENDAR_INVITESTATUS_NOT_SIGNEDUP=8;CALENDAR_INVITESTATUS_SIGNEDUP=7;CALENDAR_INVITESTATUS_TENTATIVE=9;CALENDAR_INVITESTATUS_ACCEPTED=2;CALENDAR_INVITESTATUS_DECLINED=3;CALENDAR_INVITESTATUS_CONFIRMED=4;CALENDAR_INVITESTATUS_OUT=5;CALENDAR_INVITESTATUS_STANDBY=6
function GetTime()return clock end;function time()return 1796040000 end
function GetRealmName()return "Lordaeron" end;function UnitFactionGroup()return "Alliance" end;function UnitName()return player end
function UnitClass()return "Paladin","PALADIN" end;function UnitLevel()return 80 end
function GetGuildInfo()return guild,"Officer",player=="Leader" and 0 or 1 end
function GetNumGuildMembers()return 4 end
function GetGuildRosterInfo(i)local names={"Leader","Member","Alt","Other"};return names[i],i==1 and "Officer" or "Raider",i==1 and 0 or 1,80,"Paladin",nil,nil,nil,true,nil,"PALADIN" end
function CanEditOfficerNote()return isAdmin end;function CanEditGuildEvent()return isAdmin end
function GuildControlGetNumRanks()return 2 end;function GuildControlGetRankName(i)return i==1 and "Officer" or "Raider" end
function GuildControlSetRank(i)rankSelected=i end
function GuildControlGetRankFlags()return true,true,true,true,true,true,true,true,true,true,true,rankSelected==1 end
function InCombatLockdown()return combat end
function GetGameTime()return 12,0 end;function CalendarGetDate()return 2,11,30,2026 end
function CalendarGetMonth(offset)offset=offset or 0;local m=11+offset;local y=2026;while m>12 do m=m-12;y=y+1 end;while m<1 do m=m+12;y=y-1 end;return m,y,30,1 end
function CalendarGetNumDayEvents(offset,day)local m,y=CalendarGetMonth(offset);local n=0;for _,e in ipairs(native.events) do if e.start.month==m and e.start.year==y and e.start.day==day then n=n+1 end end;return n end
function NativeDay(offset,day,index)local m,y=CalendarGetMonth(offset);local n=0;for _,e in ipairs(native.events) do if e.start.month==m and e.start.year==y and e.start.day==day then n=n+1;if n==index then return e end end end end
function CalendarGetDayEvent(offset,day,index)local e=NativeDay(offset,day,index);return e.title,e.start.hour,e.start.minute,"GUILD_EVENT" end
function Notify(event,...)if native.notifications and event~=native.dropEvent then MortoizesRaidHelper:NativeEvent(event,...) end end
function hooksecurefunc(name,hook)
 local original=_G[name]
 local function pack(...)return {n=select("#",...),...}end
 _G[name]=function(...)local result=pack(original(...));hook(...);return unpack(result,1,result.n)end
end
function CalendarOpenEvent(offset,day,index)native.current=NativeDay(offset,day,index);Notify("CALENDAR_OPEN_EVENT") end
function CalendarNewGuildEvent()native.current={title="",description="",creator=player,start={year=2026,month=11,day=30,hour=12,minute=0},status=2,locked=false} end
function CalendarGetEventInfo()local e=native.current;if not e then return end;return e.title,e.description,e.creator,1,1,25,0,1,e.start.month,e.start.day,e.start.year,e.start.hour,e.start.minute,nil,nil,nil,nil,nil,nil,e.locked,false,false,(e.responses and e.responses[player]) or (player==e.creator and e.status or CALENDAR_INVITESTATUS_NOT_SIGNEDUP),2,"GUILD_EVENT" end
function CalendarEventCanEdit()return isAdmin end
function CalendarEventSetTitle(v)native.current.title=v end;function CalendarEventSetDescription(v)native.current.description=v end
function CalendarEventSetDate(m,d,y)native.current.start.month=m;native.current.start.day=d;native.current.start.year=y end
function CalendarEventSetTime(h,m)native.current.start.hour=h;native.current.start.minute=m end
function CalendarEventSetType(value)native.current.eventType=value end
function CalendarEventGetTextures()return "Icecrown Citadel","Interface\\LFGFrame\\LFGIcon-IcecrownCitadel",2,"10 Player","Icecrown Citadel","Interface\\LFGFrame\\LFGIcon-IcecrownCitadel",2,"25 Player","The Ruby Sanctum","Interface\\LFGFrame\\LFGIcon-RubySanctum",2,"10 Player","The Ruby Sanctum","Interface\\LFGFrame\\LFGIcon-RubySanctum",2,"25 Player" end
function CalendarEventSetTextureID(value)native.current.textureID=value end
function CalendarEventSetLocked()native.current.locked=true end;function CalendarEventClearLocked()native.current.locked=false end
function CalendarAddEvent()if not hardwareInput then native.blockedWrites=native.blockedWrites+1;return end;native.writes=native.writes+1;if not native.errors then native.events[#native.events+1]=native.current;Notify("CALENDAR_NEW_EVENT");Notify("CALENDAR_UPDATE_EVENT_LIST") end end
function CalendarUpdateEvent()if not hardwareInput then native.blockedWrites=native.blockedWrites+1;return end;native.writes=native.writes+1;if not native.errors then Notify("CALENDAR_UPDATE_EVENT") end end
function SetNativeResponse(value)native.current.status=value;native.current.responses=native.current.responses or {};native.current.responses[player]=value;Notify("CALENDAR_UPDATE_INVITE_LIST")end
function CalendarRemoveEvent()SetNativeResponse(8)end
function CalendarContextSelectEvent(offset,day,index)native.context=NativeDay(offset,day,index)end
function CalendarContextEventRemove()
 if not hardwareInput then native.blockedWrites=native.blockedWrites+1;return end
 native.writes=native.writes+1;native.deletes=(native.deletes or 0)+1
 if not native.errors then for i,e in ipairs(native.events)do if e==native.context then table.remove(native.events,i);break end end;native.current=nil;Notify("CALENDAR_UPDATE_EVENT_LIST") end
end
function CalendarEventSignUp()SetNativeResponse(7)end
function CalendarEventAvailable()CalendarEventSignUp()end;function CalendarEventTentative()SetNativeResponse(9)end
function CalendarEventDecline()SetNativeResponse(3)end
function CalendarCanAddEvent()return native.canAdd~=false and (native.current.eventType~=1 or native.current.textureID~=nil) end
function OpenCalendar()native.refreshes=(native.refreshes or 0)+1;Notify("CALENDAR_UPDATE_EVENT_LIST")end
function SendAddonMessage(prefix,body,channel,target)sent[#sent+1]={prefix,body,channel,player,target,clock}end
function LoadAddOn()return true end
local Frame={}
function Frame:SetScript(e,fn)self.scripts[e]=fn end;function Frame:GetScript(e)return self.scripts[e] end
function Frame:HookScript(e,fn)local old=self.scripts[e];self.scripts[e]=function(...)if old then old(...) end;fn(...)end end
function Frame:RegisterEvent(e)self.events[e]=true end;function Frame:UnregisterEvent(e)self.events[e]=nil end
function Frame:SetSize(w,h)self.w=w;self.h=h end;function Frame:GetWidth()return self.w or 100 end;function Frame:GetHeight()return self.h or 26 end
function Frame:SetWidth(v)self.w=v end;function Frame:SetHeight(v)self.h=v end
function Frame:SetPoint(point,relative,relativePoint,x,y)
 if type(relative)=="number" then x,y,relativePoint,relative=relative,relativePoint,point,self.parent or UIParent
 elseif relative==nil then relative,relativePoint,x,y=self.parent or UIParent,point,0,0
 elseif type(relativePoint)=="number" then x,y,relativePoint=relativePoint,x,point end
 self.points[#self.points+1]={point,relative,relativePoint or point,x or 0,y or 0}
end
function Frame:GetPoint(i)return unpack(self.points[i or 1] or {"CENTER",UIParent,"CENTER",0,0}) end
function Frame:GetNumPoints()return #self.points end;function Frame:ClearAllPoints()self.points={}end
function Frame:SetAllPoints(f)self.allPoints=f;self.w=f and f:GetWidth() or self.parent:GetWidth();self.h=f and f:GetHeight() or self.parent:GetHeight()end
function Frame:GetParent()return self.parent end;function Frame:SetParent(f)self.parent=f end
function Frame:GetChildren()local children={};for _,f in ipairs(frames)do if f.parent==self and f.kind~="FontString" and f.kind~="Texture" then children[#children+1]=f end end;return unpack(children)end
function Frame:GetName()return self.name end;function Frame:GetObjectType()return self.kind end
function Frame:Show()local was=self.shown;self.shown=true;if not was and self.scripts.OnShow then self.scripts.OnShow(self) end end
function Frame:Hide()local was=self.shown;self.shown=false;if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
function Frame:IsShown()return self.shown end;function Frame:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible()) end
function Frame:SetText(v)self.text=tostring(v or "");if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end;function Frame:GetText()return self.text or "" end
function Frame:SetFont(path,size,flags)self.font={path,size,flags}end;Frame.FontTemplate=Frame.SetFont
function Frame:SetTextColor(...)self.color={...}end
function Frame:SetBackdropBorderColor(...)self.border={...}end;function Frame:GetBackdropBorderColor()return unpack(self.border or {.2,.3,.4,.65}) end
function Frame:SetBackdropColor(...)self.bg={...}end;function Frame:SetTemplate(v)self.template=v end
function Frame:SetFocus()self.focus=true;if self.scripts.OnEditFocusGained then self.scripts.OnEditFocusGained(self) end end
function Frame:ClearFocus()self.focus=false;if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end end;function Frame:HasFocus()return self.focus end
function Frame:SetChecked(v)self.checked=v and true or false end;function Frame:GetChecked()return self.checked end
function Frame:Enable()self.disabled=false end;function Frame:Disable()self.disabled=true end;function Frame:SetEnabled(v)self.disabled=not v end
function Frame:SetBlinkSpeed(v)self.blink=v end;function Frame:GetBlinkSpeed()return self.blink or 0 end
function Frame:SetMaxLetters(v)self.maxLetters=v end;function Frame:GetMaxLetters()return self.maxLetters end
function Frame:SetFrameLevel(v)self.level=v end;function Frame:GetFrameLevel()return self.level or 1 end
function Frame:SetFrameStrata(v)self.strata=v end;function Frame:GetFrameStrata()return self.strata or self.parent and self.parent:GetFrameStrata() or "MEDIUM" end
function Frame:SetScale(v)self.scale=v end;function Frame:GetScale()return self.scale or 1 end;function Frame:GetEffectiveScale()return self:GetScale() end
function Frame:SetScrollChild(v)self.scrollChild=v end
function Frame:SetVerticalScroll(v)self.scroll=v end
function Frame:GetVerticalScroll()return self.scroll or 0 end
-- A raw native Button can have no text region, especially with empty text.
-- GetFontString is a getter; it must never fabricate the missing region.
function Frame:GetFontString()return self.fontString end
function Frame:SetFontString(value)self.fontString=value end
function Frame:CreateFontString()return CreateFrame("FontString",nil,self)end;function Frame:CreateTexture()return CreateFrame("Texture",nil,self)end
function Frame:SetTexture(v,g,b,a)self.texture=v;self.textureColor=type(v)=="number" and {v,g or 0,b or 0,a or 1} or nil end;function Frame:SetTexCoord(...)self.texCoords={...}end
function Frame:SetDrawLayer(value)self.drawLayer=value end
for _,key in ipairs({"EnableMouse","EnableMouseWheel","EnableKeyboard","SetClampedToScreen","SetMovable","RegisterForDrag","RegisterForClicks","SetNormalFontObject","SetTextInsets","SetAutoFocus","SetMultiLine","SetJustifyH","SetJustifyV","StartMoving","StopMovingOrSizing","Raise","SetOwner","AddLine","AddMessage","SetAlpha","SetVertexColor"}) do Frame[key]=function(self,...)self[key.."Value"]={...}end end
function CreateFrame(kind,name,parent,template)local f=setmetatable({kind=kind,name=name,parent=parent,templateName=template,scripts={},events={},points={},shown=true,level=parent and parent:GetFrameLevel()+1 or 1},{__index=Frame});frames[#frames+1]=f;if name then _G[name]=f end;if template=="UIPanelScrollFrameTemplate" then CreateFrame("Slider",name.."ScrollBar",f) end
 if template=="UIDropDownMenuTemplate" then f:SetSize(40,32);local text=CreateFrame("FontString",name.."Text",f);text:SetHeight(10);text:SetPoint("RIGHT",f,"RIGHT",-43,2);CreateFrame("Button",name.."Button",f);for _,part in ipairs({"Left","Middle","Right"})do CreateFrame("Texture",name..part,f)end end
 return f end
UIParent=CreateFrame("Frame","UIParent");UIParent:SetSize(1920,1080)
Minimap=CreateFrame("Frame","Minimap",UIParent);Minimap:SetSize(140,140)
GameTooltip=CreateFrame("Frame");DEFAULT_CHAT_FRAME=CreateFrame("Frame");UIErrorsFrame=CreateFrame("Frame")
function UIDropDownMenu_SetWidth(f,v)f.w=v;_G[f:GetName().."Text"]:SetWidth(v-25)end
function UIDropDownMenu_SetText(f,v)_G[f:GetName().."Text"]:SetText(v)end
function UIDropDownMenu_SetSelectedValue(f,v)f.selectedValue=v end
function UIDropDownMenu_Initialize(f,fn)f.initialize=fn end;function UIDropDownMenu_CreateInfo()return {}end
function UIDropDownMenu_AddButton(info)if activeDropdown then activeDropdown.entries[#activeDropdown.entries+1]=info end end
function dropdownEntries(f)
 if f.mrhWidget then local w=f.mrhWidget;local result={};for _,value in ipairs(w.order)do local selected=value;result[#result+1]={value=selected,func=function()w.callbacks.OnValueChanged(w,"OnValueChanged",selected)end}end;return result end
 activeDropdown=f;f.entries={};f.initialize(f,1);activeDropdown=nil;return f.entries
end
function IsShiftKeyDown()return shift end;function IsAltKeyDown()return alt end;function IsControlKeyDown()return ctrl end
function PlaySound(v)lastSound=v end
ElvUI={{db={general={fontSize=12,fontStyle="OUTLINE"}},media={normFont=STANDARD_TEXT_FONT},Options={args={}},GetModule=function()return {HandleButton=function(_,f)f.nativeButton=true end,HandleCheckBox=function(_,f)f.nativeCheck=true end,HandleScrollBar=function(_,f)f.nativeScroll=true end,HandleDropDownBox=function(_,f)f.nativeDrop=true end}end,CreateMover=function(_,f,name)CreateFrame("Frame",name,UIParent);f.mover=_G[name] end,MortoizeOpenOptions=function(_,v)openedOptions=v end}}
-- Portable AceGUI interface recorder. Actual Dropdown/Pullout and item bodies
-- are exercised separately in the installed-library native integration test.
local gui={serial=0,versions={},constructors={}}
function gui:GetWidgetVersion(kind)if self.versions[kind]then return self.versions[kind]end;if kind=='CheckBox'or kind=='MultiLineEditBox'or kind=='Dropdown'then return 1 end end
function gui:RegisterWidgetType(kind,constructor,version)self.versions[kind]=version;self.constructors[kind]=constructor end
function gui:Create(kind)
 self.serial=self.serial+1
 local frame=CreateFrame("Frame","FixtureDropdown"..self.serial,UIParent);local w={frame=frame,callbacks={},list={},order={}};frame:SetSize(200,26)
 function w:SetLabel(value)if self.text then self.text:SetText(value)end end;function w:SetWidth(v)frame:SetWidth(v)end;function w:SetHeight(v)frame:SetHeight(v)end
 function w:SetCallback(name,callback)self.callbacks[name]=callback end
 function w:SetDisabled(v)self.disabled=v end
 if kind=="CheckBox" then
  frame.kind="Button";frame.nativeCheck=true;w.text=frame:CreateFontString();w.text:SetPoint("TOPLEFT",28,-4);w.text:SetWidth(frame:GetWidth()-28);w.check=frame:CreateTexture()
  function w:SetTriState()end;function w:SetValue(v)self.value=v;if v then self.check:Show()else self.check:Hide()end end;function w:GetValue()return self.value end
  frame:SetScript("OnMouseUp",function()if not w.disabled then w:SetValue(not w.value);if w.callbacks.OnValueChanged then w.callbacks.OnValueChanged(w,"OnValueChanged",w.value)end end end);return w
 elseif kind=="MultiLineEditBox" then
  w.editBox=CreateFrame("EditBox",nil,frame);w.scrollFrame=CreateFrame("ScrollFrame",nil,frame);w.scrollBG=CreateFrame("Frame",nil,frame);w.scrollFrame:SetScrollChild(w.editBox)
  w.editBox:SetParent(w.scrollFrame);w.scrollFrame:SetPoint("TOPLEFT",4,-4);w.editBox:SetPoint("TOPLEFT",w.scrollFrame,"TOPLEFT",0,0);w.scrollBG:SetAllPoints(frame);w.scrollBG:SetTemplate("Default")
  function w:SetWidth(v)frame:SetWidth(v);self.scrollFrame:SetWidth(v-24);self.editBox:SetWidth(v-24)end
  function w:SetHeight(v)frame:SetHeight(v);self.scrollFrame:SetHeight(v-8);self.editBox:SetHeight(v-8)end
  function w:DisableButton(v)self.disablebutton=v end;function w:SetNumLines(v)self.numlines=v end;function w:SetMaxLetters(v)self.editBox:SetMaxLetters(v)end
  w.editBox:SetMultiLine(true);w.editBox:SetScript("OnTextChanged",function(edit,user)if user and w.callbacks.OnTextChanged then w.callbacks.OnTextChanged(w,"OnTextChanged",edit:GetText())end end);return w
 end
 assert(kind=="Dropdown",kind)
 w.text=frame:CreateFontString();w.button=CreateFrame("Button",nil,frame);w.button_cover=CreateFrame("Button",nil,frame)
 w.pullout={frame=CreateFrame("Frame",nil,UIParent)};function w.pullout:Open()self.frame:Show()end;function w.pullout:Close()self.frame:Hide()end;w.pullout:Close()
 w.button_cover:SetScript("OnClick",function()if not w.disabled then w.pullout:Open()end end)
 function w:SetLabel()end;function w:SetWidth(v)frame:SetWidth(v)end;function w:SetHeight(v)frame:SetHeight(v)end
 function w:SetList(list,order)self.list=list;self.order=order end;function w:SetValue(v)self.value=v;self.text:SetText(self.list[v] or "")end
 function w:GetValue()return self.value end;function w:SetText(v)self.text:SetText(v)end;function w:SetDisabled(v)self.disabled=v end
 function w:SetCallback(name,callback)self.callbacks[name]=callback end
 return w
end
LibStub=setmetatable({libs={["AceGUI-3.0"]=gui},minors={["AceGUI-3.0"]=1},minor=1},{__call=function(self,name,silent)return self.libs[name]end})
function advance(seconds)
 local previous=hardwareInput;hardwareInput=false
 for _=1,math.ceil(seconds*10) do clock=clock+.1;local fn=MortoizesRaidHelper.driver and MortoizesRaidHelper.driver:GetScript("OnUpdate");if fn then fn(MortoizesRaidHelper.driver,.1) end
  local prompt=MortoizesRaidHelper.windows.NativeCommit
  if native.autoSubmitClicks and prompt and prompt:IsShown() then hardwareInput=true;native.userClicks=native.userClicks+1;prompt.confirm:GetScript("OnClick")(prompt.confirm,"LeftButton");hardwareInput=false end
 end;hardwareInput=previous
end
