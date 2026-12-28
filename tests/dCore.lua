-- dCore: the look shared by all of Dave's addons. It's an addon of its own;
-- the others list it under ## Dependencies in their .toc, so the game always
-- loads it first, and won't load them if it's missing or switched off.
--
-- It makes one global, `dCore`. Every addon shares that one copy, so a change
-- here reaches all of them at once: add to it, but never rename or remove
-- anything an addon may already use.
-- It never reads or changes saved settings; the addon passes in a theme id.

local ADDON = ...

dCore = { VERSION = "0.4.0" } -- must match ## Version in dCore.toc
local dCore = dCore

local WHITE = "Interface\\Buttons\\WHITE8x8"
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

-- "#rrggbb" -> { r, g, b, 1 }
function dCore.Hex(h)
    local n = tonumber(h:sub(2), 16)
    return { math.floor(n / 65536) / 255, (math.floor(n / 256) % 256) / 255, (n % 256) / 255, 1 }
end
local Hex = dCore.Hex

----------------------------------------------------------------------
-- Themes
-- panel: window background; trim: light metal (edges, headings)
-- dark: shaded metal; accent: highlights; text, muted: words
-- art: the painted frame that goes with it, for addons that have the artwork
-- native: Blizzard's own look
-- Ids are saved in players' settings, so never rename or remove one.
----------------------------------------------------------------------
dCore.THEMES = {
    { id = "hunterpack", group = "Classes", name = "Hunter", art = "hunter",
      panel = Hex("#17120e"), trim = Hex("#c98f4e"), dark = Hex("#5a3a1e"), accent = Hex("#e0a25a"), text = Hex("#f3e2c4"), muted = Hex("#b39a7a") },
    { id = "roguekit", group = "Classes", name = "Rogue", art = "rogue",
      panel = Hex("#150f17"), trim = Hex("#c9a24e"), dark = Hex("#4a2a3f"), accent = Hex("#b867de"), text = Hex("#f1e6f3"), muted = Hex("#a894aa") },
    { id = "stormwind", group = "Races", name = "Human", art = "stormwind",
      panel = Hex("#10142a"), trim = Hex("#d4a73a"), dark = Hex("#1f3a7a"), accent = Hex("#e8c14a"), text = Hex("#f2ecd8"), muted = Hex("#a9b0c8") },
    { id = "ironforge", group = "Races", name = "Dwarf", art = "ironforge",
      panel = Hex("#181a22"), trim = Hex("#d9952e"), dark = Hex("#2b3a66"), accent = Hex("#e8a83a"), text = Hex("#f3e7d0"), muted = Hex("#aaa49a") },
    { id = "gnomeregan", group = "Races", name = "Gnome", art = "gnomeregan",
      panel = Hex("#181424"), trim = Hex("#e0a838"), dark = Hex("#4a2a6e"), accent = Hex("#3fd0ff"), text = Hex("#f2ead8"), muted = Hex("#a99fb8") },
    { id = "kaldorei", group = "Races", name = "Night Elf", art = "kaldorei",
      panel = Hex("#13101f"), trim = Hex("#c9b8ec"), dark = Hex("#3d2468"), accent = Hex("#9a6bff"), text = Hex("#ece6f6"), muted = Hex("#a49cba") },
    { id = "horde", group = "Races", name = "Orc", art = "horde",
      panel = Hex("#1c1210"), trim = Hex("#c9a065"), dark = Hex("#6b1a14"), accent = Hex("#d8352a"), text = Hex("#f3e6d6"), muted = Hex("#b09a8c") },
    { id = "mulgore", group = "Races", name = "Tauren", art = "mulgore",
      panel = Hex("#1e1610"), trim = Hex("#d2a35a"), dark = Hex("#6a3a1e"), accent = Hex("#2fb5a8"), text = Hex("#f3e6d0"), muted = Hex("#b3a08a") },
    { id = "forsaken", group = "Races", name = "Undead", art = "forsaken",
      panel = Hex("#16121c"), trim = Hex("#b8a98a"), dark = Hex("#4a2560"), accent = Hex("#8fe03a"), text = Hex("#ece6dc"), muted = Hex("#a59fae") },
    { id = "zandalari", group = "Races", name = "Troll", art = "zandalari",
      panel = Hex("#101818"), trim = Hex("#e0b040"), dark = Hex("#1f5f5a"), accent = Hex("#3fd4c4"), text = Hex("#f0ead8"), muted = Hex("#9fb0aa") },
    { id = "skyborne", group = "Races", name = "Skyborne", art = "skyborne",
      panel = Hex("#10142a"), trim = Hex("#e2b54a"), dark = Hex("#1e4a8a"), accent = Hex("#4fc3ff"), text = Hex("#f2f0ea"), muted = Hex("#a8b4c8") },
    { id = "paladin", group = "Classes", name = "Paladin", art = "paladin",
      panel = Hex("#10132a"), trim = Hex("#e8b840"), dark = Hex("#24408a"), accent = Hex("#ffd24a"), text = Hex("#f4efe2"), muted = Hex("#aab0c4") },
    { id = "warrior", group = "Classes", name = "Warrior", art = "warrior",
      panel = Hex("#1a1414"), trim = Hex("#d9a640"), dark = Hex("#7a1c18"), accent = Hex("#e03a2e"), text = Hex("#f2e8dc"), muted = Hex("#ada29a") },
    { id = "priest", group = "Classes", name = "Priest", art = "priest",
      panel = Hex("#16111e"), trim = Hex("#e2b85a"), dark = Hex("#4a2a6a"), accent = Hex("#f4d47a"), text = Hex("#f4eee4"), muted = Hex("#b0a6b8") },
    { id = "mage", group = "Classes", name = "Mage", art = "mage",
      panel = Hex("#0e1122"), trim = Hex("#e0a83a"), dark = Hex("#1e3a8a"), accent = Hex("#4fb8ff"), text = Hex("#eef2fa"), muted = Hex("#a2acc4") },
    { id = "warlock", group = "Classes", name = "Warlock", art = "warlock",
      panel = Hex("#140f18"), trim = Hex("#c9a24e"), dark = Hex("#4a2266"), accent = Hex("#7be03a"), text = Hex("#f0eae0"), muted = Hex("#a99eb0") },
    { id = "shaman", group = "Classes", name = "Shaman", art = "shaman",
      panel = Hex("#10141e"), trim = Hex("#c99a55"), dark = Hex("#1e3f7a"), accent = Hex("#4fb4ff"), text = Hex("#eef0f2"), muted = Hex("#a3acb8") },
    { id = "druid", group = "Classes", name = "Druid", art = "druid",
      panel = Hex("#0f150f"), trim = Hex("#c9a050"), dark = Hex("#2f5a24"), accent = Hex("#8ad04a"), text = Hex("#eef0e2"), muted = Hex("#a6ad98") },
    { id = "factionhorde", group = "Factions", name = "Horde", art = "factionhorde",
      panel = Hex("#1a1010"), trim = Hex("#c9a065"), dark = Hex("#7a1612"), accent = Hex("#e0352a"), text = Hex("#f3e6d6"), muted = Hex("#b09a8c") },
    { id = "factionalliance", group = "Factions", name = "Alliance", art = "factionalliance",
      panel = Hex("#0f1326"), trim = Hex("#e0b040"), dark = Hex("#1e3a8a"), accent = Hex("#4f8cff"), text = Hex("#f2efe6"), muted = Hex("#a8b0c8") },
    { id = "blizzard", group = "Standard", name = "Blizzard (standard UI)", native = true,
      panel = Hex("#16130f"), trim = Hex("#ffd100"), dark = Hex("#6b5428"), accent = Hex("#ffd100"), text = Hex("#ffffff"), muted = Hex("#c8c8c8") },
}

dCore.THEME_BY_ID = {}
for _, t in ipairs(dCore.THEMES) do dCore.THEME_BY_ID[t.id] = t end

-- Each class's own theme, which a new character starts on
dCore.CLASS_THEMES = { HUNTER = "hunterpack", ROGUE = "roguekit", PALADIN = "paladin", WARRIOR = "warrior",
    PRIEST = "priest", MAGE = "mage", WARLOCK = "warlock", SHAMAN = "shaman", DRUID = "druid" }

-- The theme to use: the saved one, or the class's own, or Hunter
function dCore.Resolve(id, classFile)
    return dCore.THEME_BY_ID[id] or dCore.THEME_BY_ID[dCore.CLASS_THEMES[classFile]] or dCore.THEME_BY_ID.hunterpack
end

-- Finds a theme from what a player types: its id or name, any capitals
function dCore.Find(text)
    text = (text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    -- names first: "horde" is the faction, though the Orc theme's id is "horde"
    for _, t in ipairs(dCore.THEMES) do if t.name:lower() == text then return t end end
    return dCore.THEME_BY_ID[text]
end

----------------------------------------------------------------------
-- What the player picked in one addon, so the others can match it. An addon
-- with its own Theme or Font setting calls Share when it starts and whenever
-- they change; one that has nothing picked follows dCore.shared, and asks to
-- be told of changes with OnShared. Nothing is saved here.
----------------------------------------------------------------------
dCore.shared = {} -- theme = a theme id, font = a font id; nil until shared
local followers = {}
function dCore.OnShared(fn) followers[#followers + 1] = fn end
function dCore.Share(themeId, fontId)
    local now = dCore.shared
    if now.theme == themeId and now.font == fontId then return end
    now.theme, now.font = themeId, fontId
    for _, fn in ipairs(followers) do fn(now) end
end

----------------------------------------------------------------------
-- Pictures: Media\<kind>\<theme's art>.tga, for the painted themes
--   Backs: a dim painted scene, square, for behind a window (dCore.Back)
--   Buttons: see dCore.ButtonFace    Icons: see dCore.Symbol
--   (dCore.Shape has shapes that are the same in every theme)
--   Scroll: a scroll bar, 64 x 256 (dBag's tools/make_scroll.py says how it's cut)
----------------------------------------------------------------------
function dCore.Art(kind, theme)
    return theme.art and (MEDIA .. kind .. "\\" .. theme.art) or nil
end

-- The part of a square picture that covers a w x h area without stretching.
-- It keeps the bottom, where the painted scenes are. For SetTexCoord.
function dCore.Cover(w, h)
    if not w or not h or w <= 0 or h <= 0 then return 0, 1, 0, 1 end
    if w >= h then return 0, 1, 1 - h / w, 1 end
    return 0.5 - w / h / 2, 0.5 + w / h / 2, 0, 1
end

-- Paints a window's background texture, w x h in size: the theme's scene, or
-- its plain colour
function dCore.Back(tex, theme, w, h, alpha)
    local file = dCore.Art("Backs", theme)
    if file then
        tex:SetTexture(file)
        tex:SetTexCoord(dCore.Cover(w, h))
        tex:SetVertexColor(1, 1, 1, alpha or 1)
    else
        tex:SetTexture(WHITE)
        tex:SetTexCoord(0, 1, 0, 1)
        tex:SetVertexColor(theme.panel[1], theme.panel[2], theme.panel[3], alpha or 1)
    end
end

-- A plain white shape, to be coloured or used as a mask (tools/make-shapes.py):
-- Node and Circle, each with a Ring; NodeGlow is twice the size of its square
function dCore.Shape(name) return MEDIA .. "Shapes\\" .. name end

-- White symbols, to be coloured: a grid four across and two down
local CELL = { SortArrows = 0, Lock = 1, Unlock = 2, Gear = 3, Close = 4, Letter = 5, Done = 6, Sell = 7 }
-- Puts a symbol on a texture. false on the Blizzard theme, which has none.
function dCore.Symbol(tex, name, theme)
    local file, n = dCore.Art("Icons", theme), CELL[name]
    if not (file and n) then return false end
    local x, y = n % 4, math.floor(n / 4)
    tex:SetTexture(file)
    tex:SetTexCoord(x / 4, (x + 1) / 4, y / 2, (y + 1) / 2)
    return true
end

----------------------------------------------------------------------
-- Fonts. The bundled ones are free under the SIL Open Font License; each
-- one's licence sits beside it in Media\Fonts.
-- head: titles and headings; body: everything else; grow: added to the size
-- cyrillic: has Russian letters too, so it's offered on a Russian game
-- Ids are saved in players' settings, so never rename or remove one.
----------------------------------------------------------------------
local OWN, GAME = MEDIA .. "Fonts\\", "Fonts\\"
local FIRA, FRIZ = OWN .. "FiraSans-Medium.ttf", GAME .. "FRIZQT__.TTF"
local BASE = STANDARD_TEXT_FONT or FRIZ -- the game's font as it was when dCore loaded

dCore.FONTS = {
    { id = "game", name = "Game font", cyrillic = true, all = true },
    { id = "philosopher", group = "dBag fonts", name = "Philosopher + Fira Sans", head = OWN .. "Philosopher-Regular.ttf", body = FIRA, cyrillic = true },
    { id = "marcellus", group = "dBag fonts", name = "Marcellus + Fira Sans", head = OWN .. "Marcellus-Regular.ttf", body = FIRA },
    { id = "almendra", group = "dBag fonts", name = "Almendra + Fira Sans", head = OWN .. "Almendra-Bold.ttf", body = FIRA },
    { id = "philosopherall", group = "dBag fonts", name = "Philosopher", head = OWN .. "Philosopher-Regular.ttf", body = OWN .. "Philosopher-Regular.ttf", cyrillic = true },
    { id = "barlow", group = "dBag fonts", name = "Barlow Condensed", head = OWN .. "BarlowCondensed-Medium.ttf", body = OWN .. "BarlowCondensed-Medium.ttf", grow = 1 }, -- it runs small
    { id = "friz", group = "WoW fonts", name = "Friz Quadrata", head = FRIZ, body = FRIZ },
    { id = "arial", group = "WoW fonts", name = "Arial Narrow", head = GAME .. "ARIALN.TTF", body = GAME .. "ARIALN.TTF" },
    { id = "morpheus", group = "WoW fonts", name = "Morpheus + Friz Quadrata", head = GAME .. "MORPHEUS.TTF", body = FRIZ },
    { id = "skurri", group = "WoW fonts", name = "Skurri + Friz Quadrata", head = GAME .. "SKURRI.TTF", body = FRIZ },
}
-- A font without the letters your game's language needs would show boxes
local locale = GetLocale and GetLocale() or "enUS"
dCore.FONT_BY_ID = {}
for i = #dCore.FONTS, 1, -1 do
    local f = dCore.FONTS[i]
    local fits = f.all or not (locale == "koKR" or locale == "zhCN" or locale == "zhTW" or (locale == "ruRU" and not f.cyrillic))
    if fits then dCore.FONT_BY_ID[f.id] = f else table.remove(dCore.FONTS, i) end
end
-- The font to use: the one with this id, or the game's own
function dCore.Font(id) return dCore.FONT_BY_ID[id] or dCore.FONT_BY_ID.game end

-- One addon's text. getId() says which font it uses now; after that changes,
-- call kit:Apply(). "Game font" leaves the text following the game (and any
-- addon that changes the game's fonts).
function dCore.TextKit(getId)
    local kit = { texts = {}, headings = {} }
    local function Font() return dCore.Font(getId()) end

    -- The chosen face at the game style's own size. If the file won't load,
    -- the game's own font stays.
    local function Face(fs, template)
        local font = Font()
        if not font.body then return end
        local _, size, flags = _G[template]:GetFont()
        if fs:SetFont(font.body, (size or 12) + (font.grow or 0), flags or "") == false then fs:SetFontObject(template) end
    end
    -- A new piece of text in one of the game's styles ("GameFontNormal")
    function kit:Text(parent, template, layer)
        local fs = parent:CreateFontString(nil, layer or "OVERLAY", template)
        self.texts[fs] = template
        Face(fs, template)
        return fs
    end
    -- A new title or heading, at a given size
    function kit:Heading(parent, size)
        local fs = parent:CreateFontString(nil, "OVERLAY")
        self.headings[fs] = size
        if fs:SetFont(Font().head or BASE, size, "") == false then fs:SetFont(BASE, size, "") end
        return fs
    end
    function kit:Apply()
        for fs, template in pairs(self.texts) do
            -- a style brings its own colour: keep the one in use
            local r, g, b, a = fs:GetTextColor()
            fs:SetFontObject(template)
            Face(fs, template)
            if r then fs:SetTextColor(r, g, b, a) end
        end
        for fs, size in pairs(self.headings) do
            if fs:SetFont(Font().head or BASE, size, "") == false then fs:SetFont(BASE, size, "") end
        end
    end
    return kit
end

----------------------------------------------------------------------
-- Painted buttons, the same as dBag's. The button stays the game's own
-- (UIPanelButtonTemplate) underneath, so clicks, greying out and tooltips work
-- as before; only what's drawn changes. The Blizzard theme keeps the red ones.
-- Buttons\<art>.tga is 256 x 128: a long one for words, whose ends keep their
-- shape, and a square one for symbols.
----------------------------------------------------------------------
local ART_W, ART_H = 256, 128
local LONG = { x = 4, y = 4, w = 248, h = 48 }
local SQUARE = { x = 4, y = 64, w = 48, h = 48 }
local CAP = 34 -- how wide the long one's ends are
local STITCH = { hunter = 10 } -- stitches this far apart: the middle is a whole number of them

-- The colour of a painted button's words and symbols: the theme's light text,
-- warmed halfway to its metal so they don't shout
function dCore.Ink(theme)
    local a, b = theme.text, theme.trim
    return { (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2, 1 }
end

local labels = {}
local function LabelFont(theme)
    local font = labels[theme.id]
    if not font then
        font = CreateFont("dCoreButtonLabel_" .. theme.id)
        font:CopyFontObject(GameFontNormal)
        local c = dCore.Ink(theme)
        font:SetTextColor(c[1], c[2], c[3])
        labels[theme.id] = font
    end
    return font
end

-- Dresses a button, once, after it has its own textures. symbol (optional)
-- makes it a square one showing that symbol instead of words on the painted
-- themes; the Blizzard theme then shows whatever the button had.
-- Returns an object with :Paint(theme).
function dCore.ButtonFace(b, symbol)
    local red = {} -- what the game draws
    for _, r in ipairs({ b:GetRegions() }) do
        if r:GetObjectType() == "Texture" then red[#red + 1] = r end
    end
    local normal, over, off = b:GetNormalFontObject(), b:GetHighlightFontObject(), b:GetDisabledFontObject()
    local face, shine, stitch, painted = {}, {}, 1, false -- shine: the same again, lit up under the mouse
    for i = 1, symbol and 1 or 3 do
        face[i] = b:CreateTexture(nil, "BACKGROUND", nil, 1)
        shine[i] = b:CreateTexture(nil, "HIGHLIGHT")
        shine[i]:SetBlendMode("ADD")
        shine[i]:SetAlpha(0.3)
    end
    for _, set in ipairs({ face, shine }) do
        if symbol then
            set[1]:SetAllPoints()
        else
            set[1]:SetPoint("TOPLEFT")
            set[1]:SetPoint("BOTTOMLEFT")
            set[3]:SetPoint("TOPRIGHT")
            set[3]:SetPoint("BOTTOMRIGHT")
            set[2]:SetPoint("TOPLEFT", set[1], "TOPRIGHT")
            set[2]:SetPoint("BOTTOMRIGHT", set[3], "BOTTOMLEFT")
        end
    end
    local icon
    if symbol then
        icon = b:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", 5, -5)
        icon:SetPoint("BOTTOMRIGHT", -5, 5)
    end
    local function Cut(t, x1, x2)
        local from = symbol and SQUARE or LONG
        t:SetTexCoord((from.x + x1) / ART_W, (from.x + x2) / ART_W, from.y / ART_H, (from.y + from.h) / ART_H)
    end
    local function Fit() -- ends as wide as the button's height asks for, and the middle to suit
        local width, height = b:GetSize()
        local scale = height / LONG.h
        if not painted or scale <= 0 then return end
        local w = math.min(CAP * scale, width / 2)
        local most = math.floor((LONG.w - 2 * CAP) / stitch)
        local fits = math.floor((width - 2 * w) / scale / stitch + 0.5)
        local middle = math.max(1, math.min(fits, most)) * stitch
        for _, set in ipairs({ face, shine }) do
            if symbol then
                Cut(set[1], 0, SQUARE.w)
            else
                set[1]:SetWidth(w)
                set[3]:SetWidth(w)
                Cut(set[1], 0, CAP)
                Cut(set[2], CAP, CAP + middle)
                Cut(set[3], LONG.w - CAP, LONG.w)
            end
        end
    end
    local pressed = false
    local function Shade()
        local shade = pressed and 0.7 or 1
        for _, t in ipairs(face) do t:SetVertexColor(shade, shade, shade) end
        b:SetAlpha(painted and not b:IsEnabled() and 0.45 or 1)
    end
    local function Press(on)
        pressed = on and b:IsEnabled() and true or false
        Shade()
    end
    b:HookScript("OnSizeChanged", Fit)
    b:HookScript("OnMouseDown", function() Press(true) end)
    b:HookScript("OnMouseUp", function() Press(false) end)
    b:HookScript("OnHide", function() Press(false) end)
    b:HookScript("OnEnable", function() Press(false) end)
    b:HookScript("OnDisable", function() Press(false) end)

    local dress = {}
    function dress:Paint(theme)
        local file = dCore.Art("Buttons", theme)
        painted, stitch = file ~= nil, STITCH[theme.art] or 1
        for _, r in ipairs(red) do r:SetAlpha(painted and 0 or 1) end
        for _, set in ipairs({ face, shine }) do
            for _, t in ipairs(set) do
                if file then t:SetTexture(file) end
                t:SetShown(painted)
            end
        end
        if icon then
            icon:SetShown(dCore.Symbol(icon, symbol, theme))
            local c = dCore.Ink(theme)
            icon:SetVertexColor(c[1], c[2], c[3])
        end
        if normal then -- it has a label
            local font = painted and LabelFont(theme)
            b:SetNormalFontObject(font or normal)
            b:SetHighlightFontObject(font or over or normal)
            b:SetDisabledFontObject(font or off or normal)
        end
        Fit()
        Shade()
    end
    return dress
end

----------------------------------------------------------------------
-- The very thin painted border: small corners, and bars that repeat between
-- them. The pictures come from dBag's Minimalist frames, made by
-- tools/make-borders.py. Sizes are in window units.
----------------------------------------------------------------------
local BORDER = {
    corner = 7.2,  -- each corner piece
    band = 6,      -- the bar pictures; the bar you see is about 4 of this
    out = 5,       -- how far the whole border reaches outside the frame
    period = 36,   -- how long a bar runs before its pattern repeats
}
dCore.BORDER = BORDER
local BORDERS = MEDIA .. "Borders\\"

local function PaintedBorder(frame)
    local border = { corners = {}, bars = {} }
    local C, B, O = BORDER.corner, BORDER.band, BORDER.out
    for _, spec in ipairs({ { "TOPLEFT", -O, O, 0, 0 }, { "TOPRIGHT", O, O, 0.5, 0 },
        { "BOTTOMLEFT", -O, -O, 0, 0.5 }, { "BOTTOMRIGHT", O, -O, 0.5, 0.5 } }) do
        local point, x, y, u, v = unpack(spec)
        local t = frame:CreateTexture(nil, "BORDER", nil, 1) -- over the ends of the bars
        t:SetSize(C, C)
        t:SetPoint(point, frame, point, x, y)
        t.u, t.v = u, v
        border.corners[#border.corners + 1] = t
    end
    -- from corner to corner: which side of the picture it uses, 0 or 0.5
    local function Bar(across, half, p1, x1, y1, p2, x2, y2)
        local t = frame:CreateTexture(nil, "BORDER")
        t:SetPoint(p1, frame, p1, x1, y1)
        t:SetPoint(p2, frame, p2, x2, y2)
        if across then t:SetHeight(B) else t:SetWidth(B) end
        t.across, t.half = across, half
        border.bars[#border.bars + 1] = t
    end
    -- the bars start 1 inside each corner's piece, so rounding to whole
    -- pixels can't leave a gap between them
    local I = C - O - 1
    Bar(true, 0, "TOPLEFT", I, O, "TOPRIGHT", -I, O)
    Bar(true, 0.5, "BOTTOMLEFT", I, -O, "BOTTOMRIGHT", -I, -O)
    Bar(false, 0, "TOPLEFT", -O, -I, "BOTTOMLEFT", -O, I)
    Bar(false, 0.5, "TOPRIGHT", O, -I, "BOTTOMRIGHT", O, I)

    -- a whole number of repeats, so the pattern meets both corners
    function border:Fit()
        local w, h = frame:GetSize()
        for _, t in ipairs(self.bars) do
            local n = math.max(1, math.floor(((t.across and w or h) - 2 * I) / BORDER.period + 0.5))
            if t.across then t:SetTexCoord(0, n, t.half, t.half + 0.5)
            else t:SetTexCoord(t.half, t.half + 0.5, 0, n) end
        end
    end
    function border:Paint(art)
        for _, t in ipairs(self.corners) do
            t:SetTexture(BORDERS .. art .. "-corners")
            t:SetTexCoord(t.u, t.u + 0.5, t.v, t.v + 0.5)
        end
        for _, t in ipairs(self.bars) do
            t:SetTexture(BORDERS .. art .. (t.across and "-across" or "-down"),
                t.across and "REPEAT" or "CLAMP", t.across and "CLAMP" or "REPEAT")
        end
        self:Fit()
    end
    function border:SetShown(shown)
        for _, t in ipairs(self.corners) do t:SetShown(shown) end
        for _, t in ipairs(self.bars) do t:SetShown(shown) end
    end
    frame:HookScript("OnSizeChanged", function() border:Fit() end)
    return border
end

----------------------------------------------------------------------
-- The slim painted frame, the same as dBag's Minimalist one, for a whole
-- window: a slim border just outside it, a header strip across its top with an
-- etching in the middle and the theme's crest at the left, and a small clasp in
-- the middle of each side. Pictures: Media\Slim (tools/make-slim.py).
-- Per theme, in picture pixels, two to a window unit:
--   clasp:  the clasp's size (w, h) and its file's height
--   header: how long the header strip is before it repeats
--   etch:   the etching's size (w, h)
--   crest:  the bottom of the crest in its picture, so it sits on the header
--   title:  the colour of words on the header
----------------------------------------------------------------------
dCore.SLIM = {
    out = 10,                -- how far the border reaches outside the window
    inside = 8,              -- and in from its edges
    top = 5, bottom = 45,    -- the header strip, down from the window's top
    titleX = 152,            -- where a title goes, right of the crest
    above = 30,              -- how far the crest can reach above the window
}
local SLIM, SLIM_ART = dCore.SLIM, {
    druid = { clasp = { 142, 47, 64 }, header = 356.1, etch = { 512, 60 }, crest = 141, title = { 1, 0.9, 0.65 } },
    factionalliance = { clasp = { 141, 47, 64 }, header = 289.4, etch = { 512, 105 }, crest = 141, title = { 1, 0.88, 0.55 } },
    factionhorde = { clasp = { 161, 44, 64 }, header = 280.3, etch = { 512, 80 }, crest = 139, title = { 1, 0.82, 0.55 } },
    forsaken = { clasp = { 169, 61, 64 }, header = 384.8, etch = { 512, 62 }, crest = 135, title = { 1, 0.88, 0.6 } },
    gnomeregan = { clasp = { 114, 43, 64 }, header = 283.4, etch = { 512, 123 }, crest = 142, title = { 1, 0.86, 0.55 } },
    horde = { clasp = { 140, 50, 64 }, header = 274.8, etch = { 512, 80 }, crest = 141, title = { 1, 0.85, 0.55 } },
    hunter = { clasp = { 166, 50, 64 }, header = 356.6, etch = { 512, 55 }, crest = 138, title = { 1, 0.86, 0.55 } },
    ironforge = { clasp = { 172, 58, 64 }, header = 396.2, etch = { 512, 84 }, crest = 141, title = { 1, 0.84, 0.5 } },
    kaldorei = { clasp = { 167, 47, 64 }, header = 380, etch = { 512, 73 }, crest = 138, title = { 0.95, 0.88, 1 } },
    mage = { clasp = { 151, 67, 128 }, header = 315.4, etch = { 512, 97 }, crest = 141, title = { 1, 0.88, 0.6 } },
    mulgore = { clasp = { 133, 44, 64 }, header = 402.5, etch = { 512, 79 }, crest = 141, title = { 1, 0.86, 0.6 } },
    paladin = { clasp = { 130, 53, 64 }, header = 380.2, etch = { 512, 98 }, crest = 128, title = { 1, 0.9, 0.6 } },
    priest = { clasp = { 146, 44, 64 }, header = 329.1, etch = { 512, 84 }, crest = 141, title = { 1, 0.9, 0.65 } },
    rogue = { clasp = { 161, 53, 64 }, header = 303.7, etch = { 512, 58 }, crest = 128, title = { 1, 0.86, 0.55 } },
    shaman = { clasp = { 121, 37, 64 }, header = 361.5, etch = { 512, 66 }, crest = 140, title = { 1, 0.88, 0.6 } },
    skyborne = { clasp = { 137, 47, 64 }, header = 317.5, etch = { 512, 68 }, crest = 141, title = { 1, 0.9, 0.6 } },
    stormwind = { clasp = { 147, 45, 64 }, header = 262.4, etch = { 512, 87 }, crest = 135, title = { 1, 0.86, 0.5 } },
    warlock = { clasp = { 158, 44, 64 }, header = 256, etch = { 512, 72 }, crest = 131, title = { 1, 0.88, 0.6 } },
    warrior = { clasp = { 149, 43, 64 }, header = 263.5, etch = { 512, 76 }, crest = 139, title = { 1, 0.86, 0.55 } },
    zandalari = { clasp = { 163, 55, 64 }, header = 330, etch = { 512, 75 }, crest = 131, title = { 1, 0.88, 0.55 } },
}
local SLICE, BAR_FILE, BAR_LONG = 124, 128, 120 -- a corner's pixels, a bar file's depth, and a bar's repeat in units
local CREST_W, CLASP_H = 132, 19

local function SlimFile(art, piece) return MEDIA .. "Slim\\" .. art .. "-" .. piece end

-- The colour for words on a header strip (nil on the Blizzard theme)
function dCore.StripInk(theme)
    local m = SLIM_ART[theme.art or ""]
    return m and m.title or nil
end

-- Paints a texture w x h as the theme's header strip, for a heading inside a
-- window. false on the Blizzard theme, which has none.
function dCore.Strip(tex, theme, w, h)
    local m = SLIM_ART[theme.art or ""]
    tex:SetShown(m ~= nil)
    if not m then return false end
    tex:SetTexture(SlimFile(theme.art, "header"), "REPEAT", "CLAMP")
    local high = SLIM.bottom - SLIM.top
    tex:SetTexCoord(0, w * high / h / (m.header / 2), 0, high * 2 / 128)
    return true
end

-- Returns an object with :Paint(theme), which returns false (and draws
-- nothing) on the Blizzard theme. It only adds textures to the frame.
function dCore.SlimFrame(frame)
    local slim = { corners = {}, bars = {}, clasps = {} }
    local O, S = SLIM.out, SLICE / 2
    slim.strip = frame:CreateTexture(nil, "BACKGROUND", nil, 3)
    slim.strip:SetPoint("TOPLEFT", 0, -SLIM.top)
    slim.strip:SetPoint("TOPRIGHT", 0, -SLIM.top)
    slim.strip:SetHeight(SLIM.bottom - SLIM.top)
    slim.etch = frame:CreateTexture(nil, "BACKGROUND", nil, 4)
    slim.etch:SetPoint("CENTER", frame, "TOP", 0, -(SLIM.top + SLIM.bottom) / 2)
    for _, spec in ipairs({ { "TOPLEFT", -O, O, 0, 0 }, { "TOPRIGHT", O, O, 1, 0 },
        { "BOTTOMLEFT", -O, -O, 0, 1 }, { "BOTTOMRIGHT", O, -O, 1, 1 } }) do
        local point, x, y, right, low = unpack(spec)
        local t = frame:CreateTexture(nil, "BORDER")
        t:SetSize(S, S)
        t:SetPoint(point, frame, point, x, y)
        local far = 1 - SLICE / 256
        t:SetTexCoord(right * far, right * far + SLICE / 256, low * far, low * far + SLICE / 256)
        slim.corners[#slim.corners + 1] = t
    end
    local function Bar(piece, across, p1, x1, y1, p2, x2, y2)
        local t = frame:CreateTexture(nil, "BORDER")
        t:SetPoint(p1, frame, p1, x1, y1)
        t:SetPoint(p2, frame, p2, x2, y2)
        if across then t:SetHeight(S) else t:SetWidth(S) end
        t.piece, t.across = piece, across
        slim.bars[#slim.bars + 1] = t
    end
    local I = S - O
    Bar("top", true, "TOPLEFT", I, O, "TOPRIGHT", -I, O)
    Bar("bottom", true, "BOTTOMLEFT", I, -O, "BOTTOMRIGHT", -I, -O)
    Bar("left", false, "TOPLEFT", -O, -I, "BOTTOMLEFT", -O, I)
    Bar("right", false, "TOPRIGHT", O, -I, "BOTTOMRIGHT", O, I)
    for i, point in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local t = frame:CreateTexture(nil, "ARTWORK")
        t:SetPoint("CENTER", frame, point)
        t.side = i > 2
        slim.clasps[i] = t
    end
    slim.crest = frame:CreateTexture(nil, "ARTWORK", nil, 3)
    slim.crest:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 10, 2 - SLIM.bottom)

    function slim:Fit() -- a whole number of repeats, so the pattern meets both corners
        if not self.art then return end
        local w, h = frame:GetSize()
        for _, t in ipairs(self.bars) do
            local n = math.max(1, math.floor(((t.across and w or h) - 2 * I) / BAR_LONG + 0.5))
            if t.across then t:SetTexCoord(0, n, 0, SLICE / BAR_FILE) else t:SetTexCoord(0, SLICE / BAR_FILE, 0, n) end
        end
        dCore.Strip(self.strip, self.theme, w, SLIM.bottom - SLIM.top)
    end
    function slim:Paint(theme)
        local m = SLIM_ART[theme.art or ""]
        self.art, self.theme = m and theme.art or nil, theme
        for _, set in ipairs({ self.corners, self.bars, self.clasps, { self.strip, self.etch, self.crest } }) do
            for _, t in ipairs(set) do t:SetShown(m ~= nil) end
        end
        if not m then return false end
        for _, t in ipairs(self.corners) do t:SetTexture(SlimFile(theme.art, "frame")) end
        for _, t in ipairs(self.bars) do
            t:SetTexture(SlimFile(theme.art, t.piece), t.across and "REPEAT" or "CLAMP", t.across and "CLAMP" or "REPEAT")
        end
        local cw, ch, file = unpack(m.clasp)
        local long = math.min(CLASP_H * cw / ch, 64)
        for _, t in ipairs(self.clasps) do
            t:SetTexture(SlimFile(theme.art, t.side and "claspside" or "clasp"))
            if t.side then
                t:SetSize(long * ch / cw, long)
                t:SetTexCoord(0, ch / file, 0, cw / 256)
            else
                t:SetSize(long, long * ch / cw)
                t:SetTexCoord(0, cw / 256, 0, ch / file)
            end
        end
        local ew, eh = unpack(m.etch)
        local tall = math.min(32, 340 * eh / ew)
        self.etch:SetTexture(SlimFile(theme.art, "etch"))
        self.etch:SetTexCoord(0, ew / 512, 0, eh / 128)
        self.etch:SetSize(tall * ew / eh, tall)
        self.crest:SetTexture(SlimFile(theme.art, "crest"))
        self.crest:SetTexCoord(0, 1, 0, m.crest / 256)
        self.crest:SetSize(CREST_W, CREST_W * m.crest / 256)
        self:Fit()
        return true
    end
    frame:HookScript("OnSizeChanged", function() slim:Fit() end)
    return slim
end

----------------------------------------------------------------------
-- A themed panel for any frame: a see-through background and a border just
-- outside it. Returns an object with :Paint(theme) and :SetShown(shown).
-- painted = true gives the theme's very thin painted border, which reaches
-- dCore.BORDER.out outside the frame; without it, or on the Blizzard theme,
-- it's a plain line.
----------------------------------------------------------------------
function dCore.Panel(frame, alpha, painted)
    local panel = { edges = {}, shown = true, border = painted and PaintedBorder(frame) or nil }
    local function Texture(layer)
        local t = frame:CreateTexture(nil, layer)
        t:SetTexture(WHITE)
        return t
    end
    panel.bg = Texture("BACKGROUND")
    panel.bg:SetAllPoints()
    local function Edge(p1, x1, y1, p2, x2, y2, w, h)
        local t = Texture("BORDER")
        t:SetPoint(p1, frame, p1, x1, y1)
        t:SetPoint(p2, frame, p2, x2, y2)
        if w then t:SetWidth(w) else t:SetHeight(h) end
        panel.edges[#panel.edges + 1] = t
    end
    Edge("TOPLEFT", -1, 1, "TOPRIGHT", 1, 1, nil, 1)
    Edge("BOTTOMLEFT", -1, -1, "BOTTOMRIGHT", 1, -1, nil, 1)
    Edge("TOPLEFT", -1, 0, "BOTTOMLEFT", -1, 0, 1)
    Edge("TOPRIGHT", 1, 0, "BOTTOMRIGHT", 1, 0, 1)
    function panel:Paint(theme)
        local p, e = theme.panel, theme.trim
        self.bg:SetVertexColor(p[1], p[2], p[3], alpha or 1)
        for _, t in ipairs(self.edges) do t:SetVertexColor(e[1], e[2], e[3], 0.8) end
        self.art = self.border and theme.art
        if self.art then self.border:Paint(self.art) end
        self:SetShown(self.shown)
    end
    function panel:SetShown(shown)
        self.shown = shown and true or false
        self.bg:SetShown(self.shown)
        for _, t in ipairs(self.edges) do t:SetShown(self.shown and not self.art) end
        if self.border then self.border:SetShown(self.shown and self.art and true or false) end
    end
    return panel
end

----------------------------------------------------------------------
-- Settings controls: tick boxes, sliders, dropdowns, buttons, headings and
-- boxes that look the same in every addon. Make one kit for each window:
--   local kit = dCore.Controls({ text =, heading =, width =, labels =, call =, tallest = })
-- text(parent, template) and heading(parent, size) make words in the addon's
--   font (a TextKit's :Text and :Heading)
-- width: how wide a page's column is    labels: room for the words on its left
-- call(fn, ...) (optional) runs what a click does, to catch errors
-- tallest(words) (optional): how high they are in the tallest font on offer
-- Then kit:Paint(theme) colours everything the kit made, kit:Refresh() re-reads
-- the saved settings, and OnPaint and OnRefresh add the window's own parts.
-- Check, Slider, Dropdown and Heading are put at x, y on a page, and return
-- the y for whatever comes next, then the control.
-- Words given as `label`, `hint` or `tip` can be functions, read each time.
----------------------------------------------------------------------
local TICK, TICK_BOX = "Interface\\Buttons\\UI-CheckBox-Check", "Interface\\Buttons\\UI-CheckBox-Up"
local OFF_ALPHA = 0.45 -- greyed out
local function Word(v) if type(v) == "function" then return v() end return v end

function dCore.Controls(opts)
    local kit = { painters = {}, refreshers = {} }
    local width, side = opts.width, opts.labels
    local function Call(fn, ...)
        if opts.call then return opts.call(fn, ...) end
        return fn(...)
    end

    function kit:OnPaint(fn)
        self.painters[#self.painters + 1] = fn
        if self.theme then fn(self.theme) end
    end
    function kit:OnRefresh(fn) self.refreshers[#self.refreshers + 1] = fn end
    function kit:Paint(theme)
        self.theme = theme
        for _, fn in ipairs(self.painters) do Call(fn, theme) end
    end
    function kit:Refresh()
        for _, fn in ipairs(self.refreshers) do Call(fn) end
    end

    -- Words in one of the theme's colours ("text", "muted", "trim", "accent")
    function kit:Words(parent, template, colour, text)
        local fs = opts.text(parent, template)
        fs:SetJustifyH("LEFT")
        fs:SetText(text or "")
        if colour then
            self:OnPaint(function(t) fs:SetTextColor(t[colour][1], t[colour][2], t[colour][3]) end)
        end
        return fs
    end

    function kit:Tip(frame, title, text)
        frame:HookScript("OnEnter", function(f)
            GameTooltip:SetOwner(f, "ANCHOR_RIGHT")
            GameTooltip:SetText(Word(title), 1, 1, 1)
            local more = Word(text)
            if more then GameTooltip:AddLine(more, nil, nil, nil, true) end
            GameTooltip:Show()
        end)
        frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end

    -- A dark box with a thin line round it, in the theme's metal. dark and
    -- strength: how solid each is. Returns its textures.
    function kit:Edged(frame, dark, strength)
        local bg = frame:CreateTexture(nil, "BACKGROUND")
        bg:SetTexture(WHITE)
        bg:SetAllPoints()
        bg:SetVertexColor(0, 0, 0, dark)
        local parts = { bg }
        for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
            local e = frame:CreateTexture(nil, "BORDER")
            e:SetTexture(WHITE)
            e:SetPoint(p[1])
            e:SetPoint(p[2])
            if i <= 2 then e:SetHeight(1) else e:SetWidth(1) end
            parts[i + 1] = e
        end
        self:OnPaint(function(t)
            for i = 2, 5 do parts[i]:SetVertexColor(t.trim[1], t.trim[2], t.trim[3], strength) end
        end)
        return parts
    end

    -- Greys a control out, or brings it back
    function kit:Enable(widget, on)
        on = on and true or false
        if widget.SetEnabled then widget:SetEnabled(on) end
        widget:SetAlpha(on and 1 or OFF_ALPHA)
    end
    local function KeepTip(widget) -- its tooltip still explains it when greyed out
        if widget.SetMotionScriptsWhileDisabled then widget:SetMotionScriptsWhileDisabled(true) end
    end

    function kit:Heading(page, x, y, text)
        local fs = opts.heading(page, 14)
        fs:SetPoint("TOPLEFT", x, y)
        fs:SetText(text)
        local line = page:CreateTexture(nil, "ARTWORK")
        line:SetTexture(WHITE)
        line:SetSize(width - 12, 1)
        line:SetPoint("TOPLEFT", x, y - 20)
        self:OnPaint(function(t)
            fs:SetTextColor(t.trim[1], t.trim[2], t.trim[3])
            line:SetVertexColor(t.trim[1], t.trim[2], t.trim[3], 0.35)
        end)
        return y - 32, fs
    end

    -- A painted button (the red one on Blizzard's theme). You place it.
    -- o: label, tip, click, width (else it fits its words)
    function kit:Button(parent, o)
        local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
        b:SetText(o.label)
        local words = b:GetFontString()
        b:SetSize(o.width or math.max(90, math.ceil(words and words:GetStringWidth() or 0) + 34), 24)
        KeepTip(b)
        b:SetScript("OnClick", function() Call(o.click) end)
        if o.tip then self:Tip(b, o.label, o.tip) end
        local face = dCore.ButtonFace(b)
        self:OnPaint(function(t) face:Paint(t) end)
        return b
    end

    -- Just the box to tick, for a row that has its own words. You place it.
    -- o: get, set, off (a function: greyed out?), width, height (the area you can click)
    function kit:Tick(parent, o)
        local b = CreateFrame("Button", nil, parent)
        b:SetSize(o.width or 18, o.height or 18)
        KeepTip(b)
        local box = CreateFrame("Frame", nil, b)
        box:SetSize(17, 17)
        box:SetPoint("TOPLEFT")
        local edged = self:Edged(box, 0.6, 1)
        local own = box:CreateTexture(nil, "ARTWORK") -- the game's own box, on Blizzard's theme
        own:SetTexture(TICK_BOX)
        own:SetPoint("CENTER")
        own:SetSize(24, 24)
        self:OnPaint(function(t)
            own:SetShown(t.native == true)
            for _, part in ipairs(edged) do part:SetShown(not t.native) end
        end)
        b.tick = box:CreateTexture(nil, "OVERLAY")
        b.tick:SetTexture(TICK)
        b.tick:SetPoint("CENTER")
        b.tick:SetSize(24, 24)
        local shine = b:CreateTexture(nil, "HIGHLIGHT")
        shine:SetTexture(WHITE)
        shine:SetVertexColor(1, 1, 1, 0.12)
        shine:SetAllPoints(box)
        function b.Read()
            b.tick:SetShown(o.get() and true or false)
            kit:Enable(b, not (o.off and o.off()))
        end
        b:SetScript("OnClick", function()
            Call(o.set, not o.get())
            kit:Refresh()
        end)
        self:OnRefresh(b.Read)
        return b
    end

    -- A tick box with words. o: label, hint, tip, get, set, off
    function kit:Check(page, x, y, o)
        local b = self:Tick(page, { get = o.get, set = o.set, off = o.off, width = width - 12 })
        b:SetPoint("TOPLEFT", x, y)
        b.label = self:Words(b, "GameFontHighlight", "text", Word(o.label))
        b.label:SetPoint("TOPLEFT", 26, -2)
        b.label:SetWidth(width - 40)
        local down = 28
        if o.hint then
            b.hint = self:Words(b, "GameFontHighlightSmall", "muted", Word(o.hint))
            b.hint:SetPoint("TOPLEFT", b.label, "BOTTOMLEFT", 0, -3)
            b.hint:SetWidth(width - 40)
            b.hint:SetSpacing(2)
            local tall = math.ceil(opts.tallest and opts.tallest(b.hint) or b.hint:GetStringHeight())
            b:SetHeight(21 + tall)
            down = 32 + tall
        end
        if o.tip then self:Tip(b, o.label, o.tip) end
        self:OnRefresh(function()
            if type(o.label) == "function" then b.label:SetText(o.label()) end
            if type(o.hint) == "function" then b.hint:SetText(o.hint()) end
        end)
        return y - down, b
    end

    -- o: label, tip, min, max, step, format(value), get, set, off, room (for
    -- the value at the end, if it's long)
    function kit:Slider(page, x, y, o)
        local label = self:Words(page, "GameFontHighlight", "text", o.label)
        label:SetPoint("TOPLEFT", x, y - 1)
        local value = self:Words(page, "GameFontHighlight", "accent")
        value:SetPoint("TOPRIGHT", page, "TOPLEFT", x + width - 12, y - 1)
        value:SetJustifyH("RIGHT")
        local s = CreateFrame("Slider", nil, page)
        s:SetOrientation("HORIZONTAL")
        s:SetSize(width - side - (o.room or 66), 16)
        s:SetPoint("TOPLEFT", x + side, y)
        self:Edged(s, 0.6, 0.35)
        s:SetMinMaxValues(o.min, o.max)
        s:SetValueStep(o.step)
        s:SetObeyStepOnDrag(true)
        s:EnableMouse(true)
        local thumb = s:CreateTexture(nil, "ARTWORK")
        thumb:SetTexture(WHITE)
        thumb:SetSize(10, 18)
        s:SetThumbTexture(thumb)
        self:OnPaint(function(t) thumb:SetVertexColor(t.trim[1], t.trim[2], t.trim[3]) end)
        -- no mouse wheel: scrolling past a slider would change it by accident
        s:SetScript("OnValueChanged", function(_, v)
            if s.silent then return end
            v = math.floor(v / o.step + 0.5) * o.step
            if v == o.get() then return end
            value:SetText(o.format(v))
            Call(o.set, v)
        end)
        if o.tip then self:Tip(s, o.label, o.tip) end
        self:OnRefresh(function()
            s.silent = true
            s:SetValue(o.get())
            s.silent = false
            value:SetText(o.format(o.get()))
            local on = not (o.off and o.off())
            self:Enable(s, on)
            label:SetAlpha(on and 1 or OFF_ALPHA)
            value:SetAlpha(on and 1 or OFF_ALPHA)
        end)
        s.label, s.value = label, value
        return y - 32, s
    end

    -- A list to pick from: the game's own dropdown, or a button that steps
    -- through the choices if the game hasn't got it.
    -- o: label, hint, tip, get, set, off, and options: a list, or a function
    -- giving one, of { value =, text = } and { header = }. line(button, option)
    -- (optional) draws one line of the open list, for the game's AddInitializer
    function kit:Dropdown(page, x, y, o)
        local label = self:Words(page, "GameFontHighlight", "text", o.label)
        label:SetPoint("TOPLEFT", x, y - 6)
        local function Pick(value)
            Call(o.set, value)
            kit:Refresh()
        end
        local ok, dd = pcall(CreateFrame, "DropdownButton", nil, page, "WowStyle1DropdownTemplate")
        if ok and dd and dd.SetupMenu then
            dd:SetWidth(width - side - 12)
            dd:SetupMenu(function(_, root)
                for _, c in ipairs(Word(o.options)) do
                    if c.header then
                        if root.CreateDivider then root:CreateDivider() end
                        if root.CreateTitle then root:CreateTitle(c.header) end
                    else
                        local radio = root:CreateRadio(c.text, function() return o.get() == c.value end, function() Pick(c.value) end)
                        if o.line and radio and radio.AddInitializer then
                            radio:AddInitializer(function(line) return o.line(line, c) end)
                        end
                    end
                end
            end)
        else
            dd = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
            dd:SetSize(width - side - 12, 24)
            local face = dCore.ButtonFace(dd)
            self:OnPaint(function(t) face:Paint(t) end)
            dd:SetScript("OnClick", function()
                local choices, at = {}, 0
                for _, c in ipairs(Word(o.options)) do
                    if not c.header then
                        choices[#choices + 1] = c
                        if c.value == o.get() then at = #choices end
                    end
                end
                if #choices > 0 then Pick(choices[at % #choices + 1].value) end
            end)
            dd.steps = true
        end
        dd:SetPoint("TOPLEFT", x + side, y)
        KeepTip(dd)
        if o.tip then self:Tip(dd, o.label, o.tip) end
        if o.hint then
            dd.hint = self:Words(page, "GameFontHighlightSmall", "muted")
            dd.hint:SetPoint("TOPLEFT", x + side, y - 29)
            dd.hint:SetWidth(width - side - 12)
        end
        self:OnRefresh(function()
            local on = not (o.off and o.off())
            if not on and dd.CloseMenu then dd:CloseMenu() end -- it may have been open
            if dd.steps then
                for _, c in ipairs(Word(o.options)) do
                    if not c.header and c.value == o.get() then dd:SetText(c.text .. "  >") end
                end
            elseif dd.GenerateMenu then
                dd:GenerateMenu()
            end
            self:Enable(dd, on)
            label:SetAlpha(on and 1 or OFF_ALPHA)
            if dd.hint then
                dd.hint:SetText(Word(o.hint))
                dd.hint:SetAlpha(on and 1 or OFF_ALPHA)
            end
        end)
        return y - (o.hint and 54 or 36), dd
    end

    return kit
end
