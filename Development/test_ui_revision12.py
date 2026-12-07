"""Single-event intent and Calendar selection versus editor ownership."""
import unittest
from test_runtime import Client


class UIRevision12(unittest.TestCase):
 def client(self):
  return Client()

 def editor(self, legacy=None):
  c=self.client()
  if legacy is not None: c.run(f'MortoizesRaidHelper.profile.repeatCount={legacy}')
  c.run('R=MortoizesRaidHelper;R:OpenEventEditor();f=R.windows.Event;f.fields.title:SetText("Single raid")')
  return c

 def test_new_event_default_is_one(self):
  c=self.editor();c.run('assert(f.repeatCount==1);R:SubmitEventEditor(f);assert(not R.windows.Decision.message:GetText():find("heti",1,true));R.windows.Decision.actions[1]:GetScript("OnClick")();advance(20);assert(native.writes==1 and #native.events==1 and not R.nativeActive)')

 def test_existing_profile_cannot_silently_create_a_series(self):
  for legacy in (4,8):
   with self.subTest(legacy=legacy): self.editor(legacy).run('assert(f.repeatCount==1)')

 def test_explicit_series_draft_survives_reopen(self):
  for count in (4,8):
   with self.subTest(count=count):
    c=self.editor();c.run(f'f.repeatCount={count};f.saveLocal();local draft=R.db.localEventDrafts[f.working.id];f.dirty=nil;f:Hide();R:OpenEventEditor(draft);assert(f.repeatCount=={count})')

 def test_legacy_draft_without_repeat_count_is_one(self):
  c=self.editor(8);c.run('local draft=R:Copy(f.working);draft.editorRepeatCount=nil;f.dirty=nil;f:Hide();R:OpenEventEditor(draft);assert(f.repeatCount==1)')

 def test_next_new_event_resets_explicit_series(self):
  c=self.editor();c.run('f.repeatCount=8;f.dirty=nil;f:Hide();R:OpenEventEditor();assert(f.repeatCount==1)')

 def test_published_event_edit_cannot_create_a_series(self):
  c=self.editor(8);c.run('R:CommitEvent(f.working);advance(4);local e=R.data.events[f.working.id];e.editorRepeatCount=8;f.dirty=nil;f:Hide();R:OpenEventEditor(e);assert(f.repeatCount==1)')

 def test_explicit_weekly_series_still_creates_separate_events(self):
  for count in (4,8):
   with self.subTest(count=count):
    c=self.editor();c.run(f'f.repeatCount={count};R:SubmitEventEditor(f);assert(R.windows.Decision.message:GetText():find("{count}",1,true));R.windows.Decision.actions[1]:GetScript("OnClick")();advance(45);assert(#native.events=={count} and native.writes=={count});for i=2,{count} do assert(R:Civil(native.events[i].start)-R:Civil(native.events[i-1].start)==10080)end')

 def test_stale_selection_without_editor_does_not_block_create(self):
  c=self.client();c.run('R=MortoizesRaidHelper;local get=CalendarGetEventIndex;CalendarGetEventIndex=function()if native.current and native.selectedIndex then return get()end;return 0,2,1 end;e=R:NewEvent();e.title="Stale cursor";R:CommitEvent(e,function(ok,code)done={ok,code}end);advance(4);assert(done and done[1] and native.writes==1 and #native.events==1 and R.data.events[e.id])')

 def test_closed_foreign_editor_with_sticky_cursor_does_not_block(self):
  c=self.client();c.run('R=MortoizesRaidHelper;local event=R:NewEvent();native.events={{title="Other raid",description="",creator="Leader",start=event.start}};NativeSnapshot();CalendarOpenEvent(1,event.start.day,1);local close=CalendarCloseEvent;CalendarCloseEvent=function()local previous=native.selectedIndex;close();native.selectedIndex=previous end;CalendarCloseEvent();e=R:NewEvent();e.title="After close";R:CommitEvent(e,function(ok,code)done={ok,code}end);advance(4);assert(done and done[1] and native.writes==1 and #native.events==2)')

 def test_successful_write_then_sticky_cursor_allows_another_event(self):
  c=self.client();c.run('R=MortoizesRaidHelper;local close=CalendarCloseEvent;CalendarCloseEvent=function()local previous=native.selectedIndex;close();native.selectedIndex=previous end;for i=1,2 do local e=R:NewEvent();e.title="Raid "..i;R:CommitEvent(e,function(ok,code)done={ok,code}end);advance(4);assert(done and done[1] and R.data.events[e.id])end;assert(native.writes==2 and #native.events==2)')

 def test_hidden_unclosed_foreign_editor_is_preserved(self):
  c=self.client();c.run('R=MortoizesRaidHelper;CalendarNewGuildEvent();CalendarEventSetTitle("Unsaved foreign work");e=R:NewEvent();e.title="Do not overwrite";R:CommitEvent(e,function(ok,code)done={ok,code}end);assert(done and not done[1] and done[2]=="NATIVE_BUSY" and native.current.title=="Unsaved foreign work" and native.writes==0);CalendarCloseEvent();R:CommitEvent(e);advance(4);assert(native.writes==1 and R.data.events[e.id])')

 def test_visible_native_editor_blocks_even_without_selected_index(self):
  c=self.client();c.run('R=MortoizesRaidHelper;CalendarCreateEventFrame=CreateFrame("Frame",nil,UIParent);CalendarCreateEventFrame:Show();e=R:NewEvent();e.title="Visible editor";R:CommitEvent(e,function(ok,code)done={ok,code}end);assert(done and not done[1] and done[2]=="NATIVE_BUSY" and native.writes==0)')

 def test_hidden_child_under_closed_calendar_is_not_busy(self):
  c=self.client();c.run('R=MortoizesRaidHelper;CalendarFrame=CreateFrame("Frame",nil,UIParent);CalendarCreateEventFrame=CreateFrame("Frame",nil,CalendarFrame);CalendarCreateEventFrame:Show();CalendarFrame:Hide();e=R:NewEvent();e.title="Hidden child";R:CommitEvent(e);advance(4);assert(native.writes==1 and R.data.events[e.id])')

 def test_month_browser_without_editor_is_not_busy(self):
  c=self.client();c.run('R=MortoizesRaidHelper;CalendarFrame=CreateFrame("Frame",nil,UIParent);CalendarFrame:Show();e=R:NewEvent();e.title="Month browser";R:CommitEvent(e);advance(4);assert(native.writes==1 and R.data.events[e.id])')

 def test_unrelated_guild_control_window_is_not_calendar_busy(self):
  c=self.client();c.run('R=MortoizesRaidHelper;GuildControlPopupFrame=CreateFrame("Frame",nil,UIParent);GuildControlPopupFrame:Show();assert(not R:NativeUIBusy())')

 def test_uncertain_created_event_recovers_with_sticky_index_without_add(self):
  c=self.editor();c.run('native.notifications=false;f.repeatCount=1;R:SubmitEventEditor(f);R.windows.Decision.actions[1]:GetScript("OnClick")();advance(15);assert(native.writes==1 and #native.events==1 and R.db.journal[f.working.id]);local close=CalendarCloseEvent;CalendarCloseEvent=function()local previous=native.selectedIndex;close();native.selectedIndex=previous end;native.selectedIndex={1,f.working.start.day,1};native.notifications=true;R:ReconcileEditorDraft(f);advance(5);assert(native.writes==1 and #native.events==1 and R.data.events[f.working.id] and not R.db.journal[f.working.id]);R:RefreshNativeEvent(R.data.events[f.working.id]);advance(5);assert(native.writes==1)')

 def test_external_open_interrupts_prepared_work_without_writing(self):
  c=self.editor();c.run('native.autoSubmitClicks=false;R:Later("prepare",.1,function()R:CommitEvent(f.working,function(ok,code)done={ok,code}end)end);advance(2);assert(R.nativeActive.phase=="awaitingClick");CalendarNewGuildEvent();CalendarEventSetTitle("External editor");assert(done and not done[1] and native.writes==0 and native.current.title=="External editor")')

 def test_late_open_notification_alone_cannot_reserve_a_closed_editor(self):
  c=self.editor();c.run('R:CommitEvent(f.working);advance(4);assert(native.writes==1);Notify("CALENDAR_OPEN_EVENT","GUILD_EVENT");local e=R:NewEvent();e.title="After late notification";R:CommitEvent(e);advance(4);assert(native.writes==2 and #native.events==2 and R.data.events[e.id])')

 def test_external_close_hook_releases_even_without_close_notification(self):
  c=self.editor();c.run('CalendarNewGuildEvent();assert(R.nativeExternalContext);native.notifications=false;CalendarCloseEvent();assert(not R.nativeExternalContext);native.notifications=true;R:CommitEvent(f.working);advance(4);assert(native.writes==1 and R.data.events[f.working.id])')

 def test_uncertain_save_message_and_retry_check_the_existing_event(self):
  c=self.editor();c.run('native.notifications=false;R:SubmitEventEditor(f);R.windows.Decision.actions[1]:GetScript("OnClick")();advance(15);local d=R.windows.Decision;assert(d.title:GetText()=="A naptármentés ellenőrzésre vár" and d.message:GetText():find("már létrejöhetett",1,true));assert(f.submit:GetText()=="Naptár ellenőrzése");native.notifications=true;d.actions[1]:GetScript("OnClick")();advance(5);assert(native.writes==1 and #native.events==1 and R.data.events[f.working.id])')

 def test_english_uncertain_save_does_not_claim_event_absent(self):
  c=self.client();c.run('R=MortoizesRaidHelper;assert(R.DocumentationLocale:SetSelection("enUS"));R:OpenEventEditor();f=R.windows.Event;f.fields.title:SetText("English uncertain");native.notifications=false;R:SubmitEventEditor(f);R.windows.Decision.actions[1]:GetScript("OnClick")();advance(15);local d=R.windows.Decision;assert(d.title:GetText()=="Calendar save needs verification" and d.message:GetText():find("may already exist",1,true));assert(native.writes==1 and #native.events==1 and R.db.journal[f.working.id])')

 def test_failed_edit_does_not_claim_published_event_absent(self):
  c=self.editor();c.run('R:CommitEvent(f.working);advance(4);local e=R.data.events[f.working.id];f.dirty=nil;f:Hide();R:OpenEventEditor(e);R:EditorError(f,"NATIVE_BUSY");assert(R.windows.Decision.title:GetText()=="Az esemény módosítása nincs mentve" and R.data.events[e.id] and native.writes==1)')


if __name__=='__main__': unittest.main(verbosity=2)
