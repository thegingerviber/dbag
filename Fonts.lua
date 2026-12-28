-- dbag fonts: the Font setting (Settings > Theme > Font). Every piece of
-- text dbag writes is made through ns.Text or ns.Heading, so one setting
-- changes them all. "Game font" leaves the text following the game (and any
-- addon that changes the game's fonts), as dbag always has.
-- The fonts themselves are in dCore, with their licences.

local _, ns = ...

-- the game's font as it was when dbag loaded
local BASE = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

local function Font() return dCore.Font(dbagDB and dbagDB.font) end
ns.FONTS, ns.Font = dCore.FONTS, Font

local texts, headings, boxes, hooks = {}, {}, {}, {}

-- Puts the chosen face on one piece of text, at its usual size. If the file
-- won't load, the game's own font stays.
local function Face(fs, template)
    local path = Font().body
    if not path then return end
    local object = type(template) == "string" and _G[template] or template
    local _, size, flags = object:GetFont()
    if fs:SetFont(path, (size or 12) + (Font().grow or 0), flags or "") == false then fs:SetFontObject(template) end
end

-- Text already made, given one of the game's named styles (GameFontNormal and
-- so on; for a template's edit box use ns.UseBoxFont)
function ns.UseFont(fs, template)
    if not template then return end
    texts[fs] = template
    fs:SetFontObject(template)
    Face(fs, template)
end

-- An edit box (or its grey hint) made by the game's own template. Never pass
-- one its own GetFontObject(): for an edit box that's the box's own font, so
-- the box ends up copying itself without end and the game crashes. Its usual
-- face and size are remembered instead.
local function BoxFace(fs)
    local b = boxes[fs]
    local path = Font().body
    if not path or fs:SetFont(path, b.size + (Font().grow or 0), b.flags) == false then
        fs:SetFont(b.path, b.size, b.flags)
    end
end
function ns.UseBoxFont(fs)
    local path, size, flags = fs:GetFont()
    if not path or not size or size <= 0 then return end
    boxes[fs] = { path = path, size = size, flags = flags or "" }
    if Font().body then BoxFace(fs) end
end

-- A new piece of text in one of the game's styles
function ns.Text(parent, template)
    local fs = parent:CreateFontString(nil, "OVERLAY", template)
    texts[fs] = template
    Face(fs, template)
    return fs
end

-- Titles and headings, at a given size
function ns.Heading(fs, size)
    headings[fs] = size
    if fs:SetFont(Font().head or BASE, size, "") == false then fs:SetFont(BASE, size, "") end
end

-- Runs when the font changes, for anything sized to fit its words
function ns.OnFont(fn) hooks[#hooks + 1] = fn end

-- Font objects for showing a font's own name in its own lettering, in the Font
-- list: its headings' face and its text's face. nil for the game's own font.
local samples = {}
local function Sample(path, name, size)
    if not (path and CreateFont) then return nil end
    if samples[path] == nil then
        local f = CreateFont("dbagFontSample" .. name)
        f:CopyFontObject(GameFontHighlight)
        samples[path] = f:SetFont(path, size, "") ~= false and f or false
    end
    return samples[path] or nil
end
function ns.FontSamples(font)
    local size = 13 + (font.grow or 0)
    return Sample(font.head, font.id .. "Head", size), Sample(font.body, font.id .. "Body", size)
end

-- The tallest a wrapped line of text gets in any of the fonts, so a page
-- laid out once has room whichever is chosen
function ns.TallestText(fs)
    local template, tallest = texts[fs], fs:GetStringHeight()
    local _, size, flags = (type(template) == "string" and _G[template] or template):GetFont()
    local path = fs:GetFont()
    for _, f in ipairs(ns.FONTS) do
        if f.body and f.body ~= path and fs:SetFont(f.body, size + (f.grow or 0), flags or "") ~= false then
            tallest = math.max(tallest, fs:GetStringHeight())
        end
    end
    fs:SetFontObject(template)
    Face(fs, template)
    return tallest
end

function ns.ApplyFonts()
    for fs, template in pairs(texts) do
        -- a style brings its own colour and shadow: keep the ones in use
        local r, g, b, a = fs:GetTextColor()
        local sr, sg, sb, sa = fs:GetShadowColor()
        local sx, sy = fs:GetShadowOffset()
        fs:SetFontObject(template)
        Face(fs, template)
        if r then fs:SetTextColor(r, g, b, a) end
        if sr then fs:SetShadowColor(sr, sg, sb, sa) end
        if sx then fs:SetShadowOffset(sx, sy) end
    end
    for fs, size in pairs(headings) do ns.Heading(fs, size) end
    for fs in pairs(boxes) do BoxFace(fs) end
    for _, fn in ipairs(hooks) do ns.SafeCall("font", fn) end
    if ns.PaintViews then ns.PaintViews() end
    if ns.UpdateTitle then ns.UpdateTitle() end
    if ns.Refresh then ns.Refresh() end
    ns.ShareLook()
end

-- Addons that change the game's fonts do it as you log in; put dbag's choice
-- back on top once they're done
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:SetScript("OnEvent", function()
    C_Timer.After(2, function() if Font().body then ns.ApplyFonts() end end)
end)
