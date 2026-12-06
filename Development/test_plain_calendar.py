"""Marker-free native descriptions, separate MRH bindings, explicit relinking."""
import unittest
from test_runtime import Client

class PlainCalendar(unittest.TestCase):
 def published(self):
  c=Client();c.run(r'R=MortoizesRaidHelper;e=R:NewEvent();e.title="Plain raid";e.description="Only readable raid requirements";R:CommitEvent(e);advance(5);e=R.data.events[e.id];assert(e and e.nativeRecord and native.events[1].description==e.description)');return c

 def test_description_contains_only_user_text(self):
  c=self.published();c.run(r'assert(not R:ReadMarker(native.events[1].description) and not native.events[1].description:find("MRH",1,true));assert(R.db.nativeBindings[e.id].version==3 and R.db.nativeBindings[e.id].key==e.nativeRecord)')

 def test_identical_native_raid_is_not_created_twice(self):
  c=self.published();c.run(r'local second=R:Copy(e);second.id=R:NextID("e");second.revision=0;second.nativeRecord=nil;R:CommitEvent(second,function(ok,code)done={ok,code}end);advance(5);assert(not done[1] and native.writes==1 and #native.events==1 and not R.data.events[second.id])')

 def test_exact_duplicate_blocks_mutation(self):
  c=self.published();c.run(r'local copy=R:Copy(native.events[1]);copy.recordID=999;native.events[2]=copy;R:DeleteEvent(e,function(ok,code)done={ok,code}end);advance(6);assert(not done[1] and #native.events==2 and not native.deletes)')

 def test_metadata_only_edit_does_not_write_calendar(self):
  c=self.published();c.run(r'local edit=R:Copy(e);edit.goal="New goal";R:CommitEvent(edit,function(ok,code)done={ok,code}end);advance(5);assert(done[1] and R.data.events[e.id].goal=="New goal" and native.writes==1 and native.events[1].description==e.description)')

 def test_external_rename_requires_manual_connection(self):
  c=self.published();c.run(r'native.events[1].title="Renamed outside MRH";R:RefreshNativeEvent(e);advance(5);assert(R.data.events[e.id].title=="Plain raid" and R.db.nativeQuarantine[R.scope..":"..e.id] and native.writes==1)')

 def test_manual_connection_preserves_event_identity_and_history(self):
  c=self.published();c.run(r'local full=e.description;R.data.signups[e.id]={member={revision=1,note="KEEP"}};native.events[1].title="Moved outside MRH";native.events[1].start=R:AddMinutes(e.start,1440);NativeSnapshot();CalendarOpenEvent(1,native.events[1].start.day,1);CalendarEventHaveSettingsChanged=function()return false end;local p=R:PreviewOpenNativeRelink(e.id);assert(p.ok and p.data.event.id==e.id);assert(R:ApplyOpenNativeRelink(p.data,function(ok,code)done={ok,code}end).ok);advance(8);assert(done[1] and R.data.events[e.id].title=="Moved outside MRH" and R.data.events[e.id].description==full and R.data.signups[e.id].member.note=="KEEP" and native.writes==1 and #native.events==1)')

 def test_manual_connection_rejects_changed_base(self):
  c=self.published();c.run(r'NativeSnapshot();CalendarOpenEvent(1,e.start.day,1);CalendarEventHaveSettingsChanged=function()return false end;local p=R:PreviewOpenNativeRelink(e.id);assert(p.ok);R.data.events[e.id].revision=R.data.events[e.id].revision+1;assert(not R:ApplyOpenNativeRelink(p.data).ok and native.writes==1)')

 def test_unsaved_native_edit_is_not_discarded(self):
  c=self.published();c.run(r'NativeSnapshot();CalendarOpenEvent(1,e.start.day,1);CalendarEventSetTitle("UNSAVED");CalendarEventHaveSettingsChanged=function()return true end;local p=R:PreviewOpenNativeRelink(e.id);assert(not p.ok and p.errorCode=="NATIVE_UNSAVED_EDITOR" and native.current.title=="UNSAVED" and native.writes==1)')

 def test_legacy_footer_can_be_removed_without_changing_user_text(self):
  c=self.published();c.run(r'native.events[1].description=e.description.."\n"..R:Marker(e,"123456789abc");R.db.nativeBindings[e.id].version=2;R:CommitEvent(R:Copy(e),function(ok,code)done={ok,code}end);advance(6);assert(done[1] and native.events[1].description==e.description and R.data.events[e.id].description==e.description and native.writes==2 and #native.events==1)')

 def test_full_255_bytes_can_be_used_without_technical_reserve(self):
  c=Client();c.run(r'R=MortoizesRaidHelper;e=R:NewEvent();e.title="255 bytes";e.description=string.rep("x",255);R:CommitEvent(e);advance(5);assert(native.events[1].description==e.description and not R.data.events[e.id].calendarDescription and #native.events[1].description==255)')

 def test_native_record_validation_rejects_forged_field_type(self):
  c=self.published();c.run(r'for _,bad in ipairs({false,123,"wrong",string.rep("g",64)})do local copy=R:Copy(e);copy.nativeRecord=bad;local ok,why=R:ValidateEvent(copy);assert(not ok and why=="EVENT_BINDING")end')

 def test_two_clients_use_network_metadata_and_clean_native_record(self):
  c=self.published();header,server=c.run(r'return R:Encode(R:PublicEvent(e)),R:Encode(native.events)');peer=Client('Member');peer.vm.globals().header=header;peer.vm.globals().server=server
  peer.run('R=MortoizesRaidHelper;native.events=R:Decode(server);local e=R:Decode(header);assert(R:HandleMessage("EVENT_COMMIT",e,"GUILD","Leader"));advance(6);assert(R.data.events[e.id] and R.data.events[e.id].nativeRecord==e.nativeRecord and R.data.events[e.id].description==e.description and native.writes==0)')

 def test_original_grm_reader_during_async_add_response_keeps_operation(self):
  from test_ui_revision13 import UIRevision13
  c=Client();c.run('R=MortoizesRaidHelper;e=R:NewEvent();e.title="Async GRM proof"');UIRevision13().grm_reader(c)
  c.run(r'local change=CalendarSetAbsMonth;CalendarSetAbsMonth=function(...)change(...);Notify("CALENDAR_UPDATE_EVENT_LIST")end;local add=CalendarAddEvent;CalendarAddEvent=function()local notifications=native.notifications;native.notifications=false;add();native.notifications=notifications;native.pending=true;R:Later("serverReply",.1,function()Notify("CALENDAR_UPDATE_EVENT_LIST");Notify("CALENDAR_NEW_EVENT",false);native.pending=false;Notify("CALENDAR_ACTION_PENDING",false)end)end;R:CommitEvent(e,function(ok,code)done={ok,code}end);advance(6);assert(done and done[1] and native.writes==1 and R.data.events[e.id] and not R:ReadMarker(native.events[1].description))')

 def test_editing_only_full_description_tail_needs_no_calendar_write(self):
  c=self.published();c.run('local edit=R:Copy(e);edit.description=string.rep("x",900).."one";R:CommitEvent(edit);advance(6);local writes=native.writes;edit=R:Copy(R.data.events[e.id]);edit.description=string.rep("x",900).."two";R:CommitEvent(edit,function(ok,code)done={ok,code}end);advance(6);assert(done[1] and R.data.events[e.id].description==edit.description and native.writes==writes and #native.events[1].description==255)')

 def test_unknown_delegate_requires_native_creator_endorsement(self):
  leader=self.published();leader.run('R.data.policy.roles.organize.characters.member=true;e.organizers[#e.organizers+1]="Member";assert(R:TransferCoordinator(e,"Member").ok);advance(5);e=R.data.events[e.id];assert(e.coordinator=="Member" and native.writes==1)')
  event,server=leader.run('return R:Encode(R:PublicEvent(e)),R:Encode(native.events)');peer=Client('Other');peer.vm.globals().event=event;peer.vm.globals().server=server
  peer.run('R=MortoizesRaidHelper;R.data.policy.roles.organize.characters.member=true;local e=R:Decode(event);native.events=R:Decode(server);assert(not R:HandleMessage("PAGE",{projection="event",event=e},"WHISPER","Member"));advance(3);assert(not R.data.events[e.id]);assert(R:HandleMessage("PAGE",{projection="event",event=e},"WHISPER","Leader"));advance(5);assert(R.data.events[e.id].coordinator=="Member" and native.writes==0)')

 def test_other_member_cannot_forge_a_plain_publication(self):
  from test_integration import saved_plan
  c=Client();saved_plan(c);c.run('local forged=R:Copy(preview.data.snapshot);assert(R:ReceivePublic(forged,"Member"));advance(5);assert(not R.data.public[e.id] and native.writes==1);assert(R:ReceivePublic(forged,"Leader"));advance(5);assert(R.data.public[e.id].publicRevision==1 and native.writes==1)')

 def test_cached_record_key_cannot_authorize_a_different_native_title(self):
  c=self.published();c.run('local forged=R:Copy(e);forged.title="Not in Calendar";forged.revision=forged.revision+1;assert(R:HandleMessage("EVENT_COMMIT",forged,"GUILD","Leader"));advance(5);assert(R.data.events[e.id].title==e.title and native.events[1].title==e.title and native.writes==1)')

 def test_relink_rechecks_native_edits_after_the_preview(self):
  c=self.published();c.run('NativeSnapshot();CalendarOpenEvent(1,e.start.day,1);CalendarEventHaveSettingsChanged=function()return false end;local p=R:PreviewOpenNativeRelink(e.id);assert(p.ok);CalendarEventSetTitle("UNSAVED AFTER PREVIEW");CalendarEventHaveSettingsChanged=function()return true end;R:ApplyOpenNativeRelink(p.data,function(ok,code)done={ok,code}end);assert(done and not done[1] and native.current.title=="UNSAVED AFTER PREVIEW" and R.data.events[e.id].title==e.title and native.writes==1)')

 def test_existing_legacy_record_does_not_get_a_duplicate(self):
  c=self.published();c.run(r'native.events[1].description=e.description.."\n"..R:Marker(e,"123456789abc");local second=R:Copy(e);second.id=R:NextID("e");second.revision=0;second.nativeRecord=nil;R:CommitEvent(second,function(ok,code)done={ok,code}end);advance(6);assert(done and not done[1] and native.writes==1 and #native.events==1)')

 def test_ordinary_user_text_that_mentions_mrh2_is_not_stripped(self):
  c=Client();c.run('R=MortoizesRaidHelper;e=R:NewEvent();e.title="Literal user text";e.description="User notes about MRH2: keep this literal text";R:CommitEvent(e);advance(5);assert(R.data.events[e.id] and native.events[1].description==e.description and R.data.events[e.id].description==e.description)')

if __name__=='__main__':unittest.main(verbosity=2)
