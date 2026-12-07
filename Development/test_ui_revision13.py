"""Full MRH text versus bounded native excerpt and recovery after a real Add."""
import unittest,re
from pathlib import Path
from test_runtime import Client

class UIRevision13(unittest.TestCase):
 def client(self):
  c=Client();c.run(r'R=MortoizesRaidHelper;e=R:NewEvent();e.title="ICC learning"');return c

 def published(self):
  c=self.client();c.run(r'e.description=string.rep("Full raid rules. ",50);R:CommitEvent(e);advance(5);e=R.data.events[e.id];assert(e and #e.description>255 and e.calendarDescription)');return c

 def test_full_1024_byte_description_is_kept_and_native_fits(self):
  c=self.client();c.run(r'e.description=string.rep("x",1024);R:CommitEvent(e,function(ok,code)done={ok,code}end);advance(5);e=R.data.events[e.id];assert(done[1] and e and #e.description==1024 and e.calendarDescription and #native.events[1].description<=255 and #R:NativeHumanDescription(R:NativeInfo() or {description=native.events[1].description})<=255 and native.writes==1)')

 def test_short_description_is_unchanged(self):
  c=self.client();c.run(r'e.description="First line\nSecond line";R:CommitEvent(e);advance(4);local stored=R.data.events[e.id];assert(stored.description==e.description and not stored.calendarDescription and native.events[1].description:find(e.description,1,true))')

 def test_utf8_excerpt_never_splits_accented_character(self):
  c=self.client();c.run(r'e.description=string.rep("Árvíztűrő tükörfúrógép! ",20);R:CommitEvent(e);advance(4);local stored=R.data.events[e.id];assert(stored and stored.description==e.description and R:ValidText(stored.calendarDescription,255) and #native.events[1].description<=255)')

 def test_utf8_prefix_handles_all_character_widths_and_literal_pipe(self):
  c=self.client();c.run(r'for _,text in ipairs({"a", "á", "猫", "😀", "||"})do for n=0,#text do local prefix=R:UTF8Prefix(text,n);assert(#prefix<=n and R:ValidText(prefix,255));if text=="||" then assert(#prefix%2==0)end end end')

 def test_description_limit_remains_1024(self):
  c=self.client();c.run(r'e.description=string.rep("x",1025);local result=R:CommitEvent(e);assert(not result.ok and result.errorCode=="FIELD_description" and native.writes==0)')

 def test_smaller_native_limit_has_safe_excerpt(self):
  c=self.client();c.run(r'CalendarCreateEventDescriptionEdit={GetMaxLetters=function()return 160 end};e.description=string.rep("x",500);R:CommitEvent(e,function(ok,code)done={ok,code}end);advance(4);assert(done[1] and #native.events[1].description<=160 and #R.data.events[e.id].description==500)')

 def test_tiny_native_limit_fails_before_add_and_keeps_draft(self):
  c=self.client();c.run(r'CalendarCreateEventDescriptionEdit={GetMaxLetters=function()return 2 end};e.description=string.rep("x",500);R:CommitEvent(e,function(ok,code)done={ok,code}end);assert(done and not done[1] and done[2]=="NATIVE_DESCRIPTION_LIMIT_2" and native.writes==0 and R.db.localEventDrafts[e.id].description==e.description)')

 def test_invalid_calendar_description_packet_is_rejected(self):
  c=self.client();c.run(r'for _,value in ipairs({true,123,string.rep("x",256),string.char(195)})do e.calendarDescription=value;local ok,why=R:ValidateEvent(e);assert(not ok and why=="FIELD_description")end')

 def test_update_changes_full_text_and_excerpt_together(self):
  c=self.published();c.run(r'local previous=e.calendarDescription;local edit=R:Copy(e);edit.description=string.rep("New requirements. ",40);R:CommitEvent(edit,function(ok,code)done={ok,code}end);advance(5);e=R.data.events[e.id];assert(done[1] and e.description==edit.description and e.calendarDescription~=previous and native.writes==2 and #native.events[1].description<=255)')

 def test_update_to_short_text_removes_excerpt_mode(self):
  c=self.published();c.run(r'local edit=R:Copy(e);edit.description="Short new rule";R:CommitEvent(edit);advance(5);e=R.data.events[e.id];assert(e.description==edit.description and not e.calendarDescription and native.writes==2)')

 def test_public_payload_keeps_both_texts_without_private_data(self):
  c=self.published();c.run(r'e.privateNote="SECRET";local public=R:PublicEvent(e);assert(public.description==e.description and public.calendarDescription==e.calendarDescription and not R:Encode(public):find("SECRET",1,true));local copy=R:Decode(R:Encode(public));assert(copy.description==e.description and copy.calendarDescription==e.calendarDescription)')

 def test_comp_anchor_can_grow_to_full_digest_without_losing_description(self):
  c=self.published();c.run(r'local full=e.description;local updated=R:Copy(e);updated.publicDigest=string.rep("a",64);updated.publishedRevision=1;R:NativeWrite("anchor",updated,function(ok,code)done={ok,code}end);advance(5);assert(done[1] and #native.events[1].description<=255 and updated.description==full and native.writes==1);assert(not R:ReadMarker(native.events[1].description) and R.db.authority[e.id].publicDigest==updated.publicDigest)')

 def test_long_description_can_be_cancelled_and_deleted(self):
  c=self.published();c.run(r'R:CancelEvent(e,function(ok,code)cancel={ok,code}end);advance(5);assert(cancel[1] and R.data.events[e.id].description==e.description);e=R.data.events[e.id];R:DeleteEvent(e,function(ok,code)deleted={ok,code}end);advance(5);assert(deleted[1] and #native.events==0 and R:IsEventDeleted(e.id))')

 def test_restore_keeps_full_text_when_native_only_has_excerpt(self):
  c=self.published();c.run(r'local full=e.description;R.data.tombstones[e.id]={kind="delete",epoch=e.epoch,revision=e.revision+1};R:PreviewNativeRestore(e.id,function(r)p=r end);advance(4);assert(p.ok and p.data.event.description==full and p.data.event.calendarDescription==e.calendarDescription);assert(R:RestoreNativeEvent(p.data).ok);advance(5);assert(R.data.events[e.id].description==full and #native.events==1 and native.writes==1)')

 def test_external_summary_edit_reconcile_preserves_full_description(self):
  c=self.published();c.run(r'local full=e.description;native.events[1].description="New native summary\n"..R:Marker(e);R:PreviewNativeReconcile(e,function(r)p=r end);advance(4);assert(p.ok and p.data.event.description==full and p.data.event.calendarDescription=="New native summary");assert(R:ApplyNativeReconcile(p.data).ok);advance(4);assert(R.data.events[e.id].description==full and R.data.events[e.id].calendarDescription=="New native summary" and native.writes==1)')

 def test_editor_discloses_excerpt_and_preview_shows_actual_text(self):
  c=self.client();c.run(r'R:OpenEventEditor();f=R.windows.Event;f.fields.title:SetText("Full rules");f.fields.description:SetText(string.rep("Raid requirements. ",35));f.fields.description:GetScript("OnTextChanged")(f.fields.description,true);assert(f.descriptionHint:GetText():find("rövid kivonat",1,true));R:SubmitEventEditor(f);local text=R.windows.Decision.message:GetText();assert(text:find("Calendar-kivonat",1,true) and not text:find("MRH2:",1,true));R.windows.Decision.actions[1]:GetScript("OnClick")();advance(5);assert(#R.data.events[f.working.id].description>255 and native.writes==1)')

 def test_editor_draft_preserves_complete_multiline_text(self):
  c=self.client();c.run(r'R:OpenEventEditor();f=R.windows.Event;local full=string.rep("First rule\nSecond rule\n",25);f.fields.description:SetText(full);f.fields.description:GetScript("OnTextChanged")(f.fields.description,true);f.saveLocal();local draft=R.db.localEventDrafts[f.working.id];f.dirty=nil;f:Hide();R:OpenEventEditor(draft);assert(f.fields.description:GetText()==full and f.raw.description==full)')

 def test_discovery_recovers_own_uncertain_create_without_self_get_or_add(self):
  c=self.client();c.run(r'e.description=string.rep("Rules. ",100);native.notifications=false;R:CommitEvent(e);advance(15);assert(native.writes==1 and R.db.journal[e.id] and not R.data.events[e.id]);native.notifications=true;R:RefreshCurrentCalendar();advance(10);assert(R.data.events[e.id] and R.data.signups[e.id] and R.data.events[e.id].description==e.description and not R.db.journal[e.id] and not R.db.localEventDrafts[e.id] and native.writes==1 and #native.events==1);for _,packet in ipairs(sent)do assert(packet[3]~="WHISPER" or packet[4]~="Leader")end')

 def test_changed_native_projection_is_not_recovered_by_discovery(self):
  c=self.client();c.run(r'native.notifications=false;R:CommitEvent(e);advance(15);native.events[1].title="Edited externally";native.notifications=true;R:RefreshCurrentCalendar();advance(10);assert(not R.data.events[e.id] and R.db.journal[e.id] and native.writes==1)')

 def test_projection_diagnostics_name_fields_without_text_values(self):
  c=self.published();c.run(r'assert(R:NativeProjectionMismatch({title="PRIVATE_A",description="PRIVATE_B"},{title="PRIVATE_C",description="PRIVATE_D"})=="title,description");CalendarUpdateEvent=function()native.writes=native.writes+1;Notify("CALENDAR_UPDATE_EVENT")end;local edit=R:Copy(e);edit.title="PRIVATE_CHANGED";R:CommitEvent(edit);advance(5);local text=R:Encode(R.db.nativeTrace);assert(text:find("mismatch:title",1,true) and not text:find("PRIVATE",1,true) and R.data.events[e.id].title==e.title)')

 def test_description_hint_updates_language_and_preserves_input(self):
  c=self.client();c.run(r'R:OpenEventEditor();local f=R.windows.Event;f.fields.description:SetText(string.rep("Full rules. ",60));f.fields.description:GetScript("OnTextChanged")(f.fields.description,true);local full=f.raw.description;assert(R.DocumentationLocale:SetSelection("enUS"));R:ProfileChanged();assert(f.descriptionHint:GetText():find("shorter excerpt",1,true) and f.raw.description==full);assert(R.DocumentationLocale:SetSelection("huHU"));R:ProfileChanged();assert(f.descriptionHint:GetText():find("rövid kivonat",1,true) and f.raw.description==full)')

 def test_series_retains_full_description_in_each_raid(self):
  c=self.client();c.run(r'e.description=string.rep("Full rules. ",60);R:RepeatEvents(e,4,function(r)done=r end);advance(25);assert(#done.completed==4 and #native.events==4 and native.writes==4);for _,id in ipairs(done.completed)do assert(R.data.events[id].description==e.description and R.data.events[id].calendarDescription)end;for _,event in ipairs(native.events)do assert(#event.description<=255)end')

 def grm_reader(self,c):
  source=(Path(__file__).resolve().parents[2]/'ElvUI_GRM/Source/ElvUI_GRM/Modules/PersonalData.lua').read_text(encoding='utf-8-sig')
  body=re.search(r'^function P:CaptureExtra\(event\).*?^end\s*$',source,re.M|re.S)[0]
  c.run(r'CalendarFrame=CreateFrame("Frame",nil,UIParent);CalendarFrame:Hide();grmRecord={};local record=grmRecord;db=function()return {characters={test=record}}end;now=function()return clock end;P={SelfKey=function()return "test"end,Invalidate=function()end}')
  c.vm.execute(body)
  c.run(r'local notify=Notify;Notify=function(event,...)notify(event,...);if event=="CALENDAR_UPDATE_EVENT_LIST" then P:CaptureExtra(event)end end')

 def test_original_grm_calendar_reader_does_not_abort_submitted_create(self):
  c=self.client();self.grm_reader(c);c.run(r'R:CommitEvent(e,function(ok,code)done={ok,code}end);advance(5);assert(done[1] and native.writes==1 and #native.events==1 and R.data.events[e.id] and grmRecord.extra.Calendar and #grmRecord.extra.Calendar>0)')

 def test_original_grm_reader_does_not_abort_update_or_delete(self):
  c=self.published();self.grm_reader(c);c.run(r'local edit=R:Copy(e);edit.title="Updated raid";R:CommitEvent(edit,function(ok,code)done={ok,code}end);advance(5);assert(done[1]);e=R.data.events[e.id];R:DeleteEvent(e,function(ok,code)done={ok,code}end);advance(5);assert(done[1] and #native.events==0 and R:IsEventDeleted(e.id))')

 def test_same_month_call_is_safe_but_different_month_interrupts(self):
  c=self.client();c.run(r'native.autoSubmitClicks=false;R:Later("prepare",.1,function()R:CommitEvent(e,function(ok,code)done={ok,code}end)end);advance(2);local j=R.nativeActive;CalendarSetAbsMonth(j.baseMonth,j.baseYear);assert(R.nativeActive==j and not done);CalendarSetAbsMonth(j.baseMonth==12 and 1 or j.baseMonth+1,j.baseYear);assert(done and not done[1] and native.writes==0);local text=R:Encode(R.db.nativeTrace);assert(text:find("foreignContext:CalendarSetAbsMonth",1,true))')

 def test_warm_cache_without_list_notification_can_verify_existing_event(self):
  c=self.published();c.run(r'NativeSnapshot();OpenCalendar=function()end;R:NativeVerify(e,function(ok,code)done={ok,code}end);advance(4);assert(done[1] and native.writes==1 and not R.jobs.nativeCache)')

 def test_warm_cache_without_notification_recovers_own_create(self):
  c=self.client();c.run(r'native.notifications=false;R:CommitEvent(e);advance(15);NativeSnapshot();OpenCalendar=function()end;native.notifications=true;R:RefreshCurrentCalendar();advance(8);assert(native.writes==1 and R.data.events[e.id] and not R.db.journal[e.id])')

 def test_warm_empty_cache_cannot_confirm_missing_or_deleted_event(self):
  c=self.published();c.run(r'native.cache={};OpenCalendar=function()end;R:NativeVerify(e,function(ok,code)done={ok,code}end);advance(15);assert(not done[1] and done[2]=="NATIVE_UNCERTAIN" and R.data.events[e.id] and not R:IsEventDeleted(e.id) and not R.jobs.nativeCache)')

 def test_cached_positive_does_not_confirm_a_rejected_server_change(self):
  c=self.published();c.run(r'OpenCalendar=function()end;NativeSnapshot();CalendarUpdateEvent=function()native.writes=native.writes+1;Notify("CALENDAR_UPDATE_EVENT")end;local edit=R:Copy(e);edit.title="Not applied";R:CommitEvent(edit,function(ok,code)done={ok,code}end);advance(6);assert(done and not done[1] and R.data.events[e.id].title==e.title and native.events[1].title==e.title)')

if __name__=='__main__':unittest.main(verbosity=2)
