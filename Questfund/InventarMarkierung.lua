local _, addon = ...
local T = addon.Text

local styles = {
    active = {"Aktive Quest", {0.38, 0.91, 0.68, 1}, "Active quest"},
    inactive = {"Ohne aktive Quest", {0.99, 0.67, 0.34, 1}, "No active quest"},
    starter = {"Queststart", {0.99, 0.67, 0.34, 1}, "Quest starter"},
    repeatable = {"Wiederholbare Abgabe", {0.48, 0.74, 1, 1}, "Repeatable turn-in"},
    unknown = {"Questbezug unklar", {0.70, 0.77, 0.79, 1}, "Unknown quest association"},
}
addon.slotStyles = styles

function addon.GetStatusLabel(status)
    local style = styles[status]
    if style then return T(style[1],style[3]) end
end

local borders, watched = {}, {}
local pending
local defaultGlow = 35
local function enabled(key)
    return type(QuestfundDB) ~= "table" or QuestfundDB[key] ~= false
end

local function settings(create)
    local saved = type(QuestfundDB) == "table" and QuestfundDB.borderSettings
    if type(saved) == "table" then return saved end
    if create then
        QuestfundDB.borderSettings = {}
        return QuestfundDB.borderSettings
    end
end

local function unit(value)
    if type(value) == "number" and math.abs(value) < math.huge then
        return math.min(1,math.max(0,value))
    end
end

function addon.GetBorderColor(status)
    local saved = settings()
    local rgb = saved and type(saved.colors) == "table" and saved.colors[status]
    if type(rgb) == "table" then
        local r,g,b = unit(rgb[1]),unit(rgb[2]),unit(rgb[3])
        if r and g and b then return r,g,b end
    end
    local default = styles[status] and styles[status][2] or styles.unknown[2]
    return default[1],default[2],default[3]
end

function addon.SetBorderColor(status,r,g,b)
    r,g,b = unit(r),unit(g),unit(b)
    if not (styles[status] and r and g and b) then return end
    local saved = settings(true)
    if type(saved.colors) ~= "table" then saved.colors = {} end
    saved.colors[status] = {r,g,b}
    addon.RefreshQuestSlots()
end

function addon.GetBorderGlow()
    local saved = settings()
    local glow = saved and saved.glow
    if type(glow) ~= "number" or not (math.abs(glow) < math.huge) then return defaultGlow end
    return math.floor(math.min(100,math.max(0,glow))+0.5)
end

function addon.SetBorderGlow(value)
    if type(value) ~= "number" or not (math.abs(value) < math.huge) then return end
    settings(true).glow = math.floor(math.min(100,math.max(0,value))+0.5)
    addon.RefreshQuestSlots()
end

function addon.GetBorderBlink()
    local saved = settings()
    return saved ~= nil and saved.blink == true
end

function addon.SetBorderBlink(value)
    settings(true).blink = value == true
    addon.RefreshQuestSlots()
end

function addon.ResetBorderSettings()
    QuestfundDB.borderSettings = nil
    addon.RefreshQuestSlots()
end

local function syncAnimation(border)
    local layer,animation = border.layer,border.animation
    if border.blink and layer:IsVisible() then
        if not animation then
            animation = layer:CreateAnimationGroup()
            animation:SetLooping("BOUNCE")
            local fade = animation:CreateAnimation("Alpha")
            fade:SetFromAlpha(1)
            fade:SetToAlpha(0.42)
            fade:SetDuration(0.7)
            border.animation = animation
        end
        if not animation:IsPlaying() then animation:Play() end
    else
        if animation and animation:IsPlaying() then animation:Stop() end
        layer:SetAlpha(1)
    end
end

function addon.CreateQuestBorder(button)
    local icon = button.icon or button.Icon or button
    local layer = CreateFrame("Frame",nil,button)
    layer:SetAllPoints(button)
    layer:SetFrameLevel(button:GetFrameLevel()+1)
    layer:Hide()
    local glow = layer:CreateTexture(nil,"OVERLAY",nil,5)
    glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    glow:SetBlendMode("ADD")
    glow:SetDesaturated(true)
    glow:SetPoint("TOPLEFT",icon,"TOPLEFT",-10,10)
    glow:SetPoint("BOTTOMRIGHT",icon,"BOTTOMRIGHT",10,-10)
    local edges = {}
    for _, corner in ipairs({"TOP", "BOTTOM"}) do
        local edge = layer:CreateTexture(nil,"OVERLAY",nil,6)
        local offset = corner == "TOP" and -1 or 1
        edge:SetPoint(corner.."LEFT",icon,corner.."LEFT",1,offset)
        edge:SetPoint(corner.."RIGHT",icon,corner.."RIGHT",-1,offset)
        edge:SetHeight(2)
        edges[#edges+1] = edge
    end
    for _, side in ipairs({"LEFT", "RIGHT"}) do
        local edge = layer:CreateTexture(nil,"OVERLAY",nil,6)
        local offset = side == "LEFT" and 1 or -1
        edge:SetPoint("TOP"..side,icon,"TOP"..side,offset,-3)
        edge:SetPoint("BOTTOM"..side,icon,"BOTTOM"..side,offset,3)
        edge:SetWidth(2)
        edges[#edges+1] = edge
    end
    local border = {layer=layer,edges=edges,glow=glow}
    layer:SetScript("OnShow",function() syncAnimation(border) end)
    layer:SetScript("OnHide",function()
        local animation = border.animation
        if animation and animation:IsPlaying() then animation:Stop() end
        layer:SetAlpha(1)
    end)
    return border
end

function addon.UpdateQuestBorder(border,status)
    local visible = styles[status] ~= nil
    border.blink = visible and addon.GetBorderBlink()
    if visible then
        local r,g,b = addon.GetBorderColor(status)
        local strength = addon.GetBorderGlow()
        for _, edge in ipairs(border.edges) do edge:SetColorTexture(r,g,b,1) end
        border.glow:SetVertexColor(r,g,b)
        border.glow:SetAlpha(strength/100)
        border.glow:SetShown(strength>0)
    end
    border.layer:SetShown(visible)
    syncAnimation(border)
end

local function drawSlot(button, bag, slot)
    local row = enabled("slotBorders") and addon.GetSlotQuestInfo(bag,slot)
    local status = row and row.status
    local border = borders[button]
    if status and not border then
        border = addon.CreateQuestBorder(button)
        borders[button] = border
    end
    if border then addon.UpdateQuestBorder(border,status) end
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

    local r,g,b = addon.GetBorderColor(row.status)
    tooltip:AddLine(" ")
    tooltip:AddLine("Questfund · "..addon.GetStatusLabel(row.status),r,g,b,true)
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
        tooltip:AddLine(T("Keine verlässliche Questzuordnung verfügbar.","No confirmed quest association."),0.70,0.77,0.79,true)
        return
    end
    local firstTurnIn
    for i=1,math.min(3,#quests) do
        local id = quests[i]
        local text = addon.GetQuestItemTitle(id)
        if row.activeQuests[id] then text = T("Aktiv · %s","Active · %s"):format(text) end
        tooltip:AddLine(text,1,1,1,true)
        if repeatable[id] and not firstTurnIn then firstTurnIn = id end
    end
    if #quests > 3 then tooltip:AddLine(T("Weitere Quests · %d","More quests · %d"):format(#quests-3),0.70,0.77,0.79) end
    if not firstTurnIn then return end
    local amount = addon.TurnInAmount(row,firstTurnIn)
    if amount then tooltip:AddLine(T("%d Stück pro Abgabe","%d per turn-in"):format(amount),1,1,1,true) end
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
