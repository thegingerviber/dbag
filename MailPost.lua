-- dBag: the "Send to alts" window. Each alt has a mail pouch, and the one you're
-- picking for is open, with their items inside. It sits beside your bags while
-- you pick: choose an alt, then click items. At a mailbox it opens beside the
-- mail window, where every pouch with something in it is open and has a Send now
-- button; you can still pick more. With a lot of alts, the empty pouches fold
-- away once you've chosen. Picking is in MailPick.lua, sending in Mail.lua.

local ADDON, ns = ...
local L, Logic = ns.L, ns.Logic
local WHITE = "Interface\\Buttons\\WHITE8x8"

local W, SIDE, TOP, FOOT = 360, 24, 64, 36 -- clear of every theme's artwork (tests/art_spec.lua)
local MIN_H, MAX_H = 220, 600             -- as tall as it needs to be, between these; then it scrolls
local BODY_W = W - 2 * SIDE - 14          -- less the scroll bar
local ICON, ICON_GAP = 30, 4
local GAP = 6                             -- between pouches
local MANY = 9                            -- more alts than this and there's a search box
local FEW = 4                             -- with no more than this, every pouch always shows
local SEARCH_H = 32                       -- the search box and the gap below it
local LINGER = 0.35                       -- how long the empty pouches stay after you choose
local PAD = 6                             -- room around the list
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local ADD_H = 28                          -- "+ Add another alt", below the list
local PICK_FOOT = 32                      -- while picking: Done, below everything

-- The pouches' pictures, made by tools/make_pouches.py, which has these numbers
-- too. BODY_W wide, and each part's top and height in the picture.
local SHUT_H, FLAP_H, EDGE_H, BASE_H = 52, 46, 58, 16
local BODY_TOP = 32                       -- an open pouch's body starts here, behind its flap
local INSIDE, INSIDE_X = 52, 12           -- where its contents start
local TAG_X, TAG_W = 40, 112              -- the words on the name tag
local PART = { shut = { 2, 88 }, flap = { 96, 78 }, side = { 178, 48 }, base = { 226, 27 }, line = { 2, 98 }, glow = { 102, 98 } }
local GLOW = 0.7                          -- how strong the light along the open flap is

local frame, opts
local rows = {}
local clicked          -- the alt just chosen, until the empty pouches fold away
local recent = {}      -- who was mailed when, as the window opened, so the order holds still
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

local function Part(r, name, layer, level)
    local t = r:CreateTexture(nil, layer, nil, level)
    local at = PART[name]
    t:SetTexCoord(3 / 512, 509 / 512, at[1] / 256, (at[1] + at[2]) / 256)
    return t
end

-- An alt's pouch
local function Row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, frame.body)
    r:SetWidth(BODY_W)
    r.shut = Part(r, "shut", "BACKGROUND", 1)
    r.shut:SetPoint("TOPLEFT")
    r.shut:SetSize(BODY_W, SHUT_H)
    r.base = Part(r, "base", "BACKGROUND", 1)
    r.base:SetPoint("BOTTOMLEFT")
    r.base:SetSize(BODY_W, BASE_H)
    r.side = Part(r, "side", "BACKGROUND", 1) -- stretches to fit what's inside
    r.side:SetPoint("TOPLEFT", 0, -BODY_TOP)
    r.side:SetPoint("BOTTOMRIGHT", 0, BASE_H)
    r.flap = Part(r, "flap", "BORDER", 1)
    r.flap:SetPoint("TOPLEFT")
    r.flap:SetSize(BODY_W, FLAP_H)
    -- lit under the mouse
    r.over = { shut = Part(r, "shut", "HIGHLIGHT"), flap = Part(r, "flap", "HIGHLIGHT") }
    for k, t in pairs(r.over) do
        t:SetAllPoints(r[k])
        t:SetBlendMode("ADD")
        t:SetAlpha(0.3)
    end
    -- the flap's edge, in their class colour
    r.line = Part(r, "line", "BORDER", 2)
    r.line:SetTexture(MEDIA .. "PouchEdge")
    r.line:SetPoint("TOPLEFT")
    r.line:SetSize(BODY_W, EDGE_H)
    r.glow = CreateFrame("Frame", nil, r)
    r.glow:SetPoint("TOPLEFT")
    r.glow:SetSize(BODY_W, EDGE_H)
    r.glow.light = Part(r.glow, "glow", "ARTWORK")
    r.glow.light:SetTexture(MEDIA .. "PouchEdge")
    r.glow.light:SetBlendMode("ADD")
    r.glow.light:SetAllPoints()
    ns.Breathe(r.glow)

    r.items = {}
    r.badge = ns.ClassBadge(r, 22)
    r.first = ns.Text(r, "GameFontNormal")
    r.last = ns.Text(r, "GameFontHighlightSmall") -- their surname, or why they can't get mail yet
    for _, fs in ipairs({ r.first, r.last }) do
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        fs:SetWidth(TAG_W)
    end
    r.count = ns.Text(r, "GameFontNormal")
    r.count:SetPoint("TOPRIGHT", -12, -9)
    r.info = ns.Text(r, "GameFontHighlightSmall")
    r.info:SetPoint("TOPLEFT", INSIDE_X, -INSIDE)
    r.info:SetWidth(BODY_W - 2 * INSIDE_X)
    r.info:SetJustifyH("LEFT")
    r:SetScript("OnClick", function(self)
        if not self.alt then return end
        GameTooltip:Hide()
        local key = self.alt
        clicked = key
        ns.PickFor(key)
        C_Timer.After(LINGER, function()
            if clicked ~= key then return end
            clicked = nil
            ns.RefreshPost()
        end)
    end)
    r:SetScript("OnEnter", function(self)
        if not self.alt then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.name, 1, 1, 1)
        GameTooltip:AddLine(self.on and L["Click items in your bags to add them."] or L["Click to pick items for them."], nil, nil, nil, true)
        if not self.known then GameTooltip:AddLine(L["Log in on them once, so dBag learns their surname."], 1, 0.7, 0.28, true) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    r.send = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    r.send:SetSize(110, 22)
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

-- Every pouch to show, in order: your alts, the ones you last sent to first when
-- there are a lot, then anything waiting that isn't for one of them.
-- all: every alt; everyone: empty pouches too. Returns the list, and whether
-- any alt was left out.
local function Pouches(all, everyone, current)
    local waiting, sent, out, left = {}, {}, {}, false
    local groups = ns.MailQueue()
    for _, g in ipairs(groups) do waiting[g.id] = g end
    -- alts already posted to this visit stay, marked as sent
    for id, r in pairs(ns.MailResults()) do if r.state == "sent" and not waiting[id] then sent[id] = r.text end end
    local alts, rest = {}, all
    if filter:find("%S") then rest = Logic.FindAlts(all, filter)
    elseif #all > FEW then alts, rest = Logic.RecentAlts(all, recent, 4) end
    for _, a in ipairs(rest) do alts[#alts + 1] = a end
    local mine = {}
    for _, a in ipairs(all) do mine[a.key] = true end
    for _, a in ipairs(alts) do
        local g = waiting[a.key]
        if g or sent[a.key] or everyone or a.key == current then
            out[#out + 1] = { id = a.key, name = a.name, class = a.class, known = a.known, items = g and g.items or {}, sent = sent[a.key], alt = true }
        else left = true end
    end
    if filter:find("%S") then return out, left end
    for _, g in ipairs(groups) do if not mine[g.id] then out[#out + 1] = g end end
    for id, text in pairs(sent) do -- somebody whose name was typed in Settings
        if not mine[id] then out[#out + 1] = { id = id, name = id:gsub("^name:", ""), known = true, sent = text, items = {} } end
    end
    return out, left
end

local function Art(th)
    local set = th.art and ns.ART_SETS and ns.ART_SETS[th.art]
    return MEDIA .. (set and set.folder .. "\\" or "") .. "Pouch"
end

-- Draws one pouch; returns how tall it is
local function FillPouch(r, g, th, mailbox, current)
    local cr, cg, cb = ns.ClassRGB(g.class)
    local busy, on = ns.MailBusy(), current ~= nil and g.id == current
    local open = on or g.none or g.sent ~= nil or (mailbox and #g.items > 0)
    local send = mailbox and #g.items > 0 and not g.none
    r.alt, r.name, r.known, r.on = g.alt and g.id or nil, g.name, g.known, on

    local art = Art(th)
    for _, k in ipairs({ "shut", "flap" }) do
        r[k]:SetTexture(art)
        r[k]:SetShown((k == "flap") == open)
        r.over[k]:SetTexture(art)
        r.over[k]:SetShown(r.alt ~= nil and (k == "flap") == open)
    end
    for _, k in ipairs({ "side", "base" }) do
        r[k]:SetTexture(art)
        r[k]:SetShown(open)
    end
    r.line:SetShown(on)
    r.line:SetVertexColor(cr, cg, cb)
    r.glow.light:SetVertexColor(cr, cg, cb, GLOW)
    r.glow:SetShown(on)

    -- the name tag, which is shorter on an open pouch
    local name = g.none and L["Not picked yet"] or g.name
    local first, last = name:match("^(%S+)%s+(.+)$")
    if g.none then first, last = name, nil end
    if not (g.known or g.none) then last = WARN .. L["Log in once first"] .. "|r" end -- better to hear it now than at the mailbox
    r.badge:SetPoint("CENTER", r, "TOPLEFT", 24, open and -21.5 or -26)
    r.badge:SetClass(g.class)
    r.first:SetText(first or name)
    r.first:SetTextColor(cr, cg, cb)
    r.last:SetText(last or "")
    r.last:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
    r.first:SetPoint("TOPLEFT", TAG_X, last and (open and -9 or -13) or (open and -15 or -20))
    r.last:SetPoint("TOPLEFT", TAG_X, open and -22 or -28)
    local ink = #g.items > 0 and th.text or th.muted
    r.count:SetText(#g.items)
    r.count:SetTextColor(ink[1], ink[2], ink[3])
    r.count:SetShown(g.sent == nil)

    -- what's inside
    local line, can
    if not open then line = nil
    elseif g.sent then line = TICK .. GOOD .. L["Sent:"] .. "|r " .. g.sent
    elseif #g.items == 0 then line = L["Now click items in your bags"]
    elseif mailbox or g.none then line, can = Status(g) end
    r.info:SetShown(line ~= nil)
    local h = open and INSIDE or SHUT_H
    if line then
        local c = ns.MailResult(g.id) == "busy" and th.accent or th.muted
        r.info:SetText(line)
        r.info:SetTextColor(c[1], c[2], c[3])
        h = h + math.max(12, math.ceil(r.info:GetStringHeight() or 0)) + 5 -- a long message takes two lines
    end
    r.send:SetShown(send)
    if send then
        r.send.id = g.id
        r.send:SetPoint("TOPRIGHT", -INSIDE_X, -h - (ICON - 22) / 2)
        r.send:SetText(L["Send now"])
        r.send:SetEnabled(can and not busy and true or false)
        r.send.tip = busy and L["One moment: a letter is on its way."]
            or not g.known and L["Log in on them once, so dBag learns their surname."]
            or L["Posts these items to them. Postage applies."]
    end
    local shown = open and #g.items or 0
    local perRow = math.floor((BODY_W - 2 * INSIDE_X - (send and 116 or 0) + ICON_GAP) / (ICON + ICON_GAP))
    for k = 1, shown do
        local b, it = ItemButton(r, k), g.items[k]
        b.it = it
        b.icon:SetTexture(it.icon)
        b.count:SetText(it.count > 1 and it.count or "")
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", INSIDE_X + ((k - 1) % perRow) * (ICON + ICON_GAP),
            -h - math.floor((k - 1) / perRow) * (ICON + ICON_GAP))
        b:Show()
    end
    for k = shown + 1, #r.items do r.items[k]:Hide() end
    if shown > 0 then h = h + math.ceil(shown / perRow) * (ICON + ICON_GAP) - ICON_GAP end
    return open and h + (shown > 0 and 13 or 8) or h
end

----------------------------------------------------------------------
-- The window
----------------------------------------------------------------------
local function Fill()
    local picking, mailbox = ns.Picking(), ns.MailOpen()
    local alt, choosing = ns.PickingFor()
    if not picking then alt, choosing, clicked = nil, false, nil end
    choosing = choosing or clicked ~= nil -- the empty pouches stay a moment, so you see yours open
    local title = choosing and L["Who's this for?"] or L["Send to alts"]
    if opts.title ~= title then
        opts.title = title
        return frame.Dress() -- repaints the frame, and calls this again
    end

    local th, all = ns.Theme(), ns.MailAltList()
    local stacks, alts = Logic.MailWaiting(ns.MailQueue())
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

    local list, left = Pouches(all, choosing or #all <= FEW, alt and alt.key)
    local y = 0
    for i, g in ipairs(list) do
        local r = Row(i)
        local h = FillPouch(r, g, th, mailbox, alt and alt.key)
        r:SetHeight(h)
        r:SetPoint("TOPLEFT", 0, -y)
        r:Show()
        y = y + h + GAP
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
    frame.add:SetShown(left and not choosing)
    if left and not choosing then
        frame.add:SetPoint("TOPLEFT", 0, -y)
        frame.add.text:SetText(#list > 0 and L["+ Add another alt"] or L["+ Choose an alt"])
        frame.add.text:SetTextColor(th.accent[1], th.accent[2], th.accent[3])
        frame.add:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 0.35)
        y = y + ADD_H + GAP
    end
    y = math.max(y - GAP, 0)
    local empty = #all == 0 and #list == 0 and L["No alts yet. Log in once on each character with dBag switched on and they'll be listed here."]
        or #list == 0 and searching and L["No alts match."]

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
    if not frame:IsShown() then
        wipe(recent)
        for name, at in pairs(dbagDB.mailRecent or {}) do recent[name] = at end
    end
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
