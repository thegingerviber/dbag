-- dBag selling: the Vendor section's Sell button and Auto-sell. Also the
-- check that a slot still holds what dBag last saw, used before selling or
-- mailing anything. Tested against a stand-in for WoW Forever
-- (tests/selling_spec.lua).
local _, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
local L = ns.L

-- Is this slot still holding the item it held at the last redraw, and free
-- to move? Things can shift between a redraw and a click (a sort, a drag),
-- and selling or mailing must never touch whatever has taken its place.
-- entry: { bag, slot, itemID }
function ns.StillThere(entry)
    local info = C_Container.GetContainerItemInfo(entry[1], entry[2])
    return info ~= nil and info.itemID == entry[3] and not info.isLocked
end

-- Sells the whole Vendor section, 12 items at a time with a short pause:
-- the game starts refusing if too many are sold at once. Grey junk goes first
-- and gear last, as the vendor's Buyback tab only keeps the latest 12.
-- Anything the game refuses is tried again, up to TRIES times.
-- onDone (optional) runs when it has finished, or if there was nothing to do.
local BATCH, PAUSE, TRIES = 12, 0.6, 3
local selling = false
function ns.SellVendor(onDone)
    onDone = onDone or function() end
    if not (MerchantFrame and MerchantFrame:IsShown()) then
        print(ns.TAG .. L["open a vendor first."])
        return onDone()
    end
    if selling or InCombatLockdown() then return onDone() end

    local queue, sold, refused, changed = {}, 0, 0, 0
    for i, e in ipairs(ns.Logic.SellOrder(ns.GetVendorList())) do
        queue[i] = { e[1], e[2], e[3], tries = 0 }
    end
    selling = true

    local function Finish()
        selling = false
        if changed > 0 then
            ns.Log("INFO", "skipped %d vendor slots that had changed since the last redraw", changed)
            if ns.RequestRefresh then ns.RequestRefresh() end
        end
        ns.Log("INFO", "sold %d vendor items", sold)
        if refused > 0 then print(ns.TAG .. L["%d items didn't sell. Press Sell to try them again."]:format(refused)) end
        onDone()
    end

    local function Round()
        local left, using = {}, 0
        -- at the vendor only: anywhere else, "selling" an item would use or wear it
        local open = MerchantFrame:IsShown() and not InCombatLockdown()
        for _, e in ipairs(queue) do
            local info = C_Container.GetContainerItemInfo(e[1], e[2])
            local here = info ~= nil and info.itemID == e[3]
            if e.tries > 0 and not here then
                sold = sold + 1
            elseif not here or (ns.IsLocked and ns.IsLocked(e[3])) or (ns.InVendor and not ns.InVendor(e[1], e[2], info)) then
                changed = changed + 1 -- something else is there now, or it was moved out of Vendor or locked
            elseif e.tries >= TRIES then
                refused = refused + 1
            elseif open then
                if using < BATCH then
                    using = using + 1
                    e.tries = e.tries + 1
                    if ns.StillThere(e) then C_Container.UseContainerItem(e[1], e[2]) end -- locked: wait and see
                end
                left[#left + 1] = e
            end
        end
        queue = left
        if #queue == 0 or not open then return Finish() end
        C_Timer.After(PAUSE, function()
            if ns.SafeCall then
                if not ns.SafeCall("selling", function() Round(); return true end) then selling = false end
            else
                Round()
            end
        end)
    end
    Round()
end

-- Auto-repair: repairs everything with the player's own gold, and says what
-- it cost. Read at the last moment, as another addon may have repaired
-- already; nothing damaged means nothing is said. Returns what it did.
function ns.AutoRepair()
    if not (MerchantFrame and MerchantFrame:IsShown()) then return end
    if not (GetRepairAllCost and RepairAllItems) then return end
    local cost, canRepair = GetRepairAllCost()
    local money = GetMoney()
    local plan = ns.Logic.RepairPlan(cost, canRepair, money)
    if plan == "repair" then
        RepairAllItems()
        print(ns.TAG .. L["repaired your gear for %s."]:format(GetMoneyString(cost, true)))
    elseif plan == "short" then
        print(ns.TAG .. L["your gear needs repairing (%s), but you only have %s. Nothing was repaired."]
            :format(GetMoneyString(cost, true), GetMoneyString(money, true)))
    end
    return plan
end
