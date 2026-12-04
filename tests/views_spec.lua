-- Viewing your bank and your other characters
local helper = require("tests.helper")

describe("viewing your bank and alts", function()
    local Logic
    before_each(function() Logic = helper.Logic() end)

    it("shows your own bags live", function()
        assert.equal("live", Logic.ViewKind("Me-Realm", "Me-Realm", "bags", false))
    end)

    it("shows your bank live only while you're at a banker", function()
        assert.equal("live", Logic.ViewKind("Me-Realm", "Me-Realm", "bank", true))
        assert.equal("saved", Logic.ViewKind("Me-Realm", "Me-Realm", "bank", false))
    end)

    it("always shows another character from their saved snapshot", function()
        assert.equal("saved", Logic.ViewKind("Alt-Realm", "Me-Realm", "bags", true))
        assert.equal("saved", Logic.ViewKind("Alt-Realm", "Me-Realm", "bank", true))
    end)

    it("counts used and total slots in a snapshot", function()
        local bags = { { size = 16, items = { [1] = {}, [5] = {} } }, { size = 10, items = { [10] = {} } } }
        assert.same({ 3, 26 }, { Logic.SnapshotCounts(bags) })
        assert.same({ 0, 0 }, { Logic.SnapshotCounts(nil) })
    end)

    it("says how long ago a snapshot was taken", function()
        assert.equal("just now", Logic.Ago(20))
        assert.equal("1 minute ago", Logic.Ago(60))
        assert.equal("5 minutes ago", Logic.Ago(300))
        assert.equal("2 hours ago", Logic.Ago(7300))
        assert.equal("1 day ago", Logic.Ago(86400))
        assert.equal("3 days ago", Logic.Ago(3 * 86400 + 5))
        assert.equal("just now", Logic.Ago(nil))
    end)
end)

describe("character keys", function()
    local Logic
    before_each(function() Logic = helper.Logic() end)

    it("reads the realm from a character key, including WoW Forever's blank realm", function()
        assert.equal("Argent Dawn", Logic.RealmOf("Thrallson-Argent Dawn"))
        assert.equal("", Logic.RealmOf("Grizzwald-"))
        assert.equal("Some-Realm", Logic.RealmOf("Name-Some-Realm"))
        assert.equal(Logic.RealmOf("Grizzwald-"), Logic.RealmOf("Thrallson-"))
    end)
end)

describe("ammo words", function()
    local Logic = require("tests.helper").Logic()
    it("names projectile kinds", function()
        assert.equal("arrows", Logic.AmmoKind(2))
        assert.equal("bullets", Logic.AmmoKind(3))
        assert.equal("rounds", Logic.AmmoKind(0))
    end)
    it("lists what's there, biggest first, and skips none", function()
        assert.same({ { 1796, "bullets" } }, Logic.AmmoParts({ arrows = 0, bullets = 1796, rounds = 0 }))
        assert.same({ { 400, "arrows" }, { 200, "bullets" } }, Logic.AmmoParts({ arrows = 400, bullets = 200 }))
        assert.same({}, Logic.AmmoParts({}))
    end)
end)

describe("bag space", function()
    local Logic = require("tests.helper").Logic()
    local bags = {
        { id = 0, size = 16, used = 12, general = true, name = "Backpack" },
        { id = 1, size = 14, used = 14, general = true, name = "Bag" },
        { id = 2, size = 10, used = 4, general = false, name = "Quiver" },
        { id = 3, size = 12, used = 0, general = false, name = "Herb Pouch" },
        { id = 4, size = 0, used = 0, general = false, name = "Empty socket" },
    }
    it("counts only ordinary bags as loot space", function()
        local s = Logic.SpaceSummary(bags)
        assert.equal(30, s.total); assert.equal(26, s.used); assert.equal(4, s.free)
    end)
    it("lists each special bag on its own, skipping bag slots with no bag", function()
        local s = Logic.SpaceSummary(bags)
        assert.equal(2, #s.specials)
        assert.equal("Quiver", s.specials[1].name); assert.equal(6, s.specials[1].free)
        assert.equal(12, s.specials[2].free)
    end)
    it("warns when loot space is nearly gone", function()
        assert.is_true(Logic.SpaceLow(2, 80))
        assert.is_true(Logic.SpaceLow(7, 80))
        assert.is_false(Logic.SpaceLow(20, 80))
        assert.is_false(Logic.SpaceLow(0, 0))
    end)
end)

describe("mail alts", function()
    local Logic = require("tests.helper").Logic()
    local chars = {
        { key = "Me-Realm", rec = { name = "Me", faction = "Horde" } },
        { key = "Bob-Realm", rec = { name = "Bob", faction = "Horde" } },
        { key = "Ann-Realm", rec = { name = "Ann", faction = "Horde" } },
        { key = "Ally-Realm", rec = { name = "Ally", faction = "Alliance" } },
        { key = "Old-Realm", rec = { name = "Old" } },
    }
    it("leaves out you and the other faction, keeps alts not seen since faction was saved", function()
        assert.same({ "Ann", "Bob", "Old" }, Logic.MailAlts(chars, "Me-Realm", "Horde"))
    end)
    it("puts the most recently mailed first", function()
        assert.same({ "Old", "Bob", "Ann" }, Logic.MailAlts(chars, "Me-Realm", "Horde", { Old = 20, Bob = 10 }))
    end)
    it("fits buttons, keeping room for the more button when they don't all fit", function()
        assert.same({ 3, false }, { Logic.FitButtons({ 50, 50, 50 }, 200, 4, 22) })
        assert.same({ 3, true }, { Logic.FitButtons({ 50, 50, 50, 50 }, 200, 4, 22) })
        assert.same({ 0, true }, { Logic.FitButtons({ 80 }, 40, 4, 22) })
    end)
end)
