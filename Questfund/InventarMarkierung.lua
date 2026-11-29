local _, addon = ...

local styles = {
    active = {"Aktive Quest", {0.38, 0.91, 0.68, 1}},
    inactive = {"Ohne aktive Quest", {0.99, 0.67, 0.34, 1}},
    starter = {"Queststart", {0.99, 0.67, 0.34, 1}},
    repeatable = {"Wiederholbare Abgabe", {0.48, 0.74, 1, 1}},
    unknown = {"Questbezug unklar", {0.70, 0.77, 0.79, 1}},
}
addon.slotStyles = styles

local borders, watched = {}, {}
local pending
local function enabled(key)
    return type(QuestfundDB) ~= "table" or QuestfundDB[key] ~= false
end

local function createBorder(button)
    local icon = button.icon or button.Icon or button
    local edges = {}
    for _, corner in ipairs({"TOP", "BOTTOM"}) do
        local edge = button:CreateTexture(nil,"OVERLAY",nil,6)
        local offset = corner == "TOP" and -1 or 1
        edge:SetPoint(corner.."LEFT",icon,corner.."LEFT",1,offset)
        edge:SetPoint(corner.."RIGHT",icon,corner.."RIGHT",-1,offset)
        edge:SetHeight(2)
        edges[#edges+1] = edge
    end
    for _, side in ipairs({"LEFT", "RIGHT"}) do
        local edge = button:CreateTexture(nil,"OVERLAY",nil,6)
        local offset = side == "LEFT" and 1 or -1
        edge:SetPoint("TOP"..side,icon,"TOP"..side,offset,-3)
        edge:SetPoint("BOTTOM"..side,icon,"BOTTOM"..side,offset,3)
        edge:SetWidth(2)
        edges[#edges+1] = edge
    end
    return edges
end

local function drawSlot(button, bag, slot)
    local row = enabled("slotBorders") and addon.GetSlotQuestInfo(bag,slot)
    local style = row and styles[row.status]
    local border = borders[button]
    if style and not border then
        border = createBorder(button)
        borders[button] = border
    end
    for _, edge in ipairs(border or {}) do
        if style then edge:SetColorTexture(unpack(style[2])) end
        edge:SetShown(not not style)
    end
end

local function updateBags(frame)
    if not (frame and frame:IsVisible() and frame.EnumerateValidItems) then return end
    for _, button in frame:EnumerateValidItems() do
        if button:IsVisible() then drawSlot(button,button:GetBagID(),button:GetID()) end
    end
end

local function bankPanel()
    return BankFrame and BankFrame.BankPanel
end

local function updateSlots()
    if ContainerFrameUtil_EnumerateContainerFrames then
        for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do updateBags(frame) end
    end
    local panel = bankPanel()
    if panel and panel:IsVisible() and panel.EnumerateValidItems then
        for button in panel:EnumerateValidItems() do
            if button:IsVisible() then drawSlot(button,button:GetBankTabID(),button:GetContainerSlotID()) end
        end
    end
end

function addon.RefreshQuestSlots()
    if pending then return end
    pending = true
    C_Timer.After(0,function()
        pending = false
        updateSlots()
    end)
end

local function watch(frame, ...)
    if not frame or watched[frame] then return end
    watched[frame] = true
    frame:HookScript("OnShow", addon.RefreshQuestSlots)
    for i=1,select("#",...) do
        local method = select(i,...)
        if type(frame[method]) == "function" then hooksecurefunc(frame,method,addon.RefreshQuestSlots) end
    end
end

local function installHooks()
    watch(ContainerFrameCombinedBags,"UpdateItems")
    if ContainerFrameUtil_EnumerateContainerFrames then
        for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do watch(frame,"UpdateItems") end
    end
    watch(bankPanel(),"GenerateItemSlotsForSelectedTab","RefreshAllItemsForSelectedTab")
end

local function addQuestInfo(tooltip)
    if tooltip ~= GameTooltip or not enabled("slotTooltips") or not tooltip.GetProcessingTooltipInfo then return end
    local info = tooltip:GetProcessingTooltipInfo()
    if not (info and info.getterName == "GetBagItem" and info.getterArgs) or info.append then return end
    local row = addon.GetSlotQuestInfo(info.getterArgs[1],info.getterArgs[2])
    if not row then return end

    local style = styles[row.status]
    local r,g,b = unpack(style[2])
    tooltip:AddLine(" ")
    tooltip:AddLine("Questfund · "..style[1],r,g,b,true)
    local quests, repeatable = {}, {}
    for _, id in ipairs(row.repeats) do repeatable[id] = true end
    for id in pairs(row.quests) do quests[#quests+1] = id end
    local function priority(id)
        if row.activeQuests[id] then return 1 end
        return repeatable[id] and 2 or 3
    end
    table.sort(quests,function(a,b)
        local first,second = priority(a),priority(b)
        return first == second and a < b or first < second
    end)
    if #quests == 0 then
        tooltip:AddLine("Keine verlässliche Questzuordnung verfügbar.",0.70,0.77,0.79,true)
        return
    end
    local firstTurnIn
    for i=1,math.min(3,#quests) do
        local id = quests[i]
        local text = addon.GetQuestItemTitle(id)
        if row.activeQuests[id] then text = "Aktiv · "..text end
        tooltip:AddLine(text,1,1,1,true)
        if repeatable[id] and not firstTurnIn then firstTurnIn = id end
    end
    if #quests > 3 then tooltip:AddLine(("Weitere Quests · %d"):format(#quests-3),0.70,0.77,0.79) end
    if not firstTurnIn then return end
    local amount = addon.TurnInAmount(row,firstTurnIn)
    if amount then tooltip:AddLine(("%d Stück pro Abgabe"):format(amount),1,1,1,true) end
    local target = addon.TurnInTargets(firstTurnIn)[1]
    if target then
        local place = {target=target,stage=3,point=target[4][1]}
        local destination = place.point and addon.Destination(place,firstTurnIn)
        local where = destination and (" · "..destination.zone) or ""
        tooltip:AddLine(addon.DestinationLabel(place)..where,1,1,1,true)
    end
end

local itemTooltip = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
if itemTooltip and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
    TooltipDataProcessor.AddTooltipPostCall(itemTooltip,addQuestInfo)
end

local events = CreateFrame("Frame")
for _, event in ipairs({"ADDON_LOADED","PLAYER_ENTERING_WORLD","BAG_UPDATE_DELAYED",
    "BANKFRAME_OPENED","BANKFRAME_CLOSED","QUEST_LOG_UPDATE"}) do events:RegisterEvent(event) end
events:SetScript("OnEvent",function(_,event,arg)
    if event == "ADDON_LOADED" and arg ~= "Questfund" and arg ~= "Blizzard_UIPanels_Game" then return end
    installHooks()
    addon.RefreshQuestSlots()
end)
