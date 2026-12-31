-- dCore: the look shared by all of Dave's addons. It's an addon of its own;
-- the others list it under ## Dependencies in their .toc, so the game always
-- loads it first, and won't load them if it's missing or switched off.
--
-- It makes one global, `dCore`. Every addon shares that one copy, so a change
-- here reaches all of them at once: add to it, but never rename or remove
-- anything an addon may already use.
-- It never reads or changes saved settings; the addon passes in a theme id.

local ADDON = ...

dCore = { VERSION = "0.6.0" } -- must match ## Version in dCore.toc
local dCore = dCore

----------------------------------------------------------------------
-- Is this dCore new enough for an addon?
-- The game checks that dCore is there, but not how old it is. So each addon
-- asks at the top of its first file, before it uses anything else from dCore:
--     if not dCore.Needs("dBag", "0.5.0") then ns.off = true; return end
-- and starts every other file with:  if ns.off then return end
-- If dCore is too old the addon stays off, its saved settings are left as they
-- were, and the player is told in chat once they're in the game.
----------------------------------------------------------------------
-- true if version a is at least version b ("1.10.0" is newer than "1.9.0")
local function AtLeast(a, b)
    local nextA, nextB = tostring(a):gmatch("%d+"), tostring(b):gmatch("%d+")
    while true do
        local x, y = nextA(), nextB()
        if not x and not y then return true end
        x, y = tonumber(x or 0), tonumber(y or 0)
        if x ~= y then return x > y end
    end
end
dCore.AtLeast = AtLeast

local tooOld -- what to tell the player at login, one line for each addon
function dCore.Needs(name, version)
    if AtLeast(dCore.VERSION, version) then return true end
    if not tooOld then
        tooOld = {}
        local f = CreateFrame("Frame")
        f:RegisterEvent("PLAYER_LOGIN")
        f:SetScript("OnEvent", function()
            for _, line in ipairs(tooOld) do print(line) end
        end)
    end
    tooOld[#tooOld + 1] = ("|cffffd100%s is switched off: please update dCore.|r It needs dCore %s or newer, and you have %s.")
        :format(name, version, dCore.VERSION)
    return false
end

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
-- The look the player picked: one theme for each character, and one font and
-- frame design for them all. Every addon uses it, and it's changed on the
-- "Theme and font" page (Settings.lua). Saved in dCoreDB.
--   dCore.LookTheme()   the theme to use now: the one picked, or the class's own
--   dCore.LookFont()    the font to use now
--   dCore.LookDesign()  "full" or "mini": for addons with more than one frame
--   dCore.PickLook({ theme = id, font = id, design = id })   any of them
--   dCore.BringLook(...)  the same, but only fills in what hasn't been picked:
--       for an addon whose own Theme or Font setting this took over from. Call
--       it when the character logs in
--   dCore.OnShared(fn)  fn({ theme =, font =, design = }) runs when it changes
----------------------------------------------------------------------
dCore.shared = {} -- theme, font, design: the ids in use; nil until the first change
local followers = {}
function dCore.OnShared(fn) followers[#followers + 1] = fn end

local function Saved()
    if type(dCoreDB) ~= "table" then dCoreDB = {} end
    if type(dCoreDB.themes) ~= "table" then dCoreDB.themes = {} end
    return dCoreDB
end
dCore.Saved = Saved

-- Two characters can share a name on one realm, so the game's own id comes first
local function Me()
    local id = UnitGUID and UnitGUID("player")
    if id then return id end
    local name = UnitName and UnitName("player")
    return name and name .. "-" .. (GetRealmName and GetRealmName() or "") or nil
end

function dCore.LookTheme()
    local me, _, class = Me(), nil, nil
    if UnitClass then _, class = UnitClass("player") end
    return dCore.Resolve(me and Saved().themes[me], class)
end
function dCore.LookFont() return dCore.Font(Saved().font) end
function dCore.LookDesign() return Saved().design == "mini" and "mini" or "full" end

local function Tell()
    local now, theme, font, design = dCore.shared, dCore.LookTheme().id, dCore.LookFont().id, dCore.LookDesign()
    if now.theme == theme and now.font == font and now.design == design then return end
    now.theme, now.font, now.design = theme, font, design
    for _, fn in ipairs(followers) do fn(now) end
end
local function Set(look, fill)
    local db, me = Saved(), Me()
    if me and dCore.THEME_BY_ID[look.theme or ""] and not (fill and db.themes[me]) then db.themes[me] = look.theme end
    if dCore.FONT_BY_ID[look.font or ""] and not (fill and db.font) then db.font = look.font end
    if (look.design == "full" or look.design == "mini") and not (fill and db.design) then db.design = look.design end
    Tell()
end
function dCore.PickLook(look) Set(look, false) end
function dCore.BringLook(look) Set(look, true) end
-- The old way, from before the look was saved here
function dCore.Share(themeId, fontId) Set({ theme = themeId, font = fontId }, false) end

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
-- Search has a file of its own for each theme, 32 x 32 (dBag's tools/search_icons.py).
function dCore.Symbol(tex, name, theme)
    if name == "Search" and theme.art then
        tex:SetTexture(dCore.Art("Search", theme))
        tex:SetTexCoord(0, 1, 0, 1)
        return true
    end
    local file, n = dCore.Art("Icons", theme), CELL[name]
    if not (file and n) then return false end
    local x, y = n % 4, math.floor(n / 4)
    tex:SetTexture(file)
    tex:SetTexCoord(x / 4, (x + 1) / 4, y / 2, (y + 1) / 2)
    return true
end
-- The same in every theme: the ones above (but Done and Sell), for the Blizzard
-- theme, and some only in this style. false if there isn't one.
local PLAIN = MEDIA .. "Symbols\\"
local HAS = { SortArrows = true, Lock = true, Unlock = true, Gear = true, Close = true, Letter = true, Search = true,
    Plus = true, Minus = true }
function dCore.PlainSymbol(tex, name)
    if not HAS[name] then return false end
    tex:SetTexture(PLAIN .. name)
    tex:SetTexCoord(0, 1, 0, 1)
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
-- Painted buttons: every addon's are drawn here. The button stays the game's own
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
local GOLD = { 1, 0.89, 0.1 }  -- a symbol on one of Blizzard's red buttons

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
        labels[theme.id] = font
    end
    font:CopyFontObject(GameFontNormal) -- again each time: other addons change it as you log in
    local c = dCore.Ink(theme)
    font:SetTextColor(c[1], c[2], c[3])
    return font
end

-- Dresses a button, once, after it has its own textures. Returns an object with
-- :Paint(theme), to call now and whenever the theme changes, and :SetSymbol(name),
-- and its symbol's texture, if it has no words, as .icon.
-- what (optional) is a symbol's name, for a square button showing that symbol on the
-- painted themes and whatever it had on Blizzard's; or a table with any of:
--   symbol: a symbol's name. A button with words shows it beside them on painted themes
--   icon:   the button's own texture for the symbol, when it has no words
--   wide:   that button is wider than it's tall, so it needs the long art
--   gold:   the symbol's colour on the Blizzard theme ({ r, g, b }); without it, the
--           symbol only shows on painted themes
--   text:   the button's words, when they're the addon's own and not the game's. The
--           addon draws the button on the Blizzard theme, so nothing's hidden here
--   choice: it's one of a set. :SetChosen(true) lights it up, with a gold edge, and
--           the rest are darker
function dCore.ButtonFace(b, what)
    local opts = type(what) == "table" and what or {}
    local alone = type(what) == "string" -- a symbol that needs a texture of its own
    local icon, gold, symbol = opts.icon, opts.gold, alone and what or opts.symbol
    local text, choice, chosen = opts.text, opts.choice, false
    local square = alone or (icon ~= nil and not opts.wide)
    local red = {} -- what the game draws
    for _, r in ipairs({ b:GetRegions() }) do
        if not text and r ~= icon and r:GetObjectType() == "Texture" then red[#red + 1] = r end
    end
    local normal, over, off = b:GetNormalFontObject(), b:GetHighlightFontObject(), b:GetDisabledFontObject()

    local face, shine, stitch, painted = {}, {}, 1, false -- shine: the same again, lit up under the mouse
    local lit, ring = {}, {} -- the chosen one: the same again, always lit, and its edge
    local pictures, sets = { face, shine }, { face, shine }
    if choice then pictures[3], sets[3], sets[4] = lit, lit, ring end
    for i = 1, square and 1 or 3 do
        face[i] = b:CreateTexture(nil, "BACKGROUND", nil, 1)
        shine[i] = b:CreateTexture(nil, "HIGHLIGHT")
        shine[i]:SetBlendMode("ADD")
        shine[i]:SetAlpha(0.3)
        if choice then
            lit[i] = b:CreateTexture(nil, "BACKGROUND", nil, 2)
            lit[i]:SetBlendMode("ADD")
            lit[i]:SetAlpha(0.5)
            ring[i] = b:CreateTexture(nil, "BORDER")
            ring[i]:SetTexture(dCore.Shape("Chosen")) -- 64 x 44 of 64 x 64, with ends of 20
            ring[i]:SetVertexColor(1, 0.82, 0)
            if square then ring[i]:SetTexCoord(0, 1, 0, 44 / 64)
            else ring[i]:SetTexCoord(({ 0, 20, 44 })[i] / 64, ({ 20, 44, 64 })[i] / 64, 0, 44 / 64) end
        end
    end
    for _, set in ipairs(sets) do
        if square then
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
    local beside -- the symbol beside a button's words
    if alone then
        icon = b:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", 5, -5)
        icon:SetPoint("BOTTOMRIGHT", -5, 5)
    elseif symbol and not icon then
        beside = b:CreateTexture(nil, "ARTWORK")
        beside:SetSize(12, 12)
    end

    local function Cut(t, x1, x2)
        local from = square and SQUARE or LONG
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
        if choice and not square then
            local edge = math.min(height * 20 / 44, width / 2)
            ring[1]:SetWidth(edge)
            ring[3]:SetWidth(edge)
        end
        for _, set in ipairs(pictures) do
            if square then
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

    local dress, theme = { icon = icon }, nil
    local pressed, dimmed = false, false
    local function Shade()
        local shade = (choice and not chosen and 0.7 or 1) * (pressed and 0.7 or 1)
        for _, t in ipairs(face) do t:SetVertexColor(shade, shade, shade) end
    end
    local function Press(on)
        pressed = on and b:IsEnabled() and true or false
        Shade()
    end
    local function Dim() -- the game greys out its own
        local dim = painted and not b:IsEnabled()
        if dim then b:SetAlpha(0.45) elseif dimmed then b:SetAlpha(1) end
        dimmed = dim
        Press(false)
    end
    b:HookScript("OnSizeChanged", Fit)
    b:HookScript("OnMouseDown", function() Press(true) end)
    b:HookScript("OnMouseUp", function() Press(false) end)
    b:HookScript("OnHide", function() Press(false) end)
    b:HookScript("OnEnable", Dim)
    b:HookScript("OnDisable", Dim)

    local function Symbol()
        local themed = symbol ~= nil and dCore.Symbol(icon or beside, symbol, theme)
        if icon then
            if symbol and not themed then dCore.PlainSymbol(icon, symbol) end
            local c = painted and dCore.Ink(theme) or gold
            icon:SetShown(c ~= nil)
            if c then icon:SetVertexColor(c[1], c[2], c[3]) end
        elseif beside then
            local c, words = dCore.Ink(theme), b:GetFontString()
            beside:SetShown(themed)
            beside:SetVertexColor(c[1], c[2], c[3])
            if words then -- the pair sits in the middle
                words:ClearAllPoints()
                words:SetPoint("CENTER", themed and 8 or 0, 0)
                beside:ClearAllPoints()
                beside:SetPoint("RIGHT", words, "LEFT", -4, 0)
            end
        end
    end
    local function Choose()
        for i = 1, #lit do
            lit[i]:SetShown(painted and chosen)
            ring[i]:SetShown(painted and chosen)
        end
        Shade()
        if text and painted then
            local c = chosen and { 1, 0.96, 0.88 } or dCore.Ink(theme)
            text:SetTextColor(c[1], c[2], c[3])
        end
    end

    function dress:SetSymbol(name)
        symbol = name
        if theme then Symbol() end
    end
    function dress:SetChosen(on)
        chosen = on and true or false
        if theme then Choose() end
    end
    function dress:Paint(now)
        theme = now
        local file = dCore.Art("Buttons", theme)
        painted, stitch = file ~= nil, STITCH[theme.art] or 1
        for _, r in ipairs(red) do r:SetAlpha(painted and 0 or 1) end
        for _, set in ipairs({ face, shine }) do
            for _, t in ipairs(set) do t:SetShown(painted) end
        end
        for _, set in ipairs(file and pictures or {}) do
            for _, t in ipairs(set) do t:SetTexture(file) end
        end
        Symbol()
        if normal then -- it has a label
            local font = painted and LabelFont(theme)
            b:SetNormalFontObject(font or normal)
            b:SetHighlightFontObject(font or over or normal)
            b:SetDisabledFontObject(font or off or normal)
        end
        Fit()
        Dim()
        Choose()
    end
    return dress
end

-- A button for the top of a window, like dBag's lock and cog: 22 square (or width
-- wide), with a symbol on it. On the Blizzard theme it's red with a yellow symbol.
-- b is a plain Button with nothing on it yet. Returns what ButtonFace does.
dCore.ICON_BUTTON = 22
function dCore.IconButton(b, symbol, width)
    local tall = dCore.ICON_BUTTON
    b:SetSize(width or tall, tall)
    for i = 1, width and 3 or 1 do -- its ends keep their shape
        local red = b:CreateTexture(nil, "BACKGROUND")
        red:SetTexture(PLAIN .. "RedButton")
        if not width then
            red:SetAllPoints()
        else
            red:SetPoint(i == 1 and "LEFT" or i == 3 and "RIGHT" or "CENTER")
            red:SetSize(i == 2 and width - 16 or 8, tall)
            red:SetTexCoord(({ 0, 8, 14 })[i] / 22, ({ 8, 14, 22 })[i] / 22, 0, 1)
        end
    end
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(tall - 8, tall - 8)
    icon:SetPoint("CENTER")
    b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    b:SetPushedTextOffset(1, -1)
    return dCore.ButtonFace(b, { icon = icon, gold = GOLD, symbol = symbol, wide = width ~= nil })
end

-- A window's close button: dCore.CloseButton(parent, function() ... end), or with
-- no function it hides parent. Place it yourself; it's 22 square, the size of every
-- icon button (dCore.ICON_BUTTON), so each X in the suite is the same. dCore draws all
-- of it, on the Blizzard theme too (red, with a gold X, like dBag's bag window),
-- so it doesn't depend on the game's own close button art, which may be missing
-- or hidden by another addon. Returns the button and what ButtonFace does: call
-- its :Paint(theme) at the start and when the theme changes.
-- A dCore from before this doesn't have it, so check first.
function dCore.CloseButton(parent, click)
    local b = CreateFrame("Button", nil, parent)
    local face = dCore.IconButton(b, "Close") -- which sizes it
    b:SetScript("OnClick", function() if click then click() else parent:Hide() end end)
    return b, face
end

----------------------------------------------------------------------
-- Rows of buttons and controls, the same as dBag's bag window. On painted themes
-- each part is a strap 22 tall; on Blizzard's, a dark strip 30 tall. Each takes
-- opts.text(parent, template), which makes a piece of text (a TextKit's kit:Text,
-- say), and returns a frame with :Paint(theme). Place it yourself.
----------------------------------------------------------------------
local STRAP, STRIP, STRIP_PART, APART = 22, 30, 24, 3
local DARK, QUIET = 0.45, 0.6 -- behind a strip; words that aren't chosen

local function Words(opts, parent, template)
    return opts.text and opts.text(parent, template) or parent:CreateFontString(nil, "OVERLAY", template)
end
local function Strip(kind, parent)
    local f = CreateFrame(kind, nil, parent, "BackdropTemplate")
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    f:SetHeight(STRIP)
    function f:PaintStrip(theme, edge) -- see-through on painted themes
        local plain, c = theme.art == nil, theme.trim
        self:SetBackdropColor(0, 0, 0, plain and DARK or 0)
        self:SetBackdropBorderColor(c[1], c[2], c[3], plain and edge or 0)
    end
    return f
end
local function Wash(b) -- a faint light under the mouse, on the Blizzard theme
    local t = b:CreateTexture(nil, "HIGHLIGHT")
    t:SetAllPoints()
    t:SetTexture(WHITE)
    t:SetVertexColor(1, 1, 1, 0.08)
    return t
end

-- A row of buttons where one is chosen, like Categories, One Bag and By Bag.
--   opts.choices: { { id = "bags", text = "Bags" }, ... }, left to right
--   opts.pick(id): runs when one is clicked
--   opts.width: how wide each is; without it, each fits its words
--   opts.joined: on the Blizzard theme they share one strip, with lines between
--   opts.tabs: on the Blizzard theme they're tabs like the game's Options window's,
--     standing on a line this long (Dave's pick, 30 Dec 2026)
--   opts.sheet: with opts.tabs, they're tabs on every theme, joined to the page
--     below: the line stops under the chosen one (Dave's pick, 30 Dec 2026). Put
--     the page's top edge on the row's bottom
-- row.buttons[id] is each button. :SetChosen(id) lights one up. :Fit() after the
-- font changes, or after changing a button's words.
local TAB, TAB_ON, TAB_TALL = "Options_Tab_", "Options_Tab_Active_", 28 -- the game's own art, and the most room it gets
local function TabArt(b)
    local t = {}
    for _, side in ipairs({ "Left", "Right", "Middle" }) do t[side] = b:CreateTexture(nil, "BACKGROUND") end
    t.Left:SetPoint("BOTTOMLEFT")
    t.Right:SetPoint("BOTTOMRIGHT")
    t.Middle:SetPoint("BOTTOMLEFT", t.Left, "BOTTOMRIGHT")
    t.Middle:SetPoint("BOTTOMRIGHT", t.Right, "BOTTOMLEFT")
    return function(shown, on)
        for side, tex in pairs(t) do
            tex:SetShown(shown)
            if shown then
                local name = (on and TAB_ON or TAB) .. side
                local info = C_Texture.GetAtlasInfo(name)
                local scale = math.min(1, TAB_TALL / info.height)
                tex:SetAtlas(name)
                tex:SetSize(info.width * scale, info.height * scale)
            end
        end
    end
end
local function HasTabArt() -- all six, or it's the plain strip
    if not (C_Texture and C_Texture.GetAtlasInfo) then return false end
    for _, kind in ipairs({ TAB, TAB_ON }) do
        for _, side in ipairs({ "Left", "Right", "Middle" }) do
            local info = C_Texture.GetAtlasInfo(kind .. side)
            if not (info and (info.height or 0) > 0) then return false end
        end
    end
    return true
end

function dCore.Choices(parent, opts)
    local row, joined = Strip("Frame", parent), opts.joined
    local tabs = opts.tabs and HasTabArt()
    if tabs then
        row.floor = row:CreateTexture(nil, "BORDER")
        row.floor:SetTexture(WHITE)
        row.floor:SetSize(opts.tabs, 1)
        row.floor:SetPoint("BOTTOMLEFT", 0, -1)
        row.floor:SetVertexColor(0.36, 0.34, 0.31)
    end
    local sheet = opts.sheet and opts.tabs and {} -- the line either side of the chosen tab
    if sheet then
        for i = 1, 2 do
            sheet[i] = row:CreateTexture(nil, "BORDER")
            sheet[i]:SetTexture(WHITE)
            sheet[i]:SetHeight(1)
        end
    end
    local list, lines, theme, chosen = {}, {}, nil, nil
    local function Drawn() return sheet and theme and not (tabs and theme.art == nil) end -- not the game's art
    row.buttons = {}
    for i, choice in ipairs(opts.choices) do
        local b = CreateFrame("Button", nil, row)
        b.id = choice.id
        b.bg = b:CreateTexture(nil, "BACKGROUND")
        b.bg:SetAllPoints()
        b.bg:SetTexture(WHITE)
        b.text = Words(opts, b, "GameFontHighlightSmall")
        b.text:SetPoint("CENTER")
        b.text:SetShadowOffset(0, 0) -- crisper on a plain dark strip
        b.text:SetText(choice.text)
        if sheet then
            b.edges = {}
            for n, p in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
                local e = b:CreateTexture(nil, "BORDER")
                e:SetTexture(WHITE)
                e:SetPoint(p[1])
                e:SetPoint(p[2])
                if n == 1 then e:SetHeight(1) else e:SetWidth(1) end
                b.edges[n] = e
            end
        else
            b.face = dCore.ButtonFace(b, { text = b.text, choice = true })
        end
        b.wash = Wash(b)
        if tabs then
            b.tab = TabArt(b)
            b:SetScript("OnEnter", function() if theme and theme.art == nil then b.text:SetTextColor(1, 1, 1, 1) end end)
            b:SetScript("OnLeave", function() row:SetChosen(chosen) end)
        end
        b:SetScript("OnClick", function() if opts.pick then opts.pick(choice.id) end end)
        list[i], row.buttons[choice.id] = b, b
        if joined and i > 1 then
            local line = row:CreateTexture(nil, "ARTWORK")
            line:SetTexture(WHITE)
            line:SetSize(1, 16)
            line:SetPoint("CENTER", b, "LEFT")
            lines[#lines + 1] = line
        end
    end
    function row:Fit()
        if not theme then return end
        local plain = theme.art == nil
        if plain and tabs then
            local x = 4
            for _, b in ipairs(list) do
                local w = b.text:GetStringWidth() + 40
                b:SetSize(w, STRIP)
                b:ClearAllPoints()
                b:SetPoint("BOTTOMLEFT", x, 0)
                x = x + w + 5
            end
            return self:SetSize(x - 5, STRIP)
        end
        if Drawn() then
            local x = 0
            for _, b in ipairs(list) do
                local w = math.ceil(b.text:GetStringWidth()) + 28
                b:SetSize(w, b.id == chosen and 29 or 26)
                b:ClearAllPoints()
                b:SetPoint("BOTTOMLEFT", x, 0)
                x = x + w + 3
            end
            return self:SetSize(x - 3, STRIP)
        end
        local pad, gap = plain and (joined and 4 or 2) or 0, plain and (joined and 0 or 2) or APART
        local x = pad
        for _, b in ipairs(list) do
            local w = math.max(opts.width and opts.width + (plain and joined and 2 or 0) or 44, b.text:GetStringWidth() + 20)
            b:SetSize(w, plain and STRIP_PART or STRAP)
            b:ClearAllPoints()
            b:SetPoint("LEFT", x, 0)
            x = x + w + gap
        end
        self:SetSize(x - gap + pad, STRIP)
    end
    local function Show()
        if not theme then return end
        local plain, c, t = theme.art == nil, theme.trim, theme.text
        for _, b in ipairs(list) do
            local on = b.id == chosen
            if tabs then
                b.tab(plain, on)
                b.text:ClearAllPoints()
                if plain then b.text:SetPoint("BOTTOM", 0, on and 8 or 6) else b.text:SetPoint("CENTER") end
                b.text:SetShadowOffset(plain and 1 or 0, plain and -1 or 0)
            end
            b.bg:SetShown(plain and on and not tabs)
            b.bg:SetVertexColor(c[1], c[2], c[3], 1)
            b.wash:SetShown(plain and not tabs)
            if b.face then b.face:SetChosen(on) end
            if Drawn() then
                b:SetHeight(on and 29 or 26)
                b.text:ClearAllPoints()
                b.text:SetPoint("CENTER")
                b.bg:Show()
                b.bg:SetVertexColor(0, 0, 0, on and (plain and 0 or 0.3) or 0.5)
                b.wash:Show()
                for _, e in ipairs(b.edges) do
                    e:Show()
                    e:SetVertexColor(c[1], c[2], c[3], on and 0.9 or 0.4)
                end
                local ink = on and t or plain and theme.accent or theme.muted
                b.text:SetTextColor(ink[1], ink[2], ink[3], 1)
            elseif sheet then
                for _, e in ipairs(b.edges) do e:Hide() end
            end
            local drawn = Drawn() -- coloured above
            if plain and tabs and not drawn then
                local ink = on and t or theme.accent
                b.text:SetTextColor(ink[1], ink[2], ink[3], 1)
            elseif plain and on and not drawn then b.text:SetTextColor(0.07, 0.05, 0.03, 1)
            elseif plain and not drawn then b.text:SetTextColor(t[1], t[2], t[3], QUIET) end
        end
        if sheet then
            local on = Drawn() and row.buttons[chosen]
            for i = 1, 2 do
                sheet[i]:SetShown(Drawn() and true or false)
                sheet[i]:ClearAllPoints()
                sheet[i]:SetVertexColor(c[1], c[2], c[3], 0.9)
            end
            sheet[1]:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, -1)
            if on then
                sheet[1]:SetPoint("BOTTOMRIGHT", on, "BOTTOMLEFT", 0, -1)
                sheet[2]:SetPoint("BOTTOMLEFT", on, "BOTTOMRIGHT", 0, -1)
                sheet[2]:SetPoint("BOTTOMRIGHT", row, "BOTTOMLEFT", opts.tabs, -1)
            else
                sheet[1]:SetPoint("BOTTOMRIGHT", row, "BOTTOMLEFT", opts.tabs, -1)
                sheet[2]:Hide()
            end
        end
    end
    function row:SetChosen(id)
        chosen = id
        Show()
    end
    function row:Paint(now)
        theme = now
        self:PaintStrip(theme, joined and 0.35 or 0.55)
        if tabs then
            self:SetBackdropColor(0, 0, 0, 0)
            self:SetBackdropBorderColor(0, 0, 0, 0)
            row.floor:SetShown(theme.art == nil)
        end
        if sheet then
            self:SetBackdropColor(0, 0, 0, 0)
            self:SetBackdropBorderColor(0, 0, 0, 0)
        end
        for _, line in ipairs(lines) do
            line:SetVertexColor(theme.trim[1], theme.trim[2], theme.trim[3], 0.45)
            line:SetShown(theme.art == nil)
        end
        for _, b in ipairs(list) do if b.face then b.face:Paint(theme) end end
        self:Fit()
        Show()
    end
    return row
end

-- A button that opens a list, with a coloured dot before its words and an arrow
-- after them, like dBag's character picker. Open your list in its OnClick.
-- :Set(words, r, g, b): the words, and the dot's colour (the words' too, on Blizzard's)
function dCore.Picker(parent, opts)
    local p = Strip("Button", parent)
    local theme, colour = nil, { 1, 1, 1 }
    p.dot = p:CreateTexture(nil, "ARTWORK")
    p.dot:SetTexture(PLAIN .. "Dot")
    p.dot:SetSize(8, 8)
    p.dot:SetPoint("LEFT", 9, 0)
    p.text = Words(opts or {}, p, "GameFontHighlightSmall")
    p.text:SetPoint("LEFT", p.dot, "RIGHT", 6, 0)
    p.arrow = p:CreateTexture(nil, "ARTWORK")
    p.arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up") -- the game's small down arrow
    p.arrow:SetSize(12, 12)
    p.arrow:SetPoint("RIGHT", -6, -2)
    p.face = dCore.ButtonFace(p, { text = p.text })
    p.wash = Wash(p)
    function p:Fit() self:SetSize(self.text:GetStringWidth() + 44, theme and theme.art and STRAP or STRIP) end
    local function Show()
        p.dot:SetVertexColor(colour[1], colour[2], colour[3])
        if not theme then return end
        local art = theme.art ~= nil
        local c = art and dCore.Ink(theme) or colour
        p.text:SetTextColor(c[1], c[2], c[3])
        p.arrow:SetDesaturated(art)
        if art then p.arrow:SetVertexColor(c[1], c[2], c[3]) else p.arrow:SetVertexColor(1, 1, 1) end
        p.wash:SetShown(not art)
    end
    function p:Set(words, r, g, b)
        self.text:SetText(words)
        if r then colour = { r, g, b } end
        self:Fit()
        Show()
    end
    function p:Paint(now)
        theme = now
        self:PaintStrip(theme, 0.8)
        self.face:Paint(theme)
        self:Fit()
        Show()
    end
    return p
end

-- An amount to choose: - [ 20 ] + and, with opts.words.all, a button for all of
-- them. The buttons are the game's own red ones on the Blizzard theme.
--   opts.changed(n): runs when the player clicks or types, with 1 to the most
--   opts.left(): runs when they leave the box
--   opts.box(editbox): sets the box's font, if the addon has its own
--   opts.words: { all = "All" }, and tooltips: less, more, every, amount, and
--               shift ("Shift+click for 5.")
-- :Set(n, most, all): shows n of most; all = true lights up the All button
function dCore.Amount(parent, opts)
    local row, words = CreateFrame("Frame", nil, parent), opts.words or {}
    local n, most, faces = 1, 1, {}
    local function Change(to)
        if opts.changed then opts.changed(math.max(1, math.min(to, most))) end
    end
    local function Tip(f, title, more)
        if not title then return end
        f:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(title, 1, 1, 1)
            if more then GameTooltip:AddLine(more) end
            GameTooltip:Show()
        end)
        f:SetScript("OnLeave", GameTooltip_Hide)
    end
    local function Button(width, symbol, label, tip, click)
        local b = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        b:SetSize(width, STRAP)
        if symbol then
            local icon = b:CreateTexture(nil, "ARTWORK")
            icon:SetSize(STRAP - 8, STRAP - 8)
            icon:SetPoint("CENTER")
            faces[#faces + 1] = dCore.ButtonFace(b, { icon = icon, gold = GOLD, symbol = symbol })
        else
            b:SetText(label)
            faces[#faces + 1] = dCore.ButtonFace(b)
        end
        b:SetScript("OnClick", function()
            row.amount:ClearFocus()
            click(IsShiftKeyDown() and 5 or 1)
        end)
        Tip(b, tip, symbol and words.shift)
        return b
    end
    row.less = Button(STRAP, "Minus", nil, words.less, function(by) Change(n - by) end)
    row.more = Button(STRAP, "Plus", nil, words.more, function(by) Change(n + by) end)
    if words.all then row.all = Button(48, nil, words.all, words.every, function() Change(most) end) end

    local box = CreateFrame("Frame", nil, row, "BackdropTemplate")
    box:SetSize(46, STRAP)
    box:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    box:SetBackdropColor(0, 0, 0, 0.5)
    local e = CreateFrame("EditBox", nil, box)
    e:SetAutoFocus(false)
    e:SetFontObject(GameFontHighlightSmall)
    e:SetPoint("TOPLEFT", 3, -1)
    e:SetPoint("BOTTOMRIGHT", -3, 1)
    e:SetJustifyH("CENTER")
    e:SetNumeric(true)
    e:SetMaxLetters(5)
    if opts.box then opts.box(e) end
    local function Leave(self) self:ClearFocus() end
    e:SetScript("OnEnterPressed", Leave)
    e:SetScript("OnEscapePressed", Leave)
    e:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    e:SetScript("OnTextChanged", function(self, typed)
        local to = tonumber(self:GetText())
        if typed and to and to > 0 then Change(to) end
    end)
    e:SetScript("OnEditFocusLost", function(self)
        self:HighlightText(0, 0)
        self:SetText(n) -- what was kept: never less than 1, or more than there are
        if opts.left then opts.left() end
    end)
    Tip(e, words.amount)
    row.box, row.amount = box, e

    row.less:SetPoint("LEFT")
    box:SetPoint("LEFT", row.less, "RIGHT", 4, 0)
    row.more:SetPoint("LEFT", box, "RIGHT", 4, 0)
    if row.all then row.all:SetPoint("LEFT", row.more, "RIGHT", 4, 0) end
    row:SetSize(STRAP * 2 + 46 + 8 + (row.all and 52 or 0), STRAP)

    function row:Set(now, max, all)
        n, most = now, max
        if not e:HasFocus() then e:SetText(n) end
        self.less:SetEnabled(n > 1)
        self.more:SetEnabled(n < most)
        if self.all then
            if all then self.all:LockHighlight() else self.all:UnlockHighlight() end
        end
    end
    function row:Paint(theme)
        for _, face in ipairs(faces) do face:Paint(theme) end
        box:SetBackdropBorderColor(theme.trim[1], theme.trim[2], theme.trim[3], 0.8)
    end
    return row
end

-- A search button that opens into a bar in the same place, like dBag's. Escape, the
-- bar's magnifying glass or its X closes it, and so does a click elsewhere while it's
-- empty; with something typed it stays open, so a search is never hidden.
--   opts.changed(text): runs as they type, and with "" when it closes
--   opts.toggled(open): runs after it opens or closes, to lay out around it. By then
--                       the bar covers the button and reaches left from its right edge
--   opts.width: the bar's width (172)
--   opts.box(editbox): sets fonts, or adds a tooltip
--   opts.words: tooltips: search, about (a line under it) and close
-- Returns { button, bar, box } with :Open(), :Close() and :Paint(theme). Place the button.
function dCore.SearchButton(parent, opts)
    local find, words = {}, opts.words or {}
    local function Tip(f, title, body)
        if not title then return end
        f:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(title)
            if body then GameTooltip:AddLine(body, 1, 1, 1, true) end
            GameTooltip:Show()
        end)
        f:SetScript("OnLeave", GameTooltip_Hide)
    end
    local button = CreateFrame("Button", nil, parent)
    local face = dCore.IconButton(button, "Search")
    button:SetScript("OnClick", function() find:Open() end)
    Tip(button, words.search, words.about)

    local bar = CreateFrame("Button", nil, parent)
    bar:Hide()
    bar:SetPoint("RIGHT", button, "RIGHT")
    local long = dCore.IconButton(bar, "Search", opts.width or 172)
    long.icon:ClearAllPoints()
    long.icon:SetPoint("LEFT", 5, 0)
    bar:SetScript("OnClick", function() find:Close() end)
    Tip(bar, words.close)
    local well = bar:CreateTexture(nil, "ARTWORK") -- dark, so the words stand out on every theme
    well:SetPoint("TOPLEFT", 22, -4)
    well:SetPoint("BOTTOMRIGHT", -5, 4)
    well:SetTexture(WHITE)
    well:SetVertexColor(0, 0, 0, 0.6)

    local box = CreateFrame("EditBox", nil, bar, "SearchBoxTemplate")
    box:SetAutoFocus(false)
    box:SetPoint("TOPLEFT", 22, -1)
    box:SetPoint("BOTTOMRIGHT", -5, 1)
    for _, k in ipairs({ "Left", "Right", "Middle", "searchIcon" }) do -- the game's own edge and glass
        if box[k] then box[k]:SetAlpha(0) end
    end
    box:SetTextInsets(6, 18, 0, 0)
    if box.Instructions then
        box.Instructions:ClearAllPoints()
        box.Instructions:SetPoint("LEFT", 6, 0)
    end
    if opts.box then opts.box(box) end
    local function Empty() return (box:GetText() or "") == "" end
    local said = "" -- the last text the addon was told about
    local function Say()
        local text = box:GetText() or ""
        if text == said then return end
        said = text
        if opts.changed then opts.changed(text) end
    end
    box:HookScript("OnTextChanged", function(self)
        Say()
        if Empty() and not self:HasFocus() then find:Close() end -- its own X
    end)
    box:HookScript("OnEscapePressed", function() find:Close() end)
    box:HookScript("OnEditFocusLost", function() if Empty() then find:Close() end end)
    -- the event may not be there on every version of the game
    bar:SetScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
    bar:HookScript("OnHide", function(self) pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
    bar:SetScript("OnEvent", function(self)
        if not self:IsMouseOver() and Empty() then find:Close() end
    end)

    find.button, find.bar, find.box = button, bar, box
    function find:Open()
        bar:Show()
        button:Hide()
        if opts.toggled then opts.toggled(true) end
        box:SetFocus()
    end
    function find:Close()
        if not bar:IsShown() then return end
        bar:Hide()
        button:Show()
        box:ClearFocus()
        box:SetText("")
        Say() -- the game won't run OnTextChanged now the box is hidden
        if opts.toggled then opts.toggled(false) end
    end
    function find:Paint(theme)
        face:Paint(theme)
        long:Paint(theme)
    end
    return find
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
-- A scroll area with a slim bar, 8 wide, that you place to its right. The bar
-- hides when everything fits, or while scroll.still is set. Returns the scroll
-- frame; scroll.bar:Paint(theme) colours it, scroll.bar:SetValue(0) goes to the
-- top, and scroll.OnScrolled is called as it moves.
-- It isn't the game's slider, so the thumb always follows the mouse and a click
-- above or below it jumps there. Painted themes have a painted one.
-- (From dBag, whose own copy this will replace.)
----------------------------------------------------------------------
-- One part of its picture (64 x 256, 12/7 of its real size): a top, a middle that
-- stretches and a bottom, laid along `on`. x: its left in the picture, tall: its
-- height there, last: how much of each end keeps its shape
local function BarPart(bar, on, layer, x, tall, last)
    local t, wide, stay = {}, 28 * 7 / 12, last * 7 / 12
    for i = 1, 3 do
        t[i] = bar:CreateTexture(nil, "ARTWORK", nil, layer)
        t[i]:SetWidth(wide)
    end
    t[1]:SetHeight(stay)
    t[1]:SetPoint("TOP", on, "TOP")
    t[3]:SetHeight(stay)
    t[3]:SetPoint("BOTTOM", on, "BOTTOM")
    t[2]:SetPoint("TOP", t[1], "BOTTOM")
    t[2]:SetPoint("BOTTOM", t[3], "TOP")
    local y = { 2, 2 + last, 2 + tall - last, 2 + tall }
    return function(file)
        for i = 1, 3 do
            t[i]:SetShown(file ~= nil)
            if file then
                t[i]:SetTexture(file)
                t[i]:SetTexCoord(x / 64, (x + 28) / 64, y[i] / 256, y[i + 1] / 256)
            end
        end
    end, function(light)
        for i = 1, 3 do t[i]:SetVertexColor(light, light, light) end
    end
end

function dCore.ScrollArea(parent)
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    local bar = CreateFrame("Frame", nil, parent)
    local value, range, held = 0, 0, nil -- held: how far down the thumb you grabbed it
    bar:SetWidth(8)
    bar:SetFrameLevel(scroll:GetFrameLevel() + 5)
    bar:SetHitRectInsets(-3, -6, 0, 0) -- easier to grab than it looks
    bar:EnableMouse(true)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(0, 0, 0, 0.45)
    local thumb = bar:CreateTexture(nil, "ARTWORK")
    thumb:SetTexture(WHITE)
    thumb:SetWidth(6)
    bar.thumb = thumb
    local PaintTrack = BarPart(bar, bar, 1, 34, 252, 24)
    local PaintHandle, LightHandle = BarPart(bar, thumb, 2, 2, 96, 16)
    bar:Hide()

    -- How long the thumb is, and how far it can travel
    local function Sizes()
        local h, seen = bar:GetHeight() or 0, scroll:GetHeight() or 0
        local long = math.min(math.max(24, h * seen / math.max(seen + range, 1)), h)
        return long, h - long
    end
    local function Place()
        local long, travel = Sizes()
        thumb:SetHeight(math.max(long, 1))
        thumb:SetPoint("TOP", 0, range > 0 and -travel * value / range or 0)
    end
    function bar:GetValue() return value end
    function bar:SetValue(v)
        value = math.min(math.max(v or 0, 0), range)
        scroll:SetVerticalScroll(value)
        Place()
        if scroll.OnScrolled then scroll.OnScrolled(value) end
    end
    local function Light()
        local lit = held or bar:IsMouseOver()
        thumb:SetAlpha(bar.picture and 0 or lit and 1 or 0.75)
        LightHandle(lit and 1 or 0.85)
    end
    function bar:Paint(th)
        bar.picture = dCore.Art("Scroll", th)
        PaintTrack(bar.picture)
        PaintHandle(bar.picture)
        track:SetShown(not bar.picture)
        thumb:SetVertexColor(unpack(th.trim))
        Light()
    end
    Light()

    -- How far down the bar the mouse is
    local function MouseDown()
        local _, y = GetCursorPosition()
        return (bar:GetTop() or 0) - y / bar:GetEffectiveScale()
    end
    local function Follow()
        local _, travel = Sizes()
        if travel > 0 then bar:SetValue((MouseDown() - held) / travel * range) end
    end
    local function LetGo()
        held = nil
        bar:SetScript("OnUpdate", nil)
        Light()
    end
    bar:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" or range <= 0 then return end
        local long, travel = Sizes()
        held = MouseDown() - travel * value / range
        if held < 0 or held > long then held = long / 2 end -- not on the thumb: bring it here
        Follow()
        Light()
        bar:SetScript("OnUpdate", function() -- only while it's held
            if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then return LetGo() end
            Follow()
        end)
    end)
    bar:SetScript("OnMouseUp", LetGo)
    bar:SetScript("OnHide", LetGo)
    bar:SetScript("OnEnter", Light)
    bar:SetScript("OnLeave", Light)
    bar:SetScript("OnSizeChanged", Place)

    scroll:SetScript("OnScrollRangeChanged", function(self, _, most)
        range = most or self:GetVerticalScrollRange() or 0
        bar:SetShown(range > 1 and not self.still)
        if value > range then bar:SetValue(range) else Place() end
    end)
    local function Wheel(_, d) if not scroll.still then bar:SetValue(value - d * 40) end end
    for _, f in ipairs({ scroll, bar }) do
        f:EnableMouseWheel(true)
        f:SetScript("OnMouseWheel", Wheel)
    end
    scroll.bar = bar
    return scroll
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
    -- The slider itself, w wide, which writes its number in `value`. You place it.
    local function NewSlider(parent, o, w, value)
        local self = kit
        local s = CreateFrame("Slider", nil, parent)
        s:SetOrientation("HORIZONTAL")
        s:SetSize(w, 16)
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
            value:SetAlpha(on and 1 or OFF_ALPHA)
        end)
        s.value = value
        return s
    end
    function kit:Slider(page, x, y, o)
        local label = self:Words(page, "GameFontHighlight", "text", o.label)
        label:SetPoint("TOPLEFT", x, y - 1)
        local value = self:Words(page, "GameFontHighlight", "accent")
        value:SetPoint("TOPRIGHT", page, "TOPLEFT", x + width - 12, y - 1)
        value:SetJustifyH("RIGHT")
        local s = NewSlider(page, o, width - side - (o.room or 66), value)
        s:SetPoint("TOPLEFT", x + side, y)
        self:OnRefresh(function() label:SetAlpha(o.off and o.off() and OFF_ALPHA or 1) end)
        s.label = label
        return y - 32, s
    end

    -- A list to pick from: the game's own dropdown, or a button that steps
    -- through the choices if the game hasn't got it.
    -- o: label, hint, tip, get, set, off, and options: a list, or a function
    -- giving one, of { value =, text = } and { header = }. line(button, option)
    -- (optional) draws one line of the open list, for the game's AddInitializer
    -- The list itself, w wide. You place it.
    local function NewDropdown(page, o, w)
        local self = kit
        local function Pick(value)
            Call(o.set, value)
            kit:Refresh()
        end
        local ok, dd = pcall(CreateFrame, "DropdownButton", nil, page, "WowStyle1DropdownTemplate")
        if ok and dd and dd.SetupMenu then
            dd:SetWidth(w)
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
            dd:SetSize(w, 24)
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
        KeepTip(dd)
        if o.tip then self:Tip(dd, o.label, o.tip) end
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
        end)
        return dd
    end
    function kit:Dropdown(page, x, y, o)
        local label = self:Words(page, "GameFontHighlight", "text", o.label)
        label:SetPoint("TOPLEFT", x, y - 6)
        local dd = NewDropdown(page, o, width - side - 12)
        dd:SetPoint("TOPLEFT", x + side, y)
        if o.hint then
            dd.hint = self:Words(page, "GameFontHighlightSmall", "muted")
            dd.hint:SetPoint("TOPLEFT", x + side, y - 29)
            dd.hint:SetWidth(width - side - 12)
        end
        self:OnRefresh(function()
            local on = not (o.off and o.off())
            label:SetAlpha(on and 1 or OFF_ALPHA)
            if dd.hint then
                dd.hint:SetText(Word(o.hint))
                dd.hint:SetAlpha(on and 1 or OFF_ALPHA)
            end
        end)
        return y - (o.hint and 54 or 36), dd
    end

    ------------------------------------------------------------------
    -- Boxes of rows (layout picked by Dave, 30 Dec 2026): a box with a small
    -- heading, and in it one row for each setting, with its name and hint on the
    -- left and its control on the right. A dCore from before these doesn't have
    -- them, so check `kit.Box` first and keep the page as it was without it.
    --   local box = kit:Box(page, x, y, { title = "Size" })   -- width = too, if not the page's
    --   box:Check({ label =, hint =, tip =, get =, set =, off = })
    --   box:Slider({ ..., min =, max =, step =, format = })
    --   box:Dropdown({ ..., options =, line =, wide = the list's width })
    --   box:Button({ label =, hint =, off =, button = its words, tip =, click =, width = })
    --   local row = box:Row({ label =, hint =, off = }, room)  -- for a control of your
    --       own: `room` is how wide it is. Put it at row's RIGHT, 11 in
    --   y = box:Done()   -- once every row is in: the y for whatever comes next
    -- Each returns its control, then its row. Rows are at least 34 high.
    ------------------------------------------------------------------
    local IN, ROW_H = 11, 34
    function kit.Box(_, page, x, y, o)
        o = o or {}
        local w, down, rows = o.width or width, 0, 0
        local box = CreateFrame("Frame", nil, page)
        box:SetPoint("TOPLEFT", x, y)
        box:SetSize(w, ROW_H)
        kit:Edged(box, 0.28, 0.4)
        local function Line(parent, at, colour, strength)
            local line = parent:CreateTexture(nil, "ARTWORK")
            line:SetTexture(WHITE)
            line:SetHeight(1)
            line:SetPoint("TOPLEFT", 1, at)
            line:SetPoint("TOPRIGHT", -1, at)
            if colour then kit:OnPaint(function(t) line:SetVertexColor(t[colour][1], t[colour][2], t[colour][3], strength) end)
            else line:SetVertexColor(1, 1, 1, strength) end
        end
        if o.title then
            box.title = kit:Words(box, "GameFontHighlightSmall", "accent", tostring(Word(o.title)):upper())
            box.title:SetPoint("TOPLEFT", IN, -7)
            Line(box, -24, "trim", 0.22)
            down = 25
        end

        function box:Row(r, room)
            local row = CreateFrame("Frame", nil, box)
            row:SetPoint("TOPLEFT", 0, -down)
            if rows > 0 then Line(row, 0, nil, 0.05) end
            rows = rows + 1
            local wide = w - 2 * IN - (room and room + 12 or 0)
            row.label = kit:Words(row, "GameFontHighlight", "text", Word(r.label))
            row.label:SetWidth(wide)
            local tall = ROW_H
            if r.hint then
                row.hint = kit:Words(row, "GameFontHighlightSmall", "muted", Word(r.hint))
                row.hint:SetWidth(wide)
                row.hint:SetSpacing(2)
                row.label:SetPoint("TOPLEFT", IN, -6)
                row.hint:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -2)
                tall = math.max(ROW_H, 28 + math.ceil(opts.tallest and opts.tallest(row.hint) or row.hint:GetStringHeight()))
            else
                row.label:SetPoint("LEFT", IN, 0)
            end
            row:SetSize(w, tall)
            down = down + tall
            kit:OnRefresh(function()
                if type(r.label) == "function" then row.label:SetText(r.label()) end
                if type(r.hint) == "function" then row.hint:SetText(r.hint()) end
                local alpha = r.off and r.off() and OFF_ALPHA or 1
                row.label:SetAlpha(alpha)
                if row.hint then row.hint:SetAlpha(alpha) end
            end)
            return row
        end
        function box:Check(r)
            local row = self:Row(r, 18)
            local b = kit:Tick(row, { get = r.get, set = r.set, off = r.off })
            b:SetPoint("RIGHT", -IN, 0)
            b:SetHitRectInsets(-(w - 2 * IN - 18), -IN, -8, -8) -- the whole row ticks it
            if r.tip then kit:Tip(b, r.label, r.tip) end
            b.label, b.hint = row.label, row.hint
            return b, row
        end
        function box:Slider(r)
            local row = self:Row(r, 204)
            local value = kit:Words(row, "GameFontHighlight", "accent")
            value:SetPoint("RIGHT", -IN, 0)
            value:SetJustifyH("RIGHT")
            local s = NewSlider(row, r, 150, value)
            s:SetPoint("RIGHT", -IN - 54, 0)
            s.label = row.label
            return s, row
        end
        function box:Dropdown(r)
            local row = self:Row(r, r.wide or 190)
            local dd = NewDropdown(row, r, r.wide or 190)
            dd:SetPoint("RIGHT", -IN, 0)
            return dd, row
        end
        function box:Button(r)
            local b = kit:Button(box, { label = r.button, tip = r.tip, click = r.click, width = r.width })
            local row = self:Row(r, b:GetWidth())
            b:SetParent(row)
            b:SetPoint("RIGHT", -IN, 0)
            if r.off then kit:OnRefresh(function() kit:Enable(b, not r.off()) end) end
            return b, row
        end
        function box:Done()
            self:SetHeight(down + 1)
            return y - down - 10, self
        end
        return box
    end

    return kit
end
