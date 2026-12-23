-- Selling, run against the WoW Forever stand-in
-- (tests/forever.lua), which has only game functions confirmed there.
local forever = require("tests.forever")

local GREY, CLOTH, SWORD = 100, 200, 300

describe("selling on WoW Forever", function()
    local function Setup(vendorList, bags, merchantOpen)
        local game = forever.Game({ bags = bags, merchantOpen = merchantOpen })
        local ns = { GetVendorList = function() return vendorList end }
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

    it("sells 12 at a time and says to click again", function()
        local items, list = {}, {}
        for s = 1, 15 do items[s] = { GREY, 1 }; list[s] = { 0, s, GREY } end
        local game, ns = Setup(list, { [0] = { size = 16, items = items } })
        ns.SellVendor()
        assert.equal(12, #game.used)
        assert.matches("Click Sell again", game.printed[1], 1, true)
    end)

    it("does nothing away from a vendor", function()
        local bags = { [0] = { size = 4, items = { [1] = { GREY, 1 } } } }
        local game, ns = Setup({ { 0, 1, GREY } }, bags, false)
        ns.SellVendor()
        assert.equal(0, #game.used)
        assert.matches("open a vendor first", game.printed[1], 1, true)
    end)
end)
