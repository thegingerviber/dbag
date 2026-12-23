-- Selling, run against the WoW Forever stand-in
-- (tests/forever.lua), which has only game functions confirmed there.
local forever = require("tests.forever")

local GREY, CLOTH, SWORD = 100, 200, 300
local logic = {}
assert(loadfile("Logic.lua"))("dbag", logic)
logic = logic.Logic

describe("selling on WoW Forever", function()
    local function Setup(vendorList, bags, merchantOpen)
        local game = forever.Game({ bags = bags, merchantOpen = merchantOpen })
        local ns = { GetVendorList = function() return vendorList end, Logic = logic }
        forever.Load(game, "Selling.lua", ns)
        return game, ns
    end

    it("sells what's listed in the Vendor section", function()
        local bags = { [0] = { size = 4, items = { [1] = { GREY, 1 }, [2] = { SWORD, 1 } } } }
        local game, ns = Setup({ { 0, 1, GREY }, { 0, 2, SWORD } }, bags)
        assert.has_no.errors(function() ns.SellVendor() end)
        assert.equal(2, #game.used)
    end)

    it("never sells something that has taken the listed item's place", function()
        -- the list says slot 1 holds GREY, but a sort has put CLOTH there
        local bags = { [0] = { size = 4, items = { [1] = { CLOTH, 20 } } } }
        local game, ns = Setup({ { 0, 1, GREY } }, bags)
        ns.SellVendor()
        assert.equal(0, #game.used)
    end)

    it("skips locked items", function()
        local bags = { [0] = { size = 4, items = { [1] = { GREY, 1, locked = true } } } }
        local game, ns = Setup({ { 0, 1, GREY } }, bags)
        ns.SellVendor()
        assert.equal(0, #game.used)
    end)

    describe("with more than one batch", function()
        local game, ns, items, done
        before_each(function()
            items, done = {}, 0
            local list = {}
            for s = 1, 15 do items[s] = { GREY, 1 }; list[s] = { 0, s, GREY } end
            game, ns = Setup(list, { [0] = { size = 16, items = items } })
        end)
        local function Start() ns.SellVendor(function() done = done + 1 end) end

        it("sells 12, waits, then sells the rest without another click", function()
            Start()
            assert.equal(12, #game.used)
            game.RunTimers()
            assert.equal(15, #game.used)
            game.RunTimers()
            assert.equal(1, done)
            assert.equal(0, #game.printed)
        end)

        it("stops when the vendor window closes", function()
            Start()
            game.env.MerchantFrame.IsShown = function() return false end
            game.RunTimers()
            assert.equal(12, #game.used)
            assert.equal(1, done)
        end)

        it("stops when combat starts", function()
            Start()
            game.env.InCombatLockdown = function() return true end
            game.RunTimers()
            assert.equal(12, #game.used)
            assert.equal(1, done)
        end)

        it("leaves alone something moved out of Vendor while it waits", function()
            Start()
            ns.InVendor = function(_, slot) return slot ~= 14 end
            game.RunTimers()
            assert.equal(14, #game.used)
        end)

        it("tries refused items three times, then says how many are left", function()
            local clicks = 0
            game.env.C_Container.UseContainerItem = function() clicks = clicks + 1 end -- the vendor won't take them
            Start()
            for _ = 1, 12 do game.RunTimers() end
            assert.equal(45, clicks)
            assert.equal(1, done)
            assert.matches("15 items didn't sell", game.printed[1], 1, true)
        end)

        it("ignores a second press while it's still selling", function()
            Start()
            Start()
            assert.equal(12, #game.used)
        end)
    end)

    it("does nothing away from a vendor", function()
        local bags = { [0] = { size = 4, items = { [1] = { GREY, 1 } } } }
        local game, ns = Setup({ { 0, 1, GREY } }, bags, false)
        ns.SellVendor()
        assert.equal(0, #game.used)
        assert.matches("open a vendor first", game.printed[1], 1, true)
    end)
end)
