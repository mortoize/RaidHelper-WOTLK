"""Guild bursts coalesce while every permission consumer observes fresh data."""
import unittest
from test_runtime import Client


class RosterCoalescingTests(unittest.TestCase):
    def test_burst_coalesces(self):
        for count in (1855, 0, 1):
            with self.subTest(events=count):
                c = Client()
                c.run('''advance(1);R=MortoizesRaidHelper;ScanCalls=0;ChangedCalls=0
                  local old=R.RefreshRoster;R.RefreshRoster=function(self,...)
                    ScanCalls=ScanCalls+1;return old(self,...)
                  end
                  R.Changed=function()ChangedCalls=ChangedCalls+1 end
                ''')
                c.vm.globals().Burst = count
                c.run('''for i=1,Burst do
                  R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE')
                  if i==1 then firstDeadline=R.jobs.guildRosterRefresh and R.jobs.guildRosterRefresh.at end
                  clock=clock+.0001
                end''')
                self.assertEqual(c.vm.globals().ScanCalls, 0)
                self.assertEqual(c.vm.globals().ChangedCalls, 0)
                c.run('''if Burst>0 then assert(R.jobs.guildRosterRefresh.at==firstDeadline)end
                  advance(.3)
                  assert(ScanCalls==(Burst>0 and 1 or 0) and ChangedCalls==(Burst>0 and 1 or 0))
                  assert(not R.rosterDirty and not R.rosterRefreshToken and not R.jobs.guildRosterRefresh)
                  local names={};for _,m in pairs(R.roster)do names[#names+1]=m.name;assert(m.class=='PALADIN' and m.level==80 and m.online)end
                  table.sort(names);assert(table.concat(names,',')=='Alt,Leader,Member,Other')
                  assert(R.ranks['0'].name=='Officer' and R.ranks['0'].officerEdit and R.ranks['1'].name=='Raider')
                  assert(rankSelected==1);advance(.3);assert(ScanCalls==(Burst>0 and 1 or 0))
                ''')

    def test_permissions_are_fresh(self):
        c = Client()
        c.run('''R=MortoizesRaidHelper
          R.data.policy.roles.organize.ranks['1']='Raider'
          local e={id='test',creator='Leader',organizers={'Member'}}
          assert(R:CanOrganize(e,'Member'))
          local original=GetGuildRosterInfo
          function GetGuildRosterInfo(i)
            if i==2 then return 'Replacement','Raider',1,80,'Paladin',nil,nil,nil,true,nil,'PALADIN'end
            return original(i)
          end
          R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE')
          assert(R.rosterDirty and R.roster.member)
          assert(R:Member('Member')==nil and not R:CanOrganize(e,'Member'))
          assert(R:Member('Replacement') and not R.rosterDirty)
          -- Remote officer status must also be re-read after a demotion.
          function GetGuildRosterInfo(i)
            if i==2 then return 'Member','Officer',0,80,'Paladin',nil,nil,nil,true,nil,'PALADIN'end
            return original(i)
          end
          R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE');assert(R:Admin('Member'))
          GetGuildRosterInfo=original
          R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE');assert(not R:Admin('Member'))
          assert(R:Admin('Leader') and rankSelected==1)
        ''')

    def test_rank_policy_and_ui_are_fresh(self):
        c = Client()
        c.run('''R=MortoizesRaidHelper;R:InstallOptions()
          assert(R:PolicyRanksCurrent(R.data.policy))
          function GuildControlGetRankName(i)return i==1 and 'Renamed' or 'Raider'end
          R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE')
          assert(not R:PolicyRanksCurrent(R.data.policy) and not R:CanAnnounce())
          local result=R:SetPolicy({['0']='Officer'},{},R.data.policy.revision)
          assert(not result.ok and result.errorCode=='STALE_RANK' and R.data.policy.revision==0)
          function GuildControlGetRankName(i)return i==1 and 'NewOfficer' or 'Raider'end
          R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE')
          local p=ElvUI[1].Options.args.mortoizesRaidHelper.args.permissions.args.content.args
          local values=p.ranks.values();assert(values['0']=='NewOfficer' and values['1']=='Raider')
          function GuildControlGetRankName(i)return i==1 and 'ThirdName' or 'Raider'end
          R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE')
          assert(p.roles.args.organize.args.ranks.values()['0']=='ThirdName')
          local original=GetGuildRosterInfo
          function GetNumGuildMembers()return 5 end
          function GetGuildRosterInfo(i)
            if i==5 then return 'NewMember','Raider',1,80,'Mage',nil,nil,nil,false,nil,'MAGE'end
            return original(i)
          end
          R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE')
          local choices=R:GuildChoices();assert(#choices==5 and choices[4].value=='NewMember')
        ''')

    def test_policy_save_flushes_dirty_ranks(self):
        c = Client()
        c.run('''R=MortoizesRaidHelper;local revision=R.data.policy.revision
          assert(R.ranks['0'].name=='Officer')
          function GuildControlGetRankName(i)return i==1 and 'Renamed' or 'Raider'end
          R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE')
          assert(R.rosterDirty and R.ranks['0'].name=='Officer')
          local result=R:SetPolicy({['0']='Officer'},{},revision)
          assert(not result.ok and result.errorCode=='STALE_RANK')
          assert(R.ranks['0'].name=='Renamed' and not R.rosterDirty)
          assert(R.data.policy.revision==revision and #R.sendQueue==0)
        ''')

    def test_scope_and_reentrant_events(self):
        c = Client()
        c.run('''R=MortoizesRaidHelper;R.Changed=function()end
          R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE')
          local stale=R.jobs.guildRosterRefresh.run;local oldScope=R.scope
          guild='OtherGuild';R:RefreshScope()
          assert(R.scope~=oldScope and not R.rosterRefreshToken and not R.jobs.guildRosterRefresh)
          R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE')
          local token=R.rosterRefreshToken;stale();assert(R.rosterRefreshToken==token and R.rosterDirty)
          advance(.3);assert(not R.rosterDirty and R.scope:find('OtherGuild',1,true))
          local original=GetGuildRosterInfo;local sent=false;local nested
          function GetGuildRosterInfo(i)
            if not sent then
              sent=true;R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE')
              nested=R:Member('Leader')
            end
            return original(i)
          end
          R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE')
          assert(not R:EnsureRoster() and nested==nil and R.rosterDirty)
          GetGuildRosterInfo=original;advance(.3)
          assert(not R.rosterDirty and R:Member('Leader') and not R.rosterRefreshToken)
          -- An event emitted inside the deferred read needs a later job too.
          sent=false
          function GetGuildRosterInfo(i)
            if not sent then sent=true;R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE')end
            return original(i)
          end
          R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE');advance(.1)
          assert(R.rosterDirty and R.jobs.guildRosterRefresh and R.rosterRefreshToken)
          GetGuildRosterInfo=original;advance(.1);assert(not R.rosterDirty and not R.rosterRefreshToken)
          -- Leaving and rejoining the same scope cannot leave a cancelled token.
          R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE')
          guild=nil;R:RefreshScope();guild='OtherGuild';R:RefreshScope()
          R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE')
          assert(R.jobs.guildRosterRefresh and R.rosterRefreshToken);advance(.3);assert(not R.rosterDirty)
          -- PLAYER_GUILD_UPDATE cancels old jobs after RefreshScope. A new
          -- notification emitted by that scope's read must survive the cleanup.
          sent=false;R.RequestSync=function()end
          function GetGuildRosterInfo(i)
            if not sent then sent=true;R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE')end
            return original(i)
          end
          guild='RuntimeGuild';R.driver:GetScript('OnEvent')(R.driver,'PLAYER_GUILD_UPDATE','player')
          assert(R.scope:find('RuntimeGuild',1,true) and R.rosterDirty)
          assert(R.jobs.guildRosterRefresh and R.rosterRefreshToken.scope==R.scope)
          GetGuildRosterInfo=original;advance(.3);assert(not R.rosterDirty and not R.rosterRefreshToken)
        ''')

    def test_failed_reads_recover(self):
        c = Client()
        c.run('''R=MortoizesRaidHelper;local original=GetGuildRosterInfo
          GetGuildRosterInfo=function()error('expected roster read failure')end
          R.driver:GetScript('OnEvent')(R.driver,'GUILD_ROSTER_UPDATE')
          local ok,err=pcall(R.EnsureRoster,R)
          assert(not ok and err:find('expected roster read failure',1,true))
          assert(R.rosterDirty and not R.rosterReading)
          GetGuildRosterInfo=original
          assert(R:EnsureRoster() and R:Member('Member') and R:Admin('Leader'))
          assert(not R.rosterDirty and rankSelected==1)
        ''')


if __name__ == '__main__':
    unittest.main()
