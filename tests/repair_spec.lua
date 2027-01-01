-- Auto-repair, run against the WoW Forever stand-in (tests/forever.lua).
local forever = require("tests.forever")

local logic = {}
assert(loadfile("Logic.lua"))("dbag", logic)
logic = logic.Logic

describe("what Auto-repair decides", function()
    it("repairs when there's damage and enough gold, to the last copper", function()
        assert.equal("repair", logic.RepairPlan(500, true, 500))
        assert.equal("repair", logic.RepairPlan(1, true, 1000000))
    end)
    it("repairs nothing when the gold is short", function()
        assert.equal("short", logic.RepairPlan(500, true, 499))
        assert.equal("short", logic.RepairPlan(500, true, 0))
        assert.equal("short", logic.RepairPlan(500, true, nil))
    end)
    it("does nothing with no damage, a vendor who can't repair, or an answer it can't read", function()
        assert.is_nil(logic.RepairPlan(0, true, 1000))
        assert.is_nil(logic.RepairPlan(500, false, 1000))
        assert.is_nil(logic.RepairPlan(nil, true, 1000))
        assert.is_nil(logic.RepairPlan(nil, nil, 1000))
        assert.is_nil(logic.RepairPlan(-1, true, 1000))
    end)
end)

describe("auto-repair on WoW Forever", function()
    local function Setup(opts)
        local game = forever.Game(opts)
        local ns = forever.Load(game, "Selling.lua", { GetVendorList = function() return {} end, Logic = logic })
        return game, ns
    end

    it("repairs with the player's own gold and says what it cost", function()
        local game, ns = Setup({ repair = { cost = 12460 }, money = 50000 })
        assert.equal("repair", ns.AutoRepair())
        assert.equal(1, #game.repairs); assert.is_nil(game.repairs[1].guild)
        assert.equal(50000 - 12460, game.env.GetMoney())
        assert.same({ "dbag: repaired your gear for 12460c." }, game.printed)
    end)

    it("repairs nothing when the gold is short, and says so", function()
        local game, ns = Setup({ repair = { cost = 31000 }, money = 20500 })
        assert.equal("short", ns.AutoRepair())
        assert.equal(0, #game.repairs); assert.equal(20500, game.env.GetMoney())
        assert.same({ "dbag: your gear needs repairing (31000c), but you only have 20500c. Nothing was repaired." }, game.printed)
    end)

    it("says nothing when nothing is damaged, as when another addon repaired first", function()
        local game, ns = Setup({ repair = { cost = 0 } })
        assert.is_nil(ns.AutoRepair())
        assert.equal(0, #game.repairs); assert.same({}, game.printed)
    end)

    it("leaves a vendor who can't repair alone", function()
        local game, ns = Setup({ repair = { cost = 500, can = false } })
        assert.is_nil(ns.AutoRepair())
        assert.equal(0, #game.repairs); assert.same({}, game.printed)
    end)

    it("does nothing once the vendor window has closed", function()
        local game, ns = Setup({ repair = { cost = 500 }, merchantOpen = false })
        assert.is_nil(ns.AutoRepair())
        assert.equal(0, #game.repairs); assert.same({}, game.printed)
    end)

    it("copes with a game that has no repair functions", function()
        local game, ns = Setup({})
        assert.is_nil(game.env.GetRepairAllCost)
        assert.has_no.errors(function() assert.is_nil(ns.AutoRepair()) end)
        assert.same({}, game.printed)
    end)
end)
