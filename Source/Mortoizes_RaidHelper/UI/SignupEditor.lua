local R=MortoizesRaidHelper
function R:SetSignupOffer(f,char,build,spec,role,enabled)
 for i=#f.working.offers,1,-1 do local o=f.working.offers[i];if o.characterKey==char.key and o.build==build then table.remove(f.working.offers,i) end end
 if enabled and self:SpecAllowed(char.class,spec) and self:RoleAllowed(char.class,spec,role) then
  local observation=self:Observation(char.key,build,char.name)
  if observation then observation.observedSpec=self:CanonicalSpec(char.class,observation.observedSpec);if observation.observedSpec and observation.observedSpec~=spec then observation.gs=nil;observation.gls=nil end end
  f.working.offers[#f.working.offers+1]={id=char.key..":"..build,characterKey=char.key,characterName=char.name,class=char.class,build=build,spec=spec,role=role,observation=observation}
 end
 f.dirty=true;f.operationID=nil;self:SignupCount(f)
end
function R:SignupBuildValues(owner,char,build)
 for _,offer in ipairs(owner.working.offers) do if offer.characterKey==char.key and offer.build==build then return {spec=offer.spec,role=offer.role} end end
 return owner.overrides[char.key] and owner.overrides[char.key][build] or char.knownBuilds[build]
end
function R:EditSignupBuild(owner,char)
 local f=self.windows.SignupBuild
 if not f then
  f=self:Window("SignupBuild",self:T("Offered spec and role","Felajánlott spec és szerep"),460,280)
  f.char=char;f.build=char.activeBuild or 1;f.spec=self.specs[char.class][1];f.role=self:DefaultRole(char.class,f.spec)
  f.caption=self:Label(f,"",12,48,436)
  f.buildChoice=self:Dropdown(f,12,84,120,{{value=1,text="Build 1"},{value=2,text="Build 2"}},function()return f.build end,function(v)f.build=v;local known=R:SignupBuildValues(f.owner,f.char,v);f.spec=known and known.spec or R.specs[f.char.class][1];f.role=known and known.role or R:DefaultRole(f.char.class,f.spec);f.specChoice.refresh();f.roleChoice.refresh()end)
  f.specChoice=self:Dropdown(f,144,84,304,function()local out={};for _,spec in ipairs(R.specs[f.char.class] or {}) do out[#out+1]={value=spec} end;return out end,function()return f.spec end,function(v)f.spec=v;if not R:RoleAllowed(f.char.class,v,f.role) then f.role=R:DefaultRole(f.char.class,v) end;f.roleChoice.refresh()end)
  f.roleChoice=self:Dropdown(f,12,132,180,function()local out={};for _,role in ipairs({"TANK","HEAL","DPS"}) do if R:RoleAllowed(f.char.class,f.spec,role) then out[#out+1]={value=role} end end;return out end,function()return f.role end,function(v)f.role=v end)
  self:Label(f,self:T("This is your offer for this raid. GRM data is kept.","Ez az ajánlatod erre a raidre. A GRM adatai megmaradnak."),12,172,436,11,self.blue)
  self:Button(f,self:T("Apply","Alkalmazás"),12,216,210,function()
   local target=f.owner;target.overrides[f.char.key]=target.overrides[f.char.key] or {};target.overrides[f.char.key][f.build]={spec=f.spec,role=f.role,source="manual"}
   R:SetSignupOffer(target,f.char,f.build,f.spec,f.role,true);R:RenderSignupCharacters(target);f:Hide()
  end)
  self:Button(f,self:T("Back","Vissza"),236,216,212,function()f:Hide()end)
  f:HookScript("OnHide",function()if f.owner and f.owner.specBlocker then f.owner.specBlocker:Hide() end end)
 end
 f.owner=owner;f.char=char;f.build=char.activeBuild or 1;local known=self:SignupBuildValues(owner,char,f.build)
 f.spec=known and known.spec or self.specs[char.class][1];f.role=known and known.role or self:DefaultRole(char.class,f.spec);f.caption:SetText(char.name);f.buildChoice.refresh();f.specChoice.refresh();f.roleChoice.refresh()
 owner.specBlocker=owner.specBlocker or CreateFrame("Frame",nil,owner);owner.specBlocker:SetAllPoints(owner);owner.specBlocker:SetFrameLevel(owner:GetFrameLevel()+40);owner.specBlocker:EnableMouse(true);owner.specBlocker:Show()
 if not owner.specHideHook then owner.specHideHook=true;owner:HookScript("OnHide",function()if f.owner==owner then f:Hide() end end) end
 f:ClearAllPoints();f:SetPoint("CENTER",owner,"CENTER",0,0);f:SetFrameStrata("FULLSCREEN_DIALOG");f:Show();f:Raise();self:RelayerWidgets()
end
function R:RenderSignupCharacters(f)
 for _,row in ipairs(f.charRows) do row:Hide() end
 local chars=self:OwnCharacters();local E=ElvUI and ElvUI[1];local font=E and E.db and E.db.general and E.db.general.fontSize or 12;local height=math.max(54,font*2+18);local width=f.characters:GetWidth();local nameWidth=math.max(110,math.min(150,width*.24));local optionWidth=(width-nameWidth-86)/2
 for index,char in ipairs(chars) do
  local row=f.charRows[index]
  if not row then
   row=CreateFrame("Frame",nil,f.characters);row.name=self:Label(row,"",4,4,nameWidth);row.source=self:Label(row,"",4,25,nameWidth,10,self.blue);row.builds={}
   for b=1,2 do local build=b;row.builds[b]=self:Checkbox(row,"",nameWidth+(b-1)*(optionWidth+4),2,optionWidth,function(enabled)local ctx=row.builds[build].context;if ctx and ctx.spec then R:SetSignupOffer(f,row.character,build,ctx.spec,ctx.role,enabled) end end) end
   row.edit=self:Button(row,self:T("Edit","Beállítás"),width-76,4,72,function()R:EditSignupBuild(f,row.character)end);f.charRows[index]=row
  end
  row.character=char;row:SetSize(width,height);row:ClearAllPoints();row:SetPoint("TOPLEFT",0,-(index-1)*height);row:Show();row.name:SetText(self:ColorName(char.name,char.class));row.source:SetText(char.source)
  for build,button in ipairs(row.builds) do
   local selected;for _,offer in ipairs(f.working.offers) do if offer.characterKey==char.key and offer.build==build then selected=offer;break end end
   local known=f.overrides[char.key] and f.overrides[char.key][build] or char.knownBuilds[build]
   local context=selected and {spec=selected.spec,role=selected.role} or known;button.context=context
   if context or build==1 then button:Show();button.mrhWidget:SetLabel(context and (context.spec.." ("..context.role..")") or R:T("Spec missing","Spec hiányzik"));button:SetChecked(selected~=nil);self:Enable(button,context~=nil)
   else button:Hide() end
  end
  self:Enable(row.edit,self.specs[char.class]~=nil)
 end
 f.characters:SetHeight(math.max(160,#chars*height));self:RelayerWidgets()
end
function R:OpenSignupEditor(event)
 local e=event or self:SelectedEvent();if not e then self.profile.ownFilter=true;self:OpenCalendar();return end
 if self:IsEventDeleted(e.id) then self:Notice(self:ErrorText("EVENT_DELETED"));return end
 if not self:Member(self.name) then self:Notice(self:ErrorText("NO_GUILD"));return end
 local f=self.windows.Signup;if f and f:IsShown() and f.dirty then self:RequestClose(f);return end
 if not f then
  f=self:Window("Signup",self:T("My signup","Saját jelentkezésem"),740,600,"MRH_SignupMover")
  f.refresh=self:HeaderButton(f,self:T("Refresh","Frissítés"),f:GetWidth()-154,112,function()R:RefreshCurrentCalendar(f.event)end)
  local form,scroll=self:Scroll(f,12,42,f:GetWidth()-24,f:GetHeight()-132,478);f.form=form;f.formScroll=scroll;local width=form:GetWidth()
  f.eventSection=self:Section(form,self:T("Event","Esemény"),0,0,width,52);f.eventText=self:Label(f.eventSection,"",12,26,width-24)
  local response=self:Section(form,self:T("Participation","Részvétel"),0,64,width,70)
  f.response=self:Dropdown(response,12,28,218,{{value="yes",text=self:ResponseText("yes")},{value="maybe",text=self:ResponseText("maybe")},{value="late",text=self:ResponseText("late")},{value="no",text=self:ResponseText("no")}},function()return f.working and f.working.response end,function(v)f.working.response=v;f.dirty=true;f.operationID=nil;if v=="late" then f.arrival:Show() else f.arrival:Hide() end;R:SignupCount(f)end)
  f.arrival=self:DateField(response,242,28,width-254,function(value)if not value or R:Civil(value)<R:Civil(f.event.start) or R:Civil(value)>R:Civil(f.event.start)+1440 then return false,"ARRIVAL" end;f.arrivalRaw=R:DateText(value):sub(1,16);f.dirty=true;f.operationID=nil;return true end,false,self:T("Arrival (server time)","Érkezés (szerveridő)"))
  f.charSection=self:Section(form,self:T("Choose the characters/specs you can bring","Jelöld, mely karakterekkel/specen tudsz jönni"),0,146,width,196)
  f.characters,f.charScroll=self:Scroll(f.charSection,8,28,width-16,156,160);f.charRows={}
  local note=self:Section(form,self:T("Note - visible to every guild member","Megjegyzés - a guild minden tagja látja"),0,354,width,112)
  f.note=self:Input(note,"",12,26,width-24,76,true,function(v)f.working.note=v;f.dirty=true;f.operationID=nil end,240)
  f.submit=self:Button(f,self:T("Save signup","Jelentkezés mentése"),f:GetWidth()-246,f:GetHeight()-76,234,function()R:SubmitSignupEditor(f)end)
  self:Button(f,self:T("Save locally","Mentés helyben"),12,f:GetHeight()-76,160,function()f.saveLocal();f.dirty=nil;f.footer:SetText(R:T("Saved locally; not sent.","Helyben mentve; nincs elküldve."))end)
  f.withdraw=self:Button(f,self:T("Withdraw","Visszavonás"),184,f:GetHeight()-76,180,function()R:Guard(f.event.title,R:T("Withdraw all offers and report Not coming?","Visszavonod az összes ajánlatot és Nem jövök választ küldesz?"),{{text=R:T("Withdraw","Visszavonás"),run=function()f.working.response="no";f.working.offers={};f.response.refresh();R:RenderSignupCharacters(f);R:SubmitSignupEditor(f)end},{text=R:T("Back","Vissza"),run=function()end}})end)
  local status=CreateFrame("Frame",nil,f);status:SetPoint("BOTTOMLEFT",12,6);status:SetSize(f:GetWidth()-24,40);status:SetFrameLevel(f:GetFrameLevel()+10);status:EnableMouse(false);f.footer:SetParent(status);f.footer:ClearAllPoints();f.footer:SetPoint("TOPLEFT",0,0);f.footer:SetHeight(40)
  f.saveLocal=function()R.db.ownWorking=R.db.ownWorking or {};R.db.ownWorking[R.scope..":"..f.event.id]={working=R:Copy(f.working),arrival=f.arrivalRaw}end
 end
 f.event=e;f.overrides={};f.operationID=nil;f.working,f.identity=self:OwnWorkingCopy(e);local saved=self.db.ownWorking and self.db.ownWorking[self.scope..":"..e.id];if saved then f.working=self:Copy(saved.working) end
 local latest,operation=self:LatestOwnOperation(e.id)
 if not saved and latest and (latest.state=="pending" or latest.state=="identityPending" or latest.state=="approvalPending" or latest.state=="unavailable") then f.working=self:PublicSignup(latest.request);f.working.revision=latest.request.baseRevision or 0 end
 if not saved and f.working.revision==0 and #f.working.offers==0 then
  f.working.response=self.profile.defaultResponse or "yes";for _,char in ipairs(self:OwnCharacters()) do if char.key==self:NameKey(self.name) then local build=char.activeBuild or 1;local known=char.knownBuilds[build];if known then self:SetSignupOffer(f,char,build,known.spec,known.role,true) end end end
 end
 f.working.eventRevision=e.revision;f.eventText:SetText(e.title.." | "..self:DateText(e.start));self:SetInput(f.note,f.working.note)
 f.arrivalRaw=saved and saved.arrival or f.working.arrival and self:DateText(f.working.arrival):sub(1,16) or self:DateText(e.start):sub(1,16);self:SetDateField(f.arrival,f.arrivalRaw);if f.working.response=="late" then f.arrival:Show() else f.arrival:Hide() end;f.response.refresh()
 self:RenderSignupCharacters(f);f.dirty=nil;self:SignupCount(f);self:Modal(f)
 f.operationID=operation
 self:RefreshSignupStatus()
end
function R:SignupCount(f)
 f.footer:SetText(string.format(self:T("%d offers selected | Known specs from GRM; Edit for changes","%d ajánlat kijelölve | Ismert specek a GRM-ből; módosítás: Beállítás"),#f.working.offers))
end
function R:RefreshSignupStatus()
 local f=self.windows.Signup;if not f or not f:IsShown() or not f.operationID then return end
 local item=self.outbox[f.operationID];if not item then return end
 local labels={ack=self:T("Signup saved.","Jelentkezés mentve."),pending=self:T("Signup sent; delivery in progress.","Jelentkezés elküldve; kézbesítés folyamatban."),identityPending=self:T("MAIN/character verification required.","MAIN-/karakterigazolás szükséges."),approvalPending=self:T("Late offer awaiting organizer approval.","Határidő utáni ajánlat: szervezői jóváhagyásra vár."),unavailable=self:T("Signup saved locally; synchronization is unavailable.","A jelentkezés helyben megvan; a szinkron nem érhető el.")}
 local message=labels[item.state] or self:ErrorText(item.error or item.state)
 if item.error and item.state~="ack" then message=message.." ["..item.error.."] "..self:ErrorText(item.error) end
 if item.native=="NATIVE_OWNER_RSVP" then message=message.."\n"..self:T("Native organizer response kept.","A natív szervezői válasz megmaradt.") else message=message.."\n"..self:T("Calendar: ","Naptár: ")..(item.native=="pending" and self:T("Sending response...","Válasz küldése...") or self:ErrorText(item.native)) end
 f.footer:SetText(message)
 if item.state=="ack" and not f.dirty and item.revision then f.working.revision=item.revision end
end
function R:SubmitSignupEditor(f)
 local working=self:Copy(f.working);working.arrival=working.response=="late" and self:ParseDate(f.arrivalRaw) or nil
 local result=self:SaveSignup(f.event,working)
 if result.ok then f.dirty=nil;f.operationID=result.data.request.operationID;if self.db.ownWorking then self.db.ownWorking[self.scope..":"..f.event.id]=nil end;self:RefreshSignupStatus()
 else f.footer:SetText("["..tostring(result.errorCode).."] "..result.userMessage) end
end
