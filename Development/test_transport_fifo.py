"""B07: execute the actual TOC, paced native sender and wire receiver in Lua 5.1."""
import unittest

from test_runtime import Client


class TransportFIFOTests(unittest.TestCase):
    def client(self):
        c = Client()
        c.run('''R=MortoizesRaidHelper;R.sendQueue={};R.jobs={};sent={}
          R.packetTokens=4;R.byteTokens=720;R.tokenAt=clock
          -- Legacy control uses the old dense-array count, without changing its pump.
          if not R.SendQueueSize then function R:SendQueueSize()return #self.sendQueue end end
          function Drain(limit)
            for n=1,limit or 3000 do
              if R:SendQueueSize()==0 then return end
              clock=clock+.5;R:TransportTick()
            end
            error('FIFO did not drain')
          end''')
        return c

    def test_paced_sender_preserves_exact_packet_order_and_receiver_output(self):
        c = self.client()
        c.run('''assert(R:Send('TEST',{text=string.rep('a',1800)},'GUILD'))
          assert(R:Send('TEST',{text=string.rep('b',900)},'WHISPER','Member'))
          local expected={};for i,p in ipairs(R.sendQueue)do expected[i]=p end
          local removed=0;local remove=table.remove
          table.remove=function(t,n)if t==R.sendQueue then removed=removed+1 end;return remove(t,n)end
          Drain();assert(removed==0,'native send still shifts the FIFO array')
          assert(#sent==#expected and R:SendQueueSize()==0)
          local received={};R.HandleMessage=function(_,kind,data,channel,sender)
            assert(kind=='TEST'and sender=='Member');received[#received+1]={data.text,channel};return true
          end
          for i,p in ipairs(expected)do
            local s=sent[i];assert(s[1]==R.prefix and s[2]==p.packet and s[3]==p.channel and s[5]==p.target)
            assert(R:ReceivePacket(s[1],s[2],s[3],'Member'))
          end
          assert(#received==2 and received[1][1]==string.rep('a',1800)and received[1][2]=='GUILD')
          assert(received[2][1]==string.rep('b',900)and received[2][2]=='WHISPER')''')

    def test_consumed_capacity_is_reusable_without_counting_old_tail_slots(self):
        c = self.client()
        c.run('''for n=1,1024 do R.sendQueue[n]={packet='x',channel='GUILD',scope=R.scope}end
          assert(R:SendQueueSize()==1024)
          local seq=R.sequence;local ok,why=R:Send('TEST',{text='x'},'GUILD')
          assert(not ok and why=='QUEUE_LIMIT'and R.sequence==seq)
          for n=1,200 do clock=clock+1;R:TransportTick()end
          assert(R:SendQueueSize()==824 and #sent==200)
          for n=1,200 do assert(R:Send('TEST',{text='x'},'GUILD'))end
          assert(R:SendQueueSize()==1024)
          ok,why=R:Send('TEST',{text='x'},'GUILD');assert(not ok and why=='QUEUE_LIMIT')
          Drain();assert(#sent==1224 and R:SendQueueSize()==0 and next(R.sendQueue)==nil)''')

    def test_multi_packet_admission_is_atomic_after_partial_drain(self):
        c = self.client()
        c.run('''for n=1,1024 do R.sendQueue[n]={packet='x',channel='GUILD',scope=R.scope}end
          clock=clock+1;R:TransportTick();local seq=R.sequence
          local ok,why=R:Send('TEST',{text=string.rep('x',500)},'GUILD')
          assert(not ok and why=='QUEUE_LIMIT'and R.sequence==seq and R:SendQueueSize()==1023)
          assert(R:Send('TEST',{text='x'},'GUILD'));assert(R:SendQueueSize()==1024)''')

    def test_consumed_packet_is_released_and_empty_queue_restarts_at_first_slot(self):
        c = self.client()
        c.run('''assert(R:Send('TEST',{text=string.rep('x',500)},'GUILD'))
          local count=R:SendQueueSize();local weak=setmetatable({R.sendQueue[1]},{__mode='v'})
          clock=clock+1;R:TransportTick();assert(R.sendQueue[1]==nil and R:SendQueueSize()==count-1)
          collectgarbage('collect');assert(weak[1]==nil,'sent packet retained by FIFO')
          Drain();assert(next(R.sendQueue)==nil)
          assert(R:Send('TEST',{text='fresh'},'GUILD'));assert(R.sendQueue[1]and R:SendQueueSize()==1)''')

    def test_replacing_queue_resets_cursors_and_scope_drops_old_packets(self):
        c = self.client()
        c.run('''assert(R:Send('TEST',{text=string.rep('x',500)},'GUILD'))
          clock=clock+1;R:TransportTick();local before=#sent
          R.sendQueue={};assert(R:SendQueueSize()==0)
          assert(R:Send('TEST',{text='new'},'GUILD'));assert(R.sendQueue[1]and R:SendQueueSize()==1)
          R.scope=R.scope..':changed';Drain();assert(#sent==before and next(R.sendQueue)==nil)
          assert(R:Send('TEST',{text='current'},'GUILD'));Drain();assert(#sent==before+1)''')

    def test_disable_and_combat_retain_order_until_resumed(self):
        c = self.client()
        c.run('''assert(R:Send('TEST',{text=string.rep('x',500)},'GUILD'))
          local count=R:SendQueueSize();local head=R.sendQueue[1]
          R.profile.enabled=false;clock=clock+1;R:TransportTick()
          assert(R:SendQueueSize()==count and R.sendQueue[1]==head and #sent==0)
          R.profile.enabled=true;combat=true;R:TransportTick()
          assert(R:SendQueueSize()==count and R.sendQueue[1]==head and #sent==0 and R.jobs.transport)
          combat=false;Drain();assert(#sent==count)''')

    def test_packet_and_byte_throttles_are_independent_and_drop_costs_no_tokens(self):
        c = self.client()
        c.run('''assert(R:Send('TEST',{text=string.rep('x',500)},'GUILD'))
          local count=R:SendQueueSize();R.packetTokens=0;R.byteTokens=720;R.tokenAt=clock
          R:TransportTick();assert(#sent==0 and R:SendQueueSize()==count)
          R.packetTokens=4;R.byteTokens=0;R:TransportTick();assert(#sent==0 and R:SendQueueSize()==count)
          R.scope=R.scope..':other';R:TransportTick()
          assert(R:SendQueueSize()==0 and R.packetTokens==4 and R.byteTokens==0 and #sent==0)
          Drain();assert(#sent==0)''')

    def test_private_page_tagging_after_consumed_prefix_rechecks_acl_on_every_packet(self):
        c = self.client()
        c.run('''local allowed=true;R.CanOrganize=function()return allowed end
          R.data.events.event={id='event'}
          for n=1,20 do R.sendQueue[n]={packet='x',channel='GUILD',scope=R.scope}end
          for n=1,10 do clock=clock+1;R:TransportTick()end
          assert(R:SendQueueSize()==10)
          assert(R:Send('DRAFT_COMMIT',{eventID='event',text=string.rep('p',40000)},'WHISPER','Member'))
          local privateCount=0;for _,p in pairs(R.sendQueue)do if type(p)=='table'and p.kind then
            assert(p.kind=='DRAFT_COMMIT'and p.eventID=='event');privateCount=privateCount+1
          end end
          assert(privateCount>0 and R:SendQueueSize()==10+privateCount)
          allowed=false;Drain();assert(#sent==20 and next(R.sendQueue)==nil)''')

    def test_native_error_retains_unsent_head_and_tokens_for_retry(self):
        c = self.client()
        c.run('''assert(R:Send('TEST',{text=string.rep('x',500)},'GUILD'))
          local count=R:SendQueueSize();local first=R.sendQueue[1];local marker={}
          SendAddonMessage=function()error(marker)end
          local ok,err=pcall(R.TransportTick,R);assert(not ok and err==marker)
          assert(R:SendQueueSize()==count and R.packetTokens==4 and R.byteTokens==720)
          assert(R.sendQueue[1]==first and R.jobs.transport)''')

    def test_append_after_each_pop_has_no_loss_duplication_or_reference_shift(self):
        c = self.client()
        c.run('''local expected={};local remove=table.remove;local shifts=0
          table.remove=function(t,n)if t==R.sendQueue then shifts=shifts+1 end;return remove(t,n)end
          for n=1,100 do assert(R:Send('TEST',{text=tostring(n)},'GUILD'))end
          for n=1,400 do
            clock=clock+1;R:TransportTick()
            assert(R:Send('TEST',{text=tostring(n+100)},'GUILD'));assert(R:SendQueueSize()==100)
          end
          Drain();assert(#sent==500 and shifts==0)
          for n,s in ipairs(sent)do
            local body=s[2]:match('^[^|]+|[^|]+|[^|]+|[^|]+|[^|]+|[^|]+|(.*)$')
            local message=R:Decode(body);assert(message.data.text==tostring(n))
          end''')

    def test_native_scope_event_discards_partial_queue_and_stale_transport_job(self):
        c = self.client()
        c.run('''assert(R:Send('TEST',{text=string.rep('x',500)},'GUILD'))
          clock=clock+1;R:TransportTick();local before=#sent;local old=R.sendQueue
          guild='NextGuild';R.driver:GetScript('OnEvent')(R.driver,'PLAYER_GUILD_UPDATE','player')
          assert(R.sendQueue~=old and R:SendQueueSize()==0 and next(R.sendQueue)==nil)
          assert(not R.jobs.transport and R.guild=='NextGuild')
          assert(R:Send('TEST',{text='fresh'},'GUILD'));Drain();assert(#sent==before+1)''')

    def test_launcher_resumes_partial_queue_using_pending_count_and_real_scheduler(self):
        c = self.client()
        c.run('''R:InitLauncher();assert(R:Send('TEST',{text=string.rep('x',500)},'GUILD'))
          clock=clock+1;R:TransportTick();local count=R:SendQueueSize();local before=#sent
          R.profile.enabled=false;R.jobs={};R:UpdateLauncher();advance(1)
          assert(R:SendQueueSize()==count and #sent==before)
          R.profile.enabled=true;R:UpdateLauncher();assert(R.jobs.transport)
          advance(20);assert(R:SendQueueSize()==0 and #sent==before+count and next(R.sendQueue)==nil)''')

    def test_performance_sample_displays_live_queue_count_after_consumed_prefix(self):
        c = self.client()
        c.run('''assert(R:Send('TEST',{text=string.rep('x',500)},'GUILD'))
          local initial=R:SendQueueSize();clock=clock+1;R:TransportTick()
          R.profile.enabled=false;R.Guard=function(_,title,text)SampleText=text end
          R:StartPerformanceSample();advance(11)
          assert(SampleText:find('Send queue: '..(initial-1),1,true),'diagnostics counted consumed slots')''')


if __name__ == '__main__':
    unittest.main(verbosity=2)
