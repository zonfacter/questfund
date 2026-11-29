local _, addon = ...
local T = addon.Text
local container, questLog = C_Container, C_QuestLog
local bankOpen, bankReadable = false, false
local slotQuestContext

local function plain(value)
    return not (issecretvalue and issecretvalue(value))
end

local function number(value)
    return plain(value) and type(value) == "number" and value >= 0 and value < math.huge
end

local function stringValue(value)
    if plain(value) and type(value) == "string" then return value end
end

local function read(fn, ...)
    if not fn then return end
    local ok, result = pcall(fn, ...)
    if ok and plain(result) then return result end
end

local ids = Enum and Enum.BagIndex or {}
local bags, bank = {0}, {ids.Bank or -1}
for i = 1, NUM_BAG_SLOTS or 4 do bags[#bags+1] = i end
if ids.ReagentBag then bags[#bags+1] = ids.ReagentBag end
for i = 0, (NUM_BANKBAGSLOTS or 7)-1 do
    bank[#bank+1] = (ids.BankBag_1 or ((ids.ReagentBag or 4)+1))+i
end
if ids.Reagentbank or ids.ReagentBank then bank[#bank+1] = ids.Reagentbank or ids.ReagentBank end

function addon.Place(bag)
    if bag == 0 then return T("Rucksack","Backpack") end
    if bag == (ids.Bank or -1) then return T("Bankfach","Bank") end
    if bag == ids.ReagentBag then return T("Reagenzientasche","Reagent bag") end
    if bag == (ids.Reagentbank or ids.ReagentBank) then return T("Reagenzienbank","Reagent bank") end
    if bag <= (NUM_BAG_SLOTS or 4) then return T("Tasche %d","Bag %d"):format(bag) end
    return T("Banktasche %d","Bank bag %d"):format(bag-(ids.BankBag_1 or ((ids.ReagentBag or 4)+1))+1)
end

local function readSlot(bag, slot, ignoreActive)
    local item = read(container.GetContainerItemInfo, bag, slot)
    if type(item) ~= "table" or (canaccesstable and not canaccesstable(item))
        or not number(item.itemID) or item.itemID == 0 then return end

    local quest = read(container.GetContainerItemQuestInfo, bag, slot)
    local id, marked, active
    if type(quest) == "table" and (not canaccesstable or canaccesstable(quest)) then
        id = number(quest.questID) and quest.questID > 0 and quest.questID or nil
        marked = plain(quest.isQuestItem) and quest.isQuestItem == true
        active = not ignoreActive and plain(quest.isActive) and quest.isActive == true
    end
    local itemID = item.itemID
    if addon.itemQuests[itemID] or addon.questItems[itemID] or marked or id or active then
        return {
            item=itemID, bag=bag, slot=slot, count=number(item.stackCount) and item.stackCount or 1,
            id=id, marked=marked, active=active, link=stringValue(item.hyperlink),
            name=stringValue(item.itemName), icon=number(item.iconFileID) and item.iconFileID or nil,
        }
    end
end

local function scan(containers, isBank)
    local records, slots = {}, 0
    for _, bag in ipairs(containers) do
        local size = read(container.GetContainerNumSlots, bag)
        if number(size) then
            slots = slots+size
            for slot = 1, size do
                -- Do not persist native activity in bank snapshots across quest log changes.
                local item = readSlot(bag, slot, isBank)
                if item then records[#records+1] = item end
            end
        end
    end
    return records, slots
end

local function readBank()
    local records, slots = scan(bank, true)
    bankReadable = slots > 0
    if bankReadable then
        QuestfundDB.bank = {items=records, time=time()}
    end
end

local function activeQuests()
    local active = {}
    for i = 1, read(questLog.GetNumQuestLogEntries) or 0 do
        local info = read(questLog.GetInfo, i)
        if type(info) == "table" and (not canaccesstable or canaccesstable(info))
            and number(info.questID) and plain(info.isHeader) and not info.isHeader then
            active[info.questID] = stringValue(info.title) or true
        end
    end
    return active
end

local function allowed(mask, id, maximum)
    return not id or id < 1 or id > maximum or mask == 0 or math.floor(mask/2^(id-1))%2 == 1
end

local function playerSide()
    local faction = read(UnitFactionGroup,"player")
    if faction=="Alliance" then return 1 end
    if faction=="Horde" then return 2 end
end

local function matchesSide(mask, side)
    return mask==3 or (side~=nil and mask==side)
end

local function turnInAllowed(turnIn, side)
    if not matchesSide(turnIn.side,side) then return false end
    if #turnIn.targets==0 then return true end
    for _, target in ipairs(turnIn.targets) do
        if matchesSide(target[6],side) then return true end
    end
    return false
end

local function contactStageAllowed(contacts, side)
    for _, ref in ipairs(contacts) do
        local target=addon.questEntities[ref[1]][ref[2]]
        if not target or target[6]==0 or matchesSide(target[6],side) then return true end
    end
    return #contacts==0
end

local function questAllowed(questID, onQuest, side, race, class)
    local route,meta=addon.questRoutes[questID],addon.questMeta[questID]
    if route and (not matchesSide(route[1],side) or not contactStageAllowed(route[3],side)
        or not contactStageAllowed(route[5],side)) then return false end
    return onQuest or not meta or (allowed(meta[2],race,8) and allowed(meta[3],class,11))
end

function addon.QuestAllowed(questID, onQuest)
    local _, _, race=UnitRace("player")
    local _, _, class=UnitClass("player")
    return not not questAllowed(questID,onQuest,playerSide(),race,class)
end

function addon.QuestTargetAllowed(target, stage, sourceItem)
    -- A hostile NPC may be a kill or loot objective. Friendliness is required for contacts.
    return (target[1]==1 and (stage==2 or sourceItem~=nil)) or matchesSide(target[6],playerSide())
end

function addon.LiveQuestWaypoint(questID)
    if not questLog.GetNextWaypoint or read(questLog.IsOnQuest,questID)~=true then return end
    local ok,map,x,y=pcall(questLog.GetNextWaypoint,questID)
    if ok and number(map) and map>0 and number(x) and number(y) and x<=1 and y<=1 then
        return {map,x*100,y*100}
    end
end

function addon.TurnInTargets(questID)
    local turnIn, side = addon.turnIns[questID],playerSide()
    local targets={}
    if not turnIn or not matchesSide(turnIn.side,side) then return targets end
    for _, target in ipairs(turnIn.targets) do
        if matchesSide(target[6],side) then targets[#targets+1]=target end
    end
    return targets
end

function addon.CanTrackDestination(destination)
    if destination.stage then
        local id=destination.questID
        return addon.QuestAllowed(id,read(questLog.IsOnQuest,id)==true)
            and addon.QuestTargetAllowed(destination.target,destination.stage,destination.sourceItem)
    end
    local turnIn = addon.turnIns[destination.questID]
    local side = playerSide()
    return turnIn and matchesSide(turnIn.side,side) and matchesSide(destination.target[6],side)
end

function addon.TurnInAmount(row, questID)
    local turnIn = addon.turnIns[questID]
    if not turnIn then return end
    -- Forever's quest objective API gives quantities without the collected item ID.
    -- A live amount can only be matched when both sources identify one item objective.
    if turnIn.itemCount == 1 and (row.quests[questID] or 0)%2 == 1 and read(questLog.IsOnQuest, questID) == true then
        local objectives = read(questLog.GetQuestObjectives, questID)
        if type(objectives) == "table" and (not canaccesstable or canaccesstable(objectives)) then
            local amount, itemObjectives = nil, 0
            for _, objective in ipairs(objectives) do
                local kind = type(objective) == "table" and (not canaccesstable or canaccesstable(objective))
                    and stringValue(objective.type)
                if not kind then itemObjectives = 0; break end
                if kind == "item" then
                    itemObjectives = itemObjectives+1
                    amount = number(objective.numRequired) and objective.numRequired
                end
            end
            if itemObjectives == 1 and amount and amount > 0 then return amount, true end
        end
    end
    return turnIn.amounts[row.id], false
end

local function questContext()
    local _, _, race = UnitRace("player")
    local _, _, class = UnitClass("player")
    return {active=activeQuests(), onQuest={}, race=race, class=class, side=playerSide()}
end

local function isOnQuest(id, context)
    if context.active[id] then return true end
    if context.onQuest[id] == nil then
        context.onQuest[id] = read(questLog.IsOnQuest,id) == true
    end
    return context.onQuest[id]
end

local function classify(row, context)
    local matched, starter, wasStarter = false, false, false
    for _, packed in ipairs(addon.itemQuests[row.id] or {}) do
        local qID, flags = math.floor(packed/8), packed%8
        row.quests[qID] = flags
    end
    row.repeats, row.activeQuests = {}, {}
    for id, flags in pairs(row.quests) do
        local turnIn = addon.turnIns[id]
        local onQuest = row.nativeActiveID == id or isOnQuest(id,context)
        if onQuest then row.active = true end
        if (not turnIn or turnInAllowed(turnIn,context.side))
            and questAllowed(id,onQuest,context.side,context.race,context.class) then
            matched = true
            if onQuest then row.activeQuests[id] = true end
            if turnIn and (flags%2==1 or turnIn.amounts[row.id]) then row.repeats[#row.repeats+1] = id end
            if math.floor(flags/2)%2==1 then
                wasStarter = true
                if read(questLog.IsQuestFlaggedCompleted,id) == false then starter = true end
            end
        else
            row.quests[id] = nil
        end
    end
    table.sort(row.repeats)
    if row.active then
        row.status = "active"
    elseif #row.repeats > 0 then
        row.status = "repeatable"
    elseif starter then
        row.status = "starter"
    elseif row.marked or row.native or wasStarter or addon.questItems[row.id] then
        row.status = matched and "inactive" or "unknown"
    end
    return row.status ~= nil
end

function addon.GetSlotQuestInfo(bag, slot)
    if not plain(bag) or type(bag) ~= "number" or not number(slot) or slot == 0 then return end
    local item = readSlot(bag, slot)
    if not item then return end
    slotQuestContext = slotQuestContext or questContext()
    local row = {
        id=item.item, quests={}, marked=item.marked, native=item.id~=nil, active=item.active,
        nativeActiveID=item.active and item.id or nil, count=item.count, link=item.link,
    }
    if item.id then row.quests[item.id] = 0 end
    if classify(row,slotQuestContext) then return row end
end

local requestedTitles = {}
function addon.GetQuestItemTitle(id)
    local title = stringValue(read(questLog.GetTitleForQuestID,id))
    if title and title ~= "" then return title end
    title = slotQuestContext and stringValue(slotQuestContext.active[id])
    if title and title ~= "" then return title end
    if questLog.RequestLoadQuestByID and not requestedTitles[id] then
        requestedTitles[id] = true
        pcall(questLog.RequestLoadQuestByID,id)
    end
    return "Quest #"..id
end

local order = {inactive=1, repeatable=2, starter=3, unknown=4, active=5}
function addon.Inventory()
    local rows = {}
    local function collect(items, inBank)
        for _, item in ipairs(items) do
            local row = rows[item.item]
            if not row then
                row = {id=item.item, quests={}, places={}, bags=0, bank=0}
                rows[item.item] = row
            end
            row.name = row.name or item.name
            row.link = row.link or item.link
            row.icon = row.icon or item.icon
            row.marked = row.marked or item.marked
            row.active = row.active or item.active
            row.native = row.native or item.id ~= nil
            if item.id and not row.quests[item.id] then row.quests[item.id] = 0 end
            row.places[#row.places+1] = item
            local side = inBank and "bank" or "bags"
            row[side] = row[side] + item.count
        end
    end
    collect(scan(bags),false)
    local snapshot = QuestfundDB.bank
    if snapshot then collect(snapshot.items,true) end
    local context = questContext()
    local result = {}
    for _, row in pairs(rows) do
        if classify(row,context) then
            row.name = row.name or read(C_Item and C_Item.GetItemNameByID,row.id) or T("Gegenstand #%d","Item #%d"):format(row.id)
            result[#result+1] = row
        end
    end
    table.sort(result,function(a,b)
        if a.status ~= b.status then return order[a.status] < order[b.status] end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return result, bankOpen and bankReadable, snapshot and snapshot.time, context.active
end

local events = CreateFrame("Frame")
for _, event in ipairs({"ADDON_LOADED","BAG_UPDATE","BAG_UPDATE_DELAYED","BANKFRAME_OPENED",
    "BANKFRAME_CLOSED","PLAYER_ENTERING_WORLD","QUEST_LOG_UPDATE","GET_ITEM_INFO_RECEIVED","QUEST_DATA_LOAD_RESULT"}) do events:RegisterEvent(event) end
events:SetScript("OnEvent",function(self,event,arg)
    if event == "ADDON_LOADED" then
        if arg ~= "Questfund" then return end
        if type(QuestfundDB) ~= "table" then QuestfundDB = {} end
        local snapshot = QuestfundDB.bank
        if type(snapshot) ~= "table" or type(snapshot.items) ~= "table" or type(snapshot.time) ~= "number" then QuestfundDB.bank = nil end
        self:UnregisterEvent(event)
        return
    end
    if event == "QUEST_LOG_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
        slotQuestContext = nil
    elseif event == "BANKFRAME_OPENED" then
        bankOpen = true
        readBank()
    elseif event == "BANKFRAME_CLOSED" then
        bankOpen = false
    elseif event == "BAG_UPDATE" then
        if bankOpen then
            for _, bag in ipairs(bank) do
                if bag == arg then readBank(); break end
            end
        end
        return
    elseif event == "BAG_UPDATE_DELAYED" and bankOpen then
        readBank()
    end
    if addon.InventoryChanged then addon.InventoryChanged() end
end)
