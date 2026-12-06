local R=MortoizesRaidHelper
function R:ValidText(s,maximum)
 if type(s)~="string" or #s>maximum then return false end
 local i=1
 while i<=#s do local a=s:byte(i);local count=0
  if a<128 then if a==0 or a<32 and a~=9 and a~=10 and a~=13 then return false end
  elseif a>=194 and a<=223 then count=1 elseif a>=224 and a<=239 then count=2 elseif a>=240 and a<=244 then count=3 else return false end
  if i+count>#s then return false end
  for j=1,count do local b=s:byte(i+j);if b<128 or b>191 then return false end end
  local b=s:byte(i+1);if count>0 and (a==224 and b<160 or a==237 and b>=160 or a==240 and b<144 or a==244 and b>=144) then return false end
  i=i+count+1
 end;return true
end
function R:Literal(s)
 if type(s)~="string" then return s end
 return s:gsub("|+",function(run)return #run%2==1 and run.."|" or run end)
end
function R:UTF8Prefix(text,bytes)
 local last=math.min(#text,math.max(0,bytes));local nextByte=text:byte(last+1)
 while last>0 and nextByte and nextByte>=128 and nextByte<=191 do last=last-1;nextByte=text:byte(last+1) end
 -- Do not split WoW's escaped literal pipe pair either.
 local _,pipes=text:sub(1,last):match("()(|+)$");if pipes and #pipes%2==1 then last=last-1 end
 return text:sub(1,last)
end
