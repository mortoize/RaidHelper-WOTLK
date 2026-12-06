local R=MortoizesRaidHelper
local function enabled(button,on)if on then button:Enable() else button:Disable() end end
function R:CalendarRecoveryRows()
 local rows={};local seen={}
 local function add(id)
  local e=R.data and R.data.events[id] or R.db.localEventDrafts[id]
  if e and e.scope==R.scope and not seen[id] and #rows<100 then seen[id]=true;rows[#rows+1]={value=id,text=e.title,event=e} end
 end
 for _,q in pairs(self.db.nativeQuarantine) do if q.scope==self.scope then add(q.eventID) end end
 for id,journal in pairs(self.db.journal) do if journal.event and journal.event.scope==self.scope then add(id) end end
 local selected=self:SelectedEvent();if selected and self:CanOrganize(selected,nil,true) then add(selected.id) end
 table.sort(rows,function(a,b)return a.value<b.value end);return rows
end
function R:OpenCalendarRecovery()
 local f=self.windows.Recovery
 if not f then
  f=self:Window("Recovery",self:T("Calendar recovery","Naptár helyreállítása"),680,500)
  local section=self:Section(f,self:T("Uncertain results and legacy records","Bizonytalan eredmények és korábbi bejegyzések"),12,42,656,282)
  f.choice=self:Dropdown(section,12,30,632,function()return R:CalendarRecoveryRows()end,function()return f.id end,function(id)f.id=id;R:RefreshCalendarRecovery(f)end)
  f.message=self:Label(section,"",12,78,632);f.message:SetHeight(186)
  f.check=self:Button(f,self:T("Check only","Csak olvasó ellenőrzés"),12,340,208,function()
   local id=f.id;local e=id and (R.data.events[id] or R.db.localEventDrafts[id]);if not e then return end
   local function done(ok,code)if ok then R:NativeFound(id) end;f.footer:SetText(ok and R:T("Native event found. Review before restoring.","A natív esemény megvan. Helyreállítás előtt ellenőrizd.") or R:ErrorText(code));R:RefreshCalendarRecovery(f)end
   if R.db.journal[id] and not R:IsEventDeleted(id) then R:RecoverNative(id,done) else R:NativeVerify(e,done) end
  end)
  f.restore=self:Button(f,self:T("Preview restoration","Helyreállítás előnézete"),232,340,216,function()
   if not f.id then return end
   R:PreviewNativeRestore(f.id,function(result)
    if not result.ok then f.footer:SetText(result.userMessage);return end
    local p=result.data
    R:Guard(R:T("Restore native binding","Natív kapcsolat helyreállítása"),p.event.title.."\n"..R:DateText(p.event.start).."\n"..R:T("Restore this existing native raid with a new binding? History and MRC plans are kept. This does not create another raid.","Új kapcsolattal helyreállítod ezt a meglévő natív raidet? Az előzmény és az MRC-terv megmarad. Nem készül újabb raid."),{{text=R:T("Restore","Helyreállítás"),run=function()
     local queued=R:RestoreNativeEvent(p,function(ok,code)f.footer:SetText(ok and R:T("Binding restored.","Kapcsolat helyreállítva.") or R:ErrorText(code));R:RefreshCalendarRecovery(f)end)
     if not queued.ok then f.footer:SetText(queued.userMessage) end
    end},{text=R:T("Back","Vissza"),run=function()end}})
   end)
  end)
  f.hideLocal=self:Button(f,self:T("Hide / show locally","Elrejtés / megjelenítés helyben"),460,340,208,function()
   if not f.id then return end;local key=R.scope..":"..f.id
   local result=R:HideMissingLocally(f.id,not R.db.nativeHidden[key]);f.footer:SetText(result.userMessage);R:RefreshCalendarRecovery(f)
  end)
  f.relink=self:Button(f,self:T("Link the open Calendar event","Kapcsolás a megnyitott naptáreseményhez"),12,380,320,function()
   local result=R:PreviewOpenNativeRelink(f.id);if not result.ok then f.footer:SetText(result.userMessage);return end
   local p=result.data
   R:Guard(R:T("Confirm Calendar connection","Naptárkapcsolat megerősítése"),p.event.title.."\n"..R:DateText(p.event.start).."\n"..R:T("Connect this existing native raid? Signup history and MRC plans keep the same MRH event ID. No Calendar event is created or edited.","Ehhez a meglévő natív raidhez kapcsolódjon? A jelentkezések és az MRC-tervek azonosítója megmarad. Nem hozunk létre és nem módosítunk naptáreseményt."),{{text=R:T("Connect","Kapcsolás"),run=function()local queued=R:ApplyOpenNativeRelink(p,function(ok,code)f.footer:SetText(ok and R:T("Calendar connection restored.","Naptárkapcsolat helyreállítva.") or R:ErrorText(code));R:RefreshCalendarRecovery(f)end);if not queued.ok then f.footer:SetText(queued.userMessage) end end},{text=R:T("Back","Vissza"),run=function()end}})
  end)
  f.clean=self:Button(f,self:T("Remove the old technical footer","Régi technikai jelölő eltávolítása"),344,380,324,function()
   local e=f.id and R.data.events[f.id];if not e then return end
   R:Guard(R:T("Clean Calendar description","Naptárleírás tisztítása"),e.title.."\n"..R:T("Save this raid with a plain description? The old MRH code is removed; signup history and MRC plans are kept.","Mentjük ezt a raidet tiszta leírással? A korábbi MRH-kód eltűnik; a jelentkezések és az MRC-tervek megmaradnak."),{{text=R:T("Save","Mentés"),run=function()local queued=R:CommitEvent(e,function(ok,code)f.footer:SetText(ok and R:T("Description saved without a technical footer.","Leírás elmentve technikai jelölő nélkül.") or R:ErrorText(code));R:RefreshCalendarRecovery(f)end);if not queued.ok then f.footer:SetText(queued.userMessage) end end},{text=R:T("Back","Vissza"),run=function()end}})
  end)
  self:Button(f,self:T("Native diagnostics","Natív diagnosztika"),12,420,656,function()R:OpenNativeDiagnostics()end)
 end
 local rows=self:CalendarRecoveryRows();f.id=rows[1] and rows[1].value;f.choice.refresh();self:RefreshCalendarRecovery(f);self:Modal(f)
end
function R:RefreshCalendarRecovery(f)
 local rows=self:CalendarRecoveryRows();local previous=f.id;local selected
 for _,row in ipairs(rows) do if row.value==f.id then selected=row end end
 selected=selected or rows[1];f.id=selected and selected.value;local e=selected and selected.event
 if previous~=f.id then f.choice.refresh() end
 local q=e and self.db.nativeQuarantine[self.scope..":"..e.id];local journal=e and self.db.journal[e.id]
 f.message:SetText(e and (e.title.."\n"..self:DateText(e.start).."\n"..tostring(q and q.reason or journal and journal.phase or "").."\n\n"..self:T("Checking does not create or delete a raid. A missing cache is not proof of deletion. Local hiding affects only this client.","Az ellenőrzés nem készít és nem töröl raidet. A hiányzó cache nem bizonyít törlést. A helyi elrejtés csak ezt a klienst érinti.")) or self:T("No uncertain Calendar results.","Nincs bizonytalan naptáreredmény."))
 enabled(f.check,e~=nil);enabled(f.restore,e~=nil and self.data.events[e.id]~=nil and self:CanOrganize(e,nil,true) and e.coordinator==self.name);enabled(f.hideLocal,q~=nil)
 local own=e~=nil and self.data.events[e.id]~=nil and self:CanOrganize(e,nil,true) and e.coordinator==self.name
 enabled(f.relink,own);enabled(f.clean,own and not self:IsEventDeleted(e.id))
end
function R:OpenNativeDiagnostics()
 local f=self.windows.NativeDiagnostics
 if not f then
  f=self:Window("NativeDiagnostics",self:T("Native Calendar diagnostics","Natív Calendar diagnosztika"),700,520)
  local section=self:Section(f,self:T("Local phase trace - no event text or private data","Helyi fázisnapló - eseményszöveg és privát adat nélkül"),12,42,676,420)
  f.text=self:Input(section,"",12,30,652,374,true,nil,24000)
 end
 local lines={"MRH "..self.version.." | Interface 30300 | protocol "..self.protocolVersion,"Build: "..tostring(GetBuildInfo and select(2,GetBuildInfo()) or "unknown")}
 for _,entry in ipairs(self.db.nativeTrace) do lines[#lines+1]=string.format("%.1f | %s | %s | %s | %s | pending=%s | generation=%d | editor=%s | external=%s",entry.at/1000,entry.action or "",entry.kind or "",entry.phase or "",entry.code or "",tostring(entry.pending),entry.generation or 0,entry.visibleEditor or "-",entry.externalContext or "-") end
 self:SetInput(f.text,table.concat(lines,"\n"));self:Modal(f)
end
