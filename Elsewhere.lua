-- dBag "Found elsewhere": when you search your bags, a window beside them lists
-- what your bank and your other characters have that matches, from the last time
-- each had their bags or bank open. It opens with every search, and stays open
-- (saying so when nothing matches) until the search is cleared, so it never comes
-- and goes while you type. Click a name to see their bags or bank, or the
-- envelope to have them post it to you (Requests.lua).

local ADDON, ns = ...
local L, Logic = ns.L, ns.Logic
local C_Item, C_Timer = C_Item, C_Timer
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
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
local asked                      -- who you've just asked, and what for: they get the amount under their name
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
}

local function WhoTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.who, 1, 1, 1)
    GameTooltip:AddLine(self.src == "bank" and L["Click to see this bank."] or L["Click to see these bags."], nil, nil, nil, true)
    if WHY[self.why] then GameTooltip:AddLine(WHY[self.why], 1, 0.7, 0.28, true) end
    GameTooltip:Show()
end

local function PostTip(self)
    local r = self.row
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if self.mine then
        GameTooltip:SetText(self.want and L["Asked for %d"]:format(self.want) or L["Asked for all of them"], 1, 1, 1)
        GameTooltip:AddLine(L["Click to cancel."], nil, nil, nil, true)
    else
        GameTooltip:SetText(L["Post to me"], 1, 1, 1)
        GameTooltip:AddLine(L["Has it ready to send when you next log on to %s."]:format(r.first), nil, nil, nil, true)
        if self.other then
            GameTooltip:AddLine(L["%s has asked for this. You'd get it instead."]:format(self.other), 1, 0.7, 0.28, true)
        end
    end
    GameTooltip:Show()
end

local function PostClick(self)
    local r = self.row
    if self.mine then
        ns.CancelRequest(r.rec, r.item.key)
        if asked and asked.key == r.key and asked.item == r.item.key then asked = nil end
    else
        ns.AskFor(r.rec, r.item)
        asked = { key = r.key, item = r.item.key, name = r.first, rec = r.rec }
    end
    ns.RefreshElsewhere()
    if asked then frame.ShowNote() end
    PostTip(self)
end

local function HolderRow(i)
    local r = holders[i]
    if r then return r end
    r = CreateFrame("Button", nil, frame.body)
    r:SetSize(BODY_W - INDENT + 4, WHO_H)
    ns.FlatHighlight(r)
    r.post = CreateFrame("Button", nil, r)
    r.post.row = r
    ns.GoldIcon(r.post, "Letter")
    r.post:SetSize(20, 20)
    r.post:SetPoint("RIGHT", -2, 0)
    -- once you've asked: a gold tick (its shape says so too, not only its colour)
    r.gold = r.post:CreateTexture(nil, "OVERLAY", nil, 1)
    r.gold:SetPoint("TOPLEFT", 1, -1)
    r.gold:SetPoint("BOTTOMRIGHT", -1, 1)
    r.gold:SetColorTexture(1, 0.82, 0)
    r.tick = r.post:CreateTexture(nil, "OVERLAY", nil, 2)
    r.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    r.tick:SetVertexColor(0.12, 0.08, 0.02)
    r.tick:SetSize(22, 22)
    r.tick:SetPoint("CENTER")
    r.post:SetScript("OnClick", PostClick)
    r.post:SetScript("OnEnter", PostTip)
    r.post:SetScript("OnLeave", GameTooltip_Hide)
    r.count = ns.Text(r, "GameFontHighlightSmall")
    r.count:SetPoint("RIGHT", -28, 0)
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
    local parts = {}
    if h.bags > 0 then parts[1] = L["Bags %d"]:format(h.bags) end
    if h.bank > 0 then parts[#parts + 1] = L["Bank %d"]:format(h.bank) end
    return table.concat(parts, ", ")
end

local function FillHolder(r, g, h, th, canPost)
    r.item, r.key, r.rec = g, h.key, h.rec
    r.src = h.bags > 0 and "bags" or "bank"
    r.who = h.me and (r.src == "bank" and L["Your bank"] or L["Your bags"]) or Logic.FullName(h.rec, h.key)
    r.first = h.rec.name or r.who
    r.most = h.free -- not counting soulbound ones
    r.name:SetText(r.who)
    r.name:SetTextColor(ns.ClassRGB(h.rec.class))
    r.count:SetText(Counts(h))
    r.count:SetTextColor(th.muted[1], th.muted[2], th.muted[3])
    local can, why = Logic.CanAsk(h, g.id, canPost)
    local request = not h.me and ns.RequestFor(h.rec, g.key) or nil
    local mine = request ~= nil and request.who == ns.MyKey()
    r.why = not mine and why or nil
    r.post:SetShown(can or mine)
    r.gold:SetShown(mine)
    r.tick:SetShown(mine)
    r.post.mine = mine
    r.post.want = mine and request.want or nil
    local other = request and not mine and ns.CharacterRecord(request.who)
    r.post.other = other and Logic.FullName(other, request.who) or nil
end

----------------------------------------------------------------------
-- The window
----------------------------------------------------------------------
-- What to say when there's nothing to list
local function Nothing()
    local text, only = ns.SearchText(), ns.FilterTitle()
    if #text:gsub("%s", "") < LEAST then return L["Type at least %d letters."]:format(LEAST) end
    if waiting then return L["Looking..."] end
    local own = ns.Source() == "bank" and L["your bags"] or L["your bank"]
    local line = L["Nothing in %s or on your other characters matches \"%s\"."]:format(own, (text:gsub("|", "||")))
    return only and line .. "\n\n" .. L["Only looking in %s, the category you've picked."]:format(only) or line
end

local function Total()
    if #found == 0 then return "" end
    local n, chars, mine = Logic.ElsewhereTotals(found)
    local own = ns.Source() == "bank" and L["your bags"] or L["your bank"]
    local on = chars == 1 and L["on 1 character"] or L["on %d characters"]:format(chars)
    if chars == 0 then return L["%d in %s"]:format(n, own) end
    return mine and L["%d elsewhere, %s and in %s"]:format(n, on, own) or L["%d elsewhere, %s"]:format(n, on)
end

-- The amount, and what happens next: under the character you've just asked
local function FillNote(r, y, th)
    local note, request = frame.note, ns.RequestFor(r.rec, r.item.key)
    note.most, note.want = r.most, request and request.want
    local n = math.min(note.want or note.most, note.most)
    if not note.amount:HasFocus() then note.amount:SetText(n) end
    note.less:SetEnabled(n > 1)
    note.more:SetEnabled(n < note.most)
    if note.want then note.all:UnlockHighlight() else note.all:LockHighlight() end -- lit while it's all of them
    note.pick:SetShown(note.most > 1)
    note.text:SetPoint("TOPLEFT", 10, note.most > 1 and -(BTN + 17) or -9)
    note.text:SetText((n == 1 and L["%s will have 1 ready to post when you next log on to them."]:format(asked.name)
        or L["%s will have %d ready to post when you next log on to them."]:format(asked.name, n))
        .. "\n|cffb0a48e" .. L["Click the tick to cancel."] .. "|r")
    note.text:SetTextColor(th.text[1], th.text[2], th.text[3])
    note.label:SetTextColor(th.text[1], th.text[2], th.text[3])
    note:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 0.55)
    note.box:SetBackdropBorderColor(th.trim[1], th.trim[2], th.trim[3], 0.8)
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
    local shown, noted = math.min(#found, MOST), false
    for i = 1, shown do
        local g, r = found[i], ItemRow(i)
        r.link = g.link
        r.icon:SetTexture(g.icon or 134400) -- a question mark
        r.name:SetText(g.name)
        local cr, cg, cb = C_Item.GetItemQualityColor(g.quality or 1)
        r.name:SetTextColor(cr, cg, cb)
        r.total:SetText(g.total)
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
            if asked and w.post.mine and asked.key == h.key and asked.item == g.key then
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
    frame.none:SetShown(#found == 0)
    if #found == 0 then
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

local function Place()
    frame:ClearAllPoints()
    local p = dbagDB.foundPoint -- where you last dragged it
    if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else ns.PlaceBeside(frame, W) end
end

-- How many to ask for: - [ 20 ] + All. It's saved as it changes.
local function SetAmount(n)
    if not asked then return end
    ns.AskAmount(asked.rec, asked.item, Logic.AskAmount(n, frame.note.most))
    ns.RefreshElsewhere()
end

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

    -- the same buttons as the rest of the window: theme art, or Blizzard's red ones
    local function Button(width, symbol, words, tip, click)
        local b = CreateFrame("Button", nil, pick, "UIPanelButtonTemplate")
        b:SetSize(width, BTN)
        if symbol then
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetTexture(MEDIA .. symbol)
            b.icon:SetSize(BTN - 8, BTN - 8)
            b.icon:SetPoint("CENTER")
            ns.ButtonFace(b, { icon = b.icon, gold = { 1, 0.89, 0.1 } })
        else
            b:SetText(words)
            ns.ButtonFace(b)
        end
        b:SetScript("OnClick", function()
            note.amount:ClearFocus()
            click(IsShiftKeyDown() and 5 or 1)
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(tip, 1, 1, 1)
            if symbol then GameTooltip:AddLine(L["Shift+click for 5."]) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        return b
    end
    local function Now() return note.want or note.most end
    note.less = Button(BTN, "Minus", nil, L["One fewer"], function(by) SetAmount(math.max(Now() - by, 1)) end)
    note.more = Button(BTN, "Plus", nil, L["One more"], function(by) SetAmount(Now() + by) end)
    note.all = Button(48, nil, L["All"], L["Ask for all of them"], function() SetAmount(note.most) end)

    local box = CreateFrame("Frame", nil, pick, "BackdropTemplate")
    box:SetSize(46, BTN)
    box:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    box:SetBackdropColor(0, 0, 0, 0.5)
    local e = CreateFrame("EditBox", nil, box)
    e:SetAutoFocus(false)
    e:SetFontObject(GameFontHighlightSmall)
    e:SetPoint("TOPLEFT", 3, -1)
    e:SetPoint("BOTTOMRIGHT", -3, 1)
    e:SetJustifyH("CENTER")
    e:SetNumeric(true)
    e:SetMaxLetters(5)
    ns.UseBoxFont(e)
    e:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    e:SetScript("OnTextChanged", function(self, typed)
        local n = tonumber(self:GetText())
        if typed and n and n > 0 then SetAmount(n) end
    end)
    local function Leave(self) self:ClearFocus() end
    e:SetScript("OnEnterPressed", Leave)
    e:SetScript("OnEscapePressed", Leave)
    e:SetScript("OnEditFocusLost", function(self)
        self:HighlightText(0, 0)
        ns.RefreshElsewhere() -- shows what was kept: never less than 1, or more than they have
    end)
    e:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["How many to ask for"], 1, 1, 1)
        GameTooltip:Show()
    end)
    e:SetScript("OnLeave", GameTooltip_Hide)
    note.box, note.amount = box, e

    note.less:SetPoint("LEFT", 82, 0)
    box:SetPoint("LEFT", note.less, "RIGHT", 4, 0)
    note.more:SetPoint("LEFT", box, "RIGHT", 4, 0)
    note.all:SetPoint("LEFT", note.more, "RIGHT", 4, 0)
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
    f:SetScript("OnHide", function(self)
        if self:IsShown() then return end -- Alt+Z hides everything for a moment
        asked = nil
        if not hiding then dismissed = ns.SearchText() end
    end)
    f:Hide()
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
    ns.DressWindow(f, { title = L["Found elsewhere"], back = "BackMail", paint = function(th)
        f.scroll.bar:Paint(th)
        Fill()
    end })
    return f
end

----------------------------------------------------------------------
-- Following the search box
----------------------------------------------------------------------
local function Look(tries)
    local typed = #ns.SearchText():gsub("%s", "")
    local open = frame ~= nil and frame:IsShown()
    if dismissed or not ns.BagsOpen() or typed == 0 or (typed < LEAST and not open)
        -- Send to alts opens in the same place, and choosing items to lock is about your bags
        or ns.PostShown() or ns.Picking() or ns.Locking() then return Hide() end
    waiting = false
    if typed < LEAST then found = {}; return ns.RefreshElsewhere() end
    local anywhere = false -- whether there's a saved bag to look in at all
    found = Logic.FindElsewhere(ns.Characters(), ns.MyKey(), ns.Source() == "bank" and "bags" or "bank",
        function(container, slot, rec)
            anywhere = true
            local hit, later = ns.SearchSaved(container, slot, rec)
            waiting = waiting or later or false
            return hit
        end)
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
    -- typing more of the same word, or deleting some of it, isn't a new search
    if dismissed and (text == "" or (text:sub(1, #dismissed) ~= dismissed and dismissed:sub(1, #text) ~= text)) then dismissed = nil end
    local mine = token
    C_Timer.After(WAIT, function() if token == mine then ns.SafeCall("found elsewhere", Look, 1) end end)
end

function ns.HideElsewhere()
    token = token + 1 -- and don't open it after all
    Hide()
end
