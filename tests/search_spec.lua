-- What the search box matches
local helper = require("tests.helper")

describe("search", function()
    local Logic
    before_each(function() Logic = helper.Logic() end)

    local function item(t)
        return {
            info = { hyperlink = "|cff1eff00|Hitem:1|h[" .. (t.name or "Thing") .. "]|h|r",
                quality = t.quality or 1, isBound = t.bound },
            f = { bindType = t.bindType, ilvl = t.ilvl, equipLoc = t.equipLoc },
            cat = t.cat or "misc",
        }
    end
    local function find(text, e, filter, worn)
        return Logic.Matches(e, Logic.SplitWords(text), filter, worn)
    end

    it("splits on spaces and ignores capitals", function()
        assert.same({ "green", "boe" }, Logic.SplitWords("  Green   BoE "))
        assert.same({}, Logic.SplitWords(""))
    end)

    it("matches part of an item's name, any capitals", function()
        assert.is_true(find("leath", item { name = "Medium Leather" }))
        assert.is_false(find("cloth", item { name = "Medium Leather" }))
    end)

    it("shows everything when the box is empty", function()
        assert.is_true(find("", item {}))
    end)

    it("understands quality names", function()
        assert.is_true(find("green", item { quality = 2 }))
        assert.is_true(find("uncommon", item { quality = 2 }))
        assert.is_false(find("blue", item { quality = 2 }))
        assert.is_true(find("junk", item { quality = 0 }))
    end)

    it("tells BoE apart from soulbound", function()
        assert.is_true(find("boe", item { bindType = 2 }))
        assert.is_false(find("boe", item { bindType = 2, bound = true })) -- worn once, now bound
        assert.is_true(find("soulbound", item { bound = true }))
        assert.is_false(find("bound", item {}))
    end)

    it("finds upgrades over what you're wearing", function()
        local worn = function() return 20 end
        assert.is_true(find("upgrade", item { ilvl = 25, equipLoc = "INVTYPE_HEAD" }, nil, worn))
        assert.is_false(find("upgrade", item { ilvl = 15, equipLoc = "INVTYPE_HEAD" }, nil, worn))
        assert.is_false(find("upgrade", item { ilvl = 25, equipLoc = "INVTYPE_HEAD" }, nil, function() return nil end))
        assert.is_false(find("upgrade", item { ilvl = 25 }, nil, worn)) -- not wearable
    end)

    it("understands section names", function()
        assert.is_true(find("gear", item { cat = "equip" }))
        assert.is_true(find("reagents", item { cat = "reagent" }))
        assert.is_false(find("ammo", item { cat = "reagent" }))
    end)

    it("filters by item level", function()
        local e = item { ilvl = 30 }
        assert.is_true(find("ilvl>29", e))
        assert.is_false(find("ilvl>30", e))
        assert.is_true(find("ilvl<31", e))
        assert.is_true(find("ilvl=30", e))
    end)

    it("needs every word to match", function()
        local e = item { name = "Bracers of the Eagle", quality = 2, bindType = 2 }
        assert.is_true(find("green boe", e))
        assert.is_true(find("eagle green", e))
        assert.is_false(find("green soulbound", e))
    end)

    it("respects the sidebar filter", function()
        assert.is_true(find("", item { cat = "ammo" }, "ammo"))
        assert.is_false(find("", item { cat = "reagent" }, "ammo"))
    end)
end)
