local R=MortoizesRaidHelper
function R:EventDraftList()
 local list={};for _,draft in pairs(self.db.localEventDrafts or {}) do if draft.scope==self.scope then list[#list+1]=draft end end
 table.sort(list,function(a,b)return a.id<b.id end);return list
end
function R:DraftsFromEditor(f)
 if f.submitting then self:Notice(self:T("Finish or cancel the current Calendar save first.","Előbb fejezd be vagy szakítsd meg a folyamatban lévő naptármentést."));return end
 local function open()f.dirty=nil;f:Hide();R:OpenEventDrafts()end
 if not f.dirty then open();return end
 self:Guard(self:T("Open saved drafts","Mentett vázlatok megnyitása"),self:T("Save the current changes, discard them, or keep editing.","Mentsd a jelenlegi változásokat, vesd el őket, vagy folytasd a szerkesztést."),{{text=self:T("Save and open","Mentés és megnyitás"),run=function()f.saveLocal();open()end},{text=self:T("Discard","Elvetés"),run=open},{text=self:T("Back","Vissza"),run=function()end}})
end
function R:ReconcileEditorDraft(f)
 local id=f.working.id;local journal=self.db.journal[id];if not journal then return end
 f.submit:Disable();self:RecoverNative(id,function(ok,code)
  f.submit:Enable()
  if ok then
   f.working=R:Copy(R.data.events[id]);for _,key in ipairs({"title","goal","description","meeting"}) do f.working[key]=f.raw[key] end;f.repeatCount=1
   f.submit:SetText(R:T("Preview / announce","Előnézet / meghirdetés"));R:SelectEvent(id);f.footer:SetText(R:T("The event already exists; its binding was recovered. No duplicate was created.","Az esemény már létezik; kapcsolatát helyreállítottuk. Nem készült másolat."))
  else R:EditorError(f,code) end
 end)
end
function R:OpenEventDrafts()
 local f=self.windows.Drafts
 if not f then
  f=self:Window("Drafts",self:T("Local event drafts","Helyi eseményvázlatok"),640,460)
  f.section=self:Section(f,self:T("Saved on this computer","Ezen a gépen mentve"),12,42,f:GetWidth()-24,f:GetHeight()-90)
  f.empty=self:Label(f.section,"",12,32,f.section:GetWidth()-24);f.rows={};f.offset=0
  local E=ElvUI and ElvUI[1];local fontSize=E and E.db and E.db.general and E.db.general.fontSize or 12;local rowHeight=math.max(50,fontSize*2+16)
  local rows=math.max(1,math.floor((f.section:GetHeight()-42)/rowHeight))
  for i=1,rows do
   local row={};local y=32+(i-1)*rowHeight;row.text=self:Label(f.section,"",12,y,f.section:GetWidth()-204);row.text:SetHeight(fontSize+4)
   row.date=self:Label(f.section,"",12,y+fontSize+6,f.section:GetWidth()-204);row.date:SetHeight(fontSize+4)
   row.open=self:Button(f.section,self:T("Open","Megnyitás"),f.section:GetWidth()-188,y,88,function()if row.id then local draft=R.db.localEventDrafts[row.id];if draft then f:Hide();R:OpenEventEditor(draft) end end end)
   row.delete=self:Button(f.section,self:T("Delete","Törlés"),f.section:GetWidth()-94,y,82,function()
    local id=row.id;if not id then return end
    R:Guard(R:T("Delete local draft","Helyi vázlat törlése"),R:T("Delete this saved draft? Published calendar events are kept.","Törlöd ezt a mentett vázlatot? A meghirdetett naptáresemény megmarad."),{{text=R:T("Delete","Törlés"),run=function()R.db.localEventDrafts[id]=nil;R:RefreshEventDrafts();R:RefreshCalendar()end},{text=R:T("Back","Vissza"),run=function()end}})
   end);f.rows[i]=row
  end
  f.section:EnableMouseWheel(true);f.section:SetScript("OnMouseWheel",function(_,delta)f.offset=math.max(0,f.offset-delta);R:RefreshEventDrafts()end)
 end
 self:RefreshEventDrafts();self:Modal(f)
end
function R:RefreshEventDrafts()
 local f=self.windows.Drafts;if not f then return end;local list=self:EventDraftList();f.offset=math.min(f.offset,math.max(0,#list-#f.rows))
 f.empty:SetText(#list==0 and self:T("No saved drafts for the current guild.","Nincs mentett vázlat az aktuális guildhez.") or "")
 for i,row in ipairs(f.rows) do local draft=list[i+f.offset];row.id=draft and draft.id
  if draft then local raw=draft.editorRaw or {};local title=raw.title or draft.title;row.text:SetText(title~="" and title or self:T("Untitled raid","Névtelen raid"));row.date:SetText(raw.start or self:DateText(draft.start));row.text:Show();row.date:Show();row.open:Show();row.delete:Show()
  else row.text:Hide();row.date:Hide();row.open:Hide();row.delete:Hide() end
 end
 f.footer:SetText(string.format(self:T("%d local drafts | Scroll with the mouse wheel","%d helyi vázlat | Lapozás egérgörgővel"),#list))
end
function R:ChangeEditorDate(f,key,value)
 local start=self:ParseDate(f.raw.start)
 if value and key=="start" and self:Civil(value)<=(self:ServerNow() or 0) then return false,"PAST_DEFAULT_TIME" end
 if value and start and key~="start" then
  local delta=self:Civil(value)-self:Civil(start)
  if key=="finish" and (delta<=0 or delta>1440) then return false,"END_TIME" end
  if key~="finish" and delta>0 then return false,"TIME_ORDER" end
 end
 if key=="start" and start and value then
  local delta=self:Civil(value)-self:Civil(start)
  for _,other in ipairs({"invite","deadline","finish"}) do local date=self:ParseDate(f.raw[other]);if date then local shifted=self:AddMinutes(date,delta);if not self:ValidDate(shifted) then return false,"DATE" end end end
  for _,other in ipairs({"invite","deadline","finish"}) do local date=self:ParseDate(f.raw[other]);if date then f.raw[other]=self:DateText(self:AddMinutes(date,delta)):sub(1,16);self:SetDateField(f.fields[other],f.raw[other]) end end
 end
 f.raw[key]=value and self:DateText(value):sub(1,16) or "";f.dirty=true;f.footer:SetText("");return true
end
function R:OpenEventEditor(event)
 if not event and not self:ServerDate() then self:Notice(self:T("Server Calendar time is not ready yet. Try again after it loads.","A szerver naptári ideje még nem érhető el. Betöltés után próbáld újra."));return self:Result(false,"NATIVE_NOT_READY") end
 if not self:CanOrganize(event) then self:Notice(self:ErrorText("PERMISSION"));return end
 if not event and not self:CanAnnounce() then self:Notice(self:ErrorText("PERMISSION"));return end
 if not self:NativeReady() or not self:ServerDate() then self:Notice(self:ErrorText("NATIVE_MISSING"));return end
 local f=self.windows.Event
 if f and f:IsShown() and f.dirty then self:RequestClose(f);return end
 if not f then
  f=self:Window("Event",self:T("Announce / edit raid","Raid meghirdetése / szerkesztése"),760,620,"MRH_EventMover")
  f.drafts=self:HeaderButton(f,self:T("Drafts","Vázlatok"),f:GetWidth()-166,124,function()R:DraftsFromEditor(f)end)
  f.refresh=self:HeaderButton(f,self:T("Refresh","Frissítés"),f:GetWidth()-296,118,function()local e=R.data.events[f.working.id];if e then R:RefreshCurrentCalendar(e) else R:ReconcileEditorDraft(f) end end)
  local c,s=self:Scroll(f,12,42,f:GetWidth()-24,f:GetHeight()-116,1044);f.content=c;f.scroll=s;f.fields={};f.layoutFields={};local w=c:GetWidth()
  local E=ElvUI and ElvUI[1];local fontSize=E and E.db and E.db.general and E.db.general.fontSize or 12
  local labelHeight=math.max(18,fontSize+4);local controlHeight=math.max(26,fontSize+10);local fieldHeight=labelHeight+6+controlHeight
  local function input(parent,key,label,x,y,width,multi,limit)
   R:Label(parent,label,x,y,width);local height=multi and math.max(140,fontSize*7) or controlHeight
   local edit=R:Input(parent,"",x,y+labelHeight+6,width,height,multi,function(v)f.raw[key]=v;f.dirty=true;if key=="title" or key=="goal" or key=="description" or key=="meeting" then f.working[key]=v end;if key=="description" then R:RefreshEditorDescription(f) end end,limit);f.fields[key]=edit
   f.layoutFields[#f.layoutFields+1]={section=parent,control=edit.mrhInputFrame or edit};return edit
  end
  local row1=28;local row2=row1+fieldHeight+12;local row3=row2+fieldHeight+12;local row4=row3+fieldHeight+12
  local raidHeight=row4+fieldHeight+16;local raid=self:Section(c,self:T("Raid and purpose","Raid és cél"),0,0,w,raidHeight);f.raidSection=raid
  input(raid,"title",self:T("Title","Cím"),12,row1,w-24,false,80)
  local instanceWidth=w-48-96-180;local capacityX=24+instanceWidth;local difficultyX=capacityX+108
  self:Label(raid,"Raid instance",12,row2,instanceWidth);self:Label(raid,self:T("Capacity","Létszám"),capacityX,row2,96);self:Label(raid,self:T("Difficulty","Nehézség"),difficultyX,row2,180)
  local controlsY=row2+labelHeight+6
  f.instance=self:Dropdown(raid,12,controlsY,instanceWidth,function()local choices={};for key in pairs(R.capacities) do choices[#choices+1]={value=key} end;table.sort(choices,function(a,b)return a.value<b.value end);return choices end,function()return f.working and f.working.instance end,function(v)f.working.instance=v;f.working.capacity=R.capacities[v][1];f.capacity.refresh();f.dirty=true end)
  f.capacity=self:Dropdown(raid,capacityX,controlsY,96,function()local out={};for _,n in ipairs(R.capacities[f.working and f.working.instance or "ICC"]) do out[#out+1]={value=n,text=tostring(n)} end;return out end,function()return f.working and f.working.capacity end,function(v)f.working.capacity=v;f.dirty=true end)
  f.difficulty=self:Dropdown(raid,difficultyX,controlsY,180,{{value="Normal"},{value="Heroic"},{value="Mixed"},{value="Custom"}},function()return f.working and f.working.difficulty end,function(v)f.working.difficulty=v;f.dirty=true end)
  for _,control in ipairs({f.instance,f.capacity,f.difficulty}) do if control.mrhWidget then control.mrhWidget:SetHeight(controlHeight) else control:SetHeight(controlHeight) end;f.layoutFields[#f.layoutFields+1]={section=raid,control=control} end
  input(raid,"goal",self:T("Goal","Cél"),12,row3,w-24,false,160)
  input(raid,"minimumLevel",self:T("Minimum level (0=off)","Minimum szint (0=ki)"),12,row4,180,false,2)
  f.waitlist=self:Checkbox(raid,self:T("Allow waitlist","Várólista engedélyezve"),208,row4+labelHeight+6,math.max(200,w-220),function(v)f.working.waitlist=v;f.dirty=true end)
  local timingTop=raidHeight+12;local second=28+fieldHeight+16;local hintY=second+fieldHeight+16;local timingHeight=hintY+44
  local timing=self:Section(c,self:T("Server date and time","Szerverdátum és idő"),0,timingTop,w,timingHeight)
  local function date(key,label,x,y,width,optional)
   R:Label(timing,label,x,y,width);local field=R:DateField(timing,x,y+labelHeight+6,width,function(value)return R:ChangeEditorDate(f,key,value)end,optional,label);field:SetHeight(controlHeight);f.fields[key]=field;f.layoutFields[#f.layoutFields+1]={section=timing,control=field}
  end
  date("start",self:T("Start","Kezdés"),12,28,(w-36)/2)
  date("finish",self:T("End (optional, within 24h)","Vége (opcionális, 24 órán belül)"),(w+12)/2,28,(w-36)/2,true)
  date("invite",self:T("Planned invite","Tervezett invite"),12,second,(w-36)/2)
  date("deadline",self:T("Signup deadline","Jelentkezési határidő"),(w+12)/2,second,(w-36)/2)
  f.fields.finish.mrhDateDefault=function()local start=R:ParseDate(f.raw.start);return start and R:AddMinutes(start,180) end
  self:Label(timing,self:T("Server time. Moving the start also moves invite, deadline and end by the same amount.","Szerveridő. A kezdés módosításával az invite, határidő és befejezés együtt tolódik."),12,hintY,w-24,11,self.blue)
  local signupTop=timingTop+timingHeight+12;local repeatY=second+fieldHeight+16;local signupHeight=repeatY+fieldHeight+16
  local signup=self:Section(c,self:T("Signups and recurrence","Jelentkezés és ismétlődés"),0,signupTop,w,signupHeight)
  input(signup,"organizers",self:T("Organizers (guild character names, comma-separated)","Szervezők (guildkarakterek, vesszővel)"),12,28,w-24,false,512)
  input(signup,"publishers",self:T("Delegated comp publishers (guild names, comma-separated)","Delegált compkiadók (guildnevek, vesszővel)"),12,second,w-24,false,512)
  self:Label(signup,self:T("Create one event or choose a weekly series","Egy esemény vagy külön választott heti sorozat"),12,repeatY,w-24)
  f.repeatChoice=self:Dropdown(signup,12,repeatY+labelHeight+6,240,{{value=1,text=self:T("One event","Egy esemény")},{value=4,text=self:T("Weekly series: 4 events","Heti sorozat: 4 esemény")},{value=8,text=self:T("Weekly series: 8 events","Heti sorozat: 8 esemény")}},function()return f.repeatCount or 1 end,function(v)f.repeatCount=v;f.dirty=true end)
  local detailTop=signupTop+signupHeight+12;local multiHeight=math.max(140,fontSize*7);local hintY=28+labelHeight+6+multiHeight+8;local hintHeight=math.max(48,fontSize*3);local meetingY=hintY+hintHeight+12;local referenceY=meetingY+fieldHeight+16
  local detail=self:Section(c,self:T("Description and meeting","Leírás és találkozó"),0,detailTop,w,referenceY+fieldHeight+16)
  input(detail,"description",self:T("Description","Leírás"),12,28,w-24,true,1024)
  f.descriptionHint=self:Label(detail,"",12,hintY,w-24,12,self.blue);f.descriptionHint:SetHeight(hintHeight)
  input(detail,"meeting",self:T("Meeting place","Találkozóhely"),12,meetingY,w-24,false,120)
  input(detail,"referenceID",self:T("MRC reference ID (optional)","MRC referenciaazonosító (opcionális)"),12,referenceY,w-24,false,80)
  c:SetHeight(detailTop+detail:GetHeight()+12)
  self:Button(f,self:T("Save locally","Mentés helyben"),12,f:GetHeight()-68,170,function()f.saveLocal();f.dirty=nil;f.footer:SetText(R:T("Local draft saved.","Helyi vázlat mentve."))end)
  f.submit=self:Button(f,self:T("Preview / announce","Előnézet / meghirdetés"),f:GetWidth()-254,f:GetHeight()-68,242,function()R:SubmitEventEditor(f)end)
  local status=CreateFrame("Frame",nil,f);status:SetPoint("BOTTOMLEFT",12,6);status:SetSize(f:GetWidth()-24,32);status:SetFrameLevel(f:GetFrameLevel()+10);status:EnableMouse(false);f.statusHost=status
  f.footer:SetParent(status);f.footer:ClearAllPoints();f.footer:SetPoint("TOPLEFT",0,0);f.footer:SetHeight(32)
  f.saveLocal=function()local draft=R:Copy(f.working);draft.editorRaw=R:Copy(f.raw);draft.editorRepeatCount=f.repeatCount;R:SaveLocalEvent(draft);R:RefreshCalendar()end
 end
 f.working=event and self:Copy(event) or self:NewEvent();f.raw={};f.repeatCount=1;f.dirty=nil
 if event and not self.data.events[event.id] and (event.editorRepeatCount==4 or event.editorRepeatCount==8) then f.repeatCount=event.editorRepeatCount end
 local e=f.working
 for key,edit in pairs(f.fields) do local value=e[key]
  if key=="organizers" then value=table.concat(e.organizers,", ") elseif key=="publishers" then value=table.concat(e.publishers or {e.creator},", ") elseif key=="start" or key=="finish" or key=="invite" or key=="deadline" then value=value and self:DateText(value):sub(1,16) or "" end
  f.raw[key]=e.editorRaw and e.editorRaw[key] or tostring(value or "");if edit.mrhDate then self:SetDateField(edit,f.raw[key]) else self:SetInput(edit,f.raw[key]) end
 end
 f.waitlist:SetChecked(e.waitlist);f.instance.refresh();f.capacity.refresh();f.difficulty.refresh();f.repeatChoice.refresh();self:RefreshEditorDescription(f);f.footer:SetText("");f.submit:SetText(self.db.journal[e.id] and self:T("Check Calendar","Naptár ellenőrzése") or self:T("Preview / announce","Előnézet / meghirdetés"));self:Modal(f)
end
function R:RefreshEditorDescription(f)
 if not f.descriptionHint or not f.working then return end
 local e=self:Copy(f.working);local old=self.data.events[e.id]
 if not old or old.description~=e.description then e.calendarDescription=nil end
 local text,why,available,separate=self:CalendarDescriptionPlan(e)
 local message=text and (separate and self:T("The full description stays in MRH and is shared with MRH guild members. Calendar receives a shorter excerpt, shown in the preview.","A teljes leírás az MRH-ban megmarad, és az MRH-s guildtagokkal szinkronizálódik. A Calendar rövid kivonatot kap, amely az előnézetben látható.") or self:T("The full description fits in Calendar. MRH also keeps the complete text.","A teljes leírás belefér a Calendarba. Az MRH is megőrzi a teljes szöveget.")) or self:ErrorText(why)
 f.descriptionHint:SetText(string.format(self:T("MRH: %d / 1024 bytes. Calendar text: %d / %d bytes.\n%s","MRH: %d / 1024 bájt. Calendar-szöveg: %d / %d bájt.\n%s"),#e.description,text and #text or 0,math.max(0,available or 0),message))
end
function R:ReadEventEditor(f,validate)
 local e=self:Copy(f.working)
 for _,key in ipairs({"start","finish","invite","deadline"}) do if key=="finish" and f.raw[key]=="" then e[key]=nil else e[key]=self:ParseDate(f.raw[key]);if not e[key] then return nil,"DATE_"..key end end end
 e.minimumLevel=tonumber(f.raw.minimumLevel);e.organizers={};for name in f.raw.organizers:gmatch("[^,]+") do e.organizers[#e.organizers+1]=name:match("^%s*(.-)%s*$") end
 e.publishers={};for name in f.raw.publishers:gmatch("[^,]+") do e.publishers[#e.publishers+1]=name:match("^%s*(.-)%s*$") end
 e.referenceID=f.raw.referenceID~="" and f.raw.referenceID or nil
 if validate then
  local old=self.data.events[e.id];if not old or old.description~=e.description then e.calendarDescription=nil end
  local ok,why=self:ValidateEvent(e);if not ok then return nil,why end
  ok,why=self:PrepareCalendarDescription(e);if not ok then return nil,why end
 end;return e
end
function R:SubmitEventEditor(f)
 if f.submitting then return end
 if self.db.journal[f.working.id] then self:ReconcileEditorDraft(f);return end
 local e,why=self:ReadEventEditor(f,true);if not e then self:EditorError(f,why);return end
 local count=self.data.events[e.id] and 1 or f.repeatCount
 local lines={e.title.." | "..e.instance.." "..e.capacity.." "..e.difficulty,self:DateText(e.start),self:T("Waitlist: ","Várólista: ")..(e.waitlist and self:T("Enabled","Engedélyezve") or self:T("Disabled","Tiltva")),count==1 and self:T("Announce one event:","Egy esemény meghirdetése:") or string.format(self:T("Weekly series: %d independent events:","Heti sorozat: %d önálló esemény:"),count)}
 for i=1,count do lines[#lines+1]=self:DateText(self:AddMinutes(e.start,(i-1)*10080)) end
 if e.calendarDescription then lines[#lines+1]="\n"..self:T("Full description is kept in MRH. Calendar excerpt:","A teljes leírás az MRH-ban megmarad. Calendar-kivonat:");lines[#lines+1]=e.calendarDescription end
 self:Guard(self:T("Confirm native publication","Natív meghirdetés megerősítése"),table.concat(lines,"\n"),{{text=self:T("Announce","Meghirdetés"),run=function()
  f.submitting=true;f.submit:Disable();f.footer:SetText(R:ErrorText("QUEUED"));local queued=self:RepeatEvents(e,count,function(result)
   f.submitting=nil;f.submit:Enable();local message=string.format(self:T("Completed %d / failed %d / pending %d","Elkészült %d / hibás %d / vár %d"),#result.completed,#result.failed,#result.pending)
   if #result.failed==0 then f.dirty=nil;if result.completed[1] then f.working=self:Copy(self.data.events[result.completed[1]]);f.repeatCount=1;self.calendarDate=self:Copy(e.start);self.dayFilter=nil;self:SelectEvent(result.completed[1]) end;f.footer:SetTextColor(unpack(self.blue));f.footer:SetText(message);self:Notice(message)
   else self:EditorError(f,result.failed[1].code,message) end
  end);if not queued.ok then f.submitting=nil;f.submit:Enable();self:EditorError(f,queued.errorCode) end
 end},{text=self:T("Back","Vissza"),run=function()end}})
end
function R:EditorError(f,code,prefix)
 local message=self:T("Error: ","Hiba: ")..tostring(code).."\n"..(prefix and prefix.."\n" or "")..self:ErrorText(code);local key=code=="END_TIME" and "finish" or type(code)=="string" and code:match("^DATE_(%a+)$")
 local result=self.lastNativeResult;if result and result.eventID==f.working.id and result.code==code then message=message..string.format("\n%s: %s | %.1fs",self:T("Stage","Állapot"),result.phase or "?",result.seconds or 0) end
 if type(code)=="string" then key=key or code:match("^FIELD_(%a+)$");if code:match("^NATIVE_TITLE_LIMIT_") then key="title" elseif code:match("^NATIVE_DESCRIPTION_LIMIT_") then key="description" end end
 if code=="END_TIME" then message=message.."\n"..self:T("Start: ","Kezdés: ")..f.raw.start.."\n"..self:T("End: ","Vége: ")..f.raw.finish end
 f.footer:SetText("["..tostring(code).."] "..self:ErrorText(code));f.footer:SetTextColor(1,.35,.3,1);self:Notice("["..tostring(code).."] "..self:ErrorText(code))
 local actions={}
 local title=self.data.events[f.working.id] and self:T("Event changes were not saved","Az esemény módosítása nincs mentve") or self:T("Event was not announced","Az esemény nincs meghirdetve")
 if self.db.journal[f.working.id] and self.db.journal[f.working.id].uncertain then
  title=self:T("Calendar save needs verification","A naptármentés ellenőrzésre vár")
  message=message.."\n\n"..self:T("The save was sent; the event may already exist. Check Calendar to recover its connection without creating another event.","A mentést elküldtük; az esemény már létrejöhetett. A Naptár ellenőrzése helyreállíthatja a kapcsolatot, újabb esemény létrehozása nélkül.")
  f.submit:SetText(self:T("Check Calendar","Naptár ellenőrzése"))
  actions[#actions+1]={text=self:T("Check Calendar","Naptár ellenőrzése"),run=function()R:ReconcileEditorDraft(f)end}
 end
 if key and f.fields[key] then actions[#actions+1]={text=self:T("Edit","Javítás"),run=function()
  local input=f.fields[key];local control=input.mrhInputFrame or input
  for _,field in ipairs(f.layoutFields) do if field.control==control then local _,_,_,_,sectionY=field.section:GetPoint();local _,_,_,_,controlY=control:GetPoint();f.scroll:SetVerticalScroll(math.max(0,math.min(f.content:GetHeight()-f.scroll:GetHeight(),-sectionY-controlY-40)));break end end
  if input.mrhDate then R:OpenDatePicker(input) else input:SetFocus() end
 end} end
 actions[#actions+1]={text=self:T("Back","Vissza"),run=function()end};self:Guard(title,message,actions)
end
