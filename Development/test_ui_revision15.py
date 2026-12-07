"""Member summary, shared public renderer and isolated in-game sample UI."""
import unittest
from test_runtime import Client
from test_integration import setup,saved_plan

class Revision15(unittest.TestCase):
 def client(self):
  c=Client();setup(c);return c

 def own(self):
  c=self.client();c.run('''R.data.identities.leader={playerKey="leader",mainName="Leader",characters={leader=true},revision=1};R.data.signups[e.id].leader=R:Copy(R.data.signups[e.id].member);local s=R.data.signups[e.id].leader;s.playerKey="leader";s.note="Guild-visible text";R:OpenCalendar();R.calendarTab="mine";R:RefreshCalendar()''');return c

 def test_member_summary_shows_specs_note_and_accessible_edit(self):
  c=self.own();c.run('''local f=R.windows.Calendar;local v=f.body.memberView;assert(v.scroll:IsShown() and #v.offers.rows==1);assert(v.status.response:GetText()=="Jövök" and v.offers.rows[1].spec:GetText()=="Holy");assert(v.note.text:GetText()=="Guild-visible text" and v.note.hint:GetText():find("minden",1,true));assert(f.body.text:GetText()=="");assert(f.actions[1]:GetParent()==v.status and f.actions[1]:GetFrameLevel()>v.status:GetFrameLevel());f.actions[1]:GetScript("OnClick")();assert(R.windows.Signup:IsShown() and R.windows.Signup.event.id==e.id)''')

 def test_no_signup_is_not_reported_as_default_coming(self):
  c=self.client();c.run('''R.profile.defaultResponse="yes";R:OpenCalendar();R.calendarTab="mine";R:RefreshCalendar();local v=R.windows.Calendar.body.memberView;assert(v.status.response:GetText()=="Még nem jelentkeztél" and v.offers.empty:GetText()~="")''')

 def test_receipt_uses_latest_operation_and_retains_native_error(self):
  c=self.own();c.run('''R.outbox.old={request={eventID=e.id},state="pending",native="pending",savedAt=1};R.outbox.new={request={eventID=e.id},state="ack",native="NATIVE_UNCERTAIN",savedAt=2};R:RefreshCalendar();local v=R.windows.Calendar.body.memberView;assert(v.status.receipt:GetText()=="Jelentkezés mentve" and v.warning:IsVisible());assert(v.warning.text:GetText():find("Naptár",1,true));R.outbox.new.native="ack";R:RefreshCalendar();assert(not v.warning:IsShown() and v.status.calendar:GetText()=="Naptári válasz mentve")''')

 def test_summary_is_read_only_and_pool_is_stable_across_tabs(self):
  c=self.own();c.run('''local before=R:Encode(R.data.signups[e.id]);R.calendarTab="details";R:RefreshCalendar();R.calendarTab="public";R:RefreshCalendar();R:OpenCompPreview(40);R.windows.CompPreview:Hide();local n=#frames;for i=1,20 do R.calendarTab=({"mine","details","public"})[(i-1)%3+1];R:RefreshCalendar()end;assert(#frames==n and before==R:Encode(R.data.signups[e.id]));R.calendarTab="signups";R:RefreshCalendar();local f=R.windows.Calendar;assert(not f.body.memberView.scroll:IsShown() and not f.body.detailsView.scroll:IsShown() and not f.body.publicEmptyView.scroll:IsShown() and f.actions[1]:GetParent()==f.body)''')

 def test_many_offers_and_long_note_scroll_inside_the_member_view(self):
  c=self.own();c.run('''local s=R.data.signups[e.id].leader;for i=2,20 do s.offers[i]=R:Copy(s.offers[1]);s.offers[i].id="offer"..i end;s.note=string.rep("Line of guild note\\n",10);R:RefreshCalendar();local v=R.windows.Calendar.body.memberView;assert(#v.offers.rows==20 and v.content:GetHeight()>v.scroll:GetHeight());v.scroll:GetScript("OnMouseWheel")(v.scroll,-100);assert(v.scroll:GetVerticalScroll()+v.scroll:GetHeight()<=v.content:GetHeight());s.offers={};R:RefreshCalendar();for _,row in ipairs(v.offers.rows)do assert(not row:IsShown())end;assert(v.offers.empty:GetText()~="")''')

 def test_details_preserve_full_description_without_text_overlays(self):
  c=self.client();c.run('''e.description=string.rep("Full raid rules\\n",60);R:OpenCalendar();R.calendarTab="details";R:RefreshCalendar();local v=R.windows.Calendar.body.detailsView;assert(v.section2.text:GetText()==e.description and R.windows.Calendar.body.text:GetText()=="");assert(v.content:GetHeight()>v.scroll:GetHeight());local _,_,_,_,nextY=v.section3:GetPoint();local _,_,_,_,prevY=v.section2:GetPoint();assert(-nextY>=-prevY+v.section2:GetHeight())''')

 def test_calendar_has_weekdays_selection_and_separate_header_fields(self):
  c=self.client();c.run('''R.profile.view="month";R.calendarDate=R:Copy(e.start);R:OpenCalendar();local f=R.windows.Calendar;assert(#f.weekdays==7 and f.weekdays[1]:GetText()=="H");assert(f.headerMeta[1].value:GetText()==R:DateText(e.start):sub(1,16) and f.headerMeta[3].value:GetText()==e.coordinator);local day;for _,b in ipairs(f.days)do if b.date.day==e.start.day and b.date.month==e.start.month then day=b end end;assert(day and day.mrhSelected);day:GetScript("OnClick")();assert(R.dayFilter==R:Civil(day.date));R.profile.view="list";R:RefreshCalendar();for _,label in ipairs(f.weekdays)do assert(not label:IsShown())end''')

 def test_comp_preview_never_writes_or_sends_real_data(self):
  c=self.client();c.run('''local db=R:Encode(R.db);local signup=R:Encode(R.data.signups);local writes=native.writes;R.Send=function()error("preview transmitted")end;R.NativeWrite=function()error("preview native write")end;R.OpenPremade=function()error("preview changed MRC")end;R:Slash("preview");local f=R.windows.CompPreview;assert(f:IsShown() and f.preview.eventID=="__local_comp_preview" and not R.data.events[f.preview.eventID]);assert(f.notice:GetText():find("MINTAADATOK",1,true));for _,button in ipairs(f.choices)do button:GetScript("OnClick")();assert(f.preview.capacity==button.capacity)end;f.close:GetScript("OnClick")();assert(not f:IsShown() and native.writes==writes and R:Encode(R.db)==db and R:Encode(R.data.signups)==signup)''')

 def test_comp_preview_works_without_guild_or_mrc_or_calendar(self):
  c=Client();c.run('''R=MortoizesRaidHelper;R.scope=nil;R.data=nil;R.NativeReady=function()error("calendar access")end;R.MRCBridge=function()error("MRC access")end;R:OpenCompPreview(10);assert(#R.windows.CompPreview.body.compCards==2 and #R.windows.CompPreview.preview.slots==9)''')

 def test_comp_slots_flags_role_and_class_counts_are_visible(self):
  c=Client();c.run('''R=MortoizesRaidHelper;R:OpenCompPreview(25);local f=R.windows.CompPreview;local b=f.body;local v=b.compView;assert(#b.compCards==5 and v.summary.values[1]:GetText()=="24 / 25");assert(v.summary.values[2]:GetText()=="2" and v.summary.values[3]:GetText()=="5" and v.summary.values[4]:GetText()=="17" and v.summary.values[5]:GetText()=="1");assert(b.compCards[1].rows[1].flags:GetText():find("RL / MT",1,true));assert(b.compCards[2].rows[3].flags:GetText():find("Te / ML",1,true));assert(b.compCards[5].rows[5].name:GetText()=="Szabad hely");local total=0;for _,label in ipairs(v.classes.counts)do total=total+tonumber(label:GetText())end;assert(total==24)''')

 def test_preview_capacity_switch_hides_old_groups_and_keeps_pool_bounded(self):
  c=Client();c.run('''R=MortoizesRaidHelper;R:OpenCompPreview(40);local f=R.windows.CompPreview;local n=#frames;for i=1,10 do R:OpenCompPreview(i%2==0 and 10 or 25)end;assert(#frames==n);for i=3,#f.body.compCards do assert(not f.body.compCards[i]:IsShown())end;assert(f.preview.capacity==10)''')

 def test_real_public_comp_uses_shared_renderer_and_stays_immutable(self):
  c=Client();saved_plan(c);c.run('''assert(R:Publish(e,preview.data).ok);advance(4);local before=R:Encode(R.data.public[e.id]);R:OpenCalendar();R.calendarTab="public";R:RefreshCalendar();local b=R.windows.Calendar.body;assert(b.compView.summary.preview:IsVisible());b.compView.summary.preview:GetScript("OnClick")();assert(R.windows.CompPreview:IsShown());R.windows.CompPreview:Hide();assert(before==R:Encode(R.data.public[e.id]));R.calendarTab="mine";R:RefreshCalendar();assert(not b.compScroll:IsShown() and not b.compHeader:IsVisible())''')

 def test_empty_and_revoked_comp_offer_the_sample_without_showing_old_slots(self):
  c=self.client();c.run('''R:OpenCalendar();R.calendarTab="public";R:RefreshCalendar();local b=R.windows.Calendar.body;assert(b.publicEmptyView.scroll:IsVisible());b.publicEmptyView.section.preview:GetScript("OnClick")();assert(R.windows.CompPreview:IsShown());R.windows.CompPreview:Hide();R.data.public[e.id]={revoked=true,capacity=25,slots={},publicRevision=2};R:RefreshCalendar();assert(b.publicEmptyView.section.message:GetText():find("visszavonták",1,true));assert(not b.compScroll or not b.compScroll:IsShown())''')

 def test_large_profile_font_and_small_viewport_keep_bounds_and_scrolling(self):
  c=self.own();c.run('''ElvUI[1].db.general.fontSize=24;R:ProfileChanged();local f=R.windows.Calendar;local _,_,_,_,y=f.body:GetPoint();assert(-y+f.body:GetHeight()<=f.right:GetHeight());UIParent:SetSize(800,600);R:OpenCompPreview(40);local p=R.windows.CompPreview;assert(p.body:GetHeight()+82<=p:GetHeight());assert(p.body.compContent:GetHeight()>p.body.compScroll:GetHeight());p:Hide();f:SetSize(768,568);R.profile.view="month";R:RefreshCalendar();local _,_,_,_,y=f.body:GetPoint();assert(-y+f.body:GetHeight()<=f.right:GetHeight())''')

 def test_language_changes_update_membership_and_demo_labels(self):
  c=self.own();c.run('''R:OpenCompPreview();assert(R.DocumentationLocale:SetSelection("enUS"));R:ProfileChanged();assert(R.windows.CompPreview.notice:GetText():find("SAMPLE DATA",1,true));R.windows.CompPreview:Hide();R.calendarTab="mine";R:RefreshCalendar();local v=R.windows.Calendar.body.memberView;assert(v.status.response:GetText()=="Coming" and v.note.hint:GetText():find("Every guild",1,true))''')

if __name__=='__main__':unittest.main()
