-- The settings window itself, built against the WoW Forever stand-in.
-- (tests/settings_spec.lua covers the saved settings.)
local forever = require("tests.forever")

local THEME = { trim = { 1, 1, 1, 1 }, accent = { 1, 1, 1, 1 }, text = { 1, 1, 1, 1 }, muted = { 1, 1, 1, 1 }, panel = { 0, 0, 0, 1 } }

-- Opens settings as a class, on the page last saved, and returns what was built
local function Open(class, db)
    local game = forever.Game({ class = class })
    local env, made = game.env, {}
    env.CreateFrame = function(kind, name, _, template)
        local f = forever.FakeFrame()
        f.kind, f.name, f.template = kind, name, template
        f.EnableMouseWheel = function(_, on) f.wheel = on end
        f.GetThumbTexture = function() return forever.FakeFrame() end
        made[#made + 1] = f
        return f
    end
    env.UIParent, env.GameTooltip = forever.FakeFrame(), forever.FakeFrame()
    env.StaticPopupDialogs, env.UISpecialFrames = {}, {}
    env.dbagDB = db
    db.minimap, db.keys = db.minimap or {}, db.keys or {}
    for k, v in pairs({ columns = 14, slotSize = 37, headerSize = 13, scale = 1, bgAlpha = 1, vendorGearQuality = -1,
        vendorGearIlvl = 0, ammoWarn = 200, ammoBuyID = "current", ammoKeep = "fill" }) do
        if db[k] == nil then db[k] = v end
    end
    local ns = {
        THEMES = {}, VIEWS = {}, FONTS = {}, SECTIONS = {},
        Theme = function() return THEME end, ThemeID = function() return "blizzard" end,
        Text = function() return forever.FakeFrame() end, TallestText = function() return 12 end,
        Heading = function() end, DressWindow = function() end, Refresh = function() end, OnFont = function() end,
        AmmoChoices = function() return {} end, UseBoxFont = function() end,
    }
    forever.Load(game, "Settings.lua", ns)
    ns.ToggleSettings()
    local panel
    for _, f in ipairs(made) do if f.name == "dbagSettingsFrame" then panel = f end end
    panel:GetScript("OnShow")(panel)
    return made, db
end

local function Find(made, test)
    for _, f in ipairs(made) do if test(f) then return f end end
end

describe("the settings window", function()
    it("has sliders that ignore the mouse wheel, so scrolling can't change what gets sold", function()
        for _, page in ipairs({ "Vendor", "Window", "Ammo" }) do
            local made, sliders = Open("HUNTER", { settingsPage = page }), 0
            for _, f in ipairs(made) do
                if f.kind == "Slider" then
                    sliders = sliders + 1
                    assert.is_nil(f:GetScript("OnMouseWheel"))
                    assert.is_not_true(f.wheel)
                end
            end
            assert.is_true(sliders > 0, "no sliders found on " .. page)
        end
    end)

    it("remembers its page by name, whichever class you're on", function()
        for _, class in ipairs({ "HUNTER", "MAGE" }) do
            local _, db = Open(class, { settingsPage = "Vendor" })
            assert.equal("Vendor", db.settingsPage)
        end
    end)

    it("opens on the first page when this class doesn't have the last one", function()
        local _, db = Open("MAGE", { settingsPage = "Ammo" })
        assert.equal("Look", db.settingsPage)
    end)

    it("takes over the page number saved by older versions", function()
        local _, db = Open("HUNTER", { settingsPage = 8 })
        assert.equal("Vendor", db.settingsPage)
        _, db = Open("HUNTER", { settingsPage = 99 })
        assert.equal("Look", db.settingsPage)
    end)

    describe("Mail to Alt name box", function()
        local db, box
        before_each(function()
            local made
            made, db = Open("HUNTER", { settingsPage = "Characters", mailTo = "Swift" })
            box = Find(made, function(f) return f.kind == "EditBox" end)
            -- as in the game, giving up the cursor fires OnEditFocusLost
            box.ClearFocus = function(self) self:GetScript("OnEditFocusLost")(self) end
        end)

        it("saves on Enter", function()
            box:SetText("  Bankalt ")
            box:GetScript("OnEnterPressed")(box)
            assert.equal("Bankalt", db.mailTo)
        end)

        it("drops a half-typed name when you click away", function()
            box:SetText("Ban")
            box:ClearFocus()
            assert.equal("Swift", db.mailTo)
            assert.equal("", box:GetText())
        end)

        it("keeps the recipient when Enter is pressed on an empty box", function()
            box:SetText("")
            box:GetScript("OnEnterPressed")(box)
            assert.equal("Swift", db.mailTo)
        end)
    end)
end)
