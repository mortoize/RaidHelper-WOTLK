"""Stable role bindings and visible recovery of already-deleted native events."""
import unittest
from test_runtime import Client,ROOT
from test_integration import setup,saved_plan
from test_ui_revision7 import known
from test_ui_revision8 import cold

def flags_change(c):
 c.run('''R.data.policy.rankFingerprint=R:Digest(R.ranks);GuildControlGetRankFlags=function()return true,true,true,true,true,true,true,true,true,true,true,false end;R:RefreshRoster()''')

class UIRevision9(unittest.TestCase):
 def test_officer_admin_and_saved_rank_grants_survive_native_flag_change(self):
  c=Client();setup(c);flags_change(c);c.run('''assert(R:Admin() and R:CanAnnounce() and R:CanOrganize(e));assert(R.data.policy.rankFingerprint~=R.rankFingerprint);assert(R:CancelEvent(e).ok);advance(4);assert(R.data.events[e.id].state=="cancelled")''')

 def test_rank_fingerprint_ignores_temporary_flags_and_open_native_rank_editor(self):
  c=Client();setup(c);c.run('''local hash=R.rankFingerprint;GuildControlPopupFrame=CreateFrame("Frame",nil,UIParent);GuildControlGetRankFlags=function()error("must not read open editor")end;R:RefreshRoster();assert(R.rankFingerprint==hash and R:CanOrganize(e));GuildControlPopupFrame:Hide();GuildControlGetRankFlags=function()return nil end;R:RefreshRoster();assert(R.rankFingerprint==hash and R:CanOrganize(e))''')

 def test_real_bound_rank_rename_still_revokes_rank_grants(self):
  c=Client();setup(c);c.run('''GuildControlGetRankName=function(i)return i==1 and "Renamed Officer" or "Raider" end;R:RefreshRoster();assert(R:Admin() and not R:CanOrganize(e));assert(R:CancelEvent(e).errorCode=="STALE_RANK")''')

 def test_named_grant_is_independent_of_unrelated_rank_bindings(self):
  c=Client();setup(c);c.run('''R.data.policy.roles.announce.characters.leader=true;R.ranks["0"].name="New name";assert(R:CanAnnounce() and R:CanOrganize(e))''')

 def test_officer_admin_alone_does_not_silently_grant_event_operations(self):
  c=Client();setup(c);c.run('''R.data.policy.roles={announce={ranks={},characters={}},organize={ranks={},characters={}},publish={ranks={},characters={}}};assert(R:Admin());local result=R:CancelEvent(e);assert(not result.ok and result.errorCode=="MRH_ORGANIZE_RIGHT");assert(not result.userMessage:find("nincs Officer Note",1,true));isAdmin=false;assert(R:SetPolicy({}, {},R.data.policy.revision).errorCode=="OFFICER_NOTE_EDIT_REQUIRED")''')

 def test_permission_error_identifies_other_coordinator(self):
  c=Client();setup(c);c.run('''e.coordinator="Member";assert(R:CancelEvent(e).errorCode=="EVENT_COORDINATOR" and R:DeleteEvent(e).errorCode=="EVENT_COORDINATOR")''')

 def test_private_work_survives_temporary_permission_and_roster_reads(self):
  c=Client();setup(c);c.run('''R.db.organizerPrivate[e.id]={epoch=e.epoch,revision=1,draft={note="KEEP"}};R.data.policy.roles.announce.ranks={};R.data.policy.roles.organize.ranks={};R:RefreshRoster();assert(not R:CanOrganize(e));assert(R.db.organizerPrivate[e.id].draft.note=="KEEP");assert(not R:ShareDraft(e,"x",1,"Member").ok)''')

 def test_main_and_signup_refresh_buttons_exist_and_retain_owned_header_space(self):
  c=Client();setup(c);known(c);c.run('''R:OpenCalendar();R:OpenSignupEditor(e);local f=R.windows.Signup;assert(f.refresh and R.windows.Calendar.refresh and f.refresh:IsVisible());local _,_,_,x=f.refresh:GetPoint();assert(f.handle:GetWidth()<x);f.refresh:GetScript("OnClick")();advance(3);assert(R.status:find("frissítve",1,true))''')

 def test_refresh_closes_native_already_deleted_event_and_uncertain_journal(self):
  c=Client();saved_plan(c);flags_change(c);c.run("savedSignups=R:Copy(R.data.signups[e.id])");cold(c);c.run('''R.data.signups[e.id]=savedSignups;local removed=R:Copy(e);removed.revision=R:Revision(e.revision);R.db.journal[e.id]={kind="delete",event=removed,phase="submitted",uncertain=true};native.events={};R:OpenCalendar();R:SelectEvent(e.id);local writes=native.writes;R.windows.Calendar.refresh:GetScript("OnClick")();advance(4);assert(not R:IsEventDeleted(e.id) and R.db.journal[e.id] and #R:EventList()==1);assert(native.writes==writes and R.data.signups[e.id].member and M:ManagementSettings().premades[planID]);assert(R.db.nativeQuarantine[R.scope..":"..e.id] and R:OpenPremade(e).ok)''')

 def test_deleted_event_from_signup_refresh_closes_modal_and_keeps_history(self):
  c=Client();setup(c);known(c);cold(c);c.run('''native.events={};R:OpenCalendar();R:OpenSignupEditor(e);local f=R.windows.Signup;f.refresh:GetScript("OnClick")();advance(4);assert(not R:IsEventDeleted(e.id) and f:IsShown() and R.db.nativeQuarantine[R.scope..":"..e.id]);assert(R.data.signups[e.id]~=nil)''')

 def test_refresh_does_not_delete_a_rescheduled_and_renamed_native_event(self):
  c=Client();setup(c);cold(c);c.run('''native.events[1].start=R:AddMinutes(e.start,32*1440);native.events[1].title="Moved and renamed";R:RefreshNativeEvent(e,function(ok,code)done={ok,code}end);advance(5);assert(not done[1] and not R:IsEventDeleted(e.id));assert(R.db.nativeQuarantine[R.scope..":"..e.id] and R.data.events[e.id].title==e.title)''')

 def test_duplicate_marker_on_another_date_blocks_missing_event_resolution(self):
  c=Client();setup(c);cold(c);c.run('''local duplicate=R:Copy(native.events[1]);duplicate.start=R:AddMinutes(duplicate.start,2*1440);native.events[2]=duplicate;R:RefreshNativeEvent(e,function(ok,code)done={ok,code}end);advance(5);assert(not done[1] and done[2]=="MARKER_CONFLICT" and not R:IsEventDeleted(e.id))''')

 def test_refresh_timeout_never_concludes_native_absence(self):
  c=Client();setup(c);cold(c);c.run('''native.events={};native.dropRefresh=true;R:RefreshNativeEvent(e,function(ok,code)done={ok,code}end);advance(14);assert(not done[1] and done[2]=="NATIVE_UNCERTAIN" and not R:IsEventDeleted(e.id))''')

 def test_incomplete_scan_cannot_close_a_missing_event(self):
  c=Client();setup(c);cold(c);c.run('''native.events={};CalendarGetMaxCreateDate=function()return 1,1,1,2099 end;R:RefreshNativeEvent(e,function(ok,code)done={ok,code}end);advance(4);assert(not done[1] and done[2]=="NATIVE_SCAN_LIMIT" and not R:IsEventDeleted(e.id))''')

 def test_native_missing_read_does_not_grant_an_officer_any_event_right(self):
  c=Client();setup(c);cold(c);c.run('''native.events={};R.data.policy.roles.announce.ranks={};R.data.policy.roles.organize.ranks={};assert(R:Admin() and not R:CanOrganize(e));R:RefreshNativeEvent(e,function(ok,code)done={ok,code}end);advance(4);assert(not done[1] and done[2]=="NATIVE_MISSING_UNCONFIRMED" and not R:IsEventDeleted(e.id));assert(R.db.nativeQuarantine[R.scope..":"..e.id])''')

 def test_refresh_rechecks_base_revision_before_local_closure(self):
  c=Client();setup(c);cold(c);c.run('''native.events={};R:RefreshNativeEvent(e,function(ok,code)done={ok,code}end);e.revision=R:Revision(e.revision);advance(4);assert(not done[1] and done[2]=="CONFLICT" and not R:IsEventDeleted(e.id))''')

 def test_unchanged_native_event_clears_failed_cancel_journal_without_fake_cancel(self):
  c=Client();setup(c);cold(c);c.run('''local target=R:Copy(e);target.state="cancelled";target.signupState="closed";target.revision=R:Revision(e.revision);R.db.journal[e.id]={kind="cancel",event=target,phase="submitted",uncertain=true};local writes=native.writes;R:RefreshNativeEvent(e,function(ok,code)done={ok,code}end);advance(8);assert(not done[1] and done[2]=="NATIVE_NOT_APPLIED" and not R.db.journal[e.id]);assert(R.data.events[e.id].state=="published" and native.writes==writes)''')

 def test_verified_missing_native_event_closes_uncertain_publication(self):
  c=Client();saved_plan(c);cold(c);c.run('''R.db.journal[e.id]={kind="publication",event=R:Copy(e),snapshot=R:Copy(preview.data.snapshot),uncertain=true};native.events={};R:RefreshNativeEvent(e);advance(4);assert(not R:IsEventDeleted(e.id) and R.db.journal[e.id] and M:ManagementSettings().premades[planID])''')

 def test_refresh_without_selection_runs_discovery_and_finishes_status(self):
  c=Client();c.run('''R=MortoizesRaidHelper;R:OpenCalendar();R.windows.Calendar.refresh:GetScript("OnClick")();advance(2);assert(R.status:find("frissítve",1,true) and native.refreshes==1)''')

 def test_malformed_policy_rank_tables_fail_closed_without_lua_error(self):
  c=Client();setup(c);c.run('''assert(not R:PolicyRanksCurrent({ranks=true}));assert(not R:PolicyRanksCurrent({ranks={},roles=true}));assert(not R:PolicyRanksCurrent({ranks={},roles={announce=true}}));local p=R:Copy(R.data.policy);p.roles=true;assert(not R:ReceivePolicy(p,"Leader"))''')

if __name__=='__main__':unittest.main(verbosity=2)
