-- dCore: the look shared by all of Dave's addons. It's an addon of its own;
-- the others list it under ## Dependencies in their .toc, so the game always
-- loads it first, and won't load them if it's missing or switched off.
--
-- It makes one global, `dCore`. Every addon shares that one copy, so a change
-- here reaches all of them at once: add to it, but never rename or remove
-- anything an addon may already use.
-- It never reads or changes saved settings; the addon passes in a theme id.

local ADDON = ...

dCore = { VERSION = "0.2.0" } -- must match ## Version in dCore.toc
local dCore = dCore

local WHITE = "Interface\\Buttons\\WHITE8x8"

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
    for _, t in ipairs(dCore.THEMES) do
        if t.id == text or t.name:lower() == text then return t end
    end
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
local BORDERS = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Borders\\"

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
