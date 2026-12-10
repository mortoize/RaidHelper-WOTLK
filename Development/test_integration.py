"""Actual MRH + actual MRC Premade + isolated guild clients. Native APIs are recorders."""
from pathlib import Path
import contextlib,io,runpy,unittest,sys,os
from test_runtime import Client,ROOT,SOURCE
MRC=Path(os.environ.get('MRC_SOURCE',ROOT.parent/'Mortoizes_RaidCooldowns/Source/Mortoizes_RaidCooldowns'))
def bridge(c):
 files=['Core.lua','Premade.lua','Invitations.lua','PremadeData.lua','PremadeStockTemplates.lua','PremadeTemplates.lua','PremadePolicy.lua','PremadeEditor.lua','CalendarBridge.lua']
 toc=(MRC/'Mortoizes_RaidCooldowns.toc').read_text('utf-8-sig').splitlines()
 for name in ['DKPLootBridge.lua','PremadeNativeRoles.lua']:
  if name in toc:files.insert(-2,name)
 for name in files:
  c.vm.execute((MRC/name).read_text(encoding='utf-8-sig'))
 c.run('''M=MortoizesRaidCooldowns;M.db={language="huHU"};M.RefreshWorkspace=function()end;M.RefreshPremadeEditor=function()end;M.OpenPremadeEditor=function()premadeOpened=true end;M.OpenInvitePanel=function()invitesPrepared=true end;M.StartPremade=function()error("NEVER START INVITES FROM MRH")end;A=MortoizesRaidCooldownsCalendarAPI;R:MRCBridge()''')
def setup(c):
 c.run('''R=MortoizesRaidHelper;e=R:NewEvent();e.title="ICC 25";assert(R:CommitEvent(e).ok);advance(4);e=R.data.events[e.id];R.data.identities.member={playerKey="member",mainName="Member",characters={member=true,alt=true},revision=1};request={eventID=e.id,scope=R.scope,epoch=1,playerKey="member",baseRevision=0,operationID="first",response="yes",note="GUILD NOTE",offers={{id="alt:1",characterKey="alt",characterName="Alt",class="PALADIN",build=1,spec="Holy",role="HEAL"}}};assert(R:AcceptOwn("Member",request,R:Digest(request)).ok)''')
def saved_plan(c):
 setup(c);bridge(c)
 c.run('''assert(R:OpenPremade(e).ok);assert(premadeOpened);assert(M:AddPremadeMain("member","alt"));local slot=M:PremadeDraft().slots[1];slot.role="HEAL";slot.plannedSpec="HOLY";slot.assist=true;assert(M:SavePremade());planID=M:PremadeDraft().id;assert(M:ManagementSettings().premades[planID].calendarRevision==1);preview=R:PublicationPreview(e,planID,1);assert(preview.ok,preview.errorCode)''')
class IntegrationTests(unittest.TestCase):
 def setUp(self):self.c=Client()
 def test_coordinator_shares_saved_common_draft_to_organizer_without_import(self):
  saved_plan(self.c);self.c.run('''e.organizers[#e.organizers+1]="Member";R.data.policy.roles.organize.characters.member=true;local wire;R.Send=function(_,kind,d,channel,target)assert(kind=="DRAFT_COMMIT" and channel=="WHISPER" and target=="Member");wire=R:Copy(d);return true end;assert(R:ShareDraft(e,planID,1,"Member").ok);assert(R.db.organizerPrivate[e.id].revision==1);R.db.organizerPrivate[e.id]=nil;R.name="Member";player="Member";local before=R:Digest(M:PremadeDraft());assert(R:HandleMessage("DRAFT_COMMIT",wire,"WHISPER","Leader"));assert(R.db.organizerPrivate[e.id].received and R:Digest(M:PremadeDraft())==before)''')
 def test_native_header_reconciliation_is_explicit_and_prevents_overwrite(self):
  setup(self.c);self.c.run('''local writes=native.writes;native.events[1].title="Changed natively";native.events[1].start.hour=21;native.events[1].description="Native description\\n"..R:Marker(e);local changed=R:Copy(e);changed.goal="MRH change";assert(R:CommitEvent(changed).ok);advance(4);assert(native.writes==writes and R.db.authority[e.id].nativeChanged);assert(R.data.events[e.id].title=="ICC 25");request.operationID="native-conflict";request.baseRevision=1;assert(R:AcceptOwn("Member",request,R:Digest(request)).errorCode=="NATIVE_EVENT_CHANGED");R:PreviewNativeReconcile(e,function(v)reconciled=v end);advance(4);assert(reconciled.ok);assert(R.data.events[e.id].title=="ICC 25");assert(R:ApplyNativeReconcile(reconciled.data).ok);advance(4);e=R.data.events[e.id];assert(e.title=="Changed natively" and e.start.hour==21 and e.invite.hour==20 and e.invite.minute==45);assert(e.requireReconfirmRevision==e.revision and native.writes==writes);assert(not R.db.authority[e.id].nativeChanged)''')
 def test_cancel_title_limit_is_explicit_and_never_silently_truncates(self):
  setup(self.c);self.c.run('''e=R:Copy(e);e.title=string.rep("a",31);assert(R:CommitEvent(e).ok);advance(4);e=R.data.events[e.id];assert(R:CancelEvent(e,function(ok,code)done={ok,code}end).ok);advance(4);assert(done and not done[1] and done[2]=="NATIVE_TITLE_LIMIT_31" and R.data.events[e.id].state=="published" and #native.events[1].title==31 and not R.db.journal[e.id])''')

 def test_publication_not_applied_requires_explicit_retry(self):
  saved_plan(self.c);self.c.run('''local nativeBefore=R:Copy(native.events[1]);native.notifications=false;assert(R:Publish(e,preview.data).ok);advance(16);native.events[1]=nativeBefore;native.current=nil;native.notifications=true;local writes=native.writes;assert(R:RecoverPublication(e.id,function(ok,code)recovery={ok,code}end).ok);advance(4);assert(recovery[1] and recovery[2]=="RETRY_AVAILABLE");assert(native.writes==writes and not R.data.public[e.id]);assert(R:RetryPublication(e.id).ok);advance(4);assert(native.writes==writes and R.data.public[e.id].publicRevision==1)''')
 def test_handover_old_coordinator_commit_new_epoch_resets_private_base(self):
  setup(self.c);self.c.run('''e.organizers[#e.organizers+1]="Member";R.data.policy.roles.organize.characters.member=true;R.db.organizerPrivate[e.id]={epoch=1,revision=5,draft={privateNote="keep"},pending={}};local old=R:Copy(e);assert(R:TransferCoordinator(e,"Member").ok);advance(4);local transferred=R:Copy(R.data.events[e.id]);assert(transferred.epoch==2);assert(R.db.organizerPrivate[e.id].revision==0 and R.db.organizerPrivate[e.id].previous.revision==5);R.data.events[e.id]=old;R.name="Member";player="Member";assert(R:HandleMessage("EVENT_COMMIT",transferred,"GUILD","Leader"));advance(4);assert(R.data.events[e.id].coordinator=="Member" and R.data.events[e.id].epoch==2);request.epoch=1;request.operationID="old-epoch";assert(R:AcceptOwn("Member",request,R:Digest(request)).errorCode=="CONFLICT")''')
 def test_private_commit_updates_common_base_without_import_and_no_unoffered_alts(self):
  saved_plan(self.c);self.c.run('''R.data.identities.member.characters.other=true;request.operationID="privacy-alt";request.baseRevision=1;assert(R:AcceptOwn("Member",request,R:Digest(request)).ok);assert(not R.data.signups[e.id].member.characters.other);e.organizers[#e.organizers+1]="Member";R.data.policy.roles.organize.characters.member=true;local exported=A.ExportSavedPlan(e.id,planID,1);player="Member";R.name="Member";isAdmin=false;local before=R:Digest(M:PremadeDraft());assert(R:HandleMessage("DRAFT_COMMIT",{eventID=e.id,epoch=e.epoch,revision=2,draft=exported.data},"WHISPER","Leader"));assert(R.db.organizerPrivate[e.id].revision==2 and R:Digest(M:PremadeDraft())==before);R.Send=function(_,kind,d,channel,target)assert(kind=="DRAFT_PROPOSAL" and d.baseRevision==2 and channel=="WHISPER" and target=="Leader");return true end;assert(R:ShareDraft(e,planID,1,"Leader").ok)''')
 def test_delegated_publisher_proposes_and_coordinator_explicitly_confirms(self):
  saved_plan(self.c);self.c.run('''e.organizers[#e.organizers+1]="Member";e.publishers[#e.publishers+1]="Member";R.data.policy.roles.organize.characters.member=true;R.data.policy.roles.publish.characters.member=true;R.data.policy.roles.publish.ranks={};assert(not R:CanPublish(e) and R:CanPublish(e,"Member"));local p=R:Copy(preview.data);p.snapshot.publishedBy="Member";p.digest=R:Digest(p.snapshot);local before=native.writes;assert(not R:HandleMessage("PUBLISH_PROPOSAL",{eventID=e.id,epoch=e.epoch,preview=p},"GUILD","Member"));assert(R:HandleMessage("PUBLISH_PROPOSAL",{eventID=e.id,epoch=e.epoch,preview=p},"WHISPER","Member"));assert(native.writes==before and not R.data.public[e.id]);R:OpenPublication(e);assert(R.windows.Publish.planID=="__proposal");local f=R.windows.Publish;f.submit:GetScript("OnClick")();advance(4);assert(native.writes==before);assert(R.data.public[e.id].publishedBy=="Member");assert(not R:RevokePublic(R.data.events[e.id]).ok)''')
 def test_existing_public_snapshot_survives_authority_and_capacity_changes(self):
  saved_plan(self.c);self.c.run('''assert(R:Publish(e,preview.data).ok);advance(4);local old=R:Copy(R.data.public[e.id]);e=R.data.events[e.id];assert(R:TransferCoordinator(e,"Leader").ok);advance(4);e=R.data.events[e.id];assert(R:ValidatePublic(e,old));local changed=R:Copy(e);changed.capacity=10;assert(R:CommitEvent(changed).ok);advance(4);e=R.data.events[e.id];assert(e.compNeedsReview and R.data.public[e.id].capacity==25);assert(R:ValidatePublic(e,old));assert(not A.ExportSavedPlan(e.id,planID,1).ok)''')
 def test_real_mrc_export_immutable_and_no_invite(self):
  saved_plan(self.c)
  self.c.run('''local out=A.ExportSavedPlan(e.id,planID,1);assert(out.ok and out.data.slots[1].spec=="Holy");out.data.slots[1].characterName="CORRUPT";assert(A.ExportSavedPlan(e.id,planID,1).data.slots[1].characterName=="Alt");assert(not M.premadeSession);local saved=M:Copy(M:ManagementSettings().premades[planID]);assert(R:Publish(e,preview.data).ok);assert(not R.data.public[e.id]);advance(4);assert(R.data.public[e.id].slots[1].characterName=="Alt");assert(R.data.public[e.id].publicRevision==1);assert(not M.premadeSession);assert(not R:Publish(e,preview.data).ok);M:PremadeDraft().slots[1].assist=false;assert(R.data.public[e.id].slots[1].assist==true);assert(not R:Encode(R.data.public[e.id]):find("GUILD NOTE",1,true));assert(A.OpenInvitePreparation({eventID=e.id,planID=planID,revision=1}).ok);assert(invitesPrepared and not M.premadeSession)''')
 def test_publish_timeout_recovery_and_revoke(self):
  saved_plan(self.c)
  self.c.run('''native.notifications=false;assert(R:Publish(e,preview.data).ok);advance(16);native.notifications=true;assert(not R.data.public[e.id]);assert(R.db.journal[e.id]);local writes=native.writes;assert(R:RecoverPublication(e.id).ok);advance(4);assert(R.db.journal[e.id].phase=="verifiedNotApplied");assert(R:RetryPublication(e.id).ok);advance(4);assert(R.data.public[e.id].publicRevision==1 and native.writes==writes);assert(not R.db.journal[e.id]);e=R.data.events[e.id];assert(R:RevokePublic(e).ok);advance(4);assert(R.data.public[e.id].revoked and R.data.public[e.id].publicRevision==2);assert(M:ManagementSettings().premades[planID])''')
 def test_withdrawn_offer_blocks_saved_export(self):
  saved_plan(self.c);self.c.run('''R.data.signups[e.id].member.response="no";assert(not A.ExportSavedPlan(e.id,planID,1).ok);assert(not R:Publish(e,preview.data).ok);assert(M:ManagementSettings().premades[planID].slots[1].characterName=="Alt")''')
 def test_events_isolated_and_local_candidate_cache_restored(self):
  saved_plan(self.c);self.c.run('''local first=M:Copy(M:PremadeDraft());local second=R:NewEvent();second.title="ICC other";R:CommitEvent(second);advance(4);second=R.data.events[second.id];assert(R:OpenPremade(second).ok);assert(M:PremadeDraft().id~=first.id);assert(#M:PremadeDraft().slots==0);M.premadeDraftDirty=false;M:NewPremadePlan();assert(not M.calendarCandidateSnapshot);assert(not M:PremadeDraft().calendar);assert(not A.ExportSavedPlan(second.id,first.id,1).ok)''')
 def test_private_transfer_explicit_and_acl(self):
  saved_plan(self.c);self.c.run('''local exported=A.ExportSavedPlan(e.id,planID,1);local transfer={eventID=e.id,epoch=e.epoch,baseRevision=0,draft=exported.data};local before=R:Digest(M:PremadeDraft());assert(not R:HandleMessage("DRAFT_PROPOSAL",transfer,"GUILD","Leader"));assert(not R:HandleMessage("DRAFT_PROPOSAL",transfer,"WHISPER","Member"));assert(R:HandleMessage("DRAFT_PROPOSAL",transfer,"WHISPER","Leader"));assert(R:Digest(M:PremadeDraft())==before);assert(R:AcceptPrivateDraft(e).ok);transfer.baseRevision=0;assert(not R:HandleMessage("DRAFT_PROPOSAL",transfer,"WHISPER","Leader"));local p=A.PreviewPrivateDraftImport({eventID=e.id,draft=exported.data});assert(p.ok);assert(R:Digest(M:PremadeDraft())==before)''')
 def test_publication_and_all_windows_geometry(self):
  saved_plan(self.c);self.c.run('''R:OpenCalendar();R.calendarTab="organize";R:RefreshCalendar();R:OpenPublication(e);assert(R.windows.Publish:GetWidth()==820 and R.windows.Publish:GetHeight()==600);assert(#R.windows.Publish.previewArea.compCards==5);for _,g in ipairs(R.windows.Publish.previewArea.compCards) do assert(#g.lines==5)end;R.windows.Publish:Hide();R:OpenPending(e);R:OpenGuest(e);R:OpenCoordination(e);R:OpenConflict({request=request,base=request,accepted=request});assert(R.windows.Conflict:GetWidth()==760);assert(#R.windows.Conflict.columns==3);R:Publish(e,preview.data);advance(4);R.calendarTab="public";R:RefreshCalendar();assert(R.windows.Calendar.body.compScroll:IsShown())''')
 def test_three_independent_clients_wire_public_and_signup(self):
  saved_plan(self.c)
  member=Client('Member');other=Client('Other')
  event=self.c.vm.eval('R:Encode(R:PublicEvent(e))');native=self.c.vm.eval('R:Encode(native.events)')
  for peer in [member,other]:
   peer.vm.globals().eventBytes=event;peer.vm.globals().nativeBytes=native
   peer.run('''R=MortoizesRaidHelper;isAdmin=false;e=R:Decode(eventBytes);R.data.events[e.id]=e;R.data.signups[e.id]={};native.events=R:Decode(nativeBytes);R:NativeVerify(e,function(ok)assert(ok)end);advance(3)''')
  self.c.run('assert(R:Publish(e,preview.data).ok);advance(20)')
  native=self.c.vm.eval('R:Encode(native.events)')
  for peer in [member,other]:peer.vm.globals().nativeBytes=native;peer.run('native.events=R:Decode(nativeBytes)')
  for packet in self.c.vm.globals().sent.values():
   if packet[3]=='GUILD':
    for peer in [member,other]:peer.vm.globals().MortoizesRaidHelper.ReceivePacket(peer.vm.globals().MortoizesRaidHelper,*[packet[i] for i in [1,2,3,4]])
  for peer in [member,other]:
   peer.run('advance(10);assert(R.data.public[e.id] and #R.data.public[e.id].slots==1);assert(not next(R.db.organizerPrivate));assert(not R:Encode(R.data.public[e.id]):find("GUILD NOTE",1,true))')
  # A second member cannot supply an event mutation on behalf of its coordinator.
  other.vm.globals().eventBytes=event;other.run('local forged=R:Decode(eventBytes);forged.title="FORGED";forged.revision=99;R:HandleMessage("PAGE",{projection="event",event=forged},"WHISPER","Member");advance(3);assert(R.data.events[e.id].title~="FORGED")')
 def test_native_rsvp_current_only_and_owner_safe(self):
  setup(self.c);self.c.run('''player="Member";R.name="Member";isAdmin=false;native.current=nil;R:NativeRSVP(e,"yes",function(ok,why)rsvp={ok,why}end);advance(4);assert(rsvp[1] and native.events[1].status==7);R:NativeRSVP(e,"maybe",function(ok)assert(ok)end);advance(4);assert(native.events[1].status==9);R:NativeRSVP(e,"no",function(ok)assert(ok)end);advance(4);assert(native.events[1].status==8 and #native.events==1);player="Leader";R.name="Leader";native.events[1].status=7;R:NativeRSVP(e,"no",function(ok,why)rsvp={ok,why}end);advance(4);assert(not rsvp[1] and rsvp[2]=="NATIVE_OWNER_RSVP");assert(#native.events==1)''')
 def test_rate_bounds_assembly_expiry_and_reload_idle(self):
  self.c.run('''R=MortoizesRaidHelper;R:Send("HELLO",{index={}},"GUILD");advance(5);local last=0;for i,p in ipairs(sent)do assert(#p[2]<=235);if i>4 then assert(p[6]-sent[i-4][6]>=1.9) end end;advance(130);assert(not next(R.assemblies));advance(130);assert(R.driver:GetScript("OnUpdate")==nil)''')
 def test_approved_emblem_pixels_preserved(self):
  import hashlib
  from PIL import Image
  artwork=ROOT/'Development/fixtures/approved-emblem-128.png'
  self.assertEqual('07923f66715ce0f70b1f159aefc58e8bb1fa467ac91b83d0029b0d1c99832394',hashlib.sha256(artwork.read_bytes()).hexdigest())
  a=Image.open(artwork).convert('RGBA');b=Image.open(SOURCE/'Media/Emblem.tga').convert('RGBA')
  self.assertEqual((128,128),a.size);self.assertEqual(a.size,b.size);self.assertEqual(a.tobytes(),b.tobytes())
if __name__=='__main__':unittest.main(verbosity=2)
