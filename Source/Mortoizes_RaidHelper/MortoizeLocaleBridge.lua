-- Original 3.3.5a locale and EC adapter. No collector locale mutation.
local ADDON,NS=...
local L=_G["Mortoizes_RaidHelper_DocumentationLocale"]
local A=MortoizesRaidHelper
if not A then return end
L.legacySelection=function()return MortoizesRaidHelperCharDB and MortoizesRaidHelperCharDB.profile and MortoizesRaidHelperCharDB.profile.language end
L.rootKey="mortoizesRaidHelper";L.helpKey="help"
L.standalone=false
L.title="|cff76b8e7Mortoize's|r |cffd7b56dRaid Helper|r"
A.DocumentationLocale=L
local function text(en,hu,language)return L:Text(en,hu,language)end
local function branch()return L:Language()=="huHU"and"hu"or"en"end
local function open(first,second)return L:OpenHelp(first==A and second or first)end
A.T=function(self,en,hu)
 self.translations=self.translations or{}
 local pair={en,hu};self.translations[en]=pair;if hu then self.translations[hu]=pair end
 local value=text(en,hu);self.translations[value]=pair
 return value
end
A.LocalText=function(self,value)
 local pair=self.translations and self.translations[value]
 return pair and text(pair[1],pair[2])or L:Source(value)
end
L.changed=function()if A.ProfileChanged then A:ProfileChanged()end end
A.OpenHelp=open
local function wrap(object,name)
 local old=object and object[name]
 if type(old)~="function"then return end
 object[name]=function(...)
  local function pack(...)return{n=select("#",...),...}end
  local result=pack(old(...));L:InstallOptions();return unpack(result,1,result.n)
 end
end
for _,name in ipairs({"InstallOptions","BuildOptions","InsertOptions","RebuildOptions","RegisterOptions"})do wrap(A,name)end
L:Start()
