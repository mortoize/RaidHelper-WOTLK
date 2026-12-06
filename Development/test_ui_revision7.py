"""GRM-backed signup, acknowledgments, event-scoped MRC and native deletion."""
import unittest
from test_runtime import Client, ROOT
from test_integration import setup, bridge, saved_plan

GRM=ROOT.parent/'ElvUI_GRM/Source/ElvUI_GRM'
def known(c):
 c.run('''R=MortoizesRaidHelper;GRM335={Enabled=true,Modules={},On=function()end,Util={Trim=function(v)return tostring(v or ""):match("^%s*(.-)%s*$")end},Profile={},Store={IsLiveGuild=function()return false end},Translate=function(a)return a end}
 records={leader={key="leader",name="Leader",class="PALADIN",status="member"},alt={key="alt",name="Alt",class="PALADIN",status="member"}}
 profiles={leader={spec="Ret",offSpec="Prot",activeTalentGroup=1},alt={spec="Holy",offSpec="Ret",activeTalentGroup=2}}
 local G=GRM335;G.Roster={ResolveCharacterKey=function(n)return n:lower()end,GetRecord=function(k)return records[k]end,GetAllCurrentCharacters=function()return {records.leader,records.alt}end}
 local P=G.Profile;P.GetProfile=function(k)return profiles[k]end;P.GetEffectiveSpec=function(k)return profiles[k].spec,"native"end;P.GetEffectiveOffSpec=function(k)return profiles[k].offSpec,"native"end;P.GetRosterGearScore=function()return 0 end;P.GetOffGearScore=P.GetRosterGearScore;P.GetStoredGearLensScore=function()end;P.GetProfessionText=function()return ""end
 personal={{name="Leader",realm=R.realm,class="PALADIN",level=80,faction="Alliance",key="Account.Secret.Leader"},{name="Alt",realm=R.realm,class="PALADIN",level=80,faction="Alliance",key="Account.Secret.Alt"},{name="Other",realm=R.realm,class="PALADIN",key="inspected"}}
 G.Personal={Characters=function()return personal end,Ownership=function(_,c)return c.key~="inspected"end,Source=function()return nil end}
 ''')
 for name in ['SpecModel.lua','RosterProfiles.lua']:c.vm.execute((GRM/'Modules'/name).read_text(encoding='utf-8-sig'))

class UIRevision7(unittest.TestCase):
 def signup(self):
  c=Client();setup(c);known(c);c.run('R.profile.defaultResponse="yes";R:OpenCalendar();R:OpenSignupEditor(e);f=R.windows.Signup');return c

 def test_actual_grm_model_and_presentation_specs_one_row_per_character(self):
  c=self.signup();c.run('''assert(#f.charRows==2 and f.charRows[1].character.name=="Leader");assert(f.charRows[1].builds[1].context.spec=="Retribution" and f.charRows[1].builds[1].context.role=="DPS");assert(f.charRows[1].builds[2].context.spec=="Protection" and f.charRows[1].builds[2].context.role=="TANK");assert(f.charRows[2].builds[1].context.spec=="Holy");assert(#f.working.offers==1 and f.working.offers[1].spec=="Retribution");assert(not f.arrival:IsShown());assert(profiles.leader.spec=="Ret" and personal[1].key=="Account.Secret.Leader")''')

 def test_personal_talent_point_builds_override_roster_fallback_readonly(self):
  c=self.signup();c.run('''local raw={ActiveTalents=2,TalentTrees={["Holy|1"]={10,20,21},["Protection|1"]={5},["Retribution|2"]={10,20,21}},lastUpdate=1234};local before=R:Digest(raw);GRM335.Personal.Source=function(_,kind,char)assert(kind=="Talents" and char.key);return raw end;local chars=R:OwnCharacters();assert(chars[1].activeBuild==2 and chars[1].knownBuilds[1].spec=="Holy" and chars[1].knownBuilds[2].spec=="Retribution");assert(chars[1].knownBuilds[1].source=="GRM Personal" and R:Digest(raw)==before)''')

 def test_missing_spec_does_not_invent_two_identical_builds(self):
  c=Client();setup(c);c.run('''R:OpenSignupEditor(e);f=R.windows.Signup;assert(#f.charRows==1 and #f.working.offers==0);assert(f.charRows[1].builds[1].mrhDisabled and not f.charRows[1].builds[2]:IsShown());f.charRows[1].edit:GetScript("OnClick")();local edit=R.windows.SignupBuild;assert(edit:IsShown());edit.spec="Protection";edit.role="TANK";edit.apply=true;for _,button in ipairs(frames)do if button:GetParent()==edit and button:GetText()=="Alkalmazás"then button:GetScript("OnClick")()end end;assert(#f.working.offers==1 and f.working.offers[1].role=="TANK" and not edit:IsShown())''')

 def test_local_coordinator_ack_and_native_accepted_not_stuck_and_repeat_save(self):
  c=self.signup();c.run('''R:SubmitSignupEditor(f);assert(f.operationID);advance(3);local item=R.outbox[f.operationID];assert(item.state=="ack" and item.native=="ack",tostring(item.error));assert(f.footer:GetText():find("Jelentkezés mentve",1,true));assert(f.working.revision==1 and R.data.signups[e.id].leader.offers[1].spec=="Retribution");f.working.note="Another note";R:SubmitSignupEditor(f);advance(3);assert(R.outbox[f.operationID].state=="ack" and f.working.revision==2);assert(not R:Encode(R.data.signups[e.id].leader):find("Account.Secret",1,true))''')

 def test_expired_authority_is_verified_locally_without_own_network_roundtrip(self):
  c=self.signup();c.run('''advance(35);R:SubmitSignupEditor(f);assert(R.outbox[f.operationID].state=="ack");advance(4);assert(R.outbox[f.operationID].state=="ack" and R.outbox[f.operationID].native=="ack");f.dirty=nil;f:Hide();R:OpenSignupEditor(e);assert(f.footer:GetText():find("Jelentkezés mentve",1,true) and f.working.revision==1)''')

 def test_original_calendar_statuses_and_owner_no_withdrawal(self):
  c=self.signup();c.run('''for _,n in ipairs({2,4,7})do assert(R:NativeResponseState(n)=="yes")end;for _,n in ipairs({6,9})do assert(R:NativeResponseState(n)=="maybe")end;for _,n in ipairs({3,5,8})do assert(R:NativeResponseState(n)=="no")end;local calls=0;CalendarRemoveEvent=function()calls=calls+1 end;f.working.response="maybe";R:SubmitSignupEditor(f);advance(4);assert(R.outbox[f.operationID].state=="ack" and R.outbox[f.operationID].native=="NATIVE_OWNER_RSVP" and calls==0)''')

 def test_late_offer_shows_approval_pending_without_infinite_retry(self):
  c=self.signup();c.run('''e.deadline=R:AddMinutes(R:ServerDate(),-1);R:SubmitSignupEditor(f);local item=R.outbox[f.operationID];assert(item.state=="approvalPending" and item.error=="LATE");assert(f.footer:GetText():find("jóváhagyásra",1,true));advance(70);assert(item.attempts==1 and not R.jobs["retry:"..item.request.operationID])''')

 def test_terminal_rejection_shows_reason_and_stops_retry(self):
  c=self.signup();c.run('''e.waitlist=false;e.capacity=1;R:SubmitSignupEditor(f);local item=R.outbox[f.operationID];assert(item.state=="rejected" and item.error=="WAITLIST_DISABLED");assert(f.footer:GetText():find("WAITLIST_DISABLED",1,true));advance(70);assert(item.attempts==1)''')

 def test_editing_or_reopening_keeps_dps_role_and_build_intent(self):
  c=self.signup();c.run('''f.charRows[2].builds[2]:GetScript("OnMouseUp")();assert(#f.working.offers==2);R:SubmitSignupEditor(f);advance(3);f.dirty=nil;f:Hide();R:OpenSignupEditor(e);assert(f.charRows[1].builds[1].context.role=="DPS" and f.charRows[2].builds[2].context.role=="DPS");assert(f.charRows[2].builds[2]:GetChecked());local before=R:Digest(f.working);ElvUI[1].db.general.fontSize=16;R:ProfileChanged();assert(R:Digest(f.working)==before and f.charRows[1]:GetHeight()>=54)''')

 def test_remote_ack_contains_accepted_signup_before_separate_sync(self):
  c=Client();setup(c);c.run('''R.name="Member";player="Member";R:OpenSignupEditor(e);local f=R.windows.Signup;f.working.offers={{id="member:1",characterKey="member",characterName="Member",class="PALADIN",build=1,spec="Holy",role="HEAL"}};local result=R:SaveSignup(e,f.working);assert(result.ok);local item=result.data;f.operationID=item.request.operationID;local accepted=R:Copy(R.data.signups[e.id].member);accepted.revision=2;accepted.note="Accepted remote";R.data.signups[e.id].member=nil;assert(R:ApplyOwnReply(e,{epoch=e.epoch,operationID=item.request.operationID,playerKey="member",digest=item.digest,revision=2,accepted=accepted},true,"Leader"));assert(item.state=="ack" and item.revision==2 and f.working.revision==2);assert(R.data.signups[e.id].member.note=="Accepted remote")''')

 def test_manual_popup_preserves_existing_offer_over_grm_default(self):
  c=self.signup();c.run('''local char=f.charRows[1].character;R:SetSignupOffer(f,char,1,"Holy","HEAL",true);R:EditSignupBuild(f,char);local edit=R.windows.SignupBuild;assert(edit.spec=="Holy" and edit.role=="HEAL");for _,choice in ipairs(dropdownEntries(edit.buildChoice))do if choice.value==2 then choice.func()end end;assert(edit.spec=="Protection" and edit.role=="TANK");for _,choice in ipairs(dropdownEntries(edit.buildChoice))do if choice.value==1 then choice.func()end end;assert(edit.spec=="Holy" and edit.role=="HEAL" and profiles.leader.spec=="Ret")''')

 def test_unlinked_offered_character_is_pending_for_organizer_verification(self):
  c=Client();setup(c);c.run('''R.data.identities.member.characters.alt=nil;request.operationID="unlinked";request.baseRevision=1;assert(R:AcceptOwn("Member",request,R:Digest(request)).errorCode=="IDENTITY");assert(R:PrivateState(e).pending["member:unlinked"]);assert(R:BindIdentity(e,"Member","Member",{"Alt"},1).ok);assert(R:ApprovePending(e,"member:unlinked").ok)''')

 def test_event_premade_contains_only_accepted_offers_from_signup_ui(self):
  c=self.signup();bridge(c);c.run('''R:SubmitSignupEditor(f);advance(4);assert(R:OpenPremade(e).ok);local rows=M:GRMPremadeCandidates();assert(#rows==2);local found;for _,row in ipairs(rows)do if row.key=="leader"then found=row end end;assert(found and #found.characters==1 and found.characters[1].name=="Leader");assert(not M:AddPremadeMain("other","other"));assert(not M:AddPremadeMain("leader","alt"));assert(M:AddPremadeMain("leader","leader"));assert(M:SavePremade());local out=A.ExportSavedPlan(e.id,M:PremadeDraft().id,1);assert(out.ok and out.data.slots[1].spec=="Retribution");assert(not M.premadeSession)''')

 def test_delete_waits_for_explicit_confirmation_and_removes_native_event(self):
  c=Client();saved_plan(c);c.run('''native.autoSubmitClicks=false;local writes=native.writes;assert(R:DeleteEvent(e,function(ok,code)deleted={ok,code}end).ok);advance(30);local prompt=R.windows.NativeCommit;assert(prompt:IsShown() and prompt.confirm:GetText()=="Raid törlése" and not deleted and native.writes==writes);prompt.confirm:GetScript("OnClick")();advance(3);assert(deleted[1] and native.deletes==1 and #native.events==0);assert(R:IsEventDeleted(e.id) and not R:SelectedEvent() and #R:EventList()==0);assert(R.data.signups[e.id].member and M:ManagementSettings().premades[planID]);assert(not R:OpenPremade(e).ok and not A.ExportSavedPlan(e.id,planID,1).ok);assert(not R:CommitEvent(e).ok and not R:SaveSignup(e,request).ok)''')

 def test_delete_cancel_does_not_touch_event(self):
  c=Client();setup(c);c.run('''native.autoSubmitClicks=false;R:DeleteEvent(e);advance(2);R.windows.NativeCommit.cancel:GetScript("OnClick")();advance(2);assert(#native.events==1 and not R:IsEventDeleted(e.id) and not native.deletes and not R.db.journal[e.id])''')

 def test_delete_rechecks_native_fingerprint_and_permissions(self):
  for change in ['native.current.title="Changed"','isAdmin=false']:
   c=Client();setup(c);c.run('''native.autoSubmitClicks=false;R:DeleteEvent(e);advance(2);'''+change+''';R.windows.NativeCommit.confirm:GetScript("OnClick")();assert(not native.deletes and #native.events==1 and not R:IsEventDeleted(e.id))''')

 def test_delete_ambiguous_marker_never_writes(self):
  c=Client();setup(c);c.run('''native.events[2]=R:Copy(native.events[1]);R:DeleteEvent(e,function(ok,code)deleted={ok,code}end);advance(3);assert(not deleted[1] and deleted[2]=="MARKER_CONFLICT" and not native.deletes and #native.events==2)''')

 def test_delete_timeout_does_not_retry_and_reconciles_absence(self):
  c=Client();setup(c);c.run('''native.autoSubmitClicks=false;R:DeleteEvent(e);advance(2);native.dropEvent="CALENDAR_UPDATE_EVENT_LIST";R.windows.NativeCommit.confirm:GetScript("OnClick")();advance(15);assert(native.deletes==1 and #native.events==0 and not R:IsEventDeleted(e.id) and R.db.journal[e.id].uncertain);assert(R:DeleteEvent(e).ok);assert(native.deletes==1);native.dropEvent=nil;R:RecoverNative(e.id,function(ok)recovered=ok end);advance(3);assert(recovered and R:IsEventDeleted(e.id) and not R.db.journal[e.id] and native.deletes==1)''')

 def test_delete_failed_server_readback_preserves_event_and_requires_new_click(self):
  c=Client();setup(c);c.run('''native.autoSubmitClicks=false;R:DeleteEvent(e);advance(2);native.errors=true;R.windows.NativeCommit.confirm:GetScript("OnClick")();advance(15);assert(#native.events==1 and not R:IsEventDeleted(e.id) and native.deletes==1);native.errors=false;R:RecoverNative(e.id,function(ok,code)recovered={ok,code}end);advance(3);assert(not recovered[1] and recovered[2]=="NATIVE_EVENT_STILL_EXISTS" and not R.db.journal[e.id]);assert(native.deletes==1)''')

 def test_forged_remote_delete_and_still_existing_native_event_are_rejected(self):
  c=Client();setup(c);c.run('''local removed=R:Copy(e);removed.state="archived";removed.revision=R:Revision(e.revision);local payload={event=removed,proof={kind="delete",status="VERIFIED",pendingCleared=true,scope=R.scope,epoch=e.epoch,bindingEpoch=e.bindingEpoch or 1,operationID="remote-explicit-remove"}};assert(not R:HandleMessage("EVENT_DELETE",payload,"GUILD","Member"));assert(R:HandleMessage("EVENT_DELETE",payload,"GUILD","Leader"));advance(3);assert(not R:IsEventDeleted(e.id) and #native.events==1)''')

 def test_remote_delete_sync_and_tombstone_block_replayed_event(self):
  c=Client();setup(c);c.run('''local removed=R:Copy(e);removed.state="archived";removed.revision=R:Revision(e.revision);local payload={event=removed,proof={kind="delete",status="VERIFIED",pendingCleared=true,scope=R.scope,epoch=e.epoch,bindingEpoch=e.bindingEpoch or 1,operationID="remote-explicit-remove"}};native.events={};native.current=nil;assert(R:HandleMessage("EVENT_DELETE",payload,"GUILD","Leader"));advance(3);assert(R:IsEventDeleted(e.id) and R.data.signups[e.id].member);local replay=R:Copy(e);replay.revision=removed.revision+20;assert(not R:HandleMessage("EVENT_COMMIT",replay,"GUILD","Leader"));local index=R:Index();assert(index[1].deleted and index[1].id==e.id);local sentKind;R.Send=function(_,kind,d)sentKind=kind;assert(d.event.id==e.id);return true end;assert(R:HandleMessage("GET",{eventID=e.id,projection="event"},"WHISPER","Member"));assert(sentKind=="EVENT_DELETE")''')

if __name__=='__main__':unittest.main(verbosity=2)
