-- dBag buttons: on a painted theme they're filled with the theme's own colour,
-- with its metal edge and light text. The Blizzard theme keeps the game's red
-- ones. Each button is still the game's own underneath, so clicks, greying out
-- and tooltips work as before; only what's drawn changes.

local _, ns = ...
local WHITE = "Interface\\Buttons\\WHITE8x8"

-- One label style for every painted button: the game's button text, recoloured
local label
local function LabelFont(th)
    if not label then label = CreateFont("dbagButtonLabel") end
    label:CopyFontObject(GameFontNormal)
    label:SetTextColor(th.text[1], th.text[2], th.text[3])
    return label
end

-- Dresses a button. Call it once, after the button has its own textures.
--   opts.icon: a symbol of dBag's own, which takes the theme's text colour
--   opts.gold: the symbol's colour on the Blizzard theme; without it, the
--              symbol only shows on painted themes
function ns.ButtonFace(b, opts)
    local icon, gold = opts and opts.icon, opts and opts.gold
    local red = {} -- what the game (or RedButton.tga) draws
    for _, r in ipairs({ b:GetRegions() }) do
        if r ~= icon and r:GetObjectType() == "Texture" then red[#red + 1] = r end
    end
    local normal, over, off = b:GetNormalFontObject(), b:GetHighlightFontObject(), b:GetDisabledFontObject()

    local own = {}
    local function Piece(layer, sub)
        local t = b:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(WHITE)
        own[#own + 1] = t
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

    local pressed, dimmed = false, false
    local function Fill()
        local th = ns.Theme()
        if th.native then return end
        local top, bottom = ns.Logic.ButtonShades(th.dark, pressed)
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
        for _, t in ipairs(own) do t:SetShown(painted) end
        for _, e in ipairs(edges) do e:SetVertexColor(th.trim[1], th.trim[2], th.trim[3], 1) end
        if icon then
            local c = painted and th.text or gold
            icon:SetShown(c ~= nil)
            if c then icon:SetVertexColor(c[1], c[2], c[3]) end
        end
        if normal then -- it has a label
            local font = painted and LabelFont(th)
            b:SetNormalFontObject(font or normal)
            b:SetHighlightFontObject(font or over or normal)
            b:SetDisabledFontObject(font or off or normal)
        end
        Dim()
    end)
end
