from test_runtime import Client
from test_integration import setup,saved_plan
import unittest
class Boundaries(unittest.TestCase):
 def test_full_index_is_paged_and_disable_prevents_native_and_network_work(self):
  c=Client();setup(c);c.run('''for i=1,100 do local event=R:Copy(e);event.id="index"..i;R.data.events[event.id]=event end;local indexes=0;R.Send=function(_,kind,d,channel,target)if kind=="INDEX" then assert(#d.index<=20 and d.pages==6 and channel=="WHISPER" and target=="Member");indexes=indexes+1;if d.page<d.pages then R:Later("nextIndexPage",.1,function()R:HandleMessage("INDEX_NEXT",{snapshot=d.snapshot,page=d.page+1},"WHISPER","Member")end)end end;return true end;assert(R:HandleMessage("HELLO",{version=R.version,policyRevision=R.data.policy.revision},"GUILD","Member"));advance(12);assert(indexes==6);R.profile.enabled=false;local writes=native.writes;R:NativeWrite("cancel",e,function(ok,code)assert(not ok and code=="DISABLED")end);advance(5);assert(native.writes==writes);assert(not R:ReceivePacket("MRH1","invalid","GUILD","Member"))''')
 def test_waitlist_disabled_counts_players_and_never_blocks_withdrawal(self):
  c=Client();setup(c);c.run('''e.waitlist=false;e.capacity=10;R.data.signups[e.id].member=nil;for i=1,10 do R.data.signups[e.id]["p"..i]={response="yes"}end;request.operationID="full";assert(R:AcceptOwn("Member",request,R:Digest(request)).errorCode=="WAITLIST_DISABLED");request.operationID="no";request.response="no";assert(R:AcceptOwn("Member",request,R:Digest(request)).ok)''')
 def test_archived_event_readonly_and_native_hidden_child_is_not_busy(self):
  c=Client();setup(c);c.run('''CalendarFrame=CreateFrame("Frame",nil,UIParent);CalendarFrame:Hide();CalendarCreateEventFrame=CreateFrame("Frame",nil,CalendarFrame);CalendarCreateEventFrame:Show();assert(not R:NativeUIBusy());CalendarFrame:Show();assert(R:NativeUIBusy());CalendarFrame:Hide();assert(not R:ArchiveEvent(e).ok);CalendarGetDate=function()return 4,12,2,2026 end;assert(R:ArchiveEvent(e).ok);advance(4);e=R.data.events[e.id];assert(e.state=="archived");assert(not R:CommitEvent(e).ok);assert(R.data.signups[e.id].member and native.writes==1)''')
 def test_utf8_literal_user_text_minimum_level_and_reconfirmation(self):
  c=Client();setup(c);c.run('''assert(R:ValidText("árvíztűrő",30));assert(not R:ValidText(string.char(255),30));assert(R:Literal("|cffff0000red")=="||cffff0000red");assert(R:Literal(R:Literal("|Htest"))==R:Literal("|Htest"));R.roster.alt.level=70;request.operationID="low";request.baseRevision=1;assert(R:AcceptOwn("Member",request,R:Digest(request)).errorCode=="MINIMUM_LEVEL");R.roster.alt.level=80;local old=e.revision;local changed=R:Copy(e);changed.start=R:AddMinutes(e.start,60);assert(R:CommitEvent(changed).ok);advance(4);e=R.data.events[e.id];assert(e.requireReconfirmRevision>old);request.operationID="old-time";request.baseRevision=1;request.eventRevision=old;assert(R:AcceptOwn("Member",request,R:Digest(request)).errorCode=="CONFLICT");request.eventRevision=e.revision;assert(R:AcceptOwn("Member",request,R:Digest(request)).ok);assert(R.data.signups[e.id].member.eventRevision==e.revision)''')
 def test_policy_admin_has_no_implicit_operation_rights_and_explicit_delegation(self):
  c=Client();c.run('''R=MortoizesRaidHelper;R.data.policy={revision=0,ranks={},characters={},roles={},rankFingerprint=R.rankFingerprint};assert(R:Admin() and not R:CanAnnounce() and not R:CanOrganize());local e=R:NewEvent();e.title="ICC";assert(not R:CommitEvent(e).ok);local roles={announce={ranks={["0"]=true},characters={},above=false},organize={ranks={["1"]=true},characters={},above=false},publish={ranks={["0"]=true},characters={},above=false}};assert(R:SetPolicy({}, {},0,roles).ok);assert(R:CanAnnounce() and R:CanOrganize(e) and R:CanPublish(e));assert(not R:CanOrganize(e,"Member"));e.organizers[#e.organizers+1]="Member";e.publishers[#e.publishers+1]="Member";assert(R:CanOrganize(e,"Member") and not R:CanPublish(e,"Member"));roles.publish.characters.member=true;roles.organize.above=true;assert(R:SetPolicy({}, {},1,roles).ok);assert(R:CanPublish(e,"Member"));R.ranks["0"].name="Renamed";R.rankFingerprint=R:Digest(R.ranks);assert(not R:CanAnnounce() and not R:CanOrganize(e) and R:Admin())''')
 def test_optional_native_score_cache_readonly_and_inactive_build_unknown(self):
  c=Client();c.run('''R=MortoizesRaidHelper;ElvUI[1].InspectData={GetCharacter=function()return {guid="p1",class="PALADIN",activeGroup=1,specIndex=1,stamp=100}end,GetScores=function()return {gearScore={value=6000,stamp=99},gearLensScore={value=6100,version=5,stamp=100}}end,Request=function()error("NO INSPECT")end};local o=R:Observation("leader",1,"Leader");assert(o.gs==6000 and o.gls==6100 and o.gsObservedAt==99 and o.observedSpec=="Holy");assert(not R:Observation("leader",2,"Leader"))''')
 def test_reopened_signup_reuses_all_character_dropdowns(self):
  c=Client();setup(c);c.run('''R:OpenSignupEditor(e);local count=R.dropdownSerial;local w=R.windows.Signup;for i=1,20 do w.dirty=nil;w:Hide();R:OpenSignupEditor(e)end;assert(R.dropdownSerial==count);local edit=w.note;edit:SetFocus();edit:GetScript("OnTabPressed")(edit);assert(edit:HasFocus() and not w.arrival:IsShown())''')
 def test_offline_policy_snapshot_lineage_and_conflicting_branch(self):
  a,b=Client(),Client('Member');a.run('R=MortoizesRaidHelper;assert(R:SetPolicy({["1"]=true},{},0).ok);assert(R:SetPolicy({["1"]=true},{other=true},1).ok);policy=R:Encode(R.data.policy)')
  b.vm.globals().policy=a.vm.globals().policy
  b.run('''R=MortoizesRaidHelper;isAdmin=false;local p=R:Decode(policy);assert(R:HandleMessage("POLICY_SNAPSHOT",{baseRevision=0,policy=p},"WHISPER","Leader"));assert(R.data.policy.revision==2);assert(R:CanOrganize(nil,"Other"));p.characters={};assert(not R:HandleMessage("POLICY_SNAPSHOT",{baseRevision=2,policy=p},"WHISPER","Member"));assert(not R:HandleMessage("POLICY_SNAPSHOT",{baseRevision=2,policy=p},"WHISPER","Leader"));assert(R.policyConflict and not R:CanOrganize(nil,"Other"))''')
 def test_alt_native_responses_reconcile_without_lww_or_own_revision_change(self):
  c=Client();setup(c);c.run('''R.data.identities.alt=R:Copy(R.data.identities.member);assert(R:RecordNativeResponse(e,"Member",{epoch=e.epoch,playerKey="member",status=7,reportRevision=1}));assert(R:RecordNativeResponse(e,"Alt",{epoch=e.epoch,playerKey="member",status=8,reportRevision=2}));local s=R.data.signups[e.id].member;assert(s.nativeConflict and s.revision==1 and s.nativeRevision==2);assert(R:RecordNativeResponse(e,"Alt",{epoch=e.epoch,playerKey="member",status=7,reportRevision=3}));assert(not R.data.signups[e.id].member.nativeConflict);assert(not R:RecordNativeResponse(e,"Alt",{epoch=e.epoch,playerKey="member",status=8,reportRevision=2}))''')
 def test_large_message_requested_pages_under_real_budget(self):
  a,b=Client(),Client('Member')
  for c in [a,b]:c.run('R=MortoizesRaidHelper;R.pagingInstalled=nil;R.HandleMessage=function(_,kind,d)if kind=="PAGE" then received=d.text;return true end;return false end;R:InstallPagingReceiver()')
  a.run('assert(R:Send("PAGE",{text=string.rep("q",40000)},"GUILD"))')
  cursors={a:0,b:0}
  for tick in range(700):
   for source,target in [(a,b),(b,a)]:
    source.run('advance(1)');packets=source.vm.globals().sent
    while cursors[source]<len(packets):
     cursors[source]+=1;p=packets[cursors[source]]
     target.vm.globals().MortoizesRaidHelper.ReceivePacket(target.vm.globals().MortoizesRaidHelper,p[1],p[2],p[3],p[4])
   if b.vm.eval('received~=nil'):break
  self.assertEqual(b.vm.eval('#received'),40000)
  self.assertGreater(tick,120) # a single 120 s assembly would fail at the required byte rate.
  for c in [a,b]:c.run('for _,p in ipairs(sent)do assert(#p[1]+1+#p[2]<=240)end')
 def test_200_players_20_offers_bounded_ui_cache_and_generation(self):
  c=Client();setup(c)
  c.run('''
   local list={};R.data.signups[e.id]={}
   for p=1,200 do local key="p"..p;local s={eventID=e.id,playerKey=key,mainName=key,revision=1,epoch=1,response="yes",note="guild",offers={}}
    for n=1,20 do local char=key.."c"..math.ceil(n/2);s.offers[n]={id=char..":"..(n%2+1),characterKey=char,characterName=char,class="PALADIN",build=n%2+1,spec="Holy",role="HEAL"} end
    R.data.signups[e.id][key]=s;list[#list+1]=s
   end
   assert(R:SignupGeneration(list));local rows,counts=R:SignupRows(e);assert(counts.players==200 and counts.offers==4000 and counts.characters==2000)
   R:OpenCalendar();assert(#R.windows.Calendar.body.rows<=12);R:PruneCache();assert(R.data.events[e.id] and not R.cacheFull)
   assert(R:HandleMessage("GET",{eventID=e.id,projection="signups"},"WHISPER","Member"));assert(R.signupSnapshots and next(R.signupSnapshots))
  ''')
 def test_small_viewport_and_profile_preserve_editing(self):
  c=Client();setup(c)
  c.run('''UIParent:SetSize(800,600);R:OpenCalendar();assert(R.windows.Calendar:GetWidth()==768);assert(R.windows.Calendar.left:GetWidth()==744);R:OpenEventEditor(e);local input=R.windows.Event.fields.title;input:SetText("Unsaved title");input:SetFocus();assert(R.DocumentationLocale:SetSelection("enUS"));R:ProfileChanged();assert(input:GetText()=="Unsaved title" and input:HasFocus());assert(R.windows.Event.title:GetText()=="Announce / edit raid");R:RequestClose(R.windows.Event);assert(R.windows.Decision:IsShown() and R.windows.Event:IsShown());R.windows.Event.dirty=nil;R.windows.Event:Hide();R:OpenSignupEditor(e);assert(R.windows.Signup.formScroll:GetHeight()<=R.windows.Signup:GetHeight()-116)''')
 def test_decline_no_offer_and_late_new_offer_withdrawal(self):
  c=Client();setup(c)
  c.run('''e.deadline=R:AddMinutes(R:ServerDate(),-1);request.baseRevision=1;request.operationID="late-replace";request.offers[1]={id="member:1",characterKey="member",characterName="Member",class="PALADIN",build=1,spec="Protection",role="TANK"};local d=R:Digest(request);assert(R:AcceptOwn("Member",request,d).errorCode=="LATE");assert(#R.data.signups[e.id].member.offers==0);assert(R:AcceptOwn("Member",request,d).errorCode=="LATE");assert(R:ApprovePending(e,"member:late-replace").ok);assert(#R.data.signups[e.id].member.offers==1)''')
 def test_native_link_does_not_create_and_detects_switched_event(self):
  c=Client();c.run('''R=MortoizesRaidHelper;native.events={{title="Existing",description="Human description",creator="Leader",start={year=2026,month=12,day=1,hour=20,minute=0},status=0,locked=false}};native.current=native.events[1];local info=R:NativeInfo();e=R:NewEvent();e.title=info.title;e.start=R:Copy(info.start);e.description=info.description;e.nativeLinkFingerprint=R:Digest(info);R:CommitEvent(e,function(ok,why)result={ok,why}end);advance(4);assert(result[1] and #native.events==1);assert(not R:ReadMarker(native.events[1].description) and R.data.events[e.id].nativeRecord and native.events[1].description=="Human description")''')
 def test_cancel_tombstone_and_epoch_transfer(self):
  c=Client();setup(c);c.run('''assert(R:TransferCoordinator(e,"Leader").ok);advance(4);local changed=R.data.events[e.id];assert(changed.epoch==2);assert(not R:HandleMessage("SIGNUP_COMMIT",{eventID=e.id,epoch=1},"GUILD","Leader"));assert(R:CancelEvent(changed).ok);advance(4);assert(R.data.events[e.id].state=="cancelled" and R.data.tombstones[e.id]);assert(not R:CommitEvent(R.data.events[e.id]).ok)''')
 def test_no_mrc_grm_and_corrupt_db(self):
  c=Client();c.run('''R=MortoizesRaidHelper;assert(#R:OwnCharacters()==1);assert(not R:MRCBridge());local db={schemaVersion=1,guilds="BROKEN",sentinel=true};assert(not R:Init(db,{}));assert(db.guilds=="BROKEN" and db.sentinel)''')
if __name__=='__main__':unittest.main(verbosity=2)
