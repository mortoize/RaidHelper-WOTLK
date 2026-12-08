local R=MortoizesRaidHelper
function R:SignupSummary(s)
 if not s then return self:T("No data","Nincs adat") end
 local lines={self:ResponseText(s.response),self:T("Revision: ","Változat: ")..tostring(s.revision or s.baseRevision or 0),s.note or ""}
 for _,o in ipairs(s.offers or {}) do lines[#lines+1]=o.characterName.." / "..o.spec.." / "..o.role end;return table.concat(lines,"\n")
end
function R:OpenConflict(item)
 local f=self.windows.Conflict
 if not f then
  f=self:Window("Conflict",self:T("Resolve signup conflict","Jelentkezési konfliktus feloldása"),760,520,"MRH_ConflictMover");f.columns={};local width=(f:GetWidth()-48)/3
  for i,title in ipairs({self:T("Previous base","Korábbi alap"),self:T("Accepted","Elfogadott"),self:T("My change","Saját módosítás")}) do local section=self:Section(f,title,12+(i-1)*(width+12),42,width,330);local content=self:Scroll(section,8,28,width-16,292,600);f.columns[i]=self:Label(content,"",0,0,width-48) end
  f.selected={response=true,arrival=true,note=true,offers=true};local labels={response=self:T("Response","Válasz"),arrival=self:T("Arrival","Érkezés"),note=self:T("Note","Megjegyzés"),offers=self:T("Offers","Ajánlatok")};local i=0
  for _,key in ipairs({"response","arrival","note","offers"}) do self:Checkbox(f,labels[key],12+i*175,390,170,function(v)f.selected[key]=v end):SetChecked(true);i=i+1 end
  self:Button(f,self:T("Reapply selected changes","Kijelölt módosítások újraalkalmazása"),12,448,f:GetWidth()-24,function()
   local e=R.data.events[f.item.request.eventID];local current=R:OwnWorkingCopy(e);for key,on in pairs(f.selected) do if on then current[key]=R:Copy(f.item.request[key]) end end
   local result=R:SaveSignup(e,current);f.footer:SetText(result.userMessage);if result.ok then f:Hide() end
  end)
 end
 f.item=item;f.columns[1]:SetText(self:SignupSummary(item.base));f.columns[2]:SetText(self:SignupSummary(item.accepted));f.columns[3]:SetText(self:SignupSummary(item.request));self:Modal(f)
end
function R:GuildChoices()
 if not self:EnsureRoster() then return {} end
 local choices={};for _,m in pairs(self.roster or {}) do choices[#choices+1]={value=m.name,text=m.name} end;table.sort(choices,function(a,b)return a.value<b.value end);return choices
end
function R:OpenPending(e)
 local f=self.windows.Pending
 if not f then
  f=self:Window("Pending",self:T("Requests and identity verification","Kérelmek és MAIN-egyeztetés"),740,500);f.event=e
  local section=self:Section(f,self:T("Pending organizer review","Szervezői felülvizsgálatra vár"),12,42,f:GetWidth()-24,370)
  f.choice=self:Dropdown(section,12,28,f:GetWidth()-60,function()local out={};local p=R.db.organizerPrivate[f.event.id];for key,v in pairs(p and p.pending or {}) do out[#out+1]={value=key,text=v.sender.." | "..v.reason} end;return out end,function()return f.key end,function(v)f.key=v;R:RefreshPending(f)end)
  f.text=self:Label(section,"",12,68,f:GetWidth()-48)
  self:Label(section,self:T("Verified MAIN (organizer decision)","Igazolt MAIN (szervezői döntés)"),12,244,450)
  f.mainChoice=self:Dropdown(section,12,270,330,function()return R:GuildChoices()end,function()return f.main end,function(v)f.main=v end)
  self:Button(section,self:T("Verify ownership / MAIN","Tulajdonlás / MAIN igazolása"),360,270,300,function()
   local p=R.db.organizerPrivate[f.event.id];local pending=p and p.pending[f.key];if not pending or not f.main then return end
   local chars={};for _,o in ipairs(pending.request.offers) do chars[#chars+1]=o.characterName end
   local old=R.data.identities[R:NameKey(pending.sender)];local r=R:BindIdentity(f.event,pending.sender,f.main,chars,old and old.revision or 0);f.footer:SetText(r.ok and R:T("Binding shared. The member can reapply their request.","Kapcsolat megosztva. A tag újra mentheti a kérelmét.") or r.userMessage)
  end)
  self:Button(f,self:T("Approve late offers","Késői ajánlat jóváhagyása"),12,f:GetHeight()-60,290,function()local r=R:ApprovePending(f.event,f.key);f.footer:SetText(r.userMessage);R:RefreshPending(f)end)
  self:Button(f,self:T("Own conflicts","Saját konfliktusok"),330,f:GetHeight()-60,260,function()for _,item in pairs(R.outbox) do if item.state=="conflict" and item.request.eventID==f.event.id then R:OpenConflict(item);return end end;f.footer:SetText(R:T("No own conflict.","Nincs saját konfliktus."))end)
 end
 f.event=e;local p=self.db.organizerPrivate[e.id];f.key=next(p and p.pending or {});f.choice.refresh();self:RefreshPending(f);self:Modal(f)
end
function R:RefreshPending(f)
 local p=self.db.organizerPrivate[f.event.id];local request=p and p.pending and p.pending[f.key];f.text:SetText(request and (request.sender.." | "..self:ErrorText(request.reason).."\n"..self:SignupSummary(request.request)) or self:T("No pending requests.","Nincs függő kérelem."))
end
function R:OpenGuest(e)
 local f=self.windows.Guest
 if not f then
  f=self:Window("Guest",self:T("Organizer-recorded guest","Szervező által rögzített vendég"),600,380)
  local section=self:Section(f,self:T("Guest - not a self response","Vendég - nem saját válasz"),12,42,576,240)
  self:Label(section,self:T("Character name","Karakternév"),12,30,400);f.name=self:Input(section,"",12,54,540,26,false,function(v)f.guestName=v end,64)
  f.class="WARRIOR";f.spec="Arms";f.role="DPS"
  f.classChoice=self:Dropdown(section,12,100,240,function()local out={};for key in pairs(R.specs) do out[#out+1]={value=key} end;return out end,function()return f.class end,function(v)f.class=v;f.spec=R.specs[v][1];f.specChoice.refresh()end)
  f.specChoice=self:Dropdown(section,260,100,280,function()local out={};for _,v in ipairs(R.specs[f.class]) do out[#out+1]={value=v} end;return out end,function()return f.spec end,function(v)f.spec=v end)
  self:Dropdown(section,12,150,240,{{value="DPS"},{value="TANK"},{value="HEAL"}},function()return f.role end,function(v)f.role=v end)
  self:Button(f,self:T("Record guest","Vendég rögzítése"),12,302,576,function()local r=R:AddGuest(f.event,f.guestName,f.class,f.spec,f.role);f.footer:SetText(r.userMessage);if r.ok then f:Hide() end end)
 end;f.event=e;self:Modal(f)
end
function R:OpenCoordination(e)
 local f=self.windows.Coordination
 if not f then
  f=self:Window("Coordination",self:T("Coordination and MRC handover","Koordináció és MRC-átadás"),700,520)
  local section=self:Section(f,self:T("Explicit actions","Külön indított műveletek"),12,42,676,370)
  self:Label(section,self:T("Target organizer","Cél szervező"),12,30,500)
  f.targetChoice=self:Dropdown(section,12,54,620,function()if not R:EnsureRoster() then return {} end;local out={};for _,m in pairs(R.roster) do if R:CanOrganize(f.event,m.name) then out[#out+1]={value=m.name} end end;return out end,function()return f.target end,function(v)f.target=v end)
  local actions={
   {"Transfer coordinator","Koordinátor átadása",function()if f.target then R:Guard(f.target,R:T("Transfer native authority to this character?","Átadod a natív koordinációt ennek a karakternek?"),{{text=R:T("Transfer","Átadás"),run=function()local r=R:TransferCoordinator(f.event,f.target);f.footer:SetText(r.userMessage)end},{text=R:T("Back","Vissza"),run=function()end}})end end},
   {"Share saved private draft","Mentett privát vázlat átadása",function()local plans=R:SavedPlans(f.event);if plans.ok and plans.data[1] and f.target then local p=plans.data[1];local r=R:ShareDraft(f.event,p.id,p.revision,f.target);f.footer:SetText(r.userMessage) end end},
   {"Accept shared draft proposal","Közös vázlatjavaslat elfogadása",function()local r=R:AcceptPrivateDraft(f.event);f.footer:SetText(r.userMessage)end},
   {"Preview / import received draft in MRC","Kapott vázlat előnézete / importja az MRC-be",function()
    local p=R.db.organizerPrivate[f.event.id];local transfer=p and p.received;local api=R:MRCBridge();if not transfer or not api then f.footer:SetText(R:ErrorText("BRIDGE"));return end
    local preview=api.PreviewPrivateDraftImport(transfer);if not preview.ok then f.footer:SetText(preview.userMessage);return end
    R:Guard(R:T("Import preview","Import előnézet"),tostring(preview.data.draft.planName).." | "..#preview.data.draft.slots..R:T(" players; changes the MRC working draft only."," játékos; az MRC munkavázlatát módosítja."),{{text=R:T("Import","Import"),run=function()local r=api.ApplyPrivateDraftImport(preview.data);f.footer:SetText(r.userMessage)end},{text=R:T("Back","Vissza"),run=function()end}})
   end},
   {"Preview / apply new candidate data","Új jelentkezőadat előnézete / átvétele",function()
    local api=R:MRCBridge();if not api then return end;local p=api.PreviewCandidateUpdate({eventID=f.event.id});if not p.ok then return end
    R:Guard(R:T("Candidate update","Jelentkezőadat-frissítés"),#p.data.affected..R:T(" selected offers changed. Places and flags remain; invalid offers block export."," kiválasztott ajánlat változott. A helyek és jelölők megmaradnak; az érvénytelen ajánlat blokkolja az exportot."),{{text=R:T("Apply","Átvétel"),run=function()api.ApplyCandidateUpdate(p.data)end},{text=R:T("Back","Vissza"),run=function()end}})
   end},
   {"Reconcile native changes / uncertain publication","Natív változás / bizonytalan kihirdetés egyeztetése",function()
    local id=f.event.id;local j=R.db.journal[id]
    if j and j.kind=="publication" then R:RecoverPublication(id,function(ok,code)
     f.footer:SetText(code=="COMPLETE" and R:T("Publication acknowledged.","Kihirdetés visszaigazolva.") or R:ErrorText(code))
     if ok and code=="RETRY_AVAILABLE" then R:Guard(R:T("Retry publication","Kihirdetés újrapróbálása"),R:T("The native anchor is unchanged. Retry this frozen roster revision? Current offers and rights will be checked again.","A natív anchor változatlan. Újrapróbálod ezt a rögzített rosterverziót? Az aktuális ajánlatok és jogok újra ellenőrződnek."),{{text=R:T("Retry","Újrapróbálás"),run=function()local result=R:RetryPublication(id);f.footer:SetText(result.userMessage)end},{text=R:T("Back","Vissza"),run=function()end}}) end
    end)
    elseif j then R:RecoverNative(id,function(ok,code)f.footer:SetText(ok and R:T("Native result acknowledged.","Natív eredmény visszaigazolva.") or R:ErrorText(code))end)
    else R:PreviewNativeReconcile(f.event,function(result)
     if not result.ok then f.footer:SetText(result.errorCode=="NO_NATIVE_CHANGES" and R:T("No native changes.","Nincs natív változás.") or result.userMessage);return end
     local p=result.data;local old=R.data.events[id];local nextEvent=p.event
     local text=old.title.." / "..R:DateText(old.start).." -> "..nextEvent.title.." / "..R:DateText(nextEvent.start).."\n"..nextEvent.description.."\n"..R:T("Adopt native date, title, description and signup lock? Relative invite/deadline/end times move with the start; signups must reconfirm.","Átveszed a natív dátumot, címet, leírást és jelentkezési zárást? Az invite/határidő/befejezés a kezdéssel együtt tolódik; a jelentkezést újra meg kell erősíteni.")
     R:Guard(R:T("Native changes","Natív változások"),text,{{text=R:T("Adopt","Átvétel"),run=function()local applied=R:ApplyNativeReconcile(p);f.footer:SetText(applied.userMessage)end},{text=R:T("Back","Vissza"),run=function()end}})
    end) end
   end},
   {"Open MRC invitation preparation","MRC-meghívás előkészítésének megnyitása",function()local api=R:MRCBridge();local list=R:SavedPlans(f.event);if api and list.ok and list.data[1] then local p=list.data[1];local r=api.OpenInvitePreparation({eventID=f.event.id,planID=p.id,revision=p.revision});f.footer:SetText(r.userMessage) end end}}
  for i,a in ipairs(actions) do R:Button(section,R:T(a[1],a[2]),12,94+(i-1)*36,640,a[3]) end
 end;f.event=e;f.targetChoice.refresh();self:Modal(f)
end
