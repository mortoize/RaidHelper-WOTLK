local R=MortoizesRaidHelper
function R:Style(f,button)
 local E=ElvUI and ElvUI[1];local S=E and E.GetModule and E:GetModule("Skins",true)
 if button and S and S.HandleButton then S:HandleButton(f) elseif f.SetTemplate then f:SetTemplate("Default") end
 if not button and f.SetBackdropColor and E and E.media and E.media.backdropcolor then f:SetBackdropColor(unpack(E.media.backdropcolor)) end
end
function R:Font(fs,size,color)
 local E=ElvUI and ElvUI[1];local general=E and E.db and E.db.general or {};local media=E and E.media or {}
 local font=media.normFont or STANDARD_TEXT_FONT;local style=general.fontStyle or "OUTLINE"
 if fs.FontTemplate then fs:FontTemplate(font,size or general.fontSize or 12,style) else fs:SetFont(font,size or general.fontSize or 12,style) end
 if color then fs:SetTextColor(unpack(color)) end
 self.fonts=self.fonts or setmetatable({},{__mode="k"});self.fonts[fs]={size=size,color=color}
end
function R:Label(parent,text,x,y,width,size,color)
 local fs=parent:CreateFontString(nil,"OVERLAY");fs:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);if width then fs:SetWidth(width) end;fs:SetJustifyH("LEFT");fs:SetJustifyV("TOP");self:Font(fs,size,color);fs:SetText(text or "");self.localizedFrames=self.localizedFrames or {};if self.translations and self.translations[text] then self.localizedFrames[fs]=text end;return fs
end
function R:Button(parent,text,x,y,width,fn)
 local b=CreateFrame("Button",nil,parent);b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);b:SetSize(width,26);b:SetNormalFontObject("GameFontHighlight")
 -- Empty text on an untemplated 3.3.5 Button need not create a FontString.
 local label=b:GetFontString()
 if not label then label=b:CreateFontString(nil,"OVERLAY");label:SetPoint("LEFT",b,"LEFT",4,0);label:SetPoint("RIGHT",b,"RIGHT",-4,0);label:SetJustifyH("CENTER");b:SetFontString(label) end
 local L=_G["Mortoizes_RaidHelper_DocumentationLocale"];if L then L:FitButton(b,label)end
 b:SetText(text or "");self:Style(b,true);self:Font(label);b.mrhIdleBorder={b:GetBackdropBorderColor()};b:SetScript("OnClick",function(...)return R:UserAction(fn,...)end);self.localizedFrames=self.localizedFrames or {};if self.translations and self.translations[text] then self.localizedFrames[b]=text end;return b
end
function R:HeaderButton(f,text,x,width,fn)
 local button=self:Button(f,text,x,6,width,fn);f.headerButtons=f.headerButtons or {};f.headerButtons[#f.headerButtons+1]=button
 f.dragWidth=math.min(f.dragWidth or f:GetWidth(),x-8);f.handle:ClearAllPoints();f.handle:SetPoint("TOPLEFT",0,0);f.handle:SetWidth(math.max(40,f.dragWidth));f.title:SetWidth(math.max(40,f.dragWidth-48))
 button:SetFrameLevel(f:GetFrameLevel()+30);return button
end
function R:CalendarBlocked(blocked)
 local main=self.windows.Calendar;if not main then return end
 if main.blocker then if blocked then main.blocker:Show() else main.blocker:Hide() end end
 for _,button in ipairs(main.headerButtons or {}) do self:Enable(button,not blocked) end
end
function R:ActiveButton(button,active)
 button.mrhSelected=active and true or false
 button.mrhIdleBorder=button.mrhIdleBorder or {button:GetBackdropBorderColor()}
 button:SetBackdropBorderColor(unpack(active and self.blue or button.mrhIdleBorder))
 local fs=button.GetFontString and button:GetFontString();if fs then
  local E=ElvUI and ElvUI[1];local color=active and self.blue or E and E.media and E.media.textcolor
  if color then fs:SetTextColor(unpack(color)) else local c=HIGHLIGHT_FONT_COLOR or {r=1,g=1,b=1};fs:SetTextColor(c.r,c.g,c.b) end
 end
 if not button.mrhSelectionHooks then button.mrhSelectionHooks=true;button:HookScript("OnEnter",function()if button.mrhSelected then button:SetBackdropBorderColor(unpack(R.blue)) end end);button:HookScript("OnLeave",function()button:SetBackdropBorderColor(unpack(button.mrhSelected and R.blue or button.mrhIdleBorder))end) end
end
function R:Section(parent,title,x,y,width,height)
 local f=CreateFrame("Frame",nil,parent);f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);f:SetSize(width,height);self:Style(f);f:EnableMouse(false);f:SetBackdropBorderColor(unpack(self.gold));f.titleLabel=self:Label(f,title,10,6,width-20,nil,self.gold);return f
end
function R:Focus(edit,off)
 local b=edit.mrhBorder and edit.mrhBorder() or edit.backdrop or edit;local active=not off and edit:HasFocus() and not edit.mrhDisabled and (not edit.mrhOwner or edit.mrhOwner())
 if active and not edit.mrhRest then edit.mrhRest={b:GetBackdropBorderColor()} end
 edit.mrhWriting=true
 if active then b:SetBackdropBorderColor(unpack(self.blue)) elseif edit.mrhRest then b:SetBackdropBorderColor(unpack(edit.mrhRest));edit.mrhRest=nil end
 edit.mrhWriting=nil
end
function R:Enable(frame,on)
 if frame.mrhWidget then frame.mrhDisabled=not on;frame.mrhWidget:SetDisabled(not on)
 elseif frame:GetObjectType()=="EditBox" then frame.mrhDisabled=not on;frame:EnableMouse(on);frame:EnableKeyboard(on);if not on then frame:ClearFocus();self:Focus(frame,true) end
 elseif on then frame:Enable() else frame:Disable() end
end
function R:BindFocus(edit,owner,border)
 edit.mrhOwner=owner;edit.mrhBorder=border
 if edit.mrhBlinkBefore==nil and edit.GetBlinkSpeed then edit.mrhBlinkBefore=edit:GetBlinkSpeed() end;edit:SetBlinkSpeed(.5)
 if edit.mrhBound then self:Focus(edit);return end;edit.mrhBound=true
 for _,event in ipairs({"OnEditFocusGained","OnEditFocusLost","OnHide","OnShow","OnEnter","OnLeave"}) do local ev=event;edit:HookScript(event,function()R:Focus(edit,ev=="OnHide" or ev=="OnEditFocusLost" or owner and not owner())end) end
 local b=border and border() or edit.backdrop or edit
 if hooksecurefunc and b and b.SetBackdropBorderColor then hooksecurefunc(b,"SetBackdropBorderColor",function(_,r,g,blue,a)
  if not edit.mrhWriting and edit.mrhRest and (r~=R.blue[1] or g~=R.blue[2] or blue~=R.blue[3] or a~=1) then edit.mrhRest={r,g,blue,a};R:Focus(edit) end
 end) end
end
function R:Input(parent,text,x,y,width,height,multiline,change,limit)
 if multiline then return self:MultiInput(parent,text,x,y,width,height,change,limit) end
 local edit=CreateFrame("EditBox",nil,parent);edit:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);edit:SetSize(width,height or 26);self:Style(edit);self:Font(edit);edit:SetAutoFocus(false);edit:SetMultiLine(multiline and true or false);edit:SetTextInsets(6,6,4,4);edit:SetMaxLetters(limit or 1024);edit:SetText(text or "");self:BindFocus(edit)
 edit:SetScript("OnEscapePressed",function()edit:ClearFocus();if parent.mrhWindow then R:RequestClose(parent.mrhWindow) end end)
 edit:SetScript("OnEnterPressed",multiline and nil or function()edit:ClearFocus()end)
 edit:SetScript("OnTextChanged",function(_,user)if not edit.loading and change then change(edit:GetText(),user) end end)
 self:RegisterInput(edit,parent);return edit
end
function R:RegisterInput(edit,parent)
 local owner=parent;while owner and not owner.mrhWindow do owner=owner:GetParent() end;owner=owner and owner.mrhWindow
 if owner then owner.inputs=owner.inputs or {};owner.inputs[#owner.inputs+1]=edit;edit:SetScript("OnTabPressed",function()
  local index;for i,f in ipairs(owner.inputs) do if f==edit then index=i;break end end
  local direction=IsShiftKeyDown and IsShiftKeyDown() and -1 or 1
  for step=1,#owner.inputs do local nextInput=owner.inputs[(index-1+step*direction)%#owner.inputs+1];if nextInput:IsVisible() and not nextInput.mrhDisabled then edit:ClearFocus();nextInput:SetFocus();break end end
 end) end
end
function R:SetInput(edit,value)edit.loading=true;edit:SetText(tostring(value or ""));edit.loading=nil end
function R:OwnWidget(widget,parent,x,y,width)
 local frame=widget.frame;frame:SetParent(parent);frame:ClearAllPoints();frame:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);widget:SetWidth(width);frame.mrhWidget=widget
 frame.mrhRelayer=function()R:ControlLayers(frame,parent:GetFrameLevel()+2,parent:GetFrameStrata())end
 frame:HookScript("OnShow",frame.mrhRelayer);frame.mrhRelayer();frame:Show();self.widgetControls=self.widgetControls or {};self.widgetControls[#self.widgetControls+1]=frame
 return frame
end
function R:RelayerWidgets()
 for _,controls in ipairs({self.dropdownControls or {},self.widgetControls or {}}) do for _,control in ipairs(controls) do if control:IsVisible() and control.mrhRelayer then control.mrhRelayer() end end end
end
function R:MultiInput(parent,text,x,y,width,height,change,limit)
 local gui=self:WidgetGUI();local kind=gui:GetWidgetVersion("MultiLineEditBox-ElvUI")and"MultiLineEditBox-ElvUI"or"MultiLineEditBox"
 local widget=gui:Create(kind);widget:SetLabel("");widget:DisableButton(true);widget:SetNumLines(6);widget:SetMaxLetters(limit or 1024)
 local frame=self:OwnWidget(widget,parent,x,y,width);widget:SetHeight(height or 132)
 local edit=widget.editBox;edit.mrhInputFrame=frame;edit.mrhWidget=widget;edit:SetAutoFocus(false);self:Font(edit);self:SetInput(edit,text)
 self:BindFocus(edit,nil,function()return widget.scrollFrame.backdrop or widget.scrollBG end)
 widget:SetCallback("OnTextChanged",function(_,_,value)if not edit.loading and change then change(value,true) end end)
 self:RegisterInput(edit,parent);return edit
end
function R:Checkbox(parent,text,x,y,width,fn)
 local widget=self:WidgetGUI():Create("CheckBox");widget:SetLabel(text);widget:SetTriState(false)
 local b=self:OwnWidget(widget,parent,x,y,width);self:Font(widget.text);b.label=widget.text
 self.localizedFrames=self.localizedFrames or {};if self.translations and self.translations[text] then self.localizedFrames[widget.text]=text end
 b.SetChecked=function(_,value)widget:SetValue(value and true or false)end;b.GetChecked=function()return widget:GetValue() and true or false end
 widget:SetCallback("OnValueChanged",function(_,_,value)if fn then fn(value and true or false) end end);return b
end
function R:WidgetGUI()
 local gui=LibStub and LibStub("AceGUI-3.0",true)
 if (not self.widgetsChecked or not gui or not gui.GetWidgetVersion or not gui:GetWidgetVersion("Dropdown")) and LoadAddOn and not self.loadingWidgets then
  self.loadingWidgets=true;pcall(LoadAddOn,"ElvUI_Options");self.loadingWidgets=nil;self.widgetsChecked=true;gui=LibStub and LibStub("AceGUI-3.0",true)
 end
 return gui and gui.GetWidgetVersion and gui:GetWidgetVersion("Dropdown") and gui or nil
end
function R:ControlLayers(frame,level,strata)
 frame:SetFrameStrata(strata or "DIALOG");frame:SetFrameLevel(level)
 if frame.GetChildren then for _,child in ipairs({frame:GetChildren()}) do self:ControlLayers(child,child==frame.backdrop and math.max(0,level-1) or level+1,strata) end end
end
function R:Dropdown(parent,x,y,width,choices,get,set)
 self.dropdownSerial=(self.dropdownSerial or 0)+1
 local gui=self:WidgetGUI()
 if not gui then local f=self:Button(parent,self:T("ElvUI widgets unavailable","ElvUI vezérlők nem érhetők el"),x,y,width,function()end);f:Disable();f.refresh=function()end;return f end
 -- Own this native widget for the lifetime of the window. It is not inserted
 -- into another addon's container or returned to the shared widget pool.
 local w=gui:Create("Dropdown");w:SetLabel("");w:SetWidth(width)
 local E=ElvUI and ElvUI[1];local fontSize=E and E.db and E.db.general and E.db.general.fontSize or 12;w:SetHeight(math.max(26,fontSize+10))
 local f=w.frame;f:SetParent(parent);f:ClearAllPoints();f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);f.mrhWidget=w;f.nativeDrop=true
 local function values()return type(choices)=="function" and choices() or choices end
 local function layers()
  R:ControlLayers(f,parent:GetFrameLevel()+2,parent:GetFrameStrata() or "DIALOG")
  if w.pullout and w.pullout.frame then R:ControlLayers(w.pullout.frame,math.max(100,f:GetFrameLevel()+20),"FULLSCREEN_DIALOG");w.pullout.frame:SetClampedToScreen(true) end
 end
 f.mrhRelayer=layers
 f.refresh=function()
  local list,order,signature={},{},{}
  for _,v in ipairs(values()) do local text=tostring(R:LocalText(v.text or v.value));list[v.value]=text;order[#order+1]=v.value;signature[#signature+1]=type(v.value)..":"..tostring(v.value)..":"..text end
  signature=table.concat(signature,"\031")
  if signature~=f.mrhListSignature then w:SetList(list,order);f.mrhListSignature=signature end
  w:SetValue(get());if not list[get()] then w:SetText("-") end
  w:SetDisabled(f.mrhDisabled or #order==0);if w.text then R:Font(w.text) end;layers()
 end
 w:SetCallback("OnValueChanged",function(_,_,value)if not f.mrhDisabled then set(value);f.refresh() end end)
 if w.button_cover then w.button_cover:HookScript("OnMouseDown",layers) end
 if w.button then w.button:HookScript("OnMouseDown",layers) end
 f:HookScript("OnShow",function()f.refresh()end)
 self.dropdownControls=self.dropdownControls or {};self.dropdownControls[#self.dropdownControls+1]=f
 f.refresh();f:Show();return f
end
function R:Scroll(parent,x,y,width,height,contentHeight)
 self.scrollSerial=(self.scrollSerial or 0)+1;local s=CreateFrame("ScrollFrame","MRHScroll"..self.scrollSerial,parent,"UIPanelScrollFrameTemplate");s:SetPoint("TOPLEFT",x,-y);s:SetSize(width-24,height)
 local c=CreateFrame("Frame",nil,s);c:SetSize(width-24,contentHeight or height);s:SetScrollChild(c);c.mrhWindow=parent.mrhWindow or parent
 local E=ElvUI and ElvUI[1];local S=E and E:GetModule("Skins",true);if S and S.HandleScrollBar then S:HandleScrollBar(_G[s:GetName().."ScrollBar"]) end
 return c,s
end
function R:SaveMover(f)
 local E=ElvUI and ElvUI[1];local mover=f.mover
 if mover then
  local point,relative,relativePoint,x,y=f:GetPoint();if relative~=mover then mover:ClearAllPoints();mover:SetPoint(point,relative or UIParent,relativePoint,x,y);f:ClearAllPoints();f:SetPoint(point,mover,point,0,0) end;f.mrhManualPosition=true
  if E and E.SaveMoverPosition then E:SaveMoverPosition(f.moverName) end
 end
end
function R:Window(key,title,width,height,mover)
 if self.windows[key] then return self.windows[key] end
 local f=CreateFrame("Frame","MRHWindow"..key,UIParent);f.mrhWindow=f;f:SetSize(math.min(width,UIParent:GetWidth()-32),math.min(height,UIParent:GetHeight()-32));f:SetPoint("CENTER");f:SetScale(self.profile.scale);f:SetClampedToScreen(true);f:SetFrameStrata(key=="Calendar" and "HIGH" or "DIALOG");f:SetMovable(true);f:EnableMouse(true);self:Style(f)
 f.title=self:Label(f,title,42,10,width-150,15,self.gold);f.icon=f:CreateTexture(nil,"ARTWORK");f.icon:SetSize(28,28);f.icon:SetPoint("TOPLEFT",8,-5);f.icon:SetTexture(self.icon)
 f.handle=CreateFrame("Frame",nil,f);f.handle:SetPoint("TOPLEFT",0,0);f.handle:SetPoint("TOPRIGHT",-80,0);f.handle:SetHeight(34);f.handle:EnableMouse(true);f.handle:RegisterForDrag("LeftButton");f.handle:SetScript("OnDragStart",function()f:StartMoving()end);f.handle:SetScript("OnDragStop",function()f:StopMovingOrSizing();R:SaveMover(f)end)
 f.close=self:HeaderButton(f,"X",f:GetWidth()-34,26,function()R:RequestClose(f)end)
 f.footer=self:Label(f,"",12,f:GetHeight()-32,f:GetWidth()-24,11,self.blue)
 f:SetScript("OnHide",function()if R.modalOwner==f then R.modalOwner=nil;R:CalendarBlocked(false) end end)
 f.moverName=mover
 local E=ElvUI and ElvUI[1];if E and E.CreateMover and mover then E:CreateMover(f,mover,title,nil,nil,nil,"ALL,GENERAL",nil,"mortoizesRaidHelper,appearance");f.mover=_G[mover];f.mrhManualPosition=E.HasMoverBeenMoved and E:HasMoverBeenMoved(mover) and true or false end
 if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]=f:GetName() end
 -- ESC normally hides UISpecialFrames directly: protect dirty editors through OnHide too.
 f:HookScript("OnHide",function()if f.dirty and not f.mrhClosing then R:Modal(f);R:RequestClose(f) end end)
 f:Hide();self.windows[key]=f;return f
end
function R:Modal(f)
 local main=self.windows.Calendar
 if main and main:IsShown() and main~=f then
  -- Keep the native mover's centre anchor: its pixel-scaled size need not be
  -- identical to the window size. A TOPLEFT override visibly shifts editors.
  if not f.mrhManualPosition then local anchor=f.mover or f;anchor:ClearAllPoints();anchor:SetPoint("CENTER",main,"CENTER",0,0);if f.mover then f:ClearAllPoints();f:SetPoint("CENTER",f.mover,"CENTER",0,0) end end
  if not main.blocker then main.blocker=CreateFrame("Frame",nil,main);main.blocker:SetAllPoints(main);main.blocker:EnableMouse(true) end
  main.blocker:SetFrameLevel(main:GetFrameLevel()+60);self:CalendarBlocked(true);self.modalOwner=f
 end;f:Show();f:Raise();self:RelayerWidgets()
end
function R:Guard(title,message,actions)
 local f=self:Window("Decision",title,550,240);f.title:SetText(title);if not f.message then local c,s=self:Scroll(f,16,48,518,100,100);f.messageContent=c;f.messageScroll=s;f.message=self:Label(c,"",0,0,490);f.actions={} end
 f.message:SetText(message);local height=math.max(100,f.message.GetStringHeight and f.message:GetStringHeight() or math.ceil(#message/65)*16);f.message:SetHeight(height);f.messageContent:SetHeight(height);for _,b in ipairs(f.actions) do b:Hide() end
 for i,a in ipairs(actions) do local action=a;local b=f.actions[i] or self:Button(f,action.text,16+(i-1)*172,166,164,function()end);f.actions[i]=b;b:SetText(action.text);b:SetScript("OnClick",function()R:UserAction(function()f:Hide();action.run()end)end);b:Show() end
 f:SetFrameStrata("FULLSCREEN_DIALOG");f:Show();f:Raise();self:ControlLayers(f.messageScroll,f:GetFrameLevel()+4,"FULLSCREEN_DIALOG")
end
function R:RequestClose(f)
 if f.dirty then
  self:Guard(self:T("Unsaved changes","Nem mentett módosítás"),self:T("Save a local draft, discard, or continue editing.","Mentsd helyben a vázlatot, vesd el, vagy folytasd a szerkesztést."),{
   {text=self:T("Save locally","Mentés helyben"),run=function()if f.saveLocal then f.saveLocal() end;f.dirty=nil;f.mrhClosing=true;f:Hide();f.mrhClosing=nil end},
   {text=self:T("Discard","Elvetés"),run=function()f.dirty=nil;f.mrhClosing=true;f:Hide();f.mrhClosing=nil end},
   {text=self:T("Continue","Folytatás"),run=function()f:Show()end}})
 else f:Hide() end
end
function R:ProfileChanged()
 for fs,v in pairs(self.fonts or {}) do self:Font(fs,v.size,v.color) end
 for _,f in pairs(self.windows) do self:Style(f);f:SetScale(self.profile.scale) end;self:RefreshCalendar()
 for _,control in ipairs(self.dropdownControls or {}) do if control:IsVisible() then control.refresh() end end
 for _,field in ipairs(self.dateFields or {}) do if field:IsVisible() then self:SetDateField(field,field.mrhDateRaw) end end
 if self.windows.DatePicker and self.windows.DatePicker:IsShown() then self:RefreshDatePicker() end
 if self.windows.Event and self.windows.Event:IsShown() then self:RefreshEditorDescription(self.windows.Event) end
 if self.windows.Drafts and self.windows.Drafts:IsShown() then self:RefreshEventDrafts() end
 if self.windows.Signup and self.windows.Signup:IsShown() then self:RenderSignupCharacters(self.windows.Signup);self:RefreshSignupStatus() end
 if self.windows.CompPreview and self.windows.CompPreview:IsShown() then self:OpenCompPreview(self.windows.CompPreview.preview.capacity) end
 for frame in pairs(self.localizedFrames or {}) do frame:SetText(self:LocalText(frame:GetText())) end
end
