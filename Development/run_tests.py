"""Portable MRH suite, optional sibling MRC integration, frozen-source report."""
from pathlib import Path
import unittest,sys,json,hashlib,time,os,contextlib,re
from lupa.lua51 import LuaRuntime
ROOT=Path(__file__).resolve().parents[1]
SRC=Path(os.environ.get('MRH_SOURCE',ROOT/'Source/Mortoizes_RaidHelper'))
OUT=ROOT/os.environ.get('MRH_REPORT_DIR','Development/Implementation');OUT.mkdir(parents=True,exist_ok=True)
PREFIX=os.environ.get('MRH_REPORT_PREFIX','MRH_TESTS')
def hashes():return {p.relative_to(SRC).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in SRC.rglob('*') if p.is_file()}
def main():
 before=hashes();compile_lua=LuaRuntime().eval('function(s,n)assert(loadstring(s,n))end');lua=[]
 for name in before:
  if name.endswith('.lua'):
   text=(SRC/name).read_text(encoding='utf-8-sig');compile_lua(text,name);lua.append(name)
   assert not any(0x2190<=ord(ch)<=0x21ff or 0x27f0<=ord(ch)<=0x27ff or 0x2900<=ord(ch)<=0x297f for ch in text),name
   for forbidden in ['C_Calendar.','C_Timer.','NotifyInspect(','COMBAT_LOG_EVENT_UNFILTERED','loadstring(']:assert forbidden not in text,(name,forbidden)
 toc=(SRC/'Mortoizes_RaidHelper.toc').read_text(encoding='utf-8-sig')
 assert '## Interface: 30300' in toc and '## Dependencies: ElvUI' in toc
 for row in toc.splitlines():
  if row and not row.startswith('#'):assert row.replace('\\','/') in before,row
 suite=unittest.defaultTestLoader.loadTestsFromName('test_runtime')
 suite.addTests(unittest.defaultTestLoader.loadTestsFromName('test_client_compatibility'))
 suite.addTests(unittest.defaultTestLoader.loadTestsFromName('test_ui_revision3'))
 suite.addTests(unittest.defaultTestLoader.loadTestsFromName('test_ui_revision4'))
 suite.addTests(unittest.defaultTestLoader.loadTestsFromName('test_ui_revision5'))
 suite.addTests(unittest.defaultTestLoader.loadTestsFromName('test_ui_revision6'))
 suite.addTests(unittest.defaultTestLoader.loadTestsFromName('test_ui_revision7'))
 suite.addTests(unittest.defaultTestLoader.loadTestsFromName('test_ui_revision8'))
 suite.addTests(unittest.defaultTestLoader.loadTestsFromName('test_ui_revision9'))
 suite.addTests(unittest.defaultTestLoader.loadTestsFromName('test_calendar_engine'))
 suite.addTests(unittest.defaultTestLoader.loadTestsFromName('test_ui_revision12'))
 suite.addTests(unittest.defaultTestLoader.loadTestsFromName('test_ui_revision13'))
 suite.addTests(unittest.defaultTestLoader.loadTestsFromName('test_ui_revision14'))
 suite.addTests(unittest.defaultTestLoader.loadTestsFromName('test_ui_revision15'))
 suite.addTests(unittest.defaultTestLoader.loadTestsFromName('test_rc2_design'))
 suite.addTests(unittest.defaultTestLoader.loadTestsFromName('test_plain_calendar'))
 integration=(ROOT.parent/'Mortoizes_RaidCooldowns/Source/Mortoizes_RaidCooldowns').is_dir() or os.environ.get('MRC_SOURCE')
 if integration:
  for module in ['test_integration','test_boundaries']:suite.addTests(unittest.defaultTestLoader.loadTestsFromName(module))
 def test_ids(tests):
  for test in tests:
   if isinstance(test,unittest.TestSuite):yield from test_ids(test)
   else:yield test.id()
 ids=list(test_ids(suite));assert len(ids)==len(set(ids)),"Duplicate test IDs in suite"
 start=time.monotonic()
 with (OUT/(PREFIX+'.log')).open('w',encoding='utf-8') as log:result=unittest.TextTestRunner(stream=log,verbosity=2).run(suite)
 assert before==hashes(),'Source changed during validation'
 report={'version':re.search(r'^## Version:\s*(\S+)',toc,re.M)[1],'runtime':'Lua 5.1 (lupa.lua51)','tests':result.testsRun,'passed':result.testsRun-len(result.failures)-len(result.errors)-len(result.skipped),'failures':len(result.failures),'errors':len(result.errors),'skipped':len(result.skipped),'seconds':round(time.monotonic()-start,3),'luaCompiled':len(lua),'files':len(before),'siblingMRCIntegration':bool(integration),'sourceHashes':before,'sourceUnchangedDuringTests':True,'liveClient':False,'liveDeployed':False}
 (OUT/(PREFIX+'.json')).write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8');print(json.dumps({k:v for k,v in report.items() if k!='sourceHashes'},indent=2))
 if not result.wasSuccessful():print((OUT/(PREFIX+'.log')).read_text(encoding='utf-8')[-12000:]);return 1
 return 0
if __name__=='__main__':sys.exit(main())
