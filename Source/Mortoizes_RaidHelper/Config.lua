-- Route only this addon's ElvUI pages through the optional owned adapter.
local function MortoizeSelectGroup(dialog, app, ...)
 local engine = ElvUI and ElvUI[1]
 if app == 'ElvUI' and engine and engine.Mortoize and type(engine.Mortoize.SelectOptionsPath) == 'function' and type(engine.MortoizeOpenOptions) == 'function' then
  return engine:MortoizeOpenOptions({...})
 end
 return dialog:SelectGroup(app, ...)
end
-- End owned options route adapter.
-- Select only at the native constructor boundary; base retains its semantic kind.
local function MortoizeNativeWidget(gui,kind)
 if gui and gui.GetWidgetVersion and gui:GetWidgetVersion(kind..'-ElvUI')then return kind..'-ElvUI'end
 return kind
end
local function __m(value) local L=_G["Mortoizes_RaidHelper_DocumentationLocale"];return L and L:Source(value)or value end
local R=MortoizesRaidHelper
local sectionLeases=setmetatable({},{__mode="k"})
local function releaseSection(widget)
 local surface=widget.mrhSectionSurface;if not surface then return end;widget.mrhSectionSurface=nil
 local lease=sectionLeases[surface];if lease then lease.count=lease.count-1;if lease.count==0 then surface:SetBackdropBorderColor(unpack(lease.color));sectionLeases[surface]=nil end end
end
function R:ConfigControls(root)
 local gui=LibStub and LibStub("AceGUI-3.0",true);if not gui then return end
 for _,base in ipairs({"EditBox","MultiLineEditBox"}) do
  local kind="MRH"..base
  if not gui:GetWidgetVersion(kind) then gui:RegisterWidgetType(kind,function()
   local w=gui:Create(MortoizeNativeWidget(gui,base));w.type=kind;local acquire,release=w.OnAcquire,w.OnRelease
   local function border()local f=w.scrollBG or w.frame;return f and (f.backdrop or f) end
   local function gold()
    local b=border();if not w.mrhLease or not b or not b.SetBackdropBorderColor then return end
    w.mrhWriting=true;b:SetBackdropBorderColor(unpack(R.gold));w.mrhWriting=nil
   end
   w.OnAcquire=function(self)if acquire then acquire(self) end;w.mrhLease=true
    local edit=w.editbox or w.editBox
    if edit then R:BindFocus(edit,function()return w.mrhLease end,function()return border() end)
    else local b=border();if b and b.GetBackdropBorderColor then w.mrhColor={b:GetBackdropBorderColor()};gold()
     if not w.mrhGoldHook and hooksecurefunc then w.mrhGoldHook=true;hooksecurefunc(b,"SetBackdropBorderColor",function(_,r,g,blue,a)if w.mrhLease and not w.mrhWriting then w.mrhColor={r,g,blue,a};gold() end end) end
    end end
   end
   w.OnRelease=function(self)w.mrhLease=nil;local edit=w.editbox or w.editBox;if edit then R:Focus(edit,true);edit:ClearFocus();if edit.mrhBlinkBefore then edit:SetBlinkSpeed(edit.mrhBlinkBefore);edit.mrhBlinkBefore=nil end end;local b=border();if w.mrhColor and b then b:SetBackdropBorderColor(unpack(w.mrhColor));w.mrhColor=nil end;if release then release(self) end end
   if w.SetDisabled then local disable=w.SetDisabled;w.SetDisabled=function(self,v)disable(self,v);local edit=w.editbox or w.editBox;if edit then edit.mrhDisabled=v;R:Focus(edit,v) end end end
   return w
  end,1) end
 end
 -- Original AceConfig rejects dialogControl on groups and always constructs
 -- its native InlineGroup. Decorate that owned container through a legal
 -- description widget; release restores the original pooled border RGBA.
 local kind="MRHSectionBorder"
 if not gui:GetWidgetVersion(kind) then gui:RegisterWidgetType(kind,function()
  local w=gui:Create("Label");w.type=kind;local release=w.OnRelease;w.frame:EnableMouse(false)
  w.frame:HookScript("OnShow",function()
   local parent=w.parent;local surface=parent and parent.type=="InlineGroup" and parent.content and parent.content:GetParent()
   if not surface or not surface.GetBackdropBorderColor then return end
   if w.mrhSectionSurface~=surface then releaseSection(w);local lease=sectionLeases[surface];if not lease then lease={count=0,color={surface:GetBackdropBorderColor()}};sectionLeases[surface]=lease end;lease.count=lease.count+1;w.mrhSectionSurface=surface end
   surface:SetBackdropBorderColor(unpack(R.gold))
  end)
  w.frame:HookScript("OnHide",function()releaseSection(w)end);w.OnRelease=function(widget)releaseSection(widget);if release then release(widget) end end;return w
 end,1) end
 local function walk(n)
  if n.type=="input" then n.dialogControl=n.multiline and "MRHMultiLineEditBox" or "MRHEditBox"
  elseif n.type=="group" and n.inline then
   n.dialogControl=nil
   if type(n.name)=="string" and n.name~="" then if n.name:sub(1,10)~="|cffd7b56d" then n.name="|cffd7b56d"..n.name.."|r" end;n.args.sectionBorder={type="description",name=" ",order=-100,width="full",dialogControl=kind} end
  end
  for _,c in pairs(n.args or {}) do walk(c) end
 end;walk(root)
end
function R:Options()
 local function desc(en,hu,order)return {type="description",name=function()return R:T(en,hu)end,order=order or 1}end
 local function execute(en,hu,fn,order)return {type="execute",name=self:T(en,hu),func=fn,order=order or 10}end
 local function selectOption(key,en,hu,values,order,update)
  return {type="select",name=self:T(en,hu),values=values,order=order or 2,get=function()return R.profile[key]end,set=function(_,v)R.profile[key]=v;if update then update(v) end end}
 end
 local function toggle(key,en,hu,order,update)return {type="toggle",name=self:T(en,hu),order=order or 2,get=function()return R.profile[key]end,set=function(_,v)R.profile[key]=v;if update then update() end end}end
 local function section(en,hu,args)return {type="group",inline=true,name=self:T(en,hu),args=args,order=1}end
 local function page(en,hu,order,args)return {type="group",name=self:T(en,hu),order=order,args={content=section(en,hu,args)}}end
 local function helpReader(chapter)
  return {language={type="select",name=self:T("Help language","Súgó nyelve"),order=1,values={huHU="Magyar",enUS="English"},get=function()return R.helpLanguage or R.profile.language end,set=function(_,v)R.helpLanguage=v end},
   search={type="input",name=self:T("Search","Keresés"),order=2,get=function()return R.helpQuery or "" end,set=function(_,v)R.helpQuery=v end},
   reader={type="description",fontSize="medium",name=function()return R:HelpText(chapter)end,order=3}}
 end
 local help=page("Help","Súgó",11,helpReader());help.childGroups="tree"
 for i,c in ipairs(self.helpChapters) do
  local index,chapter=i,c;local name=function()return (R.helpLanguage or R.profile.language)=="enUS" and chapter[1] or chapter[2] end
  local leaf=page(chapter[1],chapter[2],i+1,helpReader(index));leaf.name=name;leaf.args.content.name=name;help.args["chapter"..i]=leaf
 end
 local pages={
  overview=page("Overview","Áttekintés",1,{intro=desc("Native Calendar + MRH signups. Private Premade, templates and invitations belong to MRC. Save, publish and start invites are separate.","Natív Calendar + MRH-jelentkezések. Privát Premade, template és meghívás az MRC-ben. Mentés, kihirdetés és invite-start külön."),status={type="description",order=2,name=function()return "MRH "..R.version.." | ElvUI: "..tostring(ElvUI~=nil).." | MRC bridge: "..tostring(R:MRCBridge()~=nil).."\n"..(R.scope or R:ErrorText("NO_GUILD"))end},open=execute("Open Calendar","Naptár megnyitása",function()R:OpenCalendar()end)}),
  general=page("General","Általános",2,{enabled=toggle("enabled","Enable MRH","MRH engedélyezése",1,function()R:UpdateLauncher()end),language=selectOption("language","UI language","Felület nyelve",{huHU="Magyar",enUS="English"},2,function()R:InstallOptions();R:ProfileChanged()end)}),
  calendar=page("Calendar","Naptár",3,{view=selectOption("view","Default view","Alapnézet",{list=self:T("List","Lista"),week=self:T("Week","Hét"),month=self:T("Month","Hónap")}),own=toggle("ownFilter","My events only","Csak saját események",3),time=desc("Monday first, 24h server time. Local conversion is hidden until an offset is verified.","Hétfői hétkezdés, 24 órás szerveridő. Helyi átváltás csak igazolt eltérés után jelenhet meg.",4)}),
  events=page("Events","Események",4,{invite=selectOption("inviteMinutes","Invite minutes before start","Invite perccel a kezdés előtt",{[0]="0",[5]="5",[15]="15",[30]="30",[60]="60"}),deadline=selectOption("deadlineMinutes","Deadline minutes before start","Határidő perccel a kezdés előtt",{[0]="0",[15]="15",[30]="30",[60]="60",[120]="120"},3),recurrence=desc("New raids start as one event. Choose a weekly series in the event editor when needed.","Új raid alapból egy esemény. Heti sorozatot szükség esetén az eseményszerkesztőben válassz.",4),drafts=execute("Resume a local event draft","Helyi eseményvázlat folytatása",function()for _,e in pairs(R.db.localEventDrafts) do R:OpenEventEditor(e);return end;R:Notice(R:T("No local draft.","Nincs helyi vázlat."))end,5),link=execute("Link currently open native guild event","Megnyitott natív guildesemény összekapcsolása",function()local r=R:LinkOpenNative();if not r.ok then R:Notice(r.userMessage) end end,6)}),
  signup=page("Signup","Jelentkezés",5,{privacy=desc("Your note is visible to EVERY guild member. Choose known own characters; there is no self-name entry. GS and GLS remain separate observations.","A megjegyzésedet a guild MINDEN tagja látja. Ismert saját karakterből válassz; nincs saját névbeírás. A GS és GLS külön megfigyelés marad."),response=selectOption("defaultResponse","Default response","Alapválasz",{yes=self:ResponseText("yes"),maybe=self:ResponseText("maybe"),late=self:ResponseText("late"),no=self:ResponseText("no")}),source={type="description",order=3,name=function()return "GRM Personal: "..tostring(GRM335 and GRM335.Personal~=nil).." | "..#R:OwnCharacters()..R:T(" known own characters"," ismert saját karakter")end},open=execute("Edit my signup","Saját jelentkezésem szerkesztése",function()R:OpenSignupEditor()end)}),
  permissions=page("Permissions","Jogosultságok",6,{explain=desc("Edit Officer Note grants MRH permission configuration. Native Calendar rights are checked separately. Current character only; rank bindings invalidate on rank changes.","Officer Note szerkesztési joggal állíthatók az MRH jogok. A natív Calendar-jog külön ellenőrzött. Az aktuális karakter számít; rangváltozás érvényteleníti a rangkötést."),ranks={type="multiselect",name=self:T("Organizer ranks","Szervezői rangok"),order=2,disabled=function()return not R:Admin()end,values=function()if not R:EnsureRoster() then return {} end;local v={};for k,r in pairs(R.ranks or {}) do v[k]=r.name end;return v end,get=function(_,key)return (R.policyDraftRanks or R.data and R.data.policy.ranks or {})[key] and true or false end,set=function(_,key,v)R.policyDraftRanks=R.policyDraftRanks or R:Copy(R.data.policy.ranks);R.policyDraftRanks[key]=v end},characters={type="input",name=self:T("Delegated guild characters (comma-separated)","Delegált guildkarakterek (vesszővel)"),order=3,disabled=function()return not R:Admin()end,get=function()return R.policyDraftCharacters or "" end,set=function(_,v)R.policyDraftCharacters=v end},save={type="execute",name=self:T("Save shared permissions","Közös jogok mentése"),order=4,disabled=function()return not R:Admin()end,func=function()local chars=R:Copy(R.data.policy.characters);if R.policyDraftCharacters then chars={};for n in R.policyDraftCharacters:gmatch("[^,]+") do chars[R:NameKey(n:match("^%s*(.-)%s*$"))]=true end end;local r=R:SetPolicy(R.policyDraftRanks or R.data.policy.ranks,chars,R.data.policy.revision);R:Notice(r.ok and R:T("Permissions saved.","Jogok mentve.") or r.userMessage)end}}),
  sync=page("Sync","Szinkron",7,{enabled=toggle("sync","Enable synchronization","Szinkron engedélyezése"),request=execute("Refresh Calendar / reconcile selected event","Naptár frissítése / kijelölt esemény egyeztetése",function()R:RefreshCurrentCalendar()end,3),recovery=execute("Calendar recovery","Naptár helyreállítása",function()R:OpenCalendarRecovery()end,8),diagnostics=execute("Native diagnostics","Natív diagnosztika",function()R:OpenNativeDiagnostics()end,9),future=selectOption("retentionFuture","Future days","Jövőbeli napok",{[30]="30",[60]="60",[90]="90"},4),past=selectOption("retentionPast","Past days","Múltbeli napok",{[7]="7",[30]="30",[60]="60"},5),pending={type="description",order=6,name=function()local n=0;for _,i in pairs(R.outbox or {}) do if i.state~="ack" then n=n+1 end end;return R:T("Pending own requests: ","Függő saját kérelmek: ")..n end},conflict=execute("Resolve own conflict","Saját konfliktus feloldása",function()for _,item in pairs(R.outbox or {}) do if item.state=="conflict" then R:OpenConflict(item);return end end end,7)}),
  notifications=page("Notifications","Értesítések",8,{lead=selectOption("reminder","Minutes before planned invite","Perccel a tervezett invite előtt",{[0]=self:T("Off","Kikapcsolva"),[5]="5",[15]="15",[30]="30",[60]="60"},2,function()R:ScheduleReminders()end),sound=toggle("sound","Local reminder sound","Helyi emlékeztetőhang",3),test=execute("Silent visual test","Néma vizuális teszt",function()R:Notice(R:T("MRH reminder preview","MRH-emlékeztető előnézet"))end,4),soundTest=execute("Play reminder sound","Emlékeztetőhang lejátszása",function()PlaySound("RaidWarning")end,5),combat=desc("Reminders wait until combat ends. They send no chat messages and need no DBM.","Az emlékeztetők harc után jelennek meg. Nem küldenek chatüzenetet, DBM nem szükséges.",6)}),
  appearance=page("Appearance","Megjelenítés",9,{font=desc("Follows the active ElvUI font/media profile. Named gold sections and persistent blue native input focus.","Az aktív ElvUI font/média profilját követi. Címes arany szakaszok és tartós kék natív inputfókusz."),row=selectOption("rowHeight","Row height","Sormagasság",{[22]="22",[24]="24",[26]="26",[28]="28",[30]="30",[32]="32"},2,function()R:RefreshCalendar()end),scale=selectOption("scale","Window scale","Ablakskála",{[.75]="0.75",[1]="1.00",[1.25]="1.25"},3,function()R:ProfileChanged()end),reset=execute("Reset MRH movers","MRH mozgatók visszaállítása",function()local E=ElvUI and ElvUI[1];if E and E.ResetMovers then for _,f in pairs(R.windows) do if f.moverName then E:ResetMovers(f.moverName) end end end end,4)}),
  minimap=page("Minimap","Minimap",10,{visible=toggle("minimap","Show icon","Ikon megjelenítése",1,function()R:UpdateLauncher()end),dock=desc("Carbonite docks the same button; its dock owns the position while docked. No duplicate floating icon.","A Carbonite ugyanazt a gombot dokkolja; dokkolva a dock a pozíciógazda. Nincs külön lebegő második ikon.",2),reset=execute("Reset minimap angle","Minimap-szög visszaállítása",function()R.profile.angle=220;R:PlaceMinimap()end,20)}),
  help=help
 }
 local permissionArgs=pages.permissions.args.content.args;permissionArgs.ranks.hidden=true;permissionArgs.characters.hidden=true
 local function roleDraft(role)
  R.policyDraftRoles=R.policyDraftRoles or R:Copy(R.data and R.data.policy.roles or {})
  R.policyDraftRoles[role]=R.policyDraftRoles[role] or {ranks={},characters={},above=false};return R.policyDraftRoles[role]
 end
 permissionArgs.roles={type="group",inline=true,name=self:T("Separate operation rights","Műveletenként külön jogok"),order=2,args={}}
 for i,role in ipairs({"announce","organize","publish"}) do local key=role
  permissionArgs.roles.args[key]={type="group",inline=true,name=({announce=self:T("Announce native raids","Natív raid meghirdetése"),organize=self:T("Organize delegated events","Delegált esemény szervezése"),publish=self:T("Publish delegated comps","Delegált comp kihirdetése")})[key],order=i,args={
   ranks={type="multiselect",name=self:T("Explicit ranks","Explicit rangok"),order=1,disabled=function()return not R:Admin()end,values=function()if not R:EnsureRoster() then return {} end;local values={};for k,r in pairs(R.ranks or {}) do values[k]=r.name end;return values end,get=function(_,k)return roleDraft(key).ranks[k] and true or false end,set=function(_,k,v)roleDraft(key).ranks[k]=v end},
   above={type="toggle",name=self:T("Include ranks above the selected ranks","A kiválasztott rangok és felettük"),order=2,disabled=function()return not R:Admin()end,get=function()return roleDraft(key).above end,set=function(_,v)roleDraft(key).above=v end},
   characters={type="input",name=self:T("Delegated characters (comma-separated)","Delegált karakterek (vesszővel)"),order=3,disabled=function()return not R:Admin()end,get=function()local names={};for n,v in pairs(roleDraft(key).characters) do if v then names[#names+1]=n end end;table.sort(names);return table.concat(names,", ")end,set=function(_,v)local chars={};for n in v:gmatch("[^,]+") do chars[R:NameKey(n:match("^%s*(.-)%s*$"))]=true end;roleDraft(key).characters=chars end}}}
 end
 permissionArgs.save.func=function()
  for _,role in ipairs({"announce","organize","publish"}) do roleDraft(role) end
  local result=R:SetPolicy({}, {},R.data.policy.revision,R.policyDraftRoles);if result.ok then R.policyDraftRoles=nil end;R:Notice(result.ok and R:T("Permissions saved.","Jogok mentve.") or result.userMessage)
 end
 pages.permissions.args.content.args.review={type="execute",name=self:T("Review received permission conflict","Kapott jogosultsági konfliktus áttekintése"),order=5,hidden=function()return not R.pendingPolicy end,func=function()
  local p=R.pendingPolicy;if not p or not R:Admin(p.sender) or not R:PolicyRanksCurrent(p.policy) then return end
  local names={};for _,name in pairs(p.policy.ranks) do names[#names+1]=name end
  R:Guard(R:T("Verified Officer Note editor policy","Igazolt Officer Note szerkesztő szabályzata"),p.sender.." | r"..p.policy.revision.."\n"..table.concat(names,", ").."\n"..R:T("Use this verified public branch locally? This does not publish a policy change.","Ezt az igazolt publikus ágat használod helyben? Ez nem hirdet jogmódosítást."),{{text=R:T("Use reviewed branch","Áttekintett ág átvétele"),run=function()if R:Admin(p.sender) and R:PolicyRanksCurrent(p.policy) then R.data.policy=R:Pick(p.policy,{"revision","rankFingerprint","ranks","characters","roles","parents"});R.policyConflict=nil;R.pendingPolicy=nil;R:Changed() end end},{text=R:T("Back","Vissza"),run=function()end}})
 end}
 for i,key in ipairs({"left","right","shift","alt","middle"}) do local k=key;pages.minimap.args.content.args[k]={type="select",order=3+i,name=({left=self:T("Left click","Bal kattintás"),right=self:T("Right click","Jobb kattintás"),shift="Shift + Left",alt="Alt + Left",middle=self:T("Middle click","Középső kattintás")})[k],values={none="-",calendar=self:T("Calendar","Naptár"),settings=self:T("Settings","Beállítások"),signup=self:T("My signup","Saját jelentkezés"),new=self:T("New event","Új esemény"),help=self:T("Help","Súgó"),sync=self:T("Sync","Szinkron")},get=function()return R.profile.bindings[k]end,set=function(_,v)R.profile.bindings[k]=v end} end
 return {type="group",name=function() return __m("|cff76b8e7Mortoize's|r |cffd7b56dRaid Helper|r") end,order=96.2,childGroups="tree",args=pages}
end
function R:InstallOptions()
 local E=ElvUI and ElvUI[1];if not E then return end
 local function install()if not R.profile or not E.Options or not E.Options.args then return end;local root=R:Options();R:ConfigControls(root);E.Options.args.mortoizesRaidHelper=root end
 local plugin=LibStub and LibStub("LibElvUIPlugin-1.0",true);if plugin and not self.pluginRegistered then plugin:RegisterPlugin("Mortoizes_RaidHelper",install);self.pluginRegistered=true end;install()
end
function R:OpenSettings(page)
 local E=ElvUI and ElvUI[1];if not E then self:Notice(self:ErrorText("NO_ELVUI"));return end
 if self:Combat() then self:Later("settings",1,function()R:OpenSettings(page)end);self:Notice(self:T("Settings open after combat.","A beállítások harc után nyílnak meg."));return end
 self:InstallOptions();local D=E.Libs and E.Libs.AceConfigDialog
 if D and D.OpenFrames and D.OpenFrames.ElvUI then MortoizeSelectGroup(D, "ElvUI","mortoizesRaidHelper",page or "overview") else E:MortoizeOpenOptions("mortoizesRaidHelper,"..(page or "overview")) end
end
