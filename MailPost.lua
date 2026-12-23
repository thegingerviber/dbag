-- dBag: the "Send to alts" window. While you pick, it sits beside your bags:
-- choose an alt, then click what they should get, and your picks build up in
-- the list. At a mailbox it opens beside the mail window, with a Send now
-- button for each alt. Picking is in MailPick.lua, sending in Mail.lua.

local _, ns = ...
local L, Logic = ns.L, ns.Logic
local WHITE = "Interface\\Buttons\\WHITE8x8"

local W, SIDE, TOP, FOOT = 360, 24, 64, 26
local MIN_H, MAX_H = 220, 520             -- as tall as it needs to be, between these; then it scrolls
local BODY_W = W - 2 * SIDE - 14          -- less the scroll bar
local ICON, ICON_GAP, ROW_PAD = 30, 4, 9
local PER_ROW = math.floor((BODY_W - 2 * ROW_PAD + ICON_GAP) / (ICON + ICON_GAP))
local CHOOSE_H = 30                       -- a name in the list of alts
local PICK_HEAD, PICK_FOOT = 76, 32       -- while picking: who it's for above the list, Done below it

local frame, opts
local rows, names = {}, {}

----------------------------------------------------------------------
-- An alt's items
----------------------------------------------------------------------
local function ItemButton(row, i)
    local b = row.items[i]
    if b then return b end
    b = CreateFrame("Button", nil, row)
    b:SetSize(ICON, ICON)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.count:SetPoint("BOTTOMRIGHT", -1, 1)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnClick", function(self)
        if ns.MailBusy() then return end
        GameTooltip:Hide()
        ns.MailTakeOff(self.it[1], self.it[2], self.it[3])
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.it.link then GameTooltip:SetHyperlink(self.it.link) end
        GameTooltip:AddLine(L["Click to take it off the list. It stays in your bags."], 0.5, 0.85, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    row.items[i] = b
    return b
end

local function Row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, frame.body, "BackdropTemplate")
    r:SetWidth(BODY_W)
    r:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    r.stripe = r:CreateTexture(nil, "ARTWORK") -- in their class colour
    r.stripe:SetWidth(3)
    r.stripe:SetPoint("TOPLEFT")
    r.stripe:SetPoint("BOTTOMLEFT")
    r.items = {}
    r.badge = ns.ClassBadge(r, 18)
    r.badge:SetPoint("TOPLEFT", ROW_PAD, -7)
    r.name = ns.Text(r, "GameFontNormal")
    r.name:SetPoint("TOPLEFT", ROW_PAD + 26, -9)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.count = ns.Text(r, "GameFontHighlightSmall")
    r.count:SetPoint("TOPRIGHT", -ROW_PAD, -10)
    r.info = ns.Text(r, "GameFontHighlightSmall")
    r.info:SetPoint("TOPLEFT", ROW_PAD, -31)
    r.info:SetWidth(BODY_W - 2 * ROW_PAD)
    r.info:SetJustifyH("LEFT")
    -- while picking, click an alt in the list to pick for them
    r:SetScript("OnClick", function(self)
        if self.alt and ns.Picking() then ns.ChooseAlt(self.alt) end
    end)
    r:SetScript("OnEnter", function(self)
        if not (self.alt and ns.Picking()) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.name:GetText(), 1, 1, 1)
        GameTooltip:AddLine(L["Click to pick more items for them."], nil, nil, nil, true)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    r.send = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    r.send:SetSize(110, 22)
    r.send:SetPoint("TOPRIGHT", -7, -6)
    r.send:SetMotionScriptsWhileDisabled(true)
    ns.ButtonFace(r.send, { symbol = "Letter" })
    r.send:SetScript("OnClick", function(self) ns.PostTo(self.id) end)
    r.send:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Send now"], 1, 1, 1)
        GameTooltip:AddLine(self.tip, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    r.send:SetScript("OnLeave", GameTooltip_Hide)
    rows[i] = r
    return r
end

local TICK = "|TInterface\\Buttons\\UI-CheckBox-Check:16:16|t"
local GOOD, BAD, WARN = "|cff7fe07f", "|cffff7060", "|cffffb347"

-- What the line under a name says, and what its button can do
local function Status(g)
    local state, text = ns.MailResult(g.id)
    if state == "busy" then return text end
    if state == "manual" then return WARN .. text .. "|r", true end
    if state == "failed" then return BAD .. text .. "|r", true end
    if g.none then return WARN .. L["No alt picked. Use the envelope button at the top of your bags."] .. "|r" end
    if not g.known then return WARN .. L["Log in on them once, so dBag learns their surname."] .. "|r" end
    local n, letters = #g.items, Logic.Letters(#g.items, ATTACHMENTS_MAX_SEND)
    local line = (n == 1 and L["1 stack"] or L["%d stacks"]:format(n)) .. " · "
        .. (letters == 1 and L["1 letter"] or L["%d letters"]:format(letters))
    return line, true
end

-- Alts already posted to this visit stay on the list, marked as sent
local function AddSent(groups)
    local seen, done = {}, {}
    for _, g in ipairs(groups) do seen[g.id] = true end
    for id, r in pairs(ns.MailResults()) do
        if r.state == "sent" and not seen[id] then
            done[#done + 1] = { id = id, sent = r.text, items = {} }
        end
    end
    table.sort(done, function(a, b) return a.id < b.id end)
    for _, g in ipairs(done) do
        local rec = ns.CharacterRecord(g.id)
        g.class = rec and rec.class
        g.name = rec and Logic.FullName(rec, g.id) or g.id:gsub("^name:", "")
        groups[#groups + 1] = g
    end
end

-- Draws the alts and their items; returns the height used. current: the alt
-- being picked for, or nil at a mailbox, where each alt has a Send now button
local function FillGroups(groups, th, picking, current)
    local y, busy = 0, ns.MailBusy()
    for i, g in ipairs(groups) do
        local r = Row(i)
        local cr, cg, cb = ns.ClassRGB(g.class)
        local on = picking and current and g.id == current
        r.alt = not g.none and g.class and g.id or nil
        r:SetBackdropColor(on and cr * 0.16 or 0, on and cg * 0.16 or 0, on and cb * 0.16 or 0, on and 0.9 or 0.3)
        r:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 0.35)
        r.stripe:SetColorTexture(cr, cg, cb)
        r.badge:SetClass(g.class)
        r.name:SetText(g.none and L["Not picked yet"] or g.name)
        r.name:SetTextColor(cr, cg, cb)
        r.name:SetWidth(BODY_W - ROW_PAD - 26 - ((picking or g.sent or g.none) and 34 or 122))
        r.count:SetShown(picking)
        r.count:SetText(#g.items)
        r.count:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
        r.info:SetShown(not picking)
        r.send:SetShown(not picking and not g.sent and not g.none)
        local h = 31
        if not picking then
            local ink = ns.MailResult(g.id) == "busy" and th.accent or th.muted
            r.info:SetTextColor(ink[1], ink[2], ink[3])
            if g.sent then
                r.info:SetText(TICK .. GOOD .. L["Sent:"] .. "|r " .. g.sent)
            else
                local line, can = Status(g)
                r.info:SetText(line)
                r.send.id = g.id
                r.send:SetText(L["Send now"])
                r.send:SetEnabled(can and not busy and true or false)
                r.send.tip = busy and L["One moment: a letter is on its way."]
                    or not g.known and L["Log in on them once, so dBag learns their surname."]
                    or L["Posts these items to them. A letter holds 12 stacks, so more than that goes as several letters. Postage applies."]
            end
            h = h + math.max(12, math.ceil(r.info:GetStringHeight() or 0)) + 6 -- a long message takes two lines
        end
        for k, it in ipairs(g.items) do
            local b = ItemButton(r, k)
            b.it = it
            b.icon:SetTexture(it.icon)
            b.count:SetText(it.count > 1 and it.count or "")
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", ROW_PAD + ((k - 1) % PER_ROW) * (ICON + ICON_GAP),
                -h - math.floor((k - 1) / PER_ROW) * (ICON + ICON_GAP))
            b:Show()
        end
        for k = #g.items + 1, #r.items do r.items[k]:Hide() end
        local lines = math.ceil(#g.items / PER_ROW)
        if lines > 0 then h = h + lines * (ICON + ICON_GAP) - ICON_GAP + ROW_PAD end
        r:SetHeight(h)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -y)
        r:Show()
        y = y + h + 7
    end
    for i = #groups + 1, #rows do rows[i]:Hide() end
    return math.max(y - 7, 0)
end

----------------------------------------------------------------------
-- Choosing an alt: every name, with its class icon
----------------------------------------------------------------------
local function NameRow(i)
    local r = names[i]
    if r then return r end
    r = CreateFrame("Button", nil, frame.body)
    r:SetSize(BODY_W, CHOOSE_H)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * CHOOSE_H)
    r.bg = r:CreateTexture(nil, "BACKGROUND") -- lit for the one you're picking for
    r.bg:SetAllPoints()
    r.badge = ns.ClassBadge(r, 20)
    r.badge:SetPoint("LEFT", 6, 0)
    r.text = ns.Text(r, "GameFontHighlight")
    r.text:SetPoint("LEFT", 36, 0)
    r.text:SetPoint("RIGHT", -30, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r.count = ns.Text(r, "GameFontHighlightSmall")
    r.count:SetPoint("RIGHT", -8, 0)
    r.line = r:CreateTexture(nil, "ARTWORK")
    r.line:SetHeight(1)
    r.line:SetPoint("BOTTOMLEFT")
    r.line:SetPoint("BOTTOMRIGHT")
    ns.FlatHighlight(r)
    r:SetScript("OnClick", function(self) GameTooltip:Hide(); ns.ChooseAlt(self.alt.key) end)
    r:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.alt.name, 1, 1, 1)
        GameTooltip:AddLine(L["Click, then click the items they should get."], nil, nil, nil, true)
        if not self.alt.known then
            GameTooltip:AddLine(L["Log in on them once before you post: dBag needs to learn their surname."], 1, 0.7, 0.28, true)
        end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    names[i] = r
    return r
end

local function FillNames(alts, groups, th, current)
    local counts = {}
    for _, g in ipairs(groups) do counts[g.id] = #g.items end
    for i, a in ipairs(alts) do
        local r = NameRow(i)
        local cr, cg, cb = ns.ClassRGB(a.class)
        r.alt = a
        r.badge:SetClass(a.class)
        r.text:SetText(a.name)
        r.text:SetTextColor(cr, cg, cb)
        r.count:SetText(counts[a.key] or "")
        r.bg:SetColorTexture(cr, cg, cb, a.key == current and 0.16 or 0)
        r.line:SetColorTexture(th.trim[1], th.trim[2], th.trim[3], 0.14)
        r:Show()
    end
    for i = #alts + 1, #names do names[i]:Hide() end
    return #alts * CHOOSE_H
end

----------------------------------------------------------------------
-- The window
----------------------------------------------------------------------
local function PaintHead(alt, th)
    local head = frame.head
    head:SetShown(alt ~= nil)
    if not alt then return end
    local r, g, b = ns.ClassRGB(alt.class)
    head.alt = alt
    head:SetBackdropColor(r * 0.16, g * 0.16, b * 0.16, 1)
    head:SetBackdropBorderColor(r, g, b, 1)
    head.badge:SetClass(alt.class)
    head.name:SetText(alt.name)
    head.name:SetTextColor(r, g, b)
    head.small:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
    head.change:SetTextColor(th.accent[1], th.accent[2], th.accent[3])
    head.so:SetTextColor(th.accent[1], th.accent[2], th.accent[3])
end

local function Fill()
    local picking = ns.Picking()
    local alt, choosing = ns.PickingFor()
    choosing = picking and choosing
    local title = choosing and L["Who is it for?"] or L["Send to alts"]
    if opts.title ~= title then
        opts.title = title
        return frame.Dress() -- repaints the frame, and calls this again
    end

    local th, groups = ns.Theme(), ns.MailQueue()
    if not picking then AddSent(groups) end
    local y, empty
    if choosing then
        local alts = ns.MailAltList()
        for _, r in ipairs(rows) do r:Hide() end
        y = FillNames(alts, groups, th, alt and alt.key)
        empty = #alts == 0 and L["No alts yet. Log in once on each character with dBag switched on and they'll be listed here."]
    else
        for _, r in ipairs(names) do r:Hide() end
        y = FillGroups(groups, th, picking, alt and alt.key)
        empty = #groups == 0 and (picking and L["Nothing yet. Click items in your bags."]
            or L["Nothing's waiting. Use the envelope button at the top of your bags to pick items for your alts."])
    end
    PaintHead(picking and not choosing and alt or nil, th)

    local stacks, alts = Logic.MailWaiting(groups)
    local foot = picking and (not choosing or stacks > 0)
    frame.done:SetShown(foot)
    frame.total:SetShown(foot)
    frame.total:SetText(stacks == 0 and "" or L["%s for %s"]:format(stacks == 1 and L["1 stack"] or L["%d stacks"]:format(stacks),
        alts == 1 and L["1 alt"] or L["%d alts"]:format(alts)))
    frame.total:SetTextColor(th.muted[1], th.muted[2], th.muted[3])

    local top = TOP + (picking and not choosing and PICK_HEAD or 0)
    local below = FOOT + (foot and PICK_FOOT or 0)
    frame.empty:SetShown(empty and true or false)
    if empty then
        frame.empty:SetText(empty)
        frame.empty:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
        frame.empty:ClearAllPoints()
        frame.empty:SetPoint("TOPLEFT", SIDE, -top - 4)
        y = math.ceil(frame.empty:GetStringHeight() or 0) + 8
    end
    local h = math.min(math.max(top + y + below, MIN_H), MAX_H)
    frame:SetHeight(h)
    frame.body:SetHeight(math.max(y, 1))
    frame.scroll:ClearAllPoints()
    frame.scroll:SetPoint("TOPLEFT", SIDE, -top)
    frame.scroll:SetSize(BODY_W, h - top - below)
end

-- Holds the window by its top left corner, so it grows and shrinks downwards
local function HoldTop()
    local left, top = frame:GetLeft(), frame:GetTop()
    if not left or not top then return end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end

-- Beside your bags while you pick, or beside the mail window; or where you
-- last dragged it to (one place for each)
local function PointKey() return ns.Picking() and "pickPoint" or "postPoint" end
local function Place()
    frame:SetHeight(MAX_H) -- a spot saved from another corner was saved at this height
    frame:ClearAllPoints()
    local p, bags = dbagDB[PointKey()], ns.bagWindow
    if p then
        frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
        HoldTop()
    elseif ns.Picking() and bags then
        -- to the right, or the left when there's no room
        local art = bags.art
        local gap = art and not art.set.mini and 76 or 24 -- the full frames stick out further
        local scale = bags:GetEffectiveScale() / frame:GetEffectiveScale()
        local right = (bags:GetRight() or 0) * scale
        if right + gap + W + 12 <= UIParent:GetWidth() then frame:SetPoint("TOPLEFT", bags, "TOPRIGHT", gap, 0)
        else frame:SetPoint("TOPRIGHT", bags, "TOPLEFT", -gap, 0) end
    elseif MailFrame then frame:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 44, 0)
    else frame:SetPoint("CENTER"); HoldTop() end
end

local function BuildHead(f)
    local head = CreateFrame("Button", nil, f, "BackdropTemplate")
    head:SetPoint("TOPLEFT", SIDE, -TOP)
    head:SetSize(BODY_W, 48)
    head:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 2 })
    head.small = ns.Text(head, "GameFontHighlightSmall")
    head.small:SetPoint("TOPLEFT", 9, -6)
    head.small:SetText(L["Picking for"])
    head.badge = ns.ClassBadge(head, 18)
    head.badge:SetPoint("BOTTOMLEFT", 9, 7)
    head.change = ns.Text(head, "GameFontHighlightSmall")
    head.change:SetPoint("BOTTOMRIGHT", -9, 10)
    head.change:SetText(L["Change"])
    head.name = ns.Text(head, "GameFontNormal")
    head.name:SetPoint("BOTTOMLEFT", 35, 9)
    head.name:SetPoint("RIGHT", head.change, "LEFT", -6, 0)
    head.name:SetJustifyH("LEFT")
    head.name:SetWordWrap(false)
    head.so = ns.Text(head, "GameFontHighlightSmall")
    head.so:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -9)
    head.so:SetText(L["Selected so far"])
    ns.FlatHighlight(head)
    head:SetScript("OnClick", function() GameTooltip:Hide(); ns.ChangeAlt() end)
    head:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.alt.name, 1, 1, 1)
        GameTooltip:AddLine(L["Now click the items they should get. Click here to choose someone else."], nil, nil, nil, true)
        GameTooltip:Show()
    end)
    head:SetScript("OnLeave", GameTooltip_Hide)
    return head
end

local function Build()
    local f = CreateFrame("Frame", "dbagPostFrame", UIParent)
    f:SetSize(W, MAX_H)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not dbagDB.locked then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        HoldTop()
        local p, _, rp, x, y = self:GetPoint()
        dbagDB[PointKey()] = { p, rp, x, y }
    end)
    -- closing it while you pick is the same as Done (not when Alt+Z hides everything)
    f:SetScript("OnHide", function(self)
        if not self:IsShown() and ns.Picking() then ns.DonePicking(true) end
    end)
    f:Hide()
    table.insert(UISpecialFrames, "dbagPostFrame") -- Escape closes it
    f.head = BuildHead(f)
    f.scroll = ns.SlimScroll(f)
    f.scroll:SetPoint("TOPLEFT", SIDE, -TOP)
    f.scroll:SetSize(BODY_W, MAX_H - TOP - FOOT)
    f.scroll.bar:SetPoint("TOPLEFT", f.scroll, "TOPRIGHT", 5, 0)
    f.scroll.bar:SetPoint("BOTTOMLEFT", f.scroll, "BOTTOMRIGHT", 5, 0)
    f.body = CreateFrame("Frame", nil, f.scroll)
    f.body:SetSize(BODY_W, 1)
    f.scroll:SetScrollChild(f.body)
    f.empty = ns.Text(f, "GameFontHighlight")
    f.empty:SetWidth(BODY_W)
    f.empty:SetJustifyH("LEFT")
    f.total = ns.Text(f, "GameFontHighlightSmall")
    f.total:SetPoint("BOTTOMLEFT", SIDE, FOOT + 5)
    f.done = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.done:SetSize(82, 22)
    f.done:SetPoint("BOTTOMRIGHT", -SIDE - 14, FOOT)
    f.done:SetText(L["Done"])
    ns.ButtonFace(f.done, { symbol = "Done" })
    f.done:SetScript("OnClick", function() ns.DonePicking() end)
    f.done:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Done"], 1, 1, 1)
        GameTooltip:AddLine(L["Moves what you picked to Mail to Alt. It's kept until you reach a mailbox."], nil, nil, nil, true)
        GameTooltip:Show()
    end)
    f.done:SetScript("OnLeave", GameTooltip_Hide)
    opts = { title = L["Send to alts"], paint = function(th)
        f.scroll.bar:Paint(th)
        Fill()
    end }
    ns.DressWindow(f, opts)
    return f
end

function ns.ShowPost()
    frame = frame or Build()
    Place()
    frame:Show()
    frame:Raise()
    ns.RefreshPost() -- it may have been open already
end
function ns.PostShown() return frame ~= nil and frame:IsShown() end
function ns.HidePost() if frame then frame:Hide() end end
function ns.RefreshPost()
    if frame and frame:IsShown() then ns.SafeCall("post window", Fill) end
end
