local R=MortoizesRaidHelper
function R:SelectedEvent()return self.data and not self:IsEventDeleted(self.selectedID or "") and self.data.events[self.selectedID or ""] end
function R:ResponseText(v)return ({yes=self:T("Coming","Jövök"),maybe=self:T("Maybe","Talán"),late=self:T("Late","Későn"),no=self:T("Not coming","Nem jövök")})[v] or "-" end
function R:ColorName(name,class)
 local c=RAID_CLASS_COLORS and RAID_CLASS_COLORS[class];if not c then return name end
 return string.format("|cff%02x%02x%02x%s|r",math.floor(c.r*255+.5),math.floor(c.g*255+.5),math.floor(c.b*255+.5),name)
end
function R:SelectEvent(id)
 self.selectedID=id;self.profile.selectedID=id;self.calendarRowOffset=0;self.expanded={};self:RefreshCalendar()
end
function R:OpenCalendar(toggle)
 if self.blocked then self:Notice(self:ErrorText(self.blocked));return end
 if not ElvUI then self:Notice(self:ErrorText("NO_ELVUI"));return end
 local f=self.windows.Calendar
 if f and toggle and f:IsShown() then self:RequestClose(f);return end
 if not f then
  f=self:Window("Calendar","Mortoize's Raid Helper",1040,680,"MRH_CalendarMover")
  self:HeaderButton(f,self:T("Settings","Beállítások"),f:GetWidth()-146,104,function()R:OpenSettings()end)
  f.drafts=self:HeaderButton(f,self:T("Drafts","Vázlatok"),f:GetWidth()-270,116,function()R:OpenEventDrafts()end)
  f.refresh=self:HeaderButton(f,self:T("Refresh","Frissítés"),f:GetWidth()-402,120,function()R:RefreshCurrentCalendar()end)
  self:Button(f,"<",12,42,30,function()R:MoveCalendar(-1)end);self:Button(f,self:T("Today","Ma"),48,42,54,function()R.calendarDate=R:ServerDate();R.dayFilter=nil;R:RefreshCalendar()end);self:Button(f,">",108,42,30,function()R:MoveCalendar(1)end)
  self:Dropdown(f,146,42,128,{{value="list",text=self:T("List","Lista")},{value="week",text=self:T("Week","Hét")},{value="month",text=self:T("Month","Hónap")}},function()return R.profile.view end,function(v)R.profile.view=v;R.dayFilter=nil;R:RefreshCalendar()end)
  f.search=self:Input(f,"",282,42,math.max(120,f:GetWidth()-478),26,false,function(v)R.calendarQuery=v;R.eventOffset=0;R:RefreshCalendar()end,120)
  f.new=self:Button(f,self:T("Announce raid","Raid meghirdetése"),f:GetWidth()-184,42,172,function()R:OpenEventEditor()end)
  f.left=self:Section(f,self:T("Calendar / events","Naptár / események"),12,80,260,f:GetHeight()-128)
  f.right=self:Section(f,self:T("Selected event","Kijelölt esemény"),284,80,f:GetWidth()-296,f:GetHeight()-128)
  f.eventTitle=self:Label(f.right,"",12,28,f.right:GetWidth()-24,16,self.gold);f.summary=self:Label(f.right,"",12,55,f.right:GetWidth()-24,11);f.sync=self:Label(f.right,"",12,109,f.right:GetWidth()-24,11,self.blue)
  self:Font(f.left.titleLabel,12,self.gold);self:Font(f.right.titleLabel,12,self.gold)
  f.headerMeta={};for i=1,3 do f.headerMeta[i]={label=self:Label(f.right,"",0,80,180,10,{.61,.66,.70,1}),value=self:Label(f.right,"",0,96,180,12)} end;f.sync:SetJustifyH("RIGHT")
  f.weekdays={};for i=1,7 do f.weekdays[i]=self:Label(f.left,"",0,56,32,10,{.61,.66,.70,1});f.weekdays[i]:SetJustifyH("CENTER") end
  f.tabs={};local names={{"signups","Applicants","Jelentkezők"},{"mine","My signup","Saját jelentkezésem"},{"public","Published comp","Kihirdetett comp"},{"details","Details","Részletek"},{"organize","Organizing","Szervezés"}}
  for i,n in ipairs(names) do local key=n[1];f.tabs[key]=self:Button(f.right,self:T(n[2],n[3]),12+(i-1)*142,140,136,function()R.calendarTab=key;R.calendarRowOffset=0;R:RefreshCalendar()end) end
  f.body=CreateFrame("Frame",nil,f.right);f.body:SetPoint("TOPLEFT",12,-180);f.body:SetSize(f.right:GetWidth()-24,f.right:GetHeight()-194);f.body:EnableMouseWheel(true);f.body:SetScript("OnMouseWheel",function(_,delta)R.calendarRowOffset=math.max(0,(R.calendarRowOffset or 0)-delta*3);R:RefreshCalendar()end)
  f.body.text=self:Label(f.body,"",0,0,f.body:GetWidth())
  f.body.rows={};f.eventRows={};f.days={};f.actions={}
  f.left:EnableMouseWheel(true);f.left:SetScript("OnMouseWheel",function(_,delta)R.eventOffset=math.max(0,(R.eventOffset or 0)-delta*3);R:RefreshCalendar()end)
  f.count=self:Label(f.left,"",10,28,240,11,self.blue)
  for i=1,12 do local row=self:Button(f.left,"",8,56+(i-1)*38,244,function()end);row:SetHeight(36);f.eventRows[i]=row end
  for i=1,42 do local day=i;f.days[i]=self:Button(f.left,"",10+((i-1)%7)*34,54+math.floor((i-1)/7)*27,32,function()local d=f.days[day].date;R.dayFilter=d and R:Civil(d);R:RefreshCalendar()end);f.days[i]:SetHeight(25) end
  f.empty=self:Label(f.left,"",12,60,236)
  f.calendarReady=true
 end
 self.calendarDate=self.calendarDate or self:ServerDate();self.selectedID=self.selectedID or self.profile.selectedID;f:Show();self:RefreshCalendar()
end
function R:MoveCalendar(delta)
 local t=self.calendarDate or self:ServerDate()
 if self.profile.view=="month" then local m=t.month+delta;t=self:Copy(t);if m<1 then m=12;t.year=t.year-1 elseif m>12 then m=1;t.year=t.year+1 end;t.month=m;t.day=math.min(t.day,self:Days(t.year,m))
 else t=self:AddMinutes(t,delta*(self.profile.view=="week" and 7 or 1)*1440) end
 self.calendarDate=t;self.dayFilter=nil;self.eventOffset=0;self:RefreshCalendar()
end
function R:RefreshCalendar()
 local f=self.windows.Calendar;if not f or not f.calendarReady or not f:IsShown() then return end
 local list=self:EventList(self.calendarQuery,self.profile.ownFilter);local e=self:SelectedEvent();if not e and list[1] then self.selectedID=list[1].id;e=list[1] end
 self:Enable(f.new,self:CanAnnounce() and true or false)
 f.drafts:SetText(self:T("Drafts","Vázlatok").." ("..#self:EventDraftList()..")")
 local small=f:GetWidth()<860
 if small then local leftHeight=self.profile.view=="month" and 224 or 170;f.left:ClearAllPoints();f.left:SetPoint("TOPLEFT",12,-80);f.left:SetSize(f:GetWidth()-24,leftHeight);f.right:ClearAllPoints();f.right:SetPoint("TOPLEFT",12,-(92+leftHeight));f.right:SetSize(f:GetWidth()-24,f:GetHeight()-leftHeight-140)
 else f.left:ClearAllPoints();f.left:SetPoint("TOPLEFT",12,-80);f.left:SetSize(260,f:GetHeight()-128);f.right:ClearAllPoints();f.right:SetPoint("TOPLEFT",284,-80);f.right:SetSize(f:GetWidth()-296,f:GetHeight()-128) end
 f.eventTitle:SetWidth(f.right:GetWidth()-168);f.eventTitle:SetHeight(24)
 f.summary:ClearAllPoints();f.summary:SetPoint("TOPLEFT",12,small and -50 or -55);f.summary:SetWidth(f.right:GetWidth()-24);f.summary:SetHeight(small and 32 or 20)
 f.sync:SetWidth(134);f.sync:ClearAllPoints();f.sync:SetPoint("TOPRIGHT",f.right,"TOPRIGHT",-12,-30);f.sync:SetHeight(18)
 for i,meta in ipairs(f.headerMeta) do local width=(f.right:GetWidth()-24)/3;meta.label:ClearAllPoints();meta.label:SetPoint("TOPLEFT",12+(i-1)*width,-80);meta.label:SetWidth(width-12);meta.label:SetHeight(14);meta.value:ClearAllPoints();meta.value:SetPoint("TOPLEFT",12+(i-1)*width,-96);meta.value:SetWidth(width-12);meta.value:SetHeight(20);if small then meta.label:Hide();meta.value:Hide() else meta.label:Show();meta.value:Show() end end
 f.body.text:SetWidth(f.right:GetWidth()-24)
 local E=ElvUI[1];local fontSize=E and E.db and E.db.general and E.db.general.fontSize or 12;local tabFont=small and 12 or fontSize;local tabHeight=math.max(26,tabFont+8);local tabStep=tabHeight+4
 local tabCount=e and self:CanOrganize(e) and 5 or 4;local columns=math.min(tabCount,math.max(1,math.floor((f.right:GetWidth()-24)/math.max(140,tabFont*11))));local tabWidth=(f.right:GetWidth()-24)/columns;local extra=math.floor((tabCount-1)/columns)*tabStep
 local activeTab=self.calendarTab or "signups";if activeTab=="organize" and not (e and self:CanOrganize(e)) then activeTab="signups" end
 local tabsTop=small and 90 or 128;local bodyTop=tabsTop+tabHeight+10
 f.body:ClearAllPoints();f.body:SetPoint("TOPLEFT",12,-bodyTop-extra);f.body:SetSize(f.right:GetWidth()-24,math.max(12,f.right:GetHeight()-bodyTop-12-extra))
 local keys={"signups","mine","public","details","organize"};for i,key in ipairs(keys) do local b=f.tabs[key];b:ClearAllPoints();b:SetPoint("TOPLEFT",12+((i-1)%columns)*tabWidth,-tabsTop-math.floor((i-1)/columns)*tabStep);b:SetSize(tabWidth-4,tabHeight);self:Font(b:GetFontString(),tabFont);self:ActiveButton(b,key==activeTab);if not e or key=="organize" and not self:CanOrganize(e) then b:Hide() else b:Show() end end
 local date=self.calendarDate or self:ServerDate();local months=self.profile.language=="enUS" and {"January","February","March","April","May","June","July","August","September","October","November","December"} or {"január","február","március","április","május","június","július","augusztus","szeptember","október","november","december"}
 f.count:SetText(date and string.format("%d. %s | %d %s",date.year,months[date.month],#list,self:T("events","esemény")) or "");f.count:SetHeight(20)
 local isCalendar=self.profile.view~="list";local startY=54
 if isCalendar and date then
  local first={year=date.year,month=date.month,day=1,hour=0,minute=0};local firstDay=self:Weekday(first)
  if self.profile.view=="week" then first=self:AddMinutes(date,-(self:Weekday(date)-1)*1440);first.hour=0;first.minute=0;firstDay=1 end
  local cells=self.profile.view=="week" and 7 or 42
  local gridTop=small and 66 or 76;local step=small and 18 or 26;
  local weekdays=self.profile.language=="enUS" and {"Mo","Tu","We","Th","Fr","Sa","Su"} or {"H","K","Sze","Cs","P","Szo","V"}
  for i,label in ipairs(f.weekdays) do label:ClearAllPoints();label:SetPoint("TOPLEFT",10+(i-1)*(f.left:GetWidth()-20)/7,small and -50 or -56);label:SetWidth((f.left:GetWidth()-20)/7-2);label:SetHeight(14);label:SetText(weekdays[i]);label:Show() end
  local today=self:ServerDate();local todayDay=today and math.floor(self:Civil(today)/1440);local selectedDay=self.dayFilter and math.floor(self.dayFilter/1440) or e and math.floor(self:Civil(e.start)/1440)
 local cellWidth=(f.left:GetWidth()-20)/7
  local dayCounts={};for _,event in ipairs(list) do local day=math.floor(self:Civil(event.start)/1440);dayCounts[day]=(dayCounts[day] or 0)+1 end
  for i,b in ipairs(f.days) do if i<=cells then local d=self:AddMinutes(first,(i-firstDay)*1440);b.date=d;b:ClearAllPoints();b:SetPoint("TOPLEFT",10+((i-1)%7)*cellWidth,-gridTop-math.floor((i-1)/7)*step);b:SetSize(cellWidth-2,step-2);b:SetText(tostring(d.day));local events=dayCounts[math.floor(self:Civil(d)/1440)] or 0;if events>0 then b:SetText(d.day.."+") end;local dayKey=math.floor(self:Civil(d)/1440);self:ActiveButton(b,dayKey==selectedDay);local color=dayKey==selectedDay and self.blue or dayKey==todayDay and self.gold or d.month~=date.month and {.42,.47,.51,1} or {.88,.90,.92,1};b:GetFontString():SetTextColor(unpack(color));b:Show() else b:Hide() end end
  startY=gridTop+math.ceil(cells/7)*step+8
 else for _,b in ipairs(f.days) do b:Hide() end;for _,label in ipairs(f.weekdays) do label:Hide() end end
 local from=date and self:Civil({year=date.year,month=date.month,day=date.day,hour=0,minute=0});local untilTime
 if from and self.profile.view=="week" then from=from-(self:Weekday(date)-1)*1440;untilTime=from+10080
 elseif date and self.profile.view=="month" then from=self:Civil({year=date.year,month=date.month,day=1,hour=0,minute=0});untilTime=from+self:Days(date.year,date.month)*1440 end
 local filtered={};for _,event in ipairs(list) do local at=self:Civil(event.start);local visible
  if self.dayFilter then visible=math.floor(at/1440)==math.floor(self.dayFilter/1440) else visible=not from or at>=from and (not untilTime or at<untilTime) end
  if visible then filtered[#filtered+1]=event end
 end
 local visible=math.min(12,math.max(1,math.floor((f.left:GetHeight()-startY-10)/38)));self.eventOffset=math.min(self.eventOffset or 0,math.max(0,#filtered-visible))
 local ownContext={};for i,b in ipairs(f.eventRows) do local event=filtered[i+self.eventOffset]
  if i<=visible and event then b:ClearAllPoints();b:SetPoint("TOPLEFT",8,-startY-(i-1)*38);b:SetWidth(f.left:GetWidth()-16);local _,own=self:OwnEvent(event,ownContext);b:SetText(self:DateText(event.start).."\n"..event.title.." | "..(own and self:ResponseText(own.response) or event.capacity));self:ActiveButton(b,event.id==self.selectedID);b:SetScript("OnClick",function()R:SelectEvent(event.id)end);b:Show() else b:Hide() end end
 f.empty:ClearAllPoints();f.empty:SetPoint("TOPLEFT",f.left,"TOPLEFT",12,-startY-4);f.empty:SetWidth(f.left:GetWidth()-24)
 f.empty:SetHeight(math.max(18,f.left:GetHeight()-startY-12))
 f.empty:SetText(#filtered==0 and self:T("No events. Refresh the native Calendar or change filters.","Nincs esemény. Frissítsd a natív Calendart, vagy módosítsd a szűrőt.") or "")
 for _,row in ipairs(f.body.rows) do row:Hide() end;for _,b in ipairs(f.actions) do b:Hide() end;f.body.text:SetText("");if f.body.compScroll then f.body.compScroll:Hide() end;if f.body.organizeScroll then f.body.organizeScroll:Hide() end;for _,key in ipairs({"memberView","detailsView","publicEmptyView"}) do if f.body[key] then f.body[key].scroll:Hide() end end
 f.footer:SetText(self.status or (not self.scope and self:ErrorText("NO_GUILD") or self:Admin() and self.data.policy.revision==0 and not self:CanAnnounce() and self:T("First setup: Settings -> Permissions. Select operation rights explicitly.","Első beállítás: Beállítások -> Jogosultságok. Válaszd ki külön a műveleti jogokat.") or self:T("Server time | Scroll lists with the mouse wheel","Szerveridő | A listák egérgörgővel lapozhatók")))
 if not e then f.eventTitle:SetText("");f.summary:SetText(self:T("Select an event.","Válassz eseményt."));f.sync:SetText("");for _,meta in ipairs(f.headerMeta) do meta.label:Hide();meta.value:Hide() end;return end
 f.eventTitle:SetText(e.title)
 local start=self:DateText(e.start):sub(1,16)
 local function clock(value)if not value then return "-" end;local text=R:DateText(value):sub(1,16);return math.floor(R:Civil(value)/1440)==math.floor(R:Civil(e.start)/1440) and text:sub(12,16) or text end
 f.summary:SetText(e.instance.." "..e.capacity.." / "..e.difficulty.."  |  "..self:T("Signups: ","Jelentkezés: ")..(e.signupState=="open" and self:T("Open","Nyitva") or self:T("Closed","Zárva")))
 local metadata={{self:T("Start - server time","Kezdés - szerveridő"),start},{self:T("Invite / signup deadline","Invite / jelentkezési határidő"),clock(e.invite).." / "..clock(e.deadline)},{self:T("Coordinator","Szervező"),e.coordinator}}
 for i,item in ipairs(metadata) do f.headerMeta[i].label:SetText(item[1]);f.headerMeta[i].value:SetText(item[2]) end
 if small then f.summary:SetText(e.instance.." "..e.capacity.." / "..e.difficulty.."  |  "..start.."\nInvite "..clock(e.invite).." / "..self:T("Deadline ","Határidő ")..clock(e.deadline).."  |  "..e.coordinator) end
 local a=self.db.authority[e.id];f.sync:SetText(a and a.nativeChanged and self:T("Calendar changed","Naptár változott") or self:Combat() and self:T("Refresh after combat","Frissítés harc után") or a and a.verified and self:Now()-a.checked<60 and self:T("Up to date","Naprakész") or self:T("Last known","Utolsó ismert"))
 local tab=self.calendarTab or "signups";if tab=="organize" and not self:CanOrganize(e) then tab="signups" end
 if tab=="signups" then self:RenderSignupTable(f,e)
 elseif tab=="public" then self:RenderPublic(f.body,e)
 elseif tab=="mine" then self:RenderOwnSummary(f,e)
 elseif tab=="details" then self:RenderEventDetails(f,e)
 else self:RenderOrganizing(f,e) end
end
function R:CalendarAction(f,index,text,fn,y)
 local b=f.actions[index];if not b then b=self:Button(f.body,text,0,y or (index-1)*34,math.min(340,f.body:GetWidth()),fn);f.actions[index]=b end
 b:SetParent(f.body);b:SetFrameLevel(f.body:GetFrameLevel()+2);b:SetWidth(math.min(340,f.body:GetWidth()));b:ClearAllPoints();b:SetPoint("TOPLEFT",0,-(y or (index-1)*34));b:SetText(text);b:SetScript("OnClick",fn);b:Show();return b
end
function R:RenderSignupTable(f,e)
 local list,counts=self:SignupRows(e,self.calendarQuery);local data={{header=true,cells={self:T("Response","Válasz"),"MAIN",self:T("Character / spec offers","Karakter / spec ajánlatok"),"GS","GLS"}}}
 for _,s in ipairs(list) do local reconfirm=e.requireReconfirmRevision and (s.eventRevision or 0)<e.requireReconfirmRevision
  local status=s.nativeConflict and self:T("Reconcile RSVP","RSVP egyeztetendő") or reconfirm and self:T("Reconfirm","Megerősítésre vár") or self:ResponseText(s.response)
  local main=self:Member(s.mainName);data[#data+1]={signup=s,cells={status,(self.expanded and self.expanded[s.playerKey] and "- " or "+ ")..self:ColorName(s.mainName,main and main.class),#s.offers..self:T(" offers"," ajánlat"),"",""}}
  if self.expanded and self.expanded[s.playerKey] then for _,o in ipairs(s.offers) do local obs=o.observation or {};data[#data+1]={signup=s,offer=o,cells={"","",self:ColorName(o.characterName,o.class).." / "..o.spec.." ("..o.role..")",tostring(obs.gs or "?"),tostring(obs.gls or "?")}} end end
 end
 f.footer:SetText(string.format("%d %s / %d %s / %d %s",counts.players,self:T("players","játékos"),counts.characters,self:T("characters","karakter"),counts.offers,self:T("offers","ajánlat")))
 local visible=math.min(12,math.max(0,math.floor((f.body:GetHeight()-36)/self.profile.rowHeight)));self.calendarRowOffset=math.min(self.calendarRowOffset or 0,math.max(0,#data-visible))
 for i=1,visible do local entry=data[i+self.calendarRowOffset];local row=f.body.rows[i]
  if not row then row=CreateFrame("Button",nil,f.body);row.labels={};for column=1,5 do row.labels[column]=self:Label(row,"",0,4,100,12) end;row.highlight=row:CreateTexture(nil,"BACKGROUND");row.highlight:SetAllPoints();row.highlight:SetTexture(self.blue[1],self.blue[2],self.blue[3],.12);row.highlight:Hide();row:SetScript("OnEnter",function()row.highlight:Show()end);row:SetScript("OnLeave",function()row.highlight:Hide()end);f.body.rows[i]=row end
  if entry then
   local proportions={0,.20,.40,.82,.91,1};for column,label in ipairs(row.labels) do label:ClearAllPoints();label:SetPoint("TOPLEFT",row,"TOPLEFT",proportions[column]*f.body:GetWidth()+4,-4);label:SetWidth((proportions[column+1]-proportions[column])*f.body:GetWidth()-8);label:SetHeight(self.profile.rowHeight-6);label:SetText(tostring(entry.cells[column] or ""));label:SetTextColor(unpack(entry.header and self.blue or {.93,.94,.95,1})) end
   row:SetWidth(f.body:GetWidth());row:ClearAllPoints();row:SetPoint("TOPLEFT",0,-(i-1)*self.profile.rowHeight);row:SetHeight(self.profile.rowHeight-1);row:Show();row:SetScript("OnClick",function()
   if entry.signup then if entry.offer then R:Guard(entry.offer.characterName,entry.signup.note.."\n"..R:ObservationText(entry.offer),{{text=R:T("Close","Bezárás"),run=function()end}}) else R.expanded=R.expanded or {};R.expanded[entry.signup.playerKey]=not R.expanded[entry.signup.playerKey];R:RefreshCalendar() end end
  end) else row:Hide() end
 end
 self:CalendarAction(f,1,self:T("My signup","Saját jelentkezésem"),function()R:OpenSignupEditor(e)end,f.body:GetHeight()-28)
end
function R:ObservationText(o)
 local obs=o.observation;if not obs then return self:T("No observation; intended spec: ","Nincs megfigyelés; vállalt spec: ")..o.spec end
 local old=obs.observedAt and time()-obs.observedAt>self.profile.staleDays*86400
 return self:T("Intended: ","Vállalt: ")..o.spec.." | "..self:T("Observed: ","Megfigyelt: ")..tostring(obs.observedSpec or "?").."\n"..tostring(obs.source).." | "..tostring(obs.observedAt or "?").." | "..tostring(obs.modelVersion or "?").."\nGS: "..tostring(obs.gs or "?").." / "..tostring(obs.gsObservedAt or "?").." | GLS: "..tostring(obs.gls or "?").." / "..tostring(obs.glsObservedAt or "?")..(obs.partial and " | ? partial" or "")..(old and "\n"..self:T("Old observation","Régi megfigyelés") or "")
end
function R:RenderPublic(parent,e)
 local p=self.data.public[e.id];if not p or p.revoked then self:RenderPublicEmpty(parent,p and p.revoked);return end
 local title=self:T("Published by ","Kihirdető: ")..tostring(p.publishedBy or e.coordinator).."  |  "..self:T("Revision ","Változat ")..p.publicRevision
 if e.compNeedsReview then title=title.."  |  "..self:T("Event changed; review this comp","Az esemény változott; a comp ellenőrizendő") end
 self:CompGrid(parent,p,parent:GetWidth(),parent:GetHeight(),title,{previewAction=function()R:OpenCompPreview(p.capacity)end});return

end
function R:RenderOrganizing(f,e)
 if not self:MRCBridge() then f.footer:SetText(self:ErrorText("BRIDGE")) end
 local actions={
  {self:T("Build comp from signups (MRC)","Comp a jelentkezőkből (MRC)"),function()local r=R:OpenPremade(e);if not r.ok then R:Notice(r.userMessage) end end},
  {self:T("Publish comp","Comp kihirdetése"),function()R:OpenPublication(e)end},
  {e.signupState=="open" and self:T("Close signups","Jelentkezés lezárása") or self:T("Reopen signups","Jelentkezés újranyitása"),function()local copy=R:Copy(e);copy.signupState=copy.signupState=="open" and "closed" or "open";local r=R:CommitEvent(copy);R:Notice(r.userMessage)end},
  {self:T("Edit event","Esemény szerkesztése"),function()R:OpenEventEditor(e)end},
  {self:T("Delete announced raid","Meghirdetett raid törlése"),function()local r=R:DeleteEvent(e,function(ok,why)R:Notice(ok and R:T("Raid deleted from Calendar.","Raid törölve a naptárból.") or R:ErrorText(why))end);if not r.ok then R:Notice(r.userMessage) end end},
  {self:T("Pending requests / identity","Függő kérelmek / MAIN-egyeztetés"),function()R:OpenPending(e)end},
  {self:T("Record guest","Vendég rögzítése"),function()R:OpenGuest(e)end},
  {self:T("Coordinator / private draft","Koordinátor / privát vázlat"),function()R:OpenCoordination(e)end},
  {self:T("Cancel event","Esemény lemondása"),function()local c=R:Copy(e);c.state="cancelled";R:Guard(e.title,R:T("Cancel this native event? Saved MRC plans are retained. Native title: ","Lemondod a natív eseményt? A mentett MRC-tervek megmaradnak. Natív cím: ")..R:NativeTitle(c),{{text=R:T("Cancel event","Lemondás"),run=function()local r=R:CancelEvent(e,function(ok,why)R:Notice(ok and R:T("Raid cancelled.","Raid lemondva.") or R:ErrorText(why))end);if not r.ok then R:Notice(r.userMessage) end end},{text=R:T("Back","Vissza"),run=function()end}})end},
  {self:T("Archive finished event","Befejezett esemény archiválása"),function()local result=R:ArchiveEvent(e);R:Notice(result.userMessage)end}}
 local proposal=self.db.organizerPrivate[e.id];proposal=proposal and proposal.publicationProposal
 if not f.body.organizeContent then
  f.body.organizeContent,f.body.organizeScroll=self:Scroll(f.body,0,0,f.body:GetWidth(),f.body:GetHeight(),380)
  f.organizeSections={}
 end
 local content,scroll=f.body.organizeContent,f.body.organizeScroll;local width=f.body:GetWidth()-24
 scroll:SetSize(width,f.body:GetHeight());content:SetWidth(width);scroll:Show()
 local columns=width>=560 and 2 or 1;local gap=12;local half=(width-gap*(columns-1))/columns
 local groups={
  {self:T("Raid composition","Raid összeállítása"),{1,2},self:T("Choose from applicants, then publish the finished comp.","Válassz a jelentkezőkből, majd hirdesd ki a kész compot.")},
  {self:T("Participants","Résztvevők"),{3,6,7},self:T("Manage signups, pending requests and guests.","Jelentkezések, függő kérelmek és vendégek kezelése.")},
  {self:T("Event settings","Esemény beállításai"),{4,8},self:T("Edit raid details or coordinate the private draft.","Raidadatok szerkesztése és a privát vázlat egyeztetése.")},
  {self:T("Event lifecycle","Esemény lezárása"),{9,5,10},self:T("Cancellation, Calendar deletion and finished-event archive.","Lemondás, naptárból törlés és befejezett raid archiválása.")}}
 local rows={};local y=0
 for i,g in ipairs(groups) do
  local col=(i-1)%columns;local row=math.floor((i-1)/columns)+1;local h=68+#g[2]*34
  if columns==2 then h=170 end;rows[row]=math.max(rows[row] or 0,h);if col==0 and i>1 then y=y+rows[row-1]+gap end
  local section=f.organizeSections[i];if not section then section=self:Section(content,g[1],0,0,half,h);section.hint=self:Label(section,"",12,30,half-24,11,self.blue);f.organizeSections[i]=section end
  section:ClearAllPoints();section:SetPoint("TOPLEFT",col*(half+gap),-y);section:SetSize(half,h);section.titleLabel:SetText(g[1]);section.titleLabel:SetWidth(half-24);section.titleLabel:SetHeight(20);section.hint:SetText(g[3]);section.hint:SetWidth(half-24);section.hint:SetHeight(30)
  for j,index in ipairs(g[2]) do local a=actions[index];local b=self:CalendarAction(f,index,a[1],a[2]);b:SetParent(section);b:SetFrameLevel(section:GetFrameLevel()+2);b:ClearAllPoints();b:SetPoint("TOPLEFT",12,-(64+(j-1)*34));b:SetWidth(half-24)
   self:Enable(b,index~=2 or self:CanPublish(e) and self:MRCBridge()~=nil or self:Coordinator(e) and proposal and self:CanPublish(e,proposal.sender))
  end
 end
 content:SetHeight(y+rows[#rows]);local maximum=math.max(0,content:GetHeight()-scroll:GetHeight());scroll:SetVerticalScroll(math.min(scroll:GetVerticalScroll(),maximum))
 scroll:EnableMouseWheel(true);scroll:SetScript("OnMouseWheel",function(_,delta)scroll:SetVerticalScroll(math.max(0,math.min(maximum,scroll:GetVerticalScroll()-delta*34)))end)

end
