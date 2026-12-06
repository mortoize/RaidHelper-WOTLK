local R=MortoizesRaidHelper
local function flag(v)return v==true or v==1 end
function R:NativeReady()
 if not self.nativeLoadAttempted then
  self.nativeLoadAttempted=true
  if LoadAddOn and (not IsAddOnLoaded or not IsAddOnLoaded("Blizzard_Calendar")) then pcall(LoadAddOn,"Blizzard_Calendar") end
 end
 for _,api in ipairs({"CalendarGetDate","CalendarGetMonth","CalendarGetEventInfo","CalendarGetEventIndex","CalendarOpenEvent","CalendarCloseEvent","CalendarSetAbsMonth","CalendarGetNumDayEvents","CalendarGetDayEvent","OpenCalendar","CalendarIsActionPending"}) do if type(_G[api])~="function" then return false end end
 if not self:ServerDate() then return false,"NATIVE_NOT_READY" end
 self:NativeInstallObservers();return true
end
function R:Marker(e,nonce)
 local j=self.nativeActive;local b=self.db.nativeBindings and self.db.nativeBindings[e.id]
 nonce=nonce or (j and j.event and j.event.id==e.id and j.nonce) or (b and b.nonce) or "000000000000"
 return string.format("MRH2:%s:%s:%d:%d:%s:%d:%s",e.id,e.coordinator,e.epoch,e.publishedRevision or 0,e.publicDigest or "-",e.bindingEpoch or 1,nonce)
end
function R:ReadMarker(description)
 if type(description)~="string" then return nil end
 local _,newCount=description:gsub("MRH2:","");local _,oldCount=description:gsub("%[MRH1:","")
 if newCount+oldCount~=1 then return nil end
 local id,coord,epoch,rev,digest,binding,nonce=description:match("MRH2:([%w_%-]+):([^:%[%]\n]+):(%d+):(%d+):([%x%-]+):(%d+):(%x+)%s*$")
 local version=2
 if not id then id,coord,epoch,rev,digest=description:match("%[MRH1:([%w_%-]+):([^:%[%]\n]+):(%d+):(%d+):([%x%-]+)%]%s*$");version=1 end
 if not id or #id>48 or #coord>64 or #digest~=64 and digest~="-" then return nil end
 epoch=tonumber(epoch);rev=tonumber(rev);binding=tonumber(binding) or 1
 if not self:Revision(epoch) or epoch<1 or not self:Revision(rev) or not self:Revision(binding) or binding<1 or version==2 and #nonce~=12 then return nil end
 return {id=id,coordinator=coord,epoch=epoch,publishedRevision=rev,publicDigest=digest~="-" and digest or nil,bindingEpoch=binding,nonce=nonce,version=version}
end
function R:NativeHumanDescription(info)
 if not self:ReadMarker(info.description) then return info.description or "" end
 return (info.description or ""):gsub("\n?MRH2:[^\n]+%s*$",""):gsub("\n?%[MRH1:[^%[%]]+%]%s*$","")
end
function R:NativeInfo()
 if not CalendarGetEventInfo then return nil end
 local title,description,creator,eventType,repeatOption,maxSize,texture,weekday,month,day,year,hour,minute,lw,lm,ld,ly,lh,ln,locked,auto,pending,status,inviteType,calendarType=CalendarGetEventInfo()
 if not title then return nil end
 local marker=self:ReadMarker(description)
 -- GC5 exposes its stripped tag through this public getter; never use its raw originals.
 if not marker and CalendarGetEventDescriptionTag then local ok,tag=pcall(CalendarGetEventDescriptionTag);if ok and type(tag)=="string" and #tag<=255 then marker=self:ReadMarker("["..tag.."]") end end
 local info={title=title,description=description or "",creator=creator,start={year=year,month=month,day=day,hour=hour,minute=minute},eventType=eventType,repeatOption=repeatOption,maxSize=maxSize,texture=texture,autoApprove=flag(auto),pending=flag(pending),status=status,inviteType=inviteType,calendarType=calendarType,locked=flag(locked),marker=marker,legacyMarker=marker~=nil,editable=CalendarEventCanEdit and flag(CalendarEventCanEdit())}
 if not marker then info.marker=self:NativePlainMarker(info) end
 return info
end
function R:NativeProjection(info)
 if not info then return nil end
 return {title=info.title,description=self:NativeHumanDescription(info),marker=info.legacyMarker and self:Copy(info.marker) or nil,start=self:Copy(info.start),eventType=info.eventType,repeatOption=info.repeatOption,texture=info.texture,calendarType=info.calendarType,locked=info.locked,autoApprove=info.autoApprove}
end
function R:NativeRecordKey(info)
 return self:Digest({creator=self:NameKey(info.creator),title=info.title,description=self:NativeHumanDescription(info),start=info.start,eventType=info.eventType,repeatOption=info.repeatOption,texture=info.texture,calendarType=info.calendarType,locked=info.locked,autoApprove=info.autoApprove})
end
function R:NativeLogicalMarker(e)
 return {id=e.id,coordinator=e.coordinator,epoch=e.epoch,publishedRevision=e.publishedRevision or 0,publicDigest=e.publicDigest,bindingEpoch=e.bindingEpoch or 1,version=3}
end
function R:NativePlainMarker(info)
 local j=self.nativeActive;local e=j and j.event
 if not e and j and j.kind=="discover" then
  local key=self:NativeRecordKey(info);local found
  local function add(record)
   if record and record.scope==self.scope and record.nativeRecord==key and self:NameKey(record.creator)==self:NameKey(info.creator) then
    if found and found.id~=record.id then return false end;found=record
   end;return true
  end
  for _,record in pairs(self.data.events) do if not add(record) then return nil end end
  for _,journal in pairs(self.db.journal) do if journal.scope==self.scope and not add(journal.event) then return nil end end
  return found and self:NativeLogicalMarker(found)
 end
 if not e or info.calendarType~="GUILD_EVENT" or self:NameKey(info.creator)~=self:NameKey(e.creator) then return nil end
 local current=self.data.events[e.id];local binding=self.db.nativeBindings[e.id];if type(binding)~="table" then binding=nil end;local key=self:NativeRecordKey(info)
 if j.kind~="preflightCreate" then for id,record in pairs(self.data.events) do if id~=e.id and record.nativeRecord==key and not self:IsEventDeleted(id) then return nil end end end
 local known=current or binding and binding.scope==self.scope and binding
 local witness=j.witness and self:NameKey(j.witness)
 local trusted=e.coordinator==e.creator or known and known.coordinator==e.coordinator and known.epoch==e.epoch or witness==self:NameKey(e.creator) or known and witness==self:NameKey(known.coordinator) and e.epoch==known.epoch+1 or j.initialKind=="transfer" and current and self:Coordinator(current) or (j.initialKind=="restore" or j.initialKind=="relink") and current and e.coordinator==self.name and self:CanOrganize(current,nil,true) or j.initialKind=="link" and j.ownsContext and info.editable
 if not trusted then return nil end
 if j.kind=="link" and not j.settingFields and not j.written then return nil end
 if j.settingFields and not self:NativeHeaderChanged(e,info) then return self:NativeLogicalMarker(e) end
 if witness and e.nativeRecord==key then return self:NativeLogicalMarker(e) end
 if current and current.nativeRecord==key then return self:NativeLogicalMarker(current) end
 if e.nativeRecord==key then return self:NativeLogicalMarker(e) end
 if binding and binding.scope==self.scope and binding.key==key then return self:NativeLogicalMarker(current or e) end
 if j.initialKind=="create" and not e.nativeRecord and not self:NativeHeaderChanged(e,info) then return self:NativeLogicalMarker(e) end
 return nil
end
function R:NativeRemember(e,info)
 local marker=info.marker
 local a={verified=true,scope=self.scope,epoch=marker.epoch,bindingEpoch=marker.bindingEpoch,coordinator=marker.coordinator,creator=info.creator,publicDigest=marker.publicDigest,publishedRevision=marker.publishedRevision,date=self:Copy(info.start),checked=self:Now(),projection=self:Digest(self:NativeProjection(info))}
 self.db.authority[e.id]=a
 a.nativeRecord=self:NativeRecordKey(info);a.headerKey=self:NativeActualHeaderKey(info)
 self.db.nativeBindings[e.id]={scope=self.scope,eventID=e.id,bindingEpoch=marker.bindingEpoch,epoch=marker.epoch,coordinator=marker.coordinator,nonce=marker.nonce,version=marker.version,key=a.nativeRecord,projection=a.projection,date=self:Copy(info.start)}
 return a
end
function R:NativeActualHeaderKey(info)
 return self:Digest({title=info.title,description=self:NativeHumanDescription(info),start=info.start,eventType=info.eventType,texture=info.texture,locked=info.locked})
end
function R:NativeExpectedHeaderKey(e)
 local instance=self:NativeInstanceProjection(e)
 return self:Digest({title=self:NativeTitle(e),description=self:NativeDescription(e),start=e.start,eventType=instance and instance.eventType,texture=instance and instance.texture,locked=e.signupState=="closed"})
end

R.nativeRaidNames={ICC="Icecrown Citadel",RS="The Ruby Sanctum",NAXX="Naxxramas",OS="The Obsidian Sanctum",EOE="The Eye of Eternity",ULDUAR="Ulduar",TOC="Trial of the Crusader",ONY="Onyxia's Lair",VOA="Vault of Archavon",KARA="Karazhan",ZA="Zul'Aman",AQ20="Ruins of Ahn'Qiraj",MC="Molten Core",BWL="Blackwing Lair",AQ40="Temple of Ahn'Qiraj"}
function R:NativeTitle(e)
 if e.state~="cancelled" then return e.title end
 return "Cancelled: "..e.title
end
function R:CalendarDescriptionPlan(e)
 local edit=CalendarCreateEventDescriptionEdit;local limit=edit and edit.GetMaxLetters and edit:GetMaxLetters() or 255
 if type(limit)~="number" or limit<1 then limit=255 end;limit=math.min(limit,255)
 local available=limit
 local text=e.calendarDescription or e.description
 if type(text)~="string" then return nil,"FIELD_description" end
 if #text<=available then return text,nil,available,e.calendarDescription~=nil end
 local suffix="..."
 if available<#suffix then return nil,"NATIVE_DESCRIPTION_LIMIT_"..limit end
 -- The full MRH description is never modified. The excerpt is explicit in the UI.
 if text:sub(-#suffix)==suffix then text=text:sub(1,-#suffix-1) end
 return self:UTF8Prefix(text,available-#suffix)..suffix,nil,available,true
end
function R:PrepareCalendarDescription(e)
 local text,why,available,separate=self:CalendarDescriptionPlan(e)
 if not text then return false,why end
 e.calendarDescription=separate and text or nil;return true,nil,text,available
end
function R:NativeDescription(e)return e.calendarDescription or e.description end
function R:AdoptNativeDescription(e,info)
 local text=self:Literal(self:NativeHumanDescription(info))
 if e.calendarDescription~=nil then e.calendarDescription=text else e.description=text end
end
function R:NativeProjectionMismatch(expected,actual)
 local fields={}
 for _,key in ipairs({"title","description","marker","start","eventType","repeatOption","texture","calendarType","locked","autoApprove"}) do
  if self:Digest({value=expected and expected[key]})~=self:Digest({value=actual and actual[key]}) then fields[#fields+1]=key end
 end
 return table.concat(fields,",")
end

function R:NativeInstanceProjection(e)
 if e.instance=="OTHER" then return {eventType=CALENDAR_EVENTTYPE_OTHER or 5} end
 -- Original 3.3.5 FrameXML exposes four values per texture, not a stable ID.
 if not CalendarEventGetTextures or not CalendarEventSetTextureID then return nil end
 local function pack(...)return {n=select("#",...),...}end
 local function normal(s)return tostring(s or ""):lower():gsub("[^a-z0-9]",""):gsub("the",""):gsub("of","")end
 local target=normal(self.nativeRaidNames[e.instance]);if target=="" then return false end
 local textures=pack(CalendarEventGetTextures(CALENDAR_EVENTTYPE_RAID or 1));local best,score
 for i=1,textures.n,4 do
  if normal(textures[i]):find(target,1,true) or normal(textures[i+1]):find(target,1,true) then
   local difficulty=tostring(textures[i+3] or "");local points=1;local size=difficulty:match("(%d+)")
   if not size or tonumber(size)==e.capacity then
    if size then points=points+4 end
    local heroic=difficulty:lower():find("heroic",1,true);if (e.difficulty=="Heroic")==(heroic and true or false) then points=points+2 end
    if not score or points>score then best=(i-1)/4+1;score=points end
   end
  end
 end
 if not best then return nil end;return {eventType=CALENDAR_EVENTTYPE_RAID or 1,texture=best}
end
function R:NativeSetInstance(e)
 local projection=self:NativeInstanceProjection(e);if not projection then return false end
 self:NativeCall("CalendarEventSetType",projection.eventType)
 if projection.texture then self:NativeCall("CalendarEventSetTextureID",projection.texture) end
 return true,projection
end

function R:NativeHeaderChanged(e,info)
 local instance=self:NativeInstanceProjection(e)
 if instance and (info.eventType~=instance.eventType or instance.texture and info.texture~=instance.texture) then return true end
 return info.title~=self:NativeTitle(e) or self:Civil(info.start)~=self:Civil(e.start) or self:NativeHumanDescription(info)~=self:NativeDescription(e) or (info.locked and true or false)~=(e.signupState=="closed")
end

local originalErrorText=R.ErrorText
function R:ErrorText(code)
 local messages={
  NATIVE_PENDING={"Calendar is busy. No write was sent.","A naptár foglalt. Nem küldtünk írást."},
  NATIVE_MISSING_UNCONFIRMED={"The native event is not visible yet. History is kept; use Calendar recovery to check it again.","A natív esemény most nem látható. Az előzmény megmarad; a Naptár helyreállítása alatt újra ellenőrizhető."},
  NATIVE_NOT_APPLIED={"The fresh native read still contains the previous state. No change was confirmed.","A friss natív visszaolvasás még a korábbi állapotot mutatja. A módosítás nincs igazolva."},
  NATIVE_PREPARE_FAILED={"The native editor did not retain the requested fields. Nothing was submitted.","A natív szerkesztő nem tartotta meg a kért mezőket. Nem küldtünk mentést."},
  NATIVE_EVENT_CHANGED={"The Calendar context or event changed. Check it again before saving.","A naptár kontextusa vagy az esemény megváltozott. Mentés előtt ellenőrizd újra."},
  NATIVE_REMOVE_RIGHT={"The native Calendar does not allow this character to remove the event.","A natív Calendar nem engedi ezzel a karakterrel az esemény törlését."},
  NATIVE_RECORD_AMBIGUOUS={"An identical raid already exists or this connection is ambiguous. Use Calendar recovery to connect the existing raid.","Már van azonos raid, vagy a kapcsolat nem egyértelmű. A Naptár helyreállítása alatt kapcsolódj a meglévő eseményhez."},
  NATIVE_UNSAVED_EDITOR={"Save or discard the changes in the native Calendar editor before reconnecting.","Újrakapcsolás előtt mentsd vagy vesd el a natív Calendar szerkesztőjének módosításait."},
  RESTORE_REQUIRED={"A legacy deletion needs explicit native recovery.","A korábbi törlés külön natív helyreállítást igényel."}
 }
 local text=messages[code];return text and self:T(text[1],text[2]) or originalErrorText(self,code)
end

