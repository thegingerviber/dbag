local Logic = require("tests.helper").Logic()

describe("category customising", function()
    local defaults = { "pinned", "equip", "cons", "misc", "vendor" }
    it("keeps your order and adds any new category at the end", function()
        assert.same({ "cons", "pinned", "equip", "misc", "vendor" }, Logic.CategoryOrder(defaults, { "cons", "pinned" }))
    end)
    it("ignores unknown and repeated ids", function()
        assert.same(defaults, Logic.CategoryOrder(defaults, { "gone", "pinned", "pinned" }))
        assert.same(defaults, Logic.CategoryOrder(defaults, nil))
    end)
    it("tidies a typed name, blank means the usual name", function()
        assert.equal("Potions", Logic.CategoryName("  Potions "))
        assert.is_nil(Logic.CategoryName("   "))
        assert.equal(24, #Logic.CategoryName(string.rep("a", 40)))
    end)
end)

describe("selling rule for gear", function()
    local sword = { equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = 7, sell = 50, ilvl = 12 }
    local cloth = { equipLoc = "", classID = 7, subclassID = 5, sell = 10, ilvl = 5 }
    local shirt = { equipLoc = "INVTYPE_BODY", classID = 4, subclassID = 1, sell = 10, ilvl = 1 }
    local pole = { equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 20, sell = 10, ilvl = 1 }
    it("sends gear at or below the quality", function()
        assert.is_true(Logic.VendorByRule({ quality = 1 }, sword, { quality = 1, ilvl = 0 }))
        assert.is_false(Logic.VendorByRule({ quality = 2 }, sword, { quality = 1, ilvl = 0 }))
    end)
    it("sends gear below the item level", function()
        assert.is_true(Logic.VendorByRule({ quality = 3 }, sword, { quality = -1, ilvl = 15 }))
        assert.is_false(Logic.VendorByRule({ quality = 3 }, sword, { quality = -1, ilvl = 12 }))
    end)
    it("never touches non-gear, shirts, fishing poles or unsellable gear", function()
        local rule = { quality = 4, ilvl = 100 }
        assert.is_false(Logic.VendorByRule({ quality = 1 }, cloth, rule))
        assert.is_false(Logic.VendorByRule({ quality = 1 }, shirt, rule))
        assert.is_false(Logic.VendorByRule({ quality = 1 }, pole, rule))
        assert.is_false(Logic.VendorByRule({ quality = 1 }, { equipLoc = "INVTYPE_HEAD", classID = 4, sell = 0 }, rule))
    end)
    it("does nothing when off", function()
        assert.is_false(Logic.VendorByRule({ quality = 0 }, sword, { quality = -1, ilvl = 0 }))
    end)
end)
