-- dbag category sort: physically rearranges your bags so items sit in the
-- same order as dbag's sections (Pinned, Equipment, Consumables, ...).
--
-- How it works, and why it's safe:
--   1. Merge pass: partial stacks of the same item are combined.
--   2. Sort pass: works out the target order, then moves one item at a time
--      (pick up, put down), waiting for the server to confirm each move
--      before the next. Nothing runs every frame except a short check while
--      a move is waiting.
--   * General bags are sorted together (your bags, or the bank while it's
--     showing). Special bags (ammo pouches, quivers, soul bags, the Reagent
--     Bag, the keyring) only take certain items, so each one is tidied on
--     its own: stacks merged and items shifted to the left, in section order.
--   * Stacks marked for Mail to Alt or Vendor are never touched.
--   * It stops straight away if you enter combat, pick something up, or a
--     move takes too long, and tells you why.

local ADDON, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
local L, Log, TAG = ns.L, ns.Log, ns.TAG
local C_Container, C_Item, C_Timer = C_Container, C_Item, C_Timer
local GetInfo = C_Container.GetContainerItemInfo

local STEP_TIMEOUT = 3      -- seconds to wait for one move
local CHECK_EVERY = 0.05    -- seconds between "has the move finished?" checks

local running, queue, qPos, ticker, waitStart, phase

-- General bags of whatever is showing (bags or bank), minus stacks marked
-- for Mail to Alt or Vendor
local function GeneralSlots()
    local list = {}
    for _, bag in ipairs(ns.SortBagIDs()) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            if not ns.IsSlotLocked(bag, slot) then list[#list + 1] = { bag, slot } end
        end
    end
    return list
end

-- Each special bag's unlocked slots, as its own group
local function Groups()
    local groups = { GeneralSlots() }
    for _, bag in ipairs(ns.SpecialBagIDs()) do
        local list = {}
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            if not ns.IsSlotLocked(bag, slot) then list[#list + 1] = { bag, slot } end
        end
        if #list > 0 then groups[#groups + 1] = list end
    end
    return groups
end

-- Runs a planner on every group and joins the steps (groups never share slots)
local function PlanAll(planner)
    local all = {}
    for _, group in ipairs(Groups()) do
        for _, step in ipairs(planner(group)) do all[#all + 1] = step end
    end
    return all
end

local function IsLocked(s)
    local info = GetInfo(s[1], s[2])
    return info and info.isLocked
end

local function Move(from, to)
    ClearCursor()
    C_Container.PickupContainerItem(from[1], from[2])
    C_Container.PickupContainerItem(to[1], to[2])
    if CursorHasItem() then ClearCursor() end -- the drop didn't take; leave things as they were
end

local function Finish(msg, isError)
    if ticker then ticker:Cancel() end
    ticker, running, queue = nil, false, nil
    if CursorHasItem() then ClearCursor() end
    if ns.SortStateChanged then ns.SortStateChanged(false) end
    print(TAG .. msg)
    Log(isError and "ERROR" or "INFO", "sort: %s", msg)
    ns.Refresh()
end

----------------------------------------------------------------------
-- Planning
----------------------------------------------------------------------
-- The planning itself is in Logic.lua; these feed it the live bag contents
local Logic = ns.Logic
local function PlanMerges(slots)
    return Logic.PlanMerges(slots, function(s) return GetInfo(s[1], s[2]) end, C_Item.GetItemMaxStackSizeByID)
end

local function SortKey(s)
    local info = GetInfo(s[1], s[2])
    if not (info and info.hyperlink) then return nil end
    local ok, cat, f = pcall(ns.CategoryOf, s[1], s[2], info)
    if not ok then cat, f = "misc", {} end
    return {
        rank = ns.SectionRank[cat] or 99,
        class = f.classID or 99, sub = f.subclassID or 0,
        q = info.quality or 0,
        name = info.hyperlink:match("%[(.-)%]") or "",
        count = info.stackCount or 1,
    }
end

local function PlanSort(slots)
    return Logic.PlanSort(slots, SortKey)
end

----------------------------------------------------------------------
-- Running the moves one at a time
----------------------------------------------------------------------
local StartSortPhase

local function Tick()
    if InCombatLockdown() then return Finish(L["sorting stopped: you entered combat."], true) end
    local step = queue[qPos]
    if waitStart then
        if IsLocked(step[1]) or IsLocked(step[2]) then
            if GetTime() - waitStart > STEP_TIMEOUT then
                return Finish(L["sorting stopped: the server didn't answer in time. Try again."], true)
            end
            return
        end
        waitStart = nil
        qPos = qPos + 1
        step = queue[qPos]
    end
    if not step then
        if phase == "merge" then return StartSortPhase() end
        return Finish(L["bags sorted."])
    end
    if CursorHasItem() then return Finish(L["sorting stopped: you picked something up."], true) end
    if IsLocked(step[1]) or IsLocked(step[2]) then return end -- wait for a free moment
    Move(step[1], step[2])
    waitStart = GetTime()
end

local function Run(steps, newPhase)
    queue, qPos, waitStart, phase = steps, 1, nil, newPhase
    if not ticker then ticker = C_Timer.NewTicker(CHECK_EVERY, Tick) end
end

function StartSortPhase()
    local steps = PlanAll(PlanSort)
    Log("INFO", "sort: %d moves planned", #steps)
    if #steps == 0 then return Finish(L["bags sorted."]) end
    Run(steps, "sort")
end

function ns.SortByCategory()
    if ns.GetSnapshot and ns.GetSnapshot() then
        print(ns.TAG .. ns.L["this is a saved view: sorting only works on your own bags (and your bank at a banker)."])
        return
    end
    if running then return end
    if InCombatLockdown() then print(TAG .. L["can't sort in combat."]) return end
    if CursorHasItem() then print(TAG .. L["put down the item you're holding first."]) return end
    running = true
    if ns.SortStateChanged then ns.SortStateChanged(true) end
    local merges = PlanAll(PlanMerges)
    Log("INFO", "sort: %d stack merges planned", #merges)
    if #merges > 0 then Run(merges, "merge") else StartSortPhase() end
end

function ns.IsSorting() return running end
