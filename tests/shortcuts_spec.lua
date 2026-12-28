-- Item shortcuts: which click does what
local helper = require("tests.helper")

describe("item shortcuts", function()
    local Logic, keys
    before_each(function()
        Logic = helper.Logic()
        keys = { ah = "ctrl", vendor = "alt", mail = "altright" }
    end)

    it("matches the default clicks", function()
        assert.equal("ah", Logic.ShortcutFor(keys, "LeftButton", true, false, false))
        assert.equal("vendor", Logic.ShortcutFor(keys, "LeftButton", false, true, false))
        assert.equal("mail", Logic.ShortcutFor(keys, "RightButton", false, true, false))
        assert.is_nil(Logic.ShortcutFor(keys, "LeftButton", true, true, false)) -- Ctrl+Alt+click: nothing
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
        Logic.SetShortcut(keys, "mail", "off")
        assert.is_nil(Logic.ShortcutFor(keys, "RightButton", false, true, false))
        assert.is_nil(Logic.ClickText(keys, "mail"))
        assert.equal("Ctrl+click", Logic.ClickText(keys, "ah"))
    end)

    it("upgrades the old on/off switch", function()
        local themeOk = function() return true end
        local on = { schema = 4, shortcuts = true }
        Logic.MigrateSettings(on, { theme = "hunterpack" }, 4, themeOk)
        assert.same({ ah = "ctrl", vendor = "alt", mail = "altright", keep = "ctrlright" }, on.keys)
        assert.is_nil(on.shortcuts)
        local off = { schema = 4, shortcuts = false }
        Logic.MigrateSettings(off, { theme = "hunterpack" }, 4, themeOk)
        assert.same({ ah = "off", vendor = "off", mail = "off", keep = "off" }, off.keys)
    end)

    it("repairs a missing or unknown click", function()
        local db = { schema = 4, keys = { ah = "banana" } }
        Logic.MigrateSettings(db, { theme = "hunterpack" }, 4, function() return true end)
        assert.same({ ah = "ctrl", vendor = "alt", mail = "altright", keep = "ctrlright" }, db.keys)
    end)

    it("gives the new Mail to Alt shortcut its click only if that click is free", function()
        local db = { schema = 5, keys = { ah = "ctrl", vendor = "altright" } }
        Logic.MigrateSettings(db, { theme = "blizzard" }, 5, function() return true end)
        assert.equal("off", db.keys.mail)
        assert.equal("altright", db.keys.vendor)
    end)

    it("gives locking its click only if that click is free, and keeps your choice", function()
        local db = { schema = 5, keys = { ah = "ctrlright", vendor = "alt", mail = "off" } }
        Logic.MigrateSettings(db, { theme = "blizzard" }, 5, function() return true end)
        assert.same({ ah = "ctrlright", vendor = "alt", mail = "off", keep = "off" }, db.keys)
        db.keys.ah, db.keys.keep = "off", "ctrlalt"
        Logic.MigrateSettings(db, { theme = "blizzard" }, 5, function() return true end) -- every time you log in
        assert.equal("ctrlalt", db.keys.keep)
        assert.equal("keep", Logic.ShortcutFor(db.keys, "LeftButton", true, true, false))
    end)

    it("removes the old lock-slot shortcut and its locked slots", function()
        local db = { schema = 5, keys = { ah = "ctrl", vendor = "alt", lock = "ctrlalt" }, lockedSlots = { ["0:1"] = true } }
        Logic.MigrateSettings(db, { theme = "blizzard" }, 5, function() return true end)
        assert.is_nil(db.keys.lock)
        assert.is_nil(db.lockedSlots)
    end)
end)

describe("/dbag commands (KAN-51)", function()
    local L2 = require("tests.helper").Logic()
    it("bare /dbag opens the settings", function()
        assert.equal("settings", (L2.SlashAction("")))
        assert.equal("settings", (L2.SlashAction("   ")))
        assert.equal("settings", (L2.SlashAction("CONFIG")))
    end)
    it("/dbag bags opens your bags", function()
        assert.equal("bags", (L2.SlashAction("bags")))
        assert.equal("bags", (L2.SlashAction("open")))
    end)
    it("keeps the other commands, with their argument", function()
        assert.same({ "view", "onebag" }, { L2.SlashAction("view OneBag") })
        assert.same({ "cols", "12" }, { L2.SlashAction("cols 12") })
        assert.same({ "theme", "orc" }, { L2.SlashAction("theme Orc") })
        assert.same({ "diagnostics", "report" }, { L2.SlashAction("report") })
        assert.same({ "clear", "light shot" }, { L2.SlashAction("clear Light Shot ") })
    end)
    it("shows the help for anything it doesn't know or that's missing its argument", function()
        assert.equal("help", (L2.SlashAction("help")))
        assert.equal("help", (L2.SlashAction("banana")))
        assert.equal("help", (L2.SlashAction("view sideways")))
        assert.equal("help", (L2.SlashAction("cols many")))
        assert.equal("help", (L2.SlashAction("clear")))
    end)
end)
