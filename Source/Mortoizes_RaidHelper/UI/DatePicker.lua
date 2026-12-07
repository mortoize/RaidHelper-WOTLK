local function __m(value) local L=_G["Mortoizes_RaidHelper_DocumentationLocale"];return L and L:Source(value)or value end
local R=MortoizesRaidHelper
R.monthNames={enUS={"January","February","March","April","May","June","July","August","September","October","November","December"},huHU={"január","február","március","április","május","június","július","augusztus","szeptember","október","november","december"}}
function R:SetDateField(field,raw)
 field.mrhDateRaw=tostring(raw or "");local date=self:ParseDate(field.mrhDateRaw)
 field:SetText(date and string.format(__m("%04d.%02d.%02d.  |  %02d:%02d"),date.year,date.month,date.day,date.hour,date.minute) or self:T("Choose date and time","Dátum és idő kiválasztása"))
end
function R:DateField(parent,x,y,width,change,optional,title)
 local field=self:Button(parent,"",x,y,width,function()end);field.mrhDate=true;field.mrhDateChange=change;field.mrhDateOptional=optional;field.mrhDateTitle=title
 field:SetScript("OnClick",function()R:OpenDatePicker(field)end)
 local icon=field:CreateTexture(nil,"ARTWORK");icon:SetSize(18,18);icon:SetPoint("LEFT",5,0);icon:SetTexture(self.icon)
 local text=field:GetFontString();text:ClearAllPoints();text:SetPoint("LEFT",field,"LEFT",28,0);text:SetPoint("RIGHT",field,"RIGHT",-6,0);text:SetJustifyH("LEFT")
 self.dateFields=self.dateFields or {};self.dateFields[#self.dateFields+1]=field
 self:SetDateField(field,"");return field
end
function R:RefreshDatePicker()
 local f=self.windows.DatePicker;if not f or not f.selected then return end
 local lang=self.DocumentationLocale and self.DocumentationLocale:Language()or(self.profile.language=="enUS"and"enUS"or"huHU")
 f.month:SetText(string.format(__m("%s %d"),self.monthNames[lang][f.view.month],f.view.year))
 local first={year=f.view.year,month=f.view.month,day=1,hour=f.selected.hour,minute=f.selected.minute};local offset=self:Weekday(first)-1
 local today=self:ServerDate();local selected=self:Civil(f.selected)
 local weekdays=self.weekdayNames[lang]or self.weekdayNames.enUS
 for i,label in ipairs(f.weekdays) do label:SetText(weekdays[i]) end
 for i,button in ipairs(f.days) do
  local date=self:AddMinutes(first,(i-1-offset)*1440);button.date=date;button:SetText(tostring(date and date.day or ""));self:Enable(button,date and self:ValidDate(date) and true or false)
  self:ActiveButton(button,date and self:Civil(date)==selected)
  if not button.mrhSelected then button:GetFontString():SetTextColor(unpack(date and date.month==f.view.month and {.93,.94,.95,1} or {.45,.47,.50,1})) end
  if date and today and date.year==today.year and date.month==today.month and date.day==today.day then button:GetFontString():SetTextColor(unpack(self.gold)) end
 end
 f.hour.refresh();f.minute.refresh();f.preview:SetText(self:DateText(f.selected));if f.target.mrhDateOptional then f.clear:Show() else f.clear:Hide() end
end
function R:MoveDatePicker(delta)
 local f=self.windows.DatePicker;local month=f.view.month+delta;local year=f.view.year
 if month<1 then month=12;year=year-1 elseif month>12 then month=1;year=year+1 end
 if year<2000 or year>2100 then return end;f.view={year=year,month=month};self:RefreshDatePicker()
end
function R:ApplyDatePicker(clear)
 local f=self.windows.DatePicker;local value=not clear and self:Copy(f.selected) or nil
 if clear and not f.target.mrhDateOptional or not clear and not self:ValidDate(value) then return end
 local ok,why=f.target.mrhDateChange(value)
 if ok==false then f.preview:SetText(self:ErrorText(why));return end
 self:SetDateField(f.target,value and self:DateText(value):sub(1,16) or "");f:Hide()
end
function R:OpenDatePicker(target)
 local f=self.windows.DatePicker
 if not f then
  f=self:Window("DatePicker",self:T("Choose date and time","Dátum és idő kiválasztása"),360,450)
  local calendar=self:Section(f,self:T("Server calendar","Szervernaptár"),12,42,336,244)
  self:Button(calendar,"<",10,28,30,function()R:MoveDatePicker(-1)end)
  f.month=self:Label(calendar,"",48,33,240,13,self.gold)
  self:Button(calendar,">",296,28,30,function()R:MoveDatePicker(1)end)
  f.weekdays={};f.days={}
  for i=1,7 do f.weekdays[i]=self:Label(calendar,"",16+(i-1)*44,65,40,11,self.blue) end
  for i=1,42 do
   local button=self:Button(calendar,"",10+((i-1)%7)*44,84+math.floor((i-1)/7)*25,40,function()end);button:SetHeight(23)
   button:SetScript("OnClick",function()if button.date then f.selected=R:Copy(button.date);f.view={year=button.date.year,month=button.date.month};R:RefreshDatePicker()end end);f.days[i]=button
  end
  local timing=self:Section(f,self:T("Time (server)","Idő (szerver)"),12,298,336,70)
  self:Label(timing,self:T("Hour","Óra"),12,30,44);self:Label(timing,self:T("Minute","Perc"),170,30,44)
  local hours,minutes={},{};for n=0,23 do hours[#hours+1]={value=n,text=string.format("%02d",n)} end;for n=0,59 do minutes[#minutes+1]={value=n,text=string.format("%02d",n)} end
  f.hour=self:Dropdown(timing,62,26,88,hours,function()return f.selected and f.selected.hour end,function(v)f.selected.hour=v;R:RefreshDatePicker()end)
  f.minute=self:Dropdown(timing,222,26,88,minutes,function()return f.selected and f.selected.minute end,function(v)f.selected.minute=v;R:RefreshDatePicker()end)
  f.preview=self:Label(f,"",12,376,336,11,self.blue)
  self:Button(f,self:T("Today","Ma"),12,402,70,function()local today=R:ServerDate();today.hour=f.selected.hour;today.minute=f.selected.minute;f.selected=today;f.view={year=today.year,month=today.month};R:RefreshDatePicker()end)
  f.clear=self:Button(f,self:T("Clear","Törlés"),90,402,70,function()R:ApplyDatePicker(true)end)
  self:Button(f,self:T("Cancel","Mégse"),168,402,78,function()f:Hide()end)
  f.apply=self:Button(f,self:T("Apply","Alkalmazás"),254,402,94,function()R:ApplyDatePicker()end)
  f:HookScript("OnHide",function()if f.owner and f.owner.mrhDateBlocker then f.owner.mrhDateBlocker:Hide() end end)
 end
 if f:IsShown() then f:Hide() end
 local owner=target:GetParent();while owner and not owner.mrhWindow do owner=owner:GetParent() end;owner=owner and owner.mrhWindow
 f.owner=owner;f.target=target;f.selected=self:Copy(self:ParseDate(target.mrhDateRaw) or target.mrhDateDefault and target.mrhDateDefault() or self:ServerDate());f.view={year=f.selected.year,month=f.selected.month}
 f.title:SetText(target.mrhDateTitle and self:LocalText(target.mrhDateTitle) or self:T("Choose date and time","Dátum és idő kiválasztása"));f.footer:SetText("")
 if owner then
  owner.mrhDateBlocker=owner.mrhDateBlocker or CreateFrame("Frame",nil,owner);local blocker=owner.mrhDateBlocker;blocker:SetAllPoints(owner);blocker:SetFrameLevel(owner:GetFrameLevel()+20);blocker:EnableMouse(true);blocker:Show()
  if not owner.mrhDateHideHook then owner.mrhDateHideHook=true;owner:HookScript("OnHide",function()if f.owner==owner and f:IsShown() then f:Hide() end end) end
  for _,input in ipairs(owner.inputs or {}) do if input:HasFocus() then input:ClearFocus() end end
  f:ClearAllPoints();f:SetPoint("CENTER",owner,"CENTER",0,0)
 end
 f:SetFrameStrata("FULLSCREEN_DIALOG");f:SetFrameLevel(owner and owner:GetFrameLevel()+30 or 100);self:RefreshDatePicker();f:Show();f:Raise()
 self:RelayerWidgets()
end
