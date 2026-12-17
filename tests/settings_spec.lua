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
