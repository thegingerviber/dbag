-- dBag: the "Post for your alts" window. Opens beside the mail window when
-- something's waiting, with each alt's items and a Send now button. The
-- sending itself is in Mail.lua.

local _, ns = ...
local L = ns.L
local WHITE = "Interface\\Buttons\\WHITE8x8"

local W, SIDE, TOP, FOOT = 440, 24, 64, 28
local MIN_H, MAX_H = 220, 448             -- as tall as it needs to be, between these; then it scrolls
local BODY_W = W - 2 * SIDE - 14          -- less the scroll bar
local ICON, ICON_GAP, ROW_PAD = 32, 5, 10
local PER_ROW = math.floor((BODY_W - 2 * ROW_PAD + ICON_GAP) / (ICON + ICON_GAP))

local frame
local rows = {}

local function ItemButton(row, i)
    local b = row.items[i]
    if b then return b end
    b = CreateFrame("Button", nil, row)
    b:SetSize(ICON, ICON)
    b:SetPoint("TOPLEFT", ROW_PAD + ((i - 1) % PER_ROW) * (ICON + ICON_GAP),
        -48 - math.floor((i - 1) / PER_ROW) * (ICON + ICON_GAP))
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
    r = CreateFrame("Frame", nil, frame.body, "BackdropTemplate")
    r:SetWidth(BODY_W)
    r:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    r:SetBackdropColor(0, 0, 0, 0.3)
    r.stripe = r:CreateTexture(nil, "ARTWORK") -- in their class colour
    r.stripe:SetWidth(3)
    r.stripe:SetPoint("TOPLEFT")
    r.stripe:SetPoint("BOTTOMLEFT")
    r.items = {}
    r.badge = ns.ClassBadge(r, 18)
    r.badge:SetPoint("TOPLEFT", ROW_PAD, -9)
    r.name = ns.Text(r, "GameFontNormal")
    r.name:SetPoint("TOPLEFT", ROW_PAD + 27, -10)
    r.name:SetPoint("RIGHT", -112, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.info = ns.Text(r, "GameFontHighlightSmall")
    r.info:SetPoint("TOPLEFT", ROW_PAD, -31)
    r.info:SetPoint("RIGHT", -ROW_PAD, 0)
    r.info:SetJustifyH("LEFT")
    r.info:SetWordWrap(false)
    r.send = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    r.send:SetSize(100, 22)
    r.send:SetPoint("TOPRIGHT", -8, -7)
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
    if g.none then return WARN .. L["No alt picked. Use the letter button in your bags."] .. "|r" end
    if not g.known then return WARN .. L["Log in on them once, so dBag learns their surname."] .. "|r" end
    local n, letters = #g.items, ns.Logic.Letters(#g.items, ATTACHMENTS_MAX_SEND)
    local line = (n == 1 and L["1 stack"] or L["%d stacks"]:format(n)) .. " · "
        .. (letters == 1 and L["1 letter"] or L["%d letters"]:format(letters))
    return line, true
end

local function Fill()
    local groups, seen = ns.MailQueue(), {}
    for _, g in ipairs(groups) do seen[g.id] = true end
    -- alts already posted to this visit stay on the list, marked as sent
    local done = {}
    for id, r in pairs(ns.MailResults()) do
        if r.state == "sent" and not seen[id] then
            done[#done + 1] = { id = id, sent = r.text, items = {} }
        end
    end
    table.sort(done, function(a, b) return a.id < b.id end)
    for _, g in ipairs(done) do
        local rec = ns.CharacterRecord(g.id)
        g.class = rec and rec.class
        g.name = rec and ns.Logic.FullName(rec, g.id) or g.id:gsub("^name:", "")
        groups[#groups + 1] = g
    end

    local th, y, busy = ns.Theme(), 0, ns.MailBusy()
    for i, g in ipairs(groups) do
        local r = Row(i)
        r:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 0.35)
        r.badge:SetClass(g.class)
        r.name:SetText(g.none and L["Not picked yet"] or g.name)
        r.name:SetTextColor(ns.ClassRGB(g.class))
        r.stripe:SetColorTexture(ns.ClassRGB(g.class))
        local state = ns.MailResult(g.id)
        local ink = state == "busy" and th.accent or th.muted
        r.info:SetTextColor(ink[1], ink[2], ink[3])
        r.send.id = g.id
        if g.sent then
            r.info:SetText(TICK .. GOOD .. L["Sent:"] .. "|r " .. g.sent)
            r.send:Hide()
        else
            local line, can = Status(g)
            r.info:SetText(line)
            r.send:SetText(L["Send now"])
            r.send:SetShown(not g.none)
            r.send:SetEnabled(can and not busy and true or false)
            r.send.tip = busy and L["One moment: a letter is on its way."]
                or not g.known and L["Log in on them once, so dBag learns their surname."]
                or L["Posts these items to them. A letter holds 12 stacks, so more than that goes as several letters. Postage applies."]
        end
        for k, it in ipairs(g.items) do
            local b = ItemButton(r, k)
            b.it = it
            b.icon:SetTexture(it.icon)
            b.count:SetText(it.count > 1 and it.count or "")
            b:Show()
        end
        for k = #g.items + 1, #r.items do r.items[k]:Hide() end
        local lines = math.ceil(#g.items / PER_ROW)
        local h = 50 + (lines > 0 and lines * (ICON + ICON_GAP) - ICON_GAP + ROW_PAD - 2 or 0)
        r:SetHeight(h)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -y)
        r:Show()
        y = y + h + 8
    end
    for i = #groups + 1, #rows do rows[i]:Hide() end
    frame.empty:SetShown(#groups == 0)
    frame.empty:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
    frame.body:SetHeight(math.max(y, 1))
    local h = math.min(math.max(TOP + y - 8 + FOOT, MIN_H), MAX_H)
    frame:SetHeight(h)
    frame.scroll:SetHeight(h - TOP - FOOT)
end

-- Holds the window by its top left corner, so it grows and shrinks downwards
local function HoldTop()
    local left, top = frame:GetLeft(), frame:GetTop()
    if not left or not top then return end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end

local function Place()
    frame:SetHeight(MAX_H) -- a spot saved from another corner was saved at this height
    frame:ClearAllPoints()
    local p = dbagDB.postPoint
    if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    elseif MailFrame then frame:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 44, 0)
    else frame:SetPoint("CENTER") end
    if not (p == nil and MailFrame) then HoldTop() end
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
        dbagDB.postPoint = { p, rp, x, y }
    end)
    f:Hide()
    table.insert(UISpecialFrames, "dbagPostFrame") -- Escape closes it
    f.scroll = ns.SlimScroll(f)
    f.scroll:SetPoint("TOPLEFT", SIDE, -TOP)
    f.scroll:SetSize(BODY_W, MAX_H - TOP - FOOT)
    f.scroll.bar:SetPoint("TOPLEFT", f.scroll, "TOPRIGHT", 5, 0)
    f.scroll.bar:SetPoint("BOTTOMLEFT", f.scroll, "BOTTOMRIGHT", 5, 0)
    f.body = CreateFrame("Frame", nil, f.scroll)
    f.body:SetSize(BODY_W, 1)
    f.scroll:SetScrollChild(f.body)
    f.empty = ns.Text(f, "GameFontHighlight")
    f.empty:SetPoint("TOPLEFT", SIDE, -TOP - 12)
    f.empty:SetWidth(BODY_W)
    f.empty:SetText(L["Nothing's waiting. Use the letter button in your bags to pick items for your alts."])
    ns.DressWindow(f, { title = L["Post for your alts"], paint = function(th)
        f.scroll.bar:Paint(th)
        Fill()
    end })
    return f
end

function ns.ShowPost()
    frame = frame or Build()
    Place()
    frame:Show()
    frame:Raise()
    ns.RefreshPost() -- it may have been open already
end
function ns.HidePost() if frame then frame:Hide() end end
function ns.RefreshPost()
    if frame and frame:IsShown() then ns.SafeCall("post window", Fill) end
end
