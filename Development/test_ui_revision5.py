"""Client feedback: check state, multiline, publication feedback, accessible drafts."""
import unittest
from test_runtime import Client

class UIRevision5(unittest.TestCase):
 def editor(self):
  c=Client();c.run('R=MortoizesRaidHelper;R:OpenCalendar();R:OpenEventEditor();f=R.windows.Event;f.repeatCount=1;f.fields.title:SetText("ICC10 learning")');return c

 def test_waitlist_mouse_toggle_persists_false_and_true(self):
  c=self.editor();c.run('''assert(f.waitlist:GetChecked() and f.waitlist.mrhWidget.check:IsShown());assert(R.DocumentationLocale:SetSelection("enUS"));R:ProfileChanged();assert(f.waitlist.label:GetText()=="Allow waitlist");assert(R.DocumentationLocale:SetSelection("huHU"));R:ProfileChanged();assert(f.waitlist.label:GetText()=="Várólista engedélyezve");f.waitlist:GetScript("OnMouseUp")();assert(f.working.waitlist==false and not f.waitlist:GetChecked());f.saveLocal();local draft=R.db.localEventDrafts[f.working.id];assert(draft.waitlist==false);f.dirty=nil;f:Hide();R:OpenEventEditor(draft);assert(not f.waitlist:GetChecked());f.waitlist:GetScript("OnMouseUp")();assert(f.working.waitlist==true);f.submit:GetScript("OnClick")();assert(R.windows.Decision.message:GetText():find("Engedélyezve",1,true));R.windows.Decision.actions[1]:GetScript("OnClick")();advance(5);assert(R.data.events[f.working.id].waitlist==true)''')

 def test_invalid_screenshot_end_is_visible_and_correction_announces_once(self):
  c=self.editor();c.run('''f.raw.start="2026-12-02 19:30";f.raw.invite="2026-12-02 19:00";f.raw.deadline="2026-12-02 18:30";f.raw.finish="2026-12-02 12:00";R:SubmitEventEditor(f);local dialog=R.windows.Decision;assert(dialog:IsShown() and dialog.title:GetText()=="Az esemény nincs meghirdetve");assert(dialog.message:GetText():find("12:00",1,true) and f.footer:GetText():find("befejezés",1,true));assert(native.writes==0);dialog.actions[1]:GetScript("OnClick")();local p=R.windows.DatePicker;assert(p:IsShown());p.selected=R:AddMinutes(R:ParseDate(f.raw.start),150);R:ApplyDatePicker();R:SubmitEventEditor(f);assert(dialog.title:GetText()~="Az esemény nincs meghirdetve");dialog.actions[1]:GetScript("OnClick")();advance(5);assert(native.writes==1 and #native.events==1 and R.selectedID==f.working.id);assert(f.footer:GetText():find("Elkészült 1",1,true))''')

 def test_empty_end_defaults_to_start_plus_three_hours_without_saving(self):
  c=self.editor();c.run('''assert(f.raw.finish=="");f.fields.finish:GetScript("OnClick")();local p=R.windows.DatePicker;assert(R:Civil(p.selected)==R:Civil(R:ParseDate(f.raw.start))+180);p:Hide();assert(f.raw.finish=="");f.fields.finish:GetScript("OnClick")();R:ApplyDatePicker();assert(R:Civil(R:ParseDate(f.raw.finish))==R:Civil(R:ParseDate(f.raw.start))+180)''')

 def test_multiline_retains_newlines_in_draft_and_native_description(self):
  c=self.editor();c.run('''local edit=f.fields.description;local w=edit.mrhWidget;assert(w and w.disablebutton and w.frame:GetHeight()>=140);local text="Első sor\\nMásodik sor\\nÁrvíztűrő";edit:SetText(text);edit:GetScript("OnTextChanged")(edit,true);assert(f.raw.description==text and f.working.description==text);edit:SetFocus();assert(edit.mrhRest and edit.blink==.5);edit:ClearFocus();assert(not edit.mrhRest);f.saveLocal();assert(R.db.localEventDrafts[f.working.id].editorRaw.description==text);R:SubmitEventEditor(f);R.windows.Decision.actions[1]:GetScript("OnClick")();advance(5);assert(native.events[1].description:find(text,1,true) and R.data.events[f.working.id].description==text)''')

 def test_native_failure_is_visible_and_keeps_recoverable_draft(self):
  c=self.editor();c.run('''f.working.title=string.rep("x",32);R:SubmitEventEditor(f);R.windows.Decision.actions[1]:GetScript("OnClick")();advance(2);local dialog=R.windows.Decision;assert(dialog:IsShown() and dialog.title:GetText()=="Az esemény nincs meghirdetve");assert(dialog.message:GetText():find("31",1,true));assert(native.writes==0 and R.db.localEventDrafts[f.working.id] and not f.submitting and not f.submit.disabled)''')

 def test_draft_list_reopens_all_fields_and_deletes_only_selected_draft(self):
  c=self.editor();c.run('''f.repeatCount=8;f.raw.finish="2026-12-02 22:00";f.waitlist:GetScript("OnMouseUp")();f.saveLocal();local id=f.working.id;assert(R.windows.Calendar.drafts:GetText():find("(1)",1,true));f.dirty=nil;f:Hide();R.windows.Calendar.drafts:GetScript("OnClick")();local d=R.windows.Drafts;assert(d:IsShown() and d.rows[1].id==id and d.rows[1].text:GetText():find("ICC10 learning",1,true));d.rows[1].open:GetScript("OnClick")();assert(f:IsShown() and f.working.id==id and f.repeatCount==8 and f.raw.finish=="2026-12-02 22:00" and not f.waitlist:GetChecked());f.dirty=nil;f:Hide();R:OpenEventDrafts();d.rows[1].delete:GetScript("OnClick")();R.windows.Decision.actions[2]:GetScript("OnClick")();assert(R.db.localEventDrafts[id]);d.rows[1].delete:GetScript("OnClick")();R.windows.Decision.actions[1]:GetScript("OnClick")();assert(not R.db.localEventDrafts[id] and d.empty:GetText()~="" and not d.rows[1].open:IsShown())''')

 def test_saved_draft_survives_reload_and_is_filtered_by_guild(self):
  c=self.editor();snapshot=c.run('''f.saveLocal();local other=R:Copy(f.working);other.id="other-guild";other.scope="other";R.db.localEventDrafts[other.id]=other;return R:Encode(R.db)''')
  new=Client();new.vm.globals().savedSnapshot=snapshot;new.run('''R=MortoizesRaidHelper;assert(R:Init(R:Decode(savedSnapshot),{}));R:OpenCalendar();R:OpenEventDrafts();local list=R:EventDraftList();assert(#list==1 and list[1].title=="ICC10 learning");R.windows.Drafts.rows[1].open:GetScript("OnClick")();assert(R.windows.Event.working.title=="ICC10 learning")''')

 def test_draft_scroll_and_multiline_layout_stay_bounded(self):
  c=self.editor();c.run('''f.dirty=nil;f:Hide();for i=1,15 do local draft=R:NewEvent();draft.title="Draft "..i;R:SaveLocalEvent(draft)end;R:OpenEventDrafts();local d=R.windows.Drafts;for i=1,20 do d.section:GetScript("OnMouseWheel")(d.section,-1)end;assert(d.offset==15-#d.rows);assert(d.rows[#d.rows].id);local count=#frames;for i=1,5 do d:Hide();R:OpenEventDrafts()end;assert(#frames==count)''')

if __name__=='__main__':unittest.main(verbosity=2)
