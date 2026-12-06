local R=MortoizesRaidHelper
local muted={.61,.66,.70,1}
function R:ViewMetrics()
 local E=ElvUI and ElvUI[1];local size=E and E.db and E.db.general and E.db.general.fontSize or 12
 local line=math.max(16,size+4);return line,math.max(38,line*2+6)
end
function R:ViewScroll(parent,key,width,height)
 local view=parent[key]
 if not view then local content,scroll=self:Scroll(parent,0,0,width,height,height);view={content=content,scroll=scroll};parent[key]=view end
 view.scroll:SetSize(math.max(40,width-24),math.max(12,height));view.content:SetWidth(math.max(40,width-24));view.scroll:Show();return view,view.content:GetWidth()
end
function R:FinishView(view,height,identity)
 view.content:SetHeight(math.max(1,height));local maximum=math.max(0,height-view.scroll:GetHeight())
 local offset=view.identity==identity and view.scroll:GetVerticalScroll() or 0;view.identity=identity;view.scroll:SetVerticalScroll(math.min(maximum,offset))
 view.scroll:EnableMouseWheel(true);view.scroll:SetScript("OnMouseWheel",function(_,delta)view.scroll:SetVerticalScroll(math.max(0,math.min(maximum,view.scroll:GetVerticalScroll()-delta*38)))end)
end
function R:ViewSection(view,key,title,x,y,width,height)
 local section=view[key]
 if not section then section=self:Section(view.content,title,x,y,width,height);view[key]=section end
 section:ClearAllPoints();section:SetPoint("TOPLEFT",x,-y);section:SetSize(width,height);section.titleLabel:SetText(title);section.titleLabel:SetWidth(width-24);section.titleLabel:SetHeight(22);self:Font(section.titleLabel,12,self.gold);section:Show();return section
end
function R:SignupReceipt(e,mine)
 local latest=self:LatestOwnOperation(e.id)
 local labels={ack=self:T("Signup saved","Jelentkezés mentve"),pending=self:T("Delivering your signup","Jelentkezés kézbesítése folyamatban"),identityPending=self:T("Character verification required","Karakterigazolás szükséges"),approvalPending=self:T("Late offer awaiting approval","Késői ajánlat jóváhagyásra vár"),unavailable=self:T("Saved locally; waiting for sync","Helyben mentve; szinkronra vár")}
 local caption=latest and (labels[latest.state] or self:ErrorText(latest.error or latest.state)) or (mine.revision or 0)>0 and labels.ack or self:T("Choose your characters to sign up","Válassz karaktert a jelentkezéshez")
 local calendar,warning
 if latest then
  if latest.native=="ack" then calendar=self:T("Calendar response saved","Naptári válasz mentve")
  elseif latest.native=="NATIVE_OWNER_RSVP" then calendar=self:T("Calendar organizer response retained","Naptári szervezői válasz megőrizve")
  elseif latest.native=="pending" then calendar=self:T("Calendar response in progress","Naptári válasz küldése folyamatban")
  elseif latest.native then warning=self:T("Calendar: ","Naptár: ")..self:ErrorText(latest.native) end
  if latest.error and latest.state~="ack" then warning=(warning and warning.."\n" or "")..self:ErrorText(latest.error) end
 end
 return caption,calendar,warning
end
function R:RenderOwnSummary(f,e)
 local mine=self:OwnWorkingCopy(e);local view,width=self:ViewScroll(f.body,"memberView",f.body:GetWidth(),f.body:GetHeight());local line,rowHeight=self:ViewMetrics()
 local wide=width>=600;local statusHeight=wide and 62+line*2 or 116+line*2
 local status=self:ViewSection(view,"status",self:T("My attendance","Részvételem"),0,0,width,statusHeight)
 if not status.response then status.response=self:Label(status,"",12,30,190,16,self.blue);status.count=self:Label(status,"",12,60,190,11,muted);status.receipt=self:Label(status,"",210,30,250);status.calendar=self:Label(status,"",210,60,250,11,muted) end
 local characters={};for _,o in ipairs(mine.offers) do characters[o.characterKey]=true end;local count=0;for _ in pairs(characters) do count=count+1 end
 status.response:SetText((mine.revision or 0)>0 and self:ResponseText(mine.response) or self:T("Not signed up yet","Még nem jelentkeztél"));status.response:SetHeight(24)
 status.count:SetText(string.format(self:T("%d characters / %d offers","%d karakter / %d ajánlat"),count,#mine.offers));status.count:SetHeight(18)
 local caption,calendar,warning=self:SignupReceipt(e,mine)
 status.receipt:ClearAllPoints();status.receipt:SetPoint("TOPLEFT",wide and 208 or 12,wide and -30 or -84);status.receipt:SetWidth(wide and width-426 or width-24);status.receipt:SetHeight(line*2);status.receipt:SetText(caption)
 status.calendar:ClearAllPoints();status.calendar:SetPoint("TOPLEFT",wide and 208 or 12,wide and -(34+line*2) or -(88+line*2));status.calendar:SetWidth(wide and width-426 or width-24);status.calendar:SetHeight(18);status.calendar:SetText(calendar or "")
 local edit=self:CalendarAction(f,1,self:T("Edit signup","Jelentkezés módosítása"),function()R:OpenSignupEditor(e)end);edit:SetParent(status);edit:SetFrameLevel(status:GetFrameLevel()+3);edit:ClearAllPoints();edit:SetPoint("TOPRIGHT",status,"TOPRIGHT",-12,-30);edit:SetWidth(194);self:Font(edit:GetFontString(),12)
 local y=statusHeight+12;local tableWidth=wide and math.floor((width-12)*.63) or width;local noteWidth=wide and width-tableWidth-12 or width
 local offersHeight=math.max(128,54+math.min(20,#mine.offers)*rowHeight+12)
 local offers=self:ViewSection(view,"offers",self:T("Offered characters","Felajánlott karakterek"),0,y,tableWidth,offersHeight)
 if not offers.columns then offers.columns={};for i=1,3 do offers.columns[i]=self:Label(offers,"",0,32,100,11,muted) end;offers.rows={};offers.empty=self:Label(offers,"",12,56,tableWidth-24,nil,muted) end
 local headings={self:T("Character","Karakter"),"Spec",self:T("Role","Szerep")};local starts={12,tableWidth*.43,tableWidth*.82};local widths={tableWidth*.43-20,tableWidth*.39-12,tableWidth*.18-12}
 for i,label in ipairs(offers.columns) do label:ClearAllPoints();label:SetPoint("TOPLEFT",starts[i],-32);label:SetWidth(widths[i]);label:SetHeight(18);label:SetText(headings[i]) end
 for _,row in ipairs(offers.rows) do row:Hide() end
 for i=1,math.min(20,#mine.offers) do local offer=mine.offers[i];local row=offers.rows[i]
  if not row then row=CreateFrame("Frame",nil,offers);row:EnableMouse(false);row.bg=row:CreateTexture(nil,"BACKGROUND");row.bg:SetAllPoints(row);row.name=self:Label(row,"",0,4,150);row.spec=self:Label(row,"",0,4,140);row.build=self:Label(row,"",0,23,140,10,muted);row.role=self:Label(row,"",0,4,60,11,self.blue);offers.rows[i]=row end
  row:ClearAllPoints();row:SetPoint("TOPLEFT",offers,"TOPLEFT",0,-54-(i-1)*rowHeight);row:SetSize(tableWidth,rowHeight);row.bg:SetTexture(1,1,1,i%2==1 and .025 or 0)
  for column,label in ipairs({row.name,row.spec,row.role}) do label:ClearAllPoints();label:SetPoint("TOPLEFT",starts[column],-4);label:SetWidth(widths[column]);label:SetHeight(line) end
  row.name:SetText(self:ColorName(offer.characterName,offer.class));row.spec:SetText(offer.spec);row.role:SetText(offer.role)
  row.build:ClearAllPoints();row.build:SetPoint("TOPLEFT",starts[2],-line-5);row.build:SetWidth(widths[2]);row.build:SetHeight(14);row.build:SetText(string.format(self:T("Spec %d","%d. spec"),offer.build));row:Show()
 end
 offers.empty:SetWidth(tableWidth-24);offers.empty:SetHeight(56);offers.empty:SetText(#mine.offers==0 and self:T("No character offers yet. Use Edit signup to choose your characters and specs.","Még nincs felajánlott karakter. A Módosítás gombbal választhatsz karaktert és specet.") or "")
 local noteY=wide and y or y+offersHeight+12;local note=self:ViewSection(view,"note",self:T("Guild-visible note","Guildben látható megjegyzés"),wide and tableWidth+12 or 0,noteY,noteWidth,math.max(128,offersHeight))
 if not note.text then note.hint=self:Label(note,self:T("Every guild member can read this","A guild minden tagja látja"),12,32,noteWidth-24,11,self.blue);note.text=self:Label(note,"",12,62,noteWidth-24) end
 note.hint:SetText(self:T("Every guild member can read this","A guild minden tagja látja"));note.hint:SetWidth(noteWidth-24);note.hint:SetHeight(26);note.text:SetWidth(noteWidth-24);note.text:SetHeight(10000);note.text:SetText(mine.note~="" and mine.note or self:T("No note added.","Nem adtál meg megjegyzést."));note.text:SetTextColor(unpack(mine.note~="" and {.90,.92,.94,1} or muted))
 local noteHeight=math.max(128,82+(note.text.GetStringHeight and note.text:GetStringHeight() or 100));local lower=wide and math.max(offersHeight,noteHeight) or noteHeight
 note:SetHeight(wide and lower or noteHeight);note.text:SetHeight(note:GetHeight()-74);y=wide and y+lower or noteY+noteHeight
 if warning then local w=self:ViewSection(view,"warning",self:T("Response needs attention","A válasz ellenőrzést igényel"),0,y+12,width,90);if not w.text then w.text=self:Label(w,"",12,32,width-24) end;w.text:SetWidth(width-24);w.text:SetHeight(10000);w.text:SetText(warning);local h=math.max(46,w.text.GetStringHeight and w.text:GetStringHeight() or 80);w.text:SetHeight(h);w:SetHeight(h+44);y=y+12+w:GetHeight() elseif view.warning then view.warning:Hide() end
 self:FinishView(view,y,e.id..":mine");f.footer:SetText(self:T("Your offers are available for raid composition.","Felajánlásaidból állítható össze a raid."))
end
function R:RenderEventDetails(f,e)
 local view,width=self:ViewScroll(f.body,"detailsView",f.body:GetWidth(),f.body:GetHeight());local y=0
 for i,item in ipairs({{self:T("Raid goal","A raid célja"),e.goal~="" and e.goal or self:T("No goal specified.","Nincs külön cél megadva.")},{self:T("Description","Leírás"),e.description~="" and e.description or self:T("No description added.","Nincs megadott leírás.")},{self:T("Meeting and organizers","Találkozó és szervezők"),self:T("Meeting: ","Találkozó: ")..(e.meeting~="" and e.meeting or "-").."\n"..self:T("Organizers: ","Szervezők: ")..table.concat(e.organizers,", ")..(e.reconfirm and "\n"..self:T("Please reconfirm your attendance after the time change.","Az időpontváltozás után erősítsd meg a részvételed.") or "")}}) do
  local section=self:ViewSection(view,"section"..i,item[1],0,y,width,80);if not section.text then section.text=self:Label(section,"",12,32,width-24) end;section.text:SetWidth(width-24);section.text:SetHeight(10000);section.text:SetText(item[2]);local h=math.max(22,section.text.GetStringHeight and section.text:GetStringHeight() or 100);section.text:SetHeight(h);section:SetHeight(h+46);y=y+section:GetHeight()+12
 end
 self:FinishView(view,y-12,e.id..":details")
end
