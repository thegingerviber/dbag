-- dbag "Mail to Alt": items you put in the Mail section are sent to the alt
-- named in settings, up to 12 per click of the section's Send button, at a
-- mailbox. Uses Blizzard's own Send Mail frame, so postage and the usual
-- mail rules apply. Soulbound items can't be mailed and are skipped.

local ADDON, ns = ...
local L, Log, TAG = ns.L, ns.Log, ns.TAG
local C_Container, C_Timer = C_Container, C_Timer

local mailOpen, sending, sentCount = false, false, 0

function ns.MailOpen() return mailOpen end

function ns.SendMailBatch()
    if sending then return end
    local to = dbagDB.mailTo and dbagDB.mailTo:match("^%s*(.-)%s*$") or ""
    if not mailOpen then print(TAG .. L["open a mailbox first."]) return end
    if to == "" then print(TAG .. L["choose the alt to send to in dBag's settings first."]) return end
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

    sending, sentCount = true, n
    C_Timer.After(0.3, function()
        local ok, err = pcall(SendMail, to, L["dBag: %d items"]:format(n), "")
        if not ok then
            sending = false
            Log("ERROR", "SendMail failed: %s", tostring(err))
            print(TAG .. L["sending failed. See /dbag report."])
        end
    end)
    C_Timer.After(6, function() sending = false end) -- safety net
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
        print(TAG .. L["sent %d items to %s."]:format(sentCount, dbagDB.mailTo))
        Log("INFO", "mailed %d items to %s", sentCount, dbagDB.mailTo)
        if ns.Refresh then ns.Refresh() end
    elseif event == "MAIL_FAILED" and sending then
        sending = false
        print(TAG .. L["the mail didn't send (not enough gold for postage, or the name is wrong?)."])
    end
end)
