-- dbag "Mail to Alt": items you put in the Mail section are sent, up to 12
-- a letter, at a mailbox: to the alt you click in the section's heading, or
-- with one Send button when settings name an alt to always send to. Uses Blizzard's own Send Mail frame, so postage and the usual
-- mail rules apply. Soulbound items can't be mailed and are skipped.

local ADDON, ns = ...
local L, Log, TAG = ns.L, ns.Log, ns.TAG
local C_Container, C_Timer = C_Container, C_Timer

local mailOpen, sending, sentCount, sentTo = false, false, 0, ""

function ns.MailOpen() return mailOpen end

local function Trim(v) return v and v:match("^%s*(.-)%s*$") or "" end

-- Your alts on this realm and faction, most recently mailed first
function ns.MailAlts()
    local r = UnitFactionGroup("player")
    return ns.Logic.MailAlts(ns.Characters and ns.Characters() or {}, ns.MyKey and ns.MyKey(), r, dbagDB.mailRecent)
end

function ns.SendMailBatch(to)
    if sending then return end
    to = Trim(to or dbagDB.mailTo)
    if not mailOpen then print(TAG .. L["open a mailbox first."]) return end
    if to == "" then print(TAG .. L["pick an alt in the Mail to Alt heading first."]) return end
    if to:lower() == UnitName("player"):lower() then print(TAG .. L["you can't mail yourself; choose another character."]) return end
    if InCombatLockdown() then return end
    local list = ns.GetMailList()
    if #list == 0 then return end
    if CursorHasItem() then ClearCursor() end

    -- Blizzard's Send Mail tab, emptied, then the items attached
    if MailFrameTab2 and MailFrameTab2.Click then MailFrameTab2:Click() end
    if ClearSendMail then ClearSendMail() end
    local max, n = ATTACHMENTS_MAX_SEND or 12, 0
    for i = 1, #list do
        if n >= max then break end
        -- only an item that's still where dBag last saw it (see ns.StillThere)
        if ns.StillThere(list[i]) then
            C_Container.PickupContainerItem(list[i][1], list[i][2])
            ClickSendMailItemButton(n + 1)
            if CursorHasItem() then ClearCursor() else n = n + 1 end
        end
    end
    if n == 0 then print(TAG .. L["couldn't attach those items."]) return end

    sending, sentCount, sentTo = true, n, to
    -- Fill in Blizzard's own To and Subject boxes, so the letter is ready even
    -- if the game won't let an addon send it (its Send button then finishes it)
    local subject = L["dBag: %d items"]:format(n)
    if SendMailNameEditBox then SendMailNameEditBox:SetText(to) end
    if SendMailSubjectEditBox then SendMailSubjectEditBox:SetText(subject) end
    -- Send straight away, inside your click: the game only lets mail be sent
    -- from a click, and a delay (as before) loses that
    local ok, err = pcall(SendMail, to, subject, "")
    if not ok then
        sending = false
        Log("ERROR", "SendMail failed: %s", tostring(err))
    end
    -- no reply from the game: the letter is filled in, so say how to finish it
    C_Timer.After(1.5, function()
        if sending and mailOpen then
            print(TAG .. L["the letter to %s is ready: press Send on the mail window to finish."]:format(to))
        end
    end)
    C_Timer.After(6, function() sending = false end) -- safety net
end

----------------------------------------------------------------------
-- The Mail to Alt heading: a Send button for a set alt, or a button per alt
----------------------------------------------------------------------
local NAME_GAP, MORE_W = 4, 22

local function NameTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    local sec = self:GetParent()
    if sec.queued > 0 then
        GameTooltip:SetText(L["Send %d items to %s"]:format(math.min(sec.queued, ATTACHMENTS_MAX_SEND or 12), self.name), 1, 1, 1)
        GameTooltip:AddLine(L["Up to 12 items a letter. Postage applies."], nil, nil, nil, true)
    else
        GameTooltip:SetText(self.name, 1, 1, 1)
        GameTooltip:AddLine(L["Put items in Mail to Alt to send them here."], nil, nil, nil, true)
    end
    GameTooltip:Show()
end

local function NameButton(sec, i)
    sec.alts = sec.alts or {}
    local b = sec.alts[i]
    if b then return b end
    b = CreateFrame("Button", nil, sec, "UIPanelButtonTemplate")
    b:SetHeight(18)
    b:SetMotionScriptsWhileDisabled(true)
    b:SetScript("OnClick", function(self) ns.SendMailBatch(self.name) end)
    b:SetScript("OnEnter", NameTip)
    b:SetScript("OnLeave", GameTooltip_Hide)
    sec.alts[i] = b
    return b
end

local function MoreButton(sec)
    if sec.more then return sec.more end
    local b = CreateFrame("Button", nil, sec, "UIPanelButtonTemplate")
    b:SetSize(MORE_W, 18)
    b:SetText("\194\187") -- the » sign
    b:SetMotionScriptsWhileDisabled(true)
    b:SetScript("OnClick", function(self)
        MenuUtil.CreateContextMenu(self, function(_, root)
            root:CreateTitle(L["Send to"])
            for _, name in ipairs(self.rest) do
                root:CreateButton(name, function() ns.SendMailBatch(name) end)
            end
        end)
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["More alts"], 1, 1, 1)
        GameTooltip:AddLine(table.concat(self.rest, ", "), nil, nil, nil, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    sec.more = b
    return b
end

local rest = {}
-- Called on every redraw of the Mail to Alt heading. width: the heading's width.
function ns.PaintMailHeader(sec, queued, isSnapshot, width)
    sec.queued = queued
    for _, b in ipairs(sec.alts or {}) do b:Hide() end
    if sec.more then sec.more:Hide() end
    local to = Trim(dbagDB.mailTo)
    local open = mailOpen and not isSnapshot
    sec.extra:ClearAllPoints()

    if to ~= "" then -- always to one alt: the single Send button
        sec.send:Show()
        sec.send:SetEnabled(open and queued > 0)
        sec.extra:SetPoint("RIGHT", sec.send, "LEFT", -8, 0)
        sec.extra:SetText(L["to %s"]:format(to))
        return
    end
    sec.send:Hide()
    sec.extra:SetPoint("RIGHT", sec.send, "RIGHT", -2, 0) -- the hidden Send button marks the heading's middle
    local names = open and ns.MailAlts() or {}
    if not open then sec.extra:SetText(isSnapshot and "" or L["pick an alt at a mailbox"]) return end
    if #names == 0 then sec.extra:SetText(L["no alts yet: add one in settings"]) return end
    sec.extra:SetText("")

    -- buttons from the right edge leftwards, stopping short of the title
    local widths = {}
    for i, name in ipairs(names) do
        local b = NameButton(sec, i)
        b:SetText(name)
        widths[i] = math.max(50, math.ceil(b:GetFontString():GetStringWidth()) + 20)
    end
    local left = 5 + 20 + 7 + sec.title:GetStringWidth() + 6 + sec.count:GetStringWidth() + 12
    local hasMenu = MenuUtil and MenuUtil.CreateContextMenu
    local n, overflow = ns.Logic.FitButtons(widths, width - left - 4, NAME_GAP, hasMenu and MORE_W or 0)
    local anchor, x = sec.send, 0
    if overflow and hasMenu then
        wipe(rest)
        for i = n + 1, #names do rest[#rest + 1] = names[i] end
        local m = MoreButton(sec)
        m.rest = rest
        m:SetEnabled(queued > 0)
        m:ClearAllPoints()
        m:SetPoint("RIGHT", sec.send, "RIGHT", 0, 0)
        m:Show()
        anchor, x = m, -NAME_GAP
    end
    for i = n, 1, -1 do -- placed right to left, so the most recent alt sits nearest the title
        local b = sec.alts[i]
        b:SetWidth(widths[i])
        b:ClearAllPoints()
        b:SetPoint("RIGHT", anchor, anchor == sec.send and "RIGHT" or "LEFT", x, 0)
        b:SetEnabled(queued > 0)
        b:Show()
        anchor, x = b, -NAME_GAP
    end
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "MAIL_SEND_SUCCESS", "MAIL_FAILED" }) do f:RegisterEvent(e) end
f:SetScript("OnEvent", function(_, event)
    if event == "MAIL_SHOW" then
        mailOpen = true
        if dbagDB and dbagDB.openAtVendor and ns.ShowBags then ns.ShowBags() end
        if ns.Refresh then ns.Refresh() end
    elseif event == "MAIL_CLOSED" then
        mailOpen, sending = false, false
        if ns.Refresh then ns.Refresh() end
    elseif event == "MAIL_SEND_SUCCESS" and sending then
        sending = false
        print(TAG .. L["sent %d items to %s."]:format(sentCount, sentTo))
        Log("INFO", "mailed %d items to %s", sentCount, sentTo)
        dbagDB.mailRecent = dbagDB.mailRecent or {}
        dbagDB.mailRecent[sentTo] = time()
        if ns.Refresh then ns.Refresh() end
    elseif event == "MAIL_FAILED" and sending then
        sending = false
        print(TAG .. L["the mail didn't send (not enough gold for postage, or the name is wrong?)."])
    end
end)
