-- What the upgrade arrows compare an item with, for every class and what's in
-- each hand. (The real gear is read in Core.lua; the rule is in Logic.lua.)
local Logic = require("tests.helper").Logic()
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

-- gear: { [slot] = { item level, equipLoc } }
local function Beat(equipLoc, gear, class, level)
    return Logic.WornLevel(equipLoc, function(slot)
        if gear[slot] then return gear[slot][1], gear[slot][2] end
    end, class or "MAGE", level or 60)
end

describe("upgrade arrows", function()
    it("compare bows, guns, wands, thrown weapons and relics with the ranged slot only", function()
        local gear = { [16] = { 10, "INVTYPE_WEAPON" }, [18] = { 50, "INVTYPE_RANGED" } }
        for _, loc in ipairs({ "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN", "INVTYPE_RELIC" }) do
            assert.equal(50, Beat(loc, gear))
            assert.equal(0, Beat(loc, { [16] = { 10, "INVTYPE_WEAPON" } }))
        end
    end)

    it("compare a one-hander with the main hand when the off hand holds a shield or off-hand item", function()
        for _, class in ipairs(CLASSES) do
            for _, off in ipairs({ "INVTYPE_SHIELD", "INVTYPE_HOLDABLE" }) do
                assert.equal(50, Beat("INVTYPE_WEAPON", { [16] = { 50, "INVTYPE_WEAPON" }, [17] = { 20, off } }, class))
            end
        end
    end)

    it("count an empty off hand only for classes that can fill it with a weapon, from the level they learn", function()
        local from = { ROGUE = 10, WARRIOR = 20, HUNTER = 20 }
        for _, class in ipairs(CLASSES) do
            for level = 1, 60 do
                local want = level >= (from[class] or 99) and 0 or 50
                assert.equal(want, Beat("INVTYPE_WEAPON", { [16] = { 50, "INVTYPE_WEAPON" } }, class, level), class .. level)
            end
        end
    end)

    it("compare with the weaker of two weapons, whatever the class", function()
        for _, class in ipairs(CLASSES) do
            for _, off in ipairs({ "INVTYPE_WEAPON", "INVTYPE_WEAPONOFFHAND" }) do
                assert.equal(30, Beat("INVTYPE_WEAPON", { [16] = { 50, "INVTYPE_WEAPON" }, [17] = { 30, off } }, class))
            end
        end
    end)

    it("compare anything for either hand with a two-hander, which fills both", function()
        for _, class in ipairs(CLASSES) do
            for _, loc in ipairs({ "INVTYPE_WEAPON", "INVTYPE_WEAPONMAINHAND", "INVTYPE_WEAPONOFFHAND", "INVTYPE_SHIELD",
                "INVTYPE_HOLDABLE", "INVTYPE_2HWEAPON" }) do
                assert.equal(50, Beat(loc, { [16] = { 50, "INVTYPE_2HWEAPON" } }, class))
            end
        end
    end)

    it("still count an empty slot as something to fill", function()
        assert.equal(0, Beat("INVTYPE_WEAPON", {}))
        assert.equal(0, Beat("INVTYPE_SHIELD", { [16] = { 50, "INVTYPE_WEAPON" } }))
        assert.equal(0, Beat("INVTYPE_FINGER", { [11] = { 40, "INVTYPE_FINGER" } }))
        assert.equal(30, Beat("INVTYPE_TRINKET", { [13] = { 40, "INVTYPE_TRINKET" }, [14] = { 30, "INVTYPE_TRINKET" } }))
        assert.is_nil(Beat("INVTYPE_BAG", {}))
    end)
end)
