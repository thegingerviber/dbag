-- dBag selling: the Vendor section's Sell button and Auto-sell. Also the
-- check that a slot still holds what dBag last saw, used before selling or
-- mailing anything. Tested against a stand-in for WoW Forever
-- (tests/selling_spec.lua).
local _, ns = ...
local L = ns.L

-- Is this slot still holding the item it held at the last redraw, and free
-- to move? Things can shift between a redraw and a click (a sort, a drag),
-- and selling or mailing must never touch whatever has taken its place.
-- entry: { bag, slot, itemID }
function ns.StillThere(entry)
    local info = C_Container.GetContainerItemInfo(entry[1], entry[2])
    return info ~= nil and info.itemID == entry[3] and not info.isLocked
end

-- Sells up to 12 items from the Vendor section (the game's limit per go is
-- about that before it starts refusing); click again for the rest.
function ns.SellVendor()
    if not (MerchantFrame and MerchantFrame:IsShown()) then print(ns.TAG .. L["open a vendor first."]) return end
    if InCombatLockdown() then return end
    local list = ns.GetVendorList()
    local sold, skipped = 0, 0
    for _, bs in ipairs(list) do
        if sold >= 12 then break end
        if ns.StillThere(bs) then
            C_Container.UseContainerItem(bs[1], bs[2])
            sold = sold + 1
        else
            skipped = skipped + 1
        end
    end
    if skipped > 0 then
        ns.Log("INFO", "skipped %d vendor slots that had changed since the last redraw", skipped)
        if ns.RequestRefresh then ns.RequestRefresh() end
    end
    ns.Log("INFO", "sold %d vendor items", sold)
    if sold == 12 and #list > 12 then print(ns.TAG .. L["sold 12 items. Click Sell again for the rest."]) end
end
