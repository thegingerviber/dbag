-- Settings: defaults, and upgrading from older versions of dbag
local helper = require("tests.helper")

describe("settings", function()
    local Logic
    before_each(function() Logic = helper.Logic() end)

    local defaults = { schema = 4, theme = "hunterpack", columns = 14, hidden = nil, assign = {}, minimap = { angle = 200 } }
    local function themeExists(id) return id == "hunterpack" or id == "blizzard" end

    it("fills in everything for a new install", function()
        local db = {}
        Logic.MigrateSettings(db, defaults, 4, themeExists)
        assert.equal("hunterpack", db.theme)
        assert.equal(14, db.columns)
        assert.same({ angle = 200 }, db.minimap)
    end)

    it("gives each setting its own copy, so changing one never changes the defaults", function()
        local db = {}
        Logic.MigrateSettings(db, defaults, 4, themeExists)
        db.minimap.angle = 10
        db.assign[123] = "ah"
        assert.equal(200, defaults.minimap.angle)
        assert.is_nil(defaults.assign[123])
    end)

    it("keeps your existing choices", function()
        local db = { schema = 4, theme = "blizzard", columns = 18, assign = { [5] = "vendor" } }
        Logic.MigrateSettings(db, defaults, 4, themeExists)
        assert.equal("blizzard", db.theme)
        assert.equal(18, db.columns)
        assert.equal("vendor", db.assign[5])
    end)

    it("removes settings for features that were taken out", function()
        local db = { schema = 3, model = 1, noModel = true, ahPost = true, ahUndercut = 5, ahDuration = 2,
            headingFont = "fancy", hidden = { ammo = true }, shortcutHint = true }
        Logic.MigrateSettings(db, defaults, 4, themeExists)
        for _, key in ipairs({ "model", "noModel", "ahPost", "ahUndercut", "ahDuration", "headingFont",
            "hidden", "shortcutHint" }) do
            assert.is_nil(db[key], key .. " should be gone")
        end
    end)

    it("widens 12 columns to 14 only when upgrading from before schema 4", function()
        local old = { schema = 3, columns = 12 }
        Logic.MigrateSettings(old, defaults, 4, themeExists)
        assert.equal(14, old.columns)
        local chosen = { schema = 4, columns = 12 }
        Logic.MigrateSettings(chosen, defaults, 4, themeExists)
        assert.equal(12, chosen.columns)
    end)

    it("falls back to the default theme if the saved one no longer exists", function()
        local db = { schema = 4, theme = "rifle" }
        Logic.MigrateSettings(db, defaults, 4, themeExists)
        assert.equal("hunterpack", db.theme)
    end)

    it("reports the version it upgraded from", function()
        local db = { schema = 2 }
        assert.equal(2, Logic.MigrateSettings(db, defaults, 4, themeExists))
        assert.equal(4, db.schema)
    end)
    describe("reset window to defaults", function()
        local shipped = { columns = 14, slotSize = 37, headerSize = 13, scale = 1, bgAlpha = 0.97, locked = false, point = nil,
            theme = "hunterpack", view = "categories" }

        it("puts every Window setting back", function()
            local db = { columns = 16, slotSize = 33, headerSize = 10, scale = 1.2, bgAlpha = 0.5, locked = true,
                point = { "CENTER", 10, 20 } }
            Logic.ResetWindow(db, shipped)
            assert.equal(14, db.columns); assert.equal(37, db.slotSize); assert.equal(13, db.headerSize)
            assert.equal(1, db.scale); assert.equal(0.97, db.bgAlpha); assert.is_false(db.locked)
            assert.is_nil(db.point)
        end)

        it("leaves everything else alone", function()
            local db = { theme = "horde", view = "onebag", pins = { [123] = true }, autoSell = true, columns = 20 }
            Logic.ResetWindow(db, shipped)
            assert.equal("horde", db.theme); assert.equal("onebag", db.view)
            assert.is_true(db.pins[123]); assert.is_true(db.autoSell)
        end)
    end)
end)

describe("auto-size window (KAN-52)", function()
    local L2 = require("tests.helper").Logic()
    -- a plain theme on a usual screen: 1024x768 window units
    local function Need(counts, over)
        local n = { counts = counts, roomW = 1365, roomH = 768, chromeW = 160, chromeH = 150,
            perSection = 26, spacing = 4, minH = 300 }
        for k, v in pairs(over or {}) do n[k] = v end
        return n
    end

    it("a light bag gets big slots", function()
        local r = L2.RecommendWindow(Need({ 8, 12, 4 }))
        assert.equal(40, r.slotSize)
        assert.equal(10, r.columns)
        assert.equal(1, r.scale)
    end)

    it("always fits inside 80% of the screen's height and 60% of its width", function()
        for _, counts in ipairs({ { 8 }, { 20, 40, 12, 6, 30 }, { 60, 60, 60, 20, 10, 10, 5 } }) do
            local need = Need(counts)
            local r = L2.RecommendWindow(need)
            local w, h = L2.WindowSizeFor(need, r.columns, r.slotSize)
            assert.is_true(w * r.scale <= need.roomW * 0.6 + 0.01, "too wide")
            assert.is_true(h * r.scale <= need.roomH * 0.8 + 0.01, "too tall")
        end
    end)

    it("a fuller bag gets more columns or smaller slots, never bigger ones", function()
        local light = L2.RecommendWindow(Need({ 8, 12, 4 }))
        local full = L2.RecommendWindow(Need({ 30, 50, 20, 12, 16 }))
        assert.is_true(full.slotSize <= light.slotSize)
        assert.is_true(full.columns >= light.columns or full.slotSize < light.slotSize)
    end)

    it("stays within the settings' own limits", function()
        for _, counts in ipairs({ {}, { 1 }, { 200, 200, 200 } }) do
            local r = L2.RecommendWindow(Need(counts))
            assert.is_true(r.columns >= 6 and r.columns <= 24)
            assert.is_true(r.slotSize >= 28 and r.slotSize <= 48)
            assert.is_true(r.scale >= 0.6 and r.scale <= 1.25)
        end
    end)

    it("turns the scale down only when even small slots won't fit", function()
        local r = L2.RecommendWindow(Need({ 200, 200, 200, 100 }, { roomH = 600 }))
        assert.equal(28, r.slotSize)
        assert.is_true(r.scale < 1)
        local need = Need({ 200, 200, 200, 100 }, { roomH = 600 })
        local _, h = L2.WindowSizeFor(need, r.columns, r.slotSize)
        assert.is_true(h * r.scale <= 600 * 0.8 + 0.01 or r.scale == 0.6)
    end)

    it("a narrow screen gets fewer columns than a wide one", function()
        local counts = { 30, 50, 20, 12, 16 }
        local wide = L2.RecommendWindow(Need(counts, { roomW = 1820 }))
        local narrow = L2.RecommendWindow(Need(counts, { roomW = 1024 }))
        local wW = L2.WindowSizeFor(Need(counts), wide.columns, wide.slotSize)
        local nW = L2.WindowSizeFor(Need(counts), narrow.columns, narrow.slotSize)
        assert.is_true(nW <= wW)
    end)
end)
