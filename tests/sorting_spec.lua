-- The Sort button, run against the WoW Forever stand-in (tests/forever.lua):
-- real pick-up / put-down moves, one at a time, timed by a ticker.
local forever = require("tests.forever")

local POTION, BREAD, SWORD, CLOTH = 118, 4540, 2488, 2589
local ITEMS = {
    [POTION] = { name = "Minor Healing Potion", stack = 5 },
    [BREAD] = { name = "Tough Hunk of Bread", stack = 20 },
    [SWORD] = { name = "Gladius", stack = 1 },
    [CLOTH] = { name = "Linen Cloth", stack = 20 },
}
local CATEGORY = { [SWORD] = "equip", [POTION] = "cons", [BREAD] = "cons", [CLOTH] = "reagent" }
local RANK = { equip = 2, cons = 3, reagent = 7, misc = 10 }

local function Setup(contents, marks)
    local game = forever.Game({ items = ITEMS, bags = { [0] = { size = #contents, items = contents } } })
    game.env.dbagDB = {}
    local ns = {
        SortBagIDs = function() return { 0 } end,
        SpecialBagIDs = function() return {} end,
        IsSlotLocked = function(bag, slot) return (marks or {})[bag .. ":" .. slot] or false end,
        CategoryOf = function(_, _, info) return CATEGORY[info.itemID] or "misc", {} end,
        SectionRank = RANK,
        Refresh = function() end,
    }
    forever.Load(game, "Sort.lua", ns)
    return game, ns
end

-- what's in the bag, slot by slot, as "id x count"
local function Contents(game, size)
    local out = {}
    local bag = game.env.C_Container
    for s = 1, size do
        local info = bag.GetContainerItemInfo(0, s)
        out[s] = info and (info.itemID .. "x" .. info.stackCount) or "-"
    end
    return table.concat(out, " ")
end

local function Totals(game, size)
    local t = {}
    for s = 1, size do
        local info = game.env.C_Container.GetContainerItemInfo(0, s)
        if info then t[info.itemID] = (t[info.itemID] or 0) + info.stackCount end
    end
    return t
end

describe("sorting on WoW Forever", function()
    it("merges part stacks and puts items in category order", function()
        local game, ns = Setup({ { CLOTH, 5 }, { POTION, 2 }, { SWORD, 1 }, { CLOTH, 7 }, { POTION, 3 } })
        assert.has_no.errors(function() ns.SortByCategory() end)
        game.RunTickers()
        assert.equal(SWORD .. "x1 " .. POTION .. "x5 " .. CLOTH .. "x12 - -", Contents(game, 5))
        assert.matches("bags sorted", game.printed[#game.printed], 1, true)
    end)

    it("never loses or duplicates anything", function()
        local before = { { BREAD, 20 }, { CLOTH, 3 }, { BREAD, 4 }, { SWORD, 1 }, { CLOTH, 20 }, { POTION, 1 }, { BREAD, 19 } }
        local game, ns = Setup(before)
        local expected = Totals(game, 7)
        ns.SortByCategory()
        game.RunTickers()
        assert.same(expected, Totals(game, 7))
    end)

    it("leaves stacks marked for Mail to Alt or Vendor exactly where they are", function()
        local game, ns = Setup({ { CLOTH, 5 }, { SWORD, 1 }, { POTION, 2 } }, { ["0:1"] = true })
        ns.SortByCategory()
        game.RunTickers()
        assert.equal(CLOTH .. "x5", Contents(game, 3):match("^(%S+)"))
    end)

    it("stops, and says so, if you go into combat part way", function()
        local game, ns = Setup({ { CLOTH, 5 }, { POTION, 2 }, { SWORD, 1 }, { CLOTH, 7 } })
        ns.SortByCategory()
        game.combat = true
        game.RunTickers()
        assert.matches("combat", game.printed[#game.printed], 1, true)
        assert.is_falsy(ns.IsSorting())
    end)

    it("won't start in combat or with an item on the cursor", function()
        local game, ns = Setup({ { CLOTH, 5 }, { SWORD, 1 } })
        game.combat = true
        ns.SortByCategory()
        assert.is_falsy(ns.IsSorting())
        game.combat = false
        game.env.C_Container.PickupContainerItem(0, 1)
        ns.SortByCategory()
        assert.is_falsy(ns.IsSorting())
        assert.matches("put down", game.printed[#game.printed], 1, true)
    end)
end)
