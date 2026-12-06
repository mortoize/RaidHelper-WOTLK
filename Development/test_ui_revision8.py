"""Persisted events with a cold native cache and asynchronous server delivery."""
import unittest
from test_runtime import Client,ROOT
from test_integration import setup,bridge
from test_ui_revision7 import known

def cold(c):
 c.run('R.data.signups[e.id]={};R.db.authority[e.id].verified=false')
 c.vm.execute((ROOT/'Development/fixtures/cold_calendar.lua').read_text(encoding='utf-8'))

class UIRevision8(unittest.TestCase):
 def signup(self):
  c=Client();setup(c);known(c);cold(c);c.run('R.profile.defaultResponse="yes";R:OpenCalendar();R:OpenSignupEditor(e);f=R.windows.Signup');return c

 def test_self_signup_and_real_mrc_candidates_are_immediate_before_native_reply(self):
  c=self.signup();bridge(c);c.run('''R:SubmitSignupEditor(f);item=R.outbox[f.operationID];assert(item.state=="ack" and item.native=="pending" and not native.cacheReady);assert(R.data.signups[e.id].leader and f.working.revision==1);assert(f.footer:GetText():find("Jelentkezés mentve",1,true) and not f.footer:GetText():find("szervező visszaigazolás",1,true));assert(R:OpenPremade(e).ok);local rows=M:GRMPremadeCandidates();assert(#rows==1 and rows[1].key=="leader" and rows[1].characters[1].name=="Leader");assert(M:AddPremadeMain("leader","leader"));assert(M:SavePremade());local out=A.ExportSavedPlan(e.id,M:PremadeDraft().id,1);assert(out.ok and out.data.slots[1].spec=="Retribution");assert(not M.premadeSession);advance(4);assert(item.native=="ack")''')

 def test_unavailable_native_server_cannot_block_saved_signup_or_candidates(self):
  c=self.signup();c.run('''native.dropRefresh=true;R:SubmitSignupEditor(f);local item=R.outbox[f.operationID];assert(item.state=="ack");advance(14);assert(item.state=="ack" and item.native=="NATIVE_UNCERTAIN");assert(#R:CandidateSnapshot(e.id).data.candidates==1 and f.footer:GetText():find("Jelentkezés mentve",1,true));assert(native.writes==1)''')

 def test_own_withdrawal_is_immediate_without_native_authority_or_comp(self):
  c=self.signup();c.run('''native.dropRefresh=true;R:SubmitSignupEditor(f);f.withdraw:GetScript("OnClick")();R.windows.Decision.actions[1]:GetScript("OnClick")();local s=R.data.signups[e.id].leader;assert(s.response=="no" and #s.offers==0 and s.revision==2);assert(R.outbox[f.operationID].state=="ack" and #R:CandidateSnapshot(e.id).data.candidates==0);assert(not R.data.public[e.id])''')

 def test_cancel_after_relog_refreshes_native_list_and_waits_for_write_click(self):
  c=Client();setup(c);cold(c);c.run('''native.autoSubmitClicks=false;local writes=native.writes;assert(R:CancelEvent(e,function(ok,code)cancelled={ok,code}end).ok);assert(native.refreshes==1 and native.writes==writes and not cancelled);advance(4);assert(R.windows.NativeCommit:IsShown() and not cancelled and native.writes==writes);R.windows.NativeCommit.confirm:GetScript("OnClick")();advance(4);assert(cancelled[1] and native.writes==writes+1 and #native.events==1);assert(R.data.events[e.id].state=="cancelled" and native.events[1].title:find("Cancelled:",1,true) and native.events[1].locked);local again=R:CancelEvent(R.data.events[e.id]);assert(again.ok and native.writes==writes+1)''')

 def test_cancel_missing_native_event_reports_error_without_local_fake_success(self):
  c=Client();setup(c);cold(c);c.run('''native.events={};local writes=native.writes;assert(R:CancelEvent(e,function(ok,code)cancelled={ok,code}end).ok);advance(3);assert(not cancelled[1] and cancelled[2]=="NATIVE_NOT_FOUND");assert(R.data.events[e.id].state=="published" and native.writes==writes and not R.db.journal[e.id])''')

 def test_cancel_rechecks_edit_rights_at_confirmation(self):
  c=Client();setup(c);cold(c);c.run('''native.autoSubmitClicks=false;local writes=native.writes;R:CancelEvent(e,function(ok,code)cancelled={ok,code}end);advance(4);assert(R.windows.NativeCommit:IsShown());isAdmin=false;R.windows.NativeCommit.confirm:GetScript("OnClick")();assert(not cancelled[1] and native.writes==writes and R.data.events[e.id].state=="published")''')

 def test_delayed_detail_never_reads_previous_selection_from_timer_or_list_event(self):
  c=Client();setup(c);cold(c);c.run('''native.current={title="Other event",description="",creator="Leader",start=R:Copy(e.start),status=2};R:NativeVerify(e,function(ok,code)verified={ok,code}end);advance(1.4);Notify("CALENDAR_UPDATE_EVENT_LIST");advance(.3);assert(not verified and R.nativeActive and R.nativeActive.phase=="finding");advance(3);assert(verified[1] and R.db.authority[e.id].verified)''')

 def test_foreign_open_event_cannot_acknowledge_expected_detail(self):
  c=Client();setup(c);cold(c);c.run('''R:NativeVerify(e,function(ok)verified=ok end);advance(1.3);native.selectedIndex={99,1,1};native.current={title="Unrelated",description="",creator="Leader",start=R:Copy(e.start),status=2};Notify("CALENDAR_OPEN_EVENT");advance(.3);assert(not verified and not R.nativeActive.opened);advance(3);assert(verified)''')

 def test_missing_open_callback_times_out_without_using_stale_info_or_writes(self):
  c=Client();setup(c);cold(c);c.run('''native.dropOpen=true;native.current=R:Copy(native.events[1]);local writes=native.writes;R:NativeVerify(e,function(ok,code)verified={ok,code}end);advance(14);assert(not verified[1] and verified[2]=="NATIVE_UNCERTAIN" and native.writes==writes and native.openCalls==1)''')

 def test_discovery_fetches_the_list_before_enumerating_day_events(self):
  c=Client();setup(c);cold(c);c.run('''assert(R:DiscoverCalendar().ok);assert(native.refreshes==1 and not R.db.authority[e.id].verified);advance(4);assert(R.db.authority[e.id].verified and native.openCalls==1 and native.writes==1)''')

 def test_remote_normal_signup_needs_no_human_or_native_roundtrip(self):
  c=Client();setup(c);cold(c);c.run('''request.operationID="cold-normal";assert(R:HandleMessage("OWN_REQUEST",request,"GUILD","Member"));assert(R.data.signups[e.id].member.response=="yes" and #R:CandidateSnapshot(e.id).data.candidates==1);assert(not native.refreshes and not R:PrivateState(e).pending["member:cold-normal"])''')

 def test_signup_writer_still_rejects_wrong_coordinator_and_known_epoch_conflict(self):
  c=self.signup();c.run('''R.name="Member";assert(not R:SignupCoordinator(e));R.name="Leader";R.db.authority[e.id].conflict=true;R:SubmitSignupEditor(f);local item=R.outbox[f.operationID];assert(item.state=="rejected" and item.error=="PERMISSION" and not R.data.signups[e.id].leader)''')

 def test_beta7_pending_request_can_complete_without_native_authority(self):
  c=self.signup();c.run('''local retry=R.RetryOwn;R.RetryOwn=function()end;R:SubmitSignupEditor(f);R.RetryOwn=retry;local item=R.outbox[f.operationID];item.error="NATIVE_UNCERTAIN";item.native="NATIVE_NOT_FOUND";item.attempts=0;assert(item.state=="pending");R:RetryOwn(item);assert(item.state=="ack" and not item.error and R.data.signups[e.id].leader);assert(#R:CandidateSnapshot(e.id).data.candidates==1)''')

 def test_duplicate_request_ack_replays_current_signup_after_lost_packet(self):
  c=Client();setup(c);c.run('''R.db.authority[e.id].verified=false;local reply;R.Send=function(_,kind,data)if kind=="OWN_ACK"then reply=data end;return true end;assert(R:AcceptOwn("Member",request,R:Digest(request)).ok);assert(reply.accepted and reply.accepted.offers[1].characterName=="Alt" and reply.revision==1)''')

 def test_reopening_preserves_latest_pending_offers_and_sorts_legacy_timestamps(self):
  c=self.signup();c.run('''local retry=R.RetryOwn;R.RetryOwn=function()end;R:SubmitSignupEditor(f);local first=R.outbox[f.operationID];first.savedSequence=nil;f.charRows[2].builds[1]:GetScript("OnMouseUp")();R:SubmitSignupEditor(f);local second=R.outbox[f.operationID];second.request.note="Latest pending offer";f.dirty=nil;f:Hide();R:OpenSignupEditor(e);assert(f.operationID==second.request.operationID and #f.working.offers==2 and f.working.note=="Latest pending offer");assert(f.charRows[2].builds[1]:GetChecked());R.RetryOwn=retry''')

if __name__=='__main__':unittest.main(verbosity=2)
