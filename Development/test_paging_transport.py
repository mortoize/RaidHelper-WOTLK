"""B07 N09: actual paced request/header/page/reassembly/business-apply chains."""
import unittest
from paging_transport_fixture import Pair, client


class PagingTransportTests(unittest.TestCase):
    def test_two_way_300_valid_bulk_messages_do_not_expire_signup_transfer(self):
        pair=Pair();pair.start(300,300);pair.run(600,stop_on_commit=True);pair.assert_committed()
        self.assertLess(pair.committed_at,450)
        self.assertGreater(pair.left.vm.globals().Pending(),0,'bulk did not exercise overlap')
        request=next(m for m in pair.messages if m['sender']=='Member'and m['kind']=='TARGETGET')
        self.assertLess(request['last_at'],10,'control did not bypass receiver bulk')

    def test_idle_wire_peers_apply_only_complete_validated_business_snapshot(self):
        pair=Pair();pair.start();pair.run(450,stop_on_commit=True);pair.assert_committed()
        self.assertLess(pair.committed_at,350)

    def test_request_wait_clock_starts_after_final_native_send_and_has_a_bounded_queue_deadline(self):
        c=client('Member')
        c.run('''R.logicalImports={}
          local header={id='clock',kind='PAGE',bytes=20000,pages=2,digest=string.rep('a',64)}
          assert(R:HandleMessage('TRANSFER',header,'WHISPER','Leader'))
          local key='leader:clock';local t=R.logicalImports[key];assert(t and t.phase=='queued'and t.at==clock)
          local queued=t.at;combat=true;advance(40);assert(R.logicalImports[key]==t and t.phase=='queued')
          combat=false;advance(3);assert(t.phase=='waiting'and t.at>=queued+40)
          clock=t.at+119.9;R:ExpireLogicalImport(key,t);assert(R.logicalImports[key]==t)
          clock=t.at+120;R:ExpireLogicalImport(key,t);assert(R.logicalImports[key]==nil)''')

    def test_failed_targetget_admission_discards_only_its_new_import(self):
        c=client('Member');c.run('''Bulk(1024)
          local header={id='limit',kind='PAGE',bytes=20000,pages=2,digest=string.rep('a',64)}
          local ok,why=R:HandleMessage('TRANSFER',header,'WHISPER','Leader')
          assert(not ok and why=='QUEUE_LIMIT'and R.logicalImports['leader:limit']==nil and Pending()==1024)''')

    def test_failed_transfer_header_admission_rolls_back_export_and_timer(self):
        c=client('Leader');c.run('''Bulk(1024)
          local ok,why=R:Send('PAGE',{text=string.rep('x',40000)},'WHISPER','Member')
          assert(not ok and why=='QUEUE_LIMIT'and not next(R.logicalExports))
          for key in pairs(R.jobs)do assert(not key:match('^logicalExport:'))end;assert(Pending()==1024)''')

    def test_native_send_error_keeps_packet_tokens_and_waiter_until_success(self):
        c=client('Member');c.run('''local header={id='native-error',kind='PAGE',bytes=20000,pages=2,digest=string.rep('a',64)}
          assert(R:HandleMessage('TRANSFER',header,'WHISPER','Leader'))
          local t=R.logicalImports['leader:native-error'];local count=Pending();local packet,bytes=R.packetTokens,R.byteTokens
          local nativeSend=SendAddonMessage;local marker={};SendAddonMessage=function()error(marker)end
          local ok,err=pcall(R.TransportTick,R);assert(not ok and err==marker)
          assert(Pending()==count and R.packetTokens==packet and R.byteTokens==bytes and t.phase=='queued')
          assert(R.jobs.transport);SendAddonMessage=nativeSend;advance(3)
          assert(t.phase=='waiting'and Pending()==0 and #sent>0)''')

    def test_queued_request_expiry_cancels_packets_and_cannot_send_after_combat(self):
        c=client('Member');c.run('''local header={id='cancel',kind='PAGE',bytes=20000,pages=2,digest=string.rep('a',64)}
          assert(R:HandleMessage('TRANSFER',header,'WHISPER','Leader'));combat=true;advance(121)
          assert(R.logicalImports['leader:cancel']==nil and Pending()==0)
          combat=false;advance(3);assert(#sent==0 and R.lastTransportError.code=='QUEUE_DEADLINE')''')

    def test_expired_import_and_export_are_rejected_even_before_late_timer_runs(self):
        c=client('Leader');c.run('''assert(R:Send('PAGE',{text=string.rep('x',40000)},'WHISPER','Member'))
          local id,t=next(R.logicalExports);clock=t.at+120
          assert(not R:HandleMessage('TARGETGET',{transfer=id,page=1},'WHISPER','Member'))
          assert(R.logicalExports[id]==nil)''')
        c=client('Member');c.run('''local header={id='late',kind='PAGE',bytes=20000,pages=2,digest=string.rep('a',64)}
          assert(R:HandleMessage('TRANSFER',header,'WHISPER','Leader'));local t=R.logicalImports['leader:late'];clock=t.at+120
          assert(not R:HandleMessage('TRANSFER_PAGE',{transfer='late',page=1,fragment=string.rep('x',10000)},'WHISPER','Leader'))
          assert(R.logicalImports['leader:late']==nil)''')

    def test_active_wire_message_finishes_before_control_and_page_priority(self):
        c=client('Leader');c.run('''assert(R:Send('INDEX',{index={},padding=string.rep('x',7000)},'WHISPER','Member'))
          R:TransportTick();assert(#sent==1)
          assert(R:Send('TARGETGET',{transfer='first',page=1},'WHISPER','Member'))
          assert(R:Send('TRANSFER_PAGE',{transfer='next',page=1,fragment=string.rep('y',7000)},'WHISPER','Member'))
          assert(R:Send('INDEX',{index={},marker='last'},'WHISPER','Member'));Drain()
          local all=Messages();assert(#all==4 and all[1].kind=='INDEX'and all[2].kind=='TARGETGET')
          assert(all[3].kind=='TRANSFER_PAGE'and all[4].data.marker=='last')
          for _,m in ipairs(all)do assert(m.last-m.first<120,'priority expired an active wire assembly')end''')

    def test_control_burst_is_bounded_and_page_bulk_lanes_both_progress(self):
        c=client('Leader');c.run('''for n=1,2 do assert(R:Send('INDEX',{index={},marker=n},'WHISPER','Member'))end
          for n=1,10 do assert(R:Send('TARGETGET',{transfer='control'..n,page=1},'WHISPER','Member'))end
          for n=1,2 do assert(R:Send('TRANSFER_PAGE',{transfer='page'..n,page=1,fragment='x'},'WHISPER','Member'))end
          Drain();local all=Messages();assert(#all==14)
          for n=1,4 do assert(all[n].data.transfer=='control'..n)end
          assert(all[5].data.transfer=='page1')
          for n=5,8 do assert(all[n+1].data.transfer=='control'..n)end
          assert(all[10].kind=='INDEX'and all[10].data.marker==1)
          assert(all[11].data.transfer=='control9'and all[12].data.transfer=='control10')
          assert(all[13].data.transfer=='page2'and all[14].data.marker==2)''')

    def test_priority_holes_do_not_lose_capacity_or_append_over_existing_packets(self):
        c=client('Leader');c.run('''Bulk(1020)
          for n=1,4 do assert(R:Send('TARGETGET',{transfer='request'..n,page=1},'WHISPER','Member'))end
          assert(Pending()==1024)
          for n=1,4 do clock=clock+1;R:TransportTick()end
          assert(Pending()==1020 and R.sendQueue[1]and R.sendQueue[1021]==nil)
          for n=1,4 do assert(R:Send('TARGETGET',{transfer='new'..n,page=1},'WHISPER','Member'))end
          assert(Pending()==1024 and R.sendQueue[1]and R.sendQueue[1028])
          local ok,why=R:Send('INDEX',{index={}},'WHISPER','Member');assert(not ok and why=='QUEUE_LIMIT')
          Drain();assert(#sent==1028 and next(R.sendQueue)==nil)''')

    def test_export_header_clock_tracks_successful_native_completion(self):
        c=client('Leader');c.run('''combat=true
          assert(R:Send('PAGE',{text=string.rep('x',40000)},'WHISPER','Member'))
          local id,t=next(R.logicalExports);local at=t.at;assert(t.phase=='queued')
          advance(40);assert(t.at==at and t.phase=='queued')
          combat=false;advance(3);assert(t.phase=='ready'and t.at>=at+40 and Pending()==0)
          clock=t.at+119.9;R:ExpireLogicalExport(id,t);assert(R.logicalExports[id]==t)
          clock=t.at+120;R:ExpireLogicalExport(id,t);assert(R.logicalExports[id]==nil)''')

    def test_old_import_expiry_callback_cannot_delete_replacement_or_start_its_wait(self):
        c=client('Member');c.run('''local h={id='same',kind='PAGE',bytes=20000,pages=2,digest=string.rep('a',64)}
          assert(R:HandleMessage('TRANSFER',h,'WHISPER','Leader'))
          local key='leader:same';local old=R.logicalImports[key];local expire=R.jobs['logicalImport:'..key].run
          R:DropLogicalImport(key,old);assert(R:HandleMessage('TRANSFER',h,'WHISPER','Leader'))
          local fresh=R.logicalImports[key];local freshTimer=R.jobs['logicalImport:'..key]
          assert(fresh~=old);expire();assert(R.logicalImports[key]==fresh and R.jobs['logicalImport:'..key]==freshTimer)
          R:TransportTick();assert(fresh.phase=='queued'and old.phase=='queued')
          Drain();assert(fresh.phase=='waiting'and old.phase=='queued')''')

    def test_missing_native_sender_does_not_consume_or_complete_request(self):
        c=client('Member');c.run('''local h={id='missing',kind='PAGE',bytes=20000,pages=2,digest=string.rep('a',64)}
          assert(R:HandleMessage('TRANSFER',h,'WHISPER','Leader'));local t=R.logicalImports['leader:missing']
          local nativeSend=SendAddonMessage;SendAddonMessage=nil;local count=Pending();advance(3)
          assert(Pending()==count and t.phase=='queued'and #sent==0)
          SendAddonMessage=nativeSend;advance(3);assert(Pending()==0 and t.phase=='waiting')''')

    def test_real_scope_change_inside_native_hook_cannot_complete_old_request(self):
        c=client('Member');c.run('''local h={id='scope',kind='PAGE',bytes=20000,pages=2,digest=string.rep('a',64)}
          assert(R:HandleMessage('TRANSFER',h,'WHISPER','Leader'));local t=R.logicalImports['leader:scope']
          local nativeSend=SendAddonMessage;SendAddonMessage=function(...)
            guild='NextGuild';R.driver:GetScript('OnEvent')(R.driver,'PLAYER_GUILD_UPDATE','player');nativeSend(...)
          end
          R:TransportTick();assert(t.phase=='queued'and Pending()==0 and not next(R.logicalImports))
          assert(R.guild=='NextGuild'and native.writes==0)''')

    def test_sync_disable_pauses_request_then_launcher_resumes_actual_native_send(self):
        c=client('Member');c.run('''R:InitLauncher()
          local h={id='sync',kind='PAGE',bytes=20000,pages=2,digest=string.rep('a',64)}
          assert(R:HandleMessage('TRANSFER',h,'WHISPER','Leader'));local t=R.logicalImports['leader:sync']
          R.profile.sync=false;advance(40);assert(t.phase=='queued'and #sent==0 and Pending()>0)
          R.profile.sync=true;R:UpdateLauncher();advance(3);assert(t.phase=='waiting'and Pending()==0)''')

    def test_private_acl_revocation_cancels_whole_header_and_its_export(self):
        c=client('Leader');c.run('''local allowed=true;R.CanOrganize=function()return allowed end;R.data.events.private={id='private'}
          assert(R:Send('DRAFT_COMMIT',{eventID='private',text=string.rep('p',40000)},'WHISPER','Member'))
          R:TransportTick();assert(#sent==1 and Pending()>0)
          allowed=false;clock=clock+1;R:TransportTick()
          assert(Pending()==0 and not next(R.logicalExports)and #sent==1 and R.lastTransportError.code=='PRIVATE_ACL')''')

    def test_native_reentry_does_not_duplicate_active_packet_or_skip_token_charge(self):
        c=client('Leader');c.run('''Bulk(3);local nativeSend=SendAddonMessage;local nested=false
          SendAddonMessage=function(...)
            if not nested then nested=true;assert(R:Send('TARGETGET',{transfer='nested',page=1},'WHISPER','Member'));R:TransportTick()end
            nativeSend(...)
          end
          local tokens=R.packetTokens;R:TransportTick();assert(#sent==1 and R.packetTokens==tokens-1)
          Drain();assert(#sent==4 and Pending()==0);local all=Messages()
          assert(all[1].kind=='INDEX'and all[2].kind=='TARGETGET'and #all==4)''')

    def test_successful_native_return_time_owns_wait_clock(self):
        c=client('Member');c.run('''local h={id='return-time',kind='PAGE',bytes=20000,pages=2,digest=string.rep('a',64)}
          assert(R:HandleMessage('TRANSFER',h,'WHISPER','Leader'));local t=R.logicalImports['leader:return-time']
          local nativeSend=SendAddonMessage;SendAddonMessage=function(...)clock=clock+7;nativeSend(...)end
          Drain();assert(t.phase=='waiting'and t.at==sent[#sent][6]and t.at>=7)''')

    def test_nonmember_target_is_canceled_before_native_send(self):
        c=client('Leader');c.run('''assert(R:Send('PAGE',{text=string.rep('x',40000)},'WHISPER','Member'))
          local old=R.Member;R.Member=function(self,name)if name=='Member'then return nil end;return old(self,name)end
          R:TransportTick();assert(#sent==0 and Pending()==0 and not next(R.logicalExports))
          assert(R.lastTransportError.code=='NOT_MEMBER')''')

    def test_large_control_named_payload_cannot_take_small_control_priority(self):
        c=client('Leader');c.run('''assert(R:Send('INDEX',{index={},marker='normal'},'WHISPER','Member'))
          assert(R:Send('TARGETGET',{transfer='large',page=1,padding=string.rep('x',1000)},'WHISPER','Member'))
          assert(R:Send('TARGETGET',{transfer='small',page=1},'WHISPER','Member'));Drain()
          local all=Messages();assert(all[1].data.transfer=='small'and all[2].data.marker=='normal')
          assert(all[3].data.transfer=='large')''')

    def test_long_valid_scope_and_header_metadata_keep_transfer_control_priority(self):
        c=client('Leader');c.run('''R.scope=string.rep('realm',40);Bulk(300)
          assert(R:Send('PAGE',{eventID=string.rep('e',48),generation=string.rep('g',64),projection='signups',text=string.rep('x',40000)},'WHISPER','Member'))
          advance(8)
          local all=Messages();assert(#all>0 and all[1].kind=='TRANSFER','long header lost control priority')
          assert(Pending()>290)''')

    def test_lost_response_times_out_without_partial_apply_and_explicit_retry_recovers(self):
        pair=Pair();pair.start()
        for _ in range(100):
            pair.step()
            if pair.right.vm.globals().R.logicalImports and len(list(pair.right.vm.globals().R.logicalImports.items())):
                break
        pair.left.run('NativeSender=SendAddonMessage;SendAddonMessage=nil')
        pair.run(130)
        self.assertIsNone(pair.committed_at)
        self.assertEqual(pair.initial,pair.right.run('return R:Encode(R.data.signups[e.id])'))
        pair.left.run('SendAddonMessage=NativeSender')
        pair.start();pair.run(450,stop_on_commit=True);pair.assert_committed()

    def test_event_revision_change_during_transfer_rejects_complete_stale_snapshot(self):
        pair=Pair();pair.start()
        for _ in range(100):
            pair.step()
            if pair.right.vm.globals().R.logicalImports and list(pair.right.vm.globals().R.logicalImports.items()):break
        pair.right.run('R.data.events[e.id].revision=2')
        pair.run(450)
        self.assertIsNone(pair.committed_at)
        self.assertEqual(pair.initial,pair.right.run('return R:Encode(R.data.signups[e.id])'))
        self.assertEqual(0,pair.right.vm.globals().native.writes)

    def test_logical_payload_digest_mismatch_cannot_apply_partial_or_complete_signup_rows(self):
        pair=Pair();pair.start()
        for _ in range(100):
            pair.step()
            if pair.right.vm.globals().R.logicalImports and list(pair.right.vm.globals().R.logicalImports.items()):break
        # A peer may advertise any 64-character hash. Keep the page body and
        # signup generation completely valid, isolating the logical hash guard.
        pair.right.run('''local _,t=next(R.logicalImports);assert(t)
          t.header.digest=string.rep('a',64)''')
        pair.run(450)
        self.assertIsNone(pair.committed_at)
        self.assertEqual(pair.initial,pair.right.run('return R:Encode(R.data.signups[e.id])'))
        self.assertEqual(0,pair.right.vm.globals().native.writes)

    def test_ready_business_proposal_order_survives_later_large_paged_proposal(self):
        from test_integration import bridge
        pair=Pair()
        for c in [pair.left,pair.right]:
            c.run('''e.coordinator='Member';e.organizers[#e.organizers+1]='Member'
              R.data.policy.roles.organize.characters.member=true
              R.db.authority[e.id]={verified=true,scope=R.scope,epoch=e.epoch,coordinator='Member'}''')
            bridge(c)
            c.run('BeforeDraft=M.premadeDraft;BeforeNative=native.writes')
        pair.left.run('''local old={eventID=e.id,epoch=e.epoch,baseRevision=0,
            draft={eventID=e.id,scope=R.scope,planName='OLD',slots={}}}
          local newer=R:Copy(old);newer.draft.planName='NEW'..string.rep('n',39997)
          assert(A.PreviewPrivateDraftImport(old).ok and A.PreviewPrivateDraftImport(newer).ok)
          Bulk(100);assert(R:Send('DRAFT_PROPOSAL',old,'WHISPER','Member'))
          assert(R:Send('DRAFT_PROPOSAL',newer,'WHISPER','Member'))''')
        pair.run(600)
        pair.right.run('''local p=R.db.organizerPrivate[e.id]
          assert(p and p.proposal and #p.proposal.draft.planName==40000 and p.proposal.draft.planName:sub(1,3)=='NEW',
            'older ready proposal overtook the newer paged proposal')
          assert(M.premadeDraft==BeforeDraft and native.writes==BeforeNative,'proposal implicitly applied an MRC/native plan')''')

    def test_first_valid_signup_request_keeps_compare_and_swap_order_before_paged_request(self):
        pair=Pair()
        for c in [pair.left,pair.right]:
            c.run('''e.coordinator='Member';e.organizers[#e.organizers+1]='Member'
              R.data.policy.roles.organize.characters.member=true
              R.db.authority[e.id]={verified=true,scope=R.scope,epoch=e.epoch,coordinator='Member'}
              e.start=R:AddMinutes(R:ServerDate(),120);e.invite=R:AddMinutes(e.start,-15)
              e.deadline=R:AddMinutes(R:ServerDate(),60);assert(R:ValidateEvent(e,true))
              local identity={playerKey='leader',mainName='Leader',characters={leader=true},revision=1}
              for n=1,10 do local name='Character'..n;local key=R:NameKey(name);identity.characters[key]=true
                R.roster[key]={name=name,index=1,rank='Raider',level=80,class='PALADIN',online=true}
              end
              R.data.identities.leader=identity''')
        pair.left.run('''local first={eventID=e.id,eventRevision=e.revision,epoch=e.epoch,scope=R.scope,
            operationID='first-ready',playerKey='leader',baseRevision=0,response='maybe',note='FIRST',offers={}}
          local second=R:PublicSignup(R.data.signups[e.id].player1)
          second.operationID='second-paged';second.scope=R.scope;second.playerKey='leader';second.baseRevision=0
          second.revision=nil;second.note='SECOND'
          assert(R:ValidateSignup(e,first,R.data.identities.leader))
          assert(R:ValidateSignup(e,second,R.data.identities.leader))
          local body=R:Encode(second,16384);assert(body and #body>10000)
          Bulk(100);assert(R:Send('OWN_REQUEST',first,'WHISPER','Member'))
          assert(R:Send('OWN_REQUEST',second,'WHISPER','Member'))''')
        pair.run(450)
        pair.right.run('''local accepted=R.data.signups[e.id].leader
          assert(accepted and accepted.revision==1 and accepted.note=='FIRST'and accepted.operationID=='first-ready',
            'later paged request changed which compare-and-swap operation was accepted')
          assert(R.data.operations['leader:first-ready']and not R.data.operations['leader:second-paged'])
          assert(native.writes==0)''')

    def test_large_own_request_gets_complete_paged_ack_without_duplicate_acceptance(self):
        pair=Pair()
        for c in [pair.left,pair.right]:
            c.run('''e.coordinator='Member';e.organizers[#e.organizers+1]='Member'
              R.data.policy.roles.organize.characters.member=true
              R.db.authority[e.id]={verified=true,scope=R.scope,epoch=e.epoch,coordinator='Member'}
              e.start=R:AddMinutes(R:ServerDate(),120);e.invite=R:AddMinutes(e.start,-15)
              e.deadline=R:AddMinutes(R:ServerDate(),60);assert(R:ValidateEvent(e,true))
              local identity={playerKey='leader',mainName='Leader',characters={leader=true},revision=1}
              for n=1,10 do local name='Character'..n;local key=R:NameKey(name);identity.characters[key]=true
                R.roster[key]={name=name,index=1,rank='Raider',level=80,class='PALADIN',online=true}
              end
              R.data.identities.leader=identity''')
        pair.left.run('''local req=R:PublicSignup(R.data.signups[e.id].player1)
          req.operationID='large-ack';req.scope=R.scope;req.playerKey='leader';req.mainName='Leader'
          req.baseRevision=0;req.revision=nil;req.note='BIG ACK'
          assert(R:ValidateSignup(e,req,R.data.identities.leader));local body=R:Encode(req,16384);assert(body and #body>10000)
          R.outbox['large-ack']={request=req,digest=R:SHA256(body),state='pending',attempts=0,savedAt=R:ServerNow()}
          R:RetryOwn(R.outbox['large-ack'])''')
        for _ in range(6000):
            pair.step()
            if pair.left.vm.globals().R.outbox['large-ack'].state=='ack':break
        pair.left.run('''local item=R.outbox['large-ack']
          assert(item.state=='ack'and item.revision==1 and item.accepted and #item.accepted.offers==20,
            'large accepted request never returned its complete acknowledgment')
          assert(item.attempts<=3 and item.accepted.note=='BIG ACK'and native.writes==0)''')
        pair.right.run('''local s=R.data.signups[e.id].leader
          assert(s and s.revision==1 and s.operationID=='large-ack')
          local count=0;for key in pairs(R.data.operations)do if key=='leader:large-ack'then count=count+1 end end
          assert(count==1 and native.writes==0)''')

    def test_large_conflict_reply_preserves_full_accepted_snapshot_and_does_not_accept_stale_request(self):
        pair=Pair()
        for c in [pair.left,pair.right]:
            c.run('''e.coordinator='Member';e.organizers[#e.organizers+1]='Member'
              R.data.policy.roles.organize.characters.member=true
              R.db.authority[e.id]={verified=true,scope=R.scope,epoch=e.epoch,coordinator='Member'}
              R.data.identities.leader={playerKey='leader',mainName='Leader',characters={leader=true},revision=1}''')
        pair.left.run('''local current=R:PublicSignup(R.data.signups[e.id].player1)
          current.playerKey='leader';current.mainName='Leader';current.revision=2;current.note='CURRENT';current.operationID='already-saved'
          CurrentBody=R:Encode(current);assert(CurrentBody and #CurrentBody>10000)
          local req={eventID=e.id,eventRevision=e.revision,epoch=e.epoch,scope=R.scope,operationID='stale-request',
            playerKey='leader',baseRevision=0,response='maybe',note='STALE',offers={}}
          local body=R:Encode(req);R.outbox['stale-request']={request=req,digest=R:SHA256(body),state='pending',attempts=0}
          StaleRequest=req''')
        pair.right.vm.globals().CurrentBody=pair.left.vm.globals().CurrentBody
        pair.right.run('R.data.signups[e.id].leader=R:Decode(CurrentBody)')
        pair.left.run("R:RetryOwn(R.outbox['stale-request'])")
        for _ in range(6000):
            pair.step()
            if pair.left.vm.globals().R.outbox['stale-request'].state=='conflict':break
        pair.left.run('''local item=R.outbox['stale-request']
          assert(item.state=='conflict'and item.error=='CONFLICT'and item.accepted and item.accepted.revision==2)
          assert(#item.accepted.offers==20 and item.accepted.note=='CURRENT'and native.writes==0)''')
        pair.right.run('''assert(R.data.signups[e.id].leader.revision==2 and R.data.signups[e.id].leader.note=='CURRENT')
          assert(not R.data.operations['leader:stale-request']and native.writes==0)''')

    def test_paged_reply_header_requires_whisper_and_the_current_signup_coordinator(self):
        for kind in ['OWN_ACK','OWN_REJECT']:
            with self.subTest(reply=kind):
                c=client('Member');c.vm.globals().ReplyKind=kind
                c.run('''e=R:NewEvent();e.coordinator='Leader';e.organizers={'Leader','Member'};R.data.events[e.id]=e
                  local h={id='reply',eventID=e.id,kind=ReplyKind,bytes=20000,pages=2,digest=string.rep('a',64)}
                  assert(not R:HandleMessage('TRANSFER',h,'WHISPER','Member'))
                  assert(not R:HandleMessage('TRANSFER',h,'GUILD','Leader'))
                  assert(not next(R.logicalImports or {}))
                  assert(R:HandleMessage('TRANSFER',h,'WHISPER','Leader'))
                  assert(R.logicalImports['leader:reply']and R.logicalImports['leader:reply'].phase=='queued')''')


if __name__=='__main__':unittest.main(verbosity=2)
