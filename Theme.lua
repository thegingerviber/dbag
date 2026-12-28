-- dbag themes and category colours.
-- A theme is a palette; every themed piece of the UI registers a small
-- function with ns.Themed() and is repainted when the theme changes.

local ADDON, ns = ...

-- The themes themselves live in dCore, shared with Dave's other addons
-- (its own addon, which dBag needs; change them in the dcore repo, not here).
-- art = a key in Art.lua's ART_SETS.
local dCore = dCore
local hex = dCore.Hex
ns.THEMES, ns.THEME_BY_ID, ns.CLASS_THEMES = dCore.THEMES, dCore.THEME_BY_ID, dCore.CLASS_THEMES

-- Pictures every addon can use are in dCore: which of its kinds holds each one,
-- and what's added to the theme's name there. The rest, only dBag's, are in its
-- own Media\<Folder>.
local OWN = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local SHARED = {
    Buttons = { "Buttons" }, Scroll = { "Scroll" }, BackSettings = { "Backs" }, Crest = { "Slim", "-crest" },
    MiniFrame = { "Slim", "-frame" }, MiniHeader = { "Slim", "-header" }, MiniEtch = { "Slim", "-etch" },
    MiniTop = { "Slim", "-top" }, MiniBottom = { "Slim", "-bottom" }, MiniLeft = { "Slim", "-left" }, MiniRight = { "Slim", "-right" },
    MiniClasp = { "Slim", "-clasp" }, MiniClaspSide = { "Slim", "-claspside" },
}
-- The file for one of a painted theme's pictures. set: its entry in ns.ART_SETS
function ns.ArtFile(set, name)
    local shared = SHARED[name]
    if shared then return dCore.Art(shared[1], set) .. (shared[2] or "") end
    return OWN .. set.folder .. "\\" .. name
end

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
    ns.ShareLook()
end

-- Tells Dave's other addons which theme and font you've picked, so the ones
-- with nothing picked can match. Not before login, when the theme isn't known.
function ns.ShareLook()
    if ns.MyRecord and ns.MyRecord() then
        ns.SafeCall("share look", dCore.Share, ns.Theme().id, ns.Font().id)
    end
end

function ns.Alpha(c, a) return c[1], c[2], c[3], a end
