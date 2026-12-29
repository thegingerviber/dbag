-- dBag ammo restock: at a vendor who sells your arrows or bullets, tops you
-- up (Settings > Ammo). Hunters, warriors and rogues. Off until ticked.
local _, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
local L, Logic = ns.L, ns.Logic

local PROJECTILE = 6 -- item class: arrows and bullets
local MerchantPrice -- below

-- Your ranged weapon's ammo: "arrow" (bow, crossbow), "bullet" (gun) or nil
local function WeaponKind()
    local id = GetInventoryItemID("player", 18)
    if not id then return nil end
    local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(id)
    if classID ~= 2 then return nil end
    if subclassID == 2 or subclassID == 18 then return "arrow" end
    if subclassID == 3 then return "bullet" end
    return nil
end

-- The level you need to be to use this ammo
local function AmmoLevel(id)
    for _, a in ipairs(Logic.AMMO_LIST) do if a.id == id then return a.level end end
    return select(5, C_Item.GetItemInfo(id)) or 1
end

-- Arrows and bullets in your bags: { [itemID] = count }
local function AmmoInBags()
    local have = {}
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(info.itemID)
                if classID == PROJECTILE then have[info.itemID] = (have[info.itemID] or 0) + (info.stackCount or 1) end
            end
        end
    end
    return have
end

-- Room for this ammo: in quivers and ammo pouches, and anywhere at all
local function Room(id, stack)
    local itemFamily = (C_Item.GetItemFamily and C_Item.GetItemFamily(id)) or 0
    local special, all = 0, 0
    for bag = 0, NUM_BAG_SLOTS or 4 do
        local _, bagFamily = C_Container.GetContainerNumFreeSlots(bag)
        bagFamily = bagFamily or 0
        if bagFamily == 0 or bit.band(bagFamily, itemFamily) ~= 0 then
            local room = 0
            for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if not info then room = room + stack
                elseif info.itemID == id then room = room + math.max(0, stack - (info.stackCount or 0)) end
            end
            all = all + room
            if bagFamily ~= 0 then special = special + room end
        end
    end
    return special, all
end

-- Ammo on sale at vendors you've visited, so the settings list shows what
-- this realm really has (WoW Forever may differ from Classic)
function ns.NoteVendorAmmo(sold)
    dbagDB.ammoSeen = dbagDB.ammoSeen or {}
    for id in pairs(sold) do
        local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(id)
        if classID == PROJECTILE then dbagDB.ammoSeen[id] = true end
    end
end

-- The "Ammo to buy" list: Classic's vendor ammo that exists in this game,
-- plus any other ammo you've seen on sale. { id, name, level, kind }
function ns.AmmoChoices()
    local list, seen = {}, {}
    local exists = C_Item.DoesItemExistByID
    for _, a in ipairs(Logic.AMMO_LIST) do
        if not exists or exists(a.id) then
            list[#list + 1] = { id = a.id, name = C_Item.GetItemNameByID(a.id) or a.name, level = a.level, kind = a.kind }
            seen[a.id] = true
        end
    end
    for id in pairs(dbagDB.ammoSeen or {}) do
        if not seen[id] then
            local name, _, _, _, minLevel = C_Item.GetItemInfo(id)
            local _, _, _, _, _, _, subclassID = C_Item.GetItemInfoInstant(id)
            list[#list + 1] = { id = id, name = name or ("item " .. id), level = minLevel or 1,
                kind = subclassID == 2 and "arrow" or "bullet" }
        end
    end
    table.sort(list, function(a, b)
        if a.kind ~= b.kind then return a.kind < b.kind end
        if a.level ~= b.level then return a.level < b.level end
        return a.name < b.name
    end)
    return list
end

-- A vendor item's price and how many come per purchase. Newer clients
-- (WoW Forever) moved this into C_MerchantFrame.GetItemInfo, a table.
MerchantPrice = function(i)
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local info = C_MerchantFrame.GetItemInfo(i)
        if info then return info.price, info.stackCount end
    end
    if GetMerchantItemInfo then
        local _, _, price, perBuy = GetMerchantItemInfo(i)
        return price, perBuy
    end
    return nil
end

function ns.AutoBuyAmmo()
    if not (MerchantFrame and MerchantFrame:IsShown()) then return end

    local sold, index = {}, {}
    for i = 1, GetMerchantNumItems() or 0 do
        local id = GetMerchantItemID and GetMerchantItemID(i)
        if not id then -- older clients: read it from the item link
            local link = GetMerchantItemLink(i)
            id = link and tonumber(link:match("item:(%d+)"))
        end
        if id then sold[id], index[id] = true, i end
    end
    ns.NoteVendorAmmo(sold) -- always, so the settings list knows this realm's ammo
    if not dbagDB.ammoBuy or InCombatLockdown() then return end
    if not Logic.AMMO_CLASSES[select(2, UnitClass("player"))] then return end -- the settings are shared by all your characters
    local have, about = AmmoInBags(), {}
    for soldID in pairs(sold) do
        local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(soldID)
        if classID == PROJECTILE then
            about[soldID] = { kind = subclassID == 2 and "arrow" or "bullet", level = AmmoLevel(soldID) }
        end
    end
    local id = Logic.ChooseAmmo(dbagDB.ammoBuyID or "current", sold, have, WeaponKind(), UnitLevel("player"), about)
    if not id then return end

    local i = index[id]
    local price, perBuy = MerchantPrice(i)
    local stack = select(8, C_Item.GetItemInfo(id)) or 200
    local special, all = Room(id, stack)
    local qty = Logic.AmmoToBuy(dbagDB.ammoKeep or "fill", have[id] or 0, special, all, stack)
    if not price then ns.Log("ERROR", "couldn't read the vendor's price for item %d", id); return end
    local each = price / math.max(1, perBuy or 1)
    if each > 0 then qty = math.min(qty, math.floor(GetMoney() / each)) end
    if qty <= 0 then return end

    -- One stack (200) per purchase, the remainder last, one purchase at a
    -- time: firing them all in the same instant can lose some on a busy server
    local plan = Logic.AmmoPurchases(qty, math.min(stack, (GetMerchantItemMaxStack and GetMerchantItemMaxStack(i)) or stack))
    local name = C_Item.GetItemNameByID(id) or L["ammo"]
    local step, done = 0, 0
    local function Finish()
        if done <= 0 then return end
        print(ns.TAG .. L["bought %d %s for %s."]:format(done, name, GetMoneyString(math.floor(done * each + 0.5), true)))
        ns.Log("INFO", "bought %d of item %d in %d purchases", done, id, step)
    end
    local function Next()
        -- stop if the vendor closed, combat started, or the vendor's list changed
        if not (MerchantFrame and MerchantFrame:IsShown()) or InCombatLockdown() then return Finish() end
        local nowID = GetMerchantItemID and GetMerchantItemID(i)
        if not nowID then
            local link = GetMerchantItemLink(i)
            nowID = link and tonumber(link:match("item:(%d+)"))
        end
        if nowID ~= id then return Finish() end
        step = step + 1
        BuyMerchantItem(i, plan[step])
        done = done + plan[step]
        if step < #plan then C_Timer.After(ns.AMMO_BUY_GAP, Next) else Finish() end
    end
    Next()
end
ns.AMMO_BUY_GAP = 0.3 -- seconds between purchases
