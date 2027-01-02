-- dBag: the "Send to alts" window. Each alt has a mail pouch, and the one you're
-- picking for is open, with their items inside; clicking it again closes it. It
-- sits beside your bags while you pick: choose an alt, then click items. At a
-- mailbox it opens beside the mail window, where every pouch with something in it
-- is open and has a Send now button; you can still pick more. It stays one size.
-- With a lot of alts it starts with a few and a "Show more" button, then scrolls.
-- Picking is in MailPick.lua, sending in Mail.lua.

local ADDON, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
local L, Logic = ns.L, ns.Logic
local WHITE = "Interface\\Buttons\\WHITE8x8"

local W, H, SIDE, TOP, FOOT = 360, 400, 24, 64, 36 -- clear of every theme's artwork (tests/art_spec.lua)
local BODY_W = W - 2 * SIDE - 14          -- less the scroll bar
local ICON, ICON_GAP = 30, 4
local GAP = 6                             -- between pouches
local MANY = 9                            -- more alts than this and there's a search box
local FEW = 4                             -- more than this, and it starts with SHOWN of them
local SHOWN = 3                           -- one fewer when there's a search box
local MORE_H = 28                         -- the "Show more" button, below the list
local FADE_H = 34                         -- the list fades out over this, when there's more below
local RECENT = 4                          -- how many go under "Recently used"
local HEAD_H = 20                         -- a heading over some pouches
local SEARCH_H = 32                       -- the search box and the gap below it
local PAD = 6                             -- room around the list
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local PICK_FOOT = 32                      -- the total and Done, below everything

-- The pouches' pictures, made by tools/make_pouches.py, which has these numbers
-- too. BODY_W wide, and each part's top and height in the picture.
local SHUT_H, FLAP_H, EDGE_H, BASE_H = 52, 46, 58, 16
local BODY_TOP = 32                       -- an open pouch's body starts here, behind its flap
local INSIDE, INSIDE_X = 52, 12           -- where its contents start
local TAG_X, TAG_W = 40, 112              -- the words on the name tag
local PART = { shut = { 2, 88 }, flap = { 96, 78 }, side = { 178, 48 }, base = { 226, 27 }, line = { 2, 98 }, glow = { 102, 98 } }
local STRAP_W, STRAP_H = 32 / 506 * BODY_W, 64 / 506 * BODY_W -- the strap on an open pouch, PouchStrap.tga
local STRAP_X, STRAP_Y = 252, 34          -- its middle
local GLOW = 0.7                          -- how strong the light along the open flap is

local frame
local rows = {}
local heads = {}
local reveal           -- the alt whose pouch was just opened, to scroll to
local more = false     -- you've pressed "Show more"
local ready = {}       -- who had something waiting when it opened, or you reached a mailbox
local shut = {}        -- pouches you closed at this mailbox, where they'd be open
local recent = {}      -- who was mailed when, as the window opened, so the order holds still
local filter = ""      -- what's typed in the search box
local coining          -- the alt whose gold amount is open: { id, want (copper) }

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
    -- its strap, hanging over the edge; a closed pouch's is in its picture
    r.hang = CreateFrame("Frame", nil, r)
    r.hang:SetFrameLevel(r.glow:GetFrameLevel() + 1)
    r.hang:SetSize(STRAP_W, STRAP_H)
    r.hang:SetPoint("CENTER", r, "TOPLEFT", STRAP_X, -STRAP_Y)
    r.hang.strap = r.hang:CreateTexture(nil, "ARTWORK")
    r.hang.strap:SetAllPoints()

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
        if self.peek then return ns.ShowMoreAlts() end
        if not self.alt then return end
        GameTooltip:Hide()
        local key = self.alt
        if self.on then -- a second click closes it
            if ns.MailBusy() then return end -- not while their letter's on its way
            shut[key] = ns.MailOpen() or nil
            return ns.PickForNobody()
        end
        reveal, shut[key] = key, nil
        ns.PickFor(key)
    end)
    r:SetScript("OnEnter", function(self)
        if not self.alt or self.peek then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.name, 1, 1, 1)
        GameTooltip:AddLine(self.on and L["Click items in your bags to add them, or here to close it."] or L["Click to pick items for them."], nil, nil, nil, true)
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
    -- gold for them: the purse opens an amount, the tick puts it in the pouch
    local function Tip(b, title, extra)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(type(title) == "function" and title() or title, 1, 1, 1)
            if extra then GameTooltip:AddLine(extra, nil, nil, nil, true) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
    end
    r.purse = CreateFrame("Button", nil, r)
    ns.PurseIcon(r.purse, ns.LETTER_W)
    Tip(r.purse, L["Send gold"], L["Goes with their items when you press Send now."])
    r.purse:SetScript("OnClick", function()
        GameTooltip:Hide()
        coining = { id = r.alt, want = ns.GoldGift(r.alt) }
        ns.RefreshPost()
    end)
    r.coins = CreateFrame("Frame", nil, r)
    r.coins:SetSize(BODY_W - 2 * INSIDE_X, 22)
    r.coins.pick = ns.MoneyPick(r.coins, function(n)
        if coining then coining.want = n; ns.RefreshPost() end
    end, function() ns.RefreshPost() end, function() r.coins.yes:Click() end) -- Enter is the tick
    r.coins.pick:SetPoint("LEFT")
    ns.Themed(function(th) r.coins.pick:Paint(th) end)
    r.coins.no = CreateFrame("Button", nil, r.coins)
    ns.GoldIcon(r.coins.no, "Close")
    r.coins.no:SetPoint("RIGHT")
    Tip(r.coins.no, function() return ns.GoldGift(r.alt) and L["Send no gold"] or L["Cancel"] end)
    r.coins.no:SetScript("OnClick", function()
        GameTooltip:Hide()
        ns.CancelSendGold(r.alt)
        coining = nil
        ns.RefreshPost()
    end)
    r.coins.yes = CreateFrame("Button", nil, r.coins)
    ns.GoldIcon(r.coins.yes, "Done")
    r.coins.yes:SetPoint("RIGHT", r.coins.no, "LEFT", -3, 0)
    ns.Themed(function(th) -- dCore has a tick for every painted theme, but not for Blizzard's
        if th.art then return end
        r.coins.yes.face.icon:SetTexture("Interface\\AddOns\\dbag\\Media\\Tick")
        r.coins.yes.face.icon:SetTexCoord(0, 1, 0, 1)
    end)
    Tip(r.coins.yes, L["Send this much"])
    r.coins.yes:SetScript("OnClick", function()
        GameTooltip:Hide()
        if coining and coining.want then ns.SendGold(r.alt, coining.want) end
        coining = nil
        ns.RefreshPost()
    end)
    rows[i] = r
    return r
end

local TICK = "|TInterface\\Buttons\\UI-CheckBox-Check:16:16|t"
local COIN = "|TInterface\\MoneyFrame\\UI-GoldIcon:14:14|t"
local GOOD, BAD, WARN = "|cff7fe07f", "|cffff7060", "|cffffb347"

-- What the line under a name says, and what its button can do
local function Status(g)
    local state, text = ns.MailResult(g.id)
    if state == "busy" then return text end
    if state == "manual" then return WARN .. text .. "|r", true end
    if state == "failed" then return BAD .. text .. "|r", true end
    if g.none then return WARN .. L["No alt picked. Use the envelope button at the top of your bags."] .. "|r" end
    if not g.known then return WARN .. L["Log in on them once, so dBag learns their surname."] .. "|r" end
    local n, letters = #g.items, math.max(Logic.Letters(#g.items, ATTACHMENTS_MAX_SEND), 1)
    local line = (letters == 1 and L["1 letter"] or L["%d letters"]:format(letters))
    if n > 0 then line = (n == 1 and L["1 stack"] or L["%d stacks"]:format(n)) .. " · " .. line end
    if g.gold then -- what they asked for, as far as this character has it
        local gold = Logic.GoldToSend(g.gold, GetMoney(), Logic.GOLD_POSTAGE) or 0
        line = GetMoneyString(gold, true) .. " · " .. line
    end
    return line, true
end

-- Every pouch, in order, with a heading on the first of each kind: with a lot of
-- alts, the ones with something waiting; anything waiting that isn't for an alt;
-- the alts you last sent to; then the rest. Also returns how many to start with.
local function Pouches(all)
    local waiting, sent, mine, out = {}, {}, {}, {}
    local groups, searching = ns.MailQueue(), filter:find("%S")
    for _, g in ipairs(groups) do waiting[g.id] = g end
    -- alts already posted to this visit stay, marked as sent
    for id, r in pairs(ns.MailResults()) do if r.state == "sent" and not waiting[id] then sent[id] = r.text end end
    for _, a in ipairs(all) do mine[a.key] = true end
    local function Add(alts, head)
        for i, a in ipairs(alts) do
            local g = waiting[a.key]
            out[#out + 1] = { id = a.key, name = a.name, class = a.class, known = a.known, items = g and g.items or {},
                gold = g and g.gold, sent = sent[a.key], alt = true, head = i == 1 and head or nil }
        end
    end
    if searching then Add(Logic.FindAlts(all, filter)) return out, #out end
    local first, others = {}, {}
    for _, a in ipairs(all) do
        local t = #all > FEW and ready[a.key] and first or others
        t[#t + 1] = a
    end
    for _, g in ipairs(groups) do if not mine[g.id] then out[#out + 1] = g end end
    for id, text in pairs(sent) do -- somebody whose name was typed in Settings
        if not mine[id] then out[#out + 1] = { id = id, name = id:gsub("^name:", ""), known = true, sent = text, items = {} } end
    end
    local start = #all > FEW and math.max(#out + #first, #all > MANY and SHOWN - 1 or SHOWN) or #all + #out
    local latest, rest = Logic.RecentAlts(others, recent, RECENT)
    Add(first, L["Ready to send"])
    Add(latest, L["Recently used"])
    Add(rest, #out > 0 and L["Everyone else"] or nil)
    return out, start
end

local function Art(th)
    local set = th.art and ns.ART_SETS and ns.ART_SETS[th.art]
    return MEDIA .. (set and set.folder .. "\\" or "") .. "Pouch"
end

-- Draws one pouch; returns how tall it is
local function FillPouch(r, g, th, mailbox, current)
    local cr, cg, cb = ns.ClassRGB(g.class)
    local busy, on = ns.MailBusy(), current ~= nil and g.id == current
    local some = #g.items > 0 or g.gold ~= nil -- gold they asked for counts (Requests.lua)
    local open = on or g.none or (not shut[g.id] and (g.sent ~= nil or (mailbox and some)))
    local send = open and mailbox and some and not g.none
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
    r.hang.strap:SetTexture(art .. "Strap")
    r.hang:SetShown(open)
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
    local ink = some and th.text or th.muted
    r.count:SetText(g.sent and TICK or #g.items == 0 and g.gold and COIN or #g.items)
    r.count:SetTextColor(ink[1], ink[2], ink[3])
    r.count:SetShown(not (g.sent and open)) -- an open one says so inside

    -- what's inside
    local line, can
    if not open then line = nil
    elseif g.sent then line = TICK .. GOOD .. L["Sent:"] .. "|r " .. g.sent
    elseif not some then line = L["Now click items in your bags"]
    elseif mailbox or g.none then line, can = Status(g) end
    r.info:SetShown(line ~= nil)
    local h = open and INSIDE or SHUT_H
    -- gold for them: a purse at the end of that line, which opens the amount further down
    local most = (GetMoney() or 0) - Logic.GOLD_POSTAGE
    local choosing = open and coining ~= nil and coining.id == g.id and g.alt and most > 0
    local purse = line ~= nil and g.alt and g.known and not choosing and not busy and not g.sent and most > 0 and true or false
    r.purse:SetShown(purse)
    r.purse:SetPoint("TOPRIGHT", -INSIDE_X, -INSIDE + 5)
    r.info:SetWidth(BODY_W - 2 * INSIDE_X - (purse and ns.LETTER_W + 6 or 0))
    if line then
        local c = ns.MailResult(g.id) == "busy" and th.accent or th.muted
        r.info:SetText(line)
        r.info:SetTextColor(c[1], c[2], c[3])
        h = h + math.max(purse and 18 or 12, math.ceil(r.info:GetStringHeight() or 0)) + 5 -- a long message takes two lines
    end
    r.send:SetShown(send)
    if send then
        r.send.id = g.id
        r.send:SetPoint("TOPRIGHT", -INSIDE_X, -h - (ICON - 22) / 2)
        r.send:SetText(L["Send now"])
        r.send:SetEnabled(can and not busy and true or false)
        r.send.tip = busy and L["One moment: a letter is on its way."]
            or not g.known and L["Log in on them once, so dBag learns their surname."]
            or #g.items == 0 and L["Posts the gold they asked for. Postage applies."]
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
    -- the amount of gold, on a line of its own
    if shown > 0 then h = h + math.ceil(shown / perRow) * (ICON + ICON_GAP) - ICON_GAP
    elseif send then h = h + ICON end -- gold alone: room for Send now
    r.coins:SetShown(choosing and true or false)
    if choosing then
        if coining.want and coining.want > most then coining.want = most end
        coining.want = coining.want or math.min(10000, most) -- 1 gold to start from
        r.coins.pick:Set(coining.want, most, coining.want >= most)
        h = h + ((shown > 0 or send) and 6 or 0)
        r.coins:SetPoint("TOPLEFT", INSIDE_X, -h)
        h = h + 22
    end
    return open and h + ((shown > 0 or send or choosing) and 13 or 8) or h
end

----------------------------------------------------------------------
-- The window
----------------------------------------------------------------------
local function Head(i)
    local t = heads[i] or ns.Text(frame.body, "GameFontHighlightSmall")
    heads[i] = t
    return t
end

-- What the list fades into: the window's own background, so it has no edge.
-- up: how far the fade starts above the window's bottom
local function PaintFade(th, up)
    local dark, fill, p = frame.fade.dark, frame.backFill, th.panel
    if frame.back.picture then
        local w, h = W - fill[1] - fill[2], H - fill[3] - fill[4]
        local l, r, t, b = dCore.Cover(w, h)
        local x, y = SIDE - PAD - fill[1], up - fill[4]
        local fw, fh = BODY_W + 2 * PAD, FADE_H + PAD
        dark:SetTexture(frame.back.picture)
        dark:SetTexCoord(l + (r - l) * x / w, l + (r - l) * (x + fw) / w, b - (b - t) * (y + fh) / h, b - (b - t) * y / h)
        p = { 1, 1, 1 }
    else
        dark:SetTexture(WHITE)
        dark:SetTexCoord(0, 1, 0, 1)
    end
    dark:SetGradient("VERTICAL", CreateColor(p[1], p[2], p[3], 1), CreateColor(p[1], p[2], p[3], 0))
end

local function Fill()
    local picking, mailbox = ns.Picking(), ns.MailOpen() and true or false
    local alt = picking and ns.PickingFor() or nil
    if frame.atMail ~= mailbox then -- just opened, or you've reached or left a mailbox
        frame.atMail = mailbox
        wipe(shut)
        wipe(ready)
        for _, g in ipairs(ns.MailQueue()) do ready[g.id] = true end
        if alt then ready[alt.key] = true end
        filter = ""
        frame.search:SetText("")
        frame.search:ClearFocus()
        frame.scroll.bar:SetValue(0)
    end

    local th, all = ns.Theme(), ns.MailAltList()
    local stacks, alts = Logic.MailWaiting(ns.MailQueue())
    local searching = #all > MANY
    frame.searchBox:SetShown(searching)
    frame.searchBox:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 0.55)

    local list, start = Pouches(all)
    local hidden = more and 0 or math.max(#list - start, 0)
    -- the next one peeps out from under the fade
    for i = #list, start + 2, -1 do if hidden > 0 then list[i] = nil end end
    local y, headed, from, to, tall = 0, 0, nil, nil, 0 -- tall: without the one peeping out
    for i, g in ipairs(list) do
        local top = y
        if g.head then
            headed = headed + 1
            local t = Head(headed)
            t:SetPoint("TOPLEFT", 1, -y - 2)
            t:SetText(g.head)
            t:SetTextColor(th.accent[1], th.accent[2], th.accent[3])
            t:Show()
            y = y + HEAD_H
        end
        local r = Row(i)
        local h = FillPouch(r, g, th, mailbox, alt and alt.key)
        r:SetHeight(h)
        r:SetPoint("TOPLEFT", 0, -y)
        r.peek = hidden > 0 and i > start
        r:Show()
        y = y + h
        if not r.peek then tall = y end
        if g.id == reveal then from, to = top, y end
        y = y + GAP
    end
    reveal = nil
    for i = #list + 1, #rows do rows[i]:Hide() end
    for i = headed + 1, #heads do heads[i]:Hide() end
    y = math.max(y - GAP, 0)
    local theirs, mine = ns.OtherFaction()
    local empty = #all == 0 and #list == 0 and theirs
            and L["Your other characters are %s, and mail can't go between Horde and Alliance. Log in once on another %s character to send to them."]:format(theirs, mine)
        or #all == 0 and #list == 0 and L["No alts yet. Log in once on each character with dBag switched on and they'll be listed here."]
        or #list == 0 and searching and L["No alts match."]

    frame.done:SetShown(picking)
    local waiting = stacks == 0 and "" or L["%s for %s"]:format(stacks == 1 and L["1 stack"] or L["%d stacks"]:format(stacks),
        alts == 1 and L["1 alt"] or L["%d alts"]:format(alts))
    if stacks > 0 and not mailbox then waiting = waiting .. "\n" .. L["Visit a mailbox to send"] end
    frame.total:SetText(waiting)
    frame.total:SetTextColor(th.muted[1], th.muted[2], th.muted[3])

    local top = TOP + (searching and SEARCH_H or 0)
    frame.empty:SetShown(empty and true or false)
    if empty then
        frame.empty:SetText(empty)
        frame.empty:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
        frame.empty:SetPoint("TOPLEFT", SIDE, -top - 4)
    end
    local room = H - top - FOOT - PICK_FOOT - (hidden > 0 and MORE_H or 0)
    frame.more:SetShown(hidden > 0)
    frame.more.text:SetText(L["Show %d more"]:format(hidden))
    frame.more.Light(frame.more:IsMouseOver())
    PaintFade(th, FOOT + PICK_FOOT + (hidden > 0 and MORE_H or 0) - PAD)
    frame.scroll:SetPoint("TOPLEFT", SIDE - PAD, -top + PAD)
    frame.scroll:SetHeight(room + 2 * PAD)
    frame.holder:SetHeight(y + 2 * PAD)
    frame.below = y - room
    frame.scroll.still = hidden > 0 and tall <= room -- nothing to scroll to until you press "Show more"
    frame.scroll:GetScript("OnScrollRangeChanged")(frame.scroll, nil, math.max(y - room, 0)) -- the game only says so a moment later
    if from then -- the pouch you just opened scrolls into view
        local bar = frame.scroll.bar
        bar:SetValue(math.min(math.max(bar:GetValue(), to - room), from))
    end
    frame.ShowFade()
end

function ns.ShowMoreAlts()
    GameTooltip:Hide()
    more = true
    ns.RefreshPost()
end

-- Beside the mail window at a mailbox, otherwise beside your bags; or where you
-- last dragged it to (one place for each)
local function PointKey() return ns.MailOpen() and "postPoint" or "pickPoint" end
-- Puts a window (w wide) to the right of your bags, or the left when there's no room
function ns.WindowGap()
    local art = ns.bagWindow.art
    return art and not art.set.mini and 76 or 24 -- the full frames stick out further
end
function ns.PlaceBeside(f, w)
    local bags = ns.bagWindow
    local gap = ns.WindowGap()
    local scale = bags:GetEffectiveScale() / f:GetEffectiveScale()
    local right = (bags:GetRight() or 0) * scale
    if right + gap + w + 12 <= UIParent:GetWidth() then f:SetPoint("TOPLEFT", bags, "TOPRIGHT", gap, 0)
    else f:SetPoint("TOPRIGHT", bags, "TOPLEFT", -gap, 0) end
end
local function Place()
    frame:ClearAllPoints()
    local p = dbagDB[PointKey()]
    if p then
        frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    elseif not ns.MailOpen() and ns.bagWindow then ns.PlaceBeside(frame, W)
    elseif MailFrame then frame:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 44, 0)
    else frame:SetPoint("CENTER") end
end

-- "Show 5 more", and the dark that the list fades into when there's more below
local function BuildMore(f)
    local b = CreateFrame("Button", nil, f)
    b:SetSize(BODY_W, MORE_H - 4)
    b:SetPoint("BOTTOMLEFT", SIDE, FOOT + PICK_FOOT)
    b.text = ns.Text(b, "GameFontHighlight")
    b.text:SetPoint("CENTER")
    function b.Light(over) -- just words, which brighten under the mouse
        local c = over and ns.Theme().text or ns.Theme().accent
        b.text:SetTextColor(c[1], c[2], c[3])
    end
    b:SetScript("OnClick", ns.ShowMoreAlts)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L["Show the rest of your alts."], 1, 1, 1)
        GameTooltip:Show()
        self.Light(true)
    end)
    b:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        self.Light(false)
    end)
    f.more = b
    f.fade = CreateFrame("Frame", nil, f)
    f.fade:SetFrameLevel(f.scroll:GetFrameLevel() + 20) -- over the pouches; clicks go through it
    f.fade:SetPoint("BOTTOMLEFT", f.scroll)
    f.fade:SetSize(BODY_W + 2 * PAD, FADE_H + PAD)
    f.fade.dark = f.fade:CreateTexture(nil, "OVERLAY")
    f.fade.dark:SetAllPoints()
    function f.ShowFade()
        f.fade:SetShown(f.more:IsShown() or (f.below or 0) - (f.scroll.bar:GetValue() or 0) > 1)
    end
    f.scroll.OnScrolled = f.ShowFade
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
    f:SetSize(W, H)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not dbagDB.locked then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        dbagDB[PointKey()] = { p, rp, x, y }
    end)
    f:Hide() -- before OnHide's set, or making the window would count as closing it
    -- closing it while you pick is the same as Done (not when Alt+Z hides everything)
    f:SetScript("OnHide", function(self)
        if self:IsShown() then return end
        self.atMail, more = nil, false -- starts afresh next time, at the top with the search box empty
        if ns.Picking() then ns.DonePicking(true) end
        ns.PlaceElsewhere() -- the search results can have their place back
    end)
    table.insert(UISpecialFrames, "dbagPostFrame") -- Escape closes it
    f.scroll = ns.SlimScroll(f)
    f.scroll:SetPoint("TOPLEFT", SIDE - PAD, -TOP + PAD)
    f.scroll:SetSize(BODY_W + 2 * PAD, H - TOP - FOOT - PICK_FOOT + 2 * PAD)
    f.scroll.bar:SetPoint("TOPLEFT", f.scroll, "TOPRIGHT", 5 - PAD, -PAD)
    f.scroll.bar:SetPoint("BOTTOMLEFT", f.scroll, "BOTTOMRIGHT", 5 - PAD, PAD)
    f.holder = CreateFrame("Frame", nil, f.scroll)
    f.holder:SetSize(BODY_W + 2 * PAD, 1)
    f.scroll:SetScrollChild(f.holder)
    f.body = CreateFrame("Frame", nil, f.holder)
    f.body:SetPoint("TOPLEFT", PAD, -PAD)
    f.body:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    BuildSearch(f)
    BuildMore(f)
    f.heads = heads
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
    ns.DressWindow(f, { title = L["Send to alts"], back = "BackMail", paint = function(th)
        f.scroll.bar:Paint(th)
        Fill()
    end })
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
    ns.PlaceElsewhere() -- the search results make room
    frame:Raise()
    ns.RefreshPost() -- it may have been open already
end
function ns.PostShown() return frame ~= nil and frame:IsShown() end
function ns.PostWindow() return frame end
function ns.HidePost() if frame then frame:Hide() end end
function ns.RefreshPost()
    if frame and frame:IsShown() then ns.SafeCall("post window", Fill) end
end
