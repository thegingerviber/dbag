-- dBag: the "Send to alts" window, one list of your alts and what each is
-- getting. It sits beside your bags while you pick: choose an alt, then click
-- items, and the alt you're picking for glows. At a mailbox it opens beside
-- the mail window, and each alt has a Send now button; you can still pick more.
-- Picking is in MailPick.lua, sending in Mail.lua.

local ADDON, ns = ...
local L, Logic = ns.L, ns.Logic
local WHITE = "Interface\\Buttons\\WHITE8x8"

local W, SIDE, TOP, FOOT = 360, 24, 64, 36 -- clear of every theme's artwork (tests/art_spec.lua)
local MIN_H, MAX_H = 220, 520             -- as tall as it needs to be, between these; then it scrolls
local BODY_W = W - 2 * SIDE - 14          -- less the scroll bar
local ICON, ICON_GAP, ROW_PAD = 30, 4, 9
local PER_ROW = math.floor((BODY_W - 2 * ROW_PAD + ICON_GAP) / (ICON + ICON_GAP))
local CARD_GAP, CARD_H = 6, 40            -- an alt's card, two to a row
local CARD_W = (BODY_W - CARD_GAP) / 2
local LABEL_H, LABEL_GAP = 17, 10         -- "Recent" and "Everyone else"
local MANY = 9                            -- more alts than this and there's a search box
local FEW = 4                             -- with no more than this, no headings either
local SEARCH_H = 32                       -- the search box and the gap below it
local LINGER = 0.35                       -- how long the cards stay to show the one you clicked
local PAD = 6                             -- room around the list for a card's glow
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local ADD_H = 28                          -- "+ Add another alt", below the list
local PICK_FOOT = 32                      -- while picking: Done, below everything

local frame, opts
local rows, cards = {}, {}
local clicked          -- the card just clicked, until the cards fold away
local filter = ""      -- what's typed in the search box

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
    r.glow = ns.EdgeGlow(r, true)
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
    r:SetScript("OnClick", function(self) if self.alt then GameTooltip:Hide(); ns.PickFor(self.alt) end end)
    r:SetScript("OnEnter", function(self)
        if not self.alt then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.name:GetText(), 1, 1, 1)
        GameTooltip:AddLine(self.on and L["Click items in your bags to add them."] or L["Click to pick items for them."], nil, nil, nil, true)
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

-- The alt you're picking for is on the list before they have any items, in
-- the same order as the list of names
local function AddCurrent(groups, alt)
    local place = {}
    for i, a in ipairs(ns.MailAltList()) do place[a.key] = i end
    local at = #groups + 1
    for i, g in ipairs(groups) do
        if g.id == alt.key then return end
        if at > i and (place[g.id] or math.huge) > place[alt.key] then at = i end
    end
    table.insert(groups, at, { id = alt.key, name = alt.name, class = alt.class, known = alt.known, items = {}, new = true })
end

-- Draws the alts and their items; returns the height used. current: the alt
-- being picked for, or nil. mailbox: each alt has a Send now button
local function FillGroups(groups, th, mailbox, current)
    local y, busy = 0, ns.MailBusy()
    for i, g in ipairs(groups) do
        local r = Row(i)
        local cr, cg, cb = ns.ClassRGB(g.class)
        local on = current and g.id == current
        r.on = on
        local send = mailbox and not (g.sent or g.none or g.new)
        local line, can
        r.alt = not g.none and g.class and g.id or nil
        r:SetBackdropColor(on and cr * 0.16 or 0, on and cg * 0.16 or 0, on and cb * 0.16 or 0, on and 0.9 or 0.3)
        if on then r:SetBackdropBorderColor(cr, cg, cb, 1) else r:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 0.35) end
        if on then r.glow:Light(cr, cg, cb) else r.glow:Hide() end
        r.stripe:SetColorTexture(cr, cg, cb)
        r.badge:SetClass(g.class)
        r.name:SetText(g.none and L["Not picked yet"] or g.name)
        r.name:SetTextColor(cr, cg, cb)
        r.name:SetWidth(BODY_W - ROW_PAD - 26 - (send and 122 or 34))
        r.count:SetShown(not mailbox and not g.new)
        r.count:SetText(#g.items)
        r.count:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
        if g.sent then line = TICK .. GOOD .. L["Sent:"] .. "|r " .. g.sent
        elseif g.new and g.known then line = L["Now click items in your bags"]
        elseif mailbox or g.none or not g.known then line, can = Status(g) end
        r.info:SetShown(line ~= nil)
        r.send:SetShown(send)
        if send then
            r.send.id = g.id
            r.send:SetText(L["Send now"])
            r.send:SetEnabled(can and not busy and true or false)
            r.send.tip = busy and L["One moment: a letter is on its way."]
                or not g.known and L["Log in on them once, so dBag learns their surname."]
                or L["Posts these items to them. Postage applies."]
        end
        local h = 31
        if line then
            local ink = ns.MailResult(g.id) == "busy" and th.accent or th.muted
            r.info:SetText(line)
            r.info:SetTextColor(ink[1], ink[2], ink[3])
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
-- Choosing an alt: a card for each, the ones you last sent to first
----------------------------------------------------------------------
local function CardEdge(c, lit)
    local th = ns.Theme()
    c:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], lit and 1 or 0.35)
end

local function CardClick(self)
    if clicked then return end -- already folding away
    GameTooltip:Hide()
    clicked = self.alt.key
    ns.ChooseAlt(clicked)
    C_Timer.After(LINGER, function()
        clicked = nil
        ns.RefreshPost()
    end)
end

local function Card(i)
    local c = cards[i]
    if c then return c end
    c = CreateFrame("Button", nil, frame.body, "BackdropTemplate")
    c:SetSize(CARD_W, CARD_H)
    c:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    c.glow = ns.EdgeGlow(c)
    c.badge = ns.ClassBadge(c, 22)
    c.badge:SetPoint("LEFT", 8, 0)
    c.first = ns.Text(c, "GameFontNormal")
    c.first:SetPoint("TOPLEFT", 39, -6)
    c.last = ns.Text(c, "GameFontHighlightSmall") -- their surname, or why they can't get mail yet
    c.last:SetPoint("BOTTOMLEFT", 39, 7)
    for _, fs in ipairs({ c.first, c.last }) do
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
    end
    -- how many stacks they're getting
    c.ring = c:CreateTexture(nil, "ARTWORK", nil, 1)
    c.ring:SetTexture(MEDIA .. "Dot")
    c.ring:SetSize(20, 20)
    c.ring:SetPoint("RIGHT", -7, 0)
    c.disc = c:CreateTexture(nil, "ARTWORK", nil, 2)
    c.disc:SetTexture(MEDIA .. "Dot")
    c.disc:SetVertexColor(0.04, 0.04, 0.04)
    c.disc:SetSize(18, 18)
    c.disc:SetPoint("CENTER", c.ring)
    c.count = ns.Text(c, "GameFontHighlightSmall")
    c.count:SetPoint("CENTER", c.ring)
    ns.FlatHighlight(c)
    c:SetScript("OnClick", CardClick)
    c:SetScript("OnEnter", function(self)
        if self.alt.key ~= clicked then CardEdge(self, true) end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.alt.name, 1, 1, 1)
        if self.alt.known then GameTooltip:AddLine(L["Click, then click the items they should get."], nil, nil, nil, true)
        else GameTooltip:AddLine(L["Log in on them once before you post: dBag needs to learn their surname."], 1, 0.7, 0.28, true) end
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function(self)
        if self.alt.key ~= clicked then CardEdge(self, false) end
        GameTooltip_Hide()
    end)
    cards[i] = c
    return c
end

local function PaintCard(c, a, n, th)
    local r, g, b = ns.ClassRGB(a.class)
    local first, last = a.name:match("^(%S+)%s+(.+)$")
    local on = a.key == clicked
    c.alt = a
    c.badge:SetClass(a.class)
    c.first:SetText(first or a.name)
    c.first:SetTextColor(r, g, b)
    -- better to hear it now than at the mailbox
    c.last:SetText(a.known and last or not a.known and WARN .. L["Log in once first"] .. "|r" or "")
    c.last:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
    for _, fs in ipairs({ c.first, c.last }) do fs:SetWidth(CARD_W - 39 - (n and 30 or 5)) end
    c.ring:SetShown(n ~= nil)
    c.ring:SetVertexColor(th.trim[1] * 0.7, th.trim[2] * 0.7, th.trim[3] * 0.7)
    c.disc:SetShown(n ~= nil)
    c.count:SetText(n or "")
    if on then
        local p = th.panel
        c:SetBackdropColor(p[1] * 0.8 + r * 0.2, p[2] * 0.8 + g * 0.2, p[3] * 0.8 + b * 0.2, 1)
        c:SetBackdropBorderColor(r, g, b, 1)
        c.glow:Light(r, g, b)
    else
        c:SetBackdropColor(0, 0, 0, 0.4)
        CardEdge(c, c:IsMouseOver())
        c.glow:Hide()
    end
end

-- Draws the cards; returns the height used
local function FillCards(alts, groups, th)
    local counts, y, n = {}, 0, 0
    for _, g in ipairs(groups) do counts[g.id] = #g.items end
    local function Grid(list)
        for i, a in ipairs(list) do
            local c = Card(n + i)
            PaintCard(c, a, counts[a.key], th)
            local col, line = (i - 1) % 2, math.floor((i - 1) / 2)
            c:ClearAllPoints()
            -- the one you clicked lifts a little
            c:SetPoint("TOPLEFT", col * (CARD_W + CARD_GAP), -y - line * (CARD_H + CARD_GAP) + (a.key == clicked and 2 or 0))
            c:Show()
        end
        n = n + #list
        y = y + math.ceil(#list / 2) * (CARD_H + CARD_GAP) - CARD_GAP
    end
    local function Label(fs, list)
        fs:SetShown(#list > 0)
        if #list == 0 then return end
        y = y + (y > 0 and LABEL_GAP or 0)
        fs:SetPoint("TOPLEFT", 0, -y)
        fs:SetTextColor(th.accent[1], th.accent[2], th.accent[3])
        y = y + LABEL_H
        Grid(list)
    end

    local recent, rest = {}, alts
    if filter:find("%S") then rest = Logic.FindAlts(alts, filter)
    elseif #alts > FEW then recent, rest = Logic.RecentAlts(alts, dbagDB.mailRecent, 4) end
    if #recent > 0 then
        Label(frame.recent, recent)
        Label(frame.others, rest)
    else
        frame.recent:Hide(); frame.others:Hide()
        if #rest > 0 then Grid(rest) end
    end
    for i = n + 1, #cards do cards[i]:Hide() end
    return y
end

----------------------------------------------------------------------
-- The window
----------------------------------------------------------------------
local function Fill()
    local picking, mailbox = ns.Picking(), ns.MailOpen()
    local alt, choosing = ns.PickingFor()
    if not picking then alt, choosing, clicked = nil, false, nil end
    choosing = choosing or clicked ~= nil -- the cards stay a moment to show who you clicked
    local title = choosing and L["Who's this for?"] or L["Send to alts"]
    if opts.title ~= title then
        opts.title = title
        return frame.Dress() -- repaints the frame, and calls this again
    end

    local th, groups, all = ns.Theme(), ns.MailQueue(), ns.MailAltList()
    local stacks, alts = Logic.MailWaiting(groups)
    local y, empty
    frame.add:Hide()
    if frame.choosing ~= choosing then
        frame.choosing = choosing
        frame.scroll.bar:SetValue(0) -- back to the top
        filter = ""
        frame.search:SetText("")
        frame.search:ClearFocus()
    end
    local searching = choosing and #all > MANY
    frame.searchBox:SetShown(searching)
    frame.searchBox:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 0.55)
    if choosing then
        for _, r in ipairs(rows) do r:Hide() end
        y = FillCards(all, groups, th)
        empty = #all == 0 and L["No alts yet. Log in once on each character with dBag switched on and they'll be listed here."]
            or y == 0 and L["No alts match."]
    else
        for _, c in ipairs(cards) do c:Hide() end
        frame.recent:Hide(); frame.others:Hide()
        AddSent(groups)
        if alt then AddCurrent(groups, alt) end
        y = FillGroups(groups, th, mailbox, alt and alt.key)
        -- back to the cards. With everyone on the list already it's still there,
        -- or somebody with two alts would hardly ever see the cards
        local listed, more = {}, false
        for _, g in ipairs(groups) do listed[g.id] = true end
        for _, a in ipairs(all) do more = more or not listed[a.key] end
        if more or #all > 1 then
            y = y + (y > 0 and 7 or 0)
            frame.add:SetPoint("TOPLEFT", 0, -y)
            frame.add.text:SetText(#groups == 0 and L["+ Choose an alt"] or more and L["+ Add another alt"] or L["Choose a different alt"])
            frame.add.text:SetTextColor(th.accent[1], th.accent[2], th.accent[3])
            frame.add:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 0.35)
            frame.add:Show()
            y = y + ADD_H
        end
    end

    local foot = picking and (not choosing or stacks > 0)
    frame.done:SetShown(foot)
    frame.total:SetShown(foot)
    local waiting = stacks == 0 and "" or L["%s for %s"]:format(stacks == 1 and L["1 stack"] or L["%d stacks"]:format(stacks),
        alts == 1 and L["1 alt"] or L["%d alts"]:format(alts))
    if stacks > 0 and not mailbox then waiting = waiting .. "\n" .. L["Visit a mailbox to send"] end
    frame.total:SetText(waiting)
    frame.total:SetTextColor(th.muted[1], th.muted[2], th.muted[3])

    local below = FOOT + (foot and PICK_FOOT or 0)
    frame.empty:SetShown(empty and true or false)
    if empty then
        frame.empty:SetText(empty)
        frame.empty:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
        y = math.ceil(frame.empty:GetStringHeight() or 0) + 8
    end
    local top = TOP + (searching and SEARCH_H or 0)
    frame.empty:SetPoint("TOPLEFT", SIDE, -top - 4)
    -- with a search box it keeps its height as you type, so nothing jumps about
    local h = math.min(math.max(top + y + below, searching and frame.tall or MIN_H), MAX_H)
    frame.tall = searching and h or nil
    frame:SetHeight(h)
    frame.scroll:SetPoint("TOPLEFT", SIDE - PAD, -top + PAD)
    frame.scroll:SetHeight(h - top - below + 2 * PAD)
    frame.holder:SetHeight(y + 2 * PAD)
end

-- Holds the window by its top left corner, so it grows and shrinks downwards
local function HoldTop()
    local left, top = frame:GetLeft(), frame:GetTop()
    if not left or not top then return end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end

-- Beside the mail window at a mailbox, otherwise beside your bags; or where you
-- last dragged it to (one place for each)
local function PointKey() return ns.MailOpen() and "postPoint" or "pickPoint" end
local function Place()
    frame:SetHeight(MAX_H) -- a spot saved from another corner was saved at this height
    frame:ClearAllPoints()
    local p, bags = dbagDB[PointKey()], ns.bagWindow
    if p then
        frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
        HoldTop()
    elseif not ns.MailOpen() and bags then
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

local function BuildAdd(body)
    local add = CreateFrame("Button", nil, body, "BackdropTemplate")
    add:SetSize(BODY_W, ADD_H)
    add:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    add:SetBackdropColor(0, 0, 0, 0.3)
    add.text = ns.Text(add, "GameFontHighlight")
    add.text:SetPoint("CENTER")
    ns.FlatHighlight(add)
    add:SetScript("OnClick", function() GameTooltip:Hide(); ns.ChangeAlt() end)
    add:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Pick items for someone else."], 1, 1, 1)
        GameTooltip:Show()
    end)
    add:SetScript("OnLeave", GameTooltip_Hide)
    return add
end

-- The search box, for when you have a lot of alts, in the theme's own edge
local function BuildSearch(f)
    local box = CreateFrame("Frame", nil, f, "BackdropTemplate")
    box:SetSize(BODY_W, 24)
    box:SetPoint("TOPLEFT", SIDE, -TOP)
    box:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    box:SetBackdropColor(0, 0, 0, 0.5)
    local e = CreateFrame("EditBox", nil, box, "SearchBoxTemplate")
    e:SetAutoFocus(false)
    e:SetPoint("TOPLEFT", 6, -1)
    e:SetPoint("BOTTOMRIGHT", -3, 1)
    for _, k in ipairs({ "Left", "Right", "Middle" }) do if e[k] then e[k]:Hide() end end -- the game's own edge
    ns.UseBoxFont(e)
    if e.Instructions then
        ns.UseBoxFont(e.Instructions)
        e.Instructions:SetText(L["Search alts"])
    end
    e:HookScript("OnTextChanged", function(self)
        local text = self:GetText() or ""
        if text == filter then return end
        filter = text
        f.scroll.bar:SetValue(0)
        ns.RefreshPost()
    end)
    e:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Search alts"], 1, 1, 1)
        GameTooltip:AddLine(L["Type part of a name, or a class."], nil, nil, nil, true)
        GameTooltip:Show()
    end)
    e:HookScript("OnLeave", GameTooltip_Hide)
    f.searchBox, f.search = box, e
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
        if self:IsShown() then return end
        self.choosing = nil -- starts afresh next time, with the search box empty
        if ns.Picking() then ns.DonePicking(true) end
    end)
    f:Hide()
    table.insert(UISpecialFrames, "dbagPostFrame") -- Escape closes it
    f.scroll = ns.SlimScroll(f)
    f.scroll:SetPoint("TOPLEFT", SIDE - PAD, -TOP + PAD)
    f.scroll:SetSize(BODY_W + 2 * PAD, MAX_H - TOP - FOOT + 2 * PAD)
    f.scroll.bar:SetPoint("TOPLEFT", f.scroll, "TOPRIGHT", 5 - PAD, -PAD)
    f.scroll.bar:SetPoint("BOTTOMLEFT", f.scroll, "BOTTOMRIGHT", 5 - PAD, PAD)
    f.holder = CreateFrame("Frame", nil, f.scroll)
    f.holder:SetSize(BODY_W + 2 * PAD, 1)
    f.scroll:SetScrollChild(f.holder)
    f.body = CreateFrame("Frame", nil, f.holder)
    f.body:SetPoint("TOPLEFT", PAD, -PAD)
    f.body:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    f.recent = ns.Text(f.body, "GameFontHighlightSmall")
    f.recent:SetText(L["Recent"])
    f.others = ns.Text(f.body, "GameFontHighlightSmall")
    f.others:SetText(L["Everyone else"])
    BuildSearch(f)
    f.add = BuildAdd(f.body)
    f.empty = ns.Text(f, "GameFontHighlight")
    f.empty:SetWidth(BODY_W)
    f.empty:SetJustifyH("LEFT")
    f.total = ns.Text(f, "GameFontHighlightSmall")
    f.total:SetPoint("LEFT", f, "BOTTOMLEFT", SIDE, FOOT + 11) -- level with Done
    f.total:SetJustifyH("LEFT")
    f.done = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.done:SetSize(82, 22)
    f.done:SetPoint("BOTTOMRIGHT", -SIDE - 14, FOOT)
    f.done:SetText(L["Done"])
    ns.ButtonFace(f.done, { symbol = "Done" })
    f.done:SetScript("OnClick", function() ns.DonePicking() end)
    f.done:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["Done"], 1, 1, 1)
        GameTooltip:AddLine(L["Your picks are kept until you send them."], nil, nil, nil, true)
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
