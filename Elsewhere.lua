-- dBag "Who's got it?": when you search your bags, a window beside them lists
-- what your bank and your other characters have that matches, from the last time
-- each had their bags or bank open. It opens with every search, and stays open
-- (saying so when nothing matches) until the search is cleared, so it never comes
-- and goes while you type. Click a name to see their bags or bank, or the
-- envelope to have them post it to you (Requests.lua).
--
-- Gold is asked for here too: click your gold at the bottom of the bags, or
-- search for "gold", and it heads the list with what each character has.

local _, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
local L, Logic = ns.L, ns.Logic
local C_Item, C_Timer = C_Item, C_Timer
local WHITE = "Interface\\Buttons\\WHITE8x8"

local W, H, SIDE, TOP, FOOT = 360, 400, 24, 64, 36 -- the same as Send to alts: clear of every theme's artwork
local BODY_W = W - 2 * SIDE - 14 -- less the scroll bar
local FOOT_H = 30                -- the totals, below everything
local ITEM_H, WHO_H, GAP = 26, 24, 8
local ICON, INDENT = 22, 30
local BTN = 22                   -- the amount's buttons, the same size as the bag window's own
local LEAST = 2                  -- letters before it looks
local MOST = 40                  -- items listed
local WAIT, AGAIN, TRIES = 0.2, 0.5, 10 -- after you stop typing; for details the game hasn't sent yet

local frame
local items, holders = {}, {}    -- the rows
local found = {}
local waiting = false            -- the game hasn't sent all the names yet
local dismissed                  -- the search you closed it on: it stays closed until you search for something else
local hiding = false             -- it's dBag closing it, not you
local asking                     -- the envelope you've clicked: its row has the tick, the X and the amount
local gold                       -- the gold on your other characters, when that's shown (Logic.GoldElsewhere)
local goldOnly                   -- you clicked your gold: the search it was clicked on, "" for none
local onlyItem                     -- you clicked an item in another character's bags: { item, search }, just that item
local COIN = "Interface\\Icons\\INV_Misc_Coin_01"
local token = 0

local function Hide()
    if not (frame and frame:IsShown()) then return end
    hiding = true
    frame:Hide()
    hiding = false
end

----------------------------------------------------------------------
-- The rows
----------------------------------------------------------------------
local function ItemRow(i)
    local r = items[i]
    if r then return r end
    r = CreateFrame("Frame", nil, frame.body)
    r:SetSize(BODY_W, ITEM_H)
    r:EnableMouse(true)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(ICON, ICON)
    r.icon:SetPoint("LEFT")
    r.total = ns.Text(r, "GameFontNormal")
    r.total:SetPoint("RIGHT", -2, 0)
    r.name = ns.Text(r, "GameFontHighlight")
    r.name:SetPoint("LEFT", INDENT, 0)
    r.name:SetPoint("RIGHT", r.total, "LEFT", -8, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not self.link then return end -- gold
        GameTooltip:SetHyperlink(self.link)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    items[i] = r
    return r
end

local WHY = {
    faction = L["Mail can't go between Horde and Alliance."],
    bound = L["Soulbound, so it can't be posted."],
    locked = L["Locked on that character, so it can't be posted."],
    poor = L["Not enough to cover the postage."],
}

local function WhoTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.who, 1, 1, 1)
    GameTooltip:AddLine(self.src == "bank" and L["Click to see this bank."] or L["Click to see these bags."], nil, nil, nil, true)
    if WHY[self.why] then GameTooltip:AddLine(WHY[self.why], 1, 0.7, 0.28, true) end
    GameTooltip:Show()
end

-- One envelope: click it, choose how many, then the tick asks for them and the X
-- backs out. Nothing's asked for before the tick. Afterwards the row says so, and
-- its X takes the request back.
local function AskTip(self)
    local r = self.row
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self == r.yes and L["Ask for this"] or r.item.gold and L["Ask for gold"] or L["Post to me"], 1, 1, 1)
    GameTooltip:AddLine(L["Has it ready to send when you next log on to %s."]:format(r.first), nil, nil, nil, true)
    if r.other then
        GameTooltip:AddLine(L["%s has asked for this. You'd get it instead."]:format(r.other), 1, 0.7, 0.28, true)
    end
    GameTooltip:Show()
end
local function CancelTip(self)
    local r = self.row
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["Cancel"], 1, 1, 1)
    if r.mine then
        GameTooltip:AddLine(L["Ready to send when you log on to %s. Click to cancel."]:format(r.first), nil, nil, nil, true)
    end
    GameTooltip:Show()
end

local function OpenClick(self)
    local r = self.row
    GameTooltip:Hide()
    asking = { key = r.key, item = r.item.key } -- want: how many, or nil for all of them
    ns.RefreshElsewhere()
    frame.ShowNote()
end
local function AskClick(self)
    local r = self.row
    GameTooltip:Hide()
    if not asking then return end
    if r.item.gold then ns.AskGold(r.rec, asking.want or r.most)
    else ns.AskFor(r.rec, r.item, asking.want) end
    asking = nil
    ns.RefreshElsewhere()
end
local function CancelClick(self)
    local r = self.row
    GameTooltip:Hide()
    if not r.mine then asking = nil
    elseif r.item.gold then ns.CancelGold(r.rec)
    else ns.CancelRequest(r.rec, r.item.key) end
    ns.RefreshElsewhere()
end

local function RowButton(r, symbol, width, tip, click)
    local b = CreateFrame("Button", nil, r)
    b.row = r
    ns.GoldIcon(b, symbol, width)
    b:SetScript("OnClick", click)
    b:SetScript("OnEnter", tip)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

local function HolderRow(i)
    local r = holders[i]
    if r then return r end
    r = CreateFrame("Button", nil, frame.body)
    r:SetSize(BODY_W - INDENT + 4, WHO_H)
    ns.FlatHighlight(r)
    r.post = RowButton(r, "Letter", ns.LETTER_W, AskTip, OpenClick) -- the same button as the one on the bags
    r.post:SetPoint("RIGHT", -2, 0)
    r.no = RowButton(r, "Close", nil, CancelTip, CancelClick)
    r.no:SetPoint("RIGHT", -2, 0)
    r.purse = CreateFrame("Button", nil, r) -- for gold, in the envelope's place
    r.purse.row = r
    ns.PurseIcon(r.purse, ns.LETTER_W)
    r.purse:SetScript("OnClick", OpenClick)
    r.purse:SetScript("OnEnter", AskTip)
    r.purse:SetScript("OnLeave", GameTooltip_Hide)
    r.purse:SetPoint("RIGHT", -2, 0)
    r.yes = RowButton(r, "Done", nil, AskTip, AskClick)
    r.yes:SetPoint("RIGHT", r.no, "LEFT", -3, 0)
    ns.Themed(function(th) -- dCore has a tick for every painted theme, but not for Blizzard's
        if th.art then return end
        r.yes.face.icon:SetTexture("Interface\\AddOns\\dbag\\Media\\Tick")
        r.yes.face.icon:SetTexCoord(0, 1, 0, 1)
    end)
    r.count = ns.Text(r, "GameFontHighlightSmall")
    r.name = ns.Text(r, "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", 4, 0)
    r.name:SetPoint("RIGHT", r.count, "LEFT", -8, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r:SetScript("OnClick", function(self)
        GameTooltip:Hide()
        ns.ShowView(self.key, self.src) -- the search stays, so what you want is lit up
    end)
    r:SetScript("OnEnter", WhoTip)
    r:SetScript("OnLeave", GameTooltip_Hide)
    holders[i] = r
    return r
end

local function Counts(h)
    if h.gold then return GetMoneyString(h.gold, true) end
    local parts = {}
    if h.bags > 0 then parts[1] = L["Bags %d"]:format(h.bags) end
    if h.bank > 0 then parts[#parts + 1] = L["Bank %d"]:format(h.bank) end
    return table.concat(parts, ", ")
end

local function FillHolder(r, g, h, th, canPost)
    r.item, r.key, r.rec = g, h.key, h.rec
    r.src = (h.bags > 0 or g.gold) and "bags" or "bank"
    r.who = h.me and (r.src == "bank" and L["Your bank"] or L["Your bags"]) or Logic.FullName(h.rec, h.key)
    r.first = h.rec.name or r.who
    r.most = h.free -- not counting soulbound ones
    r.name:SetText(r.who)
    r.name:SetTextColor(ns.ClassRGB(h.rec.class))
    local can, why = Logic.CanAsk(h, g.id, canPost)
    local request = not h.me and ns.RequestFor(h.rec, g.key) or nil
    if g.gold then
        request = ns.GoldRequestFor(h.rec)
        if why == "bound" then why = "poor" end -- the postage would take all they have
    end
    local mine = request ~= nil and request.who == ns.MyKey()
    local choosing = can and not mine and asking ~= nil and asking.key == h.key and asking.item == g.key
    r.why = not mine and why or nil
    r.mine, r.choosing = mine, choosing
    local offer = can and not mine and not choosing
    r.post:SetShown(offer and not g.gold)
    r.purse:SetShown(offer and g.gold and true or false)
    r.yes:SetShown(choosing)
    r.no:SetShown(mine or choosing)
    r.count:SetPoint("RIGHT", mine and -(BTN + 8) or choosing and -(2 * BTN + 11) or -(ns.LETTER_W + 8), 0)
    local c = mine and dCore.Ink(th) or th.muted
    r.count:SetTextColor(c[1], c[2], c[3])
    r.count:SetText(not mine and Counts(h) or g.gold and L["Asked for %s"]:format(GetMoneyString(request.want, true))
        or request.want and L["Asked for %d"]:format(request.want) or L["Asked for all"])
    local other = request and not mine and ns.CharacterRecord(request.who)
    r.other = other and Logic.FullName(other, request.who) or nil
end

----------------------------------------------------------------------
-- The window
----------------------------------------------------------------------
-- What to say when there's nothing to list
local function Nothing()
    local text, only = ns.SearchText(), ns.FilterTitle()
    if goldOnly and text == "" then return L["None of your other characters has any gold."] end
    if #text:gsub("%s", "") < LEAST then return L["Type at least %d letters."]:format(LEAST) end
    if waiting then return L["Looking..."] end
    local own = ns.Source() == "bank" and L["your bags"] or L["your bank"]
    local line = L["Nothing in %s or on your other characters matches \"%s\"."]:format(own, (text:gsub("|", "||")))
    return only and line .. "\n\n" .. L["Only looking in %s, the category you've picked."]:format(only) or line
end

local function Total()
    if #found == 0 and gold then
        return #gold.holders == 1 and L["Gold on 1 character"] or L["Gold on %d characters"]:format(#gold.holders)
    end
    if #found == 0 then return "" end
    local n, chars, mine = Logic.ElsewhereTotals(found)
    local own = ns.Source() == "bank" and L["your bags"] or L["your bank"]
    local on = chars == 1 and L["on 1 character"] or L["on %d characters"]:format(chars)
    if chars == 0 then return L["%d in %s"]:format(n, own) end
    return mine and L["%d elsewhere, %s and in %s"]:format(n, on, own) or L["%d elsewhere, %s"]:format(n, on)
end

-- The amount, and what to do next: under the character whose envelope you clicked
local function FillNote(r, y, th)
    local note = frame.note
    note.most = r.most
    if asking.want and asking.want >= note.most then asking.want = nil end
    local n = asking.want or note.most
    local how, isGold = r.item.gold and note.gold or note.how, r.item.gold and true or false
    how:Set(n, note.most, not asking.want)
    note.how:SetShown(not isGold)
    note.gold:SetShown(isGold)
    note.label:SetText(isGold and L["How much?"] or L["How many?"])
    note.pick:SetShown(note.most > 1)
    note.text:SetPoint("TOPLEFT", 10, note.most > 1 and -(BTN + 17) or -9)
    note.text:SetText(isGold and L["Click the tick to ask %s for %s, or the X to cancel."]:format(r.first, GetMoneyString(n, true))
        or note.most == 1 and L["Click the tick to ask %s for it, or the X to cancel."]:format(r.first)
        or L["Click the tick to ask %s for %d, or the X to cancel."]:format(r.first, n))
    note.text:SetTextColor(th.text[1], th.text[2], th.text[3])
    note.label:SetTextColor(th.text[1], th.text[2], th.text[3])
    note:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 0.55)
    local h = (note.most > 1 and BTN + 17 or 9) + math.ceil(note.text:GetStringHeight() or 0) + 10
    note:SetHeight(h)
    note:SetPoint("TOPLEFT", 0, -y - 4)
    note.top, note.bottom = y, y + 4 + h
    return h + 8
end

local function Fill()
    local th, y, n = ns.Theme(), 0, 0
    local canPost = {}
    for _, a in ipairs(ns.MailAltList()) do canPost[a.key] = true end
    local list = {} -- gold first, when it's shown
    if gold then list[1] = gold end
    for i = 1, math.min(#found, MOST) do list[#list + 1] = found[i] end
    local shown, noted = #list, false
    for i = 1, shown do
        local g, r = list[i], ItemRow(i)
        r.link = g.link
        r.icon:SetTexture(g.gold and COIN or g.icon or 134400) -- a question mark
        r.name:SetText(g.gold and L["Gold"] or g.name)
        local cr, cg, cb = C_Item.GetItemQualityColor(g.quality or 1)
        r.name:SetTextColor(cr, cg, cb)
        r.total:SetText(g.gold and GetMoneyString(g.total, true) or g.total)
        r.total:SetTextColor(1, 0.82, 0)
        r:SetPoint("TOPLEFT", 0, -y)
        r:Show()
        y = y + ITEM_H
        for _, h in ipairs(g.holders) do
            n = n + 1
            local w = HolderRow(n)
            FillHolder(w, g, h, th, canPost)
            w:SetPoint("TOPLEFT", INDENT - 4, -y)
            w:Show()
            y = y + WHO_H
            if w.choosing then
                y, noted = y + FillNote(w, y, th), true
            end
        end
        y = y + GAP
    end
    for i = shown + 1, #items do items[i]:Hide() end
    for i = n + 1, #holders do holders[i]:Hide() end
    frame.many:SetShown(#found > MOST)
    if #found > MOST then
        frame.many:SetText(L["The first %d of %d. Type more to narrow it down."]:format(MOST, #found))
        frame.many:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
        frame.many:SetPoint("TOPLEFT", 0, -y)
        y = y + 30
    end
    frame.none:SetShown(shown == 0)
    if shown == 0 then
        frame.none:SetText(Nothing())
        frame.none:SetTextColor(th.text[1], th.text[2], th.text[3])
        y = 60
    end
    frame.note:SetShown(noted)
    frame.total:SetText(Total())
    frame.total:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
    local room = H - TOP - FOOT - FOOT_H
    y = math.max(y - GAP, 1)
    frame.body:SetHeight(y)
    frame.scroll:GetScript("OnScrollRangeChanged")(frame.scroll, nil, math.max(y - room, 0)) -- the game only says so a moment later
end

function ns.RefreshElsewhere()
    if frame and frame:IsShown() then ns.SafeCall("found elsewhere", Fill) end
end

-- Left, bottom, width and height, in this window's units
local function Rect(f)
    local l, b, r, t = f:GetLeft(), f:GetBottom(), f:GetRight(), f:GetTop()
    if not (l and b and r and t) then return nil end
    local s = f:GetEffectiveScale() / frame:GetEffectiveScale()
    return { l * s, b * s, (r - l) * s, (t - b) * s }
end

local function Place()
    frame:ClearAllPoints()
    ns.PlaceBeside(frame, W)
    local usual = Rect(frame)
    local p = dbagDB.foundPoint -- where you last dragged it
    if p then
        frame:ClearAllPoints()
        frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    end
    -- Send to alts opens in the same place: go beside it, clear of the bags too
    if not ns.PostShown() then return end
    local mine, post, bags = Rect(frame), Rect(ns.PostWindow()), Rect(ns.bagWindow)
    if not (mine and usual and post and bags) then return end
    local s = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
    local x, y = Logic.FreeSpot(W, H, UIParent:GetWidth() * s, UIParent:GetHeight() * s, ns.WindowGap(), { mine, usual }, { post, bags })
    if x == mine[1] and y == mine[2] then return end
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
end
-- Send to alts has opened or closed
function ns.PlaceElsewhere()
    if frame and frame:IsShown() then ns.SafeCall("found elsewhere", Place) end
end

local MoneyPick

-- How many to ask for: - [ 20 ] + All
local function SetAmount(n)
    if not asking then return end
    asking.want = Logic.AskAmount(n, frame.note.most)
    ns.RefreshElsewhere()
end

-- How much gold: [ 210 ]g [ 40 ]s [ 0 ]c  All. The boxes are dCore's amount box,
-- three times over. changed(copper) runs as you type; left() when you leave a box;
-- enter(), if given, when you press Enter in one: the same as the tick beside them
local COINS = { { "gold", 44, 6, "Gold" }, { "silver", 26, 2, "Silver" }, { "copper", 26, 2, "Copper" } }
function MoneyPick(parent, changed, left, enter)
    local row = CreateFrame("Frame", nil, parent)
    local n, most, boxes, x = 1, 1, {}, 0
    local function Typed()
        local v = Logic.Copper(row.gold:GetText(), row.silver:GetText(), row.copper:GetText())
        changed(math.max(1, math.min(v, most)))
    end
    local function Leave(self) self:ClearFocus() end
    for _, c in ipairs(COINS) do
        local box = CreateFrame("Frame", nil, row, "BackdropTemplate")
        box:SetSize(c[2], BTN)
        box:SetPoint("LEFT", x, 0)
        box:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        box:SetBackdropColor(0, 0, 0, 0.5)
        local e = CreateFrame("EditBox", nil, box)
        e:SetAutoFocus(false)
        e:SetFontObject(GameFontHighlightSmall)
        e:SetPoint("TOPLEFT", 3, -1)
        e:SetPoint("BOTTOMRIGHT", -3, 1)
        e:SetJustifyH("CENTER")
        e:SetNumeric(true)
        e:SetMaxLetters(c[3])
        ns.UseBoxFont(e)
        e:SetScript("OnEnterPressed", function(self)
            self:ClearFocus()
            if enter then enter() end
        end)
        e:SetScript("OnEscapePressed", Leave)
        local at = #boxes + 1
        e:SetScript("OnTabPressed", function() -- on to the next coin, or back with Shift
            local to = at + (IsShiftKeyDown() and -1 or 1)
            row[COINS[(to - 1) % #COINS + 1][1]]:SetFocus()
        end)
        e:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        e:SetScript("OnTextChanged", function(_, typed) if typed then Typed() end end)
        e:SetScript("OnEditFocusLost", function(self)
            self:HighlightText(0, 0)
            row:Set(n, most, row.every) -- what was kept: never more than they can send
            left()
        end)
        e:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L[c[4]], 1, 1, 1)
            GameTooltip:Show()
        end)
        e:SetScript("OnLeave", GameTooltip_Hide)
        local coin = row:CreateTexture(nil, "ARTWORK")
        coin:SetSize(13, 13)
        coin:SetPoint("LEFT", box, "RIGHT", 2, 0)
        coin:SetTexture("Interface\\MoneyFrame\\UI-" .. c[4] .. "Icon")
        row[c[1]], boxes[#boxes + 1] = e, box
        x = x + c[2] + 19
    end
    local all = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    all:SetSize(48, BTN)
    all:SetPoint("LEFT", x + 2, 0)
    all:SetText(L["All"])
    local face = dCore.ButtonFace(all)
    all:SetScript("OnClick", function()
        for _, c in ipairs(COINS) do row[c[1]]:ClearFocus() end
        changed(most)
    end)
    all:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["All they can send"], 1, 1, 1)
        GameTooltip:Show()
    end)
    all:SetScript("OnLeave", GameTooltip_Hide)
    row.all = all
    row:SetSize(x + 50, BTN)
    function row:Set(now, max, every)
        n, most, self.every = now, max, every
        local g, s, c = Logic.Coins(n)
        if not (self.gold:HasFocus() or self.silver:HasFocus() or self.copper:HasFocus()) then
            self.gold:SetText(g); self.silver:SetText(s); self.copper:SetText(c)
        end
        if every then all:LockHighlight() else all:UnlockHighlight() end
    end
    function row:Paint(theme)
        face:Paint(theme)
        for _, box in ipairs(boxes) do box:SetBackdropBorderColor(theme.trim[1], theme.trim[2], theme.trim[3], 0.8) end
    end
    return row
end

ns.MoneyPick = MoneyPick

local function BuildNote(f)
    local note = CreateFrame("Frame", nil, f.body, "BackdropTemplate")
    note:SetWidth(BODY_W)
    note:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    note:SetBackdropColor(0, 0, 0, 0.45)
    note.text = ns.Text(note, "GameFontHighlightSmall")
    note.text:SetWidth(BODY_W - 20)
    note.text:SetJustifyH("LEFT")
    note.text:SetSpacing(3)
    local pick = CreateFrame("Frame", nil, note)
    pick:SetPoint("TOPLEFT", 10, -9)
    pick:SetSize(BODY_W - 20, BTN)
    note.pick = pick
    note.label = ns.Text(pick, "GameFontHighlightSmall")
    note.label:SetPoint("LEFT")
    note.label:SetText(L["How many?"])

    local how = dCore.Amount(pick, { changed = SetAmount, left = function() ns.RefreshElsewhere() end, box = ns.UseBoxFont,
        words = { all = L["All"], less = L["One fewer"], more = L["One more"], every = L["Ask for all of them"],
            amount = L["How many to ask for"], shift = L["Shift+click for 5."] } })
    how:SetPoint("LEFT", 82, 0)
    -- for gold: gold, silver and copper, each in a box of its own
    local coins = MoneyPick(pick, SetAmount, function() ns.RefreshElsewhere() end, function()
        for _, r in ipairs(holders) do -- Enter is the tick on the row you're asking
            if r:IsShown() and r.choosing then return r.yes:Click() end
        end
    end)
    coins:SetPoint("LEFT", 76, 0)
    coins:Hide()
    note.gold = coins
    ns.Themed(function(th) how:Paint(th); coins:Paint(th) end)
    note.how, note.less, note.more, note.all, note.amount = how, how.less, how.more, how.all, how.amount
    note:Hide()
    f.note = note
    -- scrolls down to it, if you clicked an envelope near the bottom
    function f.ShowNote()
        if not note:IsShown() then return end
        local at, seen = f.scroll.bar:GetValue(), H - TOP - FOOT - FOOT_H
        if note.bottom > at + seen then f.scroll.bar:SetValue(note.bottom - seen) end
    end
end

local function Build()
    local f = CreateFrame("Frame", "dbagFoundFrame", UIParent)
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
        dbagDB.foundPoint = { p, rp, x, y }
    end)
    f:Hide() -- before OnHide's set, or making the window would count as you closing it
    f:SetScript("OnHide", function(self)
        if self:IsShown() then return end -- Alt+Z hides everything for a moment
        asking, goldOnly, onlyItem = nil, nil, nil
        if not hiding then dismissed = ns.SearchText() end
    end)
    table.insert(UISpecialFrames, "dbagFoundFrame") -- Escape closes it
    f.scroll = ns.SlimScroll(f)
    f.scroll:SetPoint("TOPLEFT", SIDE, -TOP)
    f.scroll:SetSize(BODY_W, H - TOP - FOOT - FOOT_H)
    f.scroll.bar:SetPoint("TOPLEFT", f.scroll, "TOPRIGHT", 5, 0)
    f.scroll.bar:SetPoint("BOTTOMLEFT", f.scroll, "BOTTOMRIGHT", 5, 0)
    f.body = CreateFrame("Frame", nil, f.scroll)
    f.body:SetSize(BODY_W, 1)
    f.scroll:SetScrollChild(f.body)
    f.many = ns.Text(f.body, "GameFontHighlightSmall")
    f.many:SetWidth(BODY_W)
    f.many:SetJustifyH("LEFT")
    f.none = ns.Text(f.body, "GameFontHighlight")
    f.none:SetPoint("TOPLEFT")
    f.none:SetWidth(BODY_W)
    f.none:SetJustifyH("LEFT")
    f.none:SetSpacing(3)
    f.total = ns.Text(f, "GameFontHighlightSmall")
    f.total:SetPoint("BOTTOMLEFT", SIDE, FOOT + 4)
    f.total:SetPoint("RIGHT", -SIDE, 0)
    f.total:SetJustifyH("LEFT")
    f.total:SetWordWrap(false)
    BuildNote(f)
    f.items, f.holders = items, holders
    ns.DressWindow(f, { title = L["Request from alts"], back = "BackMail", paint = function(th)
        f.scroll.bar:Paint(th)
        Fill()
    end })
    return f
end

----------------------------------------------------------------------
-- Following the search box
----------------------------------------------------------------------
local function Look(tries)
    local text = ns.SearchText()
    local typed = #text:gsub("%s", "")
    local open = frame ~= nil and frame:IsShown()
    if not ns.BagsOpen() or ns.Locking() then return Hide() end -- choosing items to lock is about your bags
    local pinned = goldOnly or onlyItem -- opened by a click, whatever the search says
    if not pinned and (dismissed or typed == 0 or (typed < LEAST and not open)) then return Hide() end
    waiting = false
    local word = text:lower():match("^%s*(.-)%s*$")
    gold = (goldOnly or word == L["Gold"]:lower()) and Logic.GoldElsewhere(ns.Characters(), ns.MyKey()) or nil
    found = {}
    if typed < LEAST and not pinned then return ns.RefreshElsewhere() end
    local anywhere = goldOnly ~= nil or gold ~= nil -- whether there's anything to look in at all
    if onlyItem then
        found = Logic.FindElsewhere(ns.Characters(), ns.MyKey(), "bank", function(container, slot, rec)
            anywhere = true
            local it, later = ns.SearchSaved(container, slot, rec, true)
            waiting = waiting or later or false
            return it and it.item == onlyItem.item and it or nil
        end)
    elseif typed >= LEAST then
        found = Logic.FindElsewhere(ns.Characters(), ns.MyKey(), ns.Source() == "bank" and "bags" or "bank",
            function(container, slot, rec)
                anywhere = true
                local hit, later = ns.SearchSaved(container, slot, rec)
                waiting = waiting or later or false
                return hit
            end)
    end
    waiting = waiting and tries < TRIES
    if not anywhere then return Hide() -- one character who's never opened their bank
    elseif open then ns.RefreshElsewhere()
    else
        frame = frame or Build()
        Place()
        frame:Show()
        ns.RefreshElsewhere()
    end
    -- names the game hasn't sent yet
    if waiting then
        local mine = token
        C_Timer.After(AGAIN, function() if token == mine then ns.SafeCall("found elsewhere", Look, tries + 1) end end)
    end
end

-- The search, the filter or what's in the bag window has changed
function ns.SearchChanged()
    token = token + 1
    local text = ns.SearchText()
    if goldOnly and text ~= goldOnly then goldOnly = nil end -- a new search: back to following it
    if onlyItem and text ~= onlyItem.search then onlyItem = nil end
    -- typing more of the same word, or deleting some of it, isn't a new search
    if dismissed and (text == "" or (text:sub(1, #dismissed) ~= dismissed and dismissed:sub(1, #text) ~= text)) then dismissed = nil end
    local mine = token
    C_Timer.After(WAIT, function() if token == mine then ns.SafeCall("found elsewhere", Look, 1) end end)
end

-- Your gold in the bags' footer was clicked: the gold on your other characters,
-- or closed again if that's what is showing
-- who: one of them, from the envelope in the character list. Their amount is
-- open and ready, unless they've been asked already
function ns.ShowGold(who)
    if not who and goldOnly and frame and frame:IsShown() then return Hide() end
    token = token + 1
    asking, dismissed, onlyItem = nil, nil, nil
    goldOnly = ns.SearchText()
    ns.SafeCall("found elsewhere", Look, 1)
    local rec = who and ns.CharacterRecord(who)
    if not (rec and frame and frame:IsShown()) or ns.GoldRequestFor(rec) then return end
    asking = { key = who, item = "gold" }
    ns.RefreshElsewhere()
    frame.ShowNote()
end

-- An item in another character's bags or bank was clicked (View.lua): just that
-- item, with their amount open and ready, unless they've been asked already
function ns.ShowItem(who, item)
    token = token + 1
    asking, dismissed, goldOnly = nil, nil, nil
    onlyItem = { item = item, search = ns.SearchText() }
    ns.SafeCall("found elsewhere", Look, 1)
    local rec = ns.CharacterRecord(who)
    if not (rec and frame and frame:IsShown()) or ns.RequestFor(rec, item) then return end
    asking = { key = who, item = item }
    ns.RefreshElsewhere()
    frame.ShowNote()
end

function ns.HideElsewhere()
    token = token + 1 -- and don't open it after all
    Hide()
end
