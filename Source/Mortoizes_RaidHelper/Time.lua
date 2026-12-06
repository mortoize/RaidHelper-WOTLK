local R=MortoizesRaidHelper
function R:Leap(y)return y%4==0 and (y%100~=0 or y%400==0)end
function R:Days(y,m)return ({31,self:Leap(y) and 29 or 28,31,30,31,30,31,31,30,31,30,31})[m]end
function R:ValidDate(t)return type(t)=="table" and type(t.year)=="number" and t.year%1==0 and t.year>=2000 and t.year<=2100 and type(t.month)=="number" and t.month%1==0 and t.month>=1 and t.month<=12 and type(t.day)=="number" and t.day%1==0 and t.day>=1 and t.day<=self:Days(t.year,t.month) and type(t.hour)=="number" and t.hour%1==0 and t.hour>=0 and t.hour<24 and type(t.minute)=="number" and t.minute%1==0 and t.minute>=0 and t.minute<60 end
function R:Civil(t)
 if not self:ValidDate(t) then return nil end
 local days=0;for y=2000,t.year-1 do days=days+(self:Leap(y) and 366 or 365) end;for m=1,t.month-1 do days=days+self:Days(t.year,m) end
 return ((days+t.day-1)*24+t.hour)*60+t.minute
end
function R:FromCivil(n)
 local day=math.floor(n/1440);local t={year=2000,month=1,hour=math.floor(n%1440/60),minute=n%60}
 if day<0 then return nil end
 while day>=(self:Leap(t.year) and 366 or 365) do day=day-(self:Leap(t.year) and 366 or 365);t.year=t.year+1 end
 while day>=self:Days(t.year,t.month) do day=day-self:Days(t.year,t.month);t.month=t.month+1 end;t.day=day+1;return t
end
function R:AddMinutes(t,n)local v=self:Civil(t);return v and self:FromCivil(v+n) end
function R:ServerDate()
 if not CalendarGetDate or not GetGameTime then return nil end
 local _,m,d,y=CalendarGetDate();local h,n=GetGameTime();local t={year=y,month=m,day=d,hour=h,minute=n};if self:ValidDate(t) then return t end
end
function R:ServerNow()local t=self:ServerDate();return t and self:Civil(t) end
function R:DateText(t)if not self:ValidDate(t) then return "?" end;return string.format("%04d-%02d-%02d %02d:%02d",t.year,t.month,t.day,t.hour,t.minute)..self:T(" server"," szerver") end
function R:ParseDate(s)local y,m,d,h,n=tostring(s):match("^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d)$");local t={year=tonumber(y),month=tonumber(m),day=tonumber(d),hour=tonumber(h),minute=tonumber(n)};return self:ValidDate(t) and t or nil end
function R:Weekday(t)return (math.floor(self:Civil(t)/1440)+5)%7+1 end -- Monday=1; 2000-01-01 Saturday.
