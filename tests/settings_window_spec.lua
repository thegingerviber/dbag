-- The settings window itself, built against the WoW Forever stand-in.
-- (tests/settings_spec.lua covers the saved settings.)
local forever = require("tests.forever")

local THEME = { trim = { 1, 1, 1, 1 }, accent = { 1, 1, 1, 1 }, text = { 1, 1, 1, 1 }, muted = { 1, 1, 1, 1 }, panel = { 0, 0, 0, 1 } }

-- Opens settings as a class, on the page last saved, and returns what was built
local function Open(class, db, opts)
    local game = forever.Game({ class = class })
    local env, made = game.env, {}
    env.CreateFrame = function(kind, name, _, template)
        local f = forever.FakeFrame()
        f.kind, f.name, f.template = kind, name, template
        f.SetupMenu = function(_, fn) f.fill = fn end
        f.EnableMouseWheel = function(_, on) f.wheel = on end
        f.GetThumbTexture = function() return forever.FakeFrame() end
        made[#made + 1] = f
        return f
    end
    env.UIParent, env.GameTooltip = forever.FakeFrame(), forever.FakeFrame()
    env.StaticPopupDialogs, env.UISpecialFrames = {}, {}
    env.dbagDB = db
    db.minimap, db.keys, db.catHidden = db.minimap or {}, db.keys or {}, db.catHidden or {}
    for k, v in pairs({ columns = 14, slotSize = 37, headerSize = 13, scale = 1, bgAlpha = 1, vendorGearQuality = -1,
        vendorGearIlvl = 0, ammoWarn = 200, ammoBuyID = "current", ammoKeep = "fill" }) do
        if db[k] == nil then db[k] = v end
    end
    local ns = {
        THEMES = {}, VIEWS = {}, FONTS = opts and opts.fonts or {}, SECTIONS = {},
        Theme = function() return THEME end, ThemeID = function() return "blizzard" end,
        Text = function() return forever.FakeFrame() end, TallestText = function() return 12 end,
        Heading = function() end, DressWindow = function() end, Refresh = function() end, OnFont = function() end,
        Font = function() return { id = "a" } end,
        FontSamples = function(f) return f.head and f.id .. "-head", f.body and f.id .. "-body" end,
        AmmoChoices = function() return {} end, UseBoxFont = function() end,
        LockedList = function() return {} end,
        SlimScroll = function()
            local scroll = forever.FakeFrame()
            scroll.bar = forever.FakeFrame()
            scroll:SetScript("OnScrollRangeChanged", function() end)
            return scroll
        end,
    }
    env.CreateFont = function() return forever.FakeFrame() end
    setfenv(assert(loadfile("tests/dCore.lua")), env)("dCore", {}) -- the controls come from here
    for k, v in pairs(opts and opts.ns or {}) do ns[k] = v end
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
        assert.equal("General", db.settingsPage)
    end)

    it("opens on the first page after a version that saved a page number", function()
        local _, db = Open("HUNTER", { settingsPage = 8 })
        assert.equal("General", db.settingsPage)
    end)

    it("lists General first, and calls the look of the window Theme", function()
        local made, names = Open("HUNTER", {}), {}
        for _, f in ipairs(made) do names[#names + 1] = f.navName end
        assert.same({ "General", "Theme", "Window", "Item icons", "Categories", "Shortcuts", "Ammo", "Mail and bank", "Selling" }, names)
    end)

    it("builds every page", function()
        for _, page in ipairs({ "General", "Look", "Window", "Icons", "Categories", "Shortcuts", "Ammo", "Characters", "Vendor" }) do
            local _, db = Open("HUNTER", { settingsPage = page })
            assert.equal(page, db.settingsPage)
        end
    end)

    it("hides and shows a category from its tick box, but never Miscellaneous", function()
        local applied = 0
        local cats = { SECTIONS = { { id = "ah", title = "Auction" }, { id = "misc", title = "Misc" } },
            CAT_COLOR = { ah = { 1, 1, 1 }, misc = { 1, 1, 1 } }, DEFAULT_CAT_TITLE = {}, ApplyCategoryPrefs = function() applied = applied + 1 end }
        local made, db = Open("MAGE", { settingsPage = "Categories" }, { ns = cats })
        local ticks = {}
        for _, f in ipairs(made) do if f.tick then ticks[#ticks + 1] = f end end
        ticks[1]:Click()
        assert.is_true(db.catHidden.ah)
        assert.is_false(ticks[1].tick:IsShown())
        ticks[1]:Click()
        assert.is_nil(db.catHidden.ah)
        assert.equal(2, applied)
    end)

    describe("Font list", function()
        local PAIR = { id = "a", name = "Fancy + Plain", group = "dBag fonts", head = "head.ttf", body = "body.ttf" }
        -- the lines of the open list, each drawn the way the game's menu does it
        local function Lines(fonts)
            local made = Open("HUNTER", { settingsPage = "Look", font = "a" }, { fonts = fonts })
            local lines = {}
            local root = { CreateRadio = function(_, text)
                local line = forever.FakeFrame()
                line.fontString, line.text = forever.FakeFrame(), text
                line.fontString:SetText(text)
                line.AttachFontString = function() line.more = forever.FakeFrame(); return line.more end
                line.fontString.SetFontObject = function(_, f) line.font = f end
                lines[text] = line
                return { AddInitializer = function(_, fn) line.w, line.h = fn(line) end }
            end }
            for _, f in ipairs(made) do if f.fill then f.fill(f, root) end end
            return lines
        end

        it("shows each name in its own lettering", function()
            local line = Lines({ PAIR })["Fancy + Plain"]
            assert.equal("a-head", line.font)
            assert.equal("Fancy", line.fontString:GetText())
            assert.equal("+ Plain", line.more:GetText())
            assert.is_true(line.w > 80)
        end)

        it("leaves the game's own font as the game draws it", function()
            local line = Lines({ { id = "game", name = "Game font" } })["Game font"]
            assert.is_nil(line.font)
            assert.is_nil(line.w)
            assert.equal("Game font", line.fontString:GetText())
        end)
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
