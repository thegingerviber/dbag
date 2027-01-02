-- dBag "Post to me": asking one of your characters for an item, from "Found
-- elsewhere" (Elsewhere.lua). dBag's records of your characters are shared, so
-- the request is saved on the character who has the item. When you next log on
-- to them, the item's already picked for the one who asked, just as if you'd
-- picked it in Send to alts (Logic.ApplyRequests). What's in their bank is picked
-- once it's in their bags, because mail can only take items from there.
-- Nothing is posted until you press Send now at a mailbox.

local _, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
local L, TAG, Logic = ns.L, ns.TAG, ns.Logic
local C_Container, C_Timer = C_Container, C_Timer

local later = {}      -- "Not now": left alone until you next log on
local laterGold = {}  -- the same for gold, by who asked
local settled = false -- the bags have finished loading
local told = false
local waiting = false -- to look again, once the bank's been saved

----------------------------------------------------------------------
-- The one asking
----------------------------------------------------------------------
-- What this alt has been asked for of this item: the request, or nil
function ns.RequestFor(rec, itemKey) return rec.requests and rec.requests[itemKey] end

-- Stacks already picked for a request, if they've logged on since it was made
local function Unpick(rec, r)
    for slotKey in pairs(r.seen or {}) do
        local m = rec.marks and rec.marks[slotKey]
        if m and m.to == "mail" and m.who == r.who then rec.marks[slotKey] = nil end
    end
    r.seen = nil
end

-- found: an item from Logic.FindElsewhere; want: how many, or nil for all of them.
-- Asking replaces another character's request
function ns.AskFor(rec, found, want)
    ns.CancelRequest(rec, found.key)
    rec.requests = rec.requests or {}
    rec.requests[found.key] = { who = ns.MyKey(), id = found.id, name = found.name, at = time(), want = want }
end
function ns.CancelRequest(rec, itemKey)
    local r = ns.RequestFor(rec, itemKey)
    if not r then return end
    Unpick(rec, r)
    rec.requests[itemKey] = nil
end

-- Gold works the same way, but is kept apart from the items: one request
-- from each of your characters, saved on the one who has the gold, in copper.
function ns.GoldRequestFor(rec) return rec.goldRequests and rec.goldRequests[ns.MyKey()] end
function ns.AskGold(rec, copper)
    rec.goldRequests = rec.goldRequests or {}
    rec.goldRequests[ns.MyKey()] = { who = ns.MyKey(), want = copper, at = time() }
end
function ns.CancelGold(rec)
    if rec.goldRequests then rec.goldRequests[ns.MyKey()] = nil end
end

----------------------------------------------------------------------
-- The one being asked
----------------------------------------------------------------------
local function Slots()
    local out = {}
    for _, bag in ipairs(ns.BagIDs()) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                out[#out + 1] = { key = bag .. ":" .. slot, id = info.itemID, count = info.stackCount or 1,
                    bound = info.isBound, item = Logic.ItemKey(info.hyperlink) or tostring(info.itemID) }
            end
        end
    end
    return out
end

local function Mine() local rec = ns.MyRecord(); return rec and rec.requests end

local function Asker(r)
    for _, a in ipairs(ns.MailAltList()) do if a.key == r.who then return a end end
end

-- Gold on a letter is noted on its request (r.out) before the letter goes, and
-- only counted as sent once your own gold has dropped by it. So if the game's
-- answer is missed (the mailbox closed, an error, no answer), the same gold is
-- never posted twice: it isn't offered again until dBag knows it's still here.
local SURE = 3 -- seconds with no drop in your gold before it's offered again
local function Take(rec, who, copper)
    local r = rec.goldRequests[who]
    r.out, r.want = nil, r.want - copper
    if r.want <= 0 then rec.goldRequests[who] = nil end
end
-- Your gold has changed, or is being looked at: settles what has left
local function Watch()
    local rec, money, went = ns.MyRecord(), GetMoney(), false
    for who, r in pairs(rec and rec.goldRequests or {}) do
        local o = r.out
        if o then
            o.low = math.min(o.low, money)
            if Logic.GoldWent(o) then Take(rec, who, o.n); went = true end
        end
    end
    return went
end
function ns.GoldLeaving(who, copper, had)
    local rec = ns.MyRecord()
    local r = rec and rec.goldRequests and rec.goldRequests[who]
    if r then r.out = { n = copper, had = had, low = had, at = GetTime() } end
end
-- The game refused the letter: the gold never left
function ns.GoldBack(who)
    local rec = ns.MyRecord()
    local r = rec and rec.goldRequests and rec.goldRequests[who]
    if r then r.out = nil end
end
-- Send now was pressed again for them: if the last letter's gold hasn't left by now, it's still here
function ns.GoldSettle(who)
    Watch()
    local rec = ns.MyRecord()
    local r = rec and rec.goldRequests and rec.goldRequests[who]
    if r and r.out then r.out.back = true end
end
-- Logging on with gold still noted as leaving (a /reload or a log out mid-letter):
-- if your gold doesn't show it went, there's no telling, so the request ends
-- rather than risk sending it twice. Asking again is easy.
local function GoldAtLogin()
    Watch()
    local rec = ns.MyRecord()
    for who, r in pairs(rec and rec.goldRequests or {}) do
        if r.out then rec.goldRequests[who] = nil end
    end
end

-- Gold you've been asked for, by characters you can post to, oldest first
local function GoldAsked()
    local rec, out = ns.MyRecord(), {}
    Watch()
    for _, e in ipairs(Logic.GoldList(rec and rec.goldRequests, laterGold)) do
        local o = e.r.out
        if o and not o.back and ns.MailPostingTo() ~= e.who then
            -- on a letter that hasn't been answered: wait and see
            if not ns.MailPosting() and GetTime() - o.at >= SURE then o.back = true end
        end
        if Asker(e.r) and (not o or o.back or ns.MailPostingTo() == e.who) then out[#out + 1] = e end
    end
    return out
end
-- For the post (Mail.lua): { [alt's key] = copper }
function ns.GoldQueue()
    local out = {}
    for _, e in ipairs(GoldAsked()) do out[e.who] = e.r.want end
    return out
end
-- Gold you've chosen to send an alt, from their pouch in Send to alts (MailPost.lua).
-- It's kept like a request from them, marked as your own (gift), so it waits,
-- goes on a letter and is never sent twice in just the same way. It replaces
-- anything they'd asked for.
function ns.SendGold(who, copper)
    local rec = ns.MyRecord()
    if not rec then return end
    rec.goldRequests = rec.goldRequests or {}
    local old = rec.goldRequests[who]
    rec.goldRequests[who] = { who = who, want = copper, at = time(), gift = true, out = old and old.out or nil }
    laterGold[who] = nil
end
function ns.GoldGift(who)
    local rec = ns.MyRecord()
    local r = rec and rec.goldRequests and rec.goldRequests[who]
    return r and r.gift and r.want or nil
end
function ns.CancelSendGold(who)
    local rec = ns.MyRecord()
    if ns.GoldGift(who) then rec.goldRequests[who] = nil end
end

-- A letter took this much gold to them: the rest, if any, is still asked for
function ns.GoldSent(who, copper)
    local rec = ns.MyRecord()
    local r = rec and rec.goldRequests and rec.goldRequests[who]
    -- only while it's still noted as leaving: your gold dropping may have settled it already (Watch)
    if r and r.out then Take(rec, who, copper) end
end

local function Apply()
    local requests = Mine()
    if not requests or not next(requests) then return end
    if ns.MailPosting() then return end -- stacks are being split and leaving; ns.CheckRequests looks afterwards
    local wanted = {} -- without the ones put off until later
    for item, r in pairs(requests) do if not later[item] then wanted[item] = r end end
    local before = {}
    for item in pairs(wanted) do before[item] = true end
    -- false for an alt that's been forgotten, or an item locked since
    local function Ok(r) return Asker(r) ~= nil and not ns.IsLocked(r.id) end
    if not Logic.ApplyRequests(wanted, ns.Marks(), Slots(), ns.MyRecord().snapBank, Ok, settled) then return end
    for item in pairs(before) do if not wanted[item] then requests[item] = nil end end
    ns.Refresh()
    if ns.RefreshPost then ns.RefreshPost() end
end

function ns.CheckRequests() if settled then ns.SafeCall("requests", Apply) end end

-- A letter took what was in this slot, so many of them: that's not you taking it off the list
function ns.RequestSent(slotKey, count)
    local requests = Mine() or {}
    for item, r in pairs(requests) do
        if r.seen and r.seen[slotKey] then
            r.seen[slotKey] = nil
            if r.want then r.want = r.want - count end
            if r.want and r.want <= 0 then requests[item] = nil end -- that's all they asked for
        end
    end
end
-- Part of a stack was split off to send, and is in another slot now
function ns.RequestSplit(from, to)
    for _, r in pairs(Mine() or {}) do
        if r.seen and r.seen[from] then r.seen[from], r.seen[to] = nil, true end
    end
end

local function Colour(a)
    local r, g, b = ns.ClassRGB(a.class)
    return ("|cff%02x%02x%02x%s|r"):format(r * 255, g * 255, b * 255, a.name)
end

-- "Dave wants Healing Potion x6. 4 are in your bank."
local function Line(r)
    local who = Asker(r)
    if not who then return nil end
    local n = r.ready + r.banked
    local text = L["%s wants %s."]:format(Colour(who), r.name .. (n > 1 and " x" .. n or ""))
    if r.banked == 0 then return text .. " " .. (ns.MailOpen() and L["Ready to send."] or L["Ready to send at a mailbox."]) end
    if r.ready == 0 then return text .. " " .. (n == 1 and L["It's in your bank."] or L["They're in your bank."]) end
    return text .. " " .. (r.banked == 1 and L["1 is in your bank."] or L["%d are in your bank."]:format(r.banked))
end
-- "Dave wants 50g."
local function GoldLine(r)
    local who = Asker(r)
    if not who then return nil end
    return L["%s wants %s."]:format(Colour(who), GetMoneyString(r.want, true)) .. " "
        .. (ns.MailOpen() and L["Ready to send."] or L["Ready to send at a mailbox."])
end
-- Everything asked for, as lines: items first, then gold
local function Lines()
    local out = {}
    for _, e in ipairs(Logic.RequestList(Mine(), later)) do out[#out + 1] = Line(e.r) end
    for _, e in ipairs(GoldAsked()) do
        if not e.r.gift then out[#out + 1] = GoldLine(e.r) end -- gold you chose to send needs no telling
    end
    return out
end

-- "Not now" takes them off the list until you next log on; for good, if you say so
local function PutOff(forGood)
    local requests, marks = Mine() or {}, ns.Marks()
    for _, e in ipairs(Logic.RequestList(requests, later)) do
        for key in pairs(e.r.seen or {}) do
            local m = marks[key]
            if m and m.to == "mail" and m.who == e.r.who then marks[key] = nil end
        end
        e.r.seen = nil
        if forGood then requests[e.item] = nil else later[e.item] = true end
    end
    for _, e in ipairs(GoldAsked()) do
        if e.r.gift then e = nil end -- your own idea, not a request: it stays
        if e and forGood then ns.MyRecord().goldRequests[e.who] = nil elseif e then laterGold[e.who] = true end
    end
    ns.Refresh()
    if ns.RefreshPost then ns.RefreshPost() end
end

local BLUE = { 0.31, 0.76, 0.97 } -- as the "view only" banner
local say = { link = L["Not now"], colour = BLUE,
    linkTip = L["Asks again when you next log on. Right-click to say no for good."],
    click = function(mouse) PutOff(mouse == "RightButton") end }
function say.tip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:SetText(L["Asked for"], 1, 1, 1)
    for _, line in ipairs(Lines()) do GameTooltip:AddLine(line, 1, 1, 1, true) end
    if #Logic.RequestList(Mine(), later) > 0 then
        GameTooltip:AddLine(L["Take an item off the list to keep it."], 0.5, 0.85, 1, true)
    end
    GameTooltip:Show()
end

-- What the strip at the top of the bags says (Lock.lua), or nil
function ns.RequestStrip()
    local list = Lines()
    if #list == 0 then return nil end
    say.text = list[1]
    if #list > 1 then say.text = say.text .. " " .. L["%d more asked for."]:format(#list - 1) end
    return say
end

local function Tell()
    local list = Lines()
    if told or #list == 0 then return end
    told = true
    for i = 1, math.min(#list, 3) do print(TAG .. list[i]) end
    if #list > 3 then print(TAG .. L["%d more asked for."]:format(#list - 3)) end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("BAG_UPDATE_DELAYED")
f:RegisterEvent("BANKFRAME_CLOSED")
f:RegisterEvent("PLAYER_MONEY")
f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_MONEY" then
        if ns.SafeCall("requests", Watch) and ns.RefreshPost then ns.RefreshPost() end
    elseif event == "PLAYER_LOGIN" then
        ns.SafeCall("requests", GoldAtLogin)
        ns.SafeCall("requests", Apply)
        C_Timer.After(3, function() -- the bags are in by now
            settled = true
            ns.SafeCall("requests", Apply)
            ns.SafeCall("requests", Tell)
        end)
    elseif settled then
        -- the bank is saved a moment after the bags change (Inventory.lua)
        ns.SafeCall("requests", Apply)
        if waiting or not (Mine() and next(Mine())) then return end
        waiting = true
        C_Timer.After(1.5, function()
            waiting = false
            ns.SafeCall("requests", Apply)
            ns.RequestRefresh()
        end)
    end
end)
