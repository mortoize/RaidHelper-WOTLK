"""Same-scope metadata bursts must use the existing fresh-reader roster worker."""
import unittest
from test_runtime import Client

def fixture():
    c=Client();c.run('''advance(1);R=MortoizesRaidHelper;R.jobs={};Scans=0;Changed=0;Syncs=0
      local old=R.RefreshRoster;R.RefreshRoster=function(self,...)Scans=Scans+1;return old(self,...)end
      R.Changed=function()Changed=Changed+1 end;R.RequestSync=function()Syncs=Syncs+1 end
      function event(kind,unit)R.driver:GetScript('OnEvent')(R.driver,kind or 'PLAYER_GUILD_UPDATE',unit)end''')
    return c

class PlayerGuildContextTests(unittest.TestCase):
    def test_native_sized_same_scope_burst_reads_once_at_first_deadline(self):
        c=fixture();c.run('''Reads=0
          function GetNumGuildMembers()return 559 end
          function GetGuildRosterInfo(i)Reads=Reads+1;return i==1 and 'Leader'or 'Member'..i,
            i==1 and 'Officer'or 'Raider',i==1 and 0 or 1,80,'Paladin',nil,nil,nil,true,nil,'PALADIN'end
          for n=1,147 do event(nil,'player');if n==1 then Due=R.jobs.guildRosterRefresh and R.jobs.guildRosterRefresh.at end;clock=clock+.0001 end''')
        self.assertEqual((0,0,0),(c.vm.globals().Scans,c.vm.globals().Reads,c.vm.globals().Changed))
        c.run('''assert(R.jobs.guildRosterRefresh.at==Due);advance(.3)
          assert(Scans==1 and Reads==559 and Changed==1 and Syncs==0 and not R.rosterDirty)
          assert(not R.jobs.guildRosterRefresh and not R.rosterRefreshToken and rankSelected==1)''')

    def test_mixed_notifications_keep_one_job_and_preserve_unrelated_native_state(self):
        c=fixture();c.run('''local native={};local sends={};local job={at=clock+100,run=function()end}
          R.nativeActive=native;R.sendQueue=sends;R.jobs.keep=job
          event('GUILD_ROSTER_UPDATE');local token=R.rosterRefreshToken;local due=R.jobs.guildRosterRefresh.at
          for n=1,147 do event(nil,'player');event('GUILD_ROSTER_UPDATE')end
          assert(R.rosterRefreshToken==token and R.jobs.guildRosterRefresh.at==due)
          assert(R.nativeActive==native and R.sendQueue==sends and R.jobs.keep==job)
          assert(Scans==0 and Changed==0 and Syncs==0);advance(.3);assert(Scans==1 and Changed==1)''')

    def test_permission_and_rank_reads_flush_dirty_player_notification_before_use(self):
        c=fixture();c.run('''R.data.policy.roles.organize.ranks['1']='Raider'
          local e={id='test',creator='Leader',organizers={'Member'}};assert(R:CanOrganize(e,'Member'))
          local old=GetGuildRosterInfo
          function GetGuildRosterInfo(i)if i==2 then return 'Replacement','Raider',1,80,'Paladin',nil,nil,nil,true,nil,'PALADIN'end;return old(i)end
          event(nil,'player');assert(R.rosterDirty and Scans==0)
          assert(R:Member('Member')==nil and not R:CanOrganize(e,'Member')and R:Member('Replacement'))
          assert(Scans==1 and not R.rosterDirty)
          function GuildControlGetRankName(i)return i==1 and 'Renamed'or 'Raider'end
          event(nil,'player');assert(not R:PolicyRanksCurrent(R.data.policy))
          local revision=R.data.policy.revision;local result=R:SetPolicy({['0']='Officer'},{},revision)
          assert(not result.ok and result.errorCode=='STALE_RANK'and R.data.policy.revision==revision)
          assert(R.ranks['0'].name=='Renamed'and rankSelected==1)''')

    def test_real_guild_change_cancels_native_work_and_saves_dirty_draft_immediately(self):
        c=fixture();c.run('''Log={};local oldScope=R.scope;R.nativeActive={}
          R.NativeFinish=function(self,ok,code)assert(not ok and code=='EVENT_SCOPE');Log[#Log+1]='cancel'end
          R.windows={test={dirty=true,saveLocal=function()Log[#Log+1]='save'end,Hide=function()Log[#Log+1]='hide'end}}
          R.jobs.old={at=clock+100,run=function()error('stale job')end};R.sendQueue={{}};R.assemblies={old=true}
          guild='NewGuild';event(nil,'player')
          assert(table.concat(Log,',')=='cancel,save,hide'and R.scope~=oldScope and R.guild=='NewGuild')
          assert(Scans==1 and Changed==1 and Syncs==1 and not R.nativeActive and #R.sendQueue==0)
          assert(not next(R.assemblies)and not R.jobs.old and R.data==R.db.guilds[R.scope])''')

    def test_same_guild_name_with_new_realm_or_faction_is_a_real_scope_transition(self):
        for field in ('realm','faction'):
            with self.subTest(field=field):
                c=fixture();c.vm.globals().Field=field
                c.run('''local scope=R.scope;R.jobs.old={at=clock+100,run=function()end}
                  if Field=='realm'then GetRealmName=function()return 'OtherRealm'end
                  else UnitFactionGroup=function()return 'Horde'end end
                  event(nil,'player');assert(R.scope~=scope and R.guild=='TestGuild')
                  assert(Scans==1 and Syncs==1 and Changed==1 and not R.jobs.old)''')

    def test_leave_and_rejoin_drop_stale_scope_jobs_without_losing_new_refresh(self):
        c=fixture();c.run('''event('GUILD_ROSTER_UPDATE');local stale=R.jobs.guildRosterRefresh.run
          guild=nil;event(nil,'player')
          assert(not R.scope and not R.data and not R.outbox and not next(R.roster))
          assert(not R.rosterRefreshToken and not R.jobs.guildRosterRefresh)
          guild='TestGuild';event(nil,'player');event('GUILD_ROSTER_UPDATE')
          local token=R.rosterRefreshToken;local scans=Scans;stale()
          assert(R.rosterRefreshToken==token and Scans==scans);advance(.3)
          assert(not R.rosterDirty and not R.rosterRefreshToken and R:Member('Leader'))''')

    def test_reentrant_same_scope_notification_keeps_one_followup(self):
        c=fixture();c.run('''local old=GetGuildRosterInfo;local sent=false
          function GetGuildRosterInfo(i)if not sent then sent=true;event(nil,'player')end;return old(i)end
          event(nil,'player');advance(.1)
          assert(Scans==1 and R.rosterDirty and R.jobs.guildRosterRefresh and R.rosterRefreshToken)
          GetGuildRosterInfo=old;advance(.2)
          assert(Scans==2 and not R.rosterDirty and not R.rosterRefreshToken)''')

    def test_direct_reader_keeps_native_error_identity_and_recovers(self):
        c=fixture();c.run('''local old=GetGuildRosterInfo;Bomb={native=true}
          GetGuildRosterInfo=function()error(Bomb,0)end
          event(nil,'player');assert(Scans==0 and R.rosterDirty)
          local ok,err=pcall(R.EnsureRoster,R);assert(not ok and err==Bomb and R.rosterDirty and not R.rosterReading)
          GetGuildRosterInfo=old;assert(R:EnsureRoster()and R:Member('Member')and R:Admin('Leader'))
          assert(Scans==2 and not R.rosterDirty and rankSelected==1)''')

    def test_missing_and_alias_unit_arguments_do_not_become_a_new_event_filter(self):
        c=fixture();c.run('''event();event(nil,'player');event(nil,'target');event(nil,'raid1')
          assert(Scans==0 and Changed==0 and R.rosterDirty);advance(.3);assert(Scans==1 and Changed==1)''')

if __name__=='__main__':unittest.main(verbosity=2)
