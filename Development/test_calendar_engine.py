"""Independent server/cache/editor boundaries. These are models, never live proof."""
import re,unittest
from test_runtime import Client,ROOT
from test_integration import setup,saved_plan
from test_ui_revision8 import cold

class CalendarEngineTests(unittest.TestCase):
 def client(self):
  c=Client();setup(c);return c

 def test_server_cache_and_editor_are_independent(self):
  c=self.client();c.run('''CalendarOpenEvent(1,e.start.day,1);local title=native.events[1].title;CalendarEventSetTitle("BUFFER");assert(native.events[1].title==title and native.cache[1].title==title and native.current.title=="BUFFER");CalendarCloseEvent();assert(not native.current and native.events[1].title==title)''')

 def test_false_update_ack_cannot_commit_buffer_only_data(self):
  c=self.client();c.run('''CalendarUpdateEvent=function()native.writes=native.writes+1;Notify("CALENDAR_UPDATE_EVENT")end;local edit=R:Copy(e);edit.title="BUFFER ONLY";local writes=native.writes;R:CommitEvent(edit,function(ok,code)done={ok,code}end);advance(5);assert(done and not done[1] and done[2]=="NATIVE_NOT_APPLIED");assert(native.writes==writes+1 and native.events[1].title==e.title and R.data.events[e.id].title==e.title and R.db.journal[e.id].uncertain)''')

 def test_false_create_ack_never_creates_public_event_or_retries_add(self):
  c=Client();c.run('''R=MortoizesRaidHelper;CalendarAddEvent=function()native.writes=native.writes+1;Notify("CALENDAR_NEW_EVENT",false);Notify("CALENDAR_UPDATE_EVENT_LIST")end;e=R:NewEvent();e.title="No server event";R:CommitEvent(e,function(ok,code)done={ok,code}end);advance(15);assert(done and not done[1] and native.writes==1 and #native.events==0 and not R.data.events[e.id]);R:CommitEvent(e);advance(15);assert(native.writes==1 and R.db.localEventDrafts[e.id])''')

 def test_unrelated_list_with_cold_cache_never_creates_delete_fence(self):
  c=self.client();cold(c);c.run('''native.dropRefresh=true;R:RefreshNativeEvent(e,function(ok,code)done={ok,code}end);Notify("CALENDAR_UPDATE_EVENT_LIST");advance(1);assert(done and not done[1] and done[2]=="NATIVE_MISSING_UNCONFIRMED");assert(#native.events==1 and not R:IsEventDeleted(e.id) and R.data.events[e.id] and R.db.nativeQuarantine[R.scope..":"..e.id])''')

 def test_missing_preserves_history_and_local_hide_is_reversible(self):
  c=Client();saved_plan(c);c.run('''native.events={};local writes=native.writes;R:RefreshNativeEvent(e);advance(3);assert(not R:IsEventDeleted(e.id) and R.data.signups[e.id].member and M:ManagementSettings().premades[planID]);assert(R:HideMissingLocally(e.id,true).ok and #R:EventList()==0);assert(R:HideMissingLocally(e.id,false).ok and #R:EventList()==1 and native.writes==writes)''')

 def test_pending_blocks_create_until_new_user_click(self):
  c=Client();c.run('''R=MortoizesRaidHelper;native.pending=true;native.autoSubmitClicks=false;e=R:NewEvent();e.title="Pending";R:CommitEvent(e);advance(2);assert(native.writes==0 and R.nativeActive.phase=="waitingAPI");native.pending=false;R:Later("pendingEvent",.1,function()Notify("CALENDAR_ACTION_PENDING")end);advance(2);assert(native.writes==0 and R.windows.NativeCommit:IsShown());R.windows.NativeCommit.confirm:GetScript("OnClick")();advance(3);assert(native.writes==1 and R.data.events[e.id])''')

 def test_pending_blocks_update_and_has_bounded_timeout(self):
  c=self.client();c.run('''local writes=native.writes;native.pending=true;local edit=R:Copy(e);edit.title="Busy";R:CommitEvent(edit,function(ok,code)done={ok,code}end);advance(15);assert(done and not done[1] and done[2]=="NATIVE_PENDING" and native.writes==writes and not R.db.journal[e.id] and not R.jobs.nativePending)''')

 def test_missing_required_api_does_not_submit(self):
  c=Client();c.run('''R=MortoizesRaidHelper;CalendarEventSetRepeatOption=nil;e=R:NewEvent();e.title="Unavailable";R:CommitEvent(e,function(ok,code)done={ok,code}end);assert(done and not done[1] and done[2]=="NATIVE_MISSING" and native.writes==0)''')

 def test_setter_exception_is_not_swallowed_as_success(self):
  c=Client();c.run('''R=MortoizesRaidHelper;CalendarEventSetTime=function()error("synthetic setter failure")end;e=R:NewEvent();e.title="Setter";R:CommitEvent(e,function(ok,code)done={ok,code}end);assert(done and not done[1] and native.writes==0 and not R.data.events[e.id])''')

 def test_load_and_absolute_month_bootstrap(self):
  c=Client();c.run('''R=MortoizesRaidHelper;R.nativeLoadAttempted=nil;local loads=0;IsAddOnLoaded=function()return false end;LoadAddOn=function(name)assert(name=="Blizzard_Calendar");loads=loads+1 end;assert(R:NativeReady() and loads==1);CalendarSetAbsMonth(6,2025);e=R:NewEvent();e.title="Absolute date";R:CommitEvent(e);advance(3);assert(R.data.events[e.id] and native.events[1].start.year==e.start.year and native.events[1].start.month==e.start.month);assert(native.month==6 and native.year==2025)''')

 def test_dates_cross_year_and_leap_day(self):
  for date in ['2027-01-02 20:00','2028-02-29 20:00']:
   c=Client();c.vm.globals().dateText=date;c.run('''R=MortoizesRaidHelper;e=R:NewEvent();e.title="Future date";e.start=R:ParseDate(dateText);e.invite=R:AddMinutes(e.start,-30);e.deadline=R:AddMinutes(e.start,-60);R:CommitEvent(e);advance(3);assert(R.data.events[e.id] and R:DateText(native.events[1].start):sub(1,16)==dateText)''')

 def test_close_releases_context_and_late_events_do_not_repeat_callback(self):
  c=self.client();c.run('''local count=0;R:NativeVerify(e,function(ok)assert(ok);count=count+1 end);advance(3);assert(count==1 and not native.current and not R.nativeSession);Notify("CALENDAR_OPEN_EVENT");Notify("CALENDAR_NEW_EVENT",false);Notify("CALENDAR_UPDATE_EVENT_LIST");advance(3);assert(count==1)''')

 def test_foreign_close_cancels_prepared_mutation(self):
  c=self.client();c.run('''native.autoSubmitClicks=false;local edit=R:Copy(e);edit.goal="Changed";R:CommitEvent(edit,function(ok,code)done={ok,code}end);advance(2);local writes=native.writes;CalendarCloseEvent();assert(done and not done[1] and done[2]=="NATIVE_EVENT_CHANGED");advance(3);assert(native.writes==writes)''')

 def test_list_change_invalidates_prepared_locator(self):
  c=self.client();c.run('''native.autoSubmitClicks=false;R:DeleteEvent(e,function(ok,code)done={ok,code}end);advance(2);Notify("CALENDAR_UPDATE_EVENT_LIST");R.windows.NativeCommit.confirm:GetScript("OnClick")();advance(2);assert(done and not done[1] and native.deletes==nil and #native.events==1)''')

 def test_double_submit_has_single_server_write(self):
  c=Client();c.run('''R=MortoizesRaidHelper;e=R:NewEvent();e.title="One raid";R:CommitEvent(e);R:CommitEvent(e,function(ok,code)duplicate={ok,code}end);advance(4);assert(#native.events==1 and native.writes==1 and duplicate and not duplicate[1])''')

 def test_partial_readback_never_confirms_update(self):
  for field in ['locked','repeatOption','textureID','autoApprove']:
   c=self.client();c.vm.globals().field=field;c.run('''local update=CalendarUpdateEvent;CalendarUpdateEvent=function()update();local s=native.events[1];if field=="locked" or field=="autoApprove" then s[field]=not s[field] else s[field]=(s[field] or 0)+1 end end;local edit=R:Copy(e);edit.title="Partial";R:CommitEvent(edit,function(ok,code)done={ok,code}end);advance(15);assert(done and not done[1] and R.data.events[e.id].title==e.title and R.db.journal[e.id].uncertain)''')

 def test_server_rejection_does_not_become_public_commit(self):
  c=Client();c.run('''R=MortoizesRaidHelper;native.rejectCode="TEST_REJECTION";e=R:NewEvent();e.title="Rejected";R:CommitEvent(e,function(ok,code)done={ok,code}end);advance(2);assert(done and not done[1] and done[2]=="NATIVE_SERVER_TEST_REJECTION" and not R.data.events[e.id] and R.db.localEventDrafts[e.id])''')

 def test_create_defaults_and_all_fields_are_read_back(self):
  c=self.client();c.run('''assert(native.events[1].repeatOption==1 and not native.events[1].autoApprove and native.events[1].textureID==2);assert(R.db.nativeBindings[e.id].version==3 and #R.db.nativeBindings[e.id].key==64 and not R:ReadMarker(native.events[1].description) and R.db.nativeOperations[e.id].status=="VERIFIED")''')

 def test_marker_parser_rejects_duplicate_and_invalid_tokens(self):
  c=self.client();c.run('''local marker=R:Marker(e);assert(R:ReadMarker(marker).version==2);assert(not R:ReadMarker(marker.."\\n"..marker));assert(not R:ReadMarker(marker:gsub(":1:",":999999999999999:",1)));local old="[MRH1:"..e.id..":Leader:1:0:-]";assert(R:ReadMarker(old).version==1)''')

 def test_supplied_gc_hook_preserves_new_marker(self):
  c=self.client();path=ROOT.parents[1]/'BACKUP/GroupCalendar/GC5ScheduleLib.lua'
  if not path.is_file():self.skipTest('Local GroupCalendar reference not present')
  text=path.read_text(encoding='utf-8-sig')
  c.run('GroupCalendar={_WoWCalendar={}}')
  for symbol in ['GroupCalendar._WoWCalendar:ProcessTitle','GroupCalendar._WoWCalendar:ProcessDescription']:
   code=re.search(r'^function '+re.escape(symbol)+r'.*?^end\s*$',text,re.M|re.S)[0];c.vm.execute(code)
  c.run('''local g=GroupCalendar._WoWCalendar;local value=g:ProcessDescription(native.events[1].description);assert(value==native.events[1].description and not R:ReadMarker(value));assert(g:ProcessTitle("Cancelled: ICC")=="Cancelled: ICC");local old=g:ProcessDescription("Human\\n[MRH1:"..e.id..":Leader:1:0:-]");assert(not R:ReadMarker(old) and g.DescriptionTag)''')

 def test_legacy_gc_public_tag_getter_is_read_only_compatible(self):
  c=self.client();c.run('''local raw=CalendarGetEventInfo;CalendarGetEventInfo=function()local values={raw()};values[2]="Human";return unpack(values)end;CalendarGetEventDescriptionTag=function()return "MRH1:"..e.id..":Leader:1:0:-"end;CalendarOpenEvent(1,e.start.day,1);assert(R:NativeInfo().marker.version==1)''')

 def test_unknown_create_recovers_one_existing_event_without_second_add(self):
  c=Client();c.run('''R=MortoizesRaidHelper;native.notifications=false;e=R:NewEvent();e.title="Unknown";R:CommitEvent(e);advance(15);assert(R.db.journal[e.id].uncertain and #native.events==1);native.notifications=true;R:RecoverNative(e.id,function(ok)done=ok end);advance(4);assert(done and R.data.events[e.id] and native.writes==1 and not R.db.journal[e.id])''')

 def test_unknown_create_with_no_match_keeps_journal(self):
  c=Client();c.run('''R=MortoizesRaidHelper;e=R:NewEvent();e.title="Legacy unknown";R.db.journal[e.id]={kind="create",event=R:Copy(e),phase="submitted",uncertain=true,legacy=true};R:RecoverNative(e.id,function(ok,code)done={ok,code}end);advance(3);assert(not done[1] and done[2]=="NATIVE_MISSING_UNCONFIRMED" and R.db.journal[e.id] and native.writes==0)''')

 def test_delete_uses_explicit_intent_and_no_invite_remove_fallback(self):
  c=self.client();c.run('''local inviteCalls=0;CalendarContextInviteRemove=function()inviteCalls=inviteCalls+1 end;native.errors=true;R:DeleteEvent(e,function(ok)done=ok end);advance(15);assert(not done and #native.events==1 and not R:IsEventDeleted(e.id) and inviteCalls==0)''')

 def test_optimistic_deleted_cache_is_not_server_deletion(self):
  c=self.client();c.run('''CalendarContextEventRemove=function()native.writes=native.writes+1;native.cache={};Notify("CALENDAR_UPDATE_EVENT_LIST")end;R:DeleteEvent(e,function(ok,code)done={ok,code}end);advance(4);assert(done and not done[1] and done[2]=="NATIVE_EVENT_STILL_EXISTS" and #native.events==1 and not R:IsEventDeleted(e.id))''')

 def test_native_remove_permission_is_separate_from_officer_admin(self):
  c=self.client();c.run('''CalendarContextEventCanEdit=function()return false end;R:DeleteEvent(e,function(ok,code)done={ok,code}end);advance(3);assert(R:Admin() and done and not done[1] and done[2]=="NATIVE_REMOVE_RIGHT" and #native.events==1 and not native.deletes)''')

 def test_v1_migration_preserves_data_and_quarantines_legacy_delete(self):
  c=self.client();c.run('''local db=R:Copy(R.db);db.schemaVersion=1;db.nativeBindings=nil;db.nativeOperations=nil;db.nativeQuarantine=nil;db.nativeTrace=nil;db.nativeHidden=nil;db.localEventDrafts.saved={scope=R.scope,title="KEEP",waitlist=false};db.organizerPrivate[e.id]={draft={note="PRIVATE"}};db.guilds[R.scope].tombstones[e.id]={kind="delete",epoch=1,revision=2};local writes=native.writes;assert(R:Init(db,{schemaVersion=1,profile={sound=false}}));assert(db.schemaVersion==2 and db.legacyCalendarV1.account.schemaVersion==1 and not R.profile.sound and not db.localEventDrafts.saved.waitlist and db.organizerPrivate[e.id].draft.note=="PRIVATE");assert(db.nativeQuarantine[R.scope..":"..e.id].reason=="LEGACY_DELETE");advance(2);assert(native.writes==writes)''')

 def test_future_schema_is_untouched(self):
  c=Client();c.run('''local db={schemaVersion=3,secret="KEEP"};assert(not MortoizesRaidHelper:Init(db,{}));assert(db.secret=="KEEP" and not db.guilds and not db.legacyCalendarV1)''')

 def test_restore_existing_native_raid_uses_update_and_new_binding_epoch(self):
  c=self.client();c.run('''R.data.tombstones[e.id]={kind="delete",epoch=e.epoch,revision=e.revision+1};R.db.nativeQuarantine[R.scope..":"..e.id]={scope=R.scope,eventID=e.id,reason="LEGACY_DELETE"};local count=#native.events;local writes=native.writes;R:PreviewNativeRestore(e.id,function(result)preview=result end);advance(3);assert(preview.ok);assert(R:RestoreNativeEvent(preview.data,function(ok,code)done={ok,code}end).ok);advance(4);assert(done and done[1] and #native.events==count and native.writes==writes and not R:IsEventDeleted(e.id));local restored=R.data.events[e.id];assert(restored.epoch==e.epoch+1 and restored.bindingEpoch==2 and R.db.nativeBindings[e.id].bindingEpoch==2 and not R:ReadMarker(native.events[1].description))''')

 def test_signup_only_index_difference_requests_signup_projection(self):
  c=self.client();c.run('''local header=R:Index()[1];assert(header.signupGeneration and #header.signupGeneration==64);R.data.signups[e.id]={};local requests={};R.Send=function(_,kind,data)if kind=="GET" then requests[#requests+1]=data.projection end;return true end;R:HandleMessage("INDEX",{index={header}},"WHISPER","Member");assert(requests[1]=="signups" and R.data.events[e.id].revision==header.revision)''')

 def test_public_only_index_difference_requests_public_projection(self):
  c=self.client();c.run('''local h=R:Index()[1];h.publicRevision=1;h.publicDigest=string.rep("a",64);local requested;R.Send=function(_,kind,data)if kind=="GET" then requested=data.projection end;return true end;assert(R:HandleMessage("INDEX",{index={h}},"WHISPER","Member"));assert(requested=="public")''')

 def test_signup_generation_is_canonical_under_order_changes(self):
  c=self.client();c.run('''local first=R:SignupRows(e);local other=R:Copy(first[1]);other.playerKey="other";other.mainName="Other";local a={first[1],other};local b={other,first[1]};assert(R:SignupGeneration(a)==R:SignupGeneration(b));other.note="changed";assert(R:SignupGeneration(a)~=R:SignupGeneration(first))''')

 def test_protocol_two_rejects_legacy_packets_without_mutation(self):
  c=self.client();c.run('''assert(R.protocolVersion==2 and R.prefix=="MRH2");local before=R:Digest(R.data);assert(not R:ReceivePacket("MRH1","1|invalid","GUILD","Leader"));assert(R:Digest(R.data)==before)''')

 def test_recovery_and_diagnostics_are_reachable_and_reused(self):
  c=self.client();c.run('''native.events={};R:RefreshNativeEvent(e);advance(3);R:Slash("recovery");local f=R.windows.Recovery;assert(f and f:IsShown() and f.id==e.id and f.check and f.restore and f.hideLocal);f.hideLocal:GetScript("OnClick")();assert(#R:EventList()==0);R:Slash("debug");local d=R.windows.NativeDiagnostics;assert(d:IsShown() and d.text:GetText():find("MRH "..R.version,1,true));local count=#frames;for i=1,3 do R:OpenNativeDiagnostics()end;assert(#frames==count)''')

 def test_trace_is_bounded_and_contains_no_event_or_signup_text(self):
  c=self.client();c.run('''for i=1,180 do R:NativeTrace("fixture","TEST")end;assert(#R.db.nativeTrace==120);local text=R:Encode(R.db.nativeTrace,65536);assert(text and not text:find("ICC 25",1,true) and not text:find("GUILD NOTE",1,true) and not text:find("PRIVATE",1,true))''')

 def test_comp_and_native_outage_do_not_gate_own_signup(self):
  c=self.client();c.run('''native.errors=true;R.db.authority[e.id].verified=false;assert(R:HandleMessage("OWN_REQUEST",request,"GUILD","Member"));assert(R.data.signups[e.id].member.response=="yes" and #R:CandidateSnapshot(e.id).data.candidates==1 and not R.data.public[e.id])''')

 def test_index_snapshot_requests_pages_and_does_not_truncate_at_100(self):
  c=self.client();c.run('''for i=1,125 do local copy=R:Copy(e);copy.id=string.format("extra%03d",i);R.data.events[copy.id]=copy end;local pages={};R.Send=function(_,kind,data)if kind=="INDEX" then pages[#pages+1]=R:Copy(data)end;return true end;R:StartIndexSnapshot("Member");advance(10);assert(#pages==1 and pages[1].pages==7);local id=pages[1].snapshot;for _,event in pairs(R.data.events)do event.revision=99 end;for i=2,7 do assert(R:HandleMessage("INDEX_NEXT",{snapshot=id,page=i},"WHISPER","Member"))end;local count=0;for _,page in ipairs(pages)do for _,header in ipairs(page.index)do count=count+1;assert(header.revision==1)end end;assert(count==126);assert(not R:HandleMessage("INDEX_NEXT",{snapshot=id,page=2},"WHISPER","Other"))''')

 def test_index_snapshot_expires_without_persistent_poll(self):
  c=self.client();c.run('''local id;R.Send=function(_,kind,data)if kind=="INDEX"then id=data.snapshot end;return true end;R:StartIndexSnapshot("Member");advance(122);assert(not R.indexSnapshots[id] and not R.jobs["indexSnapshot:"..id]);assert(not R:SendIndexPage(id,1,"Member"))''')

 def test_index_legacy_delete_quarantine_is_not_propagated(self):
  c=self.client();c.run('''R.data.tombstones[e.id]={kind="delete",epoch=e.epoch,revision=2};R.db.nativeOperations[e.id]=nil;assert(#R:Index()==0 and R.data.events[e.id]);R.db.nativeOperations[e.id]={scope=R.scope,kind="delete",status="VERIFIED",pendingCleared=true,epoch=e.epoch,bindingEpoch=1,operationID="verified-explicit-remove"};local index=R:Index();assert(#index==1 and index[1].deleted)''')

 def test_index_rejects_malformed_projection_generation(self):
  c=self.client();c.run('''local header=R:Index()[1];header.signupGeneration="bad";assert(not R:HandleMessage("INDEX",{index={header}},"WHISPER","Member"))''')

 def test_foreign_context_is_preserved_instead_of_closed(self):
  c=self.client();c.run('''hooksecurefunc=function(name,hook)local original=_G[name];_G[name]=function(...)local result={original(...)};hook(...);return unpack(result)end end;R:NativeInstallObservers();native.autoSubmitClicks=false;local edit=R:Copy(e);edit.goal="Waiting";R:CommitEvent(edit,function(ok,code)done={ok,code}end);advance(2);local other=R:Copy(native.events[1]);other.recordID=999;other.title="Foreign";native.events[2]=other;NativeSnapshot();CalendarOpenEvent(1,e.start.day,2);assert(done and not done[1] and native.current.recordID==999 and not R.nativeActive);advance(3);assert(native.writes==1 and native.events[1].title==e.title)''')

 def test_original_framexml_new_event_is_success_not_form_ready(self):
  c=self.client();reference=ROOT/'Development/References/Blizzard_Calendar_335.lua'
  if not reference.is_file():self.skipTest('Local original FrameXML reference not present')
  text=reference.read_text(encoding='utf-8-sig')
  c.vm.execute(re.search(r'^function CalendarCreateEventFrame_OnEvent\(.*?^end\s*$',text,re.M|re.S)[0])
  c.run('''CalendarCreateEventFrame=CreateFrame("Frame",nil,UIParent);local f=CalendarCreateEventFrame;local hidden=0;CalendarFrame_HideEventFrame=function(frame)hidden=hidden+1;frame:Hide()end;f:Show();CalendarCreateEventFrame_OnEvent(f,"CALENDAR_NEW_EVENT",true);assert(f:IsShown() and hidden==0);CalendarCreateEventFrame_OnEvent(f,"CALENDAR_NEW_EVENT",false);assert(not f:IsShown() and hidden==1 and native.writes==1)''')

 def test_two_clients_restore_and_replayed_old_delete(self):
  leader=self.client();leader.run('''R.data.tombstones[e.id]={kind="delete",epoch=e.epoch,revision=2};R:PreviewNativeRestore(e.id,function(r)p=r end);advance(3);assert(R:RestoreNativeEvent(p.data).ok);advance(4)''')
  current,server,previous=leader.run('return R:Encode(R:PublicEvent(R.data.events[e.id])),R:Encode(native.events),R:Encode(e)')
  peer=Client('Member');peer.vm.globals().currentBytes=current;peer.vm.globals().serverBytes=server;peer.vm.globals().previousBytes=previous
  peer.run('''R=MortoizesRaidHelper;local previous=R:Decode(previousBytes);local current=R:Decode(currentBytes);R.data.events[previous.id]=previous;R.data.tombstones[previous.id]={kind="delete",epoch=previous.epoch,revision=2};native.events=R:Decode(serverBytes);assert(R:HandleMessage("EVENT_RESTORE",{event=current},"GUILD","Leader"));advance(4);assert(not R:IsEventDeleted(current.id) and R.data.events[current.id].epoch==current.epoch and native.writes==0);previous.revision=50;local proof={scope=R.scope,kind="delete",status="VERIFIED",epoch=previous.epoch,bindingEpoch=1,operationID="old-delete"};assert(not R:HandleMessage("EVENT_DELETE",{event=previous,proof=proof},"GUILD","Leader"));assert(not R:IsEventDeleted(current.id))''')

 def test_public_payload_never_contains_native_trace_or_v1_backup(self):
  c=self.client();c.run('''R.db.legacyCalendarV1={account={privateNote="PRIVATE_BACKUP"}};R.db.nativeTrace={{action="PRIVATE_TRACE"}};local text=R:Encode(R:PublicEvent(e));assert(not text:find("PRIVATE",1,true));local index=R:Encode(R:Index());assert(not index:find("PRIVATE",1,true))''')

 def test_new_buffer_defaults_must_match_even_if_setter_is_silent(self):
  c=Client();c.run('''R=MortoizesRaidHelper;local create=CalendarNewGuildEvent;CalendarNewGuildEvent=function()create();native.current.repeatOption=2 end;CalendarEventSetRepeatOption=function()end;e=R:NewEvent();e.title="Wrong repeat";R:CommitEvent(e,function(ok,code)done={ok,code}end);assert(done and not done[1] and done[2]=="NATIVE_PREPARE_FAILED" and native.writes==0)''')

 def test_missing_delete_ack_and_unready_cache_cannot_confirm_deletion(self):
  c=self.client();c.run('''CalendarContextEventRemove=function()native.writes=native.writes+1;native.cache={};Notify("CALENDAR_UPDATE_EVENT_LIST")end;OpenCalendar=function()native.cache={};Notify("CALENDAR_UPDATE_EVENT_LIST")end;R:DeleteEvent(e,function(ok,code)done={ok,code}end);advance(4);assert(done and not done[1] and #native.events==1 and not R:IsEventDeleted(e.id))''')

 def test_lost_all_delete_receipts_preserves_uncertain_journal(self):
  c=self.client();c.run('''native.autoSubmitClicks=false;R:DeleteEvent(e);advance(2);native.notifications=false;R.windows.NativeCommit.confirm:GetScript("OnClick")();advance(15);native.notifications=true;R:RecoverNative(e.id,function(ok,code)done={ok,code}end);advance(3);assert(done and not done[1] and done[2]=="NATIVE_MISSING_UNCONFIRMED" and not R:IsEventDeleted(e.id) and R.db.journal[e.id].uncertain and #native.events==0)''')

 def test_binding_epoch_validation_is_fail_closed(self):
  c=self.client();c.run('''local invalid=R:Copy(e);invalid.bindingEpoch="invalid";local ok,why=R:ValidateEvent(invalid,true);assert(not ok and why=="EVENT_BINDING");local authority=R.db.authority[e.id];invalid=R:Copy(e);invalid.bindingEpoch=2;R:FreshAuthority(invalid,function(valid)done=valid end);advance(3);assert(not done and R.data.events[e.id].bindingEpoch==1)''')

 def test_similar_raid_on_another_day_is_a_separate_native_record(self):
  c=self.client();c.run('''local duplicate=R:Copy(native.events[1]);duplicate.start=R:AddMinutes(duplicate.start,2*1440);duplicate.recordID=999;native.events[2]=duplicate;R:DeleteEvent(e,function(ok,code)done={ok,code}end);advance(4);assert(done and done[1] and #native.events==1 and native.events[1].recordID==999 and native.deletes==1)''')

 def test_revision_change_after_submit_never_overwrites_accepted_metadata(self):
  c=self.client();c.run('''local update=CalendarUpdateEvent;CalendarUpdateEvent=function()update();R.data.events[e.id].revision=R.data.events[e.id].revision+1 end;local edit=R:Copy(e);edit.title="Submitted";R:CommitEvent(edit,function(ok,code)done={ok,code}end);advance(5);assert(done and not done[1] and done[2]=="CONFLICT" and R.data.events[e.id].title==e.title and native.events[1].title=="Submitted" and R.db.journal[e.id]);R:RecoverNative(e.id,function(ok,code)recovered={ok,code}end);advance(4);assert(not recovered[1] and recovered[2]=="CONFLICT" and R.db.journal[e.id])''')

 def test_permission_loss_after_submit_is_not_public_commit(self):
  c=self.client();c.run('''local update=CalendarUpdateEvent;CalendarUpdateEvent=function()update();R.data.policy.roles.announce.ranks={};R.data.policy.roles.organize.ranks={}end;local edit=R:Copy(e);edit.title="Submitted";R:CommitEvent(edit,function(ok,code)done={ok,code}end);advance(5);assert(done and not done[1] and done[2]=="MRH_ORGANIZE_RIGHT" and R.data.events[e.id].title==e.title and R.db.journal[e.id])''')

 def test_local_hiding_does_not_hide_headers_from_guild_sync(self):
  c=self.client();c.run('''R.db.nativeQuarantine[R.scope..":"..e.id]={scope=R.scope,eventID=e.id,reason="NATIVE_MISSING_UNCONFIRMED"};assert(R:HideMissingLocally(e.id,true).ok);assert(#R:EventList()==0 and #R:Index()==1 and R:Index()[1].id==e.id)''')

 def test_unready_server_clock_does_not_construct_broken_editor(self):
  c=Client();c.run('''R=MortoizesRaidHelper;local saved=R:NewEvent();saved.title="Saved";CalendarGetDate=function()return nil end;local draft,why=R:NewEvent();assert(not draft and why=="NATIVE_NOT_READY");local result=R:OpenEventEditor();assert(not result.ok and not R.windows.Event);R:NativeWrite("create",saved,function(ok,code)done={ok,code}end);assert(done and not done[1] and done[2]=="NATIVE_NOT_READY" and native.writes==0)''')

 def test_resolved_missing_record_leaves_recovery_list(self):
  c=self.client();c.run('''R.db.nativeQuarantine[R.scope..":"..e.id]={scope=R.scope,eventID=e.id,reason="NATIVE_MISSING_UNCONFIRMED"};R:OpenCalendarRecovery();local f=R.windows.Recovery;R:RefreshNativeEvent(e);advance(4);R:RefreshCalendarRecovery(f);assert(not f.id and f.check.disabled and f.message:GetText():find("Nincs bizonytalan",1,true))''')

 def test_cold_month_query_failure_does_not_prevent_initialization(self):
  c=Client();c.run('''R=MortoizesRaidHelper;local get,set=CalendarGetMonth,CalendarSetAbsMonth;local initialized=false;CalendarGetMonth=function(offset)if not initialized then error("cold month")end;return get(offset)end;CalendarSetAbsMonth=function(month,year)initialized=true;set(month,year)end;e=R:NewEvent();e.title="Cold month";R:CommitEvent(e,function(ok,code)done={ok,code}end);advance(4);assert(done and done[1] and native.writes==1 and R.data.events[e.id])''')

 def test_invalid_prior_month_is_not_restored(self):
  c=Client();c.run('''R=MortoizesRaidHelper;local get,set=CalendarGetMonth,CalendarSetAbsMonth;local initialized=false;CalendarGetMonth=function(offset)if not initialized then return 0,0 end;return get(offset)end;CalendarSetAbsMonth=function(month,year)assert(month>=1 and month<=12 and year>=2004);initialized=true;set(month,year)end;e=R:NewEvent();e.title="No prior view";R:CommitEvent(e,function(ok)done=ok end);advance(4);assert(done and native.writes==1 and not R.nativeActive)''')

 def test_unowned_hidden_native_selection_is_preserved(self):
  c=Client();c.run('''R=MortoizesRaidHelper;local original=R:NewEvent();native.events={{title="Foreign editor",description="",creator="Leader",start=R:Copy(original.start),eventType=1,textureID=2}};NativeSnapshot();CalendarOpenEvent(1,original.start.day,1);local draft=R:NewEvent();draft.title="New raid";R:CommitEvent(draft,function(ok,code)done={ok,code}end);assert(done and not done[1] and done[2]=="NATIVE_BUSY" and native.current.title=="Foreign editor" and native.writes==0);CalendarCloseEvent();R:CommitEvent(draft);advance(4);assert(R.data.events[draft.id] and #native.events==2 and native.writes==1)''')

 def test_diagnostics_distinguish_successful_api_calls_from_errors(self):
  c=Client();c.run('''R=MortoizesRaidHelper;MRH_TEST_OK=function()return nil end;assert(R:NativeCall("MRH_TEST_OK"));assert(R.db.nativeTrace[#R.db.nativeTrace].code==nil);MRH_TEST_FAIL=function()error("synthetic failure")end;local ok=R:NativeCall("MRH_TEST_FAIL");assert(not ok and R.db.nativeTrace[#R.db.nativeTrace].code=="NATIVE_API_ERROR")''')

if __name__=='__main__':unittest.main(verbosity=2)
