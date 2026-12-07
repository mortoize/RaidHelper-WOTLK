from pathlib import Path
import hashlib,json,os,unittest
from lupa.lua51 import LuaRuntime
ROOT=Path(__file__).resolve().parents[1]
SOURCE=Path(os.environ.get('MRH_SOURCE',ROOT/'Source/Mortoizes_RaidHelper'))
class Client:
 def __init__(self,name='Leader'):
  self.vm=LuaRuntime(unpack_returned_tuples=True)
  self.vm.globals().player=name
  self.vm.execute((ROOT/'Development/fixtures/client.lua').read_text(encoding='utf-8'))
  self.vm.execute((ROOT/'Development/fixtures/native_calendar.lua').read_text(encoding='utf-8'))
  for line in (SOURCE/'Mortoizes_RaidHelper.toc').read_text(encoding='utf-8-sig').splitlines():
   if line and not line.startswith('#'):
    self.vm.execute((SOURCE/line.replace('\\','/')).read_text(encoding='utf-8-sig'))
  self.vm.execute('''MortoizesRaidHelper.DocumentationLocale:SetSelection("huHU");MortoizesRaidHelper:Init({},{});MortoizesRaidHelper:NativeReady();local R=MortoizesRaidHelper;R.data.policy.rankFingerprint=R.rankFingerprint;R.data.policy.roles={};for _,key in ipairs({"announce","organize","publish"})do R.data.policy.roles[key]={ranks={["0"]="Officer"},characters={},above=false}end''')
 def run(self,code):
  # A run is a simulated user action. advance() delivers timer callbacks with
  # no hardware context; legacy domain cases explicitly auto-click native prompts.
  self.vm.globals().hardwareInput=True;self.vm.execute('MortoizesRaidHelper.userActionDepth=1')
  try:return self.vm.execute(code)
  finally:self.vm.globals().hardwareInput=False;self.vm.execute('MortoizesRaidHelper.userActionDepth=0')
class RuntimeTests(unittest.TestCase):
 def setUp(self):self.c=Client()
 def test_calendar_refresh_waits_for_completed_construction(self):
  self.c.run('''local R=MortoizesRaidHelper;local f=R:Window("Calendar","Mortoize's Raid Helper",1040,680,"MRH_CalendarMover");f:Show();assert(not f.empty and not f.calendarReady);R:RefreshCalendar()''')
 def test_blank_button_font_and_calendar_first_open(self):
  self.c.run('''local R=MortoizesRaidHelper;local raw=CreateFrame("Button",nil,UIParent);raw:SetNormalFontObject("GameFontHighlight");raw:SetText("");assert(raw:GetFontString()==nil);local button=R:Button(UIParent,"",0,0,100,function()end);assert(button:GetFontString() and R.fonts[button:GetFontString()]);button:SetText("Later label");R:OpenCalendar();local f=R.windows.Calendar;assert(f.empty and #f.eventRows==12 and #f.days==42);for _,b in ipairs(f.eventRows)do assert(b:GetFontString())end;for i=1,3 do R:OpenCalendar();R:RefreshCalendar()end''')
 def test_sha256_vectors(self):
  for s in ['', 'abc','A'*1000,'árvíztűrő tükörfúrógép']:
   self.assertEqual(self.c.vm.eval('function(s)return MortoizesRaidHelper:SHA256(s)end')(s),hashlib.sha256(s.encode()).hexdigest())
 def test_codec_canonical_and_hostile(self):
  self.c.run('local R=MortoizesRaidHelper;local a={b=true,a={1,2,"árvíz"},z=false};assert(R:Digest(a)==R:Digest(R:Decode(R:Encode(a))));assert(not R:Decode("m2:s1:ai1:s1:ai2:e"));assert(not R:Decode("i01:"));assert(not R:Decode("s999999:tiny"));assert(not R:Encode({f=function()end}));local t={};t.x=t;assert(not R:Encode(t));assert(not R:Decode("loadstring"))')
 def test_civil_time(self):
  self.c.run('local R=MortoizesRaidHelper;local t={year=2028,month=2,day=28,hour=23,minute=30};assert(R:DateText(R:AddMinutes(t,60)):sub(1,16)=="2028-02-29 00:30");assert(R:DateText(R:AddMinutes(t,10080)):sub(1,10)=="2028-03-06");assert(not R:ParseDate("2026-02-29 20:00"));assert(R:Weekday({year=2026,month=11,day=30,hour=0,minute=0})==1)')
 def test_future_schema_preserved(self):
  self.c.run('local d={schemaVersion=3,secret="preserved"};local ok=MortoizesRaidHelper:Init(d,{});assert(not ok and d.secret=="preserved" and d.guilds==nil)')
 def test_native_create_ack_and_recurrence(self):
  self.c.run('local R=MortoizesRaidHelper;e=R:NewEvent();e.title="ICC 25";local result=R:RepeatEvents(e,4,function(v)series=v end);assert(result.ok);advance(15);assert(series and #series.completed==4);assert(#native.events==4);assert(native.writes==4);assert(R.data.events[e.id].revision==1);assert(R.db.authority[e.id].verified)')
 def test_native_limits_no_mutation(self):
  self.c.run('local R=MortoizesRaidHelper;e=R:NewEvent();e.title=string.rep("a",32);R:CommitEvent(e,function(ok,code)result={ok,code}end);advance(2);assert(result and result[1]==false and result[2]=="NATIVE_TITLE_LIMIT_31");assert(native.writes==0 and #native.events==0)')
 def test_native_timeout_no_blind_create(self):
  self.c.run('local R=MortoizesRaidHelper;e=R:NewEvent();e.title="ICC";native.notifications=false;R:CommitEvent(e,function(ok,code)result={ok,code}end);advance(15);assert(result[1]==false);assert(native.writes==1);assert(R.db.journal[e.id].uncertain);R:CommitEvent(e);advance(20);assert(native.writes==1);assert(not R.data.events[e.id])')
 def test_native_duplicate_marker(self):
  self.c.run('local R=MortoizesRaidHelper;e=R:NewEvent();e.title="ICC";R:CommitEvent(e);advance(4);native.events[2]=R:Copy(native.events[1]);R:NativeVerify(R.data.events[e.id],function(ok,code)result={ok,code}end);advance(4);assert(result[1]==false and result[2]=="MARKER_CONFLICT")')
 def test_permissions_current_character_and_officer_flag(self):
  self.c.run('local R=MortoizesRaidHelper;assert(R:Admin("Leader"));isAdmin=false;assert(not R:Admin());assert(not R:Admin("Member"));assert(rankSelected==1);R.data.policy={revision=1,ranks={["1"]="Raider"},characters={},rankFingerprint=R.rankFingerprint};assert(R:CanOrganize(nil,"Member"));R.ranks["1"].name="New rank";R.rankFingerprint=R:Digest(R.ranks);assert(not R:CanOrganize(nil,"Member"))')
 def prepare_signup(self):
  self.c.run('R=MortoizesRaidHelper;e=R:NewEvent();e.title="ICC";R:CommitEvent(e);advance(4);e=R.data.events[e.id];R.data.identities.member={playerKey="member",mainName="Member",characters={member=true,alt=true},revision=1};req={eventID=e.id,scope=R.scope,epoch=e.epoch,playerKey="member",baseRevision=0,operationID="test1",response="yes",note="Visible note",offers={{id="alt:1",characterKey="alt",characterName="Alt",class="PALADIN",build=1,spec="Holy",role="HEAL"}}}')
 def test_signup_dedupe_conflict_and_ownership(self):
  self.prepare_signup();self.c.run('local d=R:Digest(req);assert(R:AcceptOwn("Member",req,d).ok);assert(R:AcceptOwn("Member",req,d).ok);assert(R.data.signups[e.id].member.revision==1);req.note="Changed";assert(not R:AcceptOwn("Member",req,R:Digest(req)).ok);req.operationID="test2";assert(R:AcceptOwn("Member",req,R:Digest(req)).errorCode=="CONFLICT");req.baseRevision=1;req.offers[1].characterKey="other";req.offers[1].characterName="Other";assert(R:AcceptOwn("Member",req,R:Digest(req)).errorCode=="IDENTITY")')
 def test_late_approval_and_withdrawal(self):
  self.prepare_signup();self.c.run('assert(R:AcceptOwn("Member",req,R:Digest(req)).ok);e.deadline=R:AddMinutes(R:ServerDate(),-60);req.baseRevision=1;req.operationID="late";req.offers[2]={id="member:1",characterKey="member",characterName="Member",class="PALADIN",build=1,spec="Protection",role="TANK"};assert(R:AcceptOwn("Member",req,R:Digest(req)).errorCode=="LATE");assert(#R.data.signups[e.id].member.offers==1);assert(R:ApprovePending(e,"member:late").ok);req.operationID="withdraw";req.baseRevision=2;req.response="no";req.offers={};assert(R:AcceptOwn("Member",req,R:Digest(req)).ok);assert(R.data.signups[e.id].member.response=="no")')
 def test_privacy_and_no_invite_from_packets(self):
  self.prepare_signup();self.c.run('local evil={eventID=e.id,epoch=e.epoch,draft={privateNote="SECRET"}};assert(not R:HandleMessage("DRAFT_COMMIT",evil,"GUILD","Leader"));assert(not R:Send("DRAFT_PROPOSAL",evil,"GUILD"));local p=R:PublicEvent(e);e.privateNote="SECRET";e.draft={roster="SECRET"};assert(not R:Encode(R:PublicEvent(e)):find("SECRET",1,true));local s=R:PublicSignup(req);req.privateNote="SECRET";assert(not R:Encode(R:PublicSignup(req)):find("SECRET",1,true));assert(not R:HandleMessage("START_INVITES",{},"GUILD","Leader"))')
 def test_ui_contract_and_focus(self):
  self.prepare_signup();self.c.run('R:OpenCalendar();assert(R.windows.Calendar:GetWidth()==1040 and R.windows.Calendar:GetHeight()==680);assert(R.windows.Calendar.left:GetWidth()==260);R:OpenEventEditor(e);assert(R.windows.Event:GetWidth()==760);local input=R.windows.Event.fields.title;local a,b,c,d=input:GetBackdropBorderColor();input:SetFocus();assert(input.blink==.5);local x,y,z=input:GetBackdropBorderColor();assert(x==R.blue[1] and z==R.blue[3]);input:ClearFocus();local w,x,y,z=input:GetBackdropBorderColor();assert(a==w and b==x and c==y and d==z);R.windows.Event.dirty=nil;R.windows.Event:Hide();R:OpenSignupEditor(e);assert(R.windows.Signup:GetWidth()==740);assert(#R.windows.Signup.charRows==1);assert(R.windows.Signup.note.maxLetters==240);assert(R.windows.Signup.charRows[1].builds[1].mrhWidget);R:InstallOptions();local options=ElvUI[1].Options.args.mortoizesRaidHelper;assert(options.args.help.args.reading.args.language.type=="select" and options.args.help.childGroups=="tree");assert(#R.helpChapters==13)')
 def test_minimap_dispatch(self):
  self.c.run('R=MortoizesRaidHelper;R:InitLauncher();local b=R.minimapButton;assert(b:GetWidth()==32 and b.icon.texCoords[1]==0 and b.icon.texCoords[4]==1);R.RunAction=function(_,a)lastAction=a end;R:LauncherClick(b,"LeftButton");assert(lastAction=="calendar");shift=true;R:LauncherClick(b,"LeftButton");assert(lastAction=="signup");alt=true;lastAction=nil;R:LauncherClick(b,"LeftButton");assert(lastAction==nil);shift=false;alt=false;b.suppress=10;R:LauncherClick(b,"RightButton");assert(lastAction==nil)')
 def test_reminder_combat_and_dedupe(self):
  self.prepare_signup();self.c.run('e.start=R:AddMinutes(R:ServerDate(),20);e.invite=R:AddMinutes(R:ServerDate(),10);R.data.identities.leader={playerKey="leader",mainName="Leader",characters={leader=true},revision=1};R.data.signups[e.id].leader={response="yes",offers={},origin="Leader"};combat=true;R:ScheduleReminders();advance(3);assert(not next(R.db.reminders));combat=false;advance(3);assert(next(R.db.reminders));local before=R.status;advance(3);assert(R.status==before)')
 def test_transport_atomic_sender_and_limits(self):
  self.c.run('R=MortoizesRaidHelper;local handled=0;R.HandleMessage=function(_,k,d)assert(k=="TEST" and #d.text==1000);handled=handled+1;return true end;assert(R:Send("TEST",{text=string.rep("a",1000)},"GUILD"));advance(15);assert(#sent>1);for _,p in ipairs(sent)do assert(#p[1]+1+#p[2]<=240)end;for i=#sent,2,-1 do assert(R:ReceivePacket(sent[i][1],sent[i][2],"GUILD","Member"))end;assert(handled==0);R:ReceivePacket(sent[1][1],sent[1][2],"GUILD","Other");assert(handled==0);R:ReceivePacket(sent[1][1],sent[1][2],"GUILD","Member");assert(handled==1);assert(not R:ReceivePacket("MRH1",string.rep("x",241),"GUILD","Member"));combat=true;local n=#sent;R:Send("TEST",{text=string.rep("a",1000)},"GUILD");advance(4);assert(#sent==n)')
if __name__=='__main__':unittest.main(verbosity=2)
