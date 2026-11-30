local name, addon = ...
local T = addon.Text
local features = {
    {"blizzardBorders", "WoW-Taschen und Bank", "WoW bags and bank"},
    {"bagnonBorders", "Bagnon-Taschen", "Bagnon bags"},
    {"bagnonBankBorders", "BagnonBank", "BagnonBank"},
    {"slotTooltips", "Tooltip-Karte", "Tooltip card"},
}
local known, suspended, measurements = {}, {}, {}
for _, feature in ipairs(features) do known[feature[1]] = true end
local current, panel
local maxReports, maxFrames = 16, 5

local function database()
    if type(QuestfundDB) ~= "table" then QuestfundDB = {} end
    return QuestfundDB
end

local function preferred(key)
    return type(QuestfundDB) ~= "table" or QuestfundDB[key] ~= false
end

function addon.IsFeatureEnabled(key)
    return known[key] and preferred(key) and not suspended[key]
end

local function refreshDecorations()
    if addon.RefreshSlotDecorations then addon.RefreshSlotDecorations() end
end

function addon.SetFeatureEnabled(key, enabled)
    if not known[key] then return end
    database()[key] = not not enabled
    refreshDecorations()
end

function addon.ResetDiagnosticFeatures()
    for key in pairs(suspended) do suspended[key] = nil end
    refreshDecorations()
end

local function count(value)
    if type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value >= 0 and value < math.huge then
        return math.floor(value)
    end
end

local function token(value, maxLength)
    if type(value) == "string" and not (issecretvalue and issecretvalue(value))
        and #value <= maxLength and value:match("^[%w_%.:%(%)%-]+$") then
        return value
    end
end

function addon.SetDiagnosticStatus(key, visible, marked, why, sample)
    if known[key] then
        local m = measurements[key] or {}
        m.visible, m.marked, m.why = count(visible), count(marked), token(why,40)
        m.sample = sample
        measurements[key] = m
    end
end

local function metadata(addonName)
    local getMetadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    return getMetadata and token(getMetadata(addonName,"Version"),60)
end

local function log(create)
    local records = type(QuestfundDB) == "table" and QuestfundDB.diagnosticLog
    if type(records) == "table" then return records end
    if create then
        records = {}
        database().diagnosticLog = records
        return records
    end
end

local function record(kind, key, detail, source)
    if not preferred("diagnosticTracing") then return end
    local records = log(true)
    local entry = {kind=kind, feature=key, detail=detail, source=source, at=time(), times=1, version=metadata(name) or "?"}
    for i=#records,math.max(1,#records-maxReports+1),-1 do
        local old = records[i]
        if type(old) == "table" and old.kind == kind and old.feature == key
            and old.detail == detail and old.source == source and old.version == entry.version then
            entry.times = math.min(100000,(count(old.times) or 1)+1)
            table.remove(records,i)
            break
        end
    end
    records[#records+1] = entry
    while #records > maxReports do table.remove(records,1) end
end

local trackedFiles = {
    Diagnose=true, Fenster=true, Inventar=true, InventarMarkierung=true,
    BagnonAnzeige=true, QuestTooltip=true, Questorte=true, Sprache=true,
}
local function traceLines(message, stack)
    local lines, seen = {}, {}
    local function collect(value)
        if type(value) ~= "string" or (issecretvalue and issecretvalue(value)) then return end
        for file, line in ("/"..value):gmatch("[/\\]Questfund[/\\]([%w_]+)%.lua:(%d+)") do
            if #lines == maxFrames then return end
            if trackedFiles[file] and #line <= 6 then
                local point = file..".lua:"..line
                if not seen[point] then
                    lines[#lines+1], seen[point] = point, true
                end
            end
        end
    end
    collect(message)
    collect(stack)
    return table.concat(lines,", ")
end

local errorKinds = {
    {"secret", "Secret value"},
    {"attempt to index", "Cannot index value"},
    {"attempt to call", "Cannot call function"},
    {"attempt to compare", "Cannot compare values"},
    {"attempt to perform arithmetic", "Cannot perform arithmetic"},
    {"bad argument", "Invalid argument"},
    {"script ran too long", "Script ran too long"},
}
local function describeError(message)
    local description = "Lua error"
    if type(message) == "string" and not (issecretvalue and issecretvalue(message)) then
        local text = message:lower()
        for _, entry in ipairs(errorKinds) do
            if text:find(entry[1],1,true) then description=entry[2]; break end
        end
    end
    local stack = debugstack and debugstack(2,12,0)
    return {detail=description, source=traceLines(message,stack)}
end

local function finishFeature(key, previous, ok, ...)
    current = previous
    if not ok then
        suspended[key] = true
        local err = ...
        if type(err) ~= "table" then err = nil end
        record("LUA",key,err and err.detail or "Lua error",err and err.source)
    end
    if suspended[key] then return false end
    return ok,...
end

function addon.RunFeature(key, fn, ...)
    if not addon.IsFeatureEnabled(key) then return false end
    local previous = current
    current = key
    local argumentCount = select("#",...)
    if argumentCount == 0 then return finishFeature(key,previous,xpcall(fn,describeError)) end
    local arguments = {...}
    return finishFeature(key,previous,xpcall(function()
        return fn(unpack(arguments,1,argumentCount))
    end,describeError))
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_ACTION_BLOCKED")
events:RegisterEvent("ADDON_ACTION_FORBIDDEN")
local protectedActions = {
    UNKNOWN=true, UseContainerItem=true, ["C_Container.UseContainerItem"]=true,
    PickupContainerItem=true, ["C_Container.PickupContainerItem"]=true,
    UseInventoryItem=true, ["C_Item.UseItemByName"]=true, ContainerFrameItemButton_OnClick=true,
    SetPoint=true, ClearAllPoints=true, Show=true, Hide=true, SetAttribute=true,
}
local function protectedAction(value)
    local action = token(value,100)
    action = action and action:gsub("%(%)$","")
    if action == "UNKNOWN" then return "UNKNOWN()" end
    return protectedActions[action] and action or "Other protected action"
end
events:SetScript("OnEvent",function(_,event,origin,action)
    if origin ~= name then return end
    if current then suspended[current] = true end
    record(event,current,protectedAction(action),nil)
end)

local function state(key)
    if not preferred(key) then return "off" end
    if suspended[key] then return "paused after error" end
    return "on"
end

local function formatMeasurement(key)
    local m = measurements[key]
    if not m then return end
    return ("%s visible, %s marked%s"):format(m.visible or "-",m.marked or "-",
        m.why and " ("..m.why..")" or "")
end

local function displayMetric(value)
    if type(value) == "number" and not (issecretvalue and issecretvalue(value)) and math.abs(value)<math.huge then
        return ("%.1f"):format(value)
    end
    return "-"
end

local function sampleLine(key)
    local sample = (measurements[key] or {}).sample
    if not sample then return end
    local function rect(x,y,w,h)
        return ("%s,%s %sx%s"):format(displayMetric(x),displayMetric(y),displayMetric(w),displayMetric(h))
    end
    return ("  Slot %s / border %s / %s -> %s / alpha %s"):format(
        rect(sample.x,sample.y,sample.w,sample.h),rect(sample.lx,sample.ly,sample.lw,sample.lh),
        token(sample.from,24) or "-",token(sample.to,24) or "-",displayMetric(sample.alpha))
end

local function reportTrace(recorded)
    if type(recorded) ~= "string" then return "" end
    local lines = {}
    for file, line in recorded:gmatch("([%w_]+)%.lua:(%d+)") do
        if trackedFiles[file] and #line <= 6 then
            lines[#lines+1] = file..".lua:"..line
            if #lines == maxFrames then break end
        end
    end
    return #lines > 0 and " @ "..table.concat(lines,", ") or ""
end

function addon.GetDiagnosticReport()
    local patch, build, _, interface
    if GetBuildInfo then patch,build,_,interface = GetBuildInfo() end
    local bankVersion = metadata("Bagnon_Bank") or metadata("BagnonBank") or "?"
    local output = {
        "Questfund "..(metadata(name) or "?").." diagnostics",
        ("WoW %s / build %s / interface %s"):format(token(patch,20) or "?",token(build,20) or "?",count(interface) or "?"),
        "Bagnon "..(metadata("Bagnon") or "?").." / BagnonBank "..bankVersion.." / BagBrother "..(metadata("BagBrother") or "?"),
        "Borders master switch: "..(preferred("slotBorders") and "on" or "off"),
    }
    for _, feature in ipairs(features) do
        local key = feature[1]
        local measurement = formatMeasurement(key)
        output[#output+1] = feature[3]..": "..state(key)..(measurement and " / "..measurement or "")
        local sample = sampleLine(key)
        if sample then output[#output+1] = sample end
    end
    output[#output+1] = ""
    output[#output+1] = "Local error tracing: "..(preferred("diagnosticTracing") and "on" or "off")
    local records = log(false) or {}
    local recordCount = #output
    for i=#records,math.max(1,#records-maxReports+1),-1 do
        local entry = records[i]
        if type(entry) == "table" and (entry.kind == "LUA" or entry.kind == "ADDON_ACTION_BLOCKED"
            or entry.kind == "ADDON_ACTION_FORBIDDEN") then
            local stamp = count(entry.at)
            stamp = stamp and stamp < 253402300800 and date("!%Y-%m-%d %H:%M:%SZ",stamp) or "-"
            local detail = "Lua error"
            if entry.kind == "LUA" then
                for _, entryKind in ipairs(errorKinds) do
                    if entryKind[2] == entry.detail then detail=entryKind[2]; break end
                end
            else
                detail = protectedAction(entry.detail)
            end
            local feature = known[entry.feature] and entry.feature or "unattributed"
            output[#output+1] = ("%s [%s, %s] %s: %s%s (x%d)"):format(stamp,token(entry.version,60) or "?",feature,entry.kind,detail,
                reportTrace(entry.source),math.min(100000,count(entry.times) or 1))
        end
    end
    if #output == recordCount then output[#output+1] = "No Questfund errors recorded." end
    return table.concat(output,"\n")
end

local color = {
    window={0.068,0.091,0.105,1}, panel={0.095,0.132,0.149,1},
    row={0.114,0.154,0.172,1}, active={0.16,0.34,0.29,1}, mint={0.54,0.89,0.74,1},
}
local function fill(frame, tint)
    local texture = frame:CreateTexture(nil,"BACKGROUND")
    texture:SetAllPoints()
    texture:SetColorTexture(unpack(tint))
    return texture
end

local function label(frame, x, y, width, text, font, tint)
    local title = frame:CreateFontString(nil,"OVERLAY",font or "GameFontHighlightSmall")
    title:SetPoint("TOPLEFT",x,-y)
    title:SetWidth(width)
    title:SetJustifyH("LEFT")
    if tint then title:SetTextColor(unpack(tint)) end
    title:SetText(text)
    return title
end

local function button(frame, x, y, width, text, callback)
    local control = CreateFrame("Button",nil,frame)
    control:SetPoint("TOPLEFT",x,-y)
    control:SetSize(width,26)
    control:SetNormalFontObject(GameFontHighlightSmall)
    control:SetFontString(control:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"))
    control:GetFontString():SetAllPoints()
    control:SetText(text)
    control.background = fill(control,color.row)
    local highlight = control:CreateTexture(nil,"HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(0.54,0.89,0.74,0.15)
    control:SetHighlightTexture(highlight)
    control:SetScript("OnClick",callback)
    return control
end

local function build()
    local frame = CreateFrame("Frame","QuestfundDiagnose",UIParent)
    frame:SetPoint("CENTER")
    frame:SetSize(632,459)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:Hide()
    fill(frame,color.window)
    table.insert(UISpecialFrames,frame:GetName())

    local grip = CreateFrame("Frame",nil,frame)
    grip:SetPoint("TOPLEFT",0,0)
    grip:SetSize(572,42)
    grip:EnableMouse(true)
    grip:RegisterForDrag("LeftButton")
    grip:SetScript("OnDragStart",function() frame:StartMoving() end)
    grip:SetScript("OnDragStop",function() frame:StopMovingOrSizing() end)
    label(grip,16,13,535,T("Questfund · Diagnose","Questfund · Diagnostics"),"GameFontNormalLarge",color.mint)
    button(frame,589,9,27,"×",function() frame:Hide() end)

    local refresh, reportText
    local toggles, statuses = {}, {}
    for i, feature in ipairs(features) do
        local key, german, english = unpack(feature)
        local y = 44+(i-1)*32
        label(frame,16,y+7,216,T(german,english))
        statuses[key] = label(frame,246,y+7,220,"")
        toggles[key] = button(frame,474,y,142,"",function()
            addon.SetFeatureEnabled(key,not preferred(key))
            refresh()
        end)
    end

    local tracing = button(frame,16,177,200,"",function()
        database().diagnosticTracing = not preferred("diagnosticTracing")
        refresh()
    end)
    button(frame,224,177,230,T("Pausierte Funktionen neu starten","Retry paused features"),function()
        addon.ResetDiagnosticFeatures()
        refresh()
    end)
    label(frame,16,216,600,T("Der Bericht bleibt lokal. Zum Weitergeben den Text auswählen und mit Strg+C kopieren.",
        "The report stays local. Select the text and press Ctrl+C to share it."))

    local scroll = CreateFrame("ScrollFrame",nil,frame,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",16,-239)
    scroll:SetSize(576,174)
    fill(scroll,color.panel)
    local report = CreateFrame("EditBox",nil,scroll)
    report:SetWidth(572)
    report:SetMultiLine(true)
    report:SetMaxLetters(0)
    report:SetFontObject(GameFontHighlightSmall)
    report:SetTextInsets(7,7,5,5)
    report:SetAutoFocus(false)
    report:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    report:SetScript("OnTextChanged",function(self,userInput)
        if userInput then self:SetText(reportText); self:HighlightText() end
    end)
    scroll:SetScrollChild(report)

    button(frame,16,421,196,T("Bericht aktualisieren","Refresh report"),function() refresh() end)
    button(frame,226,421,229,T("Fehlerbericht auswählen","Select report"),function()
        refresh()
        report:SetFocus()
        report:HighlightText()
    end)
    function refresh()
        for _, feature in ipairs(features) do
            local key = feature[1]
            local setting = preferred(key)
            local status = suspended[key] and T("Nach Fehler pausiert","Paused after error")
            local m = measurements[key]
            if setting and not status and m and m.visible then
                status = T("%d sichtbar · %d markiert","%d visible · %d marked"):format(m.visible,m.marked or 0)
            end
            statuses[key]:SetText(setting and (status or "") or "")
            toggles[key]:SetText(setting and T("An · ausschalten","On · turn off") or T("Aus · einschalten","Off · turn on"))
            toggles[key].background:SetColorTexture(unpack(setting and color.active or color.row))
        end
        local collecting = preferred("diagnosticTracing")
        tracing:SetText(collecting and T("Fehlerprotokoll · An","Error tracing · On") or T("Fehlerprotokoll · Aus","Error tracing · Off"))
        tracing.background:SetColorTexture(unpack(collecting and color.active or color.row))
        reportText = addon.GetDiagnosticReport()
        report:SetText(reportText)
        report:SetCursorPosition(0)
        scroll:SetVerticalScroll(0)
    end
    frame:SetScript("OnShow",function()
        if frame.Raise then frame:Raise() end
        refresh()
    end)
    frame:SetScript("OnHide",function() report:ClearFocus() end)
    return frame
end

function addon.ToggleDiagnostics()
    panel = panel or build()
    panel:SetShown(not panel:IsShown())
end
