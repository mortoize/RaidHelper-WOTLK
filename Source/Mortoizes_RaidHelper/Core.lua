local R={version="0.1.2-RC5",schemaVersion=2,protocolVersion=2,prefix="MRH2",windows={},jobs={},sequence=0}
MortoizesRaidHelper=R
R.gold={215/255,181/255,109/255,1};R.blue={118/255,184/255,231/255,1}
R.icon="Interface\\AddOns\\Mortoizes_RaidHelper\\Media\\Emblem"
function R:Copy(v,seen)
 if type(v)~="table" then return v end;seen=seen or {};if seen[v] then error("cyclic data") end;seen[v]=true
 local t={};for k,x in pairs(v) do t[k]=self:Copy(x,seen) end;seen[v]=nil;return t
end
function R:T(en,hu)
 self.translations=self.translations or {};local pair={en,hu};self.translations[en]=pair;self.translations[hu]=pair
 return self.profile and self.profile.language=="enUS" and en or hu
end
function R:LocalText(text)local p=self.translations and self.translations[text];return p and (self.profile.language=="enUS" and p[1] or p[2]) or text end
function R:Result(ok,code,data)return {ok=ok and true or false,errorCode=code,schemaVersion=1,data=data,userMessage=self:ErrorText(code)} end
function R:UserAction(fn,...)
 local depth=self.userActionDepth or 0;self.userActionDepth=depth+1
 local function pack(...)return {n=select("#",...),...}end
 local result=pack(pcall(fn,...));self.userActionDepth=depth
 if not result[1] then error(result[2],0) end;return unpack(result,2,result.n)
end
function R:ErrorText(code)
 local permission={MRH_ORGANIZE_RIGHT={"This character lacks the MRH operation grant for this event. Settings -> Permissions. Edit Officer Note permits configuring these grants, but does not grant event operations automatically.","Ehhez a művelethez nincs kiosztott MRH-jogod. Beállítások -> Jogosultságok. Az Officer Note-jog a jogok kezelésére jogosít."},EVENT_COORDINATOR={"Only this event's coordinator can cancel or delete it.","Ezt az eseményt a koordinátora mondhatja le vagy törölheti."},OFFICER_NOTE_EDIT_REQUIRED={"Configuring MRH grants requires native Edit Officer Note permission on this character.","Az MRH jogainak beállításához az aktuális karakter natív Officer Note szerkesztési joga szükséges."},POLICY_CONFLICT={"Conflicting MRH permission branches need review in Settings -> Permissions.","Eltérő MRH-jogváltozatok: Beállítások -> Jogosultságok alatt egyeztetendők."},NATIVE_SCAN_LIMIT={"The native Calendar check could not cover its full range. No missing-event conclusion was made.","A natív ellenőrzés nem tudta lefedni a teljes naptártartományt. Hiányt nem állapítottunk meg."},NATIVE_NOT_APPLIED={"The refreshed Calendar still has the previous event. The pending write was not applied; prepare a new action if needed.","A frissített naptárban az esemény korábbi állapota van. A függő írás nem teljesült; szükség esetén új művelet indítható."}}
 if permission[code] then return self:T(permission[code][1],permission[code][2]) end
 if code=="NATIVE_NOT_FOUND" then return self:T("The native event is absent from the refreshed Calendar list.","A frissített naptárlistában nem található a natív esemény.") end
 if code=="EVENT_DELETED" then return self:T("This raid has been deleted from Calendar.","Ezt a raidet törölték a naptárból.") end
 if code=="NATIVE_EVENT_STILL_EXISTS" then return self:T("The refreshed Calendar still contains this raid. No deletion was confirmed; you can prepare a new deletion.","A frissített naptárban még megvan a raid. A törlés nem igazolt; új törlési művelet indítható.") end
 if code=="SYNC_OFF" then return self:T("Sync is disabled. Your local request is kept.","A szinkron kikapcsolt. A helyi kérelmed megmaradt.") end
 if code=="NATIVE_INSTANCE_MISSING" then return self:T("The selected raid/size is absent from the native Calendar list. No event was written.","A kiválasztott raid/létszám nincs a natív Calendar listájában. Nem történt eseményírás.") end
 local native={NATIVE_NOT_READY={"The native Calendar rejected the event settings before saving. Review the date and title, then retry.","A natív Calendar még nem fogadja el az esemény beállításait. Ellenőrizd a dátumot és címet, majd próbáld újra."},NATIVE_CANCELLED={"Calendar save cancelled. The local draft is kept.","A naptármentést megszakítottad. A helyi vázlat megmaradt."},NATIVE_CONFIRMED_ABSENT={"The refreshed Calendar contains no matching MRH event.","A frissített Calendarban nincs ehhez tartozó MRH-esemény."},NATIVE_API_ERROR={"The native Calendar call failed. The local draft is kept; check the Calendar before retrying.","A natív Calendar-hívás hibára futott. A vázlat megmaradt; újrapróbálás előtt ellenőrizd a naptárt."}}
 if native[code] then return self:T(native[code][1],native[code][2]) end
 if code=="END_TIME" then return self:T("Choose an end after the start, within 24 hours.","A befejezés a kezdés után, 24 órán belül legyen.") end
 if code=="TIME_ORDER" then return self:T("Invite and signup deadline cannot be after the start.","Az invite és a jelentkezési határidő nem lehet a kezdés után.") end
 local details={ARCHIVED={"Archived event: read-only history.","Archivált esemény: csak olvasható előzmény."},EVENT_NOT_FINISHED={"Archive after the event ends, or cancel it explicitly.","Archiválás az esemény vége után lehetséges; egyébként külön mondható le."},MINIMUM_LEVEL={"An offered character is below this event's minimum level.","Egy felajánlott karakter nem éri el az esemény minimum szintjét."},GUILD_CHARACTER_REQUIRED={"Offer a known character from the current guild. An organizer can record external guests.","Az aktuális guild ismert saját karakterét ajánld fel. Külső vendéget szervező rögzíthet."},WAITLIST_DISABLED={"The accepted Coming/Late player count reached capacity and the waitlist is disabled. Withdrawal remains available.","Az elfogadott Jövök/Későn játékosok száma elérte a kapacitást; a várólista tiltott. A visszavonás továbbra is lehetséges."},PAST_DEFAULT_TIME={"Invite or signup deadline is already in the past. Choose an explicit future time.","Az invite vagy a jelentkezési határidő már a múltban van. Válassz konkrét jövőbeli időpontot."},UNKNOWN_GUILD_CHARACTER={"A delegated name is absent from the current guild roster. Refresh and verify the spelling.","Egy delegált név nincs az aktuális guildrosterben. Frissíts és ellenőrizd a nevet."}}
 if details[code] then return self:T(details[code][1],details[code][2]) end
 local messages={QUEUED={"Queued; waiting for acknowledgment.","Művelet sorban; visszaigazolásra vár."},ack={"Acknowledged","Visszaigazolva"},pending={"Waiting for sync","Szinkronra vár"},identityPending={"MAIN verification pending","MAIN-egyeztetésre vár"},conflict={"Compare accepted and local changes","Hasonlítsd össze az elfogadott és helyi módosítást"},CORRUPT_SCHEMA={"Saved data is invalid and preserved. Restore a backup or use a compatible version.","A mentett adat hibás és megmaradt. Állíts vissza mentést, vagy használj kompatibilis verziót."},OFFER_REQUIRED={"Choose at least one offer, or change the response to Maybe/Not coming.","Válassz legalább egy ajánlatot, vagy módosítsd a választ Talán/Nem jövök értékre."},OFFER_WITHDRAWN={"A selected offer was withdrawn. Review the saved MRC plan.","Kiválasztott ajánlatot visszavontak. Nézd át a mentett MRC-tervet."},OFFER_WITHDRAWN_OR_CHANGED={"A selected offer changed. Refresh candidates and review the MRC plan.","Kiválasztott ajánlat változott. Frissítsd a jelentkezőadatot és nézd át az MRC-tervet."},SAVED_PLAN_REVISION={"The saved MRC revision changed. Choose its current saved version.","A mentett MRC-változat megváltozott. Válaszd az aktuális mentett verziót."},SAVE_OR_DISCARD_CURRENT_MRC_DRAFT={"Save or discard the current MRC working draft first.","Előbb mentsd vagy vesd el az aktuális MRC-munkavázlatot."},EVENT_CAPACITY_OR_INSTANCE_CHANGED={"The event changed. Apply a matching template and save the MRC plan again.","Az esemény változott. Alkalmazz hozzá illő template-et és mentsd újra az MRC-tervet."},NATIVE_EVENT_CHANGED={"The native event changed. Review its date/title before publishing.","A natív esemény változott. Kihirdetés előtt egyeztesd a dátumot és címet."},NATIVE_OWNER_RSVP={"The creator cannot remove their own RSVP here. MRH extras are saved independently.","A creator saját RSVP-je itt nem távolítható el. Az MRH-kiegészítés külön mentődik."},EVENT_SCOPE={"This event belongs to another guild context. Reopen the current guild Calendar.","Az esemény másik guildhez tartozik. Nyisd újra az aktuális guild naptárát."},SOURCE_CHANGED={"The MRC source changed. Create a fresh publication preview.","Az MRC-forrás változott. Készíts friss kihirdetési előnézetet."},PUBLICATION_PENDING={"Publication needs acknowledgment or reconciliation.","A kihirdetés visszaigazolásra vagy egyeztetésre vár."}}
 if messages[code] then return self:T(messages[code][1],messages[code][2]) end
 local titleLimit=type(code)=="string" and code:match("^NATIVE_TITLE_LIMIT_(%d+)$");if titleLimit then return self:T("Shorten the native title. Byte limit: ","Rövidítsd a natív címet. Byte-limit: ")..titleLimit end
 local descriptionLimit=type(code)=="string" and code:match("^NATIVE_DESCRIPTION_LIMIT_(%d+)$");if descriptionLimit then return self:T("Shorten the native description; the public marker also needs space. Byte limit: ","A Calendar-szöveg nem fér el a natív mezőben. A teljes leírás a vázlatban megmaradt. Byte-limit: ")..descriptionLimit end
 local errors={NO_GUILD={"Join a guild first.","Először csatlakozz egy guildhez."},NO_ELVUI={"ElvUI is required.","Az ElvUI szükséges."},FUTURE_SCHEMA={"Newer saved data: install a compatible MRH. Data preserved.","Újabb mentési séma: kompatibilis MRH szükséges. Az adatok megmaradtak."},PERMISSION={"This action lacks a required MRH, coordinator or native Calendar permission.","Ehhez a művelethez MRH-, koordinátori vagy natív Calendar-jog hiányzik."},NATIVE_BUSY={"Another Calendar editor owns the context. Close that editor, then use Refresh.","Másik Calendar-szerkesztő használja a naptárat. Zárd be azt a szerkesztőt, majd használd a Frissítést."},NATIVE_UNCERTAIN={"Native result uncertain. Use Refresh in the Calendar or signup header.","A natív eredmény bizonytalan. Használd a fejléc Frissítés gombját."},NATIVE_MISSING={"Native Calendar unavailable; no event was announced.","A natív Calendar nem érhető el; az esemény nincs meghirdetve."},MARKER_CONFLICT={"Duplicate or changed native marker. Resolve the binding first.","Duplikált vagy változott natív marker. Előbb egyeztesd a kapcsolatot."},CONFLICT={"Accepted data changed. Compare and reapply your changes.","Az elfogadott adat változott. Összehasonlítás után alkalmazd újra a módosítást."},BRIDGE={"A compatible MRC Premade export is required.","Ehhez kompatibilis MRC Premade export szükséges."},COORDINATOR={"Coordinator unavailable or authority unverified. Saved locally.","A koordinátor nem érhető el vagy nem igazolt. Helyben mentve."},IDENTITY={"MAIN or character ownership needs organizer verification.","A MAIN vagy a karakter tulajdonlása szervezői egyeztetést igényel."},LATE={"New offers after the deadline require approval.","A határidő utáni új ajánlat jóváhagyásra vár."},CANCELLED={"This event is cancelled.","Az esemény lemondva."},STALE_RANK={"A bound guild rank changed. Review and save the grants in Settings -> Permissions.","Egy hozzárendelt guildrang megváltozott. Beállítások -> Jogosultságok alatt ellenőrizd és mentsd újra a kiosztást."}}
 local e=errors[code];return e and self:T(e[1],e[2]) or tostring(code or "")
end
function R:Notice(text)self.status=text;if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffd7b56dMRH|r: "..tostring(text)) end;if self.RefreshCalendar then self:RefreshCalendar() end end
function R:Now()return GetTime and GetTime() or 0 end
function R:Combat()return InCombatLockdown and InCombatLockdown() end
function R:Later(key,delay,fn)
 self.jobs[key]={at=self:Now()+delay,run=fn};self:Wake()
end
function R:Wake()
 if not self.driver or self.driver:GetScript("OnUpdate") then return end
 self.driver:SetScript("OnUpdate",function(_,elapsed)
  R.elapsed=(R.elapsed or 0)+elapsed;if R.elapsed<.1 then return end;R.elapsed=0;local now=R:Now()
  local ready={};for k,j in pairs(R.jobs) do if j.at<=now then ready[#ready+1]={key=k,job=j} end end
  table.sort(ready,function(a,b)if a.job.at==b.job.at then return a.key<b.key end;return a.job.at<b.job.at end)
  local started=debugprofilestop and debugprofilestop();local ran=0
  for _,entry in ipairs(ready) do
   if ran>=8 or ran>0 and started and debugprofilestop()-started>=4 then break end
   local j=entry.job;if R.jobs[entry.key]==j then R.jobs[entry.key]=nil;ran=ran+1;local depth=R.userActionDepth;R.userActionDepth=0;local ok,err=pcall(j.run);R.userActionDepth=depth;if not ok then R:Notice(err) end end
  end
  if not next(R.jobs) then R.driver:SetScript("OnUpdate",nil) end
 end)
end
function R:StartPerformanceSample()
 if self.performanceSample then self:Notice(self:T("A 10-second sample is already running.","Már fut a 10 másodperces mérés."));return end
 local clock=debugprofilestop or function()return R:Now()*1000 end
 local sample={started=self:Now(),methods={},fps={},wrappers={}};self.performanceSample=sample
 local function pack(...)return {n=select("#",...),...}end
 for _,name in ipairs({"RefreshRoster","NativeEvent","ReceivePacket","ScheduleReminders","RefreshCalendar","TransportTick","ResumeIndexWork","OwnCharacters"}) do
  local fn=self[name];if fn then
   local metric={calls=0,ms=0,maximum=0};sample.methods[name]=metric
   local wrapper=function(...)
    local start=clock();local result=pack(pcall(fn,...));local took=math.max(0,clock()-start)
    metric.calls=metric.calls+1;metric.ms=metric.ms+took;metric.maximum=math.max(metric.maximum,took)
    if not result[1] then error(result[2],0) end;return unpack(result,2,result.n)
   end
   sample.wrappers[name]={original=fn,wrapper=wrapper};self[name]=wrapper
  end
 end
 self:Notice(self:T("Measuring MRH for 10 seconds. Keep playing as usual.","MRH mérés 10 másodpercig. Játssz tovább a megszokott módon."))
 local function tick()
  if GetFramerate then sample.fps[#sample.fps+1]=GetFramerate() end
  if R:Now()-sample.started<10 then R:Later("performanceSample",.25,tick);return end
  for name,entry in pairs(sample.wrappers) do if R[name]==entry.wrapper then R[name]=entry.original end end
  R.performanceSample=nil;sample.wrappers=nil;R.lastPerformanceSample=sample
  local lines={"MRH "..R.version.." | "..string.format("%.1fs",R:Now()-sample.started),R:T("Inclusive CPU times; nested methods overlap. No scriptProfile setting was changed.","Összesített CPU-idők; a beágyazott hívások átfednek. A scriptProfile beállítás nem változott.")}
  table.sort(sample.fps);if #sample.fps>0 then lines[#lines+1]=string.format("FPS min / median / max: %.1f / %.1f / %.1f",sample.fps[1],sample.fps[math.ceil(#sample.fps/2)],sample.fps[#sample.fps]) end
  for _,name in ipairs({"NativeEvent","RefreshRoster","ReceivePacket","TransportTick","ResumeIndexWork","ScheduleReminders","RefreshCalendar","OwnCharacters"}) do local m=sample.methods[name];if m then lines[#lines+1]=string.format("%s: %d calls | %.2fms total | %.2fms max",name,m.calls,m.ms,m.maximum) end end
  local jobs=0;for _ in pairs(R.jobs) do jobs=jobs+1 end;lines[#lines+1]=string.format("Jobs: %d | Calendar queue: %d | Send queue: %d",jobs,#R.nativeQueue,#R.sendQueue)
  lines[#lines+1]=R:T("This measures MRH work, not the CPU cost of every addon.","Ez az MRH munkáját méri, nem az összes addon CPU-költségét.")
  R:Guard(R:T("Performance sample","Teljesítménymérés"),table.concat(lines,"\n"),{{text=R:T("Close","Bezárás"),run=function()end}})
 end
 self:Later("performanceSample",.25,tick)
end
function R:Init(db,char)
 db=db or {};char=char or {}
 if type(db)~="table" or type(char)~="table" then self.blocked="CORRUPT_SCHEMA";return false,self.blocked end
 for _,v in ipairs({db.schemaVersion or 1,char.schemaVersion or 1}) do if type(v)~="number" or v%1~=0 or v<1 then self.blocked="CORRUPT_SCHEMA";return false,self.blocked elseif v>2 then self.blocked="FUTURE_SCHEMA";return false,self.blocked end end
 for _,key in ipairs({"guilds","ownOutbox","authority","organizerPrivate","localEventDrafts","journal","reminders"}) do if db[key]~=nil and type(db[key])~="table" then self.blocked="CORRUPT_SCHEMA";return false,self.blocked end end
 if char.profile~=nil and type(char.profile)~="table" then self.blocked="CORRUPT_SCHEMA";return false,self.blocked end
 for _,guild in pairs(db.guilds or {}) do
  if type(guild)~="table" then self.blocked="CORRUPT_SCHEMA";return false,self.blocked end
  for _,key in ipairs({"events","signups","public","policy","tombstones","identities","operations"}) do if guild[key]~=nil and type(guild[key])~="table" then self.blocked="CORRUPT_SCHEMA";return false,self.blocked end end
 end
 for _,a in pairs(db.authority or {}) do if type(a)~="table" then self.blocked="CORRUPT_SCHEMA";return false,self.blocked end end
 for _,key in ipairs({"nativeBindings","nativeOperations","nativeQuarantine","nativeTrace","nativeHidden"}) do if db[key]~=nil and type(db[key])~="table" then self.blocked="CORRUPT_SCHEMA";return false,self.blocked end end
 for _,journal in pairs(db.journal or {}) do if type(journal)~="table" then self.blocked="CORRUPT_SCHEMA";return false,self.blocked end end
 local migrating=(db.schemaVersion or 1)==1 and (next(db)~=nil or next(char)~=nil)
 if migrating and not db.legacyCalendarV1 then db.legacyCalendarV1={account=self:Copy(db),character=self:Copy(char)} end
 for _,key in ipairs({"nativeBindings","nativeOperations","nativeQuarantine","nativeTrace","nativeHidden"}) do db[key]=db[key] or {} end
 if migrating then
  for _,journal in pairs(db.journal or {}) do journal.legacy=true;journal.uncertain=true end
  for scope,guild in pairs(db.guilds or {}) do for id,t in pairs(guild.tombstones or {}) do if t.kind=="delete" then db.nativeQuarantine[scope..":"..id]={scope=scope,eventID=id,reason="LEGACY_DELETE",legacyFence=self:Copy(t)} end end end
 end
 db.schemaVersion=2;char.schemaVersion=2;self.blocked=nil
 for _,key in ipairs({"guilds","ownOutbox","authority","organizerPrivate","localEventDrafts","journal","reminders"}) do db[key]=db[key] or {} end
 char.profile=char.profile or {};self.db=db;self.profile=char.profile
 for _,authority in pairs(db.authority) do authority.verified=false end -- session clock/freshness never survives relog.
 local defaults={enabled=true,language="huHU",view="list",rowHeight=26,scale=1,reminder=15,sound=false,minimap=true,angle=220,sync=true,inviteMinutes=15,deadlineMinutes=60,repeatCount=1,retentionFuture=60,retentionPast=30,staleDays=7}
 for k,v in pairs(defaults) do if self.profile[k]==nil then self.profile[k]=v end end
 if self.profile.language~="huHU" and self.profile.language~="enUS" then self.profile.language="huHU" end
 if type(self.profile.rowHeight)~="number" or self.profile.rowHeight<22 or self.profile.rowHeight>32 then self.profile.rowHeight=26 end
 if type(self.profile.scale)~="number" or self.profile.scale<.75 or self.profile.scale>1.25 then self.profile.scale=1 end
 if type(self.profile.bindings)~="table" then self.profile.bindings={left="calendar",right="settings",shift="signup",alt="new",middle="none"} end
 self.nativeQueue={};self.sendQueue={};self.assemblies={};self.peers={};self.pendingNative={};self:RefreshScope();if self.InstallPagingReceiver then self:InstallPagingReceiver() end;return true
end
function R:RefreshScope()
 local guild=GetGuildInfo and GetGuildInfo("player");local realm=GetRealmName and GetRealmName() or "";local faction=UnitFactionGroup and UnitFactionGroup("player") or ""
 self.name=UnitName and UnitName("player") or "";self.realm=realm;self.guild=guild;self.scope=guild and realm..":"..faction..":"..guild or nil
 if self.db and self.scope then
  local g=self.db.guilds[self.scope];if not g then g={events={},signups={},public={},policy={revision=0,ranks={},characters={}},tombstones={},identities={},operations={}};self.db.guilds[self.scope]=g end
  for _,key in ipairs({"events","signups","public","policy","tombstones","identities","operations"}) do g[key]=g[key] or {} end
  g.policy.revision=g.policy.revision or 0;g.policy.ranks=g.policy.ranks or {};g.policy.characters=g.policy.characters or {};self.data=g
  self.db.ownOutbox[self.scope]=self.db.ownOutbox[self.scope] or {};self.outbox=self.db.ownOutbox[self.scope]
 else self.data=nil;self.outbox=nil end
 if self.RefreshRoster then self:RefreshRoster() end
end
function R:NextID(kind)
 self.db.serial=(self.db.serial or 0)+1;if self.db.serial>2147483647 then error("ID counter exhausted") end
 self.db.clientID=self.db.clientID or (tostring(time and time() or 0).."-"..self:SHA256(tostring(UnitGUID and UnitGUID("player") or self.name)..":"..tostring(self.realm)..":"..self:Now()..":"..math.random(100000,999999)):sub(1,12))
 return kind..self.db.clientID.."-"..self.db.serial
end
function R:Revision(n)if type(n)~="number" or n%1~=0 or n<0 or n>=2147483647 then return nil,"REVISION" end;return n+1 end
function R:Changed()if self.RefreshCalendar then self:RefreshCalendar() end;if self.RefreshSignupStatus then self:RefreshSignupStatus() end end
MortoizesRaidHelperAPI={schemaVersion=1,GetCapabilities=function()return R:Result(true,nil,{calendar=true,candidateSource=true,publication=true,version=R.version})end}
