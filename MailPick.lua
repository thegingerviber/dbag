-- dBag: picking items for your alts, in three ways. The letter button beside
-- the search box opens a strip above your items with a button per alt: click
-- an alt, then click what they should get. For just one or two items, the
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
local MAIL_BLUE = { 0.31, 0.76, 0.97 }

local main, strip
local picking = false
local current           -- the alt you're picking for (their key)
local buttons, covers = {}, {}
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
        GameTooltip:AddLine(L["Click an alt above first."], 1, 0.82, 0, true)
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
    for _, a in ipairs(alts) do if a.key == current then found = a end end
    if not found then current = nil end -- never guess who it's for

    -- what to do next, beside the Done button
    local promptW = math.max(width - 2 * PAD - strip.done:GetWidth() - GAP, 40)
    if #alts == 0 then
        strip.prompt:SetText(L["No alts yet. Log in once on each character with dBag switched on and they'll be listed here."])
    elseif found then
        strip.prompt:SetText(L["Now click the items for %s. They'll move to Mail to Alt when you press Done."]
            :format("|cffffd100" .. found.name .. "|r"))
    else
        strip.prompt:SetText("|cffffd100" .. L["Who is it for?"] .. "|r " .. L["Click an alt."])
    end
    strip.prompt:SetWidth(promptW)
    local promptH = math.max(BTN_H, math.ceil(strip.prompt:GetStringHeight() or 0))

    local th = ns.Theme()
    local top = PAD + promptH + GAP
    local cx, cy, right = PAD, top, width - PAD
    for i, a in ipairs(alts) do
        local b = AltButton(i)
        b.key, b.name, b.known = a.key, a.name, a.known
        local n = counts[a.key] or 0
        b.text:SetText(a.name .. (n > 0 and ("  |cffffffff" .. n .. "|r") or ""))
        b.text:SetTextColor(ns.ClassRGB(a.class))
        b.badge:SetClass(a.class)
        local w = math.min(math.ceil(b.text:GetStringWidth()) + 40, width - 2 * PAD)
        if cx > PAD and cx + w > right then cx, cy = PAD, cy + BTN_H + GAP end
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
    local h = #alts > 0 and cy + BTN_H + PAD or PAD + promptH + PAD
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
-- One item at a time: the short list of alts, and dropping on a name
----------------------------------------------------------------------
local WHO_W, WHO_ROW = 190, 24
local who -- the list's frame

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
    local info = C_Container.GetContainerItemInfo(who.bag, who.slot)
    if not info or info.itemID ~= who.itemID then return end -- it's moved since
    if self.alt then MarkFor(who.bag, who.slot, who.itemID, self.alt)
    else ns.MailTakeOff(who.bag, who.slot, who.itemID) end
end

local function WhoRow(i)
    local r = who.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, who)
    r:SetSize(WHO_W - 8, WHO_ROW)
    r:SetPoint("TOPLEFT", 4, -26 - (i - 1) * WHO_ROW)
    r.badge = ns.ClassBadge(r, 16)
    r.badge:SetPoint("LEFT", 5, 0)
    r.text = ns.Text(r, "GameFontHighlightSmall")
    r.text:SetPoint("LEFT", 28, 0)
    r.text:SetPoint("RIGHT", -22, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r.tick = r:CreateTexture(nil, "ARTWORK")
    r.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    r.tick:SetSize(18, 18)
    r.tick:SetPoint("RIGHT", -2, 0)
    ns.FlatHighlight(r)
    r:SetScript("OnClick", WhoClick)
    r:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not self.alt then
            GameTooltip:SetText(L["Take it off the list"], 1, 1, 1)
            GameTooltip:AddLine(L["It stays in your bags."], nil, nil, nil, true)
        else
            GameTooltip:SetText(self.alt.name, 1, 1, 1)
            GameTooltip:AddLine(L["Click to send them this stack. It waits until you reach a mailbox."], nil, nil, nil, true)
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
    who:SetWidth(WHO_W)
    who:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    who:SetBackdropColor(0.05, 0.05, 0.06, 0.97)
    who:SetBackdropBorderColor(MAIL_BLUE[1], MAIL_BLUE[2], MAIL_BLUE[3], 0.8)
    who.rows = {}
    who.title = ns.Text(who, "GameFontNormalSmall")
    who.title:SetPoint("TOPLEFT", 9, -8)
    who.title:SetText(L["Who is it for?"])
    -- a click anywhere else closes it
    who:SetScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
    who:SetScript("OnHide", function(self)
        pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_DOWN")
        self:Hide() -- so it doesn't come back when the bags are next opened
    end)
    who:SetScript("OnEvent", function(self)
        if self.at ~= GetTime() and not self:IsMouseOver() then self:Hide() end -- not the click that opened it
    end)
end

-- Opens the list for one stack, at the mouse. Returns false when there's
-- nobody to choose between, so the caller can do without it.
function ns.AskWho(bag, slot, info)
    if not Pickable(info) or ns.IsBankBag(bag) or not ns.AsksWho() then return false end
    if not who then BuildWho() end
    if who:IsShown() and who.bag == bag and who.slot == slot then who:Hide() return true end
    who.bag, who.slot, who.itemID = bag, slot, info.itemID
    local now, n = ns.MailWho(bag, slot, info.itemID), 0
    for _, a in ipairs(ns.MailAltList()) do
        n = n + 1
        local r = WhoRow(n)
        r.alt = a
        r.badge:SetClass(a.class)
        r.text:SetText(a.name)
        r.text:SetTextColor(ns.ClassRGB(a.class))
        r.tick:SetShown(a.key == now)
        r:Show()
    end
    if now then
        n = n + 1
        local r = WhoRow(n)
        r.alt = nil
        r.badge:Hide()
        r.text:SetText(L["Take it off the list"])
        r.text:SetTextColor(0.8, 0.8, 0.8)
        r.tick:Hide()
        r:Show()
    end
    for i = n + 1, #who.rows do who.rows[i]:Hide() end
    who:SetHeight(30 + n * WHO_ROW)
    local x, y = GetCursorPosition()
    local scale = who:GetEffectiveScale()
    who:ClearAllPoints()
    who:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 4, y / scale - 4)
    GameTooltip:Hide()
    who.at = GetTime()
    who:Show()
    return true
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
    strip:SetBackdropColor(MAIL_BLUE[1], MAIL_BLUE[2], MAIL_BLUE[3], 0.12)
    strip:SetBackdropBorderColor(MAIL_BLUE[1], MAIL_BLUE[2], MAIL_BLUE[3], 0.6)
    strip.done = CreateFrame("Button", nil, strip, "UIPanelButtonTemplate")
    strip.done:SetSize(64, 22)
    strip.done:SetPoint("TOPRIGHT", -PAD, -PAD - 1)
    strip.done:SetText(L["Done"])
    ns.ButtonFace(strip.done)
    strip.done:SetScript("OnClick", ns.DonePicking)
    strip.done:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Done"], 1, 1, 1)
        GameTooltip:AddLine(L["Moves what you picked to Mail to Alt. It's kept until you reach a mailbox."], nil, nil, nil, true)
        GameTooltip:Show()
    end)
    strip.done:SetScript("OnLeave", GameTooltip_Hide)
    strip.prompt = ns.Text(strip, "GameFontHighlight")
    strip.prompt:SetPoint("TOPLEFT", PAD, -PAD - 4)
    strip.prompt:SetJustifyH("LEFT")
    strip:Hide()
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_REGEN_DISABLED") -- a fight's starting: give the items back
    f:SetScript("OnEvent", function() ns.StopPicking() end)
end
