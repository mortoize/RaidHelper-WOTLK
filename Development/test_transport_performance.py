"""B06: actual-TOC Lua 5.1 transport work and wire/authority contracts."""
import hashlib
import unittest

from test_runtime import Client, SOURCE


def encoded_envelope(scope, text, kind="TEST", version=2):
    # Independent known fixture in the existing canonical typed wire format.
    def string(value):
        return f"s{len(value.encode('utf-8'))}:{value}"
    return ("m4:s4:datam1:s4:text" + string(text) + "e" +
            "s4:kind" + string(kind) + "s5:scope" + string(scope) +
            f"s7:versioni{version}:e")


class TransportPerformanceTests(unittest.TestCase):
    def client(self):
        c = Client()
        c.run('''R=MortoizesRaidHelper;R.sendQueue={};R.jobs={};R.sequence=0
          EncodeCalls=0;ScopeHashCalls=0;BodyHashCalls=0
          local encode,hash=R.Encode,R.SHA256
          function R:Encode(...) EncodeCalls=EncodeCalls+1;return encode(self,...)end
          function R:SHA256(text)
            if text==self.scope then ScopeHashCalls=ScopeHashCalls+1
            else BodyHashCalls=BodyHashCalls+1 end
            return hash(self,text)
          end''')
        return c

    def queued(self, c):
        return c.vm.globals().R.sendQueue

    def assert_wire(self, c, text, kind="TEST", channel="GUILD", target=None, sequence=1):
        r = c.vm.globals().R
        body = encoded_envelope(r.scope, text, kind, r.protocolVersion)
        wire = body.encode("utf-8")
        digest = hashlib.sha256(wire).hexdigest()
        scope = hashlib.sha256(r.scope.encode("utf-8")).hexdigest()[:8]
        fragments = [wire[i:i + 128].decode("utf-8") for i in range(0, len(wire), 128)]
        queue = self.queued(c)
        self.assertEqual(len(fragments), len(queue))
        for i, fragment in enumerate(fragments, 1):
            expected = f"{r.protocolVersion}|{sequence:08x}|{scope}|{i}|{len(fragments)}|{digest}|{fragment}"
            actual = queue[i]
            self.assertEqual((expected, channel, target, kind, r.scope),
                             (actual.packet, actual.channel, actual.target, actual.kind, actual.scope))
            self.assertLessEqual(len(r.prefix.encode()) + 1 + len(actual.packet.encode()), 240)

    def test_small_send_encodes_once_and_preserves_wire(self):
        c = self.client()
        c.vm.globals().InputText = "A" * 500
        self.assertTrue(c.run('return R:Send("TEST",{text=InputText},"GUILD")'))
        self.assertEqual(1, c.vm.globals().EncodeCalls)
        self.assertEqual(1, c.vm.globals().ScopeHashCalls)
        self.assertEqual(1, c.vm.globals().BodyHashCalls)
        self.assert_wire(c, "A" * 500)

    def test_transport_only_sender_keeps_standalone_contract(self):
        c = self.client()
        c.vm.execute((SOURCE / "Protocol/Transport.lua").read_text(encoding="utf-8-sig"))
        self.assertTrue(c.run('return R:Send("TEST",{text="direct"},"WHISPER","Member")'))
        self.assertEqual(1, c.vm.globals().EncodeCalls)
        self.assert_wire(c, "direct", channel="WHISPER", target="Member")

    def test_large_page_keeps_logical_body_and_transfer_header(self):
        c = self.client()
        self.assertEqual((True, None), c.run('return R:Send("PAGE",{text=string.rep("q",40000)},"GUILD")'))
        c.run('''local n=0;for id,t in pairs(R.logicalExports)do
          n=n+1;LogicalBody=t.body;Header=t.header
          assert(t.scope==R.scope and t.target==nil and t.header.id==id)
        end;assert(n==1)
        local parts={};for i,p in ipairs(R.sendQueue)do
          assert(p.kind=='TRANSFER'and p.channel=='GUILD'and p.scope==R.scope)
          parts[i]=p.packet:match('^[^|]+|[^|]+|[^|]+|[^|]+|[^|]+|[^|]+|(.*)$')
        end
        local envelope=R:Decode(table.concat(parts));assert(envelope.kind=='TRANSFER')
        assert(envelope.scope==R.scope and envelope.data.id==Header.id)
        assert(envelope.data.bytes==Header.bytes and envelope.data.pages==Header.pages)
        assert(envelope.data.digest==Header.digest and envelope.data.kind=='PAGE')''')
        expected = encoded_envelope(c.vm.globals().R.scope, "q" * 40000, "PAGE")
        self.assertEqual(expected, c.vm.globals().LogicalBody)
        header = c.vm.globals().Header
        self.assertEqual((len(expected.encode()), 5, hashlib.sha256(expected.encode()).hexdigest()),
                         (header.bytes, header.pages, header.digest))

    def test_guards_reject_without_queue_or_sequence_changes(self):
        cases = [
            ("disabled", "R.profile.enabled=false", "TEST", "GUILD", None, "SYNC_OFF"),
            ("sync_off", "R.profile.sync=false", "TEST", "GUILD", None, "SYNC_OFF"),
            ("no_scope", "R.scope=nil", "TEST", "GUILD", None, "SYNC_OFF"),
            ("channel", "", "TEST", "RAID", None, "CHANNEL"),
            ("not_member", "", "TEST", "WHISPER", "Outsider", "MEMBER"),
            ("private_guild", "", "DRAFT_PROPOSAL", "GUILD", None, "PRIVATE_ACL"),
            ("private_unauthorized", "R.CanOrganize=function()return false end", "DRAFT_PROPOSAL", "WHISPER", "Member", "PRIVATE_ACL"),
        ]
        for label, setup, kind, channel, target, error in cases:
            with self.subTest(case=label):
                c = self.client()
                c.run(setup)
                c.vm.globals().Kind, c.vm.globals().Channel, c.vm.globals().Target = kind, channel, target
                self.assertEqual((False, error), c.run('return R:Send(Kind,{text="guard"},Channel,Target)'))
                self.assertEqual((0, 0), (len(self.queued(c)), c.vm.globals().R.sequence))

    def test_codec_failure_keeps_error_precedence_and_no_side_effect(self):
        c = self.client()
        self.assertEqual((False, "CODEC_LIMIT"), c.run('''R.profile.enabled=false
          local data={};data.self=data;return R:Send('TEST',data,'GUILD')'''))
        self.assertEqual((0, 0, 0), (len(self.queued(c)), c.vm.globals().R.sequence, c.vm.globals().BodyHashCalls))

    def test_exact_paging_threshold_keeps_small_and_large_routes(self):
        for size in (10000, 10001):
            with self.subTest(case="at_threshold" if size == 10000 else "above_threshold"):
                c = self.client()
                count = next(n for n in range(9800, 10001)
                             if len(encoded_envelope(c.vm.globals().R.scope, "x" * n, "PAGE").encode()) == size)
                c.vm.globals().TextCount = count
                self.assertEqual(True if size == 10000 else (True, None),
                                 c.run('return R:Send("PAGE",{text=string.rep("x",TextCount)},"GUILD")'))
                c.run('LogicalCount=0;for _ in pairs(R.logicalExports or {})do LogicalCount=LogicalCount+1 end')
                self.assertEqual(0 if size == 10000 else 1, c.vm.globals().LogicalCount)
                self.assertEqual(1 if size == 10000 else 2, c.vm.globals().EncodeCalls)

    def test_existing_transport_wrapper_remains_in_small_send_path(self):
        c = self.client()
        c.vm.execute((SOURCE / "Protocol/Transport.lua").read_text(encoding="utf-8-sig"))
        c.run('''HookCalls=0;local send=R.Send
          R.Send=function(self,...)HookCalls=HookCalls+1;return send(self,...)end''')
        c.vm.execute((SOURCE / "Protocol/Paging.lua").read_text(encoding="utf-8-sig"))
        self.assertTrue(c.run('return R:Send("TEST",{text="hook"},"GUILD")'))
        self.assertEqual(1, c.vm.globals().HookCalls)
        self.assert_wire(c, "hook")

    def test_utf8_and_delimiter_payload_reassembles_without_change(self):
        c = self.client()
        c.vm.globals().InputText = "árvíztűrő|tükörfúrógép" * 20
        c.run('''Delivered=0;R.HandleMessage=function(_,kind,data)
          assert(kind=='TEST'and data.text==InputText);Delivered=Delivered+1;return true end
          assert(R:Send('TEST',{text=InputText},'GUILD'))
          local parts={};for i,p in ipairs(R.sendQueue)do
            assert(#R.prefix+1+#p.packet<=240)
            parts[i]=p.packet:match('^[^|]+|[^|]+|[^|]+|[^|]+|[^|]+|[^|]+|(.*)$')
            assert(R:ReceivePacket(R.prefix,p.packet,'GUILD','Member'))
          end
          Reassembled=table.concat(parts);assert(Delivered==1)''')
        self.assertEqual(encoded_envelope(c.vm.globals().R.scope, c.vm.globals().InputText),
                         c.vm.globals().Reassembled)

    def test_queue_boundary_keeps_capacity_and_no_partial_admission(self):
        c = self.client()
        c.run('for i=1,1023 do R.sendQueue[i]={packet="existing"}end')
        self.assertTrue(c.run('return R:Send("TEST",{text="x"},"GUILD")'))
        self.assertEqual((1024, 1), (len(self.queued(c)), c.vm.globals().R.sequence))
        self.assertEqual((False, "QUEUE_LIMIT"), c.run('return R:Send("TEST",{text="x"},"GUILD")'))
        self.assertEqual((1024, 1), (len(self.queued(c)), c.vm.globals().R.sequence))

    def test_scope_hash_reused_but_each_body_is_hashed(self):
        c = self.client()
        c.run('''assert(R:Send('TEST',{text='first'},'GUILD'))
          assert(R:Send('TEST',{text='second'},'GUILD'))''')
        self.assertEqual((2, 1, 2), (c.vm.globals().EncodeCalls, c.vm.globals().ScopeHashCalls, c.vm.globals().BodyHashCalls))

    def test_scope_change_rejects_old_packet_and_rebuilds_tag(self):
        c = self.client()
        c.run('''assert(R:Send('TEST',{text='old'},'GUILD'));OldPacket=R.sendQueue[1].packet
          local original=R.scope;R.scope=original..':changed'
          assert(not R:ReceivePacket(R.prefix,OldPacket,'GUILD','Member'))
          assert(not next(R.assemblies));R.sendQueue={}
          assert(R:Send('TEST',{text='new'},'GUILD'))
          R.scope=original;R.sendQueue={};assert(R:Send('TEST',{text='back'},'GUILD'))''')
        self.assertEqual((3, 3), (c.vm.globals().ScopeHashCalls, c.vm.globals().BodyHashCalls))
        self.assert_wire(c, "back", sequence=3)

    def test_scope_hash_error_does_not_poison_changed_scope_cache(self):
        c = self.client()
        c.run('''assert(R:Send('TEST',{text='warm'},'GUILD'));R.sendQueue={}
          R.scope=R.scope..':changed';local hash=R.SHA256;local fail=true
          R.SHA256=function(self,text)
            if text==self.scope and fail then fail=false;error('expected scope hash failure')end
            return hash(self,text)
          end
          local ok,err=pcall(R.Send,R,'TEST',{text='failed'},'GUILD')
          assert(not ok and err:find('expected scope hash failure',1,true))
          assert(#R.sendQueue==0)
          assert(R:Send('TEST',{text='recovered'},'GUILD'))''')
        self.assert_wire(c, "recovered", sequence=3)

    def test_receive_reuses_scope_tag_and_dispatches_complete_body_once(self):
        c = self.client()
        c.run('''Delivered=0;R.HandleMessage=function(_,kind,data,channel,sender)
          assert(kind=='TEST'and data.text==string.rep('x',500)and channel=='GUILD'and sender=='Member')
          Delivered=Delivered+1;return true
        end
        assert(R:Send('TEST',{text=string.rep('x',500)},'GUILD'))
        local packets=R.sendQueue
        assert(R:ReceivePacket(R.prefix,packets[1].packet,'GUILD','Member'))
        assert(not R:ReceivePacket(R.prefix,packets[1].packet,'GUILD','Member'))
        assert(Delivered==0)
        for i=#packets,2,-1 do assert(R:ReceivePacket(R.prefix,packets[i].packet,'GUILD','Member'))end
        assert(Delivered==1 and not next(R.assemblies))''')
        self.assertEqual((1, 2), (c.vm.globals().ScopeHashCalls, c.vm.globals().BodyHashCalls))

    def test_corrupt_body_and_wrong_member_never_dispatch(self):
        c = self.client()
        c.run('''Delivered=0;R.HandleMessage=function()Delivered=Delivered+1;return true end
          assert(R:Send('TEST',{text=string.rep('x',500)},'GUILD'))
          local packets=R.sendQueue
          assert(not R:ReceivePacket(R.prefix,packets[1].packet,'GUILD','Outsider'))
          assert(not next(R.assemblies))
          for i,p in ipairs(packets)do
            local packet=p.packet
            if i==1 then
              local at=packet:find(string.rep('x',20),1,true);assert(at)
              packet=packet:sub(1,at-1)..'z'..packet:sub(at+1)
            end
            R:ReceivePacket(R.prefix,packet,'GUILD','Member')
          end
          assert(Delivered==0 and not next(R.assemblies))''')

    def test_private_packets_recheck_acl_when_sending(self):
        c = self.client()
        c.run('''local allowed=true;R.CanOrganize=function()return allowed end
          assert(R:Send('DRAFT_PROPOSAL',{text='private',eventID='event'},'WHISPER','Member'))
          assert(#R.sendQueue>0);allowed=false;local count=#sent
          while R:SendQueueSize()>0 do R:TransportTick()end
          assert(#sent==count)''')

    def test_consumer_error_stays_inside_receive_boundary(self):
        c = self.client()
        c.run('''R.HandleMessage=function()error('expected consumer failure')end
          assert(R:Send('TEST',{text='short'},'GUILD'));local result
          for _,p in ipairs(R.sendQueue)do result=R:ReceivePacket(R.prefix,p.packet,'GUILD','Member')end
          assert(result==false and R.lastProtocolError:find('expected consumer failure',1,true))
          assert(not next(R.assemblies))''')


if __name__ == "__main__":
    unittest.main(verbosity=2)
