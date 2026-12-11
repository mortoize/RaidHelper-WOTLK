"""Actual TOC and saved-data pruning; counters observe real iteration and codec calls."""
import test_runtime


def client(source=None):
    original=test_runtime.SOURCE
    try:
        if source is not None:
            from pathlib import Path
            test_runtime.SOURCE=Path(source)
        c=test_runtime.Client()
    finally:test_runtime.SOURCE=original
    c.run('''R=MortoizesRaidHelper;R.jobs={};R.sendQueue={};sent={}
      Day=1440;NowCivil=R:Civil(R:ServerDate());R.ServerNow=function()return NowCivil end
      R.data.events={};R.data.signups={};R.data.public={};R.data.operations={};R.data.tombstones={};R.outbox={}
      R.db.organizerPrivate={};R.db.journal={};R.db.nativeQuarantine={}
      function Put(id,age,coordinator)
        local e=R:NewEvent();e.id=id;e.coordinator=coordinator or 'Member';e.title='Event '..id
        e.start=R:AddMinutes(R:ServerDate(),age);e.epoch=3;e.revision=7;e.state='archived'
        R.data.events[id]=e;return e
      end
      function Signup(id,key)
        local s={eventID=id,playerKey=key,mainName=key,revision=1,epoch=3,response='maybe',note='saved note',offers={}}
        R.data.signups[id]=R.data.signups[id]or {};R.data.signups[id][key]=s;return s
      end
      function Box(key,id,state,savedAt)R.outbox[key]={request={eventID=id},state=state,savedAt=savedAt}end
      EncodeCalls=0;PublicCalls=0;SignupCalls=0;OutboxScans=0;OutboxVisits=0
      local encode,event,signup,pairs0=R.Encode,R.PublicEvent,R.PublicSignup,pairs
      R.Encode=function(self,...)EncodeCalls=EncodeCalls+1;return encode(self,...)end
      R.PublicEvent=function(self,...)PublicCalls=PublicCalls+1;return event(self,...)end
      R.PublicSignup=function(self,...)SignupCalls=SignupCalls+1;return signup(self,...)end
      pairs=function(t)
        local iterator,state,key=pairs0(t)
        if t==R.outbox then
          OutboxScans=OutboxScans+1
          return function(s,k)local next,value=iterator(s,k);if next~=nil then OutboxVisits=OutboxVisits+1 end;return next,value end,state,key
        end
        return iterator,state,key
      end
      function ResetCounts()EncodeCalls=0;PublicCalls=0;SignupCalls=0;OutboxScans=0;OutboxVisits=0 end
      function State()return {data=R.data,outbox=R.outbox,private=R.db.organizerPrivate,journal=R.db.journal,
        quarantine=R.db.nativeQuarantine,cacheFull=R.cacheFull,cacheBytes=R.cacheBytes,serial=R.db.serial}end''')
    return c


def plain(v):
    return {str(k):plain(x)for k,x in v.items()}if hasattr(v,'items')else v
