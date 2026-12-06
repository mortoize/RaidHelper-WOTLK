local R=MortoizesRaidHelper
-- Owned, deterministic typed codec. No executable input; byte-length strings.
function R:Encode(value,maximum)
 local nodes,seen=0,{};local function write(v,depth)
  nodes=nodes+1;if nodes>8192 or depth>16 then error("codec structure limit") end
  local kind=type(v)
  if kind=="string" then if #v>65536 then error("string limit") end;return "s"..#v..":"..v
  elseif kind=="boolean" then return v and "t" or "f"
  elseif kind=="number" then if v~=v or v%1~=0 or math.abs(v)>9007199254740991 then error("integer required") end;return "i"..string.format("%.0f",v)..":"
  elseif kind~="table" then error("unsupported type") end
  if seen[v] then error("cyclic table") end;seen[v]=true;local keys={};for k in pairs(v) do if type(k)~="string" and (type(k)~="number" or k%1~=0 or k<1) then error("invalid key") end;keys[#keys+1]=k end
  table.sort(keys,function(a,b)if type(a)==type(b) then return a<b end;return type(a)<type(b) end)
  local out={"m",tostring(#keys),":"};for _,k in ipairs(keys) do out[#out+1]=write(k,depth+1);out[#out+1]=write(v[k],depth+1) end;out[#out+1]="e";seen[v]=nil;return table.concat(out)
 end
 local ok,body=pcall(write,value,0);if not ok or #body>(maximum or 65536) then return nil,"CODEC_LIMIT" end;return body
end
function R:Decode(body,maximum)
 if type(body)~="string" or #body>(maximum or 65536) then return nil,"CODEC_LIMIT" end
 local pos,nodes=1,0;local function count(signed)
  local e=body:find(":",pos,true);if not e or e-pos>17 then error("length") end;local s=body:sub(pos,e-1)
  if not s:match(signed and "^%-?%d+$" or "^%d+$") or (#s>1 and s:sub(1,1)=="0") or s=="-0" then error("noncanonical number") end
  local n=tonumber(s);if not n or math.abs(n)>9007199254740991 then error("number") end;pos=e+1;return n
 end
 local function read(depth)
  nodes=nodes+1;if nodes>8192 or depth>16 then error("structure") end;local tag=body:sub(pos,pos);pos=pos+1
  if tag=="s" then local n=count();if n>65536 or pos+n-1>#body then error("string") end;local s=body:sub(pos,pos+n-1);pos=pos+n;return s
  elseif tag=="i" then return count(true)
  elseif tag=="t" then return true elseif tag=="f" then return false
  elseif tag=="m" then local n=count();if n>2048 then error("map") end;local t={};for _=1,n do local k=read(depth+1);if type(k)~="string" and (type(k)~="number" or k<1 or k%1~=0) then error("key") end;if t[k]~=nil then error("duplicate key") end;t[k]=read(depth+1) end;if body:sub(pos,pos)~="e" then error("end") end;pos=pos+1;return t end
  error("tag")
 end
 local ok,v=pcall(read,0);if not ok or pos~=#body+1 then return nil,"CODEC_INVALID" end
 local canonical=self:Encode(v,maximum);if canonical~=body then return nil,"CODEC_NONCANONICAL" end;return v
end
function R:Pick(source,fields)local t={};for _,k in ipairs(fields) do if source[k]~=nil then t[k]=self:Copy(source[k]) end end;return t end
