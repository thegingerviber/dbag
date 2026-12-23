-- dbag's smaller windows (settings, What's New, the troubleshooting report):
-- the same painted frame as the bag, following the Theme and Frame design
-- settings, plus a slim scroll bar in the theme's colour.

local ADDON, ns = ...
local WHITE = "Interface\\Buttons\\WHITE8x8"
local FULL_SCALE = 0.55 -- the full frame is painted for the big bag window

-- Makes `f` follow the theme. Call it after setting f's own OnShow.
--   opts.title: its title   opts.edge: border width when there's no painted frame
--   opts.paint(theme): colours the window's own parts
-- Contents start 54 below the top, inside the frame in either design.
function ns.DressWindow(f, opts)
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    local plain = CreateFrame("Frame", nil, f, "BackdropTemplate")
    plain:SetAllPoints()
    plain:SetBackdrop({ edgeFile = WHITE, edgeSize = opts.edge or 2 })
    local title = plain:CreateFontString(nil, "OVERLAY")
    ns.Heading(title, 20)
    title:SetPoint("TOPLEFT", 22, -18)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetSize(24, 24)
    local cross = close:CreateTexture(nil, "ARTWORK") -- on painted themes, in place of the game's
    cross:SetPoint("TOPLEFT", 5, -5)
    cross:SetPoint("BOTTOMRIGHT", -5, 5)
    ns.ButtonFace(close, { icon = cross, symbol = "Close" })
    close:SetScript("OnClick", function() f:Hide() end) -- the template's default only closes Blizzard-managed windows
    close:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(CLOSE or ns.L["Close"], 1, 1, 1)
        GameTooltip:Show()
    end)
    close:SetScript("OnLeave", GameTooltip_Hide)

    -- one holder for each design; the full frame's is scaled down
    local holders, arts = {}, {}
    local function Holder(mini)
        local h = holders[mini]
        if not h then
            h = CreateFrame("Frame", nil, f)
            h:SetScale(mini and 1 or FULL_SCALE)
            h:SetAllPoints(f)
            holders[mini] = h
        end
        return h
    end

    local function Dress()
        local th, art = ns.Theme(), nil
        if th.art and ns.BuildArtFrame then
            local key = ns.ArtKey(th.art)
            local mini = ns.ART_SETS[key] ~= nil and ns.ART_SETS[key].mini ~= nil
            art = arts[key]
            if not art then
                local ok, built = pcall(ns.BuildArtFrame, Holder(mini), key, f)
                if ok and built then
                    art, arts[key] = built, built
                    if not mini then ns.Heading(built.title, 25) end -- 14 once scaled down
                else
                    ns.Log("ERROR", "painted frame %s failed: %s", tostring(key), tostring(built))
                end
            end
        end
        for _, a in pairs(arts) do a:SetShown(a == art) end
        plain:SetShown(art == nil)
        f.art = art
        local fill, x, y = { 0, 0, 0, 0 }, -18, -18
        local reach = { 0, 0, 0, 0 } -- how far the art sticks out: left, right, top, bottom
        if art then
            art.title:SetText(opts.title)
            if art.Fit then art.Fit() end
            local mini = art.set.mini ~= nil
            fill = ns.Logic.ArtFill(art.set, 10)
            for i = 1, 4 do fill[i] = fill[i] * (mini and 1 or FULL_SCALE) end
            if mini then x, y, reach = -26, -25, { 10, 10, 10, 10 }
            else x, y, reach = -38, -46, { 36, 36, 55, 38 } end
        else
            title:SetText(opts.title)
            title:SetTextColor(unpack(th.text))
            plain:SetBackdropBorderColor(unpack(th.trim))
        end
        f:SetClampRectInsets(-reach[1], reach[2], reach[3], -reach[4])
        bg:ClearAllPoints()
        bg:SetPoint("TOPLEFT", fill[1], -fill[3])
        bg:SetPoint("BOTTOMRIGHT", -fill[2], fill[4])
        bg:SetColorTexture(th.panel[1], th.panel[2], th.panel[3], 1) -- solid, so nothing behind shows through
        close:ClearAllPoints()
        close:SetPoint("CENTER", f, "TOPRIGHT", x, y)
        close:SetFrameLevel(f:GetFrameLevel() + 20) -- above the art
        if opts.paint then opts.paint(th) end
    end
    f.Dress = Dress
    f:HookScript("OnShow", Dress)
    local function Redo() if f:IsShown() then Dress() end end
    ns.Themed(Redo)
    ns.OnFont(Redo)
end

-- A scroll area with a slim bar to its right, 8 wide, which hides when
-- everything fits, or while scroll.still is set. Returns the scroll frame; scroll.bar:Paint(theme) colours it.
function ns.SlimScroll(parent)
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    local bar = CreateFrame("Slider", nil, parent)
    bar:SetOrientation("VERTICAL")
    bar:SetWidth(8)
    bar:SetMinMaxValues(0, 0)
    bar:SetValue(0)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(0, 0, 0, 0.45)
    bar:SetThumbTexture(WHITE)
    local thumb = bar:GetThumbTexture()
    thumb:SetSize(6, 40)
    bar:Hide()
    bar:SetScript("OnValueChanged", function(_, v) scroll:SetVerticalScroll(v) end)
    scroll:SetScript("OnScrollRangeChanged", function(self, _, range)
        range = range or self:GetVerticalScrollRange() or 0
        local h = self:GetHeight()
        bar:SetShown(range > 1 and not self.still)
        bar:SetMinMaxValues(0, range)
        thumb:SetHeight(math.max(24, h * h / math.max(h + range, 1)))
        if bar:GetValue() > range then bar:SetValue(range) end
    end)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, d) if not self.still then bar:SetValue(bar:GetValue() - d * 40) end end)
    function bar:Paint(th) thumb:SetVertexColor(unpack(th.trim)) end
    scroll.bar = bar
    return scroll
end
