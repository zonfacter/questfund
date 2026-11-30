local _, addon = ...
local T = addon.Text

local statusBadges = {
    active = {"INV_Misc_Note_01",0.51,0.96,0.74},
    inactive = {"INV_Scroll_02",1,0.78,0.52},
    starter = {"INV_Misc_Book_09",0.87,0.78,1},
    repeatable = {"INV_Fabric_Runecloth",0.60,0.83,1},
    unknown = {"INV_Misc_QuestionMark",0.82,0.87,0.90},
}
local muted = {0.72,0.80,0.83}
local complete = {0.60,0.94,0.75}
local missing = {1,0.79,0.57}

local function safeText(value)
    if type(value) ~= "string" or (issecretvalue and issecretvalue(value)) then return end
    return (value:gsub("|","||"))
end

local function bagCount(itemID)
    if not (C_Item and C_Item.GetItemCount) then return end
    local ok,count = pcall(C_Item.GetItemCount,itemID,false,false,false,false)
    if ok and type(count) == "number" and not (issecretvalue and issecretvalue(count))
        and count >= 0 and count < math.huge then
        return count
    end
end

local function addTurnIn(tooltip,row,questID)
    local needed,live = addon.TurnInAmount(row,questID)
    if needed and needed > 0 then
        local source = live and T("Questlog","Quest log") or T("Referenzwert","Reference")
        tooltip:AddLine(T("%d Stück pro Abgabe · %s","%d per turn-in · %s"):format(needed,source),1,1,1,true)
        local have = bagCount(row.id)
        if have then
            local shortage = math.max(0,needed-have)
            local summary = T("%d / %d in den Taschen","%d / %d in bags"):format(have,needed)
            if shortage > 0 then
                summary = summary..T(" · %d fehlen"," · %d missing"):format(shortage)
            end
            local color = shortage > 0 and missing or complete
            tooltip:AddLine(summary,color[1],color[2],color[3],true)
        end
    end

    local target = addon.TurnInTargets(questID)[1]
    if not target then return end
    local place = {target=target,stage=3,point=target[4][1]}
    local label = safeText(addon.DestinationLabel(place))
    if not label then return end
    if place.point then
        local destination = addon.Destination(place,questID)
        local zone,coords = safeText(destination.zone),safeText(destination.coords)
        if zone and zone ~= "" then label = label.." · "..zone end
        if coords and coords ~= "" then label = label.." ("..coords..")" end
    end
    tooltip:AddLine(label,0.88,0.94,0.96,true)
end

function addon.AppendQuestTooltip(tooltip,row)
    local badge = statusBadges[row.status]
    if not badge then return end
    local icon = "|TInterface\\Icons\\"..badge[1]..":15:15:0:0|t"
    tooltip:AddLine(icon.." Questfund · "..addon.GetStatusLabel(row.status),badge[2],badge[3],badge[4],true)

    local quests,repeatable = {},{}
    for _,id in ipairs(row.repeats) do repeatable[id] = true end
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
        local info = row.status == "active"
            and T("Questname derzeit nicht verfügbar.","Quest name currently unavailable.")
            or T("Keine verlässliche Questzuordnung verfügbar.","No confirmed quest association.")
        tooltip:AddLine(info,muted[1],muted[2],muted[3],true)
        return
    end

    local turnIn
    for i=1,math.min(3,#quests) do
        local id = quests[i]
        local title = safeText(addon.GetQuestItemTitle(id)) or ("Quest #"..id)
        if row.activeQuests[id] then title = T("Aktiv · %s","Active · %s"):format(title) end
        tooltip:AddLine(title,1,1,1,true)
        if repeatable[id] and not turnIn then turnIn = id end
    end
    if #quests > 3 then
        tooltip:AddLine(T("Weitere Quests · %d","More quests · %d"):format(#quests-3),muted[1],muted[2],muted[3],true)
    end
    if turnIn then addTurnIn(tooltip,row,turnIn) end
end
