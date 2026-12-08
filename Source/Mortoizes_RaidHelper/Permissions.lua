local R=MortoizesRaidHelper
local function truth(v)return v==true or v==1 end
function R:NameKey(s)return tostring(s or ""):lower():gsub("%-"..tostring(self.realm):lower().."$","")end
local function readRoster(self)
 self.roster={};if not self.scope then return end
 for i=1,(GetNumGuildMembers and GetNumGuildMembers(true) or 0) do
  local name,rank,rankIndex,level,_,_,_,_,online,_,class=GetGuildRosterInfo(i)
  if name then self.roster[self:NameKey(name)]={name=name,rank=rank,index=rankIndex,level=level,class=class,online=truth(online)} end
 end
 self.ranks={};local previous=self.selectedNativeRank
 if not previous and GuildControlPopupFrameDropDown and UIDropDownMenu_GetSelectedID then previous=UIDropDownMenu_GetSelectedID(GuildControlPopupFrameDropDown) end
 local ownRank;if GetGuildInfo then local _,_,index=GetGuildInfo("player");ownRank=index end;previous=previous or (ownRank and ownRank+1)
 -- Do not change native pending guild-bank/rank edits while its editor is open.
 local busy=GuildControlPopupFrame and GuildControlPopupFrame:IsShown()
 if GuildControlGetNumRanks and GuildControlGetRankName then
  for i=1,GuildControlGetNumRanks() do self.ranks[tostring(i-1)]={name=GuildControlGetRankName(i)} end
 end
 if not busy and previous and GuildControlSetRank and GuildControlGetRankFlags then
  for k,r in pairs(self.ranks) do local ok=pcall(GuildControlSetRank,tonumber(k)+1);if ok then local flags={pcall(GuildControlGetRankFlags)};if flags[1] then r.officerEdit=truth(flags[13]);r.verified=true end end end
  pcall(GuildControlSetRank,previous)
 elseif self.verifiedRanks then
  for k,r in pairs(self.ranks) do local old=self.verifiedRanks[k];if old and old.name==r.name then r.officerEdit=old.officerEdit;r.verified=old.verified end end
 end
 self.verifiedRanks=self:Copy(self.ranks);self.legacyRankFingerprint=self:Digest(self.ranks)
 local layout={};for key,rank in pairs(self.ranks) do layout[key]=rank.name end;self.rankFingerprint=self:Digest(layout)
 self.rosterAt=self:Now()
 -- Temporary roster/permission reads must not delete an organizer's saved work.
end
function R:RefreshRoster()
 if self.rosterReading then return end
 self.rosterReading=true;self.rosterDirty=true
 local epoch=self.rosterEpoch or 0
 local ok,err=pcall(readRoster,self);self.rosterReading=nil
 if not ok then error(err,0) end
 self.rosterDirty=(self.rosterEpoch or 0)~=epoch or nil
end
function R:EnsureRoster()
 if self.rosterReading then return false end
 if self.rosterDirty then self:RefreshRoster() end
 return not self.rosterDirty
end
function R:QueueRosterRefresh()
 self.rosterEpoch=(self.rosterEpoch or 0)+1;self.rosterDirty=true
 if self.rosterRefreshToken then return end
 local token={scope=self.scope};self.rosterRefreshToken=token
 -- One existing scheduler job per burst, with the original first deadline.
 self:Later("guildRosterRefresh",0,function()
  if R.rosterRefreshToken~=token then return end
  R.rosterRefreshToken=nil
  if R.scope~=token.scope or not R.db or R.blocked then return end
  R:EnsureRoster();R:Changed()
 end)
end
function R:PolicyRanksCurrent(p)
 if not self:EnsureRoster() then return false end
 if type(p)~="table" then return false end
 local function valid(grant)
  if grant~=nil and type(grant)~="table" or grant and grant.ranks~=nil and type(grant.ranks)~="table" then return false end
  for key,name in pairs(grant and grant.ranks or {}) do local rank=self.ranks and self.ranks[key];if not rank or rank.name~=name then return false end end;return true
 end
 if not valid(p) then return false end
 if p.roles~=nil and type(p.roles)~="table" then return false end
 for _,role in ipairs({"announce","organize","publish"}) do if p.roles and not valid(p.roles[role]) then return false end end
 return true
end
function R:Member(name)
 if not self:EnsureRoster() then return nil end
 return self.roster and self.roster[self:NameKey(name)]
end
function R:Admin(name)
 if not self.scope then return false end
 if self:NameKey(name or self.name)==self:NameKey(self.name) then return CanEditOfficerNote and truth(CanEditOfficerNote()) or false end
 local m=self:Member(name);local r=m and self.ranks and self.ranks[tostring(m.index)];return r and r.verified and r.name==m.rank and r.officerEdit or false
end
function R:RoleAllowedByPolicy(role,name)
 name=name or self.name;local m=self:Member(name);local p=self.data and self.data.policy
 if not m or not p or self.policyConflict then return false end
 local grant=p.roles and p.roles[role] or {ranks=p.ranks or {},characters=p.characters or {}}
 if not grant then return false end
 if grant.characters and grant.characters[self:NameKey(name)] then return true end
 if not self:PolicyRanksCurrent(p) then return false end
 local rank=self.ranks[tostring(m.index)];if not rank or rank.name~=m.rank then return false end
 if grant.ranks and grant.ranks[tostring(m.index)]==rank.name then return true end
 if grant.above then for key,boundName in pairs(grant.ranks or {}) do local r=self.ranks[key];if r and r.name==boundName and m.index<=tonumber(key) then return true end end end
 return false
end
function R:OrganizerError(e)
 if not self:Member(self.name) then return "NO_GUILD" end
 if self.policyConflict then return "POLICY_CONFLICT" end
 if not self:CanOrganize(e) then
  if self.data and not self:PolicyRanksCurrent(self.data.policy) then return "STALE_RANK" end
  return "MRH_ORGANIZE_RIGHT"
 end
 if e and self:NameKey(e.coordinator)~=self:NameKey(self.name) then return "EVENT_COORDINATOR" end
end
function R:CanAnnounce(name)return self:RoleAllowedByPolicy("announce",name)end
function R:CanOrganize(e,name,restore)
 if e and self:IsEventDeleted(e.id) and not restore then return false end
 name=name or self.name;if not self:Member(name) then return false end
 local creator=e and self:NameKey(e.creator)==self:NameKey(name) and self:CanAnnounce(name)
 if not e then return self:RoleAllowedByPolicy("organize",name) or self:CanAnnounce(name) end
 if creator then return true end
 if not self:RoleAllowedByPolicy("organize",name) then return false end
 for _,n in ipairs(e.organizers or {}) do if self:NameKey(n)==self:NameKey(name) then return true end end
 return false
end
function R:CanPublish(e,name)
 name=name or self.name;if not e or not self:CanOrganize(e,name) or not self:RoleAllowedByPolicy("publish",name) then return false end
 for _,n in ipairs(e.publishers or {e.creator}) do if self:NameKey(n)==self:NameKey(name) then return true end end;return false
end
function R:Coordinator(e,sender)
 local a=e and self.db.authority[e.id];return a and a.verified and not a.conflict and a.scope==self.scope and a.epoch==e.epoch and a.coordinator==e.coordinator and self:NameKey(sender or self.name)==self:NameKey(e.coordinator) and self:CanOrganize(e,sender or self.name)
end
function R:SignupCoordinator(e,sender)
 -- Signup intent is independent of native RSVP and comp publication. The last
 -- validated public event still identifies its single signup writer after relog.
 local current=e and self.data and self.data.events[e.id];if not current or current.scope~=self.scope or current.epoch~=e.epoch or current.coordinator~=e.coordinator then return false end
 local a=self.db.authority[e.id];if a and (a.conflict or a.verified and (a.epoch~=e.epoch or a.coordinator~=e.coordinator)) then return false end
 return self:NameKey(sender or self.name)==self:NameKey(current.coordinator) and self:CanOrganize(current,sender or self.name)
end
function R:SetPolicy(ranks,characters,base,roles)
 if not self:Admin() then return self:Result(false,"OFFICER_NOTE_EDIT_REQUIRED") end
 if not self:EnsureRoster() then return self:Result(false,"STALE_RANK") end
 if not self.rankFingerprint or base~=self.data.policy.revision then return self:Result(false,"CONFLICT") end
 local previous=self:Copy(self.data.policy.parents or {});previous[#previous+1]=self:Digest(self.data.policy);while #previous>32 do table.remove(previous,1) end
 local p={revision=self:Revision(base),ranks={},characters={},rankFingerprint=self.rankFingerprint,parents=previous}
 for k,v in pairs(ranks or {}) do if v then local r=self.ranks[k];if not r or type(v)=="string" and v~=r.name then return self:Result(false,"STALE_RANK") end;p.ranks[k]=r.name end end
 for k,v in pairs(characters or {}) do if v then if not self:Member(k) then return self:Result(false,"UNKNOWN_GUILD_CHARACTER") end;p.characters[self:NameKey(k)]=true end end
 p.roles={};for _,role in ipairs({"announce","organize","publish"}) do
  local source=roles and roles[role] or {ranks=ranks,characters=characters};local grant={ranks={},characters={},above=source and source.above and true or false}
  for key,value in pairs(source and source.ranks or {}) do if value then local r=self.ranks[key];if not r or type(value)=="string" and value~=r.name then return self:Result(false,"STALE_RANK") end;grant.ranks[key]=r.name end end
  for name,value in pairs(source and source.characters or {}) do if value then if not self:Member(name) then return self:Result(false,"UNKNOWN_GUILD_CHARACTER") end;grant.characters[self:NameKey(name)]=true end end
  p.roles[role]=grant
 end
 p.ranks=self:Copy(p.roles.organize.ranks);p.characters=self:Copy(p.roles.organize.characters)
 local queued,why=self:Send("POLICY",p,"GUILD");if not queued then return self:Result(false,why) end
 self.data.policy=p;self.policyConflict=nil;return self:Result(true,nil,p)
end
function R:ReceivePolicy(p,sender,base,snapshot)
 if not self:Admin(sender) or type(p)~="table" or type(p.rankFingerprint)~="string" or #p.rankFingerprint~=64 or not p.rankFingerprint:match("^%x+$") or not self:PolicyRanksCurrent(p) or not self:Revision(p.revision) or type(p.ranks)~="table" or type(p.characters)~="table" or not self:Dense(p.parents or {},32) then return false end
 for k,name in pairs(p.ranks) do if not self.ranks[k] or self.ranks[k].name~=name then return false end end
 for name,v in pairs(p.characters) do if type(name)~="string" or v~=true then return false end end
 if p.roles then
  if type(p.roles)~="table" then return false end
  for _,role in ipairs({"announce","organize","publish"}) do local g=p.roles[role];if type(g)~="table" or type(g.ranks)~="table" or type(g.characters)~="table" or type(g.above)~="boolean" then return false end
   for key,name in pairs(g.ranks) do if not self.ranks[key] or self.ranks[key].name~=name then return false end end
   for name,value in pairs(g.characters) do if type(name)~="string" or value~=true then return false end end
  end
 end
 local old=self.data.policy;local digest=self:Digest(old)
 if p.revision==old.revision then if self:Digest(p)~=digest then self.policyConflict=true;self.pendingPolicy={policy=self:Copy(p),sender=sender} end;return false end
 if p.revision<old.revision or snapshot and base~=old.revision then return false end
 local ancestry=old.revision==0 and snapshot
 for _,hash in ipairs(p.parents or {}) do if hash==digest then ancestry=true end end
 if not ancestry or not snapshot and p.revision~=old.revision+1 then self.policyConflict=true;self.pendingPolicy={policy=self:Copy(p),sender=sender};return false end
 self.data.policy=self:Pick(p,{"revision","rankFingerprint","ranks","characters","roles","parents"});self.policyConflict=nil;self:Changed();return true
end
