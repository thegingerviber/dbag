-- Buttons that follow the theme (Buttons.lua)
local helper = require("tests.helper")

-- A texture, font or button that remembers what's done to it
local function Thing(kind)
    local t = { kind = kind, alpha = 1, shown = true, scripts = {}, regions = {}, on = true }
    local m = {
        GetObjectType = function() return kind end,
        SetAlpha = function(self, a) self.alpha = a end,
        SetShown = function(self, v) self.shown = v end,
        SetVertexColor = function(self, r, g, b) self.color = { r, g, b } end,
        SetTextColor = function(self, r, g, b) self.color = { r, g, b } end,
        CreateTexture = function(self) local r = Thing("Texture"); self.regions[#self.regions + 1] = r; return r end,
        SetTexture = function(self, f) self.file = f end,
        SetTexCoord = function(self, ...) self.coord = { ... } end,
        GetFontString = function(self) return self.words end,
        SetPoint = function(self, _, x) self.x = x end,
        GetHeight = function(self) return self.h or 20 end,
        GetWidth = function(self) return self.w or 100 end,
        GetSize = function(self) return self.w or 100, self.h or 20 end,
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

local function Themes()
    local ns, env = {}, setmetatable({ CreateFont = function() return Thing("Font") end, GameFontNormal = {} }, { __index = _G }) -- dCore makes one global, so keep it to this test
    setfenv(assert(loadfile("tests/dCore.lua")), env)("dCore", {})
    setfenv(assert(loadfile("Theme.lua")), env)("dbag", ns)
    return ns, env.dCore
end

local function Setup()
    local ns, dCore = Themes()
    local repaint = {}
    assert(loadfile("Art.lua"))("dbag", ns)
    local current = "hunterpack"
    ns.Theme = function() return ns.THEME_BY_ID[current] end
    ns.Themed = function(fn) repaint[#repaint + 1] = fn; fn(ns.Theme()) end
    local chunk = assert(loadfile("Buttons.lua"))
    setfenv(chunk, setmetatable({ dCore = dCore }, { __index = _G }))
    chunk("dbag", ns)
    return ns, function(id) current = id; for _, fn in ipairs(repaint) do fn(ns.Theme()) end end, dCore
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
        local ns, Theme, dCore = Setup()
        Theme("kaldorei")
        local b, red, words = RedButton()
        ns.ButtonFace(b)
        local fill = b.regions[4]
        assert.equal(0, red.alpha)
        assert.equal(1, words.alpha)
        assert.is_true(fill.shown)
        local c = dCore.Ink(ns.Theme())
        assert.same({ c[1], c[2], c[3] }, b.normal.color)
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
        b:Run("OnMouseDown"); assert.equal(0.7, fill.color[1])
        b:Run("OnMouseUp"); assert.equal(1, fill.color[1])
        b:Run("OnMouseDown"); b:Run("OnHide"); assert.equal(1, fill.color[1])
        b:SetEnabled(false); b:Run("OnMouseDown"); assert.equal(1, fill.color[1])
    end)

    it("colour dBag's own symbols, or hide them where the game has its own", function()
        local ns, Theme, dCore = Setup()
        local b, icon = Thing("Button"), Thing("Texture")
        b.regions = { Thing("Texture"), icon }
        ns.ButtonFace(b, { icon = icon, gold = { 1, 0.89, 0.1 } })
        assert.equal(1, icon.alpha)
        assert.equal(dCore.Ink(ns.Theme())[1], icon.color[1])
        Theme("blizzard")
        assert.same({ 1, 0.89, 0.1 }, icon.color)
        local c, cross = Thing("Button"), Thing("Texture")
        c.regions = { Thing("Texture"), cross }
        ns.ButtonFace(c, { icon = cross })
        assert.is_false(cross.shown)
        Theme("priest")
        assert.is_true(cross.shown)
    end)

    it("use the theme's own symbols, and the plain ones on Blizzard's", function()
        local ns, Theme = Setup()
        local b, icon = Thing("Button"), Thing("Texture")
        b.regions = { icon }
        local face = ns.ButtonFace(b, { icon = icon, gold = { 1, 0.89, 0.1 }, symbol = "Lock" })
        assert.is_truthy(icon.file:find("dCore\\Media\\Icons\\hunter", 1, true))
        assert.same({ 0.25, 0.5, 0, 0.5 }, icon.coord)
        face:SetSymbol("Letter")
        assert.same({ 0.25, 0.5, 0.5, 1 }, icon.coord)
        Theme("kaldorei")
        assert.is_truthy(icon.file:find("dCore\\Media\\Icons\\kaldorei", 1, true))
        Theme("blizzard")
        assert.is_truthy(icon.file:find("dCore\\Media\\Symbols\\Letter", 1, true))
        assert.same({ 0, 1, 0, 1 }, icon.coord)
    end)

    it("put a symbol beside the words, but not on Blizzard's", function()
        local ns, Theme = Setup()
        local b = RedButton()
        b.words = b.regions[3]
        ns.ButtonFace(b, { symbol = "Done" })
        local mark = b.regions[#b.regions]
        assert.is_true(mark.shown)
        assert.equal(8, b.words.x)
        Theme("blizzard")
        assert.is_false(mark.shown)
        assert.equal(0, b.words.x)
    end)

    it("have a symbols file for every painted theme", function()
        local ns, _, dCore = Setup()
        local found = 0
        for _, th in ipairs(ns.THEMES) do
            local file = dCore.Art("Icons", th)
            assert.equal(th.native or false, file == nil)
            if file then
                found = found + 1
                assert.equal(18 + 128 * 64 * 4, (helper.DCoreFile(file)), file)
            end
        end
        assert.equal(20, found)
    end)

    it("have a search symbol of their own for every theme, in its own file", function()
        local ns, Theme = Setup()
        local b, icon = Thing("Button"), Thing("Texture")
        b.regions = { icon }
        ns.ButtonFace(b, { icon = icon, gold = { 1, 0.89, 0.1 }, symbol = "Search" })
        local seen = {}
        for _, th in ipairs(ns.THEMES) do
            Theme(th.id)
            assert.is_truthy(icon.file:find(th.native and "Symbols\\Search" or "Search\\" .. th.art, 1, true), th.id)
            assert.same({ 0, 1, 0, 1 }, icon.coord)
            local side, size, data = th.native and 64 or 32, helper.DCoreFile(icon.file)
            assert.equal(18 + side * side * 4, size)
            assert.is_nil(data and seen[data], th.id .. " has another theme's symbol")
            if data then seen[data] = true end
        end
    end)

    it("are cut from the theme's own art, to fit their size", function()
        local ns, Theme = Setup()
        local b = RedButton()
        ns.ButtonFace(b)
        local function Art()
            local out = {}
            for _, t in ipairs(b.regions) do
                if t.file and t.file:find("dCore\\Media\\Buttons\\hunter", 1, true) then out[#out + 1] = t end
            end
            return out
        end
        local art = Art()
        assert.equal(6, #art) -- two ends and a middle, and the same lit up
        for _, t in ipairs(art) do assert.is_true(t.shown) end
        assert.near(34 / 48 * 20, art[1].w, 0.01)
        b.h = 24; b:Run("OnSizeChanged"); assert.equal(17, art[1].w)
        assert.near((4 + 34 + 130) / 256, art[3].coord[2], 1e-6) -- 66 wide at half size: 13 stitches
        b.w = 400; b:Run("OnSizeChanged"); assert.near((4 + 34 + 180) / 256, art[3].coord[2], 1e-6)
        Theme("kaldorei") -- no stitches: cut to the pixel
        assert.is_truthy(art[1].file:find("dCore\\Media\\Buttons\\kaldorei", 1, true))
        b.w = 100; b:Run("OnSizeChanged"); assert.near((4 + 34 + 132) / 256, art[3].coord[2], 1e-6)
        Theme("blizzard")
        for _, t in ipairs(art) do assert.is_false(t.shown) end
        Theme("hunterpack")
        assert.is_true(art[1].shown)
    end)

    it("light up the chosen one of a set, with an edge, and darken the rest", function()
        local ns, Theme, dCore = Setup()
        Theme("kaldorei")
        local b, words = Thing("Button"), Thing("FontString")
        local face = ns.ButtonFace(b, { text = words, choice = true })
        local ring, lit = {}, 0
        local function Look()
            ring, lit = {}, 0
            for _, t in ipairs(b.regions) do
                if t.file and t.file:find("dCore\\Media\\Shapes\\Chosen", 1, true) then ring[#ring + 1] = t
                elseif t.shown and t.file and t.file:find("Buttons\\kaldorei", 1, true) then lit = lit + 1 end
            end
        end
        Look()
        assert.equal(3, #ring); assert.is_false(ring[1].shown); assert.equal(6, lit)
        assert.equal(0.7, b.regions[1].color[1]); local ink = dCore.Ink(ns.Theme())
        assert.same({ ink[1], ink[2], ink[3] }, words.color)
        face:SetChosen(true); Look()
        assert.is_true(ring[1].shown); assert.equal(9, lit); assert.equal(1, b.regions[1].color[1])
        assert.is_true(words.color[1] > 0.95)
        words.color = "Blizzard's"
        Theme("blizzard"); Look()
        assert.is_false(ring[1].shown); assert.equal("Blizzard's", words.color) -- left to the button's owner
        Theme("mage"); Look(); assert.is_true(ring[2].shown)
    end)

    it("use the square art behind a symbol on its own", function()
        local ns = Setup()
        local b, icon = Thing("Button"), Thing("Texture")
        b.regions = { icon }
        ns.ButtonFace(b, { icon = icon, symbol = "Gear" })
        local n = 0
        for _, t in ipairs(b.regions) do
            if t.file and t.file:find("dCore\\Media\\Buttons\\hunter", 1, true) then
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
            if t.file and t.file:find("dCore\\Media\\Buttons\\hunter", 1, true) then
                n = n + 1
                assert.equal(4 / 128, t.coord[3])
            end
        end
        assert.equal(6, n)
    end)

    it("have a buttons file for every painted theme, dark enough for the words", function()
        local ns, _, dCore = Setup()
        local found = 0
        for _, th in ipairs(ns.THEMES) do
            local file = dCore.Art("Buttons", th)
            assert.equal(th.native or false, file == nil)
            if file then
                found = found + 1
                local size, data = helper.DCoreFile(file)
                assert.equal(18 + 256 * 128 * 4, size, file)
                for _, box in ipairs(data and { { 60, 200, 20, 36 }, { 16, 40, 78, 98 } } or {}) do -- where the words and symbols go
                    local sum, n = { 0, 0, 0 }, 0
                    for y = box[3], box[4] do
                        for x = box[1], box[2] do
                            local at = 18 + ((127 - y) * 256 + x) * 4 -- the file starts at the bottom row
                            local blue, green, red, alpha = data:byte(at + 1, at + 4)
                            assert.equal(255, alpha)
                            sum[1], sum[2], sum[3], n = sum[1] + red, sum[2] + green, sum[3] + blue, n + 1
                        end
                    end
                    for k = 1, 3 do sum[k] = sum[k] / n / 255 end
                    local ratio = (Light(dCore.Ink(th)) + 0.05) / (Light(sum) + 0.05)
                    assert.is_true(ratio >= 4.5, th.id .. " contrast " .. ratio)
                    for k = 1, 3 do sum[k] = math.min(sum[k] * 1.5, 1) end -- a chosen one, lit up
                    ratio = (Light({ 1, 0.96, 0.88 }) + 0.05) / (Light(sum) + 0.05)
                    assert.is_true(ratio >= 4.5, th.id .. " chosen contrast " .. ratio)
                end
            end
        end
        assert.equal(20, found)
    end)

    it("have a mail pouch for the Send to alts window in every painted theme", function()
        local ns = Setup()
        local files = { "Media/Pouch.tga", "Media/PouchEdge.tga" }
        for _, th in ipairs(ns.THEMES) do
            if th.art then files[#files + 1] = "Media/" .. ns.ART_SETS[th.art].folder .. "/Pouch.tga" end
        end
        assert.is_true(#files > 20)
        for i = 1, #files do
            if not files[i]:find("Edge") then
                local strap = files[i]:gsub("Pouch%.tga", "PouchStrap.tga")
                local f = assert(io.open(strap, "rb"), strap)
                assert.equal(18 + 32 * 64 * 4, f:seek("end"), strap)
                f:close()
            end
        end
        for _, path in ipairs(files) do
            local f = assert(io.open(path, "rb"), path)
            local head = f:read(18)
            assert.equal(18 + 512 * 256 * 4, f:seek("end"), path)
            assert.same({ 2, 512, 256, 32 }, { head:byte(3), head:byte(13) + head:byte(14) * 256, head:byte(15) + head:byte(16) * 256, head:byte(17) })
            f:close()
        end
    end)

    it("have all three painted backgrounds in every theme that lists them", function()
        local ns = Setup()
        assert(loadfile("Window.lua"))("dbag", ns)
        for id in pairs(ns.PAINTED_BACKS) do
            for _, name in ipairs({ "BackBags", "BackMail" }) do
                local path = "Media/" .. ns.ART_SETS[id].folder .. "/" .. name .. ".tga"
                local f = assert(io.open(path, "rb"), path)
                local lo, hi = f:read(18):byte(13, 14) -- the width: a power of two, and square
                local size = lo + hi * 256
                assert.is_true(size == 512 or size == 1024, path)
                assert.equal(18 + size * size * 4, f:seek("end"), path)
                f:close()
            end
            local file = ns.ArtFile(ns.ART_SETS[id], "BackSettings")
            local size = helper.DCoreFile(file)
            assert.is_true(size == 18 + 512 * 512 * 4 or size == 18 + 1024 * 1024 * 4, file)
        end
    end)
end)
