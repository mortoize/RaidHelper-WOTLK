"""B08: retained business data, exact boundaries, failure consistency and real work."""
import unittest
from prune_fixture import client


class PruneCacheTests(unittest.TestCase):
    def test_outbox_is_scanned_once_for_cleanup_and_once_for_all_event_protection(self):
        c=client();c.run('''for n=1,250 do Put('e'..n,-200*Day);Box('b'..n,'e'..n,'pending',NowCivil)end
          ResetCounts();R:PruneCache()
          assert(OutboxScans==2 and OutboxVisits==500,'outbox rescanned for each event')
          assert(R.cacheFull and R.data.events.e1 and R.data.events.e250)''')

    def test_known_outside_records_skip_serialization_but_keep_fences_and_protected_data(self):
        c=client();c.run('''Put('past',-31*Day);Put('future',61*Day);Put('kept',0);Put('private',-400*Day)
          R.db.organizerPrivate.private={};Signup('past','old');Signup('kept','current')
          R.data.public.past={payload='old public'};R.data.public.kept={payload='kept public'}
          R.data.tombstones.future={kind='delete',epoch=9,revision=11}
          ResetCounts();R:PruneCache()
          assert(PublicCalls==2 and SignupCalls==1 and EncodeCalls==4,'serialized records already selected for retention removal')
          assert(not R.data.events.past and not R.data.events.future and not R.data.public.past and not R.data.signups.past)
          assert(R.data.events.kept and R.data.public.kept and R.data.signups.kept.current)
          assert(R.data.events.private and R.db.organizerPrivate.private)
          assert(R.data.tombstones.past.kind=='cacheFence'and R.data.tombstones.past.epoch==3 and R.data.tombstones.past.revision==7)
          assert(R.data.tombstones.future.kind=='delete'and R.data.tombstones.future.epoch==9)''')

    def test_retention_uses_strict_server_minute_boundaries(self):
        c=client();c.run('''Put('pastExact',-30*Day);Put('pastOut',-30*Day-1)
          Put('futureExact',60*Day);Put('futureOut',60*Day+1)
          R:PruneCache();assert(R.data.events.pastExact and R.data.events.futureExact)
          assert(not R.data.events.pastOut and not R.data.events.futureOut and not R.cacheFull)''')

    def test_coordinator_and_ack_protection_keep_exact_180day_boundary(self):
        c=client();c.run('''Put('ownExact',-180*Day,'Leader');Put('ownOld',-180*Day-1,'Leader')
          Put('ackExact',-180*Day);Put('ackOld',-180*Day-1)
          Box('a','ackExact','ack',NowCivil);Box('b','ackOld','ack',NowCivil)
          R:PruneCache();assert(R.data.events.ownExact and R.data.events.ackExact)
          assert(not R.data.events.ownOld and not R.data.events.ackOld)
          assert(R.outbox.a and R.outbox.b)''')

    def test_pending_private_journal_quarantine_and_recent_own_events_ignore_soft_caps(self):
        c=client();c.run('''for n=1,105 do Put('pending'..n,-400*Day);Box('p'..n,'pending'..n,'unavailable',NowCivil)end
          Put('private',-400*Day);R.db.organizerPrivate.private={pending={}}
          Put('journal',-400*Day);R.db.journal.journal={uncertain=true,kind='publication'}
          Put('quarantine',-400*Day);R.db.nativeQuarantine[R.scope..':quarantine']={reason='UNCERTAIN'}
          Put('own',90*Day,'Leader');R:PruneCache()
          assert(R.cacheFull and R.data.events.pending1 and R.data.events.pending105)
          assert(R.data.events.private and R.data.events.journal and R.data.events.quarantine and R.data.events.own)
          assert(R.db.journal.journal.uncertain and R.db.nativeQuarantine[R.scope..':quarantine'].reason=='UNCERTAIN')''')

    def test_expired_ack_and_operation_cleanup_preserve_exact_boundary(self):
        c=client();c.run('''Put('expired',-100*Day);Put('boundary',-100*Day)
          Box('gone','expired','ack',NowCivil-180*Day-1);Box('keep','boundary','ack',NowCivil-180*Day)
          Box('unknown','boundary','ack',nil);Box('pending','unrelated','pending',NowCivil-400*Day)
          R.data.operations={gone={at=NowCivil-180*Day-1},exact={at=NowCivil-180*Day},unknown={}}
          R:PruneCache();assert(not R.outbox.gone and R.outbox.keep and R.outbox.unknown and R.outbox.pending)
          assert(not R.data.operations.gone and R.data.operations.exact and R.data.operations.unknown)
          assert(not R.data.events.expired and R.data.events.boundary)''')

    def test_count_cap_removes_oldest_unprotected_inside_records_after_outside_records(self):
        c=client();c.run('''for n=1,101 do Put('inside'..n,n)end;Put('outside',-31*Day)
          R:PruneCache();assert(not R.data.events.outside and not R.data.events.inside1)
          local count=0;for _ in pairs(R.data.events)do count=count+1 end;assert(count==100 and not R.cacheFull)
          assert(R.data.events.inside2 and R.data.events.inside101)''')

    def test_retained_codec_failure_uses_original_conservative_estimates(self):
        c=client();c.run('''Put('kept',0);local s=Signup('kept','large');s.note=string.rep('x',65537)
          R.data.public.kept={payload=string.rep('y',65537)}
          local eventSize=#R:Encode(R:PublicEvent(R.data.events.kept));ResetCounts();R:PruneCache()
          assert(R.data.events.kept and R.cacheBytes==eventSize+65536+16384 and not R.cacheFull)
          R.data.events.kept.description=string.rep('z',65537);R:PruneCache()
          assert(R.data.events.kept and R.cacheBytes==65536+65536+16384 and not R.cacheFull)''')

    def test_failure_does_not_apply_staged_event_deletions_and_retry_recovers(self):
        c=client();c.run('''Put('outside',-31*Day);Put('kept',0);Signup('outside','old');R.data.public.outside={payload='keep until success'}
          R.cacheBytes=123;R.cacheFull=true;local encode=R.Encode;local marker={}
          R.Encode=function()error(marker)end
          local ok,err=pcall(R.PruneCache,R);assert(not ok and err==marker)
          assert(R.data.events.outside and R.data.signups.outside.old and R.data.public.outside)
          assert(not R.data.tombstones.outside and R.cacheBytes==123 and R.cacheFull)
          R.Encode=encode;R:PruneCache();assert(not R.data.events.outside and R.data.events.kept and not R.cacheFull)''')

    def test_outbox_index_is_request_local_and_current_replacements_are_observed(self):
        c=client();c.run('''Put('a',-400*Day);Box('pending','a','pending',NowCivil);R:PruneCache();assert(R.data.events.a)
          R.outbox.pending.request.eventID='b';Put('b',-400*Day);R:PruneCache();assert(not R.data.events.a and R.data.events.b)
          R.outbox={};R:PruneCache();assert(not R.data.events.b)
          Put('c',-400*Day);Box('new','c','pending',NowCivil);R:PruneCache();assert(R.data.events.c)
          R.outbox.new.state='ack';R:PruneCache();assert(not R.data.events.c)''')

    def test_missing_data_clock_and_empty_events_keep_native_early_return_behavior(self):
        c=client();c.run('''local data=R.data;R.data=nil;R.cacheBytes=17;R:PruneCache();assert(R.cacheBytes==17 and EncodeCalls==0)
          R.data=data;local now=R.ServerNow;R.ServerNow=function()return nil end;Box('old','x','ack',0)
          R:PruneCache();assert(R.outbox.old and R.cacheBytes==17 and EncodeCalls==0)
          R.ServerNow=now;R.outbox={bad={state='pending'}};ResetCounts();R:PruneCache()
          assert(OutboxScans==1 and OutboxVisits==1 and EncodeCalls==0 and R.cacheBytes==0 and not R.cacheFull)''')

    def test_malformed_pending_request_aborts_before_event_deletion(self):
        c=client();c.run('''Put('outside',-31*Day);R.outbox={bad={state='pending'}};R.cacheBytes=99
          local ok=pcall(R.PruneCache,R);assert(not ok and R.data.events.outside and not R.data.tombstones.outside and R.cacheBytes==99)''')

    def test_actual_valid_large_signup_history_hits_byte_cap_before_event_count_cap(self):
        c=client();c.run('''local offers={}
          for n=1,20 do local build=(n-1)%2+1;local name='Character'..math.ceil(n/2)
            offers[n]={id=name..':'..build,characterKey=R:NameKey(name),characterName=name,class='PALADIN',build=build,
              spec='Holy',role='HEAL',observation={build=build,gs=5000,gls=4500,observedAt=100,observedSpec='Holy',
              source=string.rep('s',80),modelVersion=string.rep('m',80),provenance={gs=string.rep('g',160),gls=string.rep('l',60)}}}
          end
          for n=1,8 do local id=string.format('b%02d',n);local e=Put(id,n)
            for p=1,200 do local s=Signup(id,string.format('p%03d',p));s.note=string.rep('n',240);s.offers=offers
              if p==1 then assert(R:ValidateSignup(e,s,nil,true));local size=#R:Encode(R:PublicSignup(s));assert(size>14000 and size<16000)end
            end
          end
          R:PruneCache();assert(not R.cacheFull and R.cacheBytes<=16777216)
          local count=0;for _ in pairs(R.data.events)do count=count+1 end;assert(count==5,'byte cap did not retain the maximal five-event suffix')
          assert(not R.data.events.b01 and not R.data.events.b02 and not R.data.events.b03)
          assert(R.data.events.b04 and R.data.events.b08 and R.data.signups.b04.p200)''')

    def test_other_scope_quarantine_and_unrelated_pending_requests_do_not_pin_event(self):
        c=client();c.run('''Put('outside',-400*Day);Box('other','unrelated','pending',NowCivil)
          R.db.nativeQuarantine['OtherScope:outside']={uncertain=true}
          R:PruneCache();assert(not R.data.events.outside and R.db.nativeQuarantine['OtherScope:outside'])
          assert(R.outbox.other and R.data.tombstones.outside.kind=='cacheFence')''')

    def test_second_prune_is_stable_and_saved_data_reinitialization_keeps_protections(self):
        c=client();c.run('''Put('outside',-31*Day);Put('pending',-400*Day);Box('keep','pending','pending',NowCivil)
          R.db.journal.pending={uncertain=true};R:PruneCache();local bytes=R.cacheBytes
          R:PruneCache();assert(R.cacheBytes==bytes and not R.data.events.outside and R.data.events.pending)
          local saved=R:Copy(R.db);saved.ownOutbox[R.scope]=R:Copy(R.outbox)
          assert(R:Init(saved,{profile=R:Copy(R.profile)}));R:PruneCache()
          assert(R.data.events.pending and not R.data.events.outside and R.db.journal.pending.uncertain)
          assert(R.outbox.keep and R.data.tombstones.outside.kind=='cacheFence')''')


if __name__=='__main__':unittest.main(verbosity=2)
