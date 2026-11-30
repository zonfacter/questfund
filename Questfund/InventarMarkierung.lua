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

local borders, slots = {}, {}
local overlay, companion, displayed
local pending, revision = false, 0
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

local function readable(value)
    return not (issecretvalue and issecretvalue(value))
end

local function finite(value)
    return readable(value) and type(value) == "number" and math.abs(value) < math.huge
end

local function accessibleTable(value)
    return readable(value) and type(value) == "table" and (not canaccesstable or canaccesstable(value))
end

local function visible(frame)
    return readable(frame) and frame and (not frame.IsForbidden or not frame:IsForbidden()) and frame:IsVisible()
end

local function screenRect(region, frame)
    if not (region and region.GetRect) or (region.IsForbidden and region:IsForbidden()) then return end
    local x,y,w,h = region:GetRect()
    local scale = frame:GetEffectiveScale()
    local parentScale = UIParent:GetEffectiveScale()
    if not (finite(x) and finite(y) and finite(w) and finite(h) and w>0 and h>0
        and finite(scale) and finite(parentScale) and scale>0 and parentScale>0) then return end
    local ratio = scale/parentScale
    return x*ratio,y*ratio,w*ratio,h*ratio
end

local function getSlot(bag,slot)
    if not (finite(bag) and finite(slot) and slot>0) then return end
    local bagSlots = slots[bag]
    if not bagSlots then
        bagSlots = {}
        slots[bag] = bagSlots
    end
    if bagSlots[slot] == nil then
        bagSlots[slot] = addon.GetSlotQuestInfo(bag,slot) or false
    end
    return bagSlots[slot]
end

local function borderAt(index)
    if borders[index] then return borders[index] end
    if not overlay then
        overlay = CreateFrame("Frame","QuestfundSlotOverlay",UIParent)
        overlay:SetAllPoints(UIParent)
        overlay:EnableMouse(false)
    end
    local frame = CreateFrame("Frame",nil,overlay)
    frame:EnableMouse(false)
    local entry = {frame=frame,border=addon.CreateQuestBorder(frame)}
    borders[index] = entry
    return entry
end

local function drawSlot(index,button,bag,slot)
    local row = getSlot(bag,slot)
    if not row then return index end
    local alpha = button:GetEffectiveAlpha()
    if not finite(alpha) or alpha<=0 then return index end
    local icon = button.icon or button.Icon or button
    local x,y,w,h = screenRect(icon,button)
    if not x then return index end

    -- Only position Questfund-owned frames. Blizzard item buttons are read-only sources.
    local entry = borderAt(index+1)
    local frame = entry.frame
    local strata,level = button:GetFrameStrata(),button:GetFrameLevel()
    if entry.strata~=strata or entry.level~=level then
        frame:SetFrameStrata(strata)
        frame:SetFrameLevel(level+1)
        entry.border.layer:SetFrameLevel(level+2)
        entry.strata,entry.level = strata,level
    end
    if entry.x~=x or entry.y~=y then
        frame:ClearAllPoints()
        frame:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",x,y)
        entry.x,entry.y = x,y
    end
    if entry.w~=w or entry.h~=h then
        frame:SetSize(w,h)
        entry.w,entry.h = w,h
    end
    if entry.alpha~=alpha then
        frame:SetAlpha(alpha)
        entry.alpha = alpha
    end
    frame:Show()
    if entry.status~=row.status or entry.revision~=revision then
        addon.UpdateQuestBorder(entry.border,row.status)
        entry.status,entry.revision = row.status,revision
    end
    return index+1
end

local function updateBorders()
    local count = 0
    if enabled("slotBorders") then
        if ContainerFrameUtil_EnumerateContainerFrames then
            for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do
                if visible(frame) and frame.EnumerateValidItems then
                    for _, button in frame:EnumerateValidItems() do
                        if visible(button) then count=drawSlot(count,button,button:GetBagID(),button:GetID()) end
                    end
                end
            end
        end
        local panel = BankFrame and BankFrame.BankPanel
        if visible(panel) and panel.EnumerateValidItems then
            for button in panel:EnumerateValidItems() do
                if visible(button) then count=drawSlot(count,button,button:GetBankTabID(),button:GetContainerSlotID()) end
            end
        end
    end
    for i=count+1,#borders do
        local entry = borders[i]
        if entry.status then
            entry.status = nil
            addon.UpdateQuestBorder(entry.border,nil)
            entry.frame:Hide()
        end
    end
end

local function hoveredSlot()
    if not enabled("slotTooltips") or not visible(GameTooltip) or not GameTooltip.GetPrimaryTooltipInfo then return end
    local info = GameTooltip:GetPrimaryTooltipInfo()
    if not accessibleTable(info) or not readable(info.getterName) or info.getterName~="GetBagItem"
        or not readable(info.append) or info.append or not accessibleTable(info.getterArgs) then return end
    local bag,slot = info.getterArgs[1],info.getterArgs[2]
    local row = getSlot(bag,slot)
    if not row then return end
    local data = info.tooltipData
    if accessibleTable(data) and finite(data.id) and data.id>0 and data.id~=row.id then return end
    return row
end

local function updateTooltip()
    local row = hoveredSlot()
    local x,y,w,h
    if row then x,y,w,h = screenRect(GameTooltip,GameTooltip) end
    if not x then
        if companion then companion:Hide() end
        displayed = nil
        return
    end
    if not companion then
        companion = CreateFrame("GameTooltip","QuestfundSlotTooltip",UIParent,"GameTooltipTemplate")
        companion:SetFrameStrata("TOOLTIP")
        companion:SetClampedToScreen(true)
        companion:EnableMouse(false)
    end
    if displayed~=row then
        companion:SetOwner(UIParent,"ANCHOR_NONE")
        companion:ClearLines()
        addon.AppendQuestTooltip(companion,row)
        companion:Show()
        displayed = row
    end
    companion:ClearAllPoints()
    if x>=companion:GetWidth()+7 then
        companion:SetPoint("TOPRIGHT",UIParent,"BOTTOMLEFT",x-7,y+h)
    elseif x+w+companion:GetWidth()+7<=UIParent:GetWidth() then
        companion:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x+w+7,y+h)
    elseif y>=companion:GetHeight()+7 then
        companion:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x,y-7)
    else
        companion:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",x,y+h+7)
    end
end

local function update()
    updateBorders()
    updateTooltip()
end

function addon.RefreshQuestSlots()
    if pending then return end
    pending = true
    C_Timer.After(0,function()
        pending = false
        slots = {}
        revision = revision+1
        update()
    end)
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_ENTERING_WORLD","BAG_UPDATE","BAG_UPDATE_DELAYED",
    "BANKFRAME_OPENED","BANKFRAME_CLOSED","QUEST_LOG_UPDATE","QUEST_DATA_LOAD_RESULT","GET_ITEM_INFO_RECEIVED"}) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent",addon.RefreshQuestSlots)
local elapsed = 0
events:SetScript("OnUpdate",function(_,delta)
    elapsed = elapsed+delta
    if elapsed < 0.12 then return end
    elapsed = 0
    update()
end)
