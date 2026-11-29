local _, addon = ...
local T=addon.Text
local defaultAngle = math.rad(225)
local layer

function addon.GetMinimapLayer()
    if not layer and Minimap then
        -- Button collectors scan clickable minimap children. Keep our controls on their own layer.
        layer = CreateFrame("Frame",nil,Minimap)
        layer:SetAllPoints(Minimap)
    end
    return layer
end

local function radius()
    return Minimap:GetWidth()/2 + 12, Minimap:GetHeight()/2 + 12
end

local function createLauncher()
    local angle = QuestfundDB.minimapAngle
    if type(angle) ~= "number" or not (math.abs(angle) < math.huge) then angle = defaultAngle end

    local button = CreateFrame("Button","QuestfundMinimapButton",addon.GetMinimapLayer())
    button:SetSize(31,31)
    button:SetFrameLevel(Minimap:GetFrameLevel()+16)
    button:SetClampedToScreen(true)
    button:RegisterForClicks("LeftButtonUp")
    button:RegisterForDrag("LeftButton")

    local icon = button:CreateTexture(nil,"ARTWORK")
    icon:SetPoint("TOPLEFT",7,-5)
    icon:SetSize(20,20)
    icon:SetTexture(addon.launcherIcon)
    icon:SetTexCoord(0.07,0.93,0.07,0.93)
    local ring = button:CreateTexture(nil,"OVERLAY")
    ring:SetPoint("TOPLEFT",0,0)
    ring:SetSize(53,53)
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local function place()
        local width,height = radius()
        local x,y = math.cos(angle),math.sin(angle)
        if GetMinimapShape and GetMinimapShape()=="SQUARE" then
            local edge = math.max(math.abs(x),math.abs(y))
            x,y = x/edge,y/edge
        end
        button:ClearAllPoints()
        button:SetPoint("CENTER",Minimap,"CENTER",x*width,y*height)
    end

    local function drag()
        local cx,cy = Minimap:GetCenter()
        local scale = Minimap:GetEffectiveScale()
        if not cx or not cy or not scale or scale <= 0 then return end
        local px,py = GetCursorPosition()
        local width,height = radius()
        local x,y = (px/scale-cx)/width,(py/scale-cy)/height
        if x==0 and y==0 then return end
        angle = math.atan2(y,x)
        place()
    end

    local dragging, dragged
    local function finishDrag(self)
        if not dragging then return end
        dragging = false
        self:SetScript("OnUpdate",nil)
        self:UnlockHighlight()
        QuestfundDB.minimapAngle = angle
    end

    button:SetScript("OnMouseDown",function() dragged = false end)
    button:SetScript("OnClick",function()
        if not dragged then addon.ToggleWindow() end
        dragged = false
    end)
    button:SetScript("OnDragStart",function(self)
        dragging,dragged = true,true
        self:LockHighlight()
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        self:SetScript("OnUpdate",drag)
        drag()
    end)
    button:SetScript("OnDragStop",function(self)
        if dragging then drag() end
        finishDrag(self)
    end)
    button:SetScript("OnEnter",function(self)
        if dragging then return end
        GameTooltip:SetOwner(self,"ANCHOR_LEFT")
        GameTooltip:AddLine("Questfund")
        GameTooltip:AddLine(T("Linksklick · Fenster öffnen oder schließen","Left-click · Open or close Questfund"),1,1,1)
        GameTooltip:AddLine(T("Ziehen · Symbol am Minimap-Rand verschieben","Drag · Move the icon along the minimap edge"),1,1,1)
        GameTooltip:Show()
    end)
    local function hideTooltip(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end
    button:SetScript("OnLeave",hideTooltip)
    button:SetScript("OnHide",function(self)
        finishDrag(self)
        hideTooltip(self)
    end)
    button:SetScript("OnShow",place)
    Minimap:HookScript("OnSizeChanged",place)
    place()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent",function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    if Minimap then createLauncher() end
end)
