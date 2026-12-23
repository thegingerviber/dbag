-- dBag: picking items for your alts, in three ways. The envelope button at
-- the top of the bags opens a window beside your bags (MailPost.lua): choose an alt
-- there, then click what they should get. For just one or two items, the
-- shortcut (Alt+right-click) opens a short list of alts, or drag the item onto
-- an alt's name in the sidebar. Mail.lua keeps the list of what's waiting,
-- MailPost.lua shows it, here and at a mailbox.
--
-- Bag buttons belong to Blizzard's protected code, so dBag never changes
-- what clicking one does. While you're picking, each item has a clear cover
-- of dBag's own on top, and that takes the click. Picking stops when a fight
-- starts, so the covers are never in the way of using something.

local _, ns = ...
local L, TAG, Logic = ns.L, ns.TAG, ns.Logic
local C_Container = C_Container
local WHITE = "Interface\\Buttons\\WHITE8x8"
local MEDIA = "Interface\\AddOns\\dbag\\Media\\"
local DOT = MEDIA .. "Dot"

local main
local picking = false
local current           -- the alt you're picking for (their key)
local choosing = false  -- the window is showing every name to choose from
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

-- An item picked for an alt: a thin edge in their class colour, a soft glow
-- that breathes, a sparkle now and then, and their badge (for anyone who can't
-- tell the colours apart). It pops as you pick it. Set(who) works as on a badge.
local EDGE = 1.5
local DIM, BRIGHT, BREATH = 0.25, 0.55, 1.2 -- the glow swells between these, this many seconds each way
local GLOW = 47 -- the glow reaches 5 past the icon (tools/make_sparkle.py)
local SPARKLES = { { -13, 13, 20 }, { 12, -13, 16 } } -- from the icon's middle, and how big

local function Anim(group, kind, sec, from, to, order)
    local a = group:CreateAnimation(kind)
    a:SetDuration(sec)
    a:SetOrder(order or 1)
    if kind == "Alpha" then
        a:SetFromAlpha(from)
        a:SetToAlpha(to)
    end
    return a
end

-- Made the first time an item's picked: most slots never need them
local function Effects(button)
    local fx = { loops = {}, tints = {} }
    local function Light(file, size, layer)
        local t = button:CreateTexture(nil, "OVERLAY", nil, layer)
        t:SetTexture(MEDIA .. file)
        t:SetBlendMode("ADD")
        t:SetSize(size, size)
        t:SetPoint("CENTER")
        return t
    end
    fx.glow = Light("PickGlow", GLOW, 2)
    local breathe = fx.glow:CreateAnimationGroup()
    breathe:SetLooping("BOUNCE")
    Anim(breathe, "Alpha", BREATH, DIM, BRIGHT):SetSmoothing("IN_OUT")
    fx.loops[1] = breathe
    for i, at in ipairs(SPARKLES) do
        local star = Light("Sparkle", at[3], 6)
        star:SetPoint("CENTER", at[1], at[2])
        star:SetAlpha(0)
        local g = star:CreateAnimationGroup()
        g:SetLooping("REPEAT")
        Anim(g, "Alpha", 0.3, 0, 1, 1):SetStartDelay(0.4 + 2 * math.random()) -- so they don't all go at once
        Anim(g, "Rotation", 0.7, nil, nil, 2):SetDegrees(45)
        Anim(g, "Alpha", 0.7, 1, 0, 2)
        Anim(g, "Alpha", 0.8, 0, 0, 3)
        fx.loops[i + 1] = g
        fx.tints[i] = star
    end
    -- the pop: a flash that bursts outwards as you pick it
    fx.flash = Light("PickGlow", GLOW + 6, 3)
    fx.flash:SetAlpha(0)
    fx.pop = fx.flash:CreateAnimationGroup()
    Anim(fx.pop, "Alpha", 0.4, 0.7, 0)
    local grow = Anim(fx.pop, "Scale", 0.4)
    if grow.SetScaleFrom then
        grow:SetScaleFrom(0.8, 0.8)
        grow:SetScaleTo(1.35, 1.35)
    else
        grow:SetScale(1.35, 1.35)
    end
    return fx
end

-- The same glow around something wider, such as an alt's card, in step with the
-- items': the picture's corners keep their shape and its sides stretch.
local GLOW_OUT, GLOW_CORNER, GLOW_CUT = 5, 14.7, 20 / 64 -- how far it reaches, and its corners on screen and in the picture
local SOFT = 0.7 -- a dark card shows it up more than an icon does, so a little less looks the same
function ns.EdgeGlow(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetPoint("TOPLEFT", -GLOW_OUT, GLOW_OUT)
    f:SetPoint("BOTTOMRIGHT", GLOW_OUT, -GLOW_OUT)
    f.parts = {}
    local cut = { { 0, GLOW_CUT }, { GLOW_CUT, 1 - GLOW_CUT }, { 1 - GLOW_CUT, 1 } }
    for col = 1, 3 do
        for row = 1, 3 do
            if col ~= 2 or row ~= 2 then -- nothing behind the words
                local t = f:CreateTexture(nil, "ARTWORK")
                t:SetTexture(MEDIA .. "PickGlow")
                t:SetBlendMode("ADD")
                t:SetTexCoord(cut[col][1], cut[col][2], cut[row][1], cut[row][2])
                local x1, x2 = col > 1 and GLOW_CORNER or 0, col < 3 and -GLOW_CORNER or 0
                local y1, y2 = row > 1 and -GLOW_CORNER or 0, row < 3 and GLOW_CORNER or 0
                if col == 2 then
                    t:SetPoint(row == 1 and "TOPLEFT" or "BOTTOMLEFT", x1, 0)
                    t:SetPoint(row == 1 and "TOPRIGHT" or "BOTTOMRIGHT", x2, 0)
                    t:SetHeight(GLOW_CORNER)
                elseif row == 2 then
                    t:SetPoint(col == 1 and "TOPLEFT" or "TOPRIGHT", 0, y1)
                    t:SetPoint(col == 1 and "BOTTOMLEFT" or "BOTTOMRIGHT", 0, y2)
                    t:SetWidth(GLOW_CORNER)
                else
                    t:SetPoint((row == 1 and "TOP" or "BOTTOM") .. (col == 1 and "LEFT" or "RIGHT"))
                    t:SetSize(GLOW_CORNER, GLOW_CORNER)
                end
                f.parts[#f.parts + 1] = t
            end
        end
    end
    local g = f:CreateAnimationGroup()
    g:SetLooping("BOUNCE")
    Anim(g, "Alpha", BREATH, DIM, BRIGHT):SetSmoothing("IN_OUT")
    f:SetScript("OnShow", function() g:Stop(); g:Play() end)
    f:Hide()
    function f:Light(r, gr, b)
        for _, t in ipairs(self.parts) do t:SetVertexColor(r, gr, b, SOFT) end
        self:Show()
    end
    return f
end

function ns.ItemHighlight(button)
    local h = { parts = {}, badge = ns.ClassBadge(button, 18) }
    h.badge:SetPoint("TOPRIGHT", 4, 4)
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local t = button:CreateTexture(nil, "OVERLAY", nil, 4)
        if side == "TOP" or side == "BOTTOM" then
            t:SetHeight(EDGE)
            t:SetPoint(side .. "LEFT")
            t:SetPoint(side .. "RIGHT")
        else
            t:SetWidth(EDGE)
            t:SetPoint("TOP" .. side)
            t:SetPoint("BOTTOM" .. side)
        end
        h.parts[#h.parts + 1] = t
    end
    local fx
    local function Play()
        if not (fx and h.who) then return end
        for _, g in ipairs(fx.loops) do if not g:IsPlaying() then g:Play() end end
    end
    button:HookScript("OnShow", Play) -- hiding the bags stops them
    function h:Set(who)
        local was = self.who
        self.who = who or nil
        self.badge:Set(who)
        for _, t in ipairs(self.parts) do t:SetShown(self.who ~= nil) end
        if not who then
            if was then
                for _, g in ipairs(fx.loops) do g:Stop() end
                fx.pop:Stop()
                fx.glow:Hide()
            end
            return
        end
        fx = fx or Effects(button)
        local rec = who ~= "" and ns.CharacterRecord(who)
        local r, g, b = ns.ClassRGB(rec and rec.class) -- grey when no alt's been picked
        for _, t in ipairs(self.parts) do t:SetColorTexture(r, g, b) end
        fx.glow:SetVertexColor(r, g, b)
        fx.glow:Show()
        fx.flash:SetVertexColor(r, g, b)
        for _, t in ipairs(fx.tints) do t:SetVertexColor((r + 2) / 3, (g + 2) / 3, (b + 2) / 3) end
        Play()
        if picking and was ~= who then
            fx.pop:Stop()
            fx.pop:Play()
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
        GameTooltip:AddLine(L["Choose who it's for first."], 1, 0.82, 0, true)
    elseif who and who == current then
        GameTooltip:AddLine(L["Click to take it off their list."], 0.5, 0.85, 1, true)
    else
        local rec = current and ns.CharacterRecord(current)
        if rec then GameTooltip:AddLine((who and who ~= "" and L["Click to send it to %s instead."] or L["Click to send it to %s."])
            :format(Logic.FullName(rec, current)), 0.5, 0.85, 1, true) end
    end
    GameTooltip:Show()
end

local function CoverClick(self)
    local info = C_Container.GetContainerItemInfo(self.bag, self.slot)
    if not Pickable(info) or info.isLocked or not current or ns.MailBusy() then return end
    local key = self.bag .. ":" .. self.slot
    if not Logic.PickMail(ns.Marks(), key, info.itemID, current) then ns.RestoreMark(key, info.itemID) end
    choosing = false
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
-- Starting and stopping
----------------------------------------------------------------------
function ns.Picking() return picking end

-- The mark a slot's item had when picking started, or nil
function ns.MarkBeforePicking(key, itemID)
    local m = before[key]
    if m and m.id == itemID then return m end
end

-- Taken off the list again: a stack you'd put in Auction House or Vendor
-- before you started picking goes back there
function ns.RestoreMark(key, itemID)
    local was = picking and ns.MarkBeforePicking(key, itemID)
    if was and was.to ~= "mail" then ns.Marks()[key] = was end
end

-- The alt being picked for (as in ns.MailAltList), and whether the window
-- should show every name to choose from
function ns.PickingFor()
    local alt
    for _, a in ipairs(ns.MailAltList()) do if a.key == current then alt = a end end
    if not alt then current = nil end -- never guess who it's for
    return alt, choosing or not alt
end

function ns.ChooseAlt(key)
    current, choosing = key, false
    ns.Refresh() -- the items light up, ready to click
    ns.RefreshPost()
end

-- Clicking an alt in the window, picking already or not
function ns.PickFor(key)
    if not picking then ns.StartPicking() end
    if picking then ns.ChooseAlt(key) end -- not in combat
end

-- Back to the names, for someone else
function ns.ChangeAlt()
    if not picking then return ns.StartPicking() end
    choosing = true
    ns.RefreshPost()
end

function ns.StartPicking()
    if picking then return end
    if InCombatLockdown() then print(TAG .. L["not in combat."]) return end
    main:Show()
    ns.SetSource("bags") -- your own bags, not the bank or an alt's
    ns.HideWho()
    local alts = ns.MailAltList()
    picking, current, choosing = true, #alts == 1 and alts[1].key or nil, #alts ~= 1 -- only one alt: it's for them
    wipe(before)
    for key, m in pairs(ns.Marks()) do before[key] = { id = m.id, to = m.to, who = m.who } end
    ns.ShowPost()
    ns.Refresh()
end

function ns.StopPicking()
    if not picking then return end
    picking = false
    ns.HidePickCovers()
    ns.HidePost()
    ns.HideWho()
    GameTooltip:Hide()
    ns.Refresh()
end

-- You've finished: say what's waiting, or at a mailbox show the list.
-- closed: you closed the window, so don't open it again
function ns.DonePicking(closed)
    if not picking then return end
    ns.StopPicking()
    local groups = ns.MailQueue()
    if #groups == 0 then return end
    if ns.MailOpen() then
        if not closed then ns.ShowPost() end
        return
    end
    local stacks, alts, nobody = Logic.MailWaiting(groups)
    if stacks > 0 then
        print(TAG .. L["%s waiting for %s. Visit a mailbox to send them."]:format(
            stacks == 1 and L["1 stack"] or L["%d stacks"]:format(stacks), alts == 1 and L["1 alt"] or L["%d alts"]:format(alts)))
    end
    if nobody > 0 then
        print(TAG .. L["%s in Mail to Alt with no alt chosen yet."]:format(nobody == 1 and L["1 stack"] or L["%d stacks"]:format(nobody)))
    end
end

-- How many stacks are waiting, on the Send to alts button
function ns.PaintMailCount()
    local n = Logic.MailWaiting(ns.MailQueue())
    main.sendToAlts.count:SetText(n > 0 and n or "")
end

-- The Send to alts button at the top of your bags: starts picking, or
-- finishes. At a mailbox, it brings back the list if you'd closed it.
function ns.SendToAlts()
    if picking then ns.DonePicking()
    elseif ns.MailOpen() and #ns.MailQueue() > 0 and not ns.PostShown() then ns.ShowPost()
    else ns.StartPicking() end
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
    who:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    who.rows = {}
    who.title = ns.Text(who, "GameFontHighlightSmall")
    who.title:SetPoint("TOPLEFT", 9, -8)
    who.title:SetText(L["Who's this for?"])
    -- a click anywhere else closes it
    who:SetScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
    who:SetScript("OnHide", function(self)
        pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_DOWN")
        self:Hide() -- so it doesn't come back when the bags are next opened
    end)
    who:SetScript("OnEvent", function(self)
        if self.at == GetTime() or self:IsMouseOver() then return end -- not the click that opened it
        self:Hide()
    end)
end

-- Fills the list. ticked: the alt this item is already for ("" when nobody's
-- been picked), which also offers taking it off
local function FillWho(ticked)
    local th, top, n = ns.Theme(), 26, 0
    who:SetWidth(WHO_W)
    who:SetBackdropColor(th.panel[1], th.panel[2], th.panel[3], 1)
    who:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 1)
    who.title:SetTextColor(th.accent[1], th.accent[2], th.accent[3])
    local function Add(alt)
        n = n + 1
        local r = WhoRow(n)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 4, -top - (n - 1) * WHO_ROW)
        r:SetPoint("TOPRIGHT", -4, -top - (n - 1) * WHO_ROW)
        r.alt = alt
        r.tick:SetShown(alt ~= nil and alt.key == ticked)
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

-- Opens the list for one stack, at the mouse. Returns false when there's
-- nobody to choose between, so the caller can do without it.
function ns.AskWho(bag, slot, info)
    if not Pickable(info) or ns.IsBankBag(bag) or not ns.AsksWho() then return false end
    if not who then BuildWho() end
    if who:IsShown() and who.bag == bag and who.slot == slot then who:Hide() return true end
    who.bag, who.slot, who.itemID = bag, slot, info.itemID
    FillWho(ns.MailWho(bag, slot, info.itemID))
    local x, y = GetCursorPosition()
    local scale = who:GetEffectiveScale()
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
    ns.bagWindow = window -- MailPost.lua opens beside it
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_REGEN_DISABLED") -- a fight's starting: give the items back
    f:SetScript("OnEvent", function(_, event) if event == "PLAYER_REGEN_DISABLED" then ns.StopPicking() end end)
end
