local R=MortoizesRaidHelper
function R:OwnEvent(e,context)
 context=context or {};if not context.identityRead then context.identity=self:IdentityFor(self.name);context.identityRead=true end
 local identity=context.identity;local signup=identity and self.data.signups[e.id] and self.data.signups[e.id][identity.playerKey]
 if signup and (signup.response=="yes" or signup.response=="late") then return true,signup end
 local slots=self.data.public[e.id] and self.data.public[e.id].slots
 if not slots or not next(slots) then return false,signup end
 if not context.known then context.known={};for _,c in ipairs(self:OwnCharacters()) do context.known[c.key]=true end end
 for _,s in ipairs(slots) do if context.known[s.characterKey] or identity and s.playerKey==identity.playerKey then return true,signup end end;return false,signup
end
function R:OwnTimeConflicts(e)
 local list={};local start=self:Civil(e.start);local finish=e.finish and self:Civil(e.finish) or start
 local context={};for _,other in ipairs(self:EventList()) do if other.id~=e.id and other.state=="published" and self:OwnEvent(other,context) then
  local from=self:Civil(other.start);local to=other.finish and self:Civil(other.finish) or from
  if start==from or start<=to and from<=finish then list[#list+1]=other.title end
 end end;return list
end
function R:ScheduleReminders()
 self.jobs.reminder=nil;if not self.profile.reminder or self.profile.reminder==0 or not self.data then return end
 local now=self:ServerNow();if not now then return end;local soon;local context={}
 for _,e in pairs(self.data.events) do
  local own=e.state=="published" and self:OwnEvent(e,context);local key=self.scope..":"..e.id..":"..e.revision
  if own and e.state=="published" and now<self:Civil(e.start) and not self.db.reminders[key] then
   local at=self:Civil(e.invite or e.start)-self.profile.reminder;local wait=math.max(0,(at-now)*60)
   if not soon or wait<soon.wait then soon={wait=wait,event=e,key=key} end
  end
 end
 if soon then self:Later("reminder",math.max(.1,soon.wait),function()
  if R:Combat() then R:Later("reminder",1,function()R:ScheduleReminders()end);return end
  if (R:ServerNow() or 0)<R:Civil(soon.event.start) then
   R.db.reminders[soon.key]=true;R:Notice(R:T("Raid reminder: ","Raid emlékeztető: ")..soon.event.title.." | "..R:DateText(soon.event.invite))
   if UIErrorsFrame then UIErrorsFrame:AddMessage(soon.event.title,unpack(R.gold)) end
   if R.profile.sound and PlaySound then PlaySound("RaidWarning") end
  end;R:ScheduleReminders()
 end) end
end
