"""Two independent actual TOCs; only native clock/network/calendar APIs are recorders."""
import os
from pathlib import Path
import test_runtime


def client(name, source=None):
    original=test_runtime.SOURCE
    try:
        if source is not None:test_runtime.SOURCE=Path(source)
        c=test_runtime.Client(name)
    finally:test_runtime.SOURCE=original
    c.run('''R=MortoizesRaidHelper;R.sendQueue={};R.jobs={};sent={}
      math.random=function(a,b)if a then return b and a or 1 end;return .5 end
      R.packetTokens=2;R.byteTokens=360;R.tokenAt=clock
      function Pending()return R.SendQueueSize and R:SendQueueSize()or #R.sendQueue end
      function Bulk(n)for i=1,n do assert(R:Send('INDEX',{index={}},'WHISPER',player=='Leader'and 'Member'or 'Leader'))end end
      function Drain(limit)
        for n=1,limit or 10000 do if Pending()==0 then return end;advance(.1)end
        error('transport did not drain')
      end
      function Messages()
        local parts,out={},{}
        for _,p in ipairs(sent)do
          local id,part,count,fragment=p[2]:match('^%d+|([^|]+)|[^|]+|(%d+)|(%d+)|[^|]+|(.*)$')
          part=tonumber(part);count=tonumber(count)
          local a=parts[id]or {first=p[6]};parts[id]=a;a[part]=fragment
          if part==count then local message=R:Decode(table.concat(a));assert(message)
            message.first=a.first;message.last=p[6];out[#out+1]=message
          end
        end
        return out
      end''')
    return c


class Pair:
    def __init__(self, left=None, right=None):
        left=left or os.environ.get('MRH_PAGING_LEFT_SOURCE')
        right=right or os.environ.get('MRH_PAGING_RIGHT_SOURCE')
        self.left=client('Leader',left);self.right=client('Member',right)
        self.delivered=[0,0];self.wire=[];self.committed_at=None
        self.messages=[];self.parts={}
        self.left.run('''e=R:NewEvent();e.id='paging-event';e.title='ICC';e.revision=1;e.state='published'
          assert(R:ValidateEvent(e,true));R.data.events[e.id]=e;R.data.signups[e.id]={}
          for n=1,4 do
            local s={eventID=e.id,eventRevision=1,playerKey='player'..n,mainName='Player'..n,
              revision=1,epoch=1,origin='Leader',response='yes',note=string.rep('n',240),offers={}}
            for i=1,20 do
              local build=(i-1)%2+1;local name='Character'..math.ceil(i/2)
              s.offers[i]={id=name..':'..build,characterKey=R:NameKey(name),characterName=name,
                class='PALADIN',build=build,spec='Holy',role='HEAL',observation={build=build,gs=5000,gls=4500,
                observedAt=100,observedSpec='Holy',source=string.rep('s',80),modelVersion=string.rep('m',80),
                provenance={gs=string.rep('g',160),gls=string.rep('l',60)}}}
            end
            assert(R:ValidateSignup(e,s,nil,true));R.data.signups[e.id][s.playerKey]=R:PublicSignup(s)
          end
          EventBody=R:Encode(e);Expected=R:Encode(R.data.signups[e.id]);ExpectedGeneration=R:SignupGeneration(R:SignupRows(e))
          assert(Expected and #Expected>30000 and #Expected<58000)''')
        g=self.left.vm.globals();self.expected=g.Expected
        self.right.vm.globals().EventBody=g.EventBody
        self.right.run('''e=R:Decode(EventBody);R.data.events[e.id]=e
          R.data.signups[e.id]={sentinel={eventID=e.id,playerKey='sentinel',mainName='Sentinel',revision=0,
            epoch=1,response='no',note='old consistent data',offers={}}}
          Original=R:Encode(R.data.signups[e.id])''')
        self.initial=self.right.vm.globals().Original

    def start(self, bulk_left=0, bulk_right=0):
        self.right.run("assert(R:Send('GET',{eventID=e.id,projection='signups'},'WHISPER','Leader'))")
        self.left.vm.globals().BulkCount=bulk_left;self.right.vm.globals().BulkCount=bulk_right
        self.left.run('Bulk(BulkCount)');self.right.run('Bulk(BulkCount)')

    def step(self, seconds=.1):
        for c in [self.left,self.right]:c.run('advance('+str(seconds)+')')
        for i,(sender,receiver)in enumerate([(self.left,self.right),(self.right,self.left)]):
            sent=sender.vm.globals().sent
            while self.delivered[i]<len(sent):
                self.delivered[i]+=1;p=sent[self.delivered[i]]
                row=[p[j]for j in range(1,7)];self.wire.append(row)
                version,ident,scope,part,count,digest,fragment=row[1].split('|',6)
                key=(row[3],ident,scope)
                assembly=self.parts.setdefault(key,{'parts':{},'first_at':row[5]})
                assembly['parts'][int(part)]=fragment
                if len(assembly['parts'])==int(count):
                    body=''.join(assembly['parts'][n]for n in range(1,int(count)+1))
                    envelope=sender.vm.globals().R.Decode(sender.vm.globals().R,body)
                    assert envelope is not None
                    self.messages.append({'sender':row[3],'kind':envelope.kind,'first_at':assembly['first_at'],'last_at':row[5],
                      'packets':int(count),'transfer':envelope.data.transfer or (envelope.data.id if envelope.kind=='TRANSFER'else None),
                      'page':envelope.data.page,'digest':envelope.data.digest if envelope.kind=='TRANSFER'else None})
                    del self.parts[key]
                if row[2]=='GUILD'or row[4]==receiver.vm.globals().player:
                    receiver.vm.globals().R.ReceivePacket(receiver.vm.globals().R,row[0],row[1],row[2],row[3])
        # Actual Sync PAGE apply retains old unrelated rows and atomically adds four new rows.
        current=self.right.vm.globals().R.data.signups['paging-event']
        present=[current['player'+str(n)]is not None for n in range(1,5)]
        assert all(present)or not any(present),'partial business snapshot became visible'
        if all(present)and self.committed_at is None:self.committed_at=self.right.vm.globals().clock

    def run(self, seconds, stop_on_commit=False):
        for _ in range(round(seconds*10)):
            self.step()
            if stop_on_commit and self.committed_at is not None:return

    def assert_committed(self):
        assert self.committed_at is not None,'paged business snapshot never committed'
        self.right.run('''local all={};for n=1,4 do local s=R.data.signups[e.id]['player'..n]
          assert(s and s.revision==1 and #s.offers==20 and s.offers[20].observation.gs==5000)
          all[s.playerKey]=s
          end;Received=R:Encode(all);assert(R.data.signups[e.id].sentinel.note=='old consistent data')
          assert(native.writes==0)''')
        assert self.right.vm.globals().Received==self.expected,'complete business state differs'
        self.left.run('assert(native.writes==0)')
