-- dBag post for your alts. Items picked for an alt in the bags (MailPick.lua)
-- wait here until you're at a mailbox, then go out a letter at a time, 12
-- stacks a letter, when you press Send now for that alt (MailPost.lua).
--
-- Sending: fill Blizzard's Send Mail tab, wait a moment for the items to
-- register, send, wait for the game's answer, then the next letter. Sending
-- too soon after attaching, or straight from the "it went" event, is
-- ignored by the game. If the game won't let dBag send at all, the letter is
-- left filled in and you press Blizzard's Send yourself.

local ADDON, ns = ...
local L, Log, TAG, Logic = ns.L, ns.Log, ns.TAG, ns.Logic
local C_Container, C_Timer = C_Container, C_Timer

local SETTLE  = 0.3 -- for attached items to register
local BETWEEN = 1   -- after a letter goes, before starting the next
local ERROR_WAIT = 2 -- after an error message, in case the letter went anyway
local TIMEOUT = 10  -- no answer from the game

local mailOpen = false
local post            -- the alt being posted to now, or nil
local results = {}    -- this mailbox visit: group id -> { state, text }
local manualOnly = false -- the game has refused to let dBag send this session

function ns.MailOpen() return mailOpen end
function ns.MailBusy() return post ~= nil and post.state ~= "manual" end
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

-- Just their names, most recently mailed first (for the settings list)
function ns.MailAlts()
    return Logic.MailAlts(ns.Characters and ns.Characters() or {}, ns.MyKey and ns.MyKey(),
        UnitFactionGroup("player"), dbagDB.mailRecent)
end

-- Is this slot's item waiting to be posted? Returns the alt's key, or "" when
-- no alt has been picked for it, or nil.
function ns.MailWho(bag, slot, itemID)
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
                entries[#entries + 1] = { bag, slot, info.itemID, who = who, icon = info.iconFileID,
                    count = info.stackCount or 1, link = info.hyperlink }
            end
        end
    end
    return Logic.GroupMail(entries, ns.MailAltList(), dbagDB.mailTo)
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
    Log("WARN", "post to %s stopped: %s", post.name, why)
    print(TAG .. L["the post to %s stopped: %s"]:format(post.name, why))
    SetState("failed", why)
    post = nil
    Changed()
end

local function Attached()
    if not HasSendMailItem then return nil end -- can't tell
    local n = 0
    for i = 1, MaxStacks() do if HasSendMailItem(i) then n = n + 1 end end
    return n
end

local function Finish()
    local text = L["%d stacks posted"]:format(post.sent)
    if post.cost > 0 then text = text .. " " .. L["for %s"]:format(GetMoneyString(post.cost, true)) end
    print(TAG .. L["sent %d stacks to %s."]:format(post.sent, post.name))
    Log("INFO", "posted %d stacks to %s", post.sent, post.name)
    dbagDB.mailRecent = dbagDB.mailRecent or {}
    dbagDB.mailRecent[post.name] = time()
    SetState("sent", text)
    post = nil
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
    if have == 0 then return Fail(L["the items wouldn't go on the letter. Try again in a moment."]) end
    local price = GetSendMailPrice and GetSendMailPrice() or 0
    if price > GetMoney() then
        ClearSendMail()
        return Fail(L["not enough gold for the postage."])
    end
    post.price, post.err = price, nil
    if manualOnly or not SendMail then return Manual(L["Press Send on the mail window"]) end
    if SetSendMailMoney then SetSendMailMoney(0) end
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

local function Letter(tries)
    tries = tries or 1
    if not mailOpen then return end
    local group = FindGroup(post.id)
    if not group then return Finish() end
    post.slots = {}
    if CursorHasItem() then ClearCursor() end
    for _, it in ipairs(group.items) do
        if #post.slots >= MaxStacks() then break end
        -- only an item that's still where dBag last saw it, and free to move
        if ns.StillThere(it) then
            C_Container.PickupContainerItem(it[1], it[2])
            ClickSendMailItemButton(#post.slots + 1)
            if CursorHasItem() then ClearCursor() else post.slots[#post.slots + 1] = it end
        end
    end
    if #post.slots == 0 then
        -- items stay locked for a moment after coming off a letter
        if tries < 3 then return After(BETWEEN, function() Letter(tries + 1) end) end
        return Fail(L["the game wouldn't take the items that are left."])
    end
    post.subject = L["dBag: %d stacks"]:format(#post.slots)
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
    post = { id = id, name = group.name, sent = 0, cost = 0 }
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
            went = went + 1
        end
    end
    if went == 0 then return end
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
        if dbagDB and dbagDB.openAtVendor and ns.ShowBags then ns.ShowBags() end
        if ns.Refresh then ns.Refresh() end
        -- still picking? It opens when you press Done
        if ns.ShowPost and #ns.MailQueue() > 0 and not ns.Picking() then ns.ShowPost() end
    elseif event == "MAIL_CLOSED" then
        if not mailOpen then return end -- the game can say this twice
        mailOpen, post = false, nil
        for k in pairs(results) do results[k] = nil end
        if ns.HidePost and not ns.Picking() then ns.HidePost() end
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

----------------------------------------------------------------------
-- The Mail to Alt heading in the bags: how much is waiting, and a button
----------------------------------------------------------------------
-- width: how wide the section is. The button's name is cut to fit a narrow one.
function ns.PaintMailHeader(sec, isSnapshot, width)
    sec.send:SetShown(not isSnapshot)
    local room = (width or 0) - 50 - sec.title:GetStringWidth() - sec.count:GetStringWidth()
    local wide = room >= 120
    sec.send:SetText(wide and L["Send to alts"] or L["Send"])
    sec.send:SetWidth(wide and 116 or 78)
    sec.extra:SetText("")
end
function ns.MailHeaderClick()
    if mailOpen then ns.ShowPost() else ns.StartPicking() end
end
