local R=MortoizesRaidHelper
-- Owned SHA-256 implementation, FIPS 180-4. Native bit library when available.
local MOD=4294967296
local function bitop(a,b,xor)
 a=a%MOD;b=b%MOD;local result,p=0,1
 for _=1,32 do local aa,bb=a%2,b%2;if (xor and aa~=bb) or (not xor and aa==1 and bb==1) then result=result+p end;a=math.floor(a/2);b=math.floor(b/2);p=p*2 end;return result
end
local function bandFallback(a,b)return bitop(a,b,false)end
local function bxorFallback(a,b,c)
 local n=bitop(a,b,true);return c and bitop(n,c,true) or n
end
local function shrFallback(a,n)return math.floor(a%MOD/2^n)end
local function rorFallback(a,n)return (shrFallback(a,n)+(a%2^n)*2^(32-n))%MOD end
local K={1116352408,1899447441,3049323471,3921009573,961987163,1508970993,2453635748,2870763221,3624381080,310598401,607225278,1426881987,1925078388,2162078206,2614888103,3248222580,3835390401,4022224774,264347078,604807628,770255983,1249150122,1555081692,1996064986,2554220882,2821834349,2952996808,3210313671,3336571891,3584528711,113926993,338241895,666307205,773529912,1294757372,1396182291,1695183700,1986661051,2177026350,2456956037,2730485921,2820302411,3259730800,3345764771,3516065817,3600352804,4094571909,275423344,430227734,506948616,659060556,883997877,958139571,1322822218,1537002063,1747873779,1955562222,2024104815,2227730452,2361852424,2428436474,2756734187,3204031479,3329325298}
function R:SHA256(s)
 -- Capability selection per invocation also permits late/partial classic bit
 -- libraries. Native signed results differ only by multiples of 2^32; every
 -- schedule/state addition below normalizes modulo 2^32 before storage.
 local bits=type(bit)=="table" and bit or {}
 local band=type(bits.band)=="function" and bits.band or bandFallback
 local bxor=type(bits.bxor)=="function" and bits.bxor or bxorFallback
 local shr=type(bits.rshift)=="function" and bits.rshift or shrFallback
 local ror=type(bits.ror)=="function" and bits.ror or rorFallback
 local bytes=#s;local pad=(55-bytes)%64;s=s..string.char(128)..string.rep("\0",pad)..string.char(0,0,0,0,math.floor(bytes*8/16777216)%256,math.floor(bytes*8/65536)%256,math.floor(bytes*8/256)%256,bytes*8%256)
 local h={1779033703,3144134277,1013904242,2773480762,1359893119,2600822924,528734635,1541459225}
 local w={} -- One private workspace per call; reentrant, reused across blocks.
 for offset=1,#s,64 do
  for j=0,15 do local a,b,c,d=s:byte(offset+j*4,offset+j*4+3);w[j+1]=((a*256+b)*256+c)*256+d end
  for j=17,64 do local a,b=w[j-15],w[j-2];w[j]=(w[j-16]+bxor(ror(a,7),ror(a,18),shr(a,3))+w[j-7]+bxor(ror(b,17),ror(b,19),shr(b,10)))%MOD end
  local a,b,c,d,e,f,g,hh=unpack(h)
  for j=1,64 do local t1=(hh+bxor(ror(e,6),ror(e,11),ror(e,25))+bxor(band(e,f),band(MOD-1-e,g))+K[j]+w[j])%MOD;local t2=(bxor(ror(a,2),ror(a,13),ror(a,22))+bxor(band(a,b),band(a,c),band(b,c)))%MOD;hh=g;g=f;f=e;e=(d+t1)%MOD;d=c;c=b;b=a;a=(t1+t2)%MOD end
  h[1]=(h[1]+a)%MOD;h[2]=(h[2]+b)%MOD;h[3]=(h[3]+c)%MOD;h[4]=(h[4]+d)%MOD
  h[5]=(h[5]+e)%MOD;h[6]=(h[6]+f)%MOD;h[7]=(h[7]+g)%MOD;h[8]=(h[8]+hh)%MOD
 end
 local out={};for i,v in ipairs(h) do out[i]=string.format("%08x",v) end;return table.concat(out)
end
function R:Digest(v)
 local body,why=self:Encode(v);if not body then return nil,why end
 -- Content keys, never table identity/revision: in-place edits must invalidate.
 -- Session memory only; at most 256 x 4096 input bytes, never saved or exported.
 if #body>4096 then return self:SHA256(body) end
 local cache=self.digestMemo
 if not cache or cache.hash~=self.SHA256 then cache={hash=self.SHA256,values={},keys={},next=1};self.digestMemo=cache end
 local hit=cache.values[body];if hit then return hit end
 local digest=self:SHA256(body);local old=cache.keys[cache.next];if old then cache.values[old]=nil end
 cache.keys[cache.next]=body;cache.values[body]=digest;cache.next=cache.next%256+1;return digest
end
