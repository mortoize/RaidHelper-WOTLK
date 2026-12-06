local R=MortoizesRaidHelper
function R:PrivateState(e)
 local p=self.db.organizerPrivate[e.id] or {revision=0,pending={}}
 if p.epoch and p.epoch~=e.epoch then
  p.previous={epoch=p.epoch,revision=p.revision,draft=p.draft,pending=p.pending,publicationProposal=p.publicationProposal}
  p.revision=0;p.draft=nil;p.received=nil;p.proposal=nil;p.publicationProposal=nil;p.pending={}
 end
 p.epoch=e.epoch;self.db.organizerPrivate[e.id]=p;return p
end
function R:MRCBridge()
 local api=MortoizesRaidCooldownsCalendarAPI
 if type(api)~="table" or api.schemaVersion~=1 or not api.GetCapabilities then return nil end
 for _,name in ipairs({"GetCapabilities","RegisterCandidateProvider","OpenEventPremade","ListSavedPlans","PreviewCandidateUpdate","ApplyCandidateUpdate","ExportSavedPlan","PreviewPrivateDraftImport","ApplyPrivateDraftImport","OpenInvitePreparation"}) do if type(api[name])~="function" then return nil end end
 local c=api.GetCapabilities();if not c or not c.ok or not c.data.publicationExport then return nil end
 if self.mrcAttached~=api then api.RegisterCandidateProvider("MRH",MortoizesRaidHelperAPI);self.mrcAttached=api end;return api
end
function R:OpenPremade(e)
 e=self.data.events[e.id] or e
 if self:IsEventDeleted(e.id) or e.state=="cancelled" or e.state=="archived" then return self:Result(false,"EVENT_DELETED") end
 if not self:CanOrganize(e) then return self:Result(false,"PERMISSION") end
 local api=self:MRCBridge();if not api then return self:Result(false,"BRIDGE") end
 return api.OpenEventPremade({eventID=e.id,scope=self.scope,provider="MRH",capacity=e.capacity,instance=e.instance,title=e.title})
end
function R:SavedPlans(e)
 local api=self:MRCBridge();if not api or not self:CanOrganize(e) then return self:Result(false,"BRIDGE") end;return api.ListSavedPlans(e.id)
end
function R:ExportPlan(e,id,revision)
 local api=self:MRCBridge();if not api or not self:CanOrganize(e) then return self:Result(false,"BRIDGE") end;return api.ExportSavedPlan(e.id,id,revision)
end
function R:ShareDraft(e,planID,revision,target)
 e=self.data.events[e.id] or e
 local plan=self:ExportPlan(e,planID,revision);if not plan.ok then return plan end
 if not self:CanOrganize(e,target) then return self:Result(false,"PERMISSION") end
 local p=self:PrivateState(e);local draft={eventID=e.id,epoch=e.epoch,baseRevision=p.revision or 0,draft=plan.data};p.lastSent={planID=planID,revision=revision,baseRevision=p.revision or 0}
 if self:Coordinator(e) then
  p.revision=self:Revision(p.revision or 0);p.draft=self:Copy(plan.data)
  local sent,why=self:Send("DRAFT_COMMIT",{eventID=e.id,epoch=e.epoch,revision=p.revision,draft=self:Copy(p.draft)},"WHISPER",target);return self:Result(sent,sent and "QUEUED" or why)
 end
 if self:NameKey(target)~=self:NameKey(e.coordinator) then return self:Result(false,"COORDINATOR") end
 local sent,why=self:Send("DRAFT_PROPOSAL",draft,"WHISPER",target);return self:Result(sent,sent and "QUEUED" or why)
end
function R:AcceptPrivateDraft(e)
 if not self:Coordinator(e) then return self:Result(false,"PERMISSION") end
 local p=self:PrivateState(e);if not p.proposal then return self:Result(false,"REQUEST_MISSING") end
 p.revision=self:Revision(p.revision or 0);p.draft=self:Copy(p.proposal.draft);p.proposal=nil
 for name in pairs(self.roster) do if self:CanOrganize(e,name) and name~=self:NameKey(self.name) then self:Send("DRAFT_COMMIT",{eventID=e.id,epoch=e.epoch,revision=p.revision,draft=p.draft},"WHISPER",name) end end
 return self:Result(true,nil,{revision=p.revision})
end
