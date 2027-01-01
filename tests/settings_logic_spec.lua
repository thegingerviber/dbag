-- The settings pages' and selling order's pure logic (Logic.lua).
local ns = {}
assert(loadfile("Logic.lua"))("dbag", ns)
local Logic = ns.Logic

describe("the order things are sold in", function()
    it("is grey junk first, then anything else, then gear from the lowest quality", function()
        local list = {
            { 0, 1, 1, quality = 3, gear = true }, { 0, 2, 2, quality = 1 }, { 0, 3, 3, quality = 0, gear = true },
            { 0, 4, 4, quality = 2, gear = true }, { 0, 5, 5, quality = 0 }, { 0, 6, 6, quality = 4 },
        }
        local slots = {}
        for i, e in ipairs(Logic.SellOrder(list)) do slots[i] = e[2] end
        assert.same({ 3, 5, 2, 6, 4, 1 }, slots)
        assert.equal(1, list[1][2]) -- the list itself is left as it was
    end)

    it("copes with an item that hasn't loaded", function()
        assert.equal(2, #Logic.SellOrder({ { 0, 1, 1 }, { 0, 2, 2, quality = 0 } }))
    end)
end)

describe("the line of item names", function()
    it("names three at most and counts the rest", function()
        local line, more = Logic.NamesLine({ "A", "B", "C", "D", "E" })
        assert.equal("A, B, C", line)
        assert.equal(2, more)
    end)

    it("names fewer when they're long, but always one", function()
        local line, more = Logic.NamesLine({ ("x"):rep(60), "B" })
        assert.equal(60, #line)
        assert.equal(1, more)
        assert.equal("", (Logic.NamesLine({})))
    end)
end)

describe("the Window page", function()
    it("knows what had to shrink to fit the screen", function()
        assert.is_nil(Logic.FitNote(14, 37, 14, 37))
        assert.equal("slots", Logic.FitNote(14, 28, 14, 37))
        assert.equal("columns", Logic.FitNote(12, 37, 14, 37))
        assert.equal("both", Logic.FitNote(12, 28, 14, 37))
    end)

    it("keeps its own copy of the settings for Undo", function()
        local db = { scale = 1, slotSize = 37 }
        local s = Logic.WindowSnapshot(db)
        db.scale = 0.8
        assert.equal(1, s.scale)
        assert.equal(37, s.slotSize)
    end)
end)

describe("opening the bags at each place", function()
    local function DB(t) t.catHidden = t.catHidden or {}; return t end
    it("follows the one old tick until any of the three is changed", function()
        for _, was in ipairs({ true, false }) do
            local db = DB({ openAtVendor = was })
            for _, place in ipairs({ "vendor", "ah", "mail" }) do assert.equal(was, Logic.OpensAt(db, place)) end
            db.openAtVendor = not was -- the one tick, on an older dCore's page
            for _, place in ipairs({ "vendor", "ah", "mail" }) do assert.equal(not was, Logic.OpensAt(db, place)) end
            assert.is_nil(db.openAtAH); assert.is_nil(db.openAtMail)
        end
    end)

    it("changes only the place that was ticked", function()
        local db = DB({ openAtVendor = true })
        Logic.SetOpensAt(db, "ah", false)
        assert.same({ true, false, true }, { Logic.OpensAt(db, "vendor"), Logic.OpensAt(db, "ah"), Logic.OpensAt(db, "mail") })
        Logic.SetOpensAt(db, "vendor", false)
        assert.same({ false, false, true }, { Logic.OpensAt(db, "vendor"), Logic.OpensAt(db, "ah"), Logic.OpensAt(db, "mail") })
        Logic.SetOpensAt(db, "mail", false); Logic.SetOpensAt(db, "ah", true)
        assert.same({ false, true, false }, { Logic.OpensAt(db, "vendor"), Logic.OpensAt(db, "ah"), Logic.OpensAt(db, "mail") })
    end)

    it("always opens at the bank while dBag shows it, and beside Blizzard's only when asked", function()
        assert.is_true(Logic.OpensAt(DB({ useBank = true }), "bank"))
        assert.is_true(Logic.OpensAt(DB({ useBank = true, openAtBank = false }), "bank"))
        assert.is_false(Logic.OpensAt(DB({ useBank = false }), "bank")) -- as before the tick existed
        local db = DB({ useBank = false })
        Logic.SetOpensAt(db, "bank", true)
        assert.is_true(Logic.OpensAt(db, "bank")); assert.is_nil(db.openAtAH)
    end)
end)

describe("the coin on junk", function()
    local function DB(t) t.catHidden = t.catHidden or {}; return t end
    it("is on what Auto-sell will sell, and nothing else", function()
        local on = DB({ junkCoin = true, autoSell = true })
        assert.is_true(Logic.ShowsCoin(on, "vendor", false))
        assert.is_false(Logic.ShowsCoin(on, "misc", false))
        assert.is_false(Logic.ShowsCoin(on, "vendor", true)) -- locked: never sold
        assert.is_false(Logic.ShowsCoin(DB({ junkCoin = true, autoSell = false }), "vendor", false))
        assert.is_false(Logic.ShowsCoin(DB({ junkCoin = false, autoSell = true }), "vendor", false))
        assert.is_false(Logic.ShowsCoin(DB({ junkCoin = true, autoSell = true, catHidden = { vendor = true } }), "vendor", false))
    end)
end)

describe("Reset this page", function()
    local defaults = { openAtVendor = true, closeOnPlace = true, useBank = true, debug = false, showIlvl = true, showUpgrade = true,
        showBoe = true, newGlow = false, junkCoin = true, autoSell = false, autoRepair = false, vendorGearQuality = -1, vendorGearIlvl = 0,
        mailTo = "", showCounts = true, ammoWarn = 200, ammoBuy = false, ammoBuyID = "current", ammoKeep = "fill", slotSize = 37 }
    local function Changed()
        return { openAtVendor = false, openAtAH = true, openAtMail = false, openAtBank = true, closeOnPlace = false, useBank = false, debug = true,
            showIlvl = false, junkCoin = false, autoSell = true, autoRepair = true, vendorGearQuality = 2, vendorGearIlvl = 30, mailTo = "Alt", showCounts = false,
            ammoWarn = 0, ammoBuy = true, ammoBuyID = 5, ammoKeep = 1000, slotSize = 44, locks = { [5] = true }, assign = { [7] = "vendor" },
            keys = { ah = "off", vendor = "off", mail = "off", keep = "off" } }
    end
    it("puts back that page's settings and no other page's", function()
        for page, keys in pairs(Logic.PAGE_KEYS) do
            local db, was = Changed(), Changed()
            Logic.ResetPage(db, defaults, page)
            local mine = {}
            for _, k in ipairs(keys) do mine[k] = true; assert.equal(defaults[k], db[k], page .. " " .. k) end
            for k, v in pairs(was) do if not mine[k] then assert.same(v, db[k], page .. " left " .. k) end end
        end
    end)

    it("goes back to following one tick for opening the bags", function()
        local db = Changed()
        Logic.ResetPage(db, defaults, "General")
        db.catHidden = {}
        assert.same({ true, true, true, true }, { Logic.OpensAt(db, "vendor"), Logic.OpensAt(db, "ah"), Logic.OpensAt(db, "mail"), Logic.OpensAt(db, "bank") })
    end)

    it("puts the click shortcuts back, and leaves locked items and hand-sorted ones alone on every page", function()
        local db = Changed()
        Logic.ResetPage(db, defaults, "Shortcuts")
        assert.same(Logic.SHORTCUT_DEFAULTS, db.keys)
        for _, page in ipairs({ "General", "Icons", "Vendor", "Characters", "Ammo", "Shortcuts" }) do
            Logic.ResetPage(db, defaults, page)
            assert.same({ [5] = true }, db.locks); assert.same({ [7] = "vendor" }, db.assign)
        end
    end)
end)
