-- dBag's settings pages as boxes of rows: the layout Dave picked for the shared
-- settings window on 30 Dec 2026, and OK'd for dBag on 31 Dec. It needs a dCore
-- with kit:Box. With an older one Settings.lua's pages are used instead, just as
-- they were in 1.8.0, and nothing in this file runs.
--
-- Each page builds itself at y and returns the y it ends at, so the window
-- knows whether to scroll. A page with `reset` gets "Reset this page" in the
-- window's footer (dCore asks first).

local _, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
local L, Logic = ns.L, ns.Logic
local P = ns.SettingsParts
local kit, TIPS, DB, Set, statuses = P.kit, P.TIPS, P.DB, P.Set, P.statuses
local W = dCore.SETTINGS_WIDTH
local IN = 11 -- how far a box's rows sit in from its edge
local LOUD = { 1, 0.7, 0.28 }

-- A line of small words under a box. tall: the room it keeps, however much it says
local function Note(page, y, text, tall)
    local f = kit:Words(page, "GameFontHighlightSmall", "muted", text or "")
    f:SetPoint("TOPLEFT", IN, y)
    f:SetWidth(W - 2 * IN)
    f:SetJustifyH("LEFT")
    f:SetSpacing(2)
    local muted = { 1, 1, 1 }
    local function Colour()
        local c = f.loud and LOUD or muted
        f:SetTextColor(c[1], c[2], c[3])
    end
    kit:OnPaint(function(t) muted = t.muted; Colour() end)
    function f:Say(words, loud) -- loud: something the player should notice
        self.loud = loud and true or false
        self:SetText(words or "")
        Colour()
    end
    return y - (tall or math.ceil(ns.TallestText(f))) - 12, f
end

local function Ask(text, detail, yes, go)
    if dCore.Ask then return dCore.Ask({ text = text, detail = detail, yes = yes, go = go }) end
    go()
end

local function Reset(page, after)
    return function()
        Logic.ResetPage(dbagDB, ns.DEFAULTS, page)
        if after then after() end
        ns.Refresh()
        P.RefreshAll()
    end
end

local Pages = {}

----------------------------------------------------------------------
-- General
----------------------------------------------------------------------
function Pages.General(page, y)
    local function At(place) return function() return Logic.OpensAt(dbagDB, place) end end
    local function SetAt(place) return function(v) Logic.SetOpensAt(dbagDB, place, v) end end
    local box = kit:Box(page, 0, y, { title = L["Open your bags at"] })
    box:Check({ label = L["Vendors"], get = At("vendor"), set = SetAt("vendor"),
        tip = L["Opens the bag window when you talk to a vendor, and closes it when you leave. With Auto-sell to Vendor on, your bags open at vendors anyway."] })
    box:Check({ label = L["The Auction House"], get = At("ah"), set = SetAt("ah"),
        tip = L["Opens the bag window with the Auction House, and closes it when you leave."] })
    box:Check({ label = L["Mailboxes"], get = At("mail"), set = SetAt("mail"),
        tip = L["Opens the bag window when you open a mailbox."] })
    box:Check({ label = L["The bank"], get = At("bank"), set = SetAt("bank"), off = function() return dbagDB.useBank end,
        hint = function()
            return dbagDB.useBank and L["Always, while the bank shows in dBag."] or L["Opens your bags beside Blizzard's bank window."]
        end,
        tip = L["While the bank shows in dBag, a banker always opens it. With Blizzard's bank window, tick this to open your bags beside it."] })
    y = box:Done()

    box = kit:Box(page, 0, y, { title = L["Bags"] })
    box:Check({ label = L["Close bags when placing a camp item"], hint = L["So the window isn't in the way while you place it."],
        get = DB("closeOnPlace"), set = Set("closeOnPlace"),
        tip = L["Using a sleeping bag, campfire, tent or crafting station from dBag closes the window, so it isn't in the way while you place it. (While placing, the game sends clicks to the world, even over windows.)"] })
    -- the bank only changes over on a reload: the row says so, with a button, once it's been changed
    local function NeedsReload() return P.BankAtLogin() ~= nil and dbagDB.useBank ~= P.BankAtLogin() end
    local _, row = box:Check({ label = L["Show the bank in dBag"],
        hint = function()
            if not NeedsReload() then return L["Turn off to use Blizzard's bank window. Needs a reload."] end
            return P.ReloadGame and L["Reload for this to take effect."] or L["Type /reload for this to take effect."]
        end,
        get = DB("useBank"), set = function(v) dbagDB.useBank = v end,
        tip = L["At a banker, the bank opens in this window. Turn off to use Blizzard's bank window. Needs a reload."] })
    if P.ReloadGame then
        local reload = kit:Button(row, { label = L["Reload now"], click = function() P.ReloadGame() end,
            tip = L["Reloads the game's windows. It takes a few seconds and you stay logged in."] })
        reload:SetPoint("RIGHT", -IN - 18 - 12, 0)
        reload:SetFrameLevel(row:GetFrameLevel() + 5) -- above the tick, which takes clicks anywhere on its row
        kit:OnRefresh(function() reload:SetShown(NeedsReload()) end)
        page.reload = reload
    end
    y = box:Done()

    box = kit:Box(page, 0, y, { title = L["Other"] })
    box:Check({ label = L["Show minimap button"], hint = L["Left-click opens your bags, right-click opens settings."],
        get = function() return not dbagDB.minimap.hide end, set = function(v) ns.SetMinimapShown(v) end,
        tip = TIPS[L["Show minimap button"]] })
    box:Check({ label = L["Debug messages in chat"], hint = L["For tracking down a problem. Leave off for normal play."],
        get = DB("debug"), set = function(v) dbagDB.debug = v end,
        tip = L["Prints errors and what dBag is doing. Leave off for normal play."] })
    return (box:Done())
end

----------------------------------------------------------------------
-- Bag window
----------------------------------------------------------------------
local function Percent(v) return math.floor(v * 100 + 0.5) .. "%" end

function Pages.Window(page, y)
    local function Again(fn) return function() fn(); P.RefreshAll() end end
    local box = kit:Box(page, 0, y, { title = L["Size"] })
    box:Slider({ label = L["Slot size"], tip = TIPS[L["Slot size"]], min = 28, max = 48, step = 1, format = tostring,
        get = DB("slotSize"), set = Set("slotSize") })
    box:Slider({ label = L["Category heading size"], tip = L["The text size of the category headings."], min = 10, max = 22, step = 1,
        format = tostring, get = DB("headerSize"), set = Set("headerSize") })
    box:Slider({ label = L["Window scale"], tip = TIPS[L["Window scale"]], min = 0.6, max = 1.25, step = 0.05, format = Percent,
        get = DB("scale"), set = Set("scale", ns.ApplyLook) })
    local function Suggested() return ns.WindowRecommendation and ns.WindowRecommendation() end
    box:Button({ label = L["Auto-size window"], button = L["Auto-size"], width = 90, tip = TIPS[L["Auto-size window"]],
        hint = function()
            local r = Suggested()
            return r and L["Suggested for your screen: slot size %d, %d%% scale"]:format(r.slotSize, math.floor(r.scale * 100 + 0.5))
                or L["Open your bags once for a suggested size."]
        end,
        off = function() return Suggested() == nil end, click = Again(function() ns.AutoSizeWindow() end) })
    box:Button({ label = L["Undo"], button = L["Undo"], width = 90, hint = L["Takes back the last Auto-size or Reset."],
        tip = TIPS[L["Undo"]], off = function() return not (ns.CanUndoWindow and ns.CanUndoWindow()) end,
        click = Again(function() ns.UndoWindow() end) })
    y = box:Done()

    -- the size really drawn, which can be smaller than the sliders say. Always
    -- there, and two lines tall, so nothing jumps about while a slider is dragged
    local note
    y, note = Note(page, y + 2, "", 26)
    local function SayFit()
        local cols, size, wanted
        if ns.ShownSize then cols, size, wanted = ns.ShownSize() end
        if not cols then return note:Say(L["Open your bags to see how this fits your screen."]) end
        local kind = Logic.FitNote(cols, size, wanted, dbagDB.slotSize)
        if not kind then
            return note:Say(L["Your bags fit the screen at this size."] .. " " .. L["%d slots wide, the same as your biggest bag."]:format(cols))
        end
        local shown
        if kind == "slots" then
            shown = L["Showing slot size %d so the window fits your screen."]:format(size) .. " " .. L["You chose %d."]:format(dbagDB.slotSize)
        elseif kind == "columns" then
            shown = L["Showing %d columns so the window fits your screen."]:format(cols) .. " " .. L["Your biggest bag has %d slots."]:format(wanted)
        else
            shown = L["Showing %d columns at slot size %d to fit your screen."]:format(cols, size) .. " " .. L["You chose %d."]:format(dbagDB.slotSize)
        end
        note:Say(shown .. " " .. ((dbagDB.view == "categories" and not dbagDB.hideEmpty)
            and L["To make room, lower the scale or hide empty categories."] or L["To make room, lower the scale."]), true)
    end
    statuses.Window = function() SayFit(); kit:Refresh() end -- the bags were redrawn: the buttons may have something to do now
    kit:OnRefresh(SayFit)
    page.note = note

    box = kit:Box(page, 0, y, { title = L["Look"] })
    box:Slider({ label = L["Background opacity"], tip = TIPS[L["Background opacity"]], min = 0.3, max = 1, step = 0.05, format = Percent,
        get = DB("bgAlpha"), set = Set("bgAlpha", ns.ApplyTheme) })
    box:Check({ label = L["Show the category sidebar"], hint = L["Lists your categories down the left of the bag."],
        get = DB("sidebar"), set = Set("sidebar"),
        tip = L["Lists every category with its colour dot and item count, down the left of the bag. Click one to show only that category."] })
    y = box:Done()

    box = kit:Box(page, 0, y, { title = L["Position"] })
    box:Check({ label = L["Lock window position"], hint = L["Stops the window being dragged by accident."],
        get = DB("locked"), set = Set("locked", ns.UpdateLockIcon), tip = TIPS[L["Lock window position"]] })
    return (box:Done())
end

----------------------------------------------------------------------
-- Item labels
----------------------------------------------------------------------
function Pages.Icons(page, y)
    local box = kit:Box(page, 0, y, { title = L["On gear"] })
    box:Check({ label = L["Show item level on gear"], hint = L["In the corner of armour and weapons."],
        get = DB("showIlvl"), set = Set("showIlvl"), tip = TIPS[L["Show item level on gear"]] })
    box:Check({ label = L["Show upgrade arrows"], hint = L["Marks gear with a higher item level than you're wearing."],
        get = DB("showUpgrade"), set = Set("showUpgrade"),
        tip = L["A green arrow on gear with a higher item level than what you're wearing in that slot."] })
    box:Check({ label = L["Show BoE label on unbound gear"], hint = L["Marks gear you could still sell or trade."],
        get = DB("showBoe"), set = Set("showBoe"), tip = TIPS[L["Show BoE label on unbound gear"]] })
    y = box:Done()
    box = kit:Box(page, 0, y, { title = L["On any item"] })
    box:Check({ label = L["Highlight new items"], hint = L["Hovering an item clears its glow."],
        get = DB("newGlow"), set = Set("newGlow"), tip = L["Blizzard's glow on items you just picked up. Hovering an item clears it."] })
    box:Check({ label = L["Show a coin on junk"], hint = L["Marks what Auto-sell will sell at your next vendor."],
        get = DB("junkCoin"), set = Set("junkCoin"),
        tip = L["A gold coin in the corner of everything in your Vendor category, while Auto-sell to Vendor is on. Locked items never get one."] })
    return (box:Done())
end

----------------------------------------------------------------------
-- Categories
----------------------------------------------------------------------
-- where the parts of a category's row sit, inside the box
local CAT_AT = { w = W - 2, grip = IN - 3, swatch = 30, icon = 56, name = 86, nameW = 250, tick = { "RIGHT", -IN + 1 } }

function Pages.Categories(page, y)
    -- the list is dBag's own, so the box is made to fit it by hand
    local box = kit:Box(page, 0, y, { title = L["Your categories"] })
    local _, list = P.CategoryList(box, 1, -29, CAT_AT)
    local tall = 29 + P.CAT_ROW * #ns.SECTIONS + 4
    box:SetHeight(tall)
    page.list = list
    y = y - tall - 6
    y = Note(page, y, L["Drag a row to reorder. Click the colour or the name to change it. Untick to hide a category: its items show in Miscellaneous."])

    box = kit:Box(page, 0, y, { title = L["Layout"] })
    box:Check({ label = L["Hide empty categories"], hint = L["They come back while you hold an item, so you can drop it in."],
        get = DB("hideEmpty"), set = Set("hideEmpty"),
        tip = L["To move an item into a hidden category, drop it on the category's name in the sidebar. With the sidebar off, empty categories appear while you hold an item."] })
    box:Check({ label = L["Show empty slots after each category"], hint = L["Fills each category's row, so the categories line up."],
        get = DB("showEmptySlots"), set = Set("showEmptySlots"), tip = L["Fills each category's row with empty slots, so the categories line up."] })
    y = box:Done()

    box = kit:Box(page, 0, y, { title = L["Start again"] })
    box:Button({ label = L["Reset categories"], button = L["Reset"], width = 90,
        hint = L["Colours, names, order and hidden ones, back to how dBag came."],
        tip = L["Puts every category's colour, name, order and visibility back to how dBag came."],
        click = function()
            Ask(L["Put every category's colour, name, order and visibility back to normal?"], L["Your items stay where they are."],
                L["Reset"], P.ResetCategories)
        end })
    box:Button({ label = L["Reset manual sorting"], button = L["Reset"], width = 90,
        hint = L["Sends every item you've moved by hand back to its usual category."], tip = TIPS[L["Reset manual sorting"]],
        click = function()
            Ask(L["Put every item you've moved into a category back to automatic sorting?"], L["Your categories stay as they are."],
                L["Reset"], P.ResetSorting)
        end })
    return (box:Done())
end

----------------------------------------------------------------------
-- Vendors (was "Selling and locking" until auto-repair joined it)
----------------------------------------------------------------------
function Pages.Vendor(page, y)
    local box = kit:Box(page, 0, y, { title = L["At a vendor"] })
    box:Check({ label = L["Auto-repair"], hint = L["Repairs all your gear at any vendor who can, and says in chat what it cost."],
        get = DB("autoRepair"), set = Set("autoRepair"),
        tip = L["When ticked, repairs all your gear with your own gold as you open a vendor who can repair, after any Auto-sell. If you can't afford it, nothing is repaired and chat says so. (Other addons may have their own auto-repair.)"] })
    box:Check({ label = L["Auto-sell to Vendor"], hint = L["Sells everything in Vendor as you open a vendor: grey junk and anything you put there."],
        get = DB("autoSell"), set = function(v) dbagDB.autoSell = v; ns.Refresh() end,
        tip = L["When ticked, sells your whole Vendor category as you open a vendor. Grey junk goes first and gear last, because the vendor's Buyback tab only keeps your latest 12 sales. When unticked, dBag sells nothing until you press Sell. (Other addons may have their own junk selling.)"] })
    y = box:Done()

    box = kit:Box(page, 0, y, { title = L["Gear that goes to Vendor by itself"] })
    local qualities = { { value = -1, text = L["Off"] } }
    for q = 0, 3 do
        local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
        local name = _G["ITEM_QUALITY" .. q .. "_DESC"] or tostring(q)
        qualities[#qualities + 1] = { value = q, text = (c and c.hex or "") .. name .. (c and "|r" or "") .. L[" or lower"] }
    end
    box:Dropdown({ label = L["This quality"], tip = TIPS[L["This quality"]], options = qualities,
        get = DB("vendorGearQuality"), set = function(v) dbagDB.vendorGearQuality = v; ns.Refresh() end })
    -- just the number: a row has no room for "below 30" beside its slider
    box:Slider({ label = L["Below item level"], tip = TIPS[L["Below item level"]], min = 0, max = 60, step = 1,
        format = function(v) return v == 0 and L["Off"] or tostring(v) end,
        get = DB("vendorGearIlvl"), set = function(v) dbagDB.vendorGearIlvl = v; ns.Refresh() end })
    y = box:Done()

    -- what the rules pick out right now, before anything is sold. Two lines of room, always
    local note
    y, note = Note(page, y + 2, "", 26)
    local function SayMatches()
        if not (dbagDB.vendorGearQuality >= 0 or dbagDB.vendorGearIlvl > 0) then
            return note:Say(L["Gear that fits either rule goes to Vendor. Anything you've moved by hand or locked stays put."])
        end
        local names = ns.VendorMatches and ns.VendorMatches() or {}
        if #names == 0 then return note:Say(L["Nothing in your bags matches."]) end
        local line, more = Logic.NamesLine(names)
        local said = (#names == 1 and L["1 item in your bags matches"] or L["%d items in your bags match"]:format(#names)) .. ": "
            .. (more > 0 and L["%s and %d more"]:format(line, more) or line) .. ". "
        if dbagDB.catHidden.vendor then
            note:Say(said .. L["The Vendor category is hidden, so they won't be sold."])
        elseif dbagDB.autoSell then
            note:Say(said .. (#names == 1 and L["Auto-sell is on, so this sells at your next vendor."]
                or L["Auto-sell is on, so these sell at your next vendor."]), true)
        else
            note:Say(said .. L["In Vendor until you press Sell."])
        end
    end
    statuses.Vendor = SayMatches
    kit:OnRefresh(SayMatches)
    page.note = note

    -- locked items: the list is dBag's own, so its box is made to fit by hand
    local count, unlockAll = 0, nil
    box = kit:Box(page, 0, y, { title = L["Locked items"] })
    local _, list = P.LockList(box, 5, -29, W - 10, function(n)
        count = n
        if unlockAll then kit:Enable(unlockAll, n > 0) end
    end)
    list:SetBackdropColor(0, 0, 0, 0)
    kit:OnPaint(function() list:SetBackdropBorderColor(0, 0, 0, 0) end) -- the box round it is edge enough
    local tall = 29 + P.LOCK_H + 5
    box:SetHeight(tall)
    page.locked = list
    y = y - tall - 6
    box = kit:Box(page, 0, y)
    box:Button({ label = L["Lock more items"], button = L["Choose items"], width = 110,
        hint = function()
            local click = Logic.ClickText(dbagDB.keys, "keep")
            return click and L["Opens your bags so you can click the items to lock. Or %s an item."]:format(click)
                or L["Opens your bags so you can click the items to lock."]
        end,
        tip = L["Opens your bags so you can click the items to lock."],
        click = function()
            ns.StartLocking()
            if ns.Locking() then dCore.CloseSettings() end -- out of the way; Done brings it back
        end })
    unlockAll = box:Button({ label = L["Unlock all"], button = L["Unlock all"], width = 110, hint = L["dBag can sell and mail them again."],
        tip = L["Unlocks everything in this list."], off = function() return count == 0 end,
        click = function()
            Ask(L["Unlock every item on this character?"], L["dBag can sell and mail them again."], L["Unlock all"], function() ns.UnlockAll() end)
        end })
    y = box:Done()
    return Note(page, y + 2, L["dBag never sells or mails a locked item. This character only."])
end

----------------------------------------------------------------------
-- Mail and alts
----------------------------------------------------------------------
function Pages.Characters(page, y)
    local box = kit:Box(page, 0, y, { title = L["Mail to Alt"] })
    -- ask each time (a button per alt at the mailbox), or always one alt
    local options = {}
    local function Fill()
        wipe(options)
        options[1] = { value = "", text = L["Ask each time"] }
        local seen = {}
        for _, name in ipairs(ns.MailAlts and ns.MailAlts() or {}) do
            options[#options + 1] = { value = name, text = name }; seen[name] = true
        end
        local typed = dbagDB.mailTo or ""
        if typed ~= "" and not seen[typed] then options[#options + 1] = { value = typed, text = typed } end
    end
    Fill()
    kit:OnRefresh(Fill) -- before the dropdown's own
    box:Dropdown({ label = L["Mail to Alt sends to"], hint = L["For items you haven't picked an alt for."], tip = TIPS[L["Mail to Alt sends to"]],
        options = options, get = function() return dbagDB.mailTo or "" end, set = function(v) dbagDB.mailTo = v; ns.Refresh() end })
    local row = box:Row({ label = L["Or type a name"], hint = L["Press Enter to save."] }, 190)
    local name = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
    name:SetSize(182, 20)
    name:SetAutoFocus(false)
    name:SetMaxLetters(48)
    name:SetPoint("RIGHT", -IN - 2, 0)
    name:SetScript("OnEnterPressed", function(self)
        local v = (self:GetText() or ""):match("^%s*(.-)%s*$")
        self:ClearFocus()
        if v == "" then return end
        dbagDB.mailTo = v
        self:SetText("")
        kit:Refresh()
        ns.Refresh()
    end)
    -- Only Enter saves. Clicking away drops what was typed: half a name could
    -- be a real player, and the letter would go to them.
    name:SetScript("OnEditFocusLost", function(self) self:SetText("") end)
    name:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    P.AddTip(name, L["Or type a name"], L["Type the whole name, then press Enter to save it. For an alt dBag hasn't seen yet: log in on them once with dBag and they'll be in the list."])
    page.typed = name
    y = box:Done()

    box = kit:Box(page, 0, y, { title = L["Your characters"] })
    box:Check({ label = L["Item counts from your characters in tooltips"], hint = L["Shows how many each character has in bags, bank and equipped."],
        get = DB("showCounts"), set = Set("showCounts"),
        tip = L["Shows how many of an item each of your characters on this realm has, in bags, bank and equipped. A character is added the first time you log in on them with dBag. Hover your gold in dBag's footer for gold on every character."] })
    return (box:Done())
end

----------------------------------------------------------------------
-- Click shortcuts
----------------------------------------------------------------------
function Pages.Shortcuts(page, y)
    local clash
    local options = {}
    for _, c in ipairs(Logic.CLICKS) do options[#options + 1] = { value = c.id, text = L[c.text] } end
    local names = { ah = L["Move to Auction House"], vendor = L["Move to Vendor"], mail = L["Move to Mail to Alt"], keep = L["Lock or unlock"] }
    local box = kit:Box(page, 0, y, { title = L["Clicks on an item"] })
    -- picking a click that's in use turns the other action off, so two never share one
    for _, action in ipairs(Logic.SHORTCUTS) do
        box:Dropdown({ label = names[action], tip = TIPS[names[action]], options = options,
            get = function() return dbagDB.keys[action] end,
            set = function(v)
                local bumped = Logic.SetShortcut(dbagDB.keys, action, v)
                clash:Say(bumped and L["%s now does %s, so %s is off."]:format(L[Logic.CLICK_BY_ID[v].text], names[action], names[bumped]) or "", true)
                ns.Refresh()
            end })
    end
    y = box:Done()
    y, clash = Note(page, y + 2, "", 12) -- a line's room for a clash to be pointed out
    page:HookScript("OnHide", function() clash:Say("") end) -- old news next time
    page.clash = clash
    return Note(page, y, L["Click the same way again to undo."] .. "\n" .. L["Paused while the Auction House is open."]
        .. "\n" .. L["Shift+click stays free for linking and splitting stacks."])
end

----------------------------------------------------------------------
-- Ammo: classes with a bow or a gun only
----------------------------------------------------------------------
function Pages.Ammo(page, y)
    local box
    if P.IsHunter() then
        box = kit:Box(page, 0, y, { title = L["Low ammo"] })
        box:Slider({ label = L["Low ammo warning"], hint = L["Warns you when your ammo drops below this."],
            tip = TIPS[L["Low ammo warning"]], min = 0, max = 1000, step = 50,
            format = function(v) return v == 0 and L["Off"] or tostring(v) end, get = DB("ammoWarn"), set = Set("ammoWarn") })
        box:Button({ label = L["Test warning"], button = L["Test"], width = 90, hint = L["Shows the warning now, with its sound."],
            tip = L["Shows the low ammo warning now, with its sound, so you know what to look out for."],
            click = function() ns.TestAmmoWarning() end })
        y = box:Done()
    end
    box = kit:Box(page, 0, y, { title = L["Restock"] })
    box:Check({ label = L["Buy ammo at vendors"], hint = L["Tops you up at any vendor who sells your ammo."],
        get = DB("ammoBuy"), set = function(v) dbagDB.ammoBuy = v end,
        tip = L["Tops you up whenever you talk to a vendor who sells your ammo. Says in chat what it bought."] })
    -- only ammo this game has: Classic's vendor ammo that exists here, plus any
    -- you've seen on sale. Rebuilt each time settings open.
    local ammo = {}
    local function Fill()
        wipe(ammo)
        ammo[1] = { value = "current", text = L["What I'm using now"] }
        local group -- grouped: Arrows, then Bullets (the list comes sorted that way)
        for _, a in ipairs(ns.AmmoChoices()) do
            if a.kind ~= group then
                group = a.kind
                ammo[#ammo + 1] = { header = a.kind == "arrow" and L["Arrows"] or L["Bullets"] }
            end
            ammo[#ammo + 1] = { value = a.id, text = L["%s (level %d)"]:format(a.name, a.level) }
        end
    end
    Fill()
    kit:OnRefresh(Fill) -- before the dropdown's own
    local function NotBuying() return not dbagDB.ammoBuy end -- greyed out until "Buy ammo at vendors" is ticked
    local buy = box:Dropdown({ label = L["Ammo to buy"], tip = TIPS[L["Ammo to buy"]], options = ammo, off = NotBuying,
        get = DB("ammoBuyID"), set = Set("ammoBuyID") })
    local keep = { { value = "fill", text = L["Fill my quiver / pouch"] } }
    for _, n in ipairs({ 1000, 2000, 3000, 4000 }) do
        keep[#keep + 1] = { value = n, text = BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) }
    end
    local kept = box:Dropdown({ label = L["Keep"], tip = TIPS[L["Keep"]], options = keep, off = NotBuying,
        get = DB("ammoKeep"), set = Set("ammoKeep") })
    kit:OnRefresh(function()
        kit:Enable(buy, dbagDB.ammoBuy)
        kit:Enable(kept, dbagDB.ammoBuy)
    end)
    return (box:Done())
end

----------------------------------------------------------------------
-- The pages, in the order listed down the left. The ids are the ones the
-- older pages have, so the window reopens on the page you left.
----------------------------------------------------------------------
local LIST = {
    { id = "General", name = L["General"], reset = Reset("General", function() ns.SetMinimapShown(true) end) },
    { id = "Window", name = L["Bag window"], reset = function()
        ns.ResetWindow()
        dbagDB.sidebar = ns.DEFAULTS.sidebar
        ns.Refresh()
        P.RefreshAll()
    end },
    { id = "Icons", name = L["Item labels"], reset = Reset("Icons") },
    { id = "Categories", name = L["Categories"] }, -- it has its own two resets, which say what each puts back
    { id = "Vendor", name = L["Vendors"], reset = Reset("Vendor") }, -- the rules only: locked items stay locked
    { id = "Characters", name = L["Mail and alts"], reset = Reset("Characters") },
    { id = "Shortcuts", name = L["Click shortcuts"], reset = Reset("Shortcuts") },
    { id = "Ammo", name = L["Ammo"], ammoOnly = true, reset = Reset("Ammo") },
}

function ns.BoxPages()
    local out = {}
    for _, def in ipairs(LIST) do
        if not def.ammoOnly or P.UsesAmmo() then
            out[#out + 1] = { id = def.id, name = def.name, reset = def.reset, build = function(page, y) return Pages[def.id](page, y) end }
        end
    end
    return out
end
