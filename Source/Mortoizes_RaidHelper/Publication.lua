local R=MortoizesRaidHelper
R.publicSlotFields={"playerKey","mainName","offerID","characterKey","characterName","class","build","spec","role","group","position","assist","mainTank","leader","lootMaster"}
function R:PublicProjection(e,export)
 local p={eventID=e.id,scope=self.scope,epoch=e.epoch,publicRevision=self:Revision(e.publishedRevision or 0),sourcePlanID=export.planID,sourcePlanRevision=export.planRevision,publishedBy=self.name,publishedAt=self:ServerNow(),capacity=e.capacity,referenceID=export.referenceID,referenceVersion=export.referenceVersion,slots={}}
 for _,s in ipairs(export.slots or {}) do p.slots[#p.slots+1]=self:Pick(s,self.publicSlotFields) end
 return p
end
function R:ValidatePublic(e,p,checkOffers)
 if type(p)~="table" or p.eventID~=e.id or p.scope~=self.scope or type(p.epoch)~="number" or p.epoch>e.epoch or checkOffers and p.epoch~=e.epoch or not ({[10]=true,[20]=true,[25]=true,[40]=true})[p.capacity] or checkOffers and p.capacity~=e.capacity or not self:Dense(p.slots,p.capacity) or not self:Revision(p.publicRevision) then return false,"PUBLIC_INVALID" end
 local mains,chars,offers,places,groups={}, {}, {}, {}, {};local unique={leader=0,lootMaster=0,mainTank=0}
 for _,s in ipairs(p.slots) do
  if type(s.playerKey)~="string" or mains[s.playerKey] or type(s.characterKey)~="string" or chars[s.characterKey] or type(s.offerID)~="string" or offers[s.offerID] or not self:RoleAllowed(s.class,s.spec,s.role) or type(s.group)~="number" or s.group%1~=0 or s.group<1 or s.group>math.ceil(p.capacity/5) or type(s.position)~="number" or s.position%1~=0 or s.position<1 or s.position>p.capacity or places[s.position] or math.ceil(s.position/5)~=s.group then return false,"PUBLIC_SLOT" end
  if s.mainTank and s.role~="TANK" then return false,"MAIN_TANK_ROLE" end
  for _,k in ipairs({"assist","mainTank","leader","lootMaster"}) do if s[k]~=nil and type(s[k])~="boolean" then return false,"PUBLIC_FLAGS" end;if unique[k] and s[k] then unique[k]=unique[k]+1;if unique[k]>1 then return false,"PUBLIC_FLAGS" end end end
  groups[s.group]=(groups[s.group] or 0)+1;if groups[s.group]>5 then return false,"PUBLIC_GROUP" end
  mains[s.playerKey]=true;chars[s.characterKey]=true;offers[s.offerID]=true;places[s.position]=true
  if checkOffers then local signup=self.data.signups[e.id] and self.data.signups[e.id][s.playerKey];local found=false
   if signup and signup.response~="no" then for _,o in ipairs(signup.offers) do if o.id==s.offerID and o.characterKey==s.characterKey and o.build==s.build and o.spec==s.spec and o.role==s.role then local member=self:Member(o.characterName);found=signup.guest or member and (member.level or 0)>=(e.minimumLevel or 0) or false end end end
   if not found then return false,"OFFER_WITHDRAWN" end
  end
 end
 if not self:Encode(p,32768) then return false,"PUBLIC_SIZE" end;return true
end
function R:PublicationPreview(e,planID,revision)
 local export=self:ExportPlan(e,planID,revision);if not export.ok then return export end
 local p=self:PublicProjection(e,export.data);local ok,why=self:ValidatePublic(e,p,true);if not ok then return self:Result(false,why) end
 local old=self.data.public[e.id];local changes={};local previous={};for _,s in ipairs(old and old.slots or {}) do previous[s.playerKey]=s end
 for _,s in ipairs(p.slots) do local before=previous[s.playerKey];if not before then changes[#changes+1]="+ "..s.characterName elseif self:Digest(before)~=self:Digest(s) then changes[#changes+1]=before.characterName.." -> "..s.characterName end;previous[s.playerKey]=nil end
 for _,s in pairs(previous) do changes[#changes+1]="- "..s.characterName end
 local warnings={};if #p.slots<p.capacity then warnings[#warnings+1]=self:T("Unfilled places: ","Üres helyek: ")..(p.capacity-#p.slots) end
 return self:Result(true,nil,{snapshot=p,digest=self:Digest(p),changes=changes,warnings=warnings,eventRevision=e.revision,source=export.data})
end
function R:Publish(e,preview,callback)
 e=self.data.events[e.id] or e
 local staged=self.db.organizerPrivate[e.id] and self.db.organizerPrivate[e.id].publicationProposal
 local delegated=preview.proposalSender and staged and preview.proposalSender==staged.sender and self:CanPublish(e,staged.sender) and preview.digest==staged.preview.digest and self:Digest(preview.source)==self:Digest(staged.preview.source)
 if not delegated and not self:CanPublish(e) then return self:Result(false,"PERMISSION") end
 if self.db.journal[e.id] then return self:Result(false,"PUBLICATION_PENDING") end
 if e.state=="archived" then return self:Result(false,"ARCHIVED") end
 if e.state=="cancelled" or preview.eventRevision~=e.revision or preview.snapshot.publicRevision~=(e.publishedRevision or 0)+1 or preview.digest~=self:Digest(preview.snapshot) then return self:Result(false,"CONFLICT") end
 local ok,why=self:ValidatePublic(e,preview.snapshot,true);if not ok then return self:Result(false,why) end
 if not delegated then local export=self:ExportPlan(e,preview.source.planID,preview.source.planRevision);if not export.ok or self:Digest(export.data)~=self:Digest(preview.source) then return self:Result(false,"SOURCE_CHANGED") end end
 if not self:Coordinator(e) then
  if delegated then return self:Result(false,"COORDINATOR") end
  local payload={eventID=e.id,epoch=e.epoch,preview=self:Pick(preview,{"snapshot","digest","changes","warnings","eventRevision","source"})}
  local sent,why=self:Send("PUBLISH_PROPOSAL",payload,"WHISPER",e.coordinator);return self:Result(sent,sent and "QUEUED" or why,{waitingForCoordinator=sent})
 end
 local snapshot=self:Copy(preview.snapshot);local updated=self:Copy(e);updated.publishedRevision=snapshot.publicRevision;updated.publicDigest=preview.digest
 self.db.journal[e.id]={kind="publication",event=updated,snapshot=snapshot,digest=preview.digest,phase="prepared"}
 self:NativeWrite("anchor",updated,function(success,code)
  if success then self:CompletePublication(e.id) end;if callback then callback(success,code) end
 end);return self:Result(true,"QUEUED")
end
function R:StagePublication(e,sender,preview)
 if not self:Coordinator(e) or not self:CanPublish(e,sender) or type(preview)~="table" or preview.eventRevision~=e.revision or not preview.snapshot or preview.snapshot.publishedBy~=sender or preview.digest~=self:Digest(preview.snapshot) or not self:ValidatePublic(e,preview.snapshot,true) or preview.snapshot.publicRevision~=(e.publishedRevision or 0)+1 then return false end
 local source=preview.source
 if type(source)~="table" or source.eventID~=e.id or source.scope~=self.scope or source.capacity~=e.capacity or source.planID~=preview.snapshot.sourcePlanID or source.planRevision~=preview.snapshot.sourcePlanRevision then return false end
 local slots={};for _,s in ipairs(source.slots or {}) do slots[#slots+1]=self:Pick(s,self.publicSlotFields) end
 if self:Digest(slots)~=self:Digest(preview.snapshot.slots) then return false end
 local p=self.db.organizerPrivate[e.id] or {};p.publicationProposal={sender=sender,preview=self:Pick(preview,{"snapshot","digest","changes","warnings","eventRevision","source"})};self.db.organizerPrivate[e.id]=p;self:Changed();return true
end
function R:CompletePublication(id)
 local j=self.db.journal[id];if not j or j.kind~="publication" then return false end
 local a=self.db.authority[id];if not a or a.publicDigest~=j.digest or a.publishedRevision~=j.snapshot.publicRevision then return false end
 self.data.events[id]=self:PublicEvent(j.event);self.data.public[id]=self:Copy(j.snapshot);self.db.journal[id]=nil
 local private=self.db.organizerPrivate[id];if private then private.publicationProposal=nil end;self.data.events[id].compNeedsReview=nil
 self:Send(j.snapshot.revoked and "PUBLIC_REVOKE" or "PUBLIC_PAGE",self:Copy(j.snapshot),"GUILD");self:Send("PUBLIC_HEADER",{eventID=id,epoch=j.event.epoch,publicRevision=j.snapshot.publicRevision,digest=j.digest},"GUILD");self:Changed();return true
end
function R:RecoverPublication(id,callback)
 local j=self.db.journal[id];if not j or j.kind~="publication" then return self:Result(false,"JOURNAL_MISSING") end
 self:NativeVerify(j.event,function(ok,why)
  if ok and (not j.expectedProjection or R:Digest(j.expectedProjection)==R.db.authority[id].projection) and R:CompletePublication(id) then if callback then callback(true,"COMPLETE") end;return end
  local a=R.db.authority[id];local e=R.data.events[id]
  if ok and a and e and a.epoch==e.epoch and a.coordinator==e.coordinator and a.publishedRevision==(e.publishedRevision or 0) and a.publicDigest==e.publicDigest then j.uncertain=nil;j.phase="verifiedNotApplied";if callback then callback(true,"RETRY_AVAILABLE") end
  elseif callback then callback(false,why or "MARKER_CONFLICT") end
 end);return self:Result(true,"QUEUED")
end
function R:RetryPublication(id)
 local j=self.db.journal[id];local e=self.data.events[id]
 if not j or j.kind~="publication" or j.phase~="verifiedNotApplied" or not e or not self:Coordinator(e) then return self:Result(false,"PUBLICATION_PENDING") end
 local publisher=j.snapshot.publishedBy
 if not self:CanPublish(e,publisher) or e.revision~=j.event.revision or e.epoch~=j.event.epoch or j.snapshot.publicRevision~=(e.publishedRevision or 0)+1 or not self:ValidatePublic(e,j.snapshot,not j.snapshot.revoked) then return self:Result(false,"CONFLICT") end
 self:NativeWrite("anchor",j.event,function(ok,why)if ok then R:CompletePublication(id) else R:Notice(R:ErrorText(why)) end end);return self:Result(true,"QUEUED")
end
function R:RevokePublic(e)
 e=self.data.events[e.id] or e
 if not self:CanPublish(e) or self.db.journal[e.id] then return self:Result(false,"PERMISSION") end
 local snapshot={eventID=e.id,scope=self.scope,epoch=e.epoch,publicRevision=self:Revision(e.publishedRevision or 0),publishedBy=self.name,publishedAt=self:ServerNow(),capacity=e.capacity,slots={},revoked=true}
 if not self:Coordinator(e) then
  snapshot.sourcePlanID="__revoke";snapshot.sourcePlanRevision=0
  local preview={snapshot=snapshot,digest=self:Digest(snapshot),eventRevision=e.revision,changes={self:T("Revoke publication","Kihirdetés visszavonása")},warnings={},source={eventID=e.id,scope=self.scope,planID="__revoke",planRevision=0,capacity=e.capacity,slots={}}}
  local ok,why=self:Send("PUBLISH_PROPOSAL",{eventID=e.id,epoch=e.epoch,preview=preview},"WHISPER",e.coordinator);return self:Result(ok,ok and "QUEUED" or why)
 end
 local updated=self:Copy(e);updated.publishedRevision=snapshot.publicRevision;updated.publicDigest=self:Digest(snapshot)
 self.db.journal[e.id]={kind="publication",snapshot=snapshot,event=updated,digest=updated.publicDigest,phase="prepared"}
 self:NativeWrite("anchor",updated,function(ok)if ok then R:CompletePublication(e.id) end end);return self:Result(true,"QUEUED")
end
function R:ReceivePublic(p,sender)
 local e=self.data.events[p.eventID];if not e or not self:Member(sender) or not self:ValidatePublic(e,p) then return false end
 local old=self.data.public[e.id];if old and old.publicRevision>=p.publicRevision then return false end
 local projection=self:Pick(p,{"eventID","scope","epoch","publicRevision","sourcePlanID","sourcePlanRevision","publishedBy","publishedAt","capacity","referenceID","referenceVersion","revoked"});projection.slots={}
 for _,s in ipairs(p.slots) do projection.slots[#projection.slots+1]=self:Pick(s,self.publicSlotFields) end
 if self:Digest(projection)~=self:Digest(p) then return false end -- extra fields are forbidden, including private metadata.
 self:NativeVerify(e,function(ok)
  local a=R.db.authority[e.id];local currentEvent=R.data.events[e.id];local binding=R.db.nativeBindings[e.id]
  local accepted=R.data.public[e.id];if accepted and accepted.publicRevision>=p.publicRevision then return end
  if not ok or not a or not currentEvent or currentEvent.epoch~=e.epoch or currentEvent.coordinator~=e.coordinator or currentEvent.nativeRecord~=e.nativeRecord or a.epoch~=e.epoch or (a.bindingEpoch or 1)~=(e.bindingEpoch or 1) or p.epoch>a.epoch then return end
  local digest=R:Digest(projection)
  if binding and binding.version==3 then
   -- Plain Calendar records carry no MRH public digest. Only their currently
   -- authorized coordinator can publish a new immutable comp over MRH sync.
   if R:NameKey(sender)~=R:NameKey(currentEvent.coordinator) or not R:CanOrganize(currentEvent,sender) then return end
   currentEvent.nativeRecord=binding.key
   a.publicDigest=digest;a.publishedRevision=p.publicRevision
  elseif a.publicDigest~=digest or a.publishedRevision~=p.publicRevision then return end
  local current=R.data.public[e.id];if not current or current.publicRevision<p.publicRevision then R.data.public[e.id]=R:Copy(projection);currentEvent.publishedRevision=p.publicRevision;currentEvent.publicDigest=digest;R:Changed();R:ScheduleReminders() end
 end);return true
end
