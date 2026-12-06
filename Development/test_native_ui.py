"""Use installed WotLK ElvUI/AceGUI bodies via the maintained ecosystem fixture."""
from pathlib import Path
import contextlib,io,runpy,json,sys,os,hashlib
ROOT=Path(__file__).resolve().parents[1]
MRC=ROOT.parent/'Mortoizes_RaidCooldowns'
sys.path.insert(0,str(MRC/'Development'))
with contextlib.redirect_stdout(io.StringIO()):
 sourceRoot=Path(os.environ['MRC_SOURCE']).parent if os.environ.get('MRC_SOURCE') else MRC/'Source'
 state=runpy.run_path(str(MRC/'Development/test_beta82_native.py'),init_globals={'TEST_SOURCE':sourceRoot})
v=state['v']
v.execute('TEST_NATIVE_LIB=LibStub;local old=LibStub;LibStub=setmetatable({},{__call=function(_,name,...)if name=="AceGUI-3.0" then return REAL_GUI end;return old(name,...)end})')
source=Path(os.environ.get('MRH_SOURCE',ROOT/'Source/Mortoizes_RaidHelper'))
source_hashes={p.relative_to(source).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in source.rglob('*') if p.is_file()}
for name in ['Core.lua','Protocol/Codec.lua','Protocol/Digest.lua','UI/Widgets.lua','Help.lua','Config.lua']:
 v.execute((source/name).read_text(encoding='utf-8-sig'))
v.execute(Path('E:/world of warcraft 3.3.5a hd/Interface/AddOns/ElvUI_OptionsUI/Libraries/Ace3/AceGUI-3.0/widgets/AceGUIContainer-InlineGroup.lua').read_text(encoding='utf-8-sig'))
v.execute(Path('E:/world of warcraft 3.3.5a hd/Interface/AddOns/ElvUI_OptionsUI/Libraries/Ace3/AceGUI-3.0/widgets/AceGUIWidget-Label.lua').read_text(encoding='utf-8-sig'))
v.execute(Path('E:/world of warcraft 3.3.5a hd/Interface/AddOns/ElvUI_OptionsUI/Libraries/Ace3/AceGUI-3.0/widgets/AceGUIWidget-CheckBox.lua').read_text(encoding='utf-8-sig'))
v.execute('''
R=MortoizesRaidHelper;R.profile={language="huHU"};R.db={};R.data={policy={ranks={}}};R.ranks={};R.roster={}
local root={type="group",args={single={type="input"},multi={type="input",multiline=true},section={type="group",name="Section",inline=true,args={}}}}
R:ConfigControls(root)
assert(root.args.single.dialogControl=="MRHEditBox" and root.args.multi.dialogControl=="MRHMultiLineEditBox")
assert(not root.args.section.dialogControl and root.args.section.args.sectionBorder.dialogControl=="MRHSectionBorder")
local gui=LibStub("AceGUI-3.0")
for _,kind in ipairs({"MRHEditBox","MRHMultiLineEditBox"}) do
 local w=gui:Create(kind);w:OnAcquire();local edit=w.editbox or w.editBox;w:SetText("Árvíztűrő Hungarian / English")
 local b=edit.mrhBorder and edit.mrhBorder() or edit.backdrop or edit;local a,bb,c,d=b:GetBackdropBorderColor()
 edit:SetFocus();local red,g,blue=b:GetBackdropBorderColor();assert(red==R.blue[1] and blue==R.blue[3] and edit.blink==.5)
 edit:ClearFocus();local r,g,bv,aa=b:GetBackdropBorderColor();assert(r==a and g==bb and bv==c and aa==d)
 w:OnRelease();w:OnAcquire();edit:SetFocus();local r,g,bv=b:GetBackdropBorderColor();assert(r==R.blue[1] and bv==R.blue[3]);w:OnRelease()
end
local group=gui:Create("InlineGroup");group:OnAcquire();local b=group.content:GetParent()
local before={b:GetBackdropBorderColor()};local decorations={}
for i=1,2 do local w=gui:Create("MRHSectionBorder");group:AddChild(w);w.frame:Hide();w.frame:Show();decorations[i]=w end
local r,g,bv=b:GetBackdropBorderColor();assert(r==R.gold[1] and bv==R.gold[3])
decorations[1]:OnRelease();local r,g,bv=b:GetBackdropBorderColor();assert(r==R.gold[1] and bv==R.gold[3])
decorations[2]:OnRelease();local r,g,bv,a=b:GetBackdropBorderColor();assert(r==before[1] and g==before[2] and bv==before[3] and a==before[4])
local reused=decorations[1];reused.frame:Hide();reused.frame:Show();local r,g,bv=b:GetBackdropBorderColor();assert(r==R.gold[1] and bv==R.gold[3]);reused:OnRelease()
LibStub=TEST_NATIVE_LIB
M.premadeDraftDirty=false;M.premadeDraft=nil;M.premadeSession=nil
local bridge=MortoizesRaidCooldownsCalendarAPI
local snapshot={eventID="native-test",scope="native-guild",instance="ICC",capacity=25,revisions={main={own=1,identity=1}},candidates={{playerKey="main",mainName="NativeMain",revision=1,response="yes",offers={{id="native:1",characterKey="nativealt",characterName="NativeAlt",class="PALADIN",build=1,spec="Holy",role="HEAL"}}}}}
assert(bridge.RegisterCandidateProvider("MRH",{schemaVersion=1,GetCandidateSnapshot=function()return {ok=true,schemaVersion=1,data=snapshot}end}).ok)
assert(bridge.OpenEventPremade({eventID="native-test",scope="native-guild",instance="ICC",capacity=25,title="Native MRH bridge"}).ok)
assert(M.premadeFrame and M.premadeFrame:IsShown());assert(M:AddPremadeMain("main","nativealt"))
M.premadeDraft.slots[1].role="HEAL";M.premadeDraft.slots[1].plannedSpec="HOLY";assert(M:SavePremade())
assert(bridge.OpenInvitePreparation({eventID="native-test",planID=M.premadeDraft.id,revision=1}).ok)
assert(M.inviteFrame and M.inviteFrame:IsShown() and not M.premadeSession and M.calendarCandidateSnapshot)
''')
report={'passed':True,'nativeAceGUIEditBox':True,'nativeAceGUIMultiLine':True,'nativeInlineGroupGold':True,'actualMRCEventPremadeAndInviteUI':True,'noAutomaticInviteSession':True,'poolReleaseReacquire':True,'blueFocusAndOriginalRGBA':True,'blinkSpeed':0.5,'renderingAndCFramePrimitives':'modelled','liveClient':False}
v.execute('LibStub=setmetatable({},{__call=function(_,name,...)if name=="AceGUI-3.0" then return REAL_GUI end;return TEST_NATIVE_LIB(name,...)end})')
v.execute(Path('E:/world of warcraft 3.3.5a hd/Interface/AddOns/ElvUI_OptionsUI/Libraries/Ace3/AceGUI-3.0/widgets/AceGUIWidget-MultiLineEditBox.lua').read_text(encoding='utf-8-sig'))
for name in ['Time.lua','Text.lua','Permissions.lua','Events.lua','Native/Api335.lua','UI/DatePicker.lua','UI/EventEditor.lua','UI/Calendar.lua','UI/EventViews.lua','UI/Publication.lua']:
 v.execute((source/name).read_text(encoding='utf-8-sig'))
v.execute('''
R=MortoizesRaidHelper;R.db={serial=0,clientID="native-editor",localEventDrafts={},journal={},authority={}};R.data={events={},policy={revision=1}};R.scope="native-scope";R.name="NativeMain";R.profile={language="huHU",scale=1,inviteMinutes=15,deadlineMinutes=60,repeatCount=1}
R.CanOrganize=function()return true end;R.CanAnnounce=function()return true end;R.NativeReady=function()return true end;R.ServerDate=function()return {year=2026,month=12,day=1,hour=12,minute=0}end
UIParent:SetSize(1920,1080);local methods=getmetatable(UIParent).__index;methods.SetScrollChild=function(self,child)self.scrollChild=child;child:ClearAllPoints();child:SetPoint("TOPLEFT",self,"TOPLEFT",0,0)end
ElvUI[1].CreateMover=function(_,frame,name)local mover=CreateFrame("Frame",name,UIParent);mover:SetSize(frame:GetWidth()*.77,frame:GetHeight()*.77);mover:SetPoint("CENTER",UIParent,"CENTER",0,0);frame.mover=mover;frame:ClearAllPoints();frame:SetPoint("CENTER",mover,"CENTER",0,0)end
R:OpenEventEditor();local f=R.windows.Event;local w=f.instance.mrhWidget
assert(w and w.text:GetText()=="ICC" and w.button_cover:IsVisible())
-- Resolve the native cover's rectangle against all interactive MRH editor
-- descendants. C rectangles/clipping remain a recorder; scripts are original.
local function ownedHit(root,target)
 local x,y,width,height=InputRect(target);if not x then local node=target;while node and node~=UIParent do print("RECT",node.kind,node:GetName(),node:GetWidth(),node:GetHeight());for _,point in pairs(node.points or {})do print("POINT",point[1],point[2]and point[2]:GetName(),point[3],point[4],point[5])end;node=node:GetParent()end end;assert(x and width>0 and height>0,"selector has no nonempty hit rectangle: "..tostring(x)..","..tostring(width)..","..tostring(height));x=x+width*.5;y=y+height*.5
 local best,rank,level,order;local strata={BACKGROUND=0,LOW=1,MEDIUM=2,HIGH=3,DIALOG=4,FULLSCREEN=5,FULLSCREEN_DIALOG=6,TOOLTIP=7}
 for i,frame in ipairs(Frames)do local parent=frame;while parent and parent~=root do parent=parent:GetParent()end
  if parent==root and frame:IsVisible() and (frame.mouseEnabled==true or frame.mouseEnabled~=false and (string.lower(frame.kind or "")=="button" or string.lower(frame.kind or "")=="editbox"))then
   local left,bottom,ww,hh=InputRect(frame)
   if left and x>=left and x<=left+ww and y>=bottom and y<=bottom+hh then local r,l=strata[frame:GetFrameStrata()],frame:GetFrameLevel();if not best or r>rank or r==rank and (l>level or l==level and i>order)then best,rank,level,order=frame,r,l,i end end
  end
 end;return best
end
assert(ownedHit(f,w.button_cover)==w.button_cover,"native selector cover is occluded")
local check=f.waitlist.mrhWidget
assert(check and check:GetValue()==true and check.check:IsShown(),"default waitlist has no visible check")
local hit=ownedHit(f,f.waitlist);assert(hit==f.waitlist,"waitlist hit rectangle is occluded: "..tostring(hit and hit.kind).." / "..tostring(hit and hit:GetName()).." / "..tostring(hit and hit:GetFrameLevel()).." expected "..f.waitlist:GetFrameLevel())
f.waitlist:GetScript("OnMouseDown")(f.waitlist);f.waitlist:GetScript("OnMouseUp")(f.waitlist)
assert(not f.working.waitlist and not check.check:IsShown())
f.waitlist:GetScript("OnMouseUp")(f.waitlist);assert(f.working.waitlist and check.check:IsShown())
local description=f.fields.description;local multi=description.mrhWidget
assert(multi and multi.disablebutton and multi.frame:GetHeight()>=140 and multi.scrollFrame.scrollChild==description)
description:SetText("First line\\nSecond line\\nÁrvíztűrő");description:GetScript("OnTextChanged")(description,true)
assert(f.working.description==description:GetText() and f.raw.description==description:GetText())
description:SetFocus();local red,green,blue=multi.scrollBG:GetBackdropBorderColor();assert(red==R.blue[1] and blue==R.blue[3]);description:ClearFocus()
local down=w.button_cover:GetScript("OnMouseDown");if down then down(w.button_cover,"LeftButton")end
w.button_cover:GetScript("OnClick")(w.button_cover,"LeftButton");assert(w.open and w.pullout.frame:IsShown())
local capacity=f.capacity.mrhWidget;capacity.button_cover:GetScript("OnClick")(capacity.button_cover,"LeftButton")
local selected;for _,item in ipairs(capacity.pullout.items)do if item.userdata.value==10 then selected=item;break end end
assert(selected);selected.frame:GetScript("OnClick")(selected.frame,"LeftButton");assert(f.working.capacity==10 and capacity.text:GetText()=="10")
f.fields.start:GetScript("OnClick")();local picker=R.windows.DatePicker;assert(picker:IsShown() and f.mrhDateBlocker:IsShown())
local old=R:Civil(R:ParseDate(f.raw.start));picker.selected=R:AddMinutes(picker.selected,1440);R:ApplyDatePicker();assert(R:Civil(R:ParseDate(f.raw.start))==old+1440 and not picker:IsShown() and not f.mrhDateBlocker:IsShown())
f.dirty=nil;f:Hide();R.Admin=function()return false end;R:OpenCalendar();local main=R.windows.Calendar
local left,bottom,width,height=InputRect(main.handle)
for _,button in ipairs(main.headerButtons)do local x,y=InputRect(button);assert(x>left+width,"drag handle overlaps a header button");assert(ownedHit(main,button)==button,"header button does not receive pointer")end
main.drafts:GetScript("OnClick")();assert(R.windows.Drafts:IsShown());R.windows.Drafts:Hide();assert(not main.blocker:IsShown())
main.new:GetScript("OnClick")();assert(f:IsShown() and main.blocker:IsShown());assert(ownedHit(f,f.drafts)==f.drafts);f.drafts:GetScript("OnClick")();assert(R.windows.Drafts:IsShown() and not f:IsShown())
R:Guard("Native failure","Hiba: NATIVE_NOT_READY\\nThe native Calendar rejected the settings.",{{text="Back",run=function()end}});local decision=R.windows.Decision
assert(decision.message:IsVisible() and decision.message:GetHeight()>=100 and decision.message:GetParent():GetFrameLevel()>decision:GetFrameLevel());assert(ownedHit(decision,decision.actions[1])==decision.actions[1]);assert(ownedHit(decision,decision.close)==decision.close)
MRHOwnedHit=ownedHit
''')
for name in ['Permissions.lua','Identity.lua','Signups.lua','Notifications.lua','UI/SignupEditor.lua']:
 v.execute((source/name).read_text(encoding='utf-8-sig'))
v.execute('''
for _,window in pairs(R.windows)do window.dirty=nil;window:Hide()end
R.data.identities={};R.data.signups={};R.data.tombstones={};R.outbox={};R.realm="Lordaeron";R.profile.defaultResponse="yes"
R.Member=function()return {name="NativeMain",class="PALADIN",level=80}end
R.OwnCharacters=function()return {{key="nativemain",name="NativeMain",class="PALADIN",source="GRM Personal",activeBuild=1,knownBuilds={[1]={spec="Retribution",role="DPS"},[2]={spec="Protection",role="TANK"}}},{key="nativealt",name="NativeAlt",class="PRIEST",source="GRM Personal",activeBuild=2,knownBuilds={[1]={spec="Discipline",role="HEAL"},[2]={spec="Shadow",role="DPS"}}}}end
local event=R:NewEvent();event.title="ICC signup";event.state="published";event.revision=1;R.data.events[event.id]=event
R:OpenSignupEditor(event);local signup=R.windows.Signup;assert(#signup.charRows==2 and #signup.working.offers==1 and signup.working.offers[1].role=="DPS")
local button=signup.charRows[2].builds[2];assert(MRHOwnedHit(signup,button)==button,"signup build is occluded")
button:GetScript("OnMouseDown")(button);button:GetScript("OnMouseUp")(button);assert(#signup.working.offers==2 and button:GetChecked())
assert(MRHOwnedHit(signup,signup.charRows[2].edit)==signup.charRows[2].edit);assert(MRHOwnedHit(signup,signup.submit)==signup.submit)
assert(MRHOwnedHit(signup,signup.refresh)==signup.refresh,"signup Refresh is occluded")
local refresh=R.RefreshCurrentCalendar;local target;R.RefreshCurrentCalendar=function(_,event)target=event end;signup.refresh:GetScript("OnClick")();assert(target==event);R.RefreshCurrentCalendar=refresh
signup.charRows[2].edit:GetScript("OnClick")();local build=R.windows.SignupBuild;assert(build:IsShown() and signup.specBlocker:IsShown());assert(MRHOwnedHit(build,build.specChoice.mrhWidget.button_cover)==build.specChoice.mrhWidget.button_cover)
build:Hide();assert(not signup.specBlocker:IsShown());local note=signup.note;note:SetFocus();assert(note.blink==.5);local red,green,blue=note.mrhWidget.scrollBG:GetBackdropBorderColor();assert(red==R.blue[1] and blue==R.blue[3]);note:ClearFocus()
''')
# Original native widgets on the new recovery/diagnostics surfaces; C APIs are
# deliberately not simulated as persistence proof in this UI-only environment.
for name in ['Native/Recovery.lua','UI/Recovery.lua']:
 v.execute((source/name).read_text(encoding='utf-8-sig'))
v.execute('''for _,window in pairs(R.windows)do window.dirty=nil;window:Hide()end
R.db.nativeQuarantine={};R.db.nativeHidden={};R.db.nativeOperations={};R.db.nativeBindings={};R.db.nativeTrace={{at=1000,action="fixture",phase="checking",pending=false,generation=1}};R.db.journal={}
local id,event=next(R.data.events);R.db.nativeQuarantine[R.scope..":"..id]={scope=R.scope,eventID=id,reason="NATIVE_MISSING_UNCONFIRMED"}
local checked;R.NativeVerify=function(_,e,callback)checked=e;callback(true)end
R:OpenCalendarRecovery();local recovery=R.windows.Recovery
assert(recovery.id==id and MRHOwnedHit(recovery,recovery.check)==recovery.check)
recovery.check:GetScript("OnClick")();assert(checked==event)
R.db.nativeQuarantine[R.scope..":"..id]={scope=R.scope,eventID=id,reason="NATIVE_MISSING_UNCONFIRMED"};recovery.id=id;R.CanOrganize=function()return true end;R:RefreshCalendarRecovery(recovery)
assert(MRHOwnedHit(recovery,recovery.relink)==recovery.relink and MRHOwnedHit(recovery,recovery.clean)==recovery.clean)
local relinked,cleaned;local preview={event=event,scope=R.scope,baseRevision=event.revision}
R.PreviewOpenNativeRelink=function(_,target)assert(target==id);return R:Result(true,nil,preview)end
R.ApplyOpenNativeRelink=function(_,p,callback)relinked=p;callback(true);return R:Result(true)end
recovery.relink:GetScript("OnClick")();R.windows.Decision.actions[1]:GetScript("OnClick")();assert(relinked==preview)
R.CommitEvent=function(_,e,callback)cleaned=e;callback(true);return R:Result(true)end
recovery.clean:GetScript("OnClick")();R.windows.Decision.actions[1]:GetScript("OnClick")();assert(cleaned==event)
recovery:Hide();R:OpenNativeDiagnostics();local debug=R.windows.NativeDiagnostics
local text=debug.text;assert(text.mrhWidget and text:GetText():find("fixture",1,true));text:SetFocus();assert(text.blink==.5)
local red,green,blue=text.mrhWidget.scrollBG:GetBackdropBorderColor();assert(red==R.blue[1] and blue==R.blue[3]);text:ClearFocus()
''')
report.update(actualMRHRecoveryCheckPointerAndCallback=True,actualMRHDiagnosticsNativeMultilineAndFocus=True)
report.update(actualMRHRelinkAndLegacyCleanupPointerAndCallback=True)
v.execute('''
for _,window in pairs(R.windows)do window.dirty=nil;window:Hide()end
R.MRCBridge=function()return {}end;R.CanPublish=function()return true end;R.CanOrganize=function()return true end;R.db.organizerPrivate={};R.db.nativeHidden={};R.db.localEventDrafts={};R.data.public={};R.data.tombstones={};R.profile.view="month";R.profile.rowHeight=26
local _,event=next(R.data.events);event.signupState="open";R.selectedID=event.id;R.calendarDate=event.start;R.calendarTab="organize";R:OpenCalendar();local main=R.windows.Calendar
for i,button in ipairs(main.actions)do assert(button:IsVisible() and button:GetFrameLevel()>button:GetParent():GetFrameLevel());assert(MRHOwnedHit(main,button)==button,"organizing button occluded: "..i)end
local called;R.OpenPremade=function(_,target)called=target;return R:Result(true)end;main.actions[1]:GetScript("OnClick")();assert(called==event)
R.calendarTab="signups";R:RefreshCalendar();assert(not main.body.organizeScroll:IsShown() and main.actions[1]:GetParent()==main.body)
''')
report.update(actualMRHOrganizingAllTenPointerHitsAndMRCAction=True)
v.execute('''
R.data.identities.nativemain={playerKey="nativemain",mainName="NativeMain",characters={nativemain=true},revision=1}
local _,event=next(R.data.events);R.data.signups[event.id]={nativemain={eventID=event.id,playerKey="nativemain",mainName="NativeMain",revision=1,response="yes",note="Guild-visible",offers={{id="nativemain:1",characterKey="nativemain",characterName="NativeMain",class="PALADIN",build=1,spec="Retribution",role="DPS"}}}}
R.calendarTab="mine";R:RefreshCalendar();local main=R.windows.Calendar;local edit=main.actions[1]
assert(MRHOwnedHit(main,edit)==edit,"member summary Edit is occluded");edit:GetScript("OnClick")();assert(R.windows.Signup:IsShown());R.windows.Signup.dirty=nil;R.windows.Signup:Hide()
R.data.public[event.id]=R:CompPreviewData(25);R.data.public[event.id].eventID=event.id;R.data.public[event.id].publishedBy="NativeMain";R.calendarTab="public";R:RefreshCalendar()
local demo=main.body.compView.summary.preview;assert(MRHOwnedHit(main,demo)==demo,"public comp sample action is occluded");demo:GetScript("OnClick")();local preview=R.windows.CompPreview
for _,button in ipairs(preview.choices)do assert(MRHOwnedHit(preview,button)==button,"sample size is occluded");button:GetScript("OnClick")();assert(preview.preview.capacity==button.capacity)end
assert(preview.body.compView.classes:IsVisible());assert(MRHOwnedHit(preview,preview.close)==preview.close);preview.close:GetScript("OnClick")();assert(not preview:IsShown() and not main.blocker:IsShown())
R.calendarTab="mine";R:RefreshCalendar();assert(not main.body.compHeader:IsVisible() and main.body.memberView.scroll:IsVisible())
''')
report.update(actualMRHMemberSummaryEditAndDemoPointerHits=True,actualMRHCompAllCapacityButtonsAndClose=True,actualMRHPublicHeaderHiddenAcrossTabs=True)
report.update(actualMRHSignupBuildMouseAndCheckTexture=True,actualMRHSignupManualSpecPopupPointer=True,actualMRHSignupSubmitPointer=True,actualMRHSignupNoteFocus=True)
report.update(actualMRHRefreshHeaderPointerAndSignupCallback=True)
report.update(actualMRHAceGUIDropdownCoverHit=True,actualMRHAceGUIPulloutAndItemCallback=True,actualMRHDatePickerApply=True,actualMRHWaitlistMouseAndCheckTexture=True,actualMRHMultilineTextAndFocus=True)
report.update(actualMRHHeaderPointerHitsAndDisjointDrag=True,actualMRHDraftsFromMainAndEditor=True)
report.update(actualMRHErrorBodyAndClosePointer=True)
report.update(version=v.eval('MortoizesRaidHelper.version'),nativeSectionDecorator=True,nativeSectionSharedLeaseRestoration=True)
report.update(sourceHashes=source_hashes)
out=ROOT/os.environ.get('MRH_REPORT_DIR','Development/Implementation')/'NATIVE_UI.json';out.parent.mkdir(parents=True,exist_ok=True);out.write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8');print(json.dumps({k:v for k,v in report.items() if k!="sourceHashes"},indent=2))
