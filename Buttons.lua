-- dBag buttons: on a painted theme they're cut from the bag's own header, with
-- the same material and trim. The Blizzard theme keeps the game's red ones.
-- Each button is still the game's own underneath, so clicks, greying out and
-- tooltips work as before; only what's drawn changes.

local ADDON, ns = ...
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

-- Themes with their own set of symbols: Media\<Folder>\Icons.tga, a grid four
-- across and two down (tools/cut_icons.py makes it). The rest use the plain
-- symbols in Media, and have none beside a button's words.
ns.ICON_SETS = { Hunter = true, Rogue = true, Paladin = true, Warrior = true, Priest = true, Mage = true,
    Warlock = true, Shaman = true, Druid = true, FactionHorde = true, FactionAlliance = true }
local CELL = { SortArrows = 0, Lock = 1, Unlock = 2, Gear = 3, Close = 4, Letter = 5, Done = 6, Sell = 7 }

-- The theme's own symbols file, or nil
function ns.IconSet(th)
    local set = th.art and ns.ART_SETS and ns.ART_SETS[th.art]
    return set and ns.ICON_SETS[set.folder] and MEDIA .. set.folder .. "\\Icons" or nil
end

-- A painted theme's buttons: Media\<Folder>\Buttons.tga, 256 x 128, with a long
-- one for words and a square one for symbols (tools/strap_buttons.py makes it).
-- The long one's ends keep their shape, and its middle is cut to the length that
-- fits, so the grain never looks squashed.
local ART_W, ART_H = 256, 128
local LONG = { x = 4, y = 4, w = 248, h = 48 }
local SQUARE = { x = 4, y = 64, w = 48, h = 48 }
local CAP = 34 -- how wide the long one's ends are
local STITCH = { Hunter = 10 } -- stitches this far apart: the middle is a whole number of them

-- The theme's buttons file and how far apart its stitches are, or nil
function ns.ButtonArt(th)
    local set = th.art and ns.ART_SETS and ns.ART_SETS[th.art]
    if set then return MEDIA .. set.folder .. "\\Buttons", STITCH[set.folder] or 1 end
end

-- The colour of a painted button's words and symbols: the theme's light text,
-- warmed halfway to its metal so they don't shout
function ns.ButtonInk(th)
    local a, b = th.text, th.trim
    return { (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2 }
end

-- One label style for every painted button: the game's button text, recoloured
local label
local function LabelFont(th)
    if not label then label = CreateFont("dbagButtonLabel") end
    label:CopyFontObject(GameFontNormal)
    local c = ns.ButtonInk(th)
    label:SetTextColor(c[1], c[2], c[3])
    return label
end

-- Dresses a button. Call it once, after the button has its own textures.
--   opts.symbol: which symbol, named as in CELL above. A button with words
--                shows it beside them, on themes with their own set
--   opts.icon: the texture for it, on a button without words
--   opts.wide: that button is wider than it's tall, so it needs the long art
--   opts.gold: the symbol's colour on the Blizzard theme; without it, the
--              symbol only shows on painted themes
function ns.ButtonFace(b, opts)
    local icon, gold, symbol = opts and opts.icon, opts and opts.gold, opts and opts.symbol
    local square = icon and not opts.wide
    local red = {} -- what the game (or RedButton.tga) draws
    for _, r in ipairs({ b:GetRegions() }) do
        if r ~= icon and r:GetObjectType() == "Texture" then red[#red + 1] = r end
    end
    local normal, over, off = b:GetNormalFontObject(), b:GetHighlightFontObject(), b:GetDisabledFontObject()

    -- Words, and a symbol on a wide button, sit on the long art; other symbols on
    -- the square one
    local face, shine, stitch = {}, {}, nil -- shine: the same again, lit up under the mouse
    for i = 1, square and 1 or 3 do
        face[i] = b:CreateTexture(nil, "BACKGROUND", nil, 1)
        shine[i] = b:CreateTexture(nil, "HIGHLIGHT")
        shine[i]:SetBlendMode("ADD")
        shine[i]:SetAlpha(0.3)
    end
    for _, set in ipairs({ face, shine }) do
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
    local function Cut(t, x1, x2)
        local from = square and SQUARE or LONG
        t:SetTexCoord((from.x + x1) / ART_W, (from.x + x2) / ART_W, from.y / ART_H, (from.y + from.h) / ART_H)
    end
    local function Fit() -- ends as wide as the button's height asks for, and the middle to suit
        local scale = b:GetHeight() / LONG.h
        if not stitch or scale <= 0 then return end
        local w = math.min(CAP * scale, b:GetWidth() / 2)
        local most = math.floor((LONG.w - 2 * CAP) / stitch)
        local fits = math.floor((b:GetWidth() - 2 * w) / scale / stitch + 0.5)
        local middle = math.max(1, math.min(fits, most)) * stitch
        for _, set in ipairs({ face, shine }) do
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
    local function Paint(file)
        for _, set in ipairs({ face, shine }) do
            for _, t in ipairs(set) do t:SetTexture(file) end
        end
        Fit()
    end
    b:HookScript("OnSizeChanged", Fit)

    local beside -- the symbol beside a button's words
    if symbol and not icon then
        beside = b:CreateTexture(nil, "ARTWORK")
        beside:SetSize(12, 12)
    end
    local function Symbol()
        local th = ns.Theme()
        local set = symbol and ns.IconSet(th)
        local tex = icon or beside
        if set then
            local n = CELL[symbol]
            local x, y = n % 4, math.floor(n / 4)
            tex:SetTexture(set)
            tex:SetTexCoord(x / 4, (x + 1) / 4, y / 2, (y + 1) / 2)
        elseif icon and symbol then
            icon:SetTexture(MEDIA .. symbol)
            icon:SetTexCoord(0, 1, 0, 1)
        end
        if beside then
            beside:SetShown(set ~= nil)
            local c = ns.ButtonInk(th)
            beside:SetVertexColor(c[1], c[2], c[3])
            local words = b:GetFontString()
            if words then -- the pair sits in the middle
                words:ClearAllPoints()
                words:SetPoint("CENTER", set and 8 or 0, 0)
                beside:ClearAllPoints()
                beside:SetPoint("RIGHT", words, "LEFT", -4, 0)
            end
        end
    end
    function b:SetSymbol(name)
        symbol = name
        Symbol()
    end

    local pressed, dimmed = false, false
    local function Shade()
        local shade = pressed and 0.7 or 1
        for _, t in ipairs(face) do t:SetVertexColor(shade, shade, shade) end
    end
    local function Press(on)
        pressed = on and b:IsEnabled() and true or false
        Shade()
    end
    local function Dim()
        pressed = false
        local dim = not ns.Theme().native and not b:IsEnabled()
        if dim then b:SetAlpha(0.45) elseif dimmed then b:SetAlpha(1) end
        dimmed = dim
        Shade()
    end
    b:HookScript("OnMouseDown", function() Press(true) end)
    b:HookScript("OnMouseUp", function() Press(false) end)
    b:HookScript("OnHide", function() Press(false) end)
    b:HookScript("OnEnable", Dim)
    b:HookScript("OnDisable", Dim)

    ns.Themed(function(th)
        local painted = not th.native
        for _, r in ipairs(red) do r:SetAlpha(painted and 0 or 1) end
        local file
        file, stitch = ns.ButtonArt(th)
        if file then Paint(file) end
        for i = 1, #face do
            face[i]:SetShown(file ~= nil)
            shine[i]:SetShown(file ~= nil)
        end
        if icon then
            local c = painted and ns.ButtonInk(th) or gold
            icon:SetShown(c ~= nil)
            if c then icon:SetVertexColor(c[1], c[2], c[3]) end
        end
        Symbol()
        if normal then -- it has a label
            local font = painted and LabelFont(th)
            b:SetNormalFontObject(font or normal)
            b:SetHighlightFontObject(font or over or normal)
            b:SetDisabledFontObject(font or off or normal)
        end
        Dim()
    end)
end
