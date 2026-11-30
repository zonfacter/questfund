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

local slots = {}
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

local function accessibleRegion(region)
    if not readable(region) then return false end
    local kind = type(region)
    return kind=="userdata" or (kind=="table" and (not canaccesstable or canaccesstable(region)))
end

local function visible(frame)
    if not (accessibleRegion(frame) and frame.IsVisible)
        or (frame.IsForbidden and frame:IsForbidden()) then return false end
    local shown = frame:IsVisible()
    return readable(shown) and shown
end

local function pixelRect(region, waitForLayout)
    if not accessibleRegion(region)
        or (region.IsForbidden and region:IsForbidden()) then return end
    if waitForLayout and region.IsRectValid then
        local valid = region:IsRectValid()
        if not readable(valid) or not valid then return end
    end
    if region.GetScaledRect then
        local x,y,w,h = region:GetScaledRect()
        if finite(x) and finite(y) and finite(w) and finite(h) and w>0 and h>0 then return x,y,w,h end
    elseif region.GetRect and region.GetEffectiveScale then
        local x,y,w,h = region:GetRect()
        local scale = region:GetEffectiveScale()
        if finite(x) and finite(y) and finite(w) and finite(h) and w>0 and h>0 and finite(scale) and scale>0 then
            return x*scale,y*scale,w*scale,h*scale
        end
    end
end

local function screenRect(region, root, waitForLayout)
    local x,y,w,h = pixelRect(region,waitForLayout)
    if x then return (x-root.x)/root.scale,(y-root.y)/root.scale,w/root.scale,h/root.scale end
end

local function rootGeometry()
    local scale = UIParent:GetEffectiveScale()
    local x,y,w,h = pixelRect(UIParent)
    if x and finite(scale) and scale>0 then
        return {scale=scale,x=x,y=y,width=w/scale,height=h/scale}
    end
end

local function getSlot(bag,slot)
    if not (finite(bag) and finite(slot) and slot>0 and bag%1==0 and slot%1==0) then return end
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

local function disableMouse(frame)
    frame:EnableMouse(false)
    if frame.SetMouseClickEnabled then frame:SetMouseClickEnabled(false) end
    if frame.SetMouseMotionEnabled then frame:SetMouseMotionEnabled(false) end
end

local function borderAt(borders,index)
    if borders[index] then return borders[index] end
    if not overlay then
        overlay = CreateFrame("Frame","QuestfundSlotOverlay",UIParent)
        overlay:SetAllPoints(UIParent)
        disableMouse(overlay)
    end
    local frame = CreateFrame("Frame",nil,overlay)
    disableMouse(frame)
    local entry = {frame=frame,border=addon.CreateQuestBorder(frame)}
    disableMouse(entry.border.layer)
    borders[index] = entry
    return entry
end

local strata = {"BACKGROUND","LOW","MEDIUM","HIGH","DIALOG","FULLSCREEN","FULLSCREEN_DIALOG"}
local ranks = {WORLD=0}
for i, name in ipairs(strata) do ranks[name] = i end
ranks.TOOLTIP = #strata+1

local function strataRank(frame)
    if not frame then return 0 end
    local name = frame:GetFrameStrata()
    return readable(name) and ranks[name] or 0
end

local function drawSlot(entry,status,alpha,rank,x,y,w,h)
    -- Only position Questfund-owned frames. Blizzard item buttons are read-only sources.
    local frame = entry.frame
    if entry.rank~=rank then
        frame:SetFrameStrata(strata[rank])
        entry.border.layer:SetFrameStrata(strata[rank])
        entry.rank = rank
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
    if entry.status~=status or entry.revision~=revision then
        addon.UpdateQuestBorder(entry.border,status)
        entry.status,entry.revision = status,revision
    end
end

local function visitBlizzardSlots(visit)
    local function container(frame)
        if not (visible(frame) and accessibleTable(frame.Items)) then return end
        for _, button in ipairs(frame.Items) do
            if visible(button) then visit(button,button:GetBagID(),button:GetID(),frame) end
        end
    end
    -- Read frames and slots already laid out by WoW. The container utility and
    -- valid-item iterator can initialize Blizzard state when called.
    local combined = ContainerFrameCombinedBags
    container(combined)
    local frames = ContainerFrameContainer and ContainerFrameContainer.ContainerFrames
    if accessibleTable(frames) then
        for _, frame in ipairs(frames) do
            if not combined or not rawequal(frame,combined) then container(frame) end
        end
    end
    local panel = BankFrame and BankFrame.BankPanel
    if visible(panel) and panel.EnumerateValidItems then
        for button in panel:EnumerateValidItems() do
            if visible(button) then visit(button,button:GetBankTabID(),button:GetContainerSlotID(),BankFrame) end
        end
    end
end

local sources = {
    {key="blizzardBorders", visit=visitBlizzardSlots, borders={}},
    {key="bagnonBorders", visit=addon.VisitBagnonSlots, borders={}},
    {key="bagnonBankBorders", visit=addon.VisitBagnonSlots, borders={}},
}

local function slotRect(button,root)
    local bx,by,bw,bh = screenRect(button,root,true)
    if not bx then return end
    local icon = button.icon
    if not accessibleRegion(icon) then icon = button.Icon end
    local x,y,w,h = screenRect(icon,root,true)
    if x and x>=bx-2 and y>=by-2 and x+w<=bx+bw+2 and y+h<=by+bh+2 then return x,y,w,h end
    return bx,by,bw,bh
end

local function drawSource(source,root)
    local seen,eligible,placed,marked = 0,0,0,0
    local why,sample
    local function visit(button,bag,slot,window)
        seen = seen+1
        local row = getSlot(bag,slot)
        if not row then return end
        eligible = eligible+1
        local alpha = button:GetEffectiveAlpha()
        if not finite(alpha) or alpha<=0 then return end
        local x,y,w,h = slotRect(button,root)
        if not x then why="unavailable-slot-geometry"; return end
        if x+w<=0 or y+h<=0 or x>=root.width or y>=root.height then
            why="slot-off-screen"
            return
        end
        -- Bags and their artwork can be raised within a stratum as windows gain focus.
        local nativeRank = math.max(ranks.MEDIUM,strataRank(button),strataRank(window))
        local rank = math.min(nativeRank+1,#strata)
        placed = placed+1
        local entry = borderAt(source.borders,placed)
        drawSlot(entry,row.status,alpha,rank,x,y,w,h)
        local layer = entry.border.layer
        local lx,ly,lw,lh = screenRect(layer,root)
        local aligned = lx and math.abs(lx-x)<2 and math.abs(ly-y)<2
            and math.abs(lw-w)<2 and math.abs(lh-h)<2
        local actualAlpha = layer:GetEffectiveAlpha()
        local edge = entry.border.edges[1]
        local shown = aligned and finite(actualAlpha) and actualAlpha>0
            and visible(edge) and pixelRect(edge)
        if shown then marked = marked+1 else why="border-layout-unconfirmed" end
        if placed==1 then
            sample = {
                from=strata[nativeRank] or "TOOLTIP",to=layer:GetFrameStrata(),
                x=x,y=y,w=w,h=h,lx=lx,ly=ly,lw=lw,lh=lh,alpha=actualAlpha,
            }
        end
    end
    local status = source.visit(visit,source.key)
    why = why or status
    if not why and seen==0 then why="no-visible-slots" end
    if not why and eligible==0 then why="no-quest-items" end
    addon.SetDiagnosticStatus(source.key,seen,marked,why,sample)
    return placed
end

local function updateBorders(root)
    local master = enabled("slotBorders")
    for _, source in ipairs(sources) do
        local count,why = 0
        if not master then why="border-master-off"
        elseif not root then why="unavailable-ui-geometry"
        elseif not addon.IsFeatureEnabled(source.key) then why="disabled"
        else
            local ok,placed = addon.RunFeature(source.key,drawSource,source,root)
            if ok then count=placed else why="error" end
        end
        if why then addon.SetDiagnosticStatus(source.key,0,0,why) end
        for i=count+1,#source.borders do
            local entry = source.borders[i]
            entry.status = nil
            if entry.frame:IsShown() then
                entry.frame:Hide()
                syncAnimation(entry.border)
            end
        end
    end
end

local function hoveredSlot()
    if not visible(GameTooltip) or not GameTooltip.GetPrimaryTooltipInfo then return end
    local info = GameTooltip:GetPrimaryTooltipInfo()
    if readable(info) and info==nil then return nil,nil,nil,true end
    if not accessibleTable(info) or not readable(info.getterName) or info.getterName~="GetBagItem"
        or not readable(info.append) or info.append or not accessibleTable(info.getterArgs) then return end
    local bag,slot = info.getterArgs[1],info.getterArgs[2]
    local row = getSlot(bag,slot)
    if not row then return end
    local data = info.tooltipData
    if accessibleTable(data) and finite(data.id) and data.id>0 and data.id~=row.id then return end
    return row,bag,slot
end

local function hideTooltip()
    if companion and companion:IsShown() then companion:Hide() end
    displayed = nil
end

local function collectLine(lines,text,r,g,b,wrap)
    lines[#lines+1] = {text,r,g,b,wrap}
end

local function sameLines(first,second)
    if not first or #first~=#second then return false end
    for i, line in ipairs(first) do
        for field=1,5 do
            if line[field]~=second[i][field] then return false end
        end
    end
    return true
end

local function updateTooltip(root)
    local row,bag,slot,refreshing = hoveredSlot()
    local owner = (row or refreshing) and GameTooltip:GetOwner()
    if not accessibleRegion(owner) then owner = nil end
    local sameOwner = displayed and owner and rawequal(displayed.owner,owner)
    local now = GetTime()
    if not row then
        -- Blizzard replaces the tooltip data during a refresh of the same bag slot.
        if refreshing and sameOwner and visible(owner) and now-displayed.lastData<=0.25 then return true end
        hideTooltip()
        return
    end
    if not root then hideTooltip(); return end
    local x,y,w,h = screenRect(GameTooltip,root,true)
    if not x then
        if sameOwner and displayed.bag==bag and displayed.slot==slot and displayed.id==row.id then
            displayed.lastData = now
            return true
        end
        hideTooltip()
        return
    end
    if not companion then
        companion = CreateFrame("GameTooltip","QuestfundSlotTooltip",UIParent,"GameTooltipTemplate")
        companion:SetFrameStrata("TOOLTIP")
        companion:SetClampedToScreen(true)
        disableMouse(companion)
    end
    displayed = displayed or {}
    if not companion:IsOwned(UIParent) then
        companion:SetOwner(UIParent,"ANCHOR_NONE")
        displayed.lines,displayed.row = nil,nil
    end
    local changed
    if displayed.row~=row then
        local lines = {AddLine=collectLine}
        addon.AppendQuestTooltip(lines,row)
        if not sameLines(displayed.lines,lines) then
            companion:ClearLines()
            for _, line in ipairs(lines) do companion:AddLine(unpack(line,1,5)) end
            displayed.lines = lines
            changed = true
        end
        displayed.row = row
    end
    displayed.owner,displayed.bag,displayed.slot,displayed.id = owner,bag,slot,row.id
    displayed.lastData = now
    local point,left,bottom
    local width,height = companion:GetWidth(),companion:GetHeight()
    if x>=width+7 then
        point,left,bottom = "TOPRIGHT",x-7,y+h
    elseif x+w+width+7<=root.width then
        point,left,bottom = "TOPLEFT",x+w+7,y+h
    elseif y>=height+7 then
        point,left,bottom = "TOPLEFT",x,y-7
    else
        point,left,bottom = "BOTTOMLEFT",x,y+h+7
    end
    if displayed.point~=point or math.abs(left-displayed.left)>0.5 or math.abs(bottom-displayed.bottom)>0.5 then
        companion:ClearAllPoints()
        companion:SetPoint(point,UIParent,"BOTTOMLEFT",left,bottom)
        displayed.point,displayed.left,displayed.bottom = point,left,bottom
    end
    if changed or not companion:IsShown() then companion:Show() end
    return true
end

local function update()
    local root = rootGeometry()
    updateBorders(root)
    local ok,shown = addon.RunFeature("slotTooltips",updateTooltip,root)
    if not ok then hideTooltip() end
    addon.SetDiagnosticStatus("slotTooltips",nil,shown and 1 or 0)
end

function addon.RefreshSlotDecorations()
    if addon.UpdateSlotToggleLabels then addon.UpdateSlotToggleLabels() end
    addon.RefreshQuestSlots()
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
