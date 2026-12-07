"""Display locale changes month/day captions while preserving server dates."""
import unittest
from test_runtime import Client

class CalendarLocalizationTests(unittest.TestCase):
 def test_all_ten_languages_change_picker_captions_without_changing_server_time(self):
  c=Client()
  c.run('R=MortoizesRaidHelper;R:OpenEventEditor();R:OpenDatePicker(R.windows.Event.fields.start);p=R.windows.DatePicker;p.view={year=2026,month=1};before=R:Digest(R:ServerDate())')
  expected={'enUS':('January','Mon'),'huHU':('január','H'),'deDE':('Januar','Mo'),'frFR':('janvier','lun.'),'esES':('enero','lun'),'esMX':('enero','lun'),'ruRU':('январь','Пн'),'koKR':('1월','월'),'zhCN':('1月','一'),'zhTW':('1月','一')}
  for language,(month,day)in expected.items():
   with self.subTest(language=language):
    c.vm.globals().language=language;c.run('assert(R.DocumentationLocale:SetSelection(language));R:RefreshDatePicker()')
    self.assertEqual(c.vm.eval('p.month:GetText()'),month+' 2026')
    self.assertEqual(c.vm.eval('p.weekdays[1]:GetText()'),day)
    self.assertTrue(c.vm.eval('R:Digest(R:ServerDate())==before'))
 def test_invalid_calendar_language_preserves_choice_and_edit_buffer(self):
  c=Client();c.run('R=MortoizesRaidHelper;R:OpenEventEditor();f=R.windows.Event;f.fields.title:SetText("Unsaved title");assert(R.DocumentationLocale:SetSelection("deDE"));assert(not R.DocumentationLocale:SetSelection("ptBR"))')
  self.assertEqual(c.vm.eval('R.DocumentationLocale:Selection()'),'deDE')
  self.assertEqual(c.vm.eval('f.fields.title:GetText()'),'Unsaved title')

if __name__=='__main__':unittest.main()
