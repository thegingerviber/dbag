-- dbag themes and category colours.
-- A theme is a palette; every themed piece of the UI registers a small
-- function with ns.Themed() and is repainted when the theme changes.

local ADDON, ns = ...

local function hex(h)
    local n = tonumber(h:sub(2), 16)
    return { math.floor(n / 65536) / 255, (math.floor(n / 256) % 256) / 255, (n % 256) / 255, 1 }
end

-- panel: window background · trim: light metal (top/left edges, headings)
-- dark: shaded metal (bottom/right edges) · accent: highlights · text, muted
-- Blizzard's standard look plus painted class, faction and race themes, shown in
-- those groups in the Theme list.
-- artwork set: art = a key in Art.lua's ART_SETS.
ns.THEMES = {
    { id = "hunterpack", group = "Classes", name = "Hunter", art = "hunter",
      panel = hex("#17120e"), trim = hex("#c98f4e"), dark = hex("#5a3a1e"), accent = hex("#e0a25a"), text = hex("#f3e2c4"), muted = hex("#b39a7a") },
    { id = "roguekit", group = "Classes", name = "Rogue", art = "rogue",
      panel = hex("#150f17"), trim = hex("#c9a24e"), dark = hex("#4a2a3f"), accent = hex("#b867de"), text = hex("#f1e6f3"), muted = hex("#a894aa") },
    { id = "stormwind", group = "Races", name = "Human", art = "stormwind",
      panel = hex("#10142a"), trim = hex("#d4a73a"), dark = hex("#1f3a7a"), accent = hex("#e8c14a"), text = hex("#f2ecd8"), muted = hex("#a9b0c8") },
    { id = "ironforge", group = "Races", name = "Dwarf", art = "ironforge",
      panel = hex("#181a22"), trim = hex("#d9952e"), dark = hex("#2b3a66"), accent = hex("#e8a83a"), text = hex("#f3e7d0"), muted = hex("#aaa49a") },
    { id = "gnomeregan", group = "Races", name = "Gnome", art = "gnomeregan",
      panel = hex("#181424"), trim = hex("#e0a838"), dark = hex("#4a2a6e"), accent = hex("#3fd0ff"), text = hex("#f2ead8"), muted = hex("#a99fb8") },
    { id = "kaldorei", group = "Races", name = "Night Elf", art = "kaldorei",
      panel = hex("#13101f"), trim = hex("#c9b8ec"), dark = hex("#3d2468"), accent = hex("#9a6bff"), text = hex("#ece6f6"), muted = hex("#a49cba") },
    { id = "horde", group = "Races", name = "Orc", art = "horde",
      panel = hex("#1c1210"), trim = hex("#c9a065"), dark = hex("#6b1a14"), accent = hex("#d8352a"), text = hex("#f3e6d6"), muted = hex("#b09a8c") },
    { id = "mulgore", group = "Races", name = "Tauren", art = "mulgore",
      panel = hex("#1e1610"), trim = hex("#d2a35a"), dark = hex("#6a3a1e"), accent = hex("#2fb5a8"), text = hex("#f3e6d0"), muted = hex("#b3a08a") },
    { id = "forsaken", group = "Races", name = "Undead", art = "forsaken",
      panel = hex("#16121c"), trim = hex("#b8a98a"), dark = hex("#4a2560"), accent = hex("#8fe03a"), text = hex("#ece6dc"), muted = hex("#a59fae") },
    { id = "zandalari", group = "Races", name = "Troll", art = "zandalari",
      panel = hex("#101818"), trim = hex("#e0b040"), dark = hex("#1f5f5a"), accent = hex("#3fd4c4"), text = hex("#f0ead8"), muted = hex("#9fb0aa") },
    { id = "skyborne", group = "Races", name = "Skyborne", art = "skyborne",
      panel = hex("#10142a"), trim = hex("#e2b54a"), dark = hex("#1e4a8a"), accent = hex("#4fc3ff"), text = hex("#f2f0ea"), muted = hex("#a8b4c8") },
    { id = "paladin", group = "Classes", name = "Paladin", art = "paladin",
      panel = hex("#10132a"), trim = hex("#e8b840"), dark = hex("#24408a"), accent = hex("#ffd24a"), text = hex("#f4efe2"), muted = hex("#aab0c4") },
    { id = "warrior", group = "Classes", name = "Warrior", art = "warrior",
      panel = hex("#1a1414"), trim = hex("#d9a640"), dark = hex("#7a1c18"), accent = hex("#e03a2e"), text = hex("#f2e8dc"), muted = hex("#ada29a") },
    { id = "priest", group = "Classes", name = "Priest", art = "priest",
      panel = hex("#16111e"), trim = hex("#e2b85a"), dark = hex("#4a2a6a"), accent = hex("#f4d47a"), text = hex("#f4eee4"), muted = hex("#b0a6b8") },
    { id = "mage", group = "Classes", name = "Mage", art = "mage",
      panel = hex("#0e1122"), trim = hex("#e0a83a"), dark = hex("#1e3a8a"), accent = hex("#4fb8ff"), text = hex("#eef2fa"), muted = hex("#a2acc4") },
    { id = "warlock", group = "Classes", name = "Warlock", art = "warlock",
      panel = hex("#140f18"), trim = hex("#c9a24e"), dark = hex("#4a2266"), accent = hex("#7be03a"), text = hex("#f0eae0"), muted = hex("#a99eb0") },
    { id = "shaman", group = "Classes", name = "Shaman", art = "shaman",
      panel = hex("#10141e"), trim = hex("#c99a55"), dark = hex("#1e3f7a"), accent = hex("#4fb4ff"), text = hex("#eef0f2"), muted = hex("#a3acb8") },
    { id = "druid", group = "Classes", name = "Druid", art = "druid",
      panel = hex("#0f150f"), trim = hex("#c9a050"), dark = hex("#2f5a24"), accent = hex("#8ad04a"), text = hex("#eef0e2"), muted = hex("#a6ad98") },
    { id = "factionhorde", group = "Factions", name = "Horde", art = "factionhorde",
      panel = hex("#1a1010"), trim = hex("#c9a065"), dark = hex("#7a1612"), accent = hex("#e0352a"), text = hex("#f3e6d6"), muted = hex("#b09a8c") },
    { id = "factionalliance", group = "Factions", name = "Alliance", art = "factionalliance",
      panel = hex("#0f1326"), trim = hex("#e0b040"), dark = hex("#1e3a8a"), accent = hex("#4f8cff"), text = hex("#f2efe6"), muted = hex("#a8b0c8") },
    { id = "blizzard", group = "Standard", name = "Blizzard (standard UI)", native = true,
      panel = hex("#16130f"), trim = hex("#ffd100"), dark = hex("#6b5428"), accent = hex("#ffd100"), text = hex("#ffffff"), muted = hex("#c8c8c8") },
}
ns.THEME_BY_ID = {}
for _, t in ipairs(ns.THEMES) do ns.THEME_BY_ID[t.id] = t end

-- Category colours stay the same in every theme, so they mean the same thing
ns.CAT_COLOR = {
    -- twelve clearly different colours, spread round the colour wheel
    pinned = hex("#ff4fa3"),   -- pink
    equip = hex("#2f6bff"),    -- blue
    cons = hex("#e53935"),     -- red
    camp = hex("#ff8c1a"),     -- orange
    ammo = hex("#a1887f"),     -- tan
    quest = hex("#ffd100"),    -- yellow
    reagent = hex("#b5d334"),  -- lime
    ah = hex("#2ecc40"),       -- green
    mail = hex("#4fc3f7"),     -- light blue
    prof = hex("#00bfa5"),     -- teal
    misc = hex("#9c5de0"),     -- purple
    vendor = hex("#8a8a8a"),   -- grey
}

-- Each class's own theme, which a new character starts on
ns.CLASS_THEMES = { HUNTER = "hunterpack", ROGUE = "roguekit", PALADIN = "paladin", WARRIOR = "warrior",
    PRIEST = "priest", MAGE = "mage", WARLOCK = "warlock", SHAMAN = "shaman", DRUID = "druid" }

-- The theme for the character you're on (saved with that character). Before
-- login has told dBag who you are, the theme last shared by everyone.
function ns.ThemeID()
    local rec = ns.MyRecord and ns.MyRecord()
    return (rec and rec.theme) or (dbagDB and dbagDB.theme) or "hunterpack"
end

function ns.Theme()
    return ns.THEME_BY_ID[ns.ThemeID()] or ns.THEMES[1]
end

-- Changes the theme for the character you're on only
function ns.SaveTheme(id)
    local rec = ns.MyRecord and ns.MyRecord()
    if rec then rec.theme = id elseif dbagDB then dbagDB.theme = id end
end

local themed = {}
function ns.Themed(fn)
    themed[#themed + 1] = fn
    if dbagDB then fn(ns.Theme()) end
end

function ns.ApplyTheme()
    local t = ns.Theme()
    for _, fn in ipairs(themed) do ns.SafeCall("theme", fn, t) end
end

function ns.Alpha(c, a) return c[1], c[2], c[3], a end
