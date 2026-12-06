"""Performance safety, background work and organizing layout regressions."""
import unittest
from test_runtime import Client
from test_integration import setup

class Revision14(unittest.TestCase):
 def client(self):
  c=Client();setup(c);return c

 def test_digest_mutation_and_invalid_input_cannot_hit_old_hash(self):
  c=Client();c.run('''R=MortoizesRaidHelper;local v={a="one",nested={x=1}};local first=R:Digest(v);assert(first==R:SHA256(R:Encode(v)));assert(R:Digest(v)==first);v.nested.x=2;assert(R:Digest(v)~=first);v.nested.x=1;assert(R:Digest(v)==first);v.bad=function()end;local hash,why=R:Digest(v);assert(not hash and why=="CODEC_LIMIT")''')

 def test_digest_cache_is_bounded_and_not_persisted(self):
  c=Client();c.run('''R=MortoizesRaidHelper;for i=1,300 do R:Digest({n=i})end;local count=0;for body in pairs(R.digestMemo.values)do count=count+1;assert(#body<=4096)end;assert(count==256 and #R.digestMemo.keys==256);local old=R.digestMemo.next;R:Digest({text=string.rep("x",5000)});assert(old==R.digestMemo.next and not R.db.digestMemo and not R.profile.digestMemo)''')

 def test_digest_cache_keeps_native_change_and_permission_revocation_visible(self):
  c=self.client();c.run('''local info={creator="Leader",title="Raid",description="Human",start=e.start,locked=false};local key=R:NativeRecordKey(info);info.description="External change";assert(R:NativeRecordKey(info)~=key);local before=R.rankFingerprint;GuildControlGetRankName=function(i)return "Renamed "..i end;R:RefreshRoster();assert(R.rankFingerprint~=before and not R:CanOrganize(e,"Member"))''')

 def test_own_event_skips_build_reads_without_public_slots(self):
  c=self.client();c.run('''local reads=0;R.OwnCharacters=function()reads=reads+1;error("unexpected build read")end;R:OwnEvent(e);R:ScheduleReminders();assert(reads==0)''')

 def test_own_event_context_is_scoped_and_public_changes_are_seen(self):
  c=self.client();c.run('''R.data.identities={};R.MainFor=function()end;local reads=0;R.OwnCharacters=function()reads=reads+1;return {{key="mine"}}end;R.data.public[e.id]={slots={{characterKey="mine"}}};local context={};assert(R:OwnEvent(e,context));assert(R:OwnEvent(e,context));assert(reads==1);R.OwnCharacters=function()reads=reads+1;return {}end;assert(not R:OwnEvent(e));assert(reads==2)''')

 def test_reminder_pass_resolves_identity_once_for_many_events(self):
  c=self.client();c.run('''local count=0;R.IdentityFor=function()count=count+1 end;R.data.public={};for i=1,100 do local copy=R:Copy(e);copy.id="event"..i;R.data.events[copy.id]=copy end;R:ScheduleReminders();assert(count==1)''')

 def test_month_refresh_date_work_scales_with_events(self):
  c=self.client();c.run('''for i=1,100 do local copy=R:Copy(e);copy.id="event"..i;R.data.events[copy.id]=copy end;R.profile.view="month";R:OpenCalendar();local count=0;local civil=R.Civil;R.Civil=function(self,...)count=count+1;return civil(self,...)end;R:RefreshCalendar();assert(count<2500,"calendar still performs a day x event scan")''')

 def test_scheduler_caps_callbacks_and_preserves_pending_jobs(self):
  c=Client();c.run('''R=MortoizesRaidHelper;R.jobs={};R.elapsed=0;local ran=0;for i=1,20 do R:Later("work"..i,0,function()assert(R.userActionDepth==0);ran=ran+1 end)end;R.driver:GetScript("OnUpdate")(R.driver,.1);assert(ran==8 and next(R.jobs));for i=1,3 do local fn=R.driver:GetScript("OnUpdate");if fn then fn(R.driver,.1)end end;assert(ran==20 and not next(R.jobs) and not R.driver:GetScript("OnUpdate"))''')

 def test_scheduler_honors_cancelled_or_replaced_ready_callback(self):
  c=Client();c.run('''R=MortoizesRaidHelper;R.jobs={};local old,new=0,0;R:Later("a",0,function()R:Later("b",0,function()new=new+1 end)end);R:Later("b",0,function()old=old+1 end);R.elapsed=0;R.driver:GetScript("OnUpdate")(R.driver,.1);assert(old==0 and new==0);R.driver:GetScript("OnUpdate")(R.driver,.1);assert(new==1)''')

 def test_large_index_is_incremental_and_snapshot_matches_sync_result(self):
  c=self.client();c.run('''for i=1,10 do local s=R:Copy(R.data.signups[e.id].member);s.playerKey="p"..i;R.data.signups[e.id][s.playerKey]=s end;local expected=R:Encode(R:Index());R:StartIndexSnapshot("Member");assert(R.indexBuilds.member and R.jobs["indexBuild:member"] and not R.indexSnapshots);advance(10);local _,snapshot=next(R.indexSnapshots);assert(snapshot and R:Encode(snapshot.index)==expected and not next(R.indexBuilds))''')

 def test_generation_accepts_signup_rows_multiple_returns(self):
  c=self.client();c.run('''local rows=R:SignupRows(e);assert(R:SignupGeneration(rows)==R:SignupGeneration(R:SignupRows(e)))''')

 def test_index_build_stops_when_disabled(self):
  c=self.client();c.run('''for i=1,8 do local s=R:Copy(R.data.signups[e.id].member);s.playerKey="p"..i;R.data.signups[e.id][s.playerKey]=s end;R:StartIndexSnapshot("Member");R.profile.enabled=false;advance(2);assert(not next(R.indexBuilds) and not R.jobs["indexBuild:member"] and not R.indexSnapshots)''')

 def test_index_build_cancels_on_scope_change_without_partial_snapshot(self):
  c=self.client();c.run('''for i=1,8 do local s=R:Copy(R.data.signups[e.id].member);s.playerKey="p"..i;R.data.signups[e.id][s.playerKey]=s end;R:StartIndexSnapshot("Member");R.scope="other";advance(2);assert(not next(R.indexBuilds) and not R.indexSnapshots)''')

 def test_organizing_groups_have_all_actions_above_their_panels(self):
  c=self.client();c.run('''R:OpenCalendar();R.calendarTab="organize";R:RefreshCalendar();local f=R.windows.Calendar;assert(#f.organizeSections==4 and #f.actions==10);for _,b in ipairs(f.actions)do local panel=b:GetParent();assert(b:IsVisible() and b:GetFrameLevel()>panel:GetFrameLevel());local _,_,_,x,y=b:GetPoint();assert(x>=0 and -y+b:GetHeight()<=panel:GetHeight() and x+b:GetWidth()<=panel:GetWidth())end;local framesBefore=#frames;for i=1,20 do R.calendarTab=i%2==0 and "organize" or "signups";R:RefreshCalendar()end;assert(#frames==framesBefore);R.calendarTab="signups";R:RefreshCalendar();assert(not f.body.organizeScroll:IsShown() and f.actions[1]:GetParent()==f.body and f.actions[1]:IsVisible())''')

 def test_short_viewport_uses_scroll_instead_of_overlapping_actions(self):
  c=self.client();c.run('''UIParent:SetSize(800,600);R.profile.view="month";R:OpenCalendar();R.calendarTab="organize";R:RefreshCalendar();local f=R.windows.Calendar;local s=f.body.organizeScroll;assert(s:GetHeight()==f.body:GetHeight());assert(f.body.organizeContent:GetHeight()>s:GetHeight());s:GetScript("OnMouseWheel")(s,-50);assert(s:GetVerticalScroll()>0 and s:GetVerticalScroll()+s:GetHeight()<=f.body.organizeContent:GetHeight())''')

 def test_selected_border_cannot_retain_hover_orange(self):
  c=Client();c.run('''R=MortoizesRaidHelper;local b=R:Button(UIParent,"Tab",0,0,100,function()end);local idle=R:Copy(b.mrhIdleBorder);b:SetBackdropBorderColor(1,.5,0,1);R:ActiveButton(b,true);R:ActiveButton(b,false);local r,g,blue=b:GetBackdropBorderColor();assert(r==idle[1] and g==idle[2] and blue==idle[3]);R:ActiveButton(b,true);b:GetScript("OnLeave")(b);assert(select(1,b:GetBackdropBorderColor())==R.blue[1])''')

 def test_perf_sample_is_optional_bounded_and_restores_methods(self):
  c=Client();c.run('''R=MortoizesRaidHelper;R.jobs={};local original=R.NativeEvent;local frames=0;GetFramerate=function()return 60 end;R:Slash("perf");assert(R.performanceSample and R.NativeEvent~=original);R:NativeEvent("CALENDAR_UPDATE_EVENT_LIST");advance(11);assert(not R.performanceSample and R.NativeEvent==original and not R.jobs.performanceSample);assert(R.lastPerformanceSample.methods.NativeEvent.calls==1);assert(R.windows.Decision.message:GetText():find("FPS min",1,true))''')

 def test_perf_sample_excludes_cooperative_index_waits(self):
  c=self.client();c.run('''R.jobs={};debugprofilestop=function()return R:Now()*1000 end;for i=1,10 do local s=R:Copy(R.data.signups[e.id].member);s.playerKey="p"..i;R.data.signups[e.id][s.playerKey]=s end;R:StartPerformanceSample();R:StartIndexSnapshot("Member");advance(11);local metric=R.lastPerformanceSample.methods.ResumeIndexWork;assert(metric.calls>1 and metric.ms==0)''')

if __name__=='__main__':unittest.main()
