"""Installed original ElvUI AceConfig schema, independent of the UI recorder."""
from pathlib import Path
import unittest,os
from test_runtime import Client
ADDONS=Path(os.environ['ELVUI_SOURCE']) if os.environ.get('ELVUI_SOURCE') else Path(__file__).resolve().parents[2]/'_ElvUI_WotLK'
FILES=[ADDONS/'ElvUI/Libraries/Ace3/LibStub/LibStub.lua',ADDONS/'ElvUI/Libraries/Ace3/CallbackHandler-1.0/CallbackHandler-1.0.lua',ADDONS/'ElvUI_OptionsUI/Libraries/Ace3/AceConfig-3.0/AceConfigRegistry-3.0/AceConfigRegistry-3.0.lua']
class ClientCompatibility(unittest.TestCase):
 def test_all_mrh_options_use_actual_wotlk_aceconfig_schema(self):
  c=Client()
  c.run('strmatch=string.match;strfind=string.find;wipe=function(t)for k in pairs(t)do t[k]=nil end;return t end')
  for path in FILES:c.vm.execute(path.read_text(encoding='utf-8-sig'))
  # Widget construction is tested separately with actual AceGUI. This check
  # deliberately runs the unmodified original schema and registry entry point.
  c.run('''local gui=LibStub:NewLibrary("AceGUI-3.0",999);gui.GetWidgetVersion=function()return 1 end;local R=MortoizesRaidHelper;local registry=LibStub("AceConfigRegistry-3.0-ElvUI");for _,language in ipairs({"huHU","enUS"})do assert(R.DocumentationLocale:SetSelection(language));local options=R:Options();R:ConfigControls(options);local root={type="group",name="ElvUI",args={mortoizesRaidHelper=options}};registry:RegisterOptionsTable("MRHCompatibility",root);local actual=registry:GetOptionsTable("MRHCompatibility")("dialog","MRH-1.0");assert(actual.args.mortoizesRaidHelper==options)end''')
if __name__=='__main__':unittest.main(verbosity=2)
