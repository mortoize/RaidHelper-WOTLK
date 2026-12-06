local R=MortoizesRaidHelper
function R:CompGrid(parent,p,width,height,subtitle,options)
 options=options or {};local view,available=self:ViewScroll(parent,"compView",width,height);local content=view.content
 parent.compScroll=view.scroll;parent.compContent=content;parent.compCards=parent.compCards or {}
 local capacity=({[10]=true,[20]=true,[25]=true,[40]=true})[p.capacity] and p.capacity or 25
 local slots,counts,classes={},{TANK=0,HEAL=0,DPS=0,filled=0},{}
 for _,slot in ipairs(p.slots or {}) do if slot.position and slot.position>=1 and slot.position<=capacity and not slots[slot.position] then slots[slot.position]=slot;counts.filled=counts.filled+1;counts[slot.role]=(counts[slot.role] or 0)+1;if slot.class then classes[slot.class]=(classes[slot.class] or 0)+1 end end end
 local summary=self:ViewSection(view,"summary",self:T("Raid composition","Raid összetétele"),0,0,available,98)
 if not summary.caption then summary.caption=self:Label(summary,"",12,29,available-24,11,self.blue);summary.values={};summary.labels={};for i=1,5 do summary.values[i]=self:Label(summary,"",0,53,100,16);summary.labels[i]=self:Label(summary,"",0,77,100,10) end end
 parent.compHeader=summary.caption;summary.caption:SetText(subtitle or "");summary.caption:SetWidth(available-24);summary.caption:SetHeight(20)
 local values={counts.filled.." / "..capacity,counts.TANK,counts.HEAL,counts.DPS,capacity-counts.filled};local labels={self:T("Players","Játékos"),"TANK","HEAL","DPS",self:T("Open places","Szabad hely")};local colors={self.blue,self.gold,self.blue,{.9,.92,.94,1},{.61,.66,.70,1}}
 for i=1,5 do local cell=(available-24)/5;local value,label=summary.values[i],summary.labels[i];value:ClearAllPoints();value:SetPoint("TOPLEFT",12+(i-1)*cell,-53);value:SetWidth(cell-8);value:SetHeight(22);value:SetText(tostring(values[i]));value:SetTextColor(unpack(colors[i]));label:ClearAllPoints();label:SetPoint("TOPLEFT",12+(i-1)*cell,-77);label:SetWidth(cell-8);label:SetHeight(16);label:SetText(labels[i]);label:SetTextColor(unpack(colors[i])) end
 if options.previewAction then if not summary.preview then summary.preview=self:Button(summary,"",0,4,126,function()end) end;summary.preview:SetText(self:T("Test view","Tesztnézet"));summary.preview:ClearAllPoints();summary.preview:SetPoint("TOPRIGHT",summary,"TOPRIGHT",-8,-4);summary.preview:SetScript("OnClick",options.previewAction);summary.preview:SetFrameLevel(summary:GetFrameLevel()+3);summary.preview:Show() elseif summary.preview then summary.preview:Hide() end
 for _,card in ipairs(parent.compCards) do card:Hide() end
 local line,rowHeight=self:ViewMetrics();local columns=math.min(3,math.max(1,math.floor((available+12)/(math.max(210,line*9)+12))))
 local cardWidth=(available-(columns-1)*12)/columns;local cardHeight=36+5*rowHeight+8
 local own=options.ownKey;local identity=not options.demo and self.IdentityFor and self:IdentityFor(self.name)
 own=own or identity and identity.playerKey;local ownCharacter=self.NameKey and self:NameKey(self.name)
 for group=1,math.ceil(capacity/5) do
  local card=parent.compCards[group]
  if not card then card=self:Section(content,"",0,0,cardWidth,cardHeight);card.heading=card.titleLabel;card.count=self:Label(card,"",0,7,40,11,self.blue);card.count:SetJustifyH("RIGHT");card.rows={};card.lines={}
   for place=1,5 do local row=CreateFrame("Frame",nil,card);row:EnableMouse(false);row.bg=row:CreateTexture(nil,"BACKGROUND");row.bg:SetAllPoints(row);row.mark=row:CreateTexture(nil,"ARTWORK");row.mark:SetPoint("TOPLEFT",4,-5);row.mark:SetWidth(2);row.name=self:Label(row,"",12,3,100);row.role=self:Label(row,"",0,4,52,10);row.role:SetJustifyH("RIGHT");row.spec=self:Label(row,"",12,22,100,11);row.flags=self:Label(row,"",0,22,70,10,self.blue);row.flags:SetJustifyH("RIGHT");card.rows[place]=row;card.lines[place]=row.name end
   parent.compCards[group]=card
  end
  card:ClearAllPoints();card:SetPoint("TOPLEFT",((group-1)%columns)*(cardWidth+12),-108-math.floor((group-1)/columns)*(cardHeight+12));card:SetSize(cardWidth,cardHeight);card.heading:SetText(self:T("Group ","Csoport ")..group);card.heading:SetWidth(cardWidth-64);card.heading:SetHeight(20);self:Font(card.heading,12,self.gold);card.count:ClearAllPoints();card.count:SetPoint("TOPRIGHT",card,"TOPRIGHT",-10,-7);card:Show()
  local filled=0
  for i,row in ipairs(card.rows) do local slot=slots[(group-1)*5+i];local mine=slot and (own and slot.playerKey==own or ownCharacter and slot.characterKey==ownCharacter)
   row:ClearAllPoints();row:SetPoint("TOPLEFT",card,"TOPLEFT",0,-34-(i-1)*rowHeight);row:SetSize(cardWidth,rowHeight);row.bg:SetTexture(mine and self.blue[1] or 1,mine and self.blue[2] or 1,mine and self.blue[3] or 1,mine and .12 or i%2==1 and .025 or 0)
   row.name:SetWidth(cardWidth-78);row.name:SetHeight(line);row.role:ClearAllPoints();row.role:SetPoint("TOPRIGHT",row,"TOPRIGHT",-12,-4);row.role:SetWidth(48);row.role:SetHeight(16)
   row.spec:ClearAllPoints();row.spec:SetPoint("TOPLEFT",12,-line-5);row.spec:SetWidth(cardWidth-94);row.spec:SetHeight(16);row.flags:ClearAllPoints();row.flags:SetPoint("TOPRIGHT",row,"TOPRIGHT",-12,-line-5);row.flags:SetWidth(76);row.flags:SetHeight(16);row.mark:SetHeight(rowHeight-10)
   if slot then filled=filled+1;local color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[slot.class];row.mark:SetTexture(color and color.r or self.blue[1],color and color.g or self.blue[2],color and color.b or self.blue[3],.8);row.mark:Show();row.name:SetText(self:ColorName(slot.characterName,slot.class));row.name:SetTextColor(.9,.92,.94,1);row.spec:SetText(slot.spec);row.spec:SetTextColor(.61,.66,.70,1);row.role:SetText(slot.role);row.role:SetTextColor(unpack(slot.role=="TANK" and self.gold or slot.role=="HEAL" and self.blue or {.85,.87,.89,1}));local flags={};if mine then flags[#flags+1]=self:T("You","Te") end;for _,flag in ipairs({{"leader","RL"},{"mainTank","MT"},{"lootMaster","ML"},{"assist","A"}}) do if slot[flag[1]] then flags[#flags+1]=flag[2] end end;row.flags:SetText(table.concat(flags," / "))
   else row.mark:Hide();row.name:SetText(self:T("Open place","Szabad hely"));row.name:SetTextColor(.42,.47,.51,1);row.role:SetText("");row.spec:SetText("");row.flags:SetText("") end
  end
  card.count:SetText(filled.." / 5")
 end
 local groups=math.ceil(capacity/5);local classCard=self:ViewSection(view,"classes",self:T("Classes","Class összesítés"),(groups%columns)*(cardWidth+12),108+math.floor(groups/columns)*(cardHeight+12),cardWidth,cardHeight)
 if not classCard.names then classCard.names={};classCard.counts={};for i=1,10 do classCard.names[i]=self:Label(classCard,"",0,0,100,11);classCard.counts[i]=self:Label(classCard,"",0,0,24,11,self.blue);classCard.counts[i]:SetJustifyH("RIGHT") end end
 for i,item in ipairs({{"DEATHKNIGHT","Death Knight"},{"DRUID","Druid"},{"HUNTER","Hunter"},{"MAGE","Mage"},{"PALADIN","Paladin"},{"PRIEST","Priest"},{"ROGUE","Rogue"},{"SHAMAN","Shaman"},{"WARLOCK","Warlock"},{"WARRIOR","Warrior"}}) do
  local x=12+math.floor((i-1)/5)*(cardWidth-24)/2;local y=42+((i-1)%5)*rowHeight;local name,count=classCard.names[i],classCard.counts[i]
  name:ClearAllPoints();name:SetPoint("TOPLEFT",x,-y);name:SetWidth((cardWidth-24)/2-28);name:SetHeight(22);name:SetText(self:ColorName(item[2],item[1]));count:ClearAllPoints();count:SetPoint("TOPLEFT",x+(cardWidth-24)/2-28,-y);count:SetWidth(20);count:SetHeight(22);count:SetText(tostring(classes[item[1]] or 0))
 end
 self:FinishView(view,108+math.ceil((groups+1)/columns)*(cardHeight+12)-12,options.demo and "preview:"..capacity or tostring(p.eventID)..":"..tostring(p.publicRevision))
end
function R:CompPreviewData(capacity)
 capacity=({[10]=true,[20]=true,[25]=true,[40]=true})[capacity] and capacity or 25
 local roster={
  {"Aegiron","PALADIN","Protection","TANK"},{"Thornward","DEATHKNIGHT","Blood","TANK"},{"Lunessa","DRUID","Restoration","HEAL"},{"Seraphis","PRIEST","Discipline","HEAL"},{"Brighthand","PALADIN","Holy","HEAL"},{"Tidecaller","SHAMAN","Restoration","HEAL"},{"Aurelia","PRIEST","Holy","HEAL"},{"Emberlyn","MAGE","Fire","DPS"},{"Stormrend","WARRIOR","Fury","DPS"},{"Duskwind","WARLOCK","Affliction","DPS"},{"Moonspire","DRUID","Balance","DPS"},{"Ironshot","HUNTER","Marksmanship","DPS"},{"Nightstep","ROGUE","Combat","DPS"},{"Sunward","PALADIN","Retribution","DPS"},{"Shadowmere","PRIEST","Shadow","DPS"},{"Frostvein","DEATHKNIGHT","Frost","DPS"},{"Sparkhand","SHAMAN","Enhancement","DPS"},{"Arcanis","MAGE","Arcane","DPS"},{"Felwhisper","WARLOCK","Demonology","DPS"},{"Wildarrow","HUNTER","Survival","DPS"},{"Duskblade","ROGUE","Assassination","DPS"},{"Skyshaper","SHAMAN","Elemental","DPS"},{"Bloodspire","WARRIOR","Arms","DPS"},{"Oakclaw","DRUID","Feral Combat","DPS"}}
 local p={eventID="__local_comp_preview",publicRevision=1,capacity=capacity,slots={}}
 local ten={1,2,3,4,8,9,10,11,12}
 for i=1,capacity-1 do local index=capacity==10 and ten[i] or (i-1)%#roster+1;local r=roster[index];local key="sample"..i;local name=r[1]..(i>#roster and tostring(math.floor((i-1)/#roster)+1) or "")
  p.slots[i]={playerKey=key,mainName=name,offerID=key..":1",characterKey=key,characterName=name,class=r[2],build=1,spec=r[3],role=r[4],group=math.ceil(i/5),position=i,leader=i==1,mainTank=i==1,assist=i==2,lootMaster=i==8}
 end;return p
end
function R:OpenCompPreview(capacity)
 local f=self.windows.CompPreview
 if not f then
  f=self:Window("CompPreview",self:T("Published comp - test view","Kihirdetett comp - tesztnézet"),1040,740)
  f.choices={};for i,size in ipairs({10,20,25,40}) do local choice=size;f.choices[i]=self:Button(f,tostring(size),12+(i-1)*64,42,56,function()R:OpenCompPreview(choice)end);f.choices[i].capacity=size end
  f.notice=self:Label(f,self:T("SAMPLE DATA - local test view","MINTAADATOK - helyi tesztnézet"),286,48,f:GetWidth()-310,12,self.blue);f.notice:SetHeight(22)
  f.body=CreateFrame("Frame",nil,f);f.body:SetPoint("TOPLEFT",12,-82);f.body:SetSize(f:GetWidth()-24,f:GetHeight()-126)
 end
 f.preview=self:CompPreviewData(capacity);for _,b in ipairs(f.choices) do self:ActiveButton(b,b.capacity==f.preview.capacity) end
 self:CompGrid(f.body,f.preview,f.body:GetWidth(),f.body:GetHeight(),self:T("Sample characters, role counts and leader assignments","Mintakarakterek, szerepkörök és vezetői jelölések"),{demo=true,ownKey="sample8"})
 f.footer:SetText(self:T("Sample data | Scroll to see every group | RL: Raid Leader / MT: Main Tank / ML: Master Looter / A: Assist","Mintaadatok | Görgetéssel minden csoport látható | RL: Raid Leader / MT: Main Tank / ML: Master Looter / A: Assist"));self:Modal(f)
end
function R:RenderPublicEmpty(parent,revoked)
 local view,width=self:ViewScroll(parent,"publicEmptyView",parent:GetWidth(),parent:GetHeight());local section=self:ViewSection(view,"section",self:T("Published composition","Kihirdetett összeállítás"),0,0,width,190)
 if not section.message then section.message=self:Label(section,"",12,34,width-24,16,self.blue);section.hint=self:Label(section,"",12,70,width-24,nil,{.61,.66,.70,1});section.preview=self:Button(section,"",12,132,200,function()R:OpenCompPreview()end) end
 section.message:SetWidth(width-24);section.message:SetHeight(28);section.message:SetText(revoked and self:T("The comp has been withdrawn","A compot visszavonták") or self:T("The comp is being prepared","Az összeállítás még készül"));section.hint:SetWidth(width-24);section.hint:SetHeight(50);section.hint:SetText(self:T("The published roster will appear here after the organizer shares it. You can already view a sample layout.","A szervező által kihirdetett összeállítás itt jelenik meg. Addig is megnézheted a megjelenés mintáját."));section.preview:SetText(self:T("Open test view","Tesztnézet megnyitása"));self:FinishView(view,190,revoked and "revoked" or "empty")
end
function R:OpenPublication(e)
 local private=self.db.organizerPrivate[e.id];local proposal=private and private.publicationProposal
 local delegated=self:Coordinator(e) and proposal and self:CanPublish(e,proposal.sender)
 if not self:CanPublish(e) and not delegated then self:Notice(self:ErrorText("PERMISSION"));return end
 local plans=self:SavedPlans(e);local sources={};if self:CanPublish(e) and plans.ok then for _,p in ipairs(plans.data) do sources[#sources+1]=p end end
 if delegated then sources[#sources+1]={id="__proposal",name=self:T("Received publisher proposal: ","Kapott kiadói javaslat: ")..proposal.sender,revision=proposal.preview.source.planRevision} end
 if #sources==0 then self:Notice(plans.ok and self:T("Save an event Premade in MRC first.","Előbb ments eseményhez kötött Premade-et az MRC-ben.") or plans.userMessage);return end
 local f=self.windows.Publish
 if not f then
  f=self:Window("Publish",self:T("Publication preview","Kihirdetés előnézete"),820,600,"MRH_PublishMover")
  local section=self:Section(f,self:T("Event and saved MRC plan","Esemény és mentett MRC-terv"),12,42,f:GetWidth()-24,96)
  f.eventLabel=self:Label(section,"",12,28,f:GetWidth()-48)
  f.planChoice=self:Dropdown(section,12,54,f:GetWidth()-60,function()local choices={};for _,p in ipairs(f.plans or {}) do choices[#choices+1]={value=p.id,text=p.name.." / r"..p.revision} end;return choices end,function()return f.planID end,function(v)f.planID=v;R:RefreshPublication(f)end)
  f.previewArea=CreateFrame("Frame",nil,f);f.previewArea:SetPoint("TOPLEFT",12,-150);f.previewArea:SetSize(f:GetWidth()-24,f:GetHeight()-296)
  local diff=self:Section(f,self:T("Changes / warnings","Változások / figyelmeztetések"),12,f:GetHeight()-132,f:GetWidth()-24,64);local dc,ds=self:Scroll(diff,12,26,f:GetWidth()-48,30,30);f.diffContent=dc;f.diffScroll=ds;f.diff=self:Label(dc,"",0,0,f:GetWidth()-80,11)
  f.submit=self:Button(f,self:T("Publish comp","Comp kihirdetése"),f:GetWidth()-226,f:GetHeight()-62,214,function()
   if not f.preview then return end;f.submit:Disable();local result=R:Publish(f.event,f.preview,function(ok,why)f.submit:Enable();f.footer:SetText(ok and R:T("Published. Invitations start separately in MRC.","Kihirdetve. A meghívás külön indítható az MRC-ben.") or R:ErrorText(why));if ok then R:RefreshPublication(f) end end);if not result.ok then f.submit:Enable();f.footer:SetText(result.userMessage) elseif result.data and result.data.waitingForCoordinator then f.submit:Enable();f.footer:SetText(R:T("Sent to the coordinator for explicit publication.","Elküldve a koordinátornak, külön kihirdetésre vár.")) end
  end)
  self:Button(f,self:T("Revoke publication","Kihirdetés visszavonása"),12,f:GetHeight()-62,204,function()R:Guard(f.event.title,R:T("Revoke the public snapshot? MRC plans remain saved.","Visszavonod a kihirdetett compot? Az MRC-terv megmarad."),{{text=R:T("Revoke","Visszavonás"),run=function()local r=R:RevokePublic(f.event);f.footer:SetText(r.userMessage)end},{text=R:T("Back","Vissza"),run=function()end}})end)
 end
 f.event=e;f.plans=sources;f.planID=sources[1].id;f.planChoice.refresh();self:RefreshPublication(f);self:Modal(f)
end
function R:RefreshPublication(f)
 f.event=self.data.events[f.event.id] or f.event;local plan;for _,p in ipairs(f.plans) do if p.id==f.planID then plan=p end end
 local preview
 if f.planID=="__proposal" then local p=self.db.organizerPrivate[f.event.id];p=p and p.publicationProposal;if p and self:CanPublish(f.event,p.sender) then local data=self:Copy(p.preview);data.proposalSender=p.sender;preview=self:Result(true,nil,data) end
 else preview=plan and self:PublicationPreview(f.event,plan.id,plan.revision) end
 if not preview or not preview.ok then f.preview=nil;f.submit:Disable();f.footer:SetText(preview and preview.userMessage or "SAVED_PLAN_MISSING");return end
 f.preview=preview.data;f.eventLabel:SetText(f.event.title.." | "..self:DateText(f.event.start).." | "..self:T("Revision ","Változat ")..preview.data.snapshot.publicRevision)
 f.submit:SetText(self:Coordinator(f.event) and self:T("Publish comp","Comp kihirdetése") or self:T("Send to coordinator","Küldés a koordinátornak"))
 self:CompGrid(f.previewArea,preview.data.snapshot,f.previewArea:GetWidth(),f.previewArea:GetHeight());local diff=table.concat(preview.data.changes,"; ").."\n"..table.concat(preview.data.warnings,"; ");f.diff:SetText(diff);f.diffContent:SetHeight(math.max(30,f.diff.GetStringHeight and f.diff:GetStringHeight() or math.ceil(#diff/80)*14));f.submit:Enable()
end
