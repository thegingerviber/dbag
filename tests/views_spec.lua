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
        assert.equal("Argent Dawn", Logic.RealmOf("Honkychonk-Argent Dawn"))
        assert.equal("", Logic.RealmOf("Grizzwald-"))
        assert.equal("Some-Realm", Logic.RealmOf("Name-Some-Realm"))
        assert.equal(Logic.RealmOf("Grizzwald-"), Logic.RealmOf("Honkychonk-"))
    end)
end)
