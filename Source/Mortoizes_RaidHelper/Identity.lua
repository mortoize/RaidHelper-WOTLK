local R=MortoizesRaidHelper
R.specs={WARRIOR={"Arms","Fury","Protection"},PALADIN={"Holy","Protection","Retribution"},HUNTER={"Beast Mastery","Marksmanship","Survival"},ROGUE={"Assassination","Combat","Subtlety"},PRIEST={"Discipline","Holy","Shadow"},DEATHKNIGHT={"Blood","Frost","Unholy"},SHAMAN={"Elemental","Enhancement","Restoration"},MAGE={"Arcane","Fire","Frost"},WARLOCK={"Affliction","Demonology","Destruction"},DRUID={"Balance","Feral Combat","Restoration"}}
function R:SpecAllowed(class,spec)for _,s in ipairs(self.specs[class] or {}) do if s==spec then return true end end;return false end
function R:RoleAllowed(class,spec,role)
 if not self:SpecAllowed(class,spec) then return false end
 if role=="DPS" then return spec~="Holy" and spec~="Discipline" and spec~="Restoration" and spec~="Protection" end
 if role=="TANK" then return spec=="Protection" or class=="DRUID" and spec=="Feral Combat" or class=="DEATHKNIGHT" end
 return role=="HEAL" and (spec=="Holy" or spec=="Discipline" or spec=="Restoration")
end
function R:CanonicalSpec(class,value)
 if self:SpecAllowed(class,value) then return value end
 local G=GRM335;local model=G and G.SpecModel;local token=model and model.Normalize and model.Normalize(class,value) or value
 if class=="DRUID" and (token=="Cat" or token=="Bear") then return "Feral Combat",token=="Bear" and "TANK" or "DPS" end
 local tokens=model and model.Trees and model.Trees[class]
 if tokens then for i,name in ipairs(tokens) do if name==token then return self.specs[class] and self.specs[class][i] end end end
 return nil
end
function R:DefaultRole(class,spec)
 if spec=="Protection" then return "TANK" end
 if spec=="Holy" or spec=="Discipline" or spec=="Restoration" then return "HEAL" end;return "DPS"
end
function R:KnownBuilds(char,personal)
 local builds={};local G=GRM335;local P=G and G.Personal
 local raw=personal and P and P.Source and P:Source("Talents",personal)
 local active=raw and tonumber(raw.ActiveTalents)
 if raw and type(raw.TalentTrees)=="table" then
  local totals={};for tree,ranks in pairs(raw.TalentTrees) do local name,group=tree:match("^(.*)|([12])$");group=tonumber(group);local spec=self:CanonicalSpec(char.class,name)
   if group and spec and type(ranks)=="table" then local sum=0;for _,rank in pairs(ranks) do if type(rank)=="number" and rank>0 then sum=sum+rank end end;totals[group]=totals[group] or {};totals[group][spec]=(totals[group][spec] or 0)+sum end
  end
  for group,values in pairs(totals) do local best,points,tied=nil,0,false;for spec,sum in pairs(values) do if sum>points then best,points,tied=spec,sum,false elseif sum==points then tied=true end end
   if best and not tied then builds[group]={spec=best,role=self:DefaultRole(char.class,best),source="GRM Personal",observedAt=raw.lastUpdate} end
  end
 end
 local profiles=G and G.Enabled and G.RosterProfiles;local presentation=profiles and profiles.GetPresentation and profiles.GetPresentation(char.name)
 if presentation then
  active=active or presentation.activeTalentGroup
  for group=1,2 do local spec,role=self:CanonicalSpec(char.class,presentation.specs and presentation.specs[group]);if spec and not builds[group] then builds[group]={spec=spec,role=role or self:DefaultRole(char.class,spec),source="GRM",observedAt=presentation.raw and presentation.raw[group==1 and "specDetectedAt" or "offSpecDetectedAt"]} end end
 end
 if char.key==self:NameKey(self.name) and GetNumTalentGroups and GetTalentTabInfo then
  local count=GetNumTalentGroups(false);active=GetActiveTalentGroup and GetActiveTalentGroup(false) or active
  for group=1,math.min(2,count or 0) do if not builds[group] then local best,points,tie=nil,0,false
   for tree=1,3 do local _,_,sum=GetTalentTabInfo(tree,false,false,group);sum=tonumber(sum) or 0;if sum>points then best,points,tie=tree,sum,false elseif sum==points then tie=true end end
   if best and not tie and self.specs[char.class] then local spec=self.specs[char.class][best];builds[group]={spec=spec,role=self:DefaultRole(char.class,spec),source="native"} end
  end end
 end
 return builds,(active==1 or active==2) and active or 1
end
function R:OwnCharacters()
 local out,seen={},{};local G=GRM335;local P=G and G.Enabled and G.Personal
 if P and P.Characters and P.Ownership then
  for _,c in ipairs(P:Characters() or {}) do
   if P:Ownership(c) and c.realm==self.realm and self:Member(c.name) and (not c.faction or c.faction==UnitFactionGroup("player")) then
    local key=self:NameKey(c.name);local class=tostring(c.class or ""):upper():gsub("%s+","");if key==self:NameKey(self.name) then local _,nativeClass=UnitClass("player");class=nativeClass end
    if not seen[key] then local char={key=key,name=c.name,class=class,level=c.level,source="GRM Personal",builds={1,2}};char.knownBuilds,char.activeBuild=self:KnownBuilds(char,c);out[#out+1]=char;seen[key]=true end
   end
  end
 end
 local own=self:NameKey(self.name);if not seen[own] then local _,class=UnitClass("player");local char={key=own,name=self.name,class=class,level=UnitLevel("player"),source="native",builds={1,2}};char.knownBuilds,char.activeBuild=self:KnownBuilds(char);out[#out+1]=char end
 table.sort(out,function(a,b)if (a.key==own)~=(b.key==own) then return a.key==own end;return a.key<b.key end);return out
end
function R:EnsureLocalIdentity(e)
 if self:NameKey(e.coordinator)~=self:NameKey(self.name) or not self:CanOrganize(e) then return self:IdentityFor(self.name) end
 local current=self:IdentityFor(self.name);local chars=self:Copy(current and current.characters or {})
 for _,char in ipairs(self:OwnCharacters()) do chars[char.key]=true end
 local key=self:NameKey(self.name);local binding={playerKey=current and current.playerKey or key,mainName=current and current.mainName or self.name,characters=chars,revision=current and current.revision or 1,source="local ownership"}
 if current and self:Digest(current.characters)~=self:Digest(chars) then binding.revision=self:Revision(binding.revision) end
 self.data.identities[key]=binding;return binding
end
function R:MainFor(name)
 local G=GRM335;local key=G and G.Roster and G.Roster.KeyForName and G.Roster.KeyForName(name)
 if not key and G and G.Roster and G.Roster.GetAllCurrentCharacters then for _,c in ipairs(G.Roster.GetAllCurrentCharacters() or {}) do if self:NameKey(c.name)==self:NameKey(name) or self:NameKey(c.fullName)==self:NameKey(name) then key=c.key;break end end end
 local S=G and G.Store;local person=key and S and S.GetPersonIdForCharacter and S.GetPersonIdForCharacter(key);local main=person and S.GetMainKey and S.GetMainKey(person)
 local record=main and G.Roster.GetRecord(main);if record then return self:NameKey(record.name),record.name,"GRM" end
end
function R:IdentityFor(sender)
 local binding=self.data and self.data.identities[self:NameKey(sender)];if binding then return binding end
 local main,name,source=self:MainFor(sender);if not main then return nil end
 local chars={};local G=GRM335
 if G and G.Roster and G.Roster.GetAllCurrentCharacters then for _,c in ipairs(G.Roster.GetAllCurrentCharacters() or {}) do if c.name and self:MainFor(c.name)==main then chars[self:NameKey(c.name)]=true end end end
 chars[self:NameKey(sender)]=true
 return {playerKey=main,mainName=name,characters=chars,revision=1,source=source}
end
function R:BindIdentity(e,sender,mainName,characters,base)
 if not self:Coordinator(e) or not self:Member(sender) or not self:Member(mainName) then return self:Result(false,"PERMISSION") end
 local key=self:NameKey(sender);local old=self.data.identities[key];if (old and old.revision or 0)~=base then return self:Result(false,"CONFLICT") end
 local c={[key]=true};for _,name in ipairs(characters or {}) do if not self:Member(name) then return self:Result(false,"IDENTITY") end;c[self:NameKey(name)]=true end
 local binding={playerKey=self:NameKey(mainName),mainName=mainName,characters=c,revision=self:Revision(base),source="organizer",verifiedBy=self.name}
 self.data.identities[key]=binding;self:Send("IDENTITY",{eventID=e.id,binding=binding,sender=key,epoch=e.epoch},"GUILD");return self:Result(true,nil,binding)
end
function R:Observation(character,build,nativeName)
 local E=ElvUI and ElvUI[1];local I=E and E.InspectData
 if I and I.GetCharacter and I.GetScores then
  local ok,record=pcall(I.GetCharacter,I,nativeName or character)
  if ok and type(record)=="table" and (record.activeGroup or record.activeTalentGroup)==build then
   local success,scores=pcall(I.GetScores,I,record.guid or nativeName or character)
   if success and type(scores)=="table" then local gs=scores.gearScore;local gls=scores.gearLensScore
    local observed=record.specIndex and (self.specs[record.class] or {})[record.specIndex]
    return {source="InspectData readonly",build=build,observedSpec=observed,gs=gs and gs.value and gs.value>0 and math.floor(gs.value+.5) or nil,gls=gls and gls.value and gls.value>0 and math.floor(gls.value+.5) or nil,modelVersion=gls and tostring(gls.version or "?"),observedAt=record.stamp,gsObservedAt=gs and (gs.stamp or record.stamp),glsObservedAt=gls and gls.stamp,partial=gls and gls.partial and true or nil}
   end
  end
 end
 local G=GRM335;local p=G and G.RosterProfiles and G.RosterProfiles.GetPresentation
 if not p or not G.Enabled or not G.Roster or not G.Roster.GetAllCurrentCharacters then return nil end
 local recordKey;for _,c in ipairs(G.Roster.GetAllCurrentCharacters() or {}) do if self:NameKey(c.name)==character then recordKey=c.key;break end end
 local v=recordKey and p(recordKey);if not v then return nil end
 local metric=v.metrics and v.metrics[build];local source=v.sources and v.sources[build]
 local raw=v.raw or {};local gs=v.scores and v.scores[build];local gls=metric and metric.value
 local gsAt=build==1 and math.max(raw.gearScoreDetectedAt or 0,raw.manualGearScoreSetAt or 0) or math.max(raw.offGearScoreDetectedAt or 0,raw.manualOffGearScoreSetAt or 0)
 return {source="GRM readonly",build=build,observedSpec=v.specs and v.specs[build],gs=gs and gs>0 and math.floor(gs+.5) or nil,gls=gls and gls>0 and math.floor(gls+.5) or nil,gsObservedAt=gsAt>0 and gsAt or nil,glsObservedAt=metric and metric.stamp,modelVersion=metric and tostring(metric.modelVersion or metric.model or metric.version or "?"),observedAt=metric and (metric.observedAt or metric.stamp),partial=metric and metric.partial and true or nil,provenance=source and self:Pick(source,{"spec","gs","gls"})}
end
