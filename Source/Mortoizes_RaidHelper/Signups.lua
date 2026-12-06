local R=MortoizesRaidHelper
R.offerFields={"id","characterKey","characterName","class","build","spec","role","observation"}
R.signupFields={"eventID","eventRevision","playerKey","mainName","revision","epoch","origin","operationID","response","arrival","note","offers","guest","characters","identityRevision","nativeResponses","nativeConflict","nativeRevision"}
function R:Dense(t,max)
 if type(t)~="table" or #t>max then return false end;local n=0;for k in pairs(t) do if type(k)~="number" or k%1~=0 or k<1 or k>#t then return false end;n=n+1 end;return n==#t
end
function R:PublicSignup(s)
 local t=self:Pick(s,self.signupFields);t.offers={}
 t.note=self:Literal(t.note)
 for _,o in ipairs(s.offers or {}) do local offer=self:Pick(o,self.offerFields)
  if offer.observation then offer.observation=self:Pick(offer.observation,{"source","build","observedSpec","gs","gls","modelVersion","observedAt","gsObservedAt","glsObservedAt","partial","provenance"}) end
  t.offers[#t.offers+1]=offer
 end;return t
end
function R:ValidateSignup(e,s,identity,allowGuest)
 if type(s)~="table" or s.eventID~=e.id or not ({yes=true,maybe=true,late=true,no=true})[s.response] or not self:ValidText(s.note,240) or not self:Dense(s.offers,20) then return false,"SIGNUP_INVALID" end
 if (s.response=="yes" or s.response=="late") and #s.offers==0 then return false,"OFFER_REQUIRED" end
 if allowGuest and (not self:ValidText(s.playerKey,64) or not self:ValidText(s.mainName,64) or not self:Revision(s.revision) or not self:Revision(s.epoch)) then return false,"SIGNUP_INVALID" end
 if s.nativeResponses~=nil then
  if type(s.nativeResponses)~="table" or not self:Revision(s.nativeRevision or 0) then return false,"SIGNUP_INVALID" end
  local count=0;for name,v in pairs(s.nativeResponses) do count=count+1;if count>200 or not self:ValidText(name,64) or type(v)~="table" or not self:Revision(v.revision) or not ({yes=true,no=true,maybe=true})[v.state] then return false,"SIGNUP_INVALID" end end
 end
 if s.response=="late" and (not self:ValidDate(s.arrival) or self:Civil(s.arrival)<self:Civil(e.start) or self:Civil(s.arrival)>self:Civil(e.start)+1440) then return false,"ARRIVAL" end
 local ids,chars={},{};for _,o in ipairs(s.offers) do
  if type(o)~="table" or type(o.id)~="string" or #o.id>96 or ids[o.id] or type(o.characterName)~="string" or #o.characterName>64 or o.characterKey~=self:NameKey(o.characterName) or (o.build~=1 and o.build~=2) or not self:SpecAllowed(o.class,o.spec) or not self:RoleAllowed(o.class,o.spec,o.role) then return false,"OFFER_INVALID" end
  if identity and not identity.characters[o.characterKey] then return false,"IDENTITY" end
  if s.response~="no" and not allowGuest then local member=self:Member(o.characterName);if not member then return false,"GUILD_CHARACTER_REQUIRED" end;if (e.minimumLevel or 0)>0 and (not member.level or member.level<e.minimumLevel) then return false,"MINIMUM_LEVEL" end end
  local key=o.characterKey..":"..o.build;if ids[key] then return false,"OFFER_DUPLICATE" end;ids[key]=true;ids[o.id]=true;chars[o.characterKey]=true
  if o.observation then local m=o.observation;if type(m)~="table" or m.build~=o.build then return false,"OBSERVATION" end;for _,k in ipairs({"gs","gls","observedAt"}) do if m[k]~=nil and (type(m[k])~="number" or m[k]<0 or m[k]%1~=0) then return false,"OBSERVATION" end end end
  if o.observation then local m=o.observation
   for _,k in ipairs({"source","observedSpec","modelVersion"}) do if m[k]~=nil and (type(m[k])~="string" or #m[k]>80) then return false,"OBSERVATION" end end
   if m.provenance then if type(m.provenance)~="table" then return false,"OBSERVATION" end;for k,v in pairs(m.provenance) do if not ({spec=true,gs=true,gls=true})[k] or type(v)~="string" or #v>160 then return false,"OBSERVATION" end end end
  end
 end
 local count=0;for _ in pairs(chars) do count=count+1 end;if count>10 then return false,"CHARACTER_LIMIT" end;return true
end
function R:OwnWorkingCopy(e)
 local identity=self:IdentityFor(self.name);local key=identity and identity.playerKey or self:NameKey(self.name)
 local accepted=self.data.signups[e.id] and self.data.signups[e.id][key]
 local copy=accepted and self:PublicSignup(accepted) or {eventID=e.id,eventRevision=e.revision,playerKey=key,response=self.profile.defaultResponse or "maybe",note="",offers={},revision=0,mainName=identity and identity.mainName or self.name}
 return copy,identity
end
function R:LatestOwnOperation(id)
 local latest,key
 for operation,item in pairs(self.outbox or {}) do if item.request.eventID==id and (not latest or (item.savedAt or 0)>(latest.savedAt or 0) or (item.savedAt or 0)==(latest.savedAt or 0) and (item.savedSequence or 0)>(latest.savedSequence or 0)) then latest=item;key=operation end end
 return latest,key
end
function R:SaveSignup(e,working)
 if self:IsEventDeleted(e.id) then return self:Result(false,"EVENT_DELETED") end
 if not self.data or e.scope~=self.scope or not self.data.events[e.id] then return self:Result(false,"EVENT_SCOPE") end
 e=self.data.events[e.id]
 if e.requireReconfirmRevision and (working.eventRevision or 0)<e.requireReconfirmRevision then return self:Result(false,"CONFLICT") end
 if not self:Member(self.name) then return self:Result(false,"NO_GUILD") end
 if e.state=="cancelled" then return self:Result(false,"CANCELLED") end
 if e.state=="archived" then return self:Result(false,"ARCHIVED") end
 local identity=self:EnsureLocalIdentity(e);local owns={};for _,c in ipairs(self:OwnCharacters()) do owns[c.key]=true end
 local ok,why=self:ValidateSignup(e,working,{characters=owns});if not ok then return self:Result(false,why) end
 local req=self:PublicSignup(working);req.baseRevision=working.revision or 0;req.revision=nil;req.epoch=e.epoch;req.scope=self.scope;req.operationID=self:NextID("o");req.origin=self.name
 req.playerKey=identity and identity.playerKey or self:NameKey(self.name);req.identityRevision=identity and identity.revision or 0
 req.nativeResponses=nil;req.nativeConflict=nil;req.nativeRevision=nil;req.characters=nil;req.guest=nil
 local normalized,reason=self:ValidateSignup(e,req,{characters=owns});if not normalized then return self:Result(false,reason) end
 local body=self:Encode(req,16384);if not body then return self:Result(false,"SIGNUP_SIZE") end
 local base=self.data.signups[e.id] and self.data.signups[e.id][req.playerKey]
 local item={request=req,base=base and self:PublicSignup(base),digest=self:SHA256(body),state=identity and "pending" or "identityPending",attempts=0,native="pending",workingDigest=self:Digest(working),savedAt=self:ServerNow(),savedSequence=self.db.serial}
 self.outbox[req.operationID]=item;self:NativeRSVP(e,req.response,function(success,code,info)
  item.native=success and "ack" or code
  if success and info and identity then self.db.nativeReportSerial=(self.db.nativeReportSerial or 0)+1;local report={eventID=e.id,epoch=e.epoch,playerKey=identity.playerKey,status=info.status,reportRevision=self.db.nativeReportSerial,operationID=req.operationID}
   if self:Coordinator(e) then self:RecordNativeResponse(e,self.name,report) else self:Send("NATIVE_REPORT",report,"WHISPER",e.coordinator) end
  end;self:Changed()
 end)
 self:RetryOwn(item);return self:Result(true,nil,item)
end
function R:RetryOwn(item)
 if item.state=="ack" or item.state=="conflict" or item.state=="rejected" or item.state=="approvalPending" or item.state=="identityPending" and item.error then return end
 local e=self.data.events[item.request.eventID];if not e then return end
 if item.attempts>=3 then item.state="unavailable";item.error="COORDINATOR";self:Changed();return end
 if not self.profile.sync and self:NameKey(e.coordinator)~=self:NameKey(self.name) then item.state="unavailable";item.error="SYNC_OFF";self:Changed();return end
 item.attempts=item.attempts+1
 if self:NameKey(e.coordinator)==self:NameKey(self.name) then
  if self:SignupCoordinator(e) then self:AcceptOwn(self.name,item.request,item.digest) else item.state="rejected";item.error="PERMISSION";self:Changed() end
 else self:Send("OWN_REQUEST",item.request,item.attempts==1 and "GUILD" or "WHISPER",e.coordinator) end
 if item.state=="pending" or item.state=="identityPending" then local delays={5,15,45};self:Later("retry:"..item.request.operationID,delays[item.attempts]+math.random(),function()R:RetryOwn(item)end) end
end
function R:OwnReply(e,sender,req,digest,ok,code,signup)
 local reply={eventID=e.id,epoch=e.epoch,operationID=req.operationID,playerKey=req.playerKey,digest=digest,revision=signup and signup.revision,code=code,accepted=signup and signup.offers and self:PublicSignup(signup) or nil}
 if self:NameKey(sender)==self:NameKey(self.name) then self:ApplyOwnReply(e,reply,ok,self.name)
 else self:Send(ok and "OWN_ACK" or "OWN_REJECT",reply,"WHISPER",sender) end
 return self:Result(ok,code,reply)
end
function R:ApplyOwnReply(e,reply,ok,sender)
 if not self:SignupCoordinator(e,sender) or reply.epoch~=e.epoch then return false end
 local item=self.outbox[reply.operationID];if not item or item.digest~=reply.digest or item.request.playerKey~=reply.playerKey then return false end
 item.state=ok and "ack" or reply.code=="CONFLICT" and "conflict" or reply.code=="IDENTITY" and "identityPending" or reply.code=="LATE" and "approvalPending" or "rejected";item.error=reply.code;item.accepted=reply.accepted;item.revision=reply.revision
 if ok and reply.accepted and self:ValidateSignup(e,reply.accepted,nil,true) then self.data.signups[e.id]=self.data.signups[e.id] or {};local old=self.data.signups[e.id][reply.playerKey];if not old or old.revision<=reply.accepted.revision then self.data.signups[e.id][reply.playerKey]=self:PublicSignup(reply.accepted) end end
 if item.state~="pending" then self.jobs["retry:"..reply.operationID]=nil end;self:Changed();return true
end
function R:AcceptOwn(sender,req,digest,approved)
 local e=type(req)=="table" and self.data.events[req.eventID];if not e or not self:SignupCoordinator(e) or not self:Member(sender) or req.scope~=self.scope then return self:Result(false,"PERMISSION") end
 if req.epoch~=e.epoch then return self:OwnReply(e,sender,req,digest,false,"CONFLICT",self.data.signups[e.id] and self.data.signups[e.id][req.playerKey]) end
 local authority=self.db.authority[e.id];if authority and authority.nativeChanged and req.response~="no" then return self:OwnReply(e,sender,req,digest,false,"NATIVE_EVENT_CHANGED") end
 local body=self:Encode(req,16384);if not body or self:SHA256(body)~=digest or type(req.operationID)~="string" or #req.operationID>96 then return self:Result(false,"SIGNUP_INVALID") end
 local opKey=self:NameKey(sender)..":"..req.operationID;local done=self.data.operations[opKey]
 if done then
  if done.digest~=digest then return self:OwnReply(e,sender,req,digest,false,"OPERATION_REUSE") end
  local accepted=self.data.signups[e.id] and self.data.signups[e.id][req.playerKey]
  return self:OwnReply(e,sender,req,digest,true,nil,accepted or {revision=done.revision})
 end
 local private=self:PrivateState(e);local existing=private.pending and private.pending[opKey]
 if existing and existing.digest~=digest then return self:OwnReply(e,sender,req,digest,false,"OPERATION_REUSE") end
 if existing and not approved then return self:OwnReply(e,sender,req,digest,false,existing.reason) end
 local pendingCount=0;for _ in pairs(private and private.pending or {}) do pendingCount=pendingCount+1 end
 if not existing and pendingCount>=200 then return self:OwnReply(e,sender,req,digest,false,"REQUEST_LIMIT") end
 if e.state=="cancelled" then return self:OwnReply(e,sender,req,digest,false,"CANCELLED") end
 if e.state=="archived" then return self:OwnReply(e,sender,req,digest,false,"ARCHIVED") end
 local identity=self:IdentityFor(sender);local ok,why=self:ValidateSignup(e,req,identity)
 if not ok then
  if why=="IDENTITY" then private.pending=private.pending or {};private.pending[opKey]={sender=sender,request=self:Copy(req),digest=digest,reason="IDENTITY"} end
  return self:OwnReply(e,sender,req,digest,false,why)
 end
 if e.requireReconfirmRevision and (req.eventRevision or 0)<e.requireReconfirmRevision then return self:OwnReply(e,sender,req,digest,false,"CONFLICT") end
 if not identity or identity.playerKey~=req.playerKey then
  local pending=self.db.organizerPrivate[e.id] or {pending={}};pending.pending=pending.pending or {};pending.pending[opKey]={sender=sender,request=self:Copy(req),digest=digest,reason="IDENTITY"};self.db.organizerPrivate[e.id]=pending
  return self:OwnReply(e,sender,req,digest,false,"IDENTITY")
 end
 local signups=self.data.signups[e.id] or {};local old=signups[identity.playerKey];local revision=old and old.revision or 0
 if req.baseRevision~=revision and not approved then return self:OwnReply(e,sender,req,digest,false,"CONFLICT",old) end
 if not e.waitlist and (req.response=="yes" or req.response=="late") and (not old or old.response~="yes" and old.response~="late") then
  local active=0;for _,s in pairs(signups) do if s.response=="yes" or s.response=="late" then active=active+1 end end
  if active>=e.capacity then return self:OwnReply(e,sender,req,digest,false,"WAITLIST_DISABLED") end
 end
 -- A withdrawal or late-arrival update never waits behind a new offer.
 local function offerIntent(o)return self:Digest(self:Pick(o,{"id","characterKey","characterName","class","build","spec","role"}))end
 local oldOffers={};for _,o in ipairs(old and old.offers or {}) do oldOffers[o.id]=offerIntent(o) end
 local newOffer=false;for _,o in ipairs(req.offers) do if oldOffers[o.id]~=offerIntent(o) then newOffer=true end end
 if not approved and newOffer and (e.signupState~="open" or (self:ServerNow() or 0)>self:Civil(e.deadline)) then
  local p=self.db.organizerPrivate[e.id] or {};p.pending=p.pending or {};p.pending[opKey]={sender=sender,request=self:Copy(req),digest=digest,reason="LATE"};self.db.organizerPrivate[e.id]=p
  -- Apply deletions immediately without accepting the additions.
  if old then local withdrawing=self:PublicSignup(old);local retained={};for _,o in ipairs(req.offers) do if oldOffers[o.id] then retained[o.id]=true end end
   for i=#withdrawing.offers,1,-1 do if not retained[withdrawing.offers[i].id] then table.remove(withdrawing.offers,i) end end
   if #withdrawing.offers~=#old.offers or req.response=="no" or req.response=="late" then withdrawing.response=req.response;withdrawing.arrival=req.arrival;if #withdrawing.offers==0 and (withdrawing.response=="yes" or withdrawing.response=="late") then withdrawing.response="no";withdrawing.arrival=nil end;withdrawing.revision=self:Revision(revision);signups[identity.playerKey]=withdrawing;self.data.signups[e.id]=signups;self:Send("SIGNUP_COMMIT",self:PublicSignup(withdrawing),"GUILD") end
  end;return self:OwnReply(e,sender,req,digest,false,"LATE")
 end
 local count=0;for _ in pairs(signups) do count=count+1 end;if not old and count>=200 then return self:OwnReply(e,sender,req,digest,false,"SIGNUP_LIMIT") end
 local accepted=self:PublicSignup(req);accepted.revision=self:Revision(revision);accepted.epoch=e.epoch;accepted.origin=sender;accepted.mainName=identity.mainName;accepted.identityRevision=identity.revision;accepted.characters={[self:NameKey(sender)]=true};for _,offer in ipairs(accepted.offers) do accepted.characters[offer.characterKey]=true end
 accepted.eventRevision=req.eventRevision or e.revision;accepted.guest=nil
 if not self:ValidateSignup(e,accepted,identity) then return self:OwnReply(e,sender,req,digest,false,"SIGNUP_INVALID") end
 accepted.nativeResponses=old and self:Copy(old.nativeResponses);accepted.nativeRevision=old and old.nativeRevision;accepted.nativeConflict=old and old.nativeConflict
 signups[identity.playerKey]=accepted;self.data.signups[e.id]=signups;self.data.operations[opKey]={digest=digest,revision=accepted.revision,at=self:ServerNow()}
 self:Send("SIGNUP_COMMIT",self:PublicSignup(accepted),"GUILD");self:Changed();return self:OwnReply(e,sender,req,digest,true,nil,accepted)
end
function R:RecordNativeResponse(e,sender,report)
 if not self:Coordinator(e) or report.epoch~=e.epoch or type(report.reportRevision)~="number" or not self:Revision(report.reportRevision) then return false end
 local identity=self:IdentityFor(sender);if not identity or identity.playerKey~=report.playerKey then return false end
 local status=report.status;local state=self:NativeResponseState(status)
 if not state then return false end
 local old=self.data.signups[e.id] and self.data.signups[e.id][identity.playerKey];if not old then return false end
 local nextSignup=self:PublicSignup(old);nextSignup.nativeResponses=nextSignup.nativeResponses or {};local key=self:NameKey(sender);local previous=nextSignup.nativeResponses[key]
 if previous and previous.revision>=report.reportRevision then return false end
 nextSignup.nativeResponses[key]={revision=report.reportRevision,state=state};nextSignup.nativeRevision=self:Revision(nextSignup.nativeRevision or 0)
 local seen;nextSignup.nativeConflict=false;for _,value in pairs(nextSignup.nativeResponses) do if seen and seen~=value.state then nextSignup.nativeConflict=true end;seen=value.state end
 self.data.signups[e.id][identity.playerKey]=nextSignup;self:Send("SIGNUP_COMMIT",self:PublicSignup(nextSignup),"GUILD");self:Changed();return true
end
function R:ApprovePending(e,key)
 if not self:Coordinator(e) then return self:Result(false,"PERMISSION") end
 local p=self.db.organizerPrivate[e.id];local pending=p and p.pending and p.pending[key];if not pending then return self:Result(false,"REQUEST_MISSING") end
 local digest=self:Digest(pending.request);local result=self:AcceptOwn(pending.sender,pending.request,digest,true);if result.ok then p.pending[key]=nil end;return result
end
function R:AddGuest(e,name,class,spec,role)
 if not self:Coordinator(e) then return self:Result(false,"PERMISSION") end
 if not self:ValidText(name,64) or not name:match("^[^%s:%[%]|]+$") or not self:RoleAllowed(class,spec,role) then return self:Result(false,"GUEST_INVALID") end
 local key="guest:"..self:NameKey(name);local list=self.data.signups[e.id] or {};if list[key] then return self:Result(false,"CONFLICT") end
 local count=0;for _ in pairs(list) do count=count+1 end;if count>=200 then return self:Result(false,"SIGNUP_LIMIT") end
 local s={eventID=e.id,playerKey=key,mainName=name,revision=1,epoch=e.epoch,origin=self.name,operationID=self:NextID("g"),response="maybe",note=self:T("Guest recorded by organizer; no self response.","Szervező által rögzített vendég; nem saját válasz."),offers={{id=key..":1",characterKey=self:NameKey(name),characterName=name,class=class,build=1,spec=spec,role=role}},guest=true,characters={}}
 list[key]=s;self.data.signups[e.id]=list;self:Send("SIGNUP_COMMIT",s,"GUILD");self:Changed();return self:Result(true,nil,s)
end
function R:SignupRows(e,query)
 local rows={};query=tostring(query or ""):lower();local responseOrder={yes=1,late=2,maybe=3,no=4};local counts={players=0,characters=0,offers=0}
 for _,s in pairs(self.data.signups[e.id] or {}) do
  local match=query=="" or (s.mainName or s.playerKey):lower():find(query,1,true);local chars={}
  for _,o in ipairs(s.offers) do chars[o.characterKey]=true;if not match and (o.characterName.." "..o.spec):lower():find(query,1,true) then match=true end end
  if match then rows[#rows+1]=s;counts.players=counts.players+1;counts.offers=counts.offers+#s.offers;for _ in pairs(chars) do counts.characters=counts.characters+1 end end
 end
 table.sort(rows,function(a,b)if responseOrder[a.response]~=responseOrder[b.response] then return responseOrder[a.response]<responseOrder[b.response] end;return a.playerKey<b.playerKey end);return rows,counts
end
function R:CandidateSnapshot(id)
 local e=self.data and self.data.events[id];if not e or self:IsEventDeleted(id) or e.state=="cancelled" or e.state=="archived" or not self:CanOrganize(e) then return self:Result(false,"PERMISSION") end
 local list,vector={},{};for _,s in ipairs(self:SignupRows(e)) do if s.response~="no" then
  local candidate=self:PublicSignup(s);candidate.offers={};for _,offer in ipairs(s.offers) do local member=self:Member(offer.characterName);if s.guest or member and (member.level or 0)>=(e.minimumLevel or 0) then candidate.offers[#candidate.offers+1]=self:Pick(offer,self.offerFields) end end
  if #candidate.offers>0 then list[#list+1]=candidate;vector[s.playerKey]={own=s.revision,identity=s.identityRevision or 0} end
 end end
 return self:Result(true,nil,{eventID=id,scope=self.scope,epoch=e.epoch,eventRevision=e.revision,capacity=e.capacity,instance=e.instance,candidates=list,revisions=vector})
end
MortoizesRaidHelperAPI.GetCandidateSnapshot=function(id)return R:CandidateSnapshot(id)end
MortoizesRaidHelperAPI.ListEventSources=function()local list={};for _,e in ipairs(R:EventList()) do if R:CanOrganize(e) then list[#list+1]=R:PublicEvent(e) end end;return R:Result(true,nil,list)end
