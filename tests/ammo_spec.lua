-- The ammo restock, run against a stand-in for WoW Forever (tests/forever.lua)
-- that has only the game functions confirmed there.
local forever = require("tests.forever")

local SOLID, HEAVY = 3033, 2519
local ITEMS = {
    [SOLID] = { classID = 6, subclassID = 3, stack = 200, name = "Solid Shot", minLevel = 25 },
    [HEAVY] = { classID = 6, subclassID = 3, stack = 200, name = "Heavy Shot", minLevel = 10 },
    [5000] = { classID = 2, subclassID = 3, name = "Gun" },
}

local function Setup(db, bags, merchant)
    local game = forever.Game({
        items = ITEMS, ranged = 5000, level = 30,
        bags = bags or { [0] = { size = 16, items = { [1] = { SOLID, 150 } } } },
        merchant = merchant or { { id = HEAVY, price = 50, per = 200 }, { id = SOLID, price = 100, per = 200 } },
    })
    game.env.dbagDB = db
    local ns = forever.Load(game, "Ammo.lua")
    return game, ns
end

-- lets the paced purchases (one every few tenths of a second) all happen
local function RunAll(game)
    for _ = 1, 100 do
        if #game.timers == 0 then return end
        game.RunTimers()
    end
end

local function Buy(game, ns)
    ns.AutoBuyAmmo()
    RunAll(game)
end

local function Sizes(game)
    local list = {}
    for _, b in ipairs(game.bought) do list[#list + 1] = b.n end
    return list
end

local function Bought(game)
    local total = 0
    for _, b in ipairs(game.bought) do total = total + b.n end
    return total
end

describe("ammo restock on WoW Forever", function()
    it("runs using only functions Forever has, and says what it bought", function()
        local game, ns = Setup({ ammoBuy = true, ammoBuyID = "current", ammoKeep = 1000 })
        assert.has_no.errors(function() Buy(game, ns) end)
        assert.equal(850, Bought(game))
        assert.equal(SOLID, game.bought[1].id)
        assert.matches("bought 850 Solid Shot for 425c", game.printed[1], 1, true)
    end)

    it("buys the ammo you picked", function()
        local game, ns = Setup({ ammoBuy = true, ammoBuyID = HEAVY, ammoKeep = 400 })
        Buy(game, ns)
        assert.equal(HEAVY, game.bought[1].id)
        assert.equal(400, Bought(game))
    end)

    it("with nothing to buy, buys nothing and says nothing", function()
        local game, ns = Setup({ ammoBuy = true, ammoBuyID = "current", ammoKeep = 100 })
        Buy(game, ns)
        assert.equal(0, #game.bought)
        assert.equal(0, #game.printed)
    end)

    it("stays off until ticked, but still notes the vendor's ammo", function()
        local db = { ammoBuy = false }
        local game, ns = Setup(db)
        Buy(game, ns)
        assert.equal(0, #game.bought)
        assert.is_true(db.ammoSeen[SOLID])
    end)

    it("never buys more than fits in the bags", function()
        local full = { [0] = { size = 2, items = { [1] = { SOLID, 150 }, [2] = { 9999, 1 } } } }
        local game, ns = Setup({ ammoBuy = true, ammoBuyID = "current", ammoKeep = 4000 }, full)
        Buy(game, ns)
        assert.equal(50, Bought(game)) -- only the room left on the part stack
    end)

    it("doesn't spend money you haven't got", function()
        local game, ns = Setup({ ammoBuy = true, ammoBuyID = "current", ammoKeep = 2000 })
        game.money = 100 -- 200 Solid Shot's worth
        Buy(game, ns)
        assert.equal(200, Bought(game))
    end)

    it("buys a stack of 200 at a time, with what's left as the last purchase (KAN-50)", function()
        local game, ns = Setup({ ammoBuy = true, ammoBuyID = "current", ammoKeep = 1000 })
        Buy(game, ns)
        assert.same({ 200, 200, 200, 200, 50 }, Sizes(game))
        assert.equal(1, #game.printed) -- one message for the whole restock
    end)

    it("makes one purchase at a time, not all in the same instant", function()
        local game, ns = Setup({ ammoBuy = true, ammoBuyID = "current", ammoKeep = 1000 })
        ns.AutoBuyAmmo()
        assert.equal(1, #game.bought)
        assert.equal(1, #game.timers)
        assert.is_true(game.timers[1].sec >= 0.2)
    end)

    it("stops if the vendor is closed part way, and says what it did buy", function()
        local open = true
        local game, ns = Setup({ ammoBuy = true, ammoBuyID = "current", ammoKeep = 1000 })
        game.env.MerchantFrame = { IsShown = function() return open end }
        ns.AutoBuyAmmo()
        game.RunTimers() -- second purchase
        open = false
        RunAll(game)
        assert.same({ 200, 200 }, Sizes(game))
        assert.matches("bought 400 Solid Shot", game.printed[1], 1, true)
    end)

    it("stops if combat starts part way", function()
        local fighting = false
        local game, ns = Setup({ ammoBuy = true, ammoBuyID = "current", ammoKeep = 1000 })
        game.env.InCombatLockdown = function() return fighting end
        ns.AutoBuyAmmo()
        fighting = true
        RunAll(game)
        assert.same({ 200 }, Sizes(game))
    end)

    it("stops if the vendor's list changes under it", function()
        local game, ns = Setup({ ammoBuy = true, ammoBuyID = "current", ammoKeep = 1000 })
        ns.AutoBuyAmmo()
        game.env.GetMerchantItemLink = function() return "|Hitem:9999:|h" end
        RunAll(game)
        assert.equal(200, Bought(game))
    end)
end)
