-- dBag: picking items for your alts, in three ways. The letter button beside
-- the search box opens a strip above your items with a drop-down of your alts:
-- choose one, then click what they should get. For just one or two items, the
-- shortcut (Alt+right-click) opens a short list of alts, or drag the item onto
-- an alt's name in the sidebar. Mail.lua keeps the list of what's waiting,
-- MailPost.lua shows it at a mailbox.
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

local main, strip
local picking = false
local current           -- the alt you're picking for (their key)
local covers = {}
local before = {}       -- the marks as they were when you started picking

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
    elseif not current then
        GameTooltip:AddLine(L["Choose an alt above first."], 1, 0.82, 0, true)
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
    local key = self.bag .. ":" .. self.slot
    if not Logic.PickMail(ns.Marks(), key, info.itemID, current) then
        -- changed your mind: a stack you'd put in Auction House or Vendor goes back there
        local was = ns.MarkBeforePicking(key, info.itemID)
        if was and was.to ~= "mail" then ns.Marks()[key] = was end
    end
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
    -- dark for what can't be posted; everything's half dark until an alt is chosen
    c.dim:SetShown(not Pickable(e.info) or not current)
    c.dim:SetAlpha(Pickable(e.info) and 0.7 or 1)
    c:Show()
end

function ns.HidePickCovers()
    for _, c in pairs(covers) do c:Hide() end
end

----------------------------------------------------------------------
-- The strip of alts
----------------------------------------------------------------------
local GAP, PAD, BTN_H = 6, 8, 24

-- Lays the strip out across the items' width; returns the y below it. One
-- line, however many alts you have: the question, the drop-down, what to do
-- next, and Done. A narrow window leaves out the question, then the reminder.
function ns.PlacePickStrip(x, y, width)
    local alts = ns.MailAltList()
    local found
    for _, a in ipairs(alts) do if a.key == current then found = a end end
    if not found then current = nil end -- never guess who it's for

    local th, dd = ns.Theme(), strip.dd
    local bg = Logic.MixColor(th.panel, th.dark, 0.38)
    strip:SetBackdropColor(bg[1], bg[2], bg[3], 1)
    strip:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 1)
    strip.ask:SetText(found and L["Items for"] or L["Who is it for?"])
    strip.ask:SetTextColor(th.accent[1], th.accent[2], th.accent[3])
    strip.tip:SetText(#alts == 0 and L["No alts yet. Log in once on each character with dBag switched on and they'll be listed here."]
        or found and L["Click their items, then press Done"] or "")
    strip.tip:SetTextColor(th.muted[1], th.muted[2], th.muted[3])

    local fit = Logic.PickStripLayout(width - 2 * PAD - strip.done:GetWidth() - GAP,
        math.ceil(strip.ask:GetStringWidth()), GAP, #alts > 0)
    strip.ask:SetShown(fit.ask)
    dd:SetShown(fit.dd > 0)
    dd:SetWidth(math.max(fit.dd, 1))
    dd:ClearAllPoints()
    dd:SetPoint("TOPLEFT", PAD + fit.ddX, -PAD)
    strip.tip:SetShown(fit.tip > 0)
    strip.tip:SetWidth(math.max(fit.tip, 1))
    strip.tip:ClearAllPoints()
    strip.tip:SetPoint("LEFT", strip, "LEFT", PAD + fit.tipX, 0)

    dd.alt = found
    if found then
        local r, g, b = ns.ClassRGB(found.class)
        dd.badge:SetClass(found.class)
        dd.text:SetText(found.name)
        dd.text:SetTextColor(r, g, b)
        dd:SetBackdropBorderColor(r, g, b, 1)
    else
        dd.badge:Hide()
        dd.text:SetText(L["Choose an alt"])
        dd.text:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
        dd:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 1)
    end
    dd.text:SetPoint("LEFT", found and 28 or 9, 0)
    dd.arrow:SetVertexColor(th.trim[1], th.trim[2], th.trim[3])

    local h = BTN_H
    if fit.tip > 0 then h = math.max(h, math.ceil(strip.tip:GetStringHeight() or 0)) end
    h = h + 2 * PAD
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

-- The mark a slot's item had when picking started, or nil
function ns.MarkBeforePicking(key, itemID)
    local m = before[key]
    if m and m.id == itemID then return m end
end

function ns.StartPicking()
    if picking then return end
    if InCombatLockdown() then print(TAG .. L["not in combat."]) return end
    main:Show()
    ns.SetSource("bags") -- your own bags, not the bank or an alt's
    ns.HideWho()
    picking, current = true, nil
    wipe(before)
    for key, m in pairs(ns.Marks()) do before[key] = { id = m.id, to = m.to, who = m.who } end
    ns.Refresh()
end

function ns.StopPicking()
    if not picking then return end
    picking = false
    ns.HidePickCovers()
    strip:Hide()
    ns.HideWho()
    GameTooltip:Hide()
    ns.Refresh()
end

-- You've finished: say what's waiting, or at a mailbox show the list
function ns.DonePicking()
    if not picking then return end
    ns.StopPicking()
    local groups = ns.MailQueue()
    if #groups == 0 then return end
    if ns.MailOpen() then ns.ShowPost() return end
    local stacks, alts, nobody = Logic.MailWaiting(groups)
    if stacks > 0 then
        print(TAG .. L["%s waiting for %s. Visit a mailbox to send them."]:format(
            stacks == 1 and L["1 stack"] or L["%d stacks"]:format(stacks), alts == 1 and L["1 alt"] or L["%d alts"]:format(alts)))
    end
    if nobody > 0 then
        print(TAG .. L["%s in Mail to Alt with no alt chosen yet."]:format(nobody == 1 and L["1 stack"] or L["%d stacks"]:format(nobody)))
    end
end

function ns.TogglePicking()
    if picking then ns.DonePicking() else ns.StartPicking() end
end

----------------------------------------------------------------------
-- The list of alts: under the strip's drop-down, or at the mouse for one item.
-- Then dropping an item on an alt's name.
----------------------------------------------------------------------
local WHO_W, WHO_ROW = 190, 24
local who -- the list's frame. who.choosing: it's the drop-down's

function ns.HideWho() if who then who:Hide() end end

-- Do you choose the alt each time? Not with one "always send to" name set
function ns.AsksWho()
    return (dbagDB.mailTo or "") == "" and #ns.MailAltList() > 0
end

local function MarkFor(bag, slot, itemID, alt)
    ns.Marks()[bag .. ":" .. slot] = { id = itemID, to = "mail", who = alt.key }
    print(TAG .. L["this stack of %s is waiting for %s."]:format(C_Item.GetItemNameByID(itemID) or L["Item"], alt.name))
    ns.RefreshAfterAssign()
    if ns.RefreshPost then ns.RefreshPost() end
end

local function WhoClick(self)
    who:Hide()
    if who.choosing then
        current = self.alt.key
        ns.Refresh()
        return
    end
    local info = C_Container.GetContainerItemInfo(who.bag, who.slot)
    if not info or info.itemID ~= who.itemID then return end -- it's moved since
    if self.alt then MarkFor(who.bag, who.slot, who.itemID, self.alt)
    else ns.MailTakeOff(who.bag, who.slot, who.itemID) end
end

local function WhoRow(i)
    local r = who.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, who)
    r:SetHeight(WHO_ROW)
    r.badge = ns.ClassBadge(r, 16)
    r.badge:SetPoint("LEFT", 5, 0)
    r.text = ns.Text(r, "GameFontHighlightSmall")
    r.text:SetPoint("LEFT", 28, 0)
    r.text:SetPoint("RIGHT", -24, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r.tick = r:CreateTexture(nil, "ARTWORK")
    r.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    r.tick:SetSize(18, 18)
    r.tick:SetPoint("RIGHT", -2, 0)
    r.count = ns.Text(r, "GameFontHighlightSmall")
    r.count:SetPoint("RIGHT", -6, 0)
    r.line = r:CreateTexture(nil, "ARTWORK") -- above "Take it off the list"
    r.line:SetHeight(1)
    r.line:SetPoint("TOPLEFT")
    r.line:SetPoint("TOPRIGHT")
    ns.FlatHighlight(r)
    r:SetScript("OnClick", WhoClick)
    r:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not self.alt then
            GameTooltip:SetText(L["Take it off the list"], 1, 1, 1)
            GameTooltip:AddLine(L["It stays in your bags."], nil, nil, nil, true)
        else
            GameTooltip:SetText(self.alt.name, 1, 1, 1)
            GameTooltip:AddLine(who.choosing and L["Click, then click the items they should get."]
                or L["Click to send them this stack. It waits until you reach a mailbox."], nil, nil, nil, true)
            if not self.alt.known then
                GameTooltip:AddLine(L["Log in on them once before you post: dBag needs to learn their surname."], 1, 0.7, 0.28, true)
            end
        end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    who.rows[i] = r
    return r
end

local function BuildWho()
    who = CreateFrame("Frame", nil, main, "BackdropTemplate") -- closes with the bags
    who:Hide()
    who:SetFrameStrata("DIALOG")
    who:SetClampedToScreen(true)
    who:EnableMouse(true)
    who:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    who.rows = {}
    who.title = ns.Text(who, "GameFontHighlightSmall")
    who.title:SetPoint("TOPLEFT", 9, -8)
    who.title:SetText(L["Who is it for?"])
    -- a click anywhere else closes it
    who:SetScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
    who:SetScript("OnHide", function(self)
        pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_DOWN")
        self:Hide() -- so it doesn't come back when the bags are next opened
    end)
    who:SetScript("OnEvent", function(self)
        if self.at == GetTime() or self:IsMouseOver() then return end -- not the click that opened it
        if self.choosing and strip.dd:IsMouseOver() then return end -- the drop-down closes it itself
        self:Hide()
    end)
end

-- Fills the list. ticked: the alt this item is already for ("" when nobody's
-- been picked), which also offers taking it off; counts: stacks by alt
local function FillWho(width, ticked, counts)
    local th, top, n = ns.Theme(), who.choosing and 4 or 26, 0
    who:SetWidth(width)
    who:SetBackdropColor(th.panel[1], th.panel[2], th.panel[3], 1)
    who:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 1)
    who.title:SetShown(not who.choosing)
    who.title:SetTextColor(th.accent[1], th.accent[2], th.accent[3])
    local function Add(alt)
        n = n + 1
        local r = WhoRow(n)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 4, -top - (n - 1) * WHO_ROW)
        r:SetPoint("TOPRIGHT", -4, -top - (n - 1) * WHO_ROW)
        r.alt = alt
        r.tick:SetShown(alt ~= nil and alt.key == ticked)
        r.count:SetText(alt and counts and counts[alt.key] or "")
        r.line:SetShown(alt == nil)
        r.line:SetColorTexture(th.trim[1], th.trim[2], th.trim[3], 0.35)
        if alt then
            r.badge:SetClass(alt.class)
            r.text:SetText(alt.name)
            r.text:SetTextColor(ns.ClassRGB(alt.class))
        else
            r.badge:Hide()
            r.text:SetText(L["Take it off the list"])
            r.text:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
        end
        r:Show()
    end
    for _, a in ipairs(ns.MailAltList()) do Add(a) end
    if ticked then Add(nil) end
    for i = n + 1, #who.rows do who.rows[i]:Hide() end
    who:SetHeight(top + n * WHO_ROW + 4)
    who:ClearAllPoints()
end

local function OpenWho()
    GameTooltip:Hide()
    who.at = GetTime()
    who:Show()
end

-- Opens the list for one stack, at the mouse. Returns false when there's
-- nobody to choose between, so the caller can do without it.
function ns.AskWho(bag, slot, info)
    if not Pickable(info) or ns.IsBankBag(bag) or not ns.AsksWho() then return false end
    if not who then BuildWho() end
    if who:IsShown() and who.bag == bag and who.slot == slot then who:Hide() return true end
    who.choosing, who.bag, who.slot, who.itemID = false, bag, slot, info.itemID
    FillWho(WHO_W, ns.MailWho(bag, slot, info.itemID))
    local x, y = GetCursorPosition()
    local scale = who:GetEffectiveScale()
    who:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 4, y / scale - 4)
    OpenWho()
    return true
end

-- The strip's drop-down: opens the list under it, or closes it again
local function ToggleChoose(self)
    if not who then BuildWho() end
    if who:IsShown() then who:Hide() return end
    who.choosing, who.bag, who.slot = true, nil, nil
    local counts = {}
    for _, g in ipairs(ns.MailQueue()) do counts[g.id] = #g.items end
    FillWho(math.max(self:GetWidth(), WHO_W), nil, counts)
    who:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -1)
    OpenWho()
end

-- Dropping the item you're holding on an alt's name. Returns false if you
-- aren't holding one.
function ns.DropOnAlt(key)
    local kind, itemID = GetCursorInfo()
    if kind ~= "item" then return false end
    -- a stack you just split goes into a free slot first
    if ns.PlaceSplit and ns.PlaceSplit(itemID) then
        print(TAG .. L["to send part of a stack, split it into a free slot first, then drag that onto their name."])
        return true
    end
    local alt
    for _, a in ipairs(ns.MailAltList()) do if a.key == key then alt = a end end
    local bag, slot
    if ns.lastPickup then bag, slot = ns.lastPickup[1], ns.lastPickup[2] end
    local info = bag and C_Container.GetContainerItemInfo(bag, slot)
    ClearCursor() -- it goes back in its slot
    if not alt then print(TAG .. L["you can't post to that character from this one."])
    elseif not info or info.itemID ~= itemID or ns.IsBankBag(bag) then print(TAG .. L["put it in your bags first."])
    elseif info.isBound then print(TAG .. L["Soulbound, so it can't be posted."])
    else MarkFor(bag, slot, itemID, alt) end
    return true
end

function ns.BuildMailPick(window)
    main = window
    strip = CreateFrame("Frame", nil, main, "BackdropTemplate")
    strip:SetFrameLevel(main:GetFrameLevel() + 11)
    strip:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    strip.done = CreateFrame("Button", nil, strip, "UIPanelButtonTemplate")
    strip.done:SetSize(76, 22)
    strip.done:SetPoint("TOPRIGHT", -PAD, -PAD - 1)
    strip.done:SetText(L["Done"])
    ns.ButtonFace(strip.done, { symbol = "Done" })
    strip.done:SetScript("OnClick", ns.DonePicking)
    strip.done:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Done"], 1, 1, 1)
        GameTooltip:AddLine(L["Moves what you picked to Mail to Alt. It's kept until you reach a mailbox."], nil, nil, nil, true)
        GameTooltip:Show()
    end)
    strip.done:SetScript("OnLeave", GameTooltip_Hide)
    strip.ask = ns.Text(strip, "GameFontHighlight")
    strip.ask:SetPoint("LEFT", strip, "TOPLEFT", PAD, -PAD - BTN_H / 2)
    strip.tip = ns.Text(strip, "GameFontHighlightSmall")
    strip.tip:SetJustifyH("LEFT")

    local dd = CreateFrame("Button", nil, strip, "BackdropTemplate")
    dd:SetHeight(BTN_H)
    dd:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    dd:SetBackdropColor(0, 0, 0, 0.5)
    dd.badge = ns.ClassBadge(dd, 16)
    dd.badge:SetPoint("LEFT", 5, 0)
    dd.text = ns.Text(dd, "GameFontHighlightSmall")
    dd.text:SetPoint("RIGHT", -22, 0)
    dd.text:SetJustifyH("LEFT")
    dd.text:SetWordWrap(false)
    dd.arrow = dd:CreateTexture(nil, "ARTWORK")
    dd.arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
    dd.arrow:SetSize(12, 12)
    dd.arrow:SetPoint("RIGHT", -6, -3)
    ns.FlatHighlight(dd)
    dd:SetScript("OnClick", ToggleChoose)
    dd:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.alt and self.alt.name or L["Choose an alt"], 1, 1, 1)
        GameTooltip:AddLine(self.alt and L["Now click the items they should get. They move to Mail to Alt when you press Done. Click here to choose someone else."]
            or L["Click to see your alts, then click the items they should get."], nil, nil, nil, true)
        if self.alt and not self.alt.known then
            GameTooltip:AddLine(L["Log in on them once before you post: dBag needs to learn their surname."], 1, 0.7, 0.28, true)
        end
        GameTooltip:Show()
    end)
    dd:SetScript("OnLeave", GameTooltip_Hide)
    strip.dd = dd
    strip:Hide()
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_REGEN_DISABLED") -- a fight's starting: give the items back
    f:SetScript("OnEvent", function() ns.StopPicking() end)
end
