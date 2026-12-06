"""Hardware-gated Calendar writes, header hit areas and uncertain draft recovery."""
import unittest
from test_runtime import Client

class UIRevision6(unittest.TestCase):
 def editor(self):
  c=Client();c.run('R=MortoizesRaidHelper;native.autoSubmitClicks=false;R:OpenCalendar();R:OpenEventEditor();f=R.windows.Event;f.repeatCount=1;f.fields.title:SetText("ICC hardware test")');return c

 def test_header_drag_area_excludes_drafts_settings_and_close(self):
  c=Client();c.run('''R=MortoizesRaidHelper;R:OpenCalendar();local main=R.windows.Calendar;assert(main.handle:GetNumPoints()==1);for _,button in ipairs(main.headerButtons)do local _,_,_,x=button:GetPoint();assert(main.handle:GetWidth()<x and button:GetFrameLevel()>main.handle:GetFrameLevel())end;main.drafts:GetScript("OnClick")();assert(R.windows.Drafts:IsShown())''')

 def test_editor_own_draft_button_saves_and_navigates_without_losing_changes(self):
  c=self.editor();c.run('''assert(R.windows.Calendar.drafts.disabled);f.drafts:GetScript("OnClick")();local dialog=R.windows.Decision;assert(dialog:IsShown());dialog.actions[1]:GetScript("OnClick")();assert(not f:IsShown() and R.windows.Drafts:IsShown());local draft=R.db.localEventDrafts[f.working.id];assert(draft.title=="ICC hardware test");R.windows.Drafts.rows[1].open:GetScript("OnClick")();assert(f:IsShown() and f.fields.title:GetText()==draft.title and R.windows.Calendar.drafts.disabled);f.dirty=nil;f:Hide();assert(not R.windows.Calendar.drafts.disabled)''')

 def test_first_native_add_happens_in_click_without_timer_or_blocked_write(self):
  c=self.editor();c.run('''f.submit:GetScript("OnClick")();assert(native.writes==0);R.windows.Decision.actions[1]:GetScript("OnClick")();assert(native.writes==1 and native.blockedWrites==0);advance(2);assert(R.data.events[f.working.id] and not f.submitting and not R.windows.NativeCommit)''')

 def test_programmatic_create_waits_without_timeout_until_explicit_click(self):
  c=self.editor();c.run('''R:Later("backgroundCreate",.1,function()R:CommitEvent(f.working,function(ok,code)done={ok,code}end)end);advance(30);local prompt=R.windows.NativeCommit;assert(prompt and prompt:IsShown() and not done and native.writes==0 and native.blockedWrites==0 and not R.jobs.nativeTimeout);prompt.confirm:GetScript("OnClick")();assert(native.writes==1);advance(2);assert(done[1] and native.blockedWrites==0)''')

 def test_four_weeks_need_four_clicks_and_no_timer_can_write(self):
  c=self.editor();c.run('''f.repeatCount=4;R:SubmitEventEditor(f);R.windows.Decision.actions[1]:GetScript("OnClick")();assert(native.writes==1);for n=2,4 do advance(20);assert(native.writes==n-1 and f.submitting);local prompt=R.windows.NativeCommit;assert(prompt:IsShown());prompt.confirm:GetScript("OnClick")();assert(native.writes==n)end;advance(2);assert(not f.submitting and native.blockedWrites==0);local count=0;for _ in pairs(R.data.events)do count=count+1 end;assert(count==4)''')

 def test_native_update_is_prepared_asynchronously_and_saved_from_click(self):
  c=self.editor();c.run('''R:CommitEvent(f.working);advance(2);local e=R:Copy(R.data.events[f.working.id]);e.goal="Changed";R:CommitEvent(e,function(ok)done=ok end);advance(2);assert(native.writes==1 and not done and R.windows.NativeCommit:IsShown());R.windows.NativeCommit.confirm:GetScript("OnClick")();assert(native.writes==1 and native.blockedWrites==0);advance(2);assert(done and R.data.events[e.id].goal=="Changed")''')

 def test_new_event_ack_without_list_event_still_reads_back(self):
  c=self.editor();c.run('''native.dropCreateList=true;R:SubmitEventEditor(f);R.windows.Decision.actions[1]:GetScript("OnClick")();advance(2);assert(R.data.events[f.working.id] and native.writes==1 and not f.submitting)''')

 def test_native_raid_texture_matches_capacity_and_missing_instance_fails_before_write(self):
  c=self.editor();c.run('''f.working.capacity=10;R:CommitEvent(f.working);advance(2);assert(native.events[1].textureID==1);local e=R:NewEvent();e.title="RS25";e.instance="RS";R:CommitEvent(e);advance(2);assert(native.writes==1 and R.windows.NativeCommit:IsShown());R.windows.NativeCommit.confirm:GetScript("OnClick")();advance(2);assert(native.events[2].textureID==4 and native.writes==2);e=R:NewEvent();e.title="Unknown native instance";e.instance="KARA";e.capacity=10;R:CommitEvent(e,function(ok,code)done={ok,code}end);advance(5);assert(done and not done[1] and done[2]=="NATIVE_INSTANCE_MISSING" and native.writes==2);e=R:NewEvent();e.title="Other raid";e.instance="OTHER";CALENDAR_EVENTTYPE_OTHER=nil;R:CommitEvent(e);advance(2);R.windows.NativeCommit.confirm:GetScript("OnClick")();advance(2);assert(native.events[3].eventType==5 and native.writes==3)''')

 def test_native_preflight_failure_is_immediate_and_retry_has_no_stale_journal(self):
  c=self.editor();c.run('''native.canAdd=false;local started=clock;R:SubmitEventEditor(f);R.windows.Decision.actions[1]:GetScript("OnClick")();assert(native.writes==0 and not f.submitting and clock==started);assert(R.windows.Decision.message:GetText():find("NATIVE_NOT_READY",1,true) and not R.db.journal[f.working.id]);native.canAdd=true;R:SubmitEventEditor(f);R.windows.Decision.actions[1]:GetScript("OnClick")();advance(2);assert(native.writes==1 and R.data.events[f.working.id])''')

 def test_uncertain_old_draft_missing_keeps_journal_and_never_blindly_retries(self):
  c=self.editor();c.run('''local id=f.working.id;R.db.journal[id]={kind="create",phase="submitted",uncertain=true,event=R:Copy(f.working)};R:SubmitEventEditor(f);advance(2);assert(native.refreshes==1 and native.writes==0);assert(R.windows.Decision.message:GetText():find("NATIVE_MISSING_UNCONFIRMED",1,true));assert(R.db.journal[id] and not R.data.events[id]);R:SubmitEventEditor(f);advance(2);assert(native.writes==0 and R.db.journal[id])''')

 def test_uncertain_old_draft_already_exists_is_recovered_without_duplicate(self):
  c=self.editor();c.run('''local id=f.working.id;native.notifications=false;R:CommitEvent(f.working);advance(14);assert(native.writes==1 and R.db.journal[id].uncertain and not R.data.events[id]);native.notifications=true;R:SubmitEventEditor(f);advance(2);assert(R.data.events[id] and not R.db.journal[id] and native.writes==1 and f.footer:GetText():find("másolat",1,true))''')

 def test_cancel_pending_series_keeps_first_event_and_stops_remaining_writes(self):
  c=self.editor();c.run('''f.repeatCount=4;R:SubmitEventEditor(f);R.windows.Decision.actions[1]:GetScript("OnClick")();advance(2);local prompt=R.windows.NativeCommit;assert(prompt:IsShown());prompt.cancel:GetScript("OnClick")();advance(20);assert(native.writes==1 and not f.submitting and not R.nativeActive);assert(R.windows.Decision.message:GetText():find("NATIVE_CANCELLED",1,true))''')

 def test_changed_native_context_is_not_overwritten_after_waiting_for_click(self):
  c=self.editor();c.run('''R:CommitEvent(f.working);advance(2);local e=R:Copy(R.data.events[f.working.id]);e.goal="Changed";R:CommitEvent(e,function(ok,code)done={ok,code}end);advance(2);native.current.title="Changed elsewhere";R.windows.NativeCommit.confirm:GetScript("OnClick")();assert(done and not done[1] and done[2]=="NATIVE_EVENT_CHANGED" and native.writes==1)''')

 def test_permissions_are_rechecked_after_human_wait(self):
  c=self.editor();c.run('''R:Later("backgroundCreate",.1,function()R:CommitEvent(f.working,function(ok,code)done={ok,code}end)end);advance(1);assert(R.windows.NativeCommit:IsShown());R.data.policy.roles.announce={ranks={},characters={}};R.data.policy.roles.organize={ranks={},characters={}};R.windows.NativeCommit.confirm:GetScript("OnClick")();assert(done and not done[1] and done[2]=="PERMISSION" and native.writes==0)''')

 def test_withdrawn_offer_cannot_be_published_after_human_wait(self):
  from test_integration import saved_plan
  c=Client();saved_plan(c);c.run('''native.autoSubmitClicks=false;local writes=native.writes;assert(R:Publish(e,preview.data).ok);advance(1);assert(R.windows.NativeCommit:IsShown());R.data.signups[e.id].member.response="no";R.windows.NativeCommit.confirm:GetScript("OnClick")();assert(native.writes==writes and not R.data.public[e.id] and R.lastNativeResult.code=="OFFER_WITHDRAWN")''')

if __name__=='__main__':unittest.main(verbosity=2)
