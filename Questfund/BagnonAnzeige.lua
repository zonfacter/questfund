local _, addon = ...

local windowIDs = {bagnonBorders = "inventory", bagnonBankBorders = "bank"}

local function readable(value)
    return not (issecretvalue and issecretvalue(value))
end

local function accessibleTable(value)
    return readable(value) and type(value) == "table" and (not canaccesstable or canaccesstable(value))
end

local function visible(frame)
    if not accessibleTable(frame) or (frame.IsForbidden and frame:IsForbidden())
        or type(frame.IsVisible) ~= "function" then return false end
    local shown = frame:IsVisible()
    return readable(shown) and shown
end

local function integer(value)
    return readable(value) and type(value) == "number" and value == math.floor(value) and math.abs(value) < math.huge
end

local function isCharacterBag(bag, bank, lastBag, lastBankBag)
    if bank then
        return bag == BANK_CONTAINER or bag == REAGENTBANK_CONTAINER or (bag > lastBag and bag <= lastBankBag)
    end
    return bag == KEYRING_CONTAINER or (bag >= (BACKPACK_CONTAINER or 0) and bag <= lastBag)
end

function addon.VisitBagnonSlots(visit, featureKey)
    local windowID = windowIDs[featureKey]
    local bagnon = _G.Bagnon
    if not windowID or not accessibleTable(bagnon) then return "unavailable" end

    -- BagBrother 12.1.14 registers the windows here. Frames:Get only looks up an existing entry.
    local frames = bagnon.Frames
    if not accessibleTable(frames) or type(frames.Get) ~= "function" then return "unsupported" end
    local frame = frames:Get(windowID)
    if not visible(frame) then return "hidden" end

    if not accessibleTable(bagnon.player) or type(frame.GetOwner) ~= "function"
        or type(frame.IsCached) ~= "function" then return "unsupported" end
    local owner = frame:GetOwner()
    if not readable(owner) or owner ~= bagnon.player then return "offline" end

    -- GetWidget can create/show frames. The existing ItemGroup holds only the current layout in buttons.
    local group = rawget(frame, "ItemGroup")
    local lastBag, lastBankBag = bagnon.NumBags, bagnon.LastBankBag
    if not accessibleTable(group) or not accessibleTable(group.buttons) or not integer(lastBag)
        or not integer(lastBankBag) then return "unsupported" end

    local bank = windowID == "bank"
    -- All personal bank bags share the same live state in BagBrother's Bank:IsCached.
    -- Passing a bag ID is required for it to check access to the character bank.
    local cached = frame:IsCached(bank and lastBankBag or nil)
    if not readable(cached) or cached then return "offline" end

    for _, button in ipairs(group.buttons) do
        if visible(button) and type(button.GetSlot) == "function" then
            local bag, slot = button:GetSlot()
            if integer(bag) and integer(slot) and slot > 0 and isCharacterBag(bag, bank, lastBag, lastBankBag) then
                visit(button, bag, slot, frame)
            end
        end
    end
end
