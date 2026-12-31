-- dbag's smaller windows (settings, What's New, the troubleshooting report):
-- the same painted frame as the bag, following the Theme and Frame design
-- settings, plus a slim scroll bar in the theme's colour.

local _, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
local WHITE = "Interface\\Buttons\\WHITE8x8"
local FULL_SCALE = 0.55 -- the full frame is painted for the big bag window

-- Themes with their own painted backgrounds (tools/make_backs.py): BackBags
-- behind the bags, BackMail in Send to alts, BackSettings (in dCore) in Settings. The rest have a plain colour.
ns.PAINTED_BACKS = {
    hunter = true, rogue = true, paladin = true, warrior = true, priest = true, mage = true, warlock = true,
    shaman = true, druid = true, stormwind = true, ironforge = true, gnomeregan = true, kaldorei = true,
    horde = true, mulgore = true, forsaken = true, zandalari = true, skyborne = true, factionhorde = true,
    factionalliance = true,
}

-- Paints a window's background: the theme's picture (name) if it has one, or its
-- plain colour. Call ns.FitBack when the window changes size.
function ns.PaintBack(tex, name, th, alpha)
    local set = name and th.art and ns.PAINTED_BACKS[th.art] and ns.ART_SETS and ns.ART_SETS[th.art]
    tex.picture = set and ns.ArtFile(set, name) or nil
    if tex.picture then
        tex:SetTexture(tex.picture)
        tex:SetVertexColor(1, 1, 1, alpha)
        ns.FitBack(tex)
    else
        tex:SetTexCoord(0, 1, 0, 1)
        tex:SetVertexColor(1, 1, 1, 1)
        tex:SetColorTexture(th.panel[1], th.panel[2], th.panel[3], alpha)
    end
end
function ns.FitBack(tex)
    if tex.picture then tex:SetTexCoord(dCore.Cover(tex:GetWidth(), tex:GetHeight())) end
end

local dressed = {}
-- Window scale changed: each window's X is sized again, shown or not, and nothing
-- else is redrawn, so it's safe while the slider's being dragged
function ns.SizeCloseButtons()
    for _, f in ipairs(dressed) do f.SizeClose() end
end

-- Makes `f` follow the theme. Call it after setting f's own OnShow.
--   opts.title: its title   opts.edge: border width when there's no painted frame
--   opts.back: its painted background, for themes that have them (ns.PaintBack)
--   opts.paint(theme): colours the window's own parts
--   opts.size(row, top): for a window with a row of tabs at the top (dCore's
--     settings window): told where they and the pages go, before anything's drawn
-- Otherwise contents start 54 below the top, inside the frame in either design.
function ns.DressWindow(f, opts)
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    local plain = CreateFrame("Frame", nil, f, "BackdropTemplate")
    plain:SetAllPoints()
    plain:SetBackdrop({ edgeFile = WHITE, edgeSize = opts.edge or 2 })
    local title = plain:CreateFontString(nil, "OVERLAY")
    ns.Heading(title, 20)
    title:SetPoint("TOPLEFT", 22, -18)
    -- The close button is drawn here, on Blizzard's theme too: red with a gold X, like
    -- the bag window's. The game's own (UIPanelCloseButton) went missing for Dave on
    -- that theme (30 December). A dCore from before CloseButton makes the same from parts.
    local close, face
    if dCore.CloseButton then
        close, face = dCore.CloseButton(f, function() f:Hide() end)
    else
        close = CreateFrame("Button", nil, f)
        face = dCore.IconButton(close, "Close")
        close:SetScript("OnClick", function() f:Hide() end)
    end
    close:SetSize(ns.Logic.CLOSE_SIZE, ns.Logic.CLOSE_SIZE) -- the bag window's, whatever dCore makes it
    ns.Themed(function(th) face:Paint(th) end)
    -- The same size on screen as the bag window's X, which follows Window scale. Its
    -- place is counted in the button's own scale, so it's divided to stay where it was.
    local closeX, closeY = -18, -18
    local function SizeClose()
        local k = dbagDB.scale or 1
        close:SetScale(k)
        close:ClearAllPoints()
        close:SetPoint("CENTER", f, "TOPRIGHT", closeX / k, closeY / k)
    end
    f.SizeClose = SizeClose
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
        local row, top = 58, 82 -- under a plain title
        if art and art.set.mini then row, top = 62, 86 -- under the header strip
        elseif art then row, top = ns.Logic.ArtTabsRow(art.set, FULL_SCALE, f:GetWidth(), 22, 340) end
        if opts.size then opts.size(row, top) end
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
            else x, y, reach = -38, opts.size and -row or -46, { 36, 36, 55, 38 } end
        else
            title:SetText(opts.title)
            title:SetTextColor(unpack(th.text))
            plain:SetBackdropBorderColor(unpack(th.trim))
        end
        f:SetClampRectInsets(-reach[1], reach[2], reach[3], -reach[4])
        bg:ClearAllPoints()
        bg:SetPoint("TOPLEFT", fill[1], -fill[3])
        bg:SetPoint("BOTTOMRIGHT", -fill[2], fill[4])
        ns.PaintBack(bg, opts.back, th, 1) -- solid, so nothing behind shows through
        f.backFill = fill
        closeX, closeY = x, y
        SizeClose()
        close:SetFrameLevel(f:GetFrameLevel() + 20) -- above the art
        if opts.paint then opts.paint(th) end
    end
    f.Dress, f.back, f.closeButton = Dress, bg, close
    dressed[#dressed + 1] = f
    f:HookScript("OnShow", Dress)
    local function Redo() if f:IsShown() then Dress() end end
    ns.Themed(Redo)
    ns.OnFont(Redo)
end

-- A scroll area with a slim bar to its right, 8 wide, which hides when
-- everything fits, or while scroll.still is set. Returns the scroll frame;
-- scroll.bar:Paint(theme) colours it, and scroll.OnScrolled is called as it moves.
-- The bar is dBag's own, not the game's slider, so the thumb always follows the
-- mouse and a click above or below it jumps there.
-- Painted themes have a painted one, in dCore (tools/make_scroll.py).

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

function ns.SlimScroll(parent)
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
