-- dBag post for your alts. Items picked for an alt in the bags (MailPick.lua)
-- wait here until you're at a mailbox, then go out a letter at a time, 12
-- stacks a letter, when you press Send now for that alt (MailPost.lua).
--
-- Sending: fill Blizzard's Send Mail tab, wait a moment for the items to
-- register, send, wait for the game's answer, then the next letter. Sending
-- too soon after attaching, or straight from the "it went" event, is
-- ignored by the game. If the game won't let dBag send at all, the letter is
-- left filled in and you press Blizzard's Send yourself.
--
-- Gold an alt asked for (Requests.lua) goes on the first letter to them, or on
-- a letter of its own when no items are waiting.

local ADDON, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
local L, Log, TAG, Logic = ns.L, ns.Log, ns.TAG, ns.Logic
local C_Container, C_Timer = C_Container, C_Timer

local SETTLE  = 0.3 -- for attached items to register
local BETWEEN = 1   -- after a letter goes, before starting the next
local POSTAGE = 30  -- copper for a letter with nothing on it but gold
local ERROR_WAIT = 2 -- after an error message, in case the letter went anyway
local TIMEOUT = 10  -- no answer from the game

local mailOpen = false
local post            -- the alt being posted to now, or nil
local results = {}    -- this mailbox visit: group id -> { state, text }
local manualOnly = false -- the game has refused to let dBag send this session

function ns.MailOpen() return mailOpen end
-- True from pressing Send now until it's all gone, even while you have to press Blizzard's Send
function ns.MailPosting() return post ~= nil end
function ns.MailBusy() return post ~= nil and post.state ~= "manual" end
function ns.MailPostingTo() return post and post.id end
-- state: "busy", "manual" (press Blizzard's Send), "sent" or "failed"
function ns.MailResult(id) local r = results[id]; if r then return r.state, r.text end end
function ns.MailResults() return results end

local function MaxStacks() return ATTACHMENTS_MAX_SEND or 12 end

local function Changed()
    if ns.RefreshPost then ns.RefreshPost() end
end

----------------------------------------------------------------------
-- Who can be posted to, and what's waiting
----------------------------------------------------------------------
-- Your alts on this realm and faction: { key, name (in full), class, known }
function ns.MailAltList()
    return Logic.MailAltList(ns.Characters and ns.Characters() or {}, ns.MyKey and ns.MyKey(), UnitFactionGroup("player"))
end

-- The other faction, when a character of yours here is on it: they can't get your mail
function ns.OtherFaction()
    local mine = UnitFactionGroup("player")
    for _, c in ipairs(ns.Characters and ns.Characters() or {}) do
        local theirs = c.rec and c.rec.faction
        if theirs and mine and theirs ~= mine then return theirs, mine end
    end
end

-- Just their names, most recently mailed first (for the settings list)
function ns.MailAlts()
    return Logic.MailAlts(ns.Characters and ns.Characters() or {}, ns.MyKey and ns.MyKey(),
        UnitFactionGroup("player"), dbagDB.mailRecent)
end

-- Is this slot's item waiting to be posted? Returns the alt's key, or "" when
-- no alt has been picked for it, or nil.
function ns.MailWho(bag, slot, itemID)
    if ns.IsLocked(itemID) then return nil end -- never mailed
    return Logic.MailWho(ns.Marks(), dbagDB.assign, bag .. ":" .. slot, itemID)
end

-- Everything waiting, one group per alt (see Logic.GroupMail). Read from the
-- bags each time, so it's right even when the bag window is closed.
function ns.MailQueue()
    local entries = {}
    for _, bag in ipairs(ns.BagIDs()) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local who = info and info.itemID and not info.isBound and ns.MailWho(bag, slot, info.itemID)
            if who then
                local count, m = info.stackCount or 1, ns.Marks()[bag .. ":" .. slot]
                -- only some of this stack was asked for (Requests.lua)
                local part = m and m.id == info.itemID and m.n and m.n < count and m.n or nil
                entries[#entries + 1] = { bag, slot, info.itemID, who = who, icon = info.iconFileID,
                    count = part or count, part = part, link = info.hyperlink }
            end
        end
    end
    return Logic.GroupMail(entries, ns.MailAltList(), dbagDB.mailTo, ns.GoldQueue and ns.GoldQueue() or nil)
end

local function FindGroup(id)
    for _, g in ipairs(ns.MailQueue()) do if g.id == id then return g end end
end

-- Takes one item off the list
function ns.MailTakeOff(bag, slot, itemID)
    Logic.TakeOffMail(ns.Marks(), dbagDB.assign, bag .. ":" .. slot, itemID)
    if ns.RestoreMark then ns.RestoreMark(bag .. ":" .. slot, itemID) end
    if ns.Refresh then ns.Refresh() end
    Changed()
end

----------------------------------------------------------------------
-- Sending
----------------------------------------------------------------------
-- A wait that only counts if nothing else has happened to this post since
local function After(sec, fn)
    local p = post
    p.token = (p.token or 0) + 1
    local token = p.token
    C_Timer.After(sec, function()
        if post == p and p.token == token then ns.SafeCall("posting", fn) end
    end)
end

local function SetState(state, text)
    post.state = state
    results[post.id] = { state = state, text = text }
    Changed()
end

local function Fail(why)
    Log("WARN", "post stopped: %s", why) -- no names: the log goes in reports
    print(TAG .. L["the post to %s stopped: %s"]:format(post.name, why))
    SetState("failed", why)
    post = nil
    if ns.CheckRequests then ns.CheckRequests() end
    Changed()
end

local function Attached()
    if not HasSendMailItem then return nil end -- can't tell
    local n = 0
    for i = 1, MaxStacks() do if HasSendMailItem(i) then n = n + 1 end end
    return n
end

-- Blizzard's own Send reads the gold from the boxes on the letter, so they say
-- it too: that's what goes if you have to press Send yourself
local function ShowGold(copper)
    if not (MoneyInputFrame_SetCopper and SendMailMoney) then return end
    if copper > 0 and SendMailSendMoneyButton and SendMailSendMoneyButton.Click then SendMailSendMoneyButton:Click() end
    MoneyInputFrame_SetCopper(SendMailMoney, copper)
end

local function Finish()
    local gold = post.gold > 0 and GetMoneyString(post.gold, true) or nil
    local text = post.sent == 0 and gold and L["%s posted"]:format(gold)
        or gold and L["%d stacks and %s posted"]:format(post.sent, gold) or L["%d stacks posted"]:format(post.sent)
    if post.cost > 0 then text = text .. " " .. L["for %s"]:format(GetMoneyString(post.cost, true)) end
    if post.sent > 0 then print(TAG .. L["sent %d stacks to %s."]:format(post.sent, post.name)) end
    if gold then print(TAG .. L["sent %s to %s."]:format(gold, post.name)) end
    Log("INFO", "posted %d stacks%s", post.sent, gold and " and gold" or "")
    dbagDB.mailRecent = dbagDB.mailRecent or {}
    dbagDB.mailRecent[post.name] = time()
    SetState("sent", text)
    post = nil
    if ns.CheckRequests then ns.CheckRequests() end
    Changed()
    if ns.Refresh then ns.Refresh() end
end

-- The letter's ready but you have to press Blizzard's Send
local function Manual(text)
    post.token = (post.token or 0) + 1 -- stop waiting
    SetState("manual", text)
end

local function Send(tries)
    if not mailOpen then return end
    local have = Attached()
    if have and have < #post.slots and tries < 4 then
        return After(SETTLE, function() Send(tries + 1) end)
    end
    if have == 0 and #post.slots > 0 then return Fail(L["the items wouldn't go on the letter. Try again in a moment."]) end
    local price = GetSendMailPrice and GetSendMailPrice() or 0
    if price > GetMoney() then
        ClearSendMail()
        return Fail(L["not enough gold for the postage."])
    end
    -- the gold they asked for, as far as this character can pay it
    local gold = post.want and SetSendMailMoney and Logic.GoldToSend(post.want, GetMoney(), math.max(price, POSTAGE))
    if post.want and not gold then
        post.noGold = true -- not asked again this time
        if #post.slots == 0 then return Fail(L["not enough gold to send."]) end
        print(TAG .. L["not enough gold to send %s what they asked for. The items are going without it."]:format(post.name))
    end
    post.price, post.err, post.golden, post.had = price, nil, gold, GetMoney()
    -- noted on the request before it goes, so it's never sent twice if the
    -- game's answer is missed (Requests.lua)
    if gold and ns.GoldLeaving then ns.GoldLeaving(post.id, gold, post.had) end
    ShowGold(gold or 0)
    if manualOnly or not SendMail then return Manual(L["Press Send on the mail window"]) end
    if SetSendMailMoney then SetSendMailMoney(gold or 0) end
    if SetSendMailCOD then SetSendMailCOD(0) end
    post.state = "waiting"
    After(TIMEOUT, function() Manual(L["No answer from the game. If the letter's still there, press Send on the mail window"]) end)
    local p = post
    local ok, err = pcall(SendMail, post.name, post.subject, "")
    if post ~= p then return end -- answered straight away
    if not ok then
        Log("ERROR", "SendMail failed: %s", tostring(err))
        manualOnly = true
        Manual(L["Press Send on the mail window"])
    end
end

-- Splitting a stack, when only some of it was asked for: the part that's going
-- lands in a free slot of an ordinary bag, and takes the mark with it
local Letter

local function FreeSlot()
    for _, bag in ipairs(ns.BagIDs()) do
        local free, family = C_Container.GetContainerNumFreeSlots(bag)
        if (free or 0) > 0 and (family or 0) == 0 then -- not a quiver or an herb bag
            for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
                if not C_Container.GetContainerItemInfo(bag, slot) then return bag, slot end
            end
        end
    end
end

local function Landed(it, bag, slot, tries)
    if not mailOpen then return end
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if info and info.itemID == it[3] and not info.isLocked and (info.stackCount or 1) == it.part then
        local marks, from, to = ns.Marks(), it[1] .. ":" .. it[2], bag .. ":" .. slot
        marks[to], marks[from] = marks[from], nil
        if ns.RequestSplit then ns.RequestSplit(from, to) end
        return Letter()
    end
    if tries < 10 then return After(SETTLE, function() Landed(it, bag, slot, tries + 1) end) end
    Fail(L["the stack wouldn't split. Try again in a moment."])
end

local function Split(it, tries)
    if not mailOpen then return end
    if not C_Container.SplitContainerItem then return Fail(L["the game won't let dBag split a stack. Split it yourself, then pick the part to send."]) end
    local bag, slot = FreeSlot()
    if not bag then return Fail(L["splitting a stack needs a free bag slot."]) end
    if not ns.StillThere(it) then -- locked for a moment, after coming off a letter
        if tries < 5 then return After(SETTLE, function() Split(it, tries + 1) end) end
        return Fail(L["the stack wouldn't split. Try again in a moment."])
    end
    C_Container.SplitContainerItem(it[1], it[2], it.part) -- it's on the cursor now
    C_Container.PickupContainerItem(bag, slot)
    if CursorHasItem() then ClearCursor() end
    After(SETTLE, function() Landed(it, bag, slot, 1) end)
end

function Letter(tries)
    tries = tries or 1
    if not mailOpen then return end
    local group = FindGroup(post.id)
    if not group then return Finish() end
    post.slots = {}
    if CursorHasItem() then ClearCursor() end
    for _, it in ipairs(group.items) do
        if it.part then return Split(it, 1) end
    end
    for _, it in ipairs(group.items) do
        if #post.slots >= MaxStacks() then break end
        -- only an item that's still where dBag last saw it, and free to move
        if ns.StillThere(it) then
            C_Container.PickupContainerItem(it[1], it[2])
            ClickSendMailItemButton(#post.slots + 1)
            if CursorHasItem() then ClearCursor() else post.slots[#post.slots + 1] = it end
        end
    end
    post.want = not post.noGold and group.gold or nil
    if #post.slots == 0 and #group.items == 0 then
        -- nothing left but gold that can't be paid: the rest has gone
        if not post.want then return Finish() end
    elseif #post.slots == 0 then
        -- items stay locked for a moment after coming off a letter
        if tries < 3 then return After(BETWEEN, function() Letter(tries + 1) end) end
        return Fail(L["the game wouldn't take the items that are left."])
    end
    post.subject = #post.slots == 0 and L["dBag: gold"] or L["dBag: %d stacks"]:format(#post.slots)
    -- filled in too, so the letter is ready if you need to press Send yourself
    if SendMailNameEditBox then SendMailNameEditBox:SetText(post.name) end
    if SendMailSubjectEditBox then SendMailSubjectEditBox:SetText(post.subject) end
    SetState("busy", L["Sending..."])
    After(SETTLE, function() Send(1) end)
end

-- Posts everything waiting for one alt. id: the group's id from ns.MailQueue
function ns.PostTo(id)
    if not mailOpen then print(TAG .. L["open a mailbox first."]) return end
    if InCombatLockdown() then print(TAG .. L["not in combat."]) return end
    if ns.MailBusy() then return end -- one at a time; the buttons are greyed out
    local group = FindGroup(id)
    if not group or group.none then return end
    if not group.known then
        print(TAG .. L["log in on %s once so dBag learns their surname. The game needs the full name."]:format(group.name))
        return
    end
    if ns.GoldSettle then ns.GoldSettle(id) end -- gold from a letter that was never answered: did it go?
    group = FindGroup(id)
    if not group then return Changed() end
    post = { id = id, name = group.name, sent = 0, cost = 0, gold = 0 }
    SetState("busy", L["Sending..."])
    -- Blizzard's Send Mail tab. Anything already on the letter goes back to
    -- your bags first, and stays locked for a moment, so the filling waits.
    if MailFrameTab2 and MailFrameTab2.Click then MailFrameTab2:Click() end
    if ClearSendMail then ClearSendMail() end
    After(SETTLE, Letter)
end

local function LetterWent()
    local marks = ns.Marks()
    local went = 0
    for _, it in ipairs(post.slots) do
        -- after your own press of Send, check it was this letter that went:
        -- an item still sitting free in its slot wasn't on it
        if post.state ~= "manual" or not ns.StillThere(it) then
            local key = it[1] .. ":" .. it[2]
            marks[key] = nil
            if ns.RequestSent then ns.RequestSent(key, it.count) end
            went = went + 1
        end
    end
    -- the gold went if your own gold dropped by it (after your own press of
    -- Send, it may have been another letter)
    local gold = post.golden
    if gold and post.state == "manual" and GetMoney() > post.had - gold then gold = nil end
    if went == 0 and not gold then return end
    if gold then
        post.gold, post.golden = post.gold + gold, nil
        post.noGold = true -- once a visit: what couldn't be paid waits for next time
        if ns.GoldSent then ns.GoldSent(post.id, gold) end
    end
    post.sent, post.cost = post.sent + went, post.cost + (post.price or 0)
    post.state, post.slots = "busy", {}
    After(BETWEEN, Letter)
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "MAIL_SEND_SUCCESS", "MAIL_FAILED", "UI_ERROR_MESSAGE",
    "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "BAG_UPDATE_DELAYED" }) do f:RegisterEvent(e) end
f:SetScript("OnEvent", function(_, event, a, b)
    if event == "MAIL_SHOW" then
        mailOpen = true
        if dbagDB and ns.Logic.OpensAt(dbagDB, "mail") and ns.ShowBags then ns.ShowBags() end
        if ns.Refresh then ns.Refresh() end
        if ns.Picking() then ns.RefreshPost() -- it's open already, beside your bags: add the Send now buttons
        elseif #ns.MailQueue() > 0 then ns.ShowPost() end
    elseif event == "MAIL_CLOSED" then
        if not mailOpen then return end -- the game can say this twice
        mailOpen, post = false, nil
        if ns.CheckRequests then ns.CheckRequests() end
        for k in pairs(results) do results[k] = nil end
        if ns.Picking() then ns.RefreshPost() else ns.HidePost() end
        if ns.Refresh then ns.Refresh() end
    elseif event == "BAG_UPDATE_DELAYED" then
        if mailOpen or (ns.Picking and ns.Picking()) then Changed() end
    elseif not post then
        return
    elseif event == "MAIL_SEND_SUCCESS" then
        if post.state == "waiting" then LetterWent()
        elseif post.state == "manual" then After(0.5, LetterWent) end -- let the bags catch up first
    elseif post.state ~= "waiting" then
        return
    elseif event == "MAIL_FAILED" then
        ClearSendMail() -- the items go back to your bags, still on the list
        if post.golden and ns.GoldBack then ns.GoldBack(post.id) end -- and the gold is still yours
        Fail(post.err or L["the game refused the letter."])
    elseif event == "UI_ERROR_MESSAGE" and type(b) == "string" then
        -- usually the reason a letter failed ("Cannot find mail recipient"),
        -- but not always followed by MAIL_FAILED
        post.err = b
        After(ERROR_WAIT, function() ClearSendMail(); Fail(post.err) end)
    elseif (event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN") and a == ADDON then
        manualOnly = true
        Manual(L["Press Send on the mail window"])
    end
end)
