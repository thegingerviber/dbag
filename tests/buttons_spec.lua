-- Buttons that follow the theme (Buttons.lua)
local function Logic() local ns = {}; assert(loadfile("Logic.lua"))("dbag", ns); return ns.Logic end
local function Themes() local ns = {}; assert(loadfile("Theme.lua"))("dbag", ns); return ns end

-- A texture, font or button that remembers what's done to it
local function Thing(kind)
    local t = { kind = kind, alpha = 1, shown = true, scripts = {}, regions = {}, on = true }
    local m = {
        GetObjectType = function() return kind end,
        SetAlpha = function(self, a) self.alpha = a end,
        SetShown = function(self, v) self.shown = v end,
        SetVertexColor = function(self, r, g, b) self.color = { r, g, b } end,
        SetTextColor = function(self, r, g, b) self.color = { r, g, b } end,
        SetGradient = function(self, _, low, high) self.low, self.high = low, high end,
        CreateTexture = function(self) local r = Thing("Texture"); self.regions[#self.regions + 1] = r; return r end,
        SetTexture = function(self, f) self.file = f end,
        SetTexCoord = function(self, ...) self.coord = { ... } end,
        GetFontString = function(self) return self.words end,
        SetPoint = function(self, _, x) self.x = x end,
        GetHeight = function(self) return self.h or 20 end,
        GetWidth = function(self) return self.w or 100 end,
        SetWidth = function(self, w) self.w = w end,
        GetRegions = function(self) return unpack(self.regions) end,
        GetNormalFontObject = function(self) return self.normal end,
        GetHighlightFontObject = function(self) return self.over end,
        GetDisabledFontObject = function(self) return self.off end,
        SetNormalFontObject = function(self, f) self.normal = f end,
        SetHighlightFontObject = function(self, f) self.over = f end,
        SetDisabledFontObject = function(self, f) self.off = f end,
        IsEnabled = function(self) return self.on end,
        SetEnabled = function(self, v) self.on = v; self:Run(v and "OnEnable" or "OnDisable") end,
        HookScript = function(self, name, fn) self.scripts[name] = fn end,
        Run = function(self, name) self.scripts[name](self) end,
    }
    for _, k in ipairs({ "SetAllPoints", "ClearAllPoints", "SetSize", "SetHeight", "SetBlendMode", "CopyFontObject" }) do m[k] = function() end end
    return setmetatable(t, { __index = m })
end

local function Setup()
    local ns, repaint = Themes(), {}
    ns.Logic = Logic()
    assert(loadfile("Art.lua"))("dbag", ns)
    local current = "hunterpack"
    ns.Theme = function() return ns.THEME_BY_ID[current] end
    ns.Themed = function(fn) repaint[#repaint + 1] = fn; fn(ns.Theme()) end
    local chunk = assert(loadfile("Buttons.lua"))
    setfenv(chunk, setmetatable({ CreateFont = function() return Thing("Font") end, GameFontNormal = {},
        CreateColor = function(r, g, b) return { r, g, b } end }, { __index = _G }))
    chunk("dbag", ns)
    return ns, function(id) current = id; for _, fn in ipairs(repaint) do fn(ns.Theme()) end end
end

local function RedButton()
    local b = Thing("Button")
    b.regions = { Thing("Texture"), Thing("Texture"), Thing("FontString") }
    b.normal, b.over, b.off = "gold", "white", "grey"
    return b, b.regions[1], b.regions[3]
end

-- How bright a colour looks, for checking words against what's behind them
local function Light(c)
    local v = {}
    for i = 1, 3 do v[i] = c[i] <= 0.03928 and c[i] / 12.92 or ((c[i] + 0.055) / 1.055) ^ 2.4 end
    return 0.2126 * v[1] + 0.7152 * v[2] + 0.0722 * v[3]
end

describe("themed buttons", function()
    it("hide the red art on a painted theme, and bring it back on Blizzard's", function()
        local ns, Theme = Setup()
        Theme("kaldorei")
        local b, red, words = RedButton()
        ns.ButtonFace(b)
        local fill = b.regions[4]
        assert.equal(0, red.alpha)
        assert.equal(1, words.alpha)
        assert.is_true(fill.shown)
        assert.same({ ns.Theme().text[1], ns.Theme().text[2], ns.Theme().text[3] }, b.normal.color)
        Theme("blizzard")
        assert.equal(1, red.alpha)
        assert.is_false(fill.shown)
        assert.same({ "gold", "white", "grey" }, { b.normal, b.over, b.off })
        Theme("forsaken")
        assert.equal(0, red.alpha)
        assert.is_true(fill.shown)
    end)

    it("fade while they can't be used, but leave Blizzard's own look alone", function()
        local ns, Theme = Setup()
        local b = RedButton()
        ns.ButtonFace(b)
        b:SetEnabled(false); assert.equal(0.45, b.alpha)
        Theme("blizzard"); assert.equal(1, b.alpha)
        Theme("mage"); assert.equal(0.45, b.alpha)
        b:SetEnabled(true); assert.equal(1, b.alpha)
    end)

    it("darken while pressed, and not when greyed out", function()
        local ns, Theme = Setup()
        Theme("kaldorei")
        local b = RedButton()
        ns.ButtonFace(b)
        local fill = b.regions[4]
        local rest = fill.high[1]
        b:Run("OnMouseDown"); assert.is_true(fill.high[1] < rest)
        b:Run("OnMouseUp"); assert.equal(rest, fill.high[1])
        b:Run("OnMouseDown"); b:Run("OnHide"); assert.equal(rest, fill.high[1])
        b:SetEnabled(false); b:Run("OnMouseDown"); assert.equal(rest, fill.high[1])
    end)

    it("colour dBag's own symbols, or hide them where the game has its own", function()
        local ns, Theme = Setup()
        local b, icon = Thing("Button"), Thing("Texture")
        b.regions = { Thing("Texture"), icon }
        ns.ButtonFace(b, { icon = icon, gold = { 1, 0.89, 0.1 } })
        assert.equal(1, icon.alpha)
        assert.equal(ns.ButtonInk(ns.Theme())[1], icon.color[1])
        Theme("blizzard")
        assert.same({ 1, 0.89, 0.1 }, icon.color)
        local c, cross = Thing("Button"), Thing("Texture")
        c.regions = { Thing("Texture"), cross }
        ns.ButtonFace(c, { icon = cross })
        assert.is_false(cross.shown)
        Theme("priest")
        assert.is_true(cross.shown)
    end)

    it("use the theme's own symbols where it has a set, and the plain ones elsewhere", function()
        local ns, Theme = Setup()
        local b, icon = Thing("Button"), Thing("Texture")
        b.regions = { icon }
        ns.ButtonFace(b, { icon = icon, gold = { 1, 0.89, 0.1 }, symbol = "Lock" })
        assert.is_truthy(icon.file:find("Hunter\\Icons", 1, true))
        assert.same({ 0.25, 0.5, 0, 0.5 }, icon.coord)
        b:SetSymbol("Letter")
        assert.same({ 0.25, 0.5, 0.5, 1 }, icon.coord)
        for _, id in ipairs({ "kaldorei", "blizzard" }) do
            Theme(id)
            assert.is_truthy(icon.file:find("Media\\Letter", 1, true))
            assert.same({ 0, 1, 0, 1 }, icon.coord)
        end
    end)

    it("put a symbol beside the words, only on themes with a set", function()
        local ns, Theme = Setup()
        local b = RedButton()
        b.words = b.regions[3]
        ns.ButtonFace(b, { symbol = "Done" })
        local mark = b.regions[#b.regions]
        assert.is_true(mark.shown)
        assert.equal(8, b.words.x)
        Theme("kaldorei")
        assert.is_false(mark.shown)
        assert.equal(0, b.words.x)
    end)

    it("have a symbols file for every set", function()
        local ns = Setup()
        local found = 0
        for folder in pairs(ns.ICON_SETS) do
            local f = assert(io.open("Media/" .. folder .. "/Icons.tga", "rb"), folder)
            assert.equal(18 + 128 * 64 * 4, #f:read("*a"))
            f:close()
        end
        for _, th in ipairs(ns.THEMES) do if ns.IconSet(th) then found = found + 1 end end
        assert.equal(11, found)
    end)

    it("are painted on a theme with button art, and filled on the others", function()
        local ns, Theme = Setup()
        local b = RedButton()
        ns.ButtonFace(b)
        local function Art()
            local out = {}
            for _, t in ipairs(b.regions) do
                if t.file and t.file:find("Hunter\\Buttons", 1, true) then out[#out + 1] = t end
            end
            return out
        end
        local art = Art()
        assert.equal(6, #art) -- two ends and a middle, and the same lit up
        assert.is_false(b.regions[4].shown)
        for _, t in ipairs(art) do assert.is_true(t.shown) end
        assert.near(34 / 48 * 20, art[1].w, 0.01)
        b.h = 24; b:Run("OnSizeChanged"); assert.equal(17, art[1].w)
        assert.near((4 + 34 + 130) / 256, art[3].coord[2], 1e-6) -- 66 wide at half size: 13 stitches
        b.w = 400; b:Run("OnSizeChanged"); assert.near((4 + 34 + 180) / 256, art[3].coord[2], 1e-6)
        b:Run("OnMouseDown"); assert.equal(0.7, art[1].color[1])
        b:Run("OnMouseUp"); assert.equal(1, art[1].color[1])
        for _, id in ipairs({ "kaldorei", "blizzard" }) do
            Theme(id)
            for _, t in ipairs(art) do assert.is_false(t.shown) end
            assert.equal(id == "kaldorei", b.regions[4].shown)
        end
        Theme("hunterpack")
        assert.is_true(art[1].shown)
    end)

    it("use the square art behind a symbol on its own", function()
        local ns = Setup()
        local b, icon = Thing("Button"), Thing("Texture")
        b.regions = { icon }
        ns.ButtonFace(b, { icon = icon, symbol = "Gear" })
        local n = 0
        for _, t in ipairs(b.regions) do
            if t.file and t.file:find("Hunter\\Buttons", 1, true) then
                n = n + 1
                assert.same({ 4 / 256, 52 / 256, 64 / 128, 112 / 128 }, t.coord)
            end
        end
        assert.equal(2, n)
    end)

    it("use the long art behind a symbol on a wide button", function()
        local ns = Setup()
        local b, icon = Thing("Button"), Thing("Texture")
        b.regions = { icon }
        ns.ButtonFace(b, { icon = icon, symbol = "Letter", wide = true })
        local n = 0
        for _, t in ipairs(b.regions) do
            if t.file and t.file:find("Hunter\\Buttons", 1, true) then
                n = n + 1
                assert.equal(4 / 128, t.coord[3])
            end
        end
        assert.equal(6, n)
    end)

    it("have a buttons file for every painted set, dark enough for the words", function()
        local ns = Setup()
        for folder, art in pairs(ns.BUTTON_ART) do
            local f = assert(io.open("Media/" .. folder .. "/Buttons.tga", "rb"), folder)
            local data = f:read("*a")
            f:close()
            assert.equal(18 + 256 * 128 * 4, #data)
            assert.is_true(art.cap > 0 and art.cap < 124)
            local theme
            for _, th in ipairs(ns.THEMES) do if ns.ButtonArt(th) and ns.ART_SETS[th.art].folder == folder then theme = th end end
            for _, at in ipairs({ { 128, 28 }, { 28, 88 } }) do -- the middle of each button; the file starts at the bottom row
                local i = 18 + ((127 - at[2]) * 256 + at[1]) * 4
                local blue, green, red, alpha = data:byte(i + 1, i + 4)
                assert.is_true(alpha >= 250)
                local ratio = (Light(ns.ButtonInk(theme)) + 0.05) / (Light({ red / 255, green / 255, blue / 255 }) + 0.05)
                assert.is_true(ratio >= 4.5, folder .. " contrast " .. ratio)
            end
        end
    end)

    it("have words that stand out on every painted theme", function()
        local ns, logic = Themes(), Logic()
        for _, th in ipairs(ns.THEMES) do
            if not th.native then
                local top = logic.ButtonShades(th.dark)
                local ratio = (Light(th.text) + 0.05) / (Light(top) + 0.05)
                assert.is_true(ratio >= 4.5, th.id .. " contrast " .. ratio)
            end
        end
    end)
end)
