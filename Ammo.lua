-- dBag ammo restock: at a vendor who sells your arrows or bullets, tops you
-- up (Settings > Ammo). Hunters, warriors and rogues. Off until ticked.
local _, ns = ...
local L, Logic = ns.L, ns.Logic

local PROJECTILE = 6 -- item class: arrows and bullets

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

function ns.AutoBuyAmmo()
    if not dbagDB.ammoBuy or InCombatLockdown() then return end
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
    local have = AmmoInBags()
    local id = Logic.ChooseAmmo(dbagDB.ammoBuyID or "current", sold, have, WeaponKind(), UnitLevel("player"))
    if not id then return end

    local i = index[id]
    local _, _, price, perBuy = GetMerchantItemInfo(i)
    local stack = select(8, C_Item.GetItemInfo(id)) or 200
    local special, all = Room(id, stack)
    local qty = Logic.AmmoToBuy(dbagDB.ammoKeep or "fill", have[id] or 0, special, all, stack)
    local each = (price or 0) / math.max(1, perBuy or 1)
    if each > 0 then qty = math.min(qty, math.floor(GetMoney() / each)) end
    if qty <= 0 then return end

    local maxEach = GetMerchantItemMaxStack(i) or stack
    local left = qty
    while left > 0 do
        local n = math.min(left, maxEach)
        BuyMerchantItem(i, n)
        left = left - n
    end
    local name = C_Item.GetItemNameByID(id) or L["ammo"]
    print(ns.TAG .. L["bought %d %s for %s."]:format(qty, name, GetCoinTextureString(math.floor(qty * each + 0.5))))
    ns.Log("INFO", "bought %d of item %d", qty, id)
end
