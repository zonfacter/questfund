local name, addon = ...
local T = addon.Text
local color = {
    window={0.068,0.091,0.105,1}, panel={0.095,0.132,0.149,1}, row={0.114,0.154,0.172,1},
    selected={0.16,0.34,0.29,1}, mint={0.54,0.89,0.74,1}, amber={0.98,0.76,0.46,1},
    text={0.93,0.96,0.95,1}, muted={0.70,0.77,0.79,1},
}
local status = addon.slotStyles
local window, refresh
local width, height = 834, 602

local function fill(parent, rgba, x, y, w, h)
    local t=parent:CreateTexture(nil,"BACKGROUND")
    if w then t:SetPoint("TOPLEFT",x,-y); t:SetSize(w,h) else t:SetAllPoints() end
    t:SetColorTexture(unpack(rgba))
    return t
end

local function label(parent,x,y,w,text,font,rgba)
    local s=parent:CreateFontString(nil,"OVERLAY",font or "GameFontHighlightSmall")
    s:SetPoint("TOPLEFT",x,-y)
    s:SetWidth(w)
    s:SetJustifyH("LEFT")
    s:SetTextColor(unpack(rgba or color.text))
    s:SetText(text)
    return s
end

local function button(parent,x,y,w,h,text,click)
    local b=CreateFrame("Button",nil,parent)
    b:SetPoint("TOPLEFT",x,-y)
    b:SetSize(w,h)
    b:SetNormalFontObject(GameFontHighlightSmall)
    b:SetDisabledFontObject(GameFontDisableSmall)
    b:SetFontString(b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"))
    b:GetFontString():SetAllPoints()
    b:SetText(text)
    b.bg=fill(b,color.row)
    local hover=b:CreateTexture(nil,"HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(0.54,0.89,0.74,0.15)
    b:SetHighlightTexture(hover)
    b:SetScript("OnClick",click)
    return b
end

local function coloredStatus(key,text)
    local r,g,b=addon.GetBorderColor(key)
    return ("|cff%02x%02x%02x%s|r"):format(math.floor(r*255),math.floor(g*255),math.floor(b*255),text)
end
local questTitle=addon.GetQuestItemTitle

local function stockStatus(needed, bags, bank, bankStamp, bankLive)
    local missingInBags = math.max(0,needed-bags)
    if missingInBags == 0 then return T("Fehlen 0 · genug in den Taschen","0 missing · enough in bags"),color.mint end
    if not bankStamp then
        return T("In Taschen fehlen %d · Bank unbekannt","%d missing from bags · bank unknown"):format(missingInBags),color.amber
    end
    local retrieve = math.min(bank,missingInBags)
    local missing = T("Fehlen %d","%d missing"):format(missingInBags-retrieve)
    if retrieve > 0 then missing=missing..T(" · %d aus Bank holen"," · take %d from bank"):format(retrieve) end
    if not bankLive then missing=missing..T(" (Bankstand)"," (last bank scan)") end
    return missing,retrieve == missingInBags and color.mint or color.amber
end

local function build()
    local categories = {
        {"all",T("Alle Funde","All Items")}, {"inactive",T("Ohne aktive Quest","No Active Quest")},
        {"repeatable",T("Wiederholbar","Repeatable")}, {"starter",T("Queststart","Quest Starters")},
        {"active",T("Aktiv","Active")}, {"unknown",T("Unklar","Unclear")},
        {"questlog",T("Questlog","Quest Log")},
    }
    local stageLabels = {T("Questgeber","Quest Giver"),T("Ziele","Objectives"),T("Abgabe","Turn-In")}
    local noLocation = {
        T("Questgeber unbekannt","Quest giver unknown"),
        T("Keine kartierbaren Questziele","No objectives with known locations"),
        T("Abgabestelle unbekannt","Turn-in location unknown"),
    }
    local f=CreateFrame("Frame","QuestfundFenster",UIParent)
    f:SetSize(width,height)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:Hide()
    fill(f,color.window)
    fill(f,color.mint,0,0,width,2)
    table.insert(UISpecialFrames,f:GetName())
    local grip=CreateFrame("Frame",nil,f)
    grip:SetPoint("TOPLEFT",0,-4)
    grip:SetSize(385,47)
    grip:EnableMouse(true)
    grip:RegisterForDrag("LeftButton")
    grip:SetScript("OnDragStart",function() f:StartMoving() end)
    grip:SetScript("OnDragStop",function() f:StopMovingOrSizing() end)
    label(grip,16,9,330,"Questfund","GameFontNormalLarge")
    label(grip,16,32,360,T("Questgegenstände und Queststandorte","Quest items and locations"),nil,color.muted)
    local results=CreateFrame("Frame",nil,f)
    results:SetAllPoints(f)
    local settings=CreateFrame("Frame",nil,f)
    settings:SetPoint("TOPLEFT",16,-61)
    settings:SetSize(802,467)
    settings:Hide()
    local refreshSettings=addon.CreateBorderSettings(settings,fill,label,button,color)
    local bankStatus=label(results,537,91,281,"",nil,color.muted)
    bankStatus:SetJustifyH("RIGHT")
    button(f,789,11,29,26,"×",function() f:Hide() end)

    local filter, page, selected = "all", 1
    local filters, rows = {}, {}
    local x=16
    local widths={101,150,118,101,82,85,101}
    for i, entry in ipairs(categories) do
        local key=entry[1]
        filters[i]=button(results,x,61,widths[i],27,entry[2],function()
            filter,page,selected=key,1,nil
            refresh()
        end)
        x=x+widths[i]+7
    end
    local search=CreateFrame("EditBox",nil,results)
    search:SetPoint("TOPLEFT",16,-102)
    search:SetSize(496,27)
    search:SetFontObject(GameFontHighlightSmall)
    search:SetTextInsets(8,8,0,0)
    search:SetMaxLetters(60)
    search:SetAutoFocus(false)
    fill(search,color.panel)
    local hint=label(search,8,7,460,T("Gegenstand oder Item-ID suchen","Search by item name or ID"),nil,color.muted)
    search:SetScript("OnEscapePressed",search.ClearFocus)
    search:SetScript("OnEnterPressed",search.ClearFocus)
    search:SetScript("OnTextChanged",function(self)
        hint:SetShown(self:GetText()=="")
        page,selected=1,nil
        if f:IsShown() then refresh() end
    end)

    local empty=label(results,16,149,490,"", "GameFontHighlight", color.muted)
    for i=1,8 do
        local r=button(results,16,142+(i-1)*38,496,35,"",function(self)
            selected=self.entry.id
            refresh()
        end)
        r.icon=r:CreateTexture(nil,"ARTWORK")
        r.icon:SetPoint("LEFT",7,0)
        r.icon:SetSize(23,23)
        r.title=label(r,39,4,307,"")
        r.title:SetMaxLines(1)
        r.status=label(r,39,19,310,"",nil,color.muted)
        r.count=label(r,343,12,146,"",nil,color.muted)
        r.count:SetJustifyH("RIGHT")
        r:SetScript("OnEnter",function(self)
            if self.entry and self.entry.link then
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                GameTooltip:SetHyperlink(self.entry.link)
                GameTooltip:Show()
            end
        end)
        r:SetScript("OnLeave",function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
        r:SetScript("OnHide",r:GetScript("OnLeave"))
        rows[i]=r
    end
    local prev=button(results,16,458,37,24,"‹",function() page=page-1; refresh() end)
    local nextPage=button(results,475,458,37,24,"›",function() page=page+1; refresh() end)
    local count=label(results,59,463,406,"",nil,color.muted)
    count:SetJustifyH("CENTER")
    results:EnableMouseWheel(true)
    results:SetScript("OnMouseWheel",function(_,delta) page=page+(delta<0 and 1 or -1); refresh() end)

    fill(results,color.panel,524,102,294,430)
    local detailTitle=label(results,537,115,267,"","GameFontNormalLarge")
    detailTitle:SetMaxLines(2)
    local detailStatus=label(results,537,156,267,"","GameFontHighlight",color.mint)
    local detailQuests=label(results,537,185,267,"",nil,color.text)
    detailQuests:SetMaxLines(10)
    local detailPlaces=label(results,537,354,267,"",nil,color.muted)
    detailPlaces:SetMaxLines(8)
    local note=label(results,16,544,802,"",nil,color.muted)

    local function slotToggle(x,key,text)
        local function update(control)
            local enabled=QuestfundDB[key]~=false
            control:SetText(text..(enabled and T(" · An"," · On") or T(" · Aus"," · Off")))
            control.bg:SetColorTexture(unpack(enabled and color.selected or color.row))
        end
        local control=button(f,x,568,107,25,text,function()
            local enable = QuestfundDB[key]==false
            if key=="slotTooltips" then addon.SetFeatureEnabled(key,enable)
            else
                QuestfundDB[key]=enable
                addon.RefreshSlotDecorations()
            end
        end)
        return function() update(control) end
    end
    local legend=label(results,16,575,445,"",nil,color.muted)
    button(f,479,568,107,25,T("Diagnose","Diagnostics"),addon.ToggleDiagnostics)
    local updateBorders = slotToggle(595,"slotBorders",T("Farbränder","Borders"))
    local updateTooltips = slotToggle(711,"slotTooltips","Tooltips")
    function addon.UpdateSlotToggleLabels()
        updateBorders()
        updateTooltips()
    end
    addon.UpdateSlotToggleLabels()

    local foundTab,settingsTab
    local function showSettings(open)
        search:ClearFocus()
        results:SetShown(not open)
        settings:SetShown(open)
        foundTab.bg:SetColorTexture(unpack(open and color.row or color.selected))
        settingsTab.bg:SetColorTexture(unpack(open and color.selected or color.row))
        if open then refreshSettings() else refresh() end
    end
    button(f,396,11,137,26,T("English · Reload","Deutsch · Neu laden"),function()
        addon.SetLanguage(addon.GetLanguage()=="deDE" and "enUS" or "deDE")
    end)
    foundTab=button(f,543,11,108,26,T("Funde","Items"),function() showSettings(false) end)
    settingsTab=button(f,660,11,119,26,T("Farbränder","Borders"),function() showSettings(true) end)
    foundTab.bg:SetColorTexture(unpack(color.selected))

    local turnInPanel=CreateFrame("Frame",nil,results)
    turnInPanel:SetPoint("TOPLEFT",537,-179)
    turnInPanel:SetSize(267,256)
    local turnIndex, placeIndex, detailItem, detailQuest, stage = 1, 1
    local previousTurn=button(turnInPanel,0,0,28,21,"‹",function() turnIndex=turnIndex-1; refresh() end)
    local nextTurn=button(turnInPanel,239,0,28,21,"›",function() turnIndex=turnIndex+1; refresh() end)
    local turnCount=label(turnInPanel,33,4,201,"",nil,color.muted)
    turnCount:SetJustifyH("CENTER")
    local title=label(turnInPanel,0,27,267,"","GameFontHighlight",color.mint)
    title:SetMaxLines(2)
    local stages={}
    for i,text in ipairs(stageLabels) do
        local role=i
        stages[i]=button(turnInPanel,(i-1)*90,62,87,23,text,function() stage,placeIndex=role,1; refresh() end)
        stages[i]:GetFontString():SetTextColor(unpack(addon.questStageColors[i]))
    end
    local finisher=label(turnInPanel,0,94,267,"")
    finisher:SetMaxLines(2)
    local location=label(turnInPanel,0,122,211,"",nil,color.muted)
    location:SetMaxLines(1)
    local mapButton=button(turnInPanel,0,142,180,23,"",function(self)
        if not self.destination then return end
        if addon.OpenTurnInMap(self.destination,f) then
            addon.TrackTurnIn(self.destination)
        elseif UIErrorsFrame then
            UIErrorsFrame:AddMessage(T("Questfund: Weltkarte gerade nicht verfügbar.","Questfund · World map is currently unavailable."),1,0.4,0.4)
        end
    end)
    mapButton:GetFontString():SetTextColor(unpack(color.mint))
    local trackButton=button(turnInPanel,187,142,80,23,T("Verfolgen","Track"),function(self)
        if self.destination and addon.TrackTurnIn(self.destination) then f:Hide() end
    end)
    local previousPlace=button(turnInPanel,211,116,25,22,"‹",function() placeIndex=placeIndex-1; refresh() end)
    local nextPlace=button(turnInPanel,242,116,25,22,"›",function() placeIndex=placeIndex+1; refresh() end)
    local requirement=label(turnInPanel,0,170,267,"","GameFontHighlight")
    local stock=label(turnInPanel,0,189,267,"",nil,color.muted)
    local missing=label(turnInPanel,0,207,267,"")
    missing:SetMaxLines(2)
    local materials=button(turnInPanel,0,233,182,22,T("Weitere Materialien","Other Materials"),nil)
    local extraMaterials
    materials:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:AddLine(T("Weitere Materialien für diese Abgabe","Other materials for this turn-in"))
        for _, line in ipairs(extraMaterials or {}) do GameTooltip:AddLine(line,1,1,1,true) end
        GameTooltip:Show()
    end)
    materials:SetScript("OnLeave",function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    materials:SetScript("OnHide",materials:GetScript("OnLeave"))

    local function questDetails(entry, questIDs, entriesByID, bankLive, bankStamp, active)
        turnIndex=math.min(math.max(1,turnIndex),#questIDs)
        local id=questIDs[turnIndex]
        local turn=not entry.isQuest and addon.turnIns[id]
        if turn and not (turn.amounts[entry.id] or (entry.quests[id] or 0)%2==1) then turn=nil end
        if id~=detailQuest then
            detailQuest,placeIndex=id,1
            stage=turn and 3 or active[id] and 2 or entry.status=="starter" and 1 or 3
        end
        local meta=addon.questMeta[id]
        local level=meta and meta[1]>0 and T(" · Ab Stufe %d"," · Level %d+"):format(meta[1]) or ""
        turnCount:SetText(("%s %d / %d%s"):format(turn and stageLabels[3] or "Quest",turnIndex,#questIDs,level))
        previousTurn:SetEnabled(turnIndex>1)
        nextTurn:SetEnabled(turnIndex<#questIDs)
        previousTurn:SetShown(#questIDs>1)
        nextTurn:SetShown(#questIDs>1)
        local quest=entry.isQuest and entry.name or questTitle(id)
        title:SetText(quest)
        for i,tab in ipairs(stages) do tab.bg:SetColorTexture(unpack(i==stage and color.selected or color.row)) end

        local places
        if turn and stage==3 then
            places={}
            for _, target in ipairs(addon.TurnInTargets(id)) do
                for _, point in ipairs(target[4]) do places[#places+1]={target=target,point=point} end
                if #target[4]==0 then places[#places+1]={target=target} end
            end
        else
            places=addon.QuestStagePlaces(id,stage)
        end
        placeIndex=math.min(math.max(1,placeIndex),math.max(1,#places))
        previousPlace:SetShown(#places>1)
        nextPlace:SetShown(#places>1)
        previousPlace:SetEnabled(placeIndex>1)
        nextPlace:SetEnabled(placeIndex<#places)
        location:SetWidth(#places>1 and 204 or 267)
        local place=places[placeIndex]
        local destination=place and place.point and addon.Destination(place,id,quest)
        if place then
            finisher:SetText(destination and destination.finisher or addon.DestinationLabel(place))
            local where=destination and destination.zone or T("Ort unbekannt","Location unknown")
            if #places>1 then where=where..(" · %d / %d"):format(placeIndex,#places) end
            location:SetText(where)
        else
            finisher:SetText(noLocation[stage])
            location:SetText("")
        end
        mapButton.destination=destination
        trackButton.destination=destination
        mapButton:SetShown(destination~=nil)
        trackButton:SetShown(destination~=nil)
        if destination then mapButton:SetText(destination.coords..T(" · Karte öffnen"," · Open Map")) end

        if not turn then
            requirement:SetText(""); stock:SetText(""); missing:SetText(""); materials:Hide()
            return
        end
        local amount, liveAmount=addon.TurnInAmount(entry,id)
        requirement:SetText(amount and T("Benötigt pro Abgabe · %d","Required per turn-in · %d"):format(amount)
            or T("Benötigte Menge unbekannt","Required quantity unknown"))
        local bank=bankStamp and tostring(entry.bank) or "?"
        local source=amount and (liveAmount and T(" · Questlog"," · Quest Log") or T(" · Classic-Referenz"," · Classic reference")) or ""
        stock:SetText(T("Taschen %d · Bank %s%s","Bags %d · Bank %s%s"):format(entry.bags,bank,source))
        local message, rgba="",color.muted
        if amount then message,rgba=stockStatus(amount,entry.bags,entry.bank,bankStamp,bankLive) end
        missing:SetText(message)
        missing:SetTextColor(unpack(rgba))

        extraMaterials={}
        local otherIDs={}
        for item in pairs(turn.amounts) do if item~=entry.id then otherIDs[#otherIDs+1]=item end end
        table.sort(otherIDs)
        for _, item in ipairs(otherIDs) do
            local other=entriesByID[item]
            local itemName=other and other.name or C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(item)
            local needed=turn.amounts[item]
            local rest=stockStatus(needed,other and other.bags or 0,other and other.bank or 0,bankStamp,bankLive)
            extraMaterials[#extraMaterials+1]=(itemName or (T("Gegenstand #","Item #")..item))
                ..T(" · %d benötigt\n%s"," · %d required\n%s"):format(needed,rest)
        end
        materials:SetShown(#extraMaterials>0)
        if #extraMaterials>0 then materials:SetText(T("Weitere Materialien (%d)","Other Materials (%d)"):format(#extraMaterials)) end
    end

    local function details(entry, entriesByID, bankLive, bankStamp, active)
        local itemKey=entry and (filter..":"..entry.id)
        if itemKey~=detailItem then detailItem,detailQuest,turnIndex,placeIndex=itemKey,nil,1,1 end
        local questIDs={}
        if entry then
            if entry.isQuest then questIDs[1]=entry.id
            elseif filter=="repeatable" then questIDs=entry.repeats
            else
                local repeats={}
                for _,id in ipairs(entry.repeats) do repeats[id]=true end
                for id in pairs(entry.quests) do questIDs[#questIDs+1]=id end
                table.sort(questIDs,function(a,b)
                    if repeats[a]~=repeats[b] then return repeats[a]==true end
                    return a<b
                end)
            end
        end
        local hasQuests=#questIDs>0
        detailTitle:SetText(entry and entry.name or T("Gegenstand prüfen","Select an item"))
        detailStatus:SetText(entry and (entry.isQuest and T("Im Questlog","In Quest Log") or addon.GetStatusLabel(entry.status)) or "")
        detailStatus:SetTextColor(unpack(entry and status[entry.status][2] or color.muted))
        turnInPanel:SetShown(hasQuests)
        detailQuests:SetShown(not hasQuests)
        detailPlaces:ClearAllPoints()
        detailPlaces:SetPoint("TOPLEFT",537,hasQuests and -441 or -354)
        if not entry then detailQuests:SetText(""); detailPlaces:SetText(""); return end
        if hasQuests then questDetails(entry,questIDs,entriesByID,bankLive,bankStamp,active)
        else detailQuests:SetText(T("Für diesen Gegenstand fehlt eine verlässliche Questzuordnung.","This item's quest is unknown.")) end
        if entry.isQuest then detailPlaces:SetText(""); return end
        local locations={T("Inventarplätze","Inventory Slots")}
        for i=1,math.min(6,#entry.places) do
            local p=entry.places[i]
            locations[#locations+1]=T("%s · Platz %d · %d×","%s · Slot %d · %d×"):format(addon.Place(p.bag),p.slot,p.count)
        end
        if #entry.places>6 then locations[#locations+1]=T("Weitere Plätze: %d","Other slots · %d"):format(#entry.places-6) end
        detailPlaces:SetText(table.concat(locations,"\n"))
    end

    function refresh()
        if not results:IsShown() then return end
        legend:SetText(table.concat({coloredStatus("active",T("Aktiv","Active")),coloredStatus("inactive",T("Inaktiv","Inactive")),
            coloredStatus("starter",T("Queststart","Quest Starter")),coloredStatus("repeatable",T("Wiederholbar","Repeatable")),
            coloredStatus("unknown",T("Unklar","Unclear"))},"   ·   "))
        local entries, open, last, active = addon.Inventory()
        local questlog=filter=="questlog"
        bankStatus:SetShown(not questlog)
        bankStatus:SetText(open and last and "Bank · Live" or last and ("Bank · "..date(T("%d.%m. %H:%M","%Y-%m-%d %H:%M"),last))
            or T("Bank öffnen zum Einlesen","Open your bank to scan it"))
        hint:SetText(questlog and T("Questname oder Quest-ID suchen","Search by quest name or ID")
            or T("Gegenstand oder Item-ID suchen","Search by item name or ID"))
        note:SetText(questlog and T("Wähle Questgeber, Ziele oder Abgabe für den gewünschten Kartenpunkt.",
            "Choose Quest Giver, Objectives, or Turn-In to see the location.")
            or T("„Ohne aktive Quest“ beschreibt dein Questlog. Der Gegenstand kann später noch gebraucht werden.",
                "“No Active Quest” reflects your quest log. You may still need the item later."))
        local q=(search:GetText() or ""):lower()
        local found, entriesByID={},{}
        for _, entry in ipairs(entries) do
            entriesByID[entry.id]=entry
            if (filter=="all" or entry.status==filter or filter=="repeatable" and #entry.repeats>0) and
                (q=="" or entry.name:lower():find(q,1,true) or tostring(entry.id)==q) then found[#found+1]=entry end
        end
        if questlog then
            for id, logTitle in pairs(active) do
                if addon.QuestAllowed(id,true) then
                    local title=type(logTitle)=="string" and logTitle or questTitle(id)
                    if q=="" or title:lower():find(q,1,true) or tostring(id)==q then
                        found[#found+1]={id=id,name=title,status="active",isQuest=true,icon=134269}
                    end
                end
            end
            table.sort(found,function(a,b) if a.name~=b.name then return a.name<b.name end; return a.id<b.id end)
        end
        local pages=math.max(1,math.ceil(#found/#rows))
        page=math.min(math.max(page,1),pages)
        local first=(page-1)*#rows
        local current
        for i,r in ipairs(rows) do
            local entry=found[first+i]
            r.entry=entry
            r:SetShown(entry~=nil)
            if entry and entry.id==selected then current=entry end
        end
        current=current or found[first+1]
        selected=current and current.id
        for _,r in ipairs(rows) do
            local entry=r.entry
            if entry then
                r.bg:SetColorTexture(unpack(entry==current and color.selected or color.row))
                r.icon:SetTexture(entry.icon or 134400)
                r.title:SetText(entry.name)
                r.status:SetText(entry.isQuest and T("Im Questlog","In Quest Log") or addon.GetStatusLabel(entry.status))
                r.status:SetTextColor(unpack(status[entry.status][2]))
                r.count:SetText(entry.isQuest and ("Quest #"..entry.id)
                    or T("%d Tasche · %s Bank","%d Bags · %s Bank"):format(entry.bags,last and tostring(entry.bank) or "?"))
            end
        end
        for i,b in ipairs(filters) do b.bg:SetColorTexture(unpack(categories[i][1]==filter and color.selected or color.row)) end
        prev:SetEnabled(page>1)
        nextPage:SetEnabled(page<pages)
        count:SetText(("%d %s · %d / %d"):format(#found,questlog and "Quests" or T("Funde","Items"),page,pages))
        empty:SetText(#found==0 and (questlog and T("Keine passenden Quests im Questlog.","No matching quests in your log.")
            or T("Keine passenden Gegenstände gefunden.","No matching items found.")) or "")
        details(current,entriesByID,open,last,active)
    end
    f:SetScript("OnShow",function()
        f:SetScale(math.min(1,UIParent:GetWidth()/(width+20),UIParent:GetHeight()/(height+20)))
        if settings:IsShown() then refreshSettings() else refresh() end
    end)
    f:SetScript("OnHide",function() search:ClearFocus() end)
    return f
end

local pending
function addon.InventoryChanged()
    if not window or not window:IsShown() or pending then return end
    pending=true
    C_Timer.After(0,function()
        pending=false
        if window:IsShown() then refresh() end
    end)
end

function addon.ToggleWindow()
    window=window or build()
    window:SetShown(not window:IsShown())
end

SLASH_QUESTFUND1="/questfund"
SlashCmdList.QUESTFUND=function(message)
    local command,argument=(message or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if command=="lang" then
        if argument=="en" then addon.SetLanguage("enUS")
        elseif argument=="de" then addon.SetLanguage("deDE")
        elseif argument=="auto" then addon.SetLanguage(nil)
        else print("Questfund · /questfund lang en|de|auto") end
    elseif (command=="stop" or command=="stopp") and argument=="" then addon.StopTracking()
    elseif (command=="diagnose" or command=="debug") and argument=="" then addon.ToggleDiagnostics()
    else addon.ToggleWindow() end
end

addon.launcherIcon="Interface\\Icons\\INV_Misc_Bag_10"
local broker=LibStub and LibStub:GetLibrary("LibDataBroker-1.1",true)
if broker then
    broker:NewDataObject(name,{
        type="launcher",label="Questfund",icon=addon.launcherIcon,
        OnClick=addon.ToggleWindow,
        OnTooltipShow=function(tip)
            tip:AddLine("Questfund")
            tip:AddLine(T("Taschen und Bank auf Questgegenstände prüfen.","Scan bags and bank for quest items."))
        end,
    })
end
