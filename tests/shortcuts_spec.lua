-- Item shortcuts: which click does what
local helper = require("tests.helper")

describe("item shortcuts", function()
    local Logic, keys
    before_each(function()
        Logic = helper.Logic()
        keys = { ah = "ctrl", vendor = "alt", lock = "ctrlalt" }
    end)

    it("matches the default clicks", function()
        assert.equal("ah", Logic.ShortcutFor(keys, "LeftButton", true, false, false))
        assert.equal("vendor", Logic.ShortcutFor(keys, "LeftButton", false, true, false))
        assert.equal("lock", Logic.ShortcutFor(keys, "LeftButton", true, true, false))
    end)

    it("needs the modifiers to match exactly", function()
        assert.is_nil(Logic.ShortcutFor(keys, "LeftButton", false, true, true))  -- Shift+Alt isn't Alt
        assert.is_nil(Logic.ShortcutFor(keys, "LeftButton", false, false, false)) -- a plain click
        assert.is_nil(Logic.ShortcutFor(keys, "RightButton", true, false, false)) -- wrong button
    end)

    it("leaves Shift+click alone (linking and splitting stacks)", function()
        for _, c in ipairs(Logic.CLICKS) do
            assert.is_false(c.shift == true and not c.alt and not c.ctrl, c.text .. " is a plain Shift click")
        end
    end)

    it("uses the click you choose, including right-clicks", function()
        Logic.SetShortcut(keys, "ah", "ctrlright")
        assert.equal("ah", Logic.ShortcutFor(keys, "RightButton", true, false, false))
        assert.is_nil(Logic.ShortcutFor(keys, "LeftButton", true, false, false))
    end)

    it("never lets two actions share a click", function()
        local bumped = Logic.SetShortcut(keys, "vendor", "ctrl")
        assert.equal("ah", bumped)
        assert.equal("off", keys.ah)
        assert.equal("vendor", Logic.ShortcutFor(keys, "LeftButton", true, false, false))
    end)

    it("can turn an action off", function()
        Logic.SetShortcut(keys, "lock", "off")
        assert.is_nil(Logic.ShortcutFor(keys, "LeftButton", false, true, true))
        assert.is_nil(Logic.ClickText(keys, "lock"))
        assert.equal("Ctrl+click", Logic.ClickText(keys, "ah"))
    end)

    it("upgrades the old on/off switch", function()
        local themeOk = function() return true end
        local on = { schema = 4, shortcuts = true }
        Logic.MigrateSettings(on, { theme = "hunterpack" }, 4, themeOk)
        assert.same({ ah = "ctrl", vendor = "alt", mail = "altright", lock = "ctrlalt" }, on.keys)
        assert.is_nil(on.shortcuts)
        local off = { schema = 4, shortcuts = false }
        Logic.MigrateSettings(off, { theme = "hunterpack" }, 4, themeOk)
        assert.same({ ah = "off", vendor = "off", mail = "off", lock = "off" }, off.keys)
    end)

    it("repairs a missing or unknown click", function()
        local db = { schema = 4, keys = { ah = "banana" } }
        Logic.MigrateSettings(db, { theme = "hunterpack" }, 4, function() return true end)
        assert.same({ ah = "ctrl", vendor = "alt", mail = "altright", lock = "ctrlalt" }, db.keys)
    end)

    it("gives the new Mail to Alt shortcut its click only if that click is free", function()
        local db = { schema = 5, keys = { ah = "ctrl", vendor = "altright", lock = "ctrlalt" } }
        Logic.MigrateSettings(db, { theme = "blizzard" }, 5, function() return true end)
        assert.equal("off", db.keys.mail)
        assert.equal("altright", db.keys.vendor)
    end)

    it("moves a saved Shift+Alt+click choice to the default", function()
        local db = { schema = 5, keys = { ah = "ctrl", vendor = "alt", lock = "shiftalt" } }
        Logic.MigrateSettings(db, { theme = "blizzard" }, 5, function() return true end)
        assert.equal("ctrlalt", db.keys.lock)
    end)
end)
