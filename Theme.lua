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
-- Blizzard's standard look plus painted themes (Hunter's Pack, Rogue's Kit, Stormwind, Ironforge, Gnomeregan, Kaldorei, Horde, Mulgore, Forsaken, Zandalari, Skyborne, Paladin, Warrior, Priest, Mage;
-- more classes and races to come). A painted theme is a palette plus an
-- artwork set: art = a key in Art.lua's ART_SETS.
ns.THEMES = {
    { id = "hunterpack",   name = "Hunter's Pack (painted)", art = "hunter",
      panel = hex("#17120e"), trim = hex("#c98f4e"), dark = hex("#5a3a1e"), accent = hex("#e0a25a"), text = hex("#f3e2c4"), muted = hex("#b39a7a") },
    { id = "roguekit",     name = "Rogue's Kit (painted)", art = "rogue",
      panel = hex("#150f17"), trim = hex("#c9a24e"), dark = hex("#4a2a3f"), accent = hex("#b867de"), text = hex("#f1e6f3"), muted = hex("#a894aa") },
    { id = "stormwind",    name = "Stormwind (painted)", art = "stormwind",
      panel = hex("#10142a"), trim = hex("#d4a73a"), dark = hex("#1f3a7a"), accent = hex("#e8c14a"), text = hex("#f2ecd8"), muted = hex("#a9b0c8") },
    { id = "ironforge",    name = "Ironforge (painted)", art = "ironforge",
      panel = hex("#181a22"), trim = hex("#d9952e"), dark = hex("#2b3a66"), accent = hex("#e8a83a"), text = hex("#f3e7d0"), muted = hex("#aaa49a") },
    { id = "gnomeregan",   name = "Gnomeregan (painted)", art = "gnomeregan",
      panel = hex("#181424"), trim = hex("#e0a838"), dark = hex("#4a2a6e"), accent = hex("#3fd0ff"), text = hex("#f2ead8"), muted = hex("#a99fb8") },
    { id = "kaldorei",     name = "Kaldorei (painted)", art = "kaldorei",
      panel = hex("#13101f"), trim = hex("#c9b8ec"), dark = hex("#3d2468"), accent = hex("#9a6bff"), text = hex("#ece6f6"), muted = hex("#a49cba") },
    { id = "horde",        name = "Horde (painted)", art = "horde",
      panel = hex("#1c1210"), trim = hex("#c9a065"), dark = hex("#6b1a14"), accent = hex("#d8352a"), text = hex("#f3e6d6"), muted = hex("#b09a8c") },
    { id = "mulgore",      name = "Mulgore (painted)", art = "mulgore",
      panel = hex("#1e1610"), trim = hex("#d2a35a"), dark = hex("#6a3a1e"), accent = hex("#2fb5a8"), text = hex("#f3e6d0"), muted = hex("#b3a08a") },
    { id = "forsaken",     name = "Forsaken (painted)", art = "forsaken",
      panel = hex("#16121c"), trim = hex("#b8a98a"), dark = hex("#4a2560"), accent = hex("#8fe03a"), text = hex("#ece6dc"), muted = hex("#a59fae") },
    { id = "zandalari",    name = "Zandalari (painted)", art = "zandalari",
      panel = hex("#101818"), trim = hex("#e0b040"), dark = hex("#1f5f5a"), accent = hex("#3fd4c4"), text = hex("#f0ead8"), muted = hex("#9fb0aa") },
    { id = "skyborne",     name = "Skyborne (painted)", art = "skyborne",
      panel = hex("#10142a"), trim = hex("#e2b54a"), dark = hex("#1e4a8a"), accent = hex("#4fc3ff"), text = hex("#f2f0ea"), muted = hex("#a8b4c8") },
    { id = "paladin",      name = "Paladin (painted)", art = "paladin",
      panel = hex("#10132a"), trim = hex("#e8b840"), dark = hex("#24408a"), accent = hex("#ffd24a"), text = hex("#f4efe2"), muted = hex("#aab0c4") },
    { id = "warrior",      name = "Warrior (painted)", art = "warrior",
      panel = hex("#1a1414"), trim = hex("#d9a640"), dark = hex("#7a1c18"), accent = hex("#e03a2e"), text = hex("#f2e8dc"), muted = hex("#ada29a") },
    { id = "priest",       name = "Priest (painted)", art = "priest",
      panel = hex("#16111e"), trim = hex("#e2b85a"), dark = hex("#4a2a6a"), accent = hex("#f4d47a"), text = hex("#f4eee4"), muted = hex("#b0a6b8") },
    { id = "mage",         name = "Mage (painted)", art = "mage",
      panel = hex("#0e1122"), trim = hex("#e0a83a"), dark = hex("#1e3a8a"), accent = hex("#4fb8ff"), text = hex("#eef2fa"), muted = hex("#a2acc4") },
    { id = "blizzard",     name = "Blizzard (standard UI)", native = true,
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

function ns.Theme()
    return ns.THEME_BY_ID[dbagDB and dbagDB.theme or "hunterpack"] or ns.THEMES[1]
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
