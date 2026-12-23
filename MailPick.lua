-- dBag: picking items for your alts. The letter button beside the search box
-- opens a strip above your items with a button per alt. Click an alt, then
-- click what they should get. Mail.lua keeps the list, MailPost.lua shows it
-- at a mailbox.
--
-- Bag buttons belong to Blizzard's protected code, so dBag never changes
-- what clicking one does. While you're picking, each item has a clear cover
-- of dBag's own on top, and that takes the click. Picking stops when a fight
-- starts, so the covers are never in the way of using something.

local _, ns = ...
local L, TAG, Logic = ns.L, ns.TAG, ns.Logic
local C_Container = C_Container
local WHITE = "Interface\\Buttons\\WHITE8x8"
local DOT = "Interface\\AddOns\\dbag\\Media\\Dot"
local MAIL_BLUE = { 0.31, 0.76, 0.97 }

local main, strip
local picking = false
local current           -- the alt you're picking for (their key)
local buttons, covers = {}, {}

----------------------------------------------------------------------
-- An alt's badge: their class icon on a disc of their class colour
----------------------------------------------------------------------
local CLASS_ICONS = "Interface\\TargetingFrame\\UI-Classes-Circles"
-- where each class sits in that picture, if the game doesn't say
local COORDS = CLASS_ICON_TCOORDS or {
    WARRIOR = { 0, 0.25, 0, 0.25 }, MAGE = { 0.25, 0.5, 0, 0.25 }, ROGUE = { 0.5, 0.74, 0, 0.25 },
    DRUID = { 0.74, 0.99, 0, 0.25 }, HUNTER = { 0, 0.25, 0.25, 0.5 }, SHAMAN = { 0.25, 0.5, 0.25, 0.5 },
    PRIEST = { 0.5, 0.74, 0.25, 0.5 }, WARLOCK = { 0.74, 0.99, 0.25, 0.5 }, PALADIN = { 0, 0.25, 0.5, 0.75 },
}

function ns.ClassRGB(class)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    return 0.8, 0.8, 0.8
end

local Badge = {}
function Badge:SetPoint(...) self.ring:SetPoint(...) end
function Badge:SetClass(class)
    local coords = class and COORDS[class]
    self.disc:SetVertexColor(ns.ClassRGB(class))
    if coords then self.icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4]) end
    self.icon:SetShown(coords ~= nil)
    self.mark:SetShown(coords == nil)
    self.ring:Show(); self.disc:Show()
end
function Badge:Hide()
    self.ring:Hide(); self.disc:Hide(); self.icon:Hide(); self.mark:Hide()
end
-- who: an alt's key, "" for nobody picked yet (a question mark), nil for none
function Badge:Set(who)
    if not who then return self:Hide() end
    local rec = who ~= "" and ns.CharacterRecord(who)
    self:SetClass(rec and rec.class or nil)
end

function ns.ClassBadge(parent, size)
    local b = {}
    for k, v in pairs(Badge) do b[k] = v end
    b.ring = parent:CreateTexture(nil, "OVERLAY", nil, 5)
    b.ring:SetTexture(DOT)
    b.ring:SetVertexColor(0, 0, 0)
    b.ring:SetSize(size + 2, size + 2)
    b.disc = parent:CreateTexture(nil, "OVERLAY", nil, 6)
    b.disc:SetTexture(DOT)
    b.disc:SetSize(size, size)
    b.disc:SetPoint("CENTER", b.ring)
    b.icon = parent:CreateTexture(nil, "OVERLAY", nil, 7)
    b.icon:SetTexture(CLASS_ICONS)
    b.icon:SetSize(size, size)
    b.icon:SetPoint("CENTER", b.ring)
    b.mark = ns.Text(parent, "GameFontHighlightSmall")
    b.mark:SetPoint("CENTER", b.ring)
    b.mark:SetText("?")
    b:Hide()
    return b
end

-- An item picked for an alt: a thick edge and a tint in their class colour,
-- so it stands out from the thin item quality border, and their badge (for
-- anyone who can't tell the colours apart). Set(who) works as on a badge.
local EDGE = 3
function ns.ItemHighlight(button)
    local h = { parts = {}, badge = ns.ClassBadge(button, 18) }
    h.badge:SetPoint("TOPRIGHT", 4, 4)
    local tint = button:CreateTexture(nil, "ARTWORK", nil, 1)
    tint:SetAllPoints()
    tint.alpha = 0.22
    h.parts[1] = tint
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local t = button:CreateTexture(nil, "OVERLAY", nil, 4)
        local x, y = 0, 0 -- straddles the icon's edge, so neighbours' edges don't meet
        if side == "LEFT" then x = -1 elseif side == "RIGHT" then x = 1 elseif side == "TOP" then y = 1 else y = -1 end
        if side == "TOP" or side == "BOTTOM" then
            t:SetHeight(EDGE)
            t:SetPoint(side .. "LEFT", -1, y)
            t:SetPoint(side .. "RIGHT", 1, y)
        else
            t:SetWidth(EDGE)
            t:SetPoint("TOP" .. side, x, 1)
            t:SetPoint("BOTTOM" .. side, x, -1)
        end
        t.alpha = 1
        h.parts[#h.parts + 1] = t
    end
    function h:Set(who)
        self.badge:Set(who)
        local rec = who and who ~= "" and ns.CharacterRecord(who)
        local r, g, b = ns.ClassRGB(rec and rec.class) -- grey when no alt's been picked
        for _, t in ipairs(self.parts) do
            t:SetColorTexture(r, g, b, t.alpha)
            t:SetShown(who ~= nil and who ~= false)
        end
    end
    h:Set(nil)
    return h
end

----------------------------------------------------------------------
-- The covers over your items
----------------------------------------------------------------------
local function Pickable(info) return info and info.itemID and not info.isBound end

local function CoverTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local info = C_Container.GetContainerItemInfo(self.bag, self.slot)
    if not info then GameTooltip:Hide() return end
    if info.hyperlink then GameTooltip:SetHyperlink(info.hyperlink) end
    local who = ns.MailWho(self.bag, self.slot, info.itemID)
    if not Pickable(info) then
        GameTooltip:AddLine(L["Soulbound, so it can't be posted."], 1, 0.4, 0.4, true)
    elseif who and who == current then
        GameTooltip:AddLine(L["Click to take it off their list."], 0.5, 0.85, 1, true)
    else
        local rec = current and ns.CharacterRecord(current)
        if rec then GameTooltip:AddLine(L["Click to send it to %s."]:format(Logic.FullName(rec, current)), 0.5, 0.85, 1, true) end
    end
    GameTooltip:Show()
end

local function CoverClick(self)
    local info = C_Container.GetContainerItemInfo(self.bag, self.slot)
    if not Pickable(info) or info.isLocked or not current then return end
    Logic.PickMail(ns.Marks(), self.bag .. ":" .. self.slot, info.itemID, current)
    ns.Refresh()
    if ns.RefreshPost then ns.RefreshPost() end
    CoverTip(self)
end

local function Cover(key)
    local c = covers[key]
    if c then return c end
    c = CreateFrame("Button", nil, main)
    c:RegisterForClicks("LeftButtonUp")
    c.dim = c:CreateTexture(nil, "ARTWORK")
    c.dim:SetAllPoints()
    c.dim:SetColorTexture(0, 0, 0, 0.7)
    c:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    c:SetScript("OnClick", CoverClick)
    c:SetScript("OnEnter", CoverTip)
    c:SetScript("OnLeave", GameTooltip_Hide)
    covers[key] = c
    return c
end

-- Called for each item as the bags are drawn. b: Blizzard's button; e: its entry
function ns.CoverForPicking(b, e)
    if not e.info or ns.IsBankBag(e.bag) then return end
    local c = Cover(e.bag .. ":" .. e.slot)
    c.bag, c.slot = e.bag, e.slot
    c:SetFrameLevel(main:GetFrameLevel() + 11) -- above the item buttons (+9), below the sidebar (+12)
    c:ClearAllPoints()
    c:SetAllPoints(b)
    c.dim:SetShown(not Pickable(e.info))
    c:Show()
end

function ns.HidePickCovers()
    for _, c in pairs(covers) do c:Hide() end
end

----------------------------------------------------------------------
-- The strip of alts
----------------------------------------------------------------------
local GAP, PAD, BTN_H = 6, 8, 24

local function AltButton(i)
    local b = buttons[i]
    if b then return b end
    b = CreateFrame("Button", nil, strip, "BackdropTemplate")
    b:SetHeight(BTN_H)
    b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    b.badge = ns.ClassBadge(b, 16)
    b.badge:SetPoint("LEFT", 5, 0)
    b.text = ns.Text(b, "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", 28, 0)
    b.text:SetPoint("RIGHT", -8, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    ns.FlatHighlight(b)
    b:SetScript("OnClick", function(self) current = self.key; ns.Refresh() end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.name, 1, 1, 1)
        GameTooltip:AddLine(self.key == current and L["Now click the items they should get."]
            or L["Click, then click the items they should get."], nil, nil, nil, true)
        if not self.known then
            GameTooltip:AddLine(L["Log in on them once before you post: dBag needs to learn their surname."], 1, 0.7, 0.28, true)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    buttons[i] = b
    return b
end

-- Lays the strip out across the items' width; returns the y below it
function ns.PlacePickStrip(x, y, width)
    local alts, counts = ns.MailAltList(), {}
    for _, g in ipairs(ns.MailQueue()) do counts[g.id] = #g.items end
    local found
    for _, a in ipairs(alts) do if a.key == current then found = true end end
    if not found then current = alts[1] and alts[1].key end

    local th = ns.Theme()
    local cx, cy, right = PAD, PAD, width - PAD
    local firstRight = right - strip.done:GetWidth() - GAP -- the first row leaves room for Done
    for i, a in ipairs(alts) do
        local b = AltButton(i)
        b.key, b.name, b.known = a.key, a.name, a.known
        local n = counts[a.key] or 0
        b.text:SetText(a.name .. (n > 0 and ("  |cffffffff" .. n .. "|r") or ""))
        b.text:SetTextColor(ns.ClassRGB(a.class))
        b.badge:SetClass(a.class)
        local w = math.min(math.ceil(b.text:GetStringWidth()) + 40, width - 2 * PAD)
        local edge = cy == PAD and firstRight or right
        if cx > PAD and cx + w > edge then cx, cy = PAD, cy + BTN_H + GAP end
        if cy == PAD then w = math.min(w, firstRight - cx) end
        b:SetWidth(math.max(w, 40))
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", cx, -cy)
        cx = cx + w + GAP
        local on = a.key == current
        b:SetBackdropColor(on and 1 or 0, on and 0.82 or 0, 0, on and 0.18 or 0.45)
        if on then b:SetBackdropBorderColor(1, 0.82, 0, 1)
        else b:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 0.4) end
        b:Show()
    end
    for i = #alts + 1, #buttons do buttons[i]:Hide() end
    strip.empty:SetShown(#alts == 0)
    strip.empty:SetWidth(math.max(firstRight - PAD, 40))
    local h = cy + BTN_H + PAD
    if #alts == 0 then h = math.max(h, math.ceil(strip.empty:GetStringHeight() or 0) + 2 * PAD) end
    strip:ClearAllPoints()
    strip:SetPoint("TOPLEFT", main, "TOPLEFT", x, y)
    strip:SetSize(width, h)
    strip:Show()
    return y - h
end

----------------------------------------------------------------------
-- Starting and stopping
----------------------------------------------------------------------
function ns.Picking() return picking end

function ns.StartPicking()
    if picking then return end
    if InCombatLockdown() then print(TAG .. L["not in combat."]) return end
    main:Show()
    ns.SetSource("bags") -- your own bags, not the bank or an alt's
    picking = true
    ns.Refresh()
end

function ns.StopPicking()
    if not picking then return end
    picking = false
    ns.HidePickCovers()
    strip:Hide()
    GameTooltip:Hide()
    ns.Refresh()
end

function ns.TogglePicking()
    if picking then ns.StopPicking() else ns.StartPicking() end
end

function ns.BuildMailPick(window)
    main = window
    strip = CreateFrame("Frame", nil, main, "BackdropTemplate")
    strip:SetFrameLevel(main:GetFrameLevel() + 11)
    strip:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    strip:SetBackdropColor(MAIL_BLUE[1], MAIL_BLUE[2], MAIL_BLUE[3], 0.12)
    strip:SetBackdropBorderColor(MAIL_BLUE[1], MAIL_BLUE[2], MAIL_BLUE[3], 0.6)
    strip.done = CreateFrame("Button", nil, strip, "UIPanelButtonTemplate")
    strip.done:SetSize(64, 22)
    strip.done:SetPoint("TOPRIGHT", -PAD, -PAD - 1)
    strip.done:SetText(L["Done"])
    strip.done:SetScript("OnClick", ns.StopPicking)
    strip.done:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Done"], 1, 1, 1)
        GameTooltip:AddLine(L["Your picks are kept until you reach a mailbox."], nil, nil, nil, true)
        GameTooltip:Show()
    end)
    strip.done:SetScript("OnLeave", GameTooltip_Hide)
    strip.empty = ns.Text(strip, "GameFontHighlightSmall")
    strip.empty:SetPoint("TOPLEFT", PAD, -PAD)
    strip.empty:SetJustifyH("LEFT")
    strip.empty:SetText(L["No alts yet. Log in once on each character with dBag switched on and they'll be listed here."])
    strip:Hide()
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_REGEN_DISABLED") -- a fight's starting: give the items back
    f:SetScript("OnEvent", ns.StopPicking)
end
