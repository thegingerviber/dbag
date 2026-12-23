-- dBag buttons: a theme with its own button art gets painted buttons. Other
-- painted themes fill them with the theme's own colour, with its metal edge and
-- light text. The Blizzard theme keeps the game's red ones. Each button is still the game's own underneath, so clicks, greying out
-- and tooltips work as before; only what's drawn changes.

local ADDON, ns = ...
local WHITE = "Interface\\Buttons\\WHITE8x8"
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

-- Themes with painted buttons: Media\<Folder>\Buttons.tga, 256 x 128, holding a
-- long button for words and a square one for symbols (tools/cut_buttons.py makes
-- it, and prints cap: how wide the long one's fixed ends are in the file).
ns.BUTTON_ART = { Hunter = { cap = 36 }, Rogue = { cap = 36 }, Paladin = { cap = 35 }, Warrior = { cap = 36 },
    Priest = { cap = 36 }, Mage = { cap = 36 }, Warlock = { cap = 36 }, Shaman = { cap = 35 }, Druid = { cap = 36 },
    FactionHorde = { cap = 36 }, FactionAlliance = { cap = 36 } }
local ART_W, ART_H = 256, 128
local LONG = { x = 4, y = 4, w = 248, h = 48 }
local SQUARE = { x = 4, y = 64, w = 48, h = 48 }

-- The theme's painted buttons: the file and its cap, or nil
function ns.ButtonArt(th)
    local set = th.art and ns.ART_SETS and ns.ART_SETS[th.art]
    local art = set and ns.BUTTON_ART[set.folder]
    if art then return MEDIA .. set.folder .. "\\Buttons", art.cap end
end

-- One label style for every painted button: the game's button text, recoloured
local label
local function LabelFont(th)
    if not label then label = CreateFont("dbagButtonLabel") end
    label:CopyFontObject(GameFontNormal)
    label:SetTextColor(th.text[1], th.text[2], th.text[3])
    return label
end

-- Dresses a button. Call it once, after the button has its own textures.
--   opts.symbol: which symbol, named as in CELL above. A button with words
--                shows it beside them, on themes with their own set
--   opts.icon: the texture for it, on a button without words
--   opts.gold: the symbol's colour on the Blizzard theme; without it, the
--              symbol only shows on painted themes
function ns.ButtonFace(b, opts)
    local icon, gold, symbol = opts and opts.icon, opts and opts.gold, opts and opts.symbol
    local red = {} -- what the game (or RedButton.tga) draws
    for _, r in ipairs({ b:GetRegions() }) do
        if r ~= icon and r:GetObjectType() == "Texture" then red[#red + 1] = r end
    end
    local normal, over, off = b:GetNormalFontObject(), b:GetHighlightFontObject(), b:GetDisabledFontObject()

    local flat = {} -- the plain filled look
    local function Piece(layer, sub)
        local t = b:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(WHITE)
        flat[#flat + 1] = t
        return t
    end
    local fill = Piece("BACKGROUND", 1)
    fill:SetAllPoints()
    local edges = {}
    for i, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local e = Piece("BORDER", 1)
        if i <= 2 then
            e:SetPoint(side .. "LEFT")
            e:SetPoint(side .. "RIGHT")
            e:SetHeight(1)
        else
            e:SetPoint("TOP" .. side)
            e:SetPoint("BOTTOM" .. side)
            e:SetWidth(1)
        end
        edges[i] = e
    end
    local glow = Piece("HIGHLIGHT")
    glow:SetPoint("TOPLEFT", 1, -1)
    glow:SetPoint("BOTTOMRIGHT", -1, 1)
    glow:SetVertexColor(1, 1, 1, 0.14)

    -- The painted look. Words sit on the long button, whose ends keep their shape
    -- while its middle stretches; a symbol on its own sits on the square one.
    local face, shine, cap = {}, {}, nil -- shine: the same again, lit up under the mouse
    for i = 1, icon and 1 or 3 do
        face[i] = b:CreateTexture(nil, "BACKGROUND", nil, 1)
        shine[i] = b:CreateTexture(nil, "HIGHLIGHT")
        shine[i]:SetBlendMode("ADD")
        shine[i]:SetAlpha(0.3)
    end
    for _, set in ipairs({ face, shine }) do
        if icon then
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
    local function Ends() -- as wide as the button's height asks for
        if icon or not cap then return end
        local w = math.min(b:GetHeight() * cap / LONG.h, b:GetWidth() / 2)
        for _, set in ipairs({ face, shine }) do
            set[1]:SetWidth(w)
            set[3]:SetWidth(w)
        end
    end
    local function Paint(file)
        local from = icon and SQUARE or LONG
        local cuts = icon and { 0, from.w } or { 0, cap, from.w - cap, from.w }
        for _, set in ipairs({ face, shine }) do
            for i, t in ipairs(set) do
                t:SetTexture(file)
                t:SetTexCoord((from.x + cuts[i]) / ART_W, (from.x + cuts[i + 1]) / ART_W,
                    from.y / ART_H, (from.y + from.h) / ART_H)
            end
        end
        Ends()
    end
    b:HookScript("OnSizeChanged", Ends)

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
            beside:SetVertexColor(th.text[1], th.text[2], th.text[3])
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
    local function Fill()
        local th = ns.Theme()
        if th.native then return end
        local top, bottom = ns.Logic.ButtonShades(th.dark, pressed)
        local shade = pressed and 0.7 or 1
        for _, t in ipairs(face) do t:SetVertexColor(shade, shade, shade) end
        fill:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], 1), CreateColor(top[1], top[2], top[3], 1))
    end
    local function Press(on)
        pressed = on and b:IsEnabled() and true or false
        Fill()
    end
    local function Dim()
        pressed = false
        local dim = not ns.Theme().native and not b:IsEnabled()
        if dim then b:SetAlpha(0.45) elseif dimmed then b:SetAlpha(1) end
        dimmed = dim
        Fill()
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
        file, cap = ns.ButtonArt(th)
        if file then Paint(file) end
        for _, t in ipairs(flat) do t:SetShown(painted and not file) end
        for i = 1, #face do
            face[i]:SetShown(file ~= nil)
            shine[i]:SetShown(file ~= nil)
        end
        for _, e in ipairs(edges) do e:SetVertexColor(th.trim[1], th.trim[2], th.trim[3], 1) end
        if icon then
            local c = painted and th.text or gold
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
