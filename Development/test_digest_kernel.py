"""SHA-256 bytes are independently checked against hashlib, both real engines."""
from pathlib import Path
import hashlib,importlib,os,unittest
ROOT=Path(__file__).resolve().parents[1]
SOURCE=Path(os.environ.get('MRH_SOURCE',ROOT/'Source/Mortoizes_RaidHelper'))

def game(engine,mode='native',reference=False):
    vm=importlib.import_module('lupa.'+engine).LuaRuntime(unpack_returned_tuples=True,encoding=None)
    vm.execute(b'MortoizesRaidHelper={};if jit then bit=require("bit") end;NativeBit=bit')
    if mode=='none':vm.execute(b'bit=nil')
    if mode=='partial':vm.execute(b'if bit then bit={band=bit.band,bxor=bit.bxor} else bit={} end')
    if mode=='shift':vm.execute(b'if bit then bit={rshift=bit.rshift,ror=bit.ror} else bit={} end')
    p=ROOT/'Development/fixtures/digest_before.lua' if reference else SOURCE/'Protocol/Digest.lua'
    vm.execute(p.read_bytes())
    return vm

class DigestKernelTests(unittest.TestCase):
    def test_independent_boundary_and_binary_vectors_all_capabilities(self):
        values=[b'',b'abc','árvíztűrő tükörfúrógép'.encode(),bytes(range(256))]
        values += [bytes((i*73+19)%256 for i in range(n)) for n in (1,55,56,63,64,65,127,128,4096,8193)]
        for engine in ('lua51','luajit21'):
            for mode in ('native','none','partial','shift'):
                with self.subTest(engine=engine,mode=mode):
                    vm=game(engine,mode);digest=vm.eval(b'function(s)return MortoizesRaidHelper:SHA256(s)end')
                    for value in values:self.assertEqual(digest(value).decode(),hashlib.sha256(value).hexdigest())

    def test_previous_wire_digests_memo_and_late_bit_library(self):
        for engine in ('lua51','luajit21'):
            with self.subTest(engine=engine):
                old=game(engine,'native',True);vm=game(engine,'none')
                for value in (b'MRH2|scope|revision\x00',b'x'*4097):
                    expected=old.eval(b'function(s)return MortoizesRaidHelper:SHA256(s)end')(value)
                    self.assertEqual(expected,vm.eval(b'function(s)return MortoizesRaidHelper:SHA256(s)end')(value))
                vm.execute(b'bit=NativeBit')
                self.assertEqual(vm.eval(b'MortoizesRaidHelper:SHA256("abc")').decode(),hashlib.sha256(b'abc').hexdigest())
                vm.execute(b"""
                  local R=MortoizesRaidHelper;local body='one';function R:Encode()return body end
                  local first=R:Digest({});assert(first==R:Digest({}))
                  body='two';assert(R:Digest({})~=first)
                  for i=1,300 do body=tostring(i);R:Digest({})end
                  local n=0;for _ in pairs(R.digestMemo.values)do n=n+1 end;assert(n==256)
                  R.SHA256=function()return 'replacement' end;assert(R:Digest({})=='replacement')
                """)

if __name__=='__main__':unittest.main(verbosity=2)
