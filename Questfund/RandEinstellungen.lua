local _, addon = ...
local T = addon.Text

local samples = {
    { "active", "Aktiv", "Active", "INV_Misc_Note_01" },
    { "inactive", "Inaktiv", "Inactive", "INV_Scroll_02" },
    { "starter", "Queststart", "Quest Starter", "INV_Misc_Book_09" },
    { "repeatable", "Wiederholbar", "Repeatable", "INV_Fabric_Runecloth" },
    { "unknown", "Unklar", "Unclear", "INV_Misc_QuestionMark" },
}

function addon.CreateBorderSettings(pane, fill, label, button, color)
    local function section(x,y,w,h,title)
        local frame=CreateFrame("Frame",nil,pane)
        frame:SetPoint("TOPLEFT",x,-y)
        frame:SetSize(w,h)
        fill(frame,color.panel)
        label(frame,18,17,w-36,title,"GameFontNormalLarge",color.mint)
        return frame
    end

    local colors=section(0,0,400,398,T("Randfarben","Border Colors"))
    local preview=section(416,0,386,155,T("Vorschau","Preview"))
    local effects=section(416,171,386,227,T("Effekte","Effects"))
    local refresh, picking
    local swatches, hexLabels, previewBorders = {}, {}, {}

    local function cancelPicker()
        local picker=ColorPickerFrame
        if picking and picker and picker:IsShown() and picker:GetExtraInfo()==picking then
            picking()
            picker:Hide()
        end
        picking=nil
    end

    local function pickColor(status)
        local picker=ColorPickerFrame
        if not (picker and picker.SetupColorPickerAndShow) then return end
        cancelPicker()
        local r,g,b=addon.GetBorderColor(status)
        local function update(red,green,blue)
            addon.SetBorderColor(status,red,green,blue)
            refresh()
        end
        picking=function() update(r,g,b) end
        picker:SetupColorPickerAndShow({r=r,g=g,b=b,hasOpacity=false,
            swatchFunc=function() update(picker:GetColorRGB()) end,
            cancelFunc=picking,extraInfo=picking,
        })
    end

    for i, sample in ipairs(samples) do
        local status, germanLabel, englishLabel, icon = unpack(sample)
        local style=addon.slotStyles[status]
        local y=54+(i-1)*61
        fill(colors,color.row,12,y,376,46)
        swatches[status]=fill(colors,style[2],24,y+12,22,22)
        label(colors,57,y+7,208,addon.GetStatusLabel(status),"GameFontHighlight")
        hexLabels[status]=label(colors,57,y+27,180,"",nil,color.muted)
        button(colors,263,y+8,113,30,T("Farbe wählen","Choose Color"),function() pickColor(status) end)

        local x=21+(i-1)*71
        local frame=CreateFrame("Frame",nil,preview)
        frame:SetPoint("TOPLEFT",x,-62)
        frame:SetSize(42,42)
        frame.icon=frame:CreateTexture(nil,"ARTWORK")
        frame.icon:SetAllPoints()
        frame.icon:SetTexture("Interface\\Icons\\"..icon)
        previewBorders[status]=addon.CreateQuestBorder(frame)
        local caption=label(preview,x-14,122,70,T(germanLabel,englishLabel),nil,color.muted)
        caption:SetJustifyH("CENTER")
    end

    button(colors,18,356,129,28,T("Standardwerte","Reset Defaults"),function()
        cancelPicker()
        addon.ResetBorderSettings()
        refresh()
    end)
    label(colors,160,365,222,T("Änderungen gelten sofort.","Changes apply immediately."),nil,color.muted)

    label(effects,18,54,200,T("Glow-Stärke","Glow Intensity"),"GameFontHighlight")
    local value=label(effects,280,54,88,"","GameFontHighlight",color.mint)
    value:SetJustifyH("RIGHT")
    local slider=CreateFrame("Slider",nil,effects)
    slider:SetPoint("TOPLEFT",18,-76)
    slider:SetSize(350,24)
    slider:SetOrientation("HORIZONTAL")
    slider:EnableMouse(true)
    slider:SetMinMaxValues(0,100)
    slider:SetValueStep(1)
    slider:SetObeyStepOnDrag(true)
    fill(slider,color.window,0,9,350,6)
    local thumb=slider:CreateTexture(nil,"OVERLAY")
    thumb:SetSize(12,21)
    thumb:SetColorTexture(unpack(color.mint))
    slider:SetThumbTexture(thumb)
    label(effects,18,107,80,"0 %",nil,color.muted)
    local maxLabel=label(effects,288,107,80,"100 %",nil,color.muted)
    maxLabel:SetJustifyH("RIGHT")
    local blink=button(effects,18,146,148,31,T("Blinken · Aus","Flash · Off"),function()
        addon.SetBorderBlink(not addon.GetBorderBlink())
        refresh()
    end)
    label(effects,18,193,350,T("Sanftes Pulsieren der Farbränder.","Gently pulses the borders."),nil,color.muted)

    local synchronizing
    slider:SetScript("OnValueChanged",function(_,amount)
        if synchronizing then return end
        addon.SetBorderGlow(amount)
        refresh()
    end)

    function refresh()
        for _, sample in ipairs(samples) do
            local status=sample[1]
            local r,g,b=addon.GetBorderColor(status)
            swatches[status]:SetColorTexture(r,g,b,1)
            hexLabels[status]:SetText(("#%02X%02X%02X"):format(math.floor(r*255+0.5),math.floor(g*255+0.5),math.floor(b*255+0.5)))
            addon.UpdateQuestBorder(previewBorders[status],status)
        end
        local amount=addon.GetBorderGlow()
        value:SetText(("%d %%"):format(amount))
        synchronizing=true
        slider:SetValue(amount)
        synchronizing=false
        local enabled=addon.GetBorderBlink()
        blink:SetText(enabled and T("Blinken · An","Flash · On") or T("Blinken · Aus","Flash · Off"))
        blink.bg:SetColorTexture(unpack(enabled and color.selected or color.row))
    end

    pane:HookScript("OnHide",cancelPicker)
    return refresh
end
