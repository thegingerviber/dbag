-- Every dBag file loaded together, in the .toc's order, and the bag window
-- opened, in a stand-in where any frame method works. It can't check how
-- things look, but it catches code that would stop with an error.
local forever = require("tests.forever")
local helper = require("tests.helper")
local CLOTH, SWORD = 2589, 2488

local split -- can the game split stacks?
local SCREEN = { w = 1365, h = 768 }
local worn -- the bags of the last game loaded
local function Load(extra, onlyOne, more)
    local items = { [CLOTH] = { classID = 7, name = "Linen Cloth", stack = 20 }, [SWORD] = { classID = 2, name = "Sword" } }
    worn = { [0] = { size = 16, items = { { CLOTH, 20 }, { SWORD, 1, bound = true }, { CLOTH, 5 } } } }
    local game = forever.Game({ guid = "Player-1-ME", surname = "Smith", sendMail = true, split = split, items = items, bags = worn })
    local env = game.env
    env.dbagInventory = { ["Alt-Forever#1"] = { name = "Alt", surname = "One", class = "DRUID", faction = "Alliance", bags = {}, bank = {}, equipped = {} },
        -- never logged in with this version, so no surname yet
        ["New-Forever#2"] = not onlyOne and { name = "New", class = "WARRIOR", faction = "Alliance", bags = {}, bank = {}, equipped = {} } or nil }
    for i, who in ipairs(more or {}) do
        env.dbagInventory["More-Forever#" .. i] = { name = who[1], surname = "Alt", class = who[2], faction = "Alliance", bags = {}, bank = {}, equipped = {} }
    end
    -- the rest of what the files touch while drawing
    local Frame = forever.FakeFrame
    local create = env.CreateFrame
    env.CreateFrame = function(...) -- parts a template may or may not have: here it doesn't
        local f = create(...)
        for _, k in ipairs({ "Instructions", "CloseButton", "NineSlice", "TitleContainer", "PortraitContainer",
            "NewItemTexture", "BattlepayItemTexture", "Cooldown", "Bg", "TopTileStreaks", "Fit", "Low", "High", "Text",
            "SetTitle", "SetPortraitToAsset", "Left", "Right", "Middle" }) do rawset(f, k, false) end
        local name = select(2, ...)
        rawset(f, "GetName", function() return name or "" end)
        return f
    end
    env.UnitClass = function() return "Hunter", "HUNTER" end
    local function noop() end
    local plain = { GetTime = env.GetTime, debugprofilestop = function() return 0 end, date = os.date, hooksecurefunc = noop,
        UISpecialFrames = {}, SlashCmdList = {}, StaticPopupDialogs = {}, UIParent = Frame(), Minimap = Frame(),
        GameTooltip = Frame(), ItemRefTooltip = Frame(), GameTooltip_Hide = noop, PlaySound = noop, SOUNDKIT = {},
        CreateColor = noop, SetItemButtonDesaturated = noop, GetInventoryItemLink = noop, GetInventoryItemTexture = noop,
        GetCursorInfo = noop, geterrorhandler = noop, BreakUpLargeNumbers = tostring, GetLocale = function() return "enUS" end,
        GetBuildInfo = function() return "1.60.2", "", "", 16001 end, MailFrame = Frame() }
    for k, v in pairs(plain) do env[k] = v end
    env.C_Item.GetDetailedItemLevelInfo = function() return 1 end
    env.C_Item.GetItemQualityColor = function() return 1, 1, 1 end
    env.C_Item.IsUsableItem = function() return true end
    env.C_Container.GetContainerItemCooldown = function() return 0, 0, 0 end
    env.C_Container.GetContainerItemQuestInfo = noop
    env.C_Container.GetBagName = noop
    env.C_Container.GetContainerItemID = noop
    env.C_Timer.NewTimer = noop
    for _, style in ipairs({ "GameFontDisableSmall", "GameFontHighlight", "GameFontHighlightLarge", "GameFontHighlightSmall",
        "GameFontNormal", "GameFontNormalLarge", "GameFontNormalSmall", "NumberFontNormal", "NumberFontNormalSmall" }) do
        env[style] = { GetFont = function() return "game.ttf", 12, "" end }
    end
    rawset(env.UIParent, "GetWidth", function() return SCREEN.w end)
    rawset(env.UIParent, "GetHeight", function() return SCREEN.h end)
    for k, v in pairs(extra or {}) do env[k] = v end
    local ns, errors = {}, {}
    -- the dCore addon, which the game loads first
    helper.LoadDCore(env, extra and extra.OLD_DCORE)
    for line in io.lines("dbag.toc") do
        local file = line:match("^(%w+%.lua)")
        if file then
            local chunk = assert(loadfile(file))
            setfenv(chunk, env)
            chunk("dbag", ns)
            if file == "Init.lua" then
                ns.VERSION = extra and extra.VERSION or "test"
                ns.SafeCall = function(label, fn, ...)
                    local ok, a, b, c = pcall(fn, ...)
                    if not ok then errors[#errors + 1] = label .. ": " .. tostring(a) return nil end
                    return a, b, c
                end
            end
        end
    end
    function game.Event(...) for _, f in ipairs({ unpack(game.frames) }) do f:Fire(...) end end
    game.Event("ADDON_LOADED", "dbag")
    game.Event("PLAYER_LOGIN")
    return game, ns, errors
end

-- Chooses the alt in the Send to alts window
local function Choose(game)
    for _, f in ipairs({ unpack(game.frames) }) do
        if f.first and f:IsShown() and f.alt == "Alt-Forever#1" then f:Click() end
    end
    game.RunTimers()
end

local function Window(game) for _, f in ipairs(game.frames) do if f.done and f.holder then return f end end end
-- An alt's pouch in the window
local function AltRow(game, key)
    for _, f in ipairs(game.frames) do if f.send and f.items and f.alt == key and f:IsShown() then return f end end
end
local function ClickItem(game, slot)
    for _, f in ipairs(game.frames) do if f.dim and f.slot == slot then f:Click() end end
    game.RunTimers()
end

describe("the bag window with everything loaded", function()
    it("opens the pouch of the alt you're picking for, and closes the others", function()
        local game, ns, errors = Load()
        ns.ShowBags(); ns.StartPicking(); game.RunTimers()
        local one, two = AltRow(game, "Alt-Forever#1"), AltRow(game, "New-Forever#2")
        assert.is_true(one.shut:IsShown()); assert.is_true(two.shut:IsShown())
        one:Click()
        assert.equal("Alt-Forever#1", ns.PickingFor().key)
        assert.is_true(one.flap:IsShown()); assert.is_false(one.shut:IsShown()); assert.is_true(one.line:IsShown())
        assert.is_truthy(one.info:GetText():find("Now click items", 1, true)); assert.is_false(one.send:IsShown())
        assert.is_true(two.shut:IsShown())
        game.RunTimers()
        ClickItem(game, 3)
        assert.is_true(Window(game).done:IsShown())
        assert.is_false(one.info:IsShown()); assert.equal(1, one.count:GetText()); assert.is_true(one.items[1]:IsShown())
        two:Click()
        assert.is_true(two.flap:IsShown()); assert.is_true(one.shut:IsShown()); assert.is_false(one.items[1]:IsShown())
        assert.equal(1, one.count:GetText())
        assert.same({}, errors)
    end)

    it("closes an open pouch when you click it again, and keeps what's in it", function()
        local game, ns, errors = Load()
        ns.ShowBags(); ns.StartPicking(); Choose(game); ClickItem(game, 3)
        local one = AltRow(game, "Alt-Forever#1")
        assert.is_true(one.hang:IsShown()) -- the strap stays on
        one:Click(); game.RunTimers()
        assert.is_true(ns.Picking()); assert.is_nil(ns.PickingFor())
        assert.is_true(one.shut:IsShown()); assert.is_false(one.flap:IsShown()); assert.is_false(one.hang:IsShown())
        assert.equal(1, one.count:GetText()); assert.equal("Alt-Forever#1", ns.MailWho(0, 3, CLOTH))
        ClickItem(game, 1); assert.is_nil(ns.MailWho(0, 1, CLOTH)) -- nobody's chosen now
        one:Click(); assert.is_true(one.flap:IsShown())
        one:Click(); game.RunTimers()
        -- at a mailbox they start open; the first click picks for them, the next closes it
        game.Event("MAIL_SHOW"); game.RunTimers()
        assert.is_true(one.flap:IsShown()); assert.is_true(one.send:IsShown())
        one:Click(); assert.is_true(one.flap:IsShown()); assert.equal("Alt-Forever#1", ns.PickingFor().key)
        one:Click(); game.RunTimers()
        assert.is_true(one.shut:IsShown()); assert.is_false(one.send:IsShown())
        one:Click(); assert.is_true(one.send:IsShown())
        assert.same({}, errors)
    end)

    it("shows Send now as soon as a mailbox opens, and lets you keep picking", function()
        local game, ns, errors = Load()
        ns.ShowBags(); ns.StartPicking(); Choose(game); ClickItem(game, 3)
        local row = AltRow(game, "Alt-Forever#1")
        assert.is_false(row.send:IsShown())
        game.Event("MAIL_SHOW"); game.RunTimers()
        assert.is_true(ns.Picking()); assert.is_true(row.send:IsShown())
        row.send:Click()
        ClickItem(game, 1) -- a letter's on its way: the list holds still
        assert.is_nil(ns.MailWho(0, 1, CLOTH))
        game.RunTimers(); game.LetterGoes(); game.RunTimers(); game.RunTimers()
        ClickItem(game, 1)
        assert.equal("Alt-Forever#1", ns.MailWho(0, 1, CLOTH))
        game.Event("MAIL_CLOSED"); game.RunTimers()
        assert.is_true(ns.Picking()); assert.is_false(AltRow(game, "Alt-Forever#1").send:IsShown())
        assert.same({}, errors)
    end)

    it("clicking an alt on the mailbox list picks for them", function()
        local game, ns, errors = Load()
        ns.ShowBags(); ns.StartPicking(); Choose(game); ClickItem(game, 3); ns.DonePicking()
        game.Event("MAIL_SHOW"); game.RunTimers()
        assert.is_false(ns.Picking())
        AltRow(game, "Alt-Forever#1"):Click()
        assert.is_true(ns.Picking()); assert.equal("Alt-Forever#1", ns.PickingFor().key)
        assert.same({}, errors)
    end)

    it("says on the first list who can't be posted to yet", function()
        local game, ns, errors = Load()
        ns.ShowBags(); ns.StartPicking(); game.RunTimers()
        local said = {}
        for _, f in ipairs(game.frames) do
            if f.first and f.alt and f:IsShown() then said[f.alt] = f.last:GetText() end
        end
        assert.equal("One", said["Alt-Forever#1"]) -- the surname
        assert.is_truthy(said["New-Forever#2"]:find("Log in once first", 1, true))
        assert.same({}, errors)
    end)

    it("with a lot of alts: a search box, and recently used ones first", function()
        local more = {}
        for i = 1, 9 do more[i] = { "Zed" .. i, i == 5 and "MAGE" or "ROGUE" } end
        local game, ns, errors = Load(nil, nil, more)
        game.env.dbagDB.mailRecent = { ["Zed7 Alt"] = 20, ["Zed3 Alt"] = 30 }
        ns.ShowBags(); ns.StartPicking(); game.RunTimers()
        local window = Window(game)
        local function Shown()
            local out = {}
            for _, f in ipairs(game.frames) do if f.first and f:IsShown() then out[#out + 1] = f.name end end
            return out
        end
        assert.is_true(window.searchBox:IsShown())
        -- a few to start with, and the next one peeping out: pressing either shows them all
        assert.equal(3, #Shown()); assert.is_true(window.more:IsShown()); assert.is_true(window.fade:IsShown())
        assert.equal("Show 9 more", window.more.text:GetText())
        for _, f in ipairs(game.frames) do if f.peek and f:IsShown() then f:Click() break end end
        assert.is_false(window.more:IsShown()); assert.is_nil(ns.PickingFor())
        assert.equal(11, #Shown())
        assert.equal("Zed3 Alt", Shown()[1]); assert.equal("Zed7 Alt", Shown()[2]); assert.equal("Alt One", Shown()[3])
        local function Type(text) window.search:SetText(text); window.search:GetScript("OnTextChanged")(window.search) end
        Type("mage"); assert.same({ "Zed5 Alt" }, Shown())
        Type("nobody"); assert.same({}, Shown()); assert.is_true(window.empty:IsShown())
        Type("zed3"); AltRow(game, "More-Forever#3"):Click()
        assert.is_true(AltRow(game, "More-Forever#3").flap:IsShown())
        Type(""); assert.equal(11, #Shown()); assert.equal("Zed3 Alt", Shown()[1])
        local function Heads()
            local out = {}
            for _, r in ipairs(window.heads) do if r:IsShown() then out[#out + 1] = r:GetText() end end
            return out
        end
        assert.same({ "Recently used", "Everyone else" }, Heads())
        -- at a mailbox, the ones to send come first, and the window never changes size
        local tall = window:GetHeight()
        AltRow(game, "New-Forever#2"):Click(); ClickItem(game, 3)
        game.Event("MAIL_SHOW"); game.RunTimers()
        assert.equal("New", Shown()[1]:match("^%S+"))
        assert.same({ "Ready to send", "Recently used", "Everyone else" }, Heads())
        assert.equal(tall, window:GetHeight())
        assert.same({}, errors)
    end)

    it("says why the list is empty when your alts are all on the other faction", function()
        local game, ns, errors = Load()
        ns.ShowBags(); ns.StartPicking(); game.RunTimers()
        assert.is_false(Window(game).empty:IsShown()); ns.StopPicking()
        for key, rec in pairs(game.env.dbagInventory) do if key ~= ns.MyKey() then rec.faction = "Horde" end end
        ns.StartPicking(); game.RunTimers()
        assert.is_true(Window(game).empty:IsShown())
        assert.is_truthy(Window(game).empty:GetText():find("Your other characters are Horde", 1, true))
        assert.same({}, errors)
    end)

    it("drags the scroll bar the way the mouse goes, and jumps to a click", function()
        local x, y, down = 0, 0, false
        local _, ns = Load({ GetCursorPosition = function() return x, y end, IsMouseButtonDown = function() return down end })
        local scroll = ns.SlimScroll(nil)
        local bar = scroll.bar
        for _, f in ipairs({ scroll, bar }) do rawset(f, "GetHeight", function() return 200 end) end
        rawset(bar, "GetTop", function() return 500 end)
        scroll:GetScript("OnScrollRangeChanged")(scroll, nil, 200) -- half shows: a thumb of 100, with 100 to go
        assert.is_true(bar:IsShown()); assert.equal(0, bar:GetValue())
        y, down = 450, true; bar:GetScript("OnMouseDown")(bar, "LeftButton")
        assert.equal(0, bar:GetValue()) -- taking hold of it doesn't move it
        y = 420; bar:GetScript("OnUpdate")(bar); assert.equal(60, bar:GetValue()) -- mouse down: list moves on
        y = 100; bar:GetScript("OnUpdate")(bar); assert.equal(200, bar:GetValue())
        y = 440; bar:GetScript("OnUpdate")(bar); assert.equal(20, bar:GetValue())
        down = false; bar:GetScript("OnUpdate")(bar); assert.is_nil(bar:GetScript("OnUpdate"))
        y, down = 310, true; bar:GetScript("OnMouseDown")(bar, "LeftButton") -- below the thumb
        assert.equal(200, bar:GetValue())
        scroll:GetScript("OnMouseWheel")(scroll, 1); assert.equal(160, bar:GetValue())
        scroll:GetScript("OnScrollRangeChanged")(scroll, nil, 0); assert.is_false(bar:IsShown()); assert.equal(0, bar:GetValue())
    end)

    it("paints the scroll bar in themes that have one, and a plain one in the rest", function()
        local _, ns, errors = Load()
        local bar = ns.SlimScroll(nil).bar
        for _, th in ipairs(ns.THEMES) do
            local plain = { 1, 1, 1 }
            bar:Paint({ art = th.art, trim = plain })
            assert.equal(th.art == nil, bar.picture == nil)
            if bar.picture then assert.equal(18 + 64 * 256 * 4, (helper.DCoreFile(bar.picture)), bar.picture) end
            bar:Paint({ trim = plain }); assert.is_nil(bar.picture)
        end
        assert.same({}, errors)
    end)

    it("tells the other addons which theme and font are picked", function()
        local game, ns, errors = Load()
        local shared = game.env.dCore.shared
        assert.equal(ns.Theme().id, shared.theme)
        assert.equal("game", shared.font)
        ns.SetTheme("kaldorei"); assert.equal("kaldorei", shared.theme)
        game.env.dCore.PickLook({ font = "marcellus" }); assert.equal("marcellus", shared.font)
        assert.same({}, errors)
    end)

    it("skips the names when there's only one alt", function()
        local game, ns, errors = Load(nil, true)
        ns.ShowBags(); ns.StartPicking(); game.RunTimers()
        assert.equal("Alt-Forever#1", ns.PickingFor().key)
        assert.same({}, errors)
    end)

    it("picks items for an alt and posts them without an error", function()
        local game, ns, errors = Load()
        assert.same({}, errors)
        ns.ShowBags(); game.RunTimers()
        ns.StartPicking(); game.RunTimers()
        assert.is_true(ns.Picking())
        -- nobody's chosen yet, so clicking an item does nothing
        for _, f in ipairs(game.frames) do if f.dim and f.slot then f:Click() end end
        assert.equal(0, #ns.MailQueue())
        Choose(game)
        -- click the covers over the three items: the soulbound one won't go
        local clicked = 0
        for _, f in ipairs(game.frames) do
            if f.dim and f.slot then f:Click(); clicked = clicked + 1 end
        end
        assert.equal(3, clicked)
        game.RunTimers()
        assert.equal(2, #ns.MailQueue()[1].items)
        ns.DonePicking(); game.RunTimers()
        assert.is_false(ns.Picking())
        assert.is_truthy(game.printed[#game.printed]:find("2 stacks waiting for 1 alt. Visit a mailbox", 1, true))

        game.Event("MAIL_SHOW"); game.RunTimers()
        local send
        for _, f in ipairs(game.frames) do if f.id == "Alt-Forever#1" and f.tip then send = f end end
        assert.is_truthy(send, "no Send now button")
        send:Click()
        game.RunTimers(); game.RunTimers()
        assert.equal("Alt One", game.posted[1].to)
        game.LetterGoes(); game.RunTimers(); game.RunTimers()
        assert.equal("sent", (ns.MailResult("Alt-Forever#1")))
        game.Event("MAIL_CLOSED")
        assert.same({}, errors)
    end)

    it("asks who one item is for, changes it, and takes it off again", function()
        local game, ns, errors = Load({ GetCursorPosition = function() return 300, 300 end })
        ns.ShowBags(); game.RunTimers()
        local news = game.env.dCore.NewsWindow and game.env.dCore.NewsWindow() -- open: this is a new install
        local keep = news and news.keep
        local function Row(want)
            for _, f in ipairs(game.frames) do
                if f.tick and f ~= keep and f:IsShown() and (f.alt and f.alt.key) == want then return f end
            end
        end
        ns.ToggleAssign(0, 1, "mail")
        assert.is_nil(ns.MailWho(0, 1, CLOTH)) -- nothing until you choose
        assert.is_nil(Row(nil)) -- not on the list, so nothing to take off
        Row("Alt-Forever#1"):Click()
        assert.equal("Alt-Forever#1", ns.MailWho(0, 1, CLOTH))
        assert.is_nil(ns.MailWho(0, 3, CLOTH)) -- just that stack
        ns.ToggleAssign(0, 1, "mail")
        Row(nil):Click()
        assert.is_nil(ns.MailWho(0, 1, CLOTH))
        -- one name set to always send to: no list, it goes straight in
        game.env.dbagDB.mailTo = "Alt One"
        ns.ToggleAssign(0, 1, "mail")
        assert.equal("", ns.MailWho(0, 1, CLOTH))
        assert.same({}, errors)
    end)

    it("sends the next stack to the alt last picked, and asks again with Shift", function()
        local game, ns, errors = Load({ GetCursorPosition = function() return 300, 300 end })
        ns.ShowBags(); game.RunTimers()
        local news = game.env.dCore.NewsWindow and game.env.dCore.NewsWindow()
        local keep = news and news.keep
        local function Row(want)
            for _, f in ipairs(game.frames) do
                if f.tick and f ~= keep and f:IsShown() and (f.alt and f.alt.key) == want then return f end
            end
        end
        ns.ToggleAssign(0, 1, "mail")
        Row("Alt-Forever#1"):Click() -- the first one is chosen from the list
        ns.ToggleAssign(0, 3, "mail") -- the next needs no list
        assert.equal("Alt-Forever#1", ns.MailWho(0, 3, CLOTH))
        ns.ToggleAssign(0, 3, "mail") -- already theirs: the list, to change it or take it off
        assert.is_truthy(Row(nil))
        Row(nil):Click()
        assert.is_nil(ns.MailWho(0, 3, CLOTH))
        ns.ToggleAssign(0, 3, "mail", true) -- Shift held: choose
        assert.is_nil(ns.MailWho(0, 3, CLOTH))
        assert.is_truthy(Row("Alt-Forever#1"))
        assert.same({}, errors)
    end)

    it("sends an item dropped on an alt's name, but not a soulbound one", function()
        local held
        local game, ns, errors = Load({ GetCursorInfo = function() if held then return "item", held end end })
        ns.ShowBags(); game.RunTimers()
        assert.is_false(ns.DropOnAlt("Alt-Forever#1")) -- not holding anything
        held, ns.lastPickup = CLOTH, { 0, 3 }
        assert.is_true(ns.DropOnAlt("Alt-Forever#1"))
        assert.equal("Alt-Forever#1", ns.MailWho(0, 3, CLOTH))
        held, ns.lastPickup = SWORD, { 0, 2 }
        assert.is_true(ns.DropOnAlt("Alt-Forever#1"))
        assert.is_nil(ns.MailWho(0, 2, SWORD))
        held, ns.lastPickup = CLOTH, { 0, 1 }
        assert.is_true(ns.DropOnAlt("Someone-Else#9"))
        assert.is_nil(ns.MailWho(0, 1, CLOTH))
        assert.same({}, errors)
    end)

    it("never puts a soulbound item in Mail to Alt, but lets one that's there come out", function()
        local game, ns, errors = Load()
        ns.ShowBags(); game.RunTimers()
        ns.ToggleAssign(0, 2, "mail"); ns.ToggleAssign(0, 2, "mail", true)
        assert.is_nil(ns.Marks()["0:2"]); assert.is_nil(game.env.dbagDB.assign[SWORD])
        ns.Marks()["0:2"] = { id = SWORD, to = "mail" } -- from before this was stopped
        ns.ToggleAssign(0, 2, "mail")
        assert.is_nil(ns.Marks()["0:2"])
        assert.same({}, errors)
    end)

    it("lights a picked item up in the alt's class colour, and puts it out again", function()
        local game, ns, errors = Load({ RAID_CLASS_COLORS = { DRUID = { r = 1, g = 0.49, b = 0.04 } } })
        local h = ns.ItemHighlight(game.env.CreateFrame("Button"))
        local colour
        for _, t in ipairs(h.parts) do rawset(t, "SetColorTexture", function(_, r, g, b) colour = { r, g, b } end) end
        h:Set("Alt-Forever#1")
        assert.same({ 1, 0.49, 0.04 }, colour)
        for _, t in ipairs(h.parts) do assert.is_true(t:IsShown()) end
        h:Set("Alt-Forever#1") -- a redraw, the bags closing and opening, no alt picked yet, then off
        h:Set("")
        h:Set(nil)
        for _, t in ipairs(h.parts) do assert.is_false(t:IsShown()) end
        assert.same({}, errors)
    end)

    it("shows names, then your picks, and closing the window keeps them", function()
        local game, ns, errors = Load()
        ns.ShowBags(); ns.StartPicking(); game.RunTimers()
        assert.is_nil(ns.PickingFor())
        Choose(game)
        assert.equal("Alt-Forever#1", ns.PickingFor().key)
        for _, f in ipairs(game.frames) do if f.dim and f.slot == 3 then f:Click() end end
        local window = Window(game)
        -- a mailbox opening doesn't interrupt; closing the window finishes
        game.Event("MAIL_SHOW"); game.RunTimers()
        assert.is_true(ns.Picking()); assert.is_true(window:IsShown())
        window:Hide(); window:GetScript("OnHide")(window)
        assert.is_false(ns.Picking()); assert.is_false(window:IsShown())
        assert.equal("Alt-Forever#1", ns.MailWho(0, 3, CLOTH))
        ns.SendToAlts(); assert.is_true(window:IsShown())
        game.Event("MAIL_CLOSED"); assert.is_false(window:IsShown())
        assert.same({}, errors)
    end)

    it("has one Send to alts button, which always does something", function()
        local game, ns, errors = Load()
        ns.ShowBags(); game.RunTimers()
        for _, f in ipairs(game.frames) do assert.is_nil(f.send and f.sell) end -- none on a heading
        local send = ns.bagWindow.sendToAlts
        send:Click(); game.RunTimers()
        assert.is_true(ns.Picking())
        Choose(game)
        for _, f in ipairs(game.frames) do
            if f.dim and f.slot == 3 then f:Click() end
        end
        local window = Window(game)
        game.RunTimers()
        assert.equal(1, send.count:GetText()) -- how many are waiting
        send:Click(); assert.is_false(ns.Picking()); assert.is_false(window:IsShown())
        -- at a mailbox: the list opens by itself, comes back if closed, and a press on it adds more
        game.Event("MAIL_SHOW"); assert.is_true(window:IsShown())
        window:Hide()
        send:Click(); assert.is_true(window:IsShown()); assert.is_false(ns.Picking())
        send:Click(); assert.is_true(window:IsShown()); assert.is_true(ns.Picking())
        assert.same({}, errors)
    end)

    it("keeps everything in its section while picking, and moves it on Done", function()
        local game, ns, errors = Load()
        ns.ShowBags(); game.RunTimers()
        local function Section() return (ns.CategoryOf(0, 1, game.env.C_Container.GetContainerItemInfo(0, 1))) end
        local function Click(test) for _, f in ipairs(game.frames) do if test(f) then f:Click() end end; game.RunTimers() end
        local function PickAlt() Choose(game) end
        local function PickItem() Click(function(f) return f.dim and f.bag == 0 and f.slot == 1 end) end
        ns.ToggleAssign(0, 1, "ah")
        assert.equal("ah", Section())
        ns.StartPicking(); game.RunTimers(); PickAlt(); PickItem()
        assert.equal("mail", ns.Marks()["0:1"].to)
        assert.equal("ah", Section())
        PickItem() -- changed your mind: still an auction item
        assert.equal("ah", Section())
        assert.equal("ah", ns.Marks()["0:1"].to)
        PickItem(); ns.DonePicking()
        assert.equal("mail", Section())
        -- picking again doesn't send it back
        ns.StartPicking(); game.RunTimers()
        assert.equal("mail", Section())
        PickAlt(); PickItem() -- taken off: it leaves when you press Done
        assert.equal("mail", Section())
        ns.DonePicking()
        assert.is_not.equal("mail", Section())
        assert.same({}, errors)
    end)

    it("stops picking when a fight starts, and when the window closes", function()
        local game, ns, errors = Load()
        ns.ShowBags(); ns.StartPicking()
        game.Event("PLAYER_REGEN_DISABLED")
        assert.is_false(ns.Picking())
        assert.same({}, errors)
    end)

    it("draws in every view while picking", function()
        local game, ns, errors = Load()
        ns.ShowBags()
        for _, v in ipairs({ "categories", "onebag", "bags" }) do
            ns.SetView(v); ns.StartPicking(); game.RunTimers(); ns.StopPicking(); game.RunTimers()
        end
        assert.same({}, errors)
    end)
end)

describe("forgetting characters from the list", function()
    it("keeps the list open through the question, and Enter says yes", function()
        local asked
        local game, ns, errors = Load({ StaticPopup_Show = function(which, name, _, key) asked = { which, name, key }; return {} end })
        ns.ShowBags(); game.RunTimers()
        ns.OpenCharacterMenu()
        local menu
        for _, f in ipairs(game.frames) do if f.foot and f.title and f:GetScript("OnEvent") then menu = f end end
        local function Row(key)
            for _, f in ipairs(game.frames) do if f.forget and f.key == key and f:IsShown() then return f end end
        end
        local dialog = game.env.StaticPopupDialogs.DBAG_FORGET_CHARACTER
        assert.is_true(dialog.enterClicksFirstButton); assert.is_true(dialog.hideOnEscape)
        rawset(menu, "IsMouseOver", function() return false end)
        Row("Alt-Forever#1").forget:Click()
        assert.same({ "DBAG_FORGET_CHARACTER", "Alt One", "Alt-Forever#1" }, asked)
        menu:Fire("GLOBAL_MOUSE_DOWN"); assert.is_true(menu:IsShown()) -- the click on Yes isn't a click away
        dialog.OnAccept(nil, "Alt-Forever#1"); dialog.OnHide()
        assert.is_nil(game.env.dbagInventory["Alt-Forever#1"])
        assert.is_true(menu:IsShown()); assert.is_nil(Row("Alt-Forever#1"))
        -- the next one straight away; No leaves them, and the list still open
        Row("New-Forever#2").forget:Click()
        menu:Fire("GLOBAL_MOUSE_DOWN"); dialog.OnHide()
        assert.is_true(menu:IsShown()); assert.is_table(game.env.dbagInventory["New-Forever#2"])
        menu:Fire("GLOBAL_MOUSE_DOWN"); assert.is_false(menu:IsShown()) -- and a click away closes it as before
        assert.same({}, errors)
    end)
end)

describe("the wardrobe", function()
    -- the game's equipment sets, as retail and Classic have them (Dave's /dump: they're on in Forever)
    local function Game(more)
        local sets = { [0] = { name = "Shadow", icon = 1, worn = false, items = { [5] = 111, [16] = SWORD }, on = 0, bags = 1 },
            [1] = { name = "Holy", icon = 2, worn = true, items = { [5] = 222, [1] = 0 }, on = 1, bags = 0 } }
        local used, fight = {}, false
        local extra = { InCombatLockdown = function() return fight end,
            GetInventoryItemTexture = function(_, slot) return slot == 5 and 55 or nil end,
            C_EquipmentSet = {
                CanUseEquipmentSets = function() return true end,
                GetEquipmentSetIDs = function() local ids = {}; for id in pairs(sets) do ids[#ids + 1] = id end; table.sort(ids); return ids end,
                GetEquipmentSetInfo = function(id)
                    local s = sets[id]
                    if not s then return nil end
                    local n = 0
                    for _, item in pairs(s.items) do if item > 1 then n = n + 1 end end
                    return s.name, s.icon, id, s.worn, n, s.on, s.bags
                end,
                GetItemIDs = function(id) return sets[id].items end,
                UseEquipmentSet = function(id) used[#used + 1] = id end,
                CreateEquipmentSet = function(name, icon) sets[#sets + 1] = { name = name, icon = icon, worn = true, items = {}, on = 0, bags = 0 } end,
                SaveEquipmentSet = function(id) sets[id].saved = true end,
                DeleteEquipmentSet = function(id) sets[id] = nil end,
            } }
        for k, v in pairs(more or {}) do extra[k] = v end
        local game, ns, errors = Load(extra)
        ns.ShowBags(); game.RunTimers()
        return game, ns, errors, sets, used, function(on) fight = on end
    end

    -- the stand-in doesn't keep whether a button is enabled
    local function Track(ns)
        local w = ns.WardrobeFrame()
        for _, b in ipairs({ w.wear, w.save, w.delete }) do
            rawset(b, "SetEnabled", function(self, on) rawset(self, "on", on) end)
            rawset(b, "IsEnabled", function(self) return rawget(self, "on") end)
        end
        ns.RefreshWardrobe()
        return w
    end
    local function Shown(list)
        local n = 0
        for _, f in ipairs(list) do if f:IsShown() then n = n + 1 end end
        return n
    end
    -- lets the doors finish what they're doing
    local function Doors(w) for _ = 1, 10 do w.cab:Step(0.1) end end

    it("opens from its button on the bags on the set you're wearing, and the doors swing open", function()
        local game, ns, errors = Game()
        assert.is_true(ns.bagWindow.wardrobe:IsShown())
        ns.bagWindow.wardrobe:Click()
        local w = Track(ns)
        assert.is_true(w:IsShown())
        assert.equal("Holy", w.name:GetText()); assert.is_true(w.worn:IsShown())
        assert.is_false(w.wear:IsEnabled()) -- it's on already
        assert.is_true(w.save:IsEnabled()); assert.is_true(w.delete:IsEnabled())
        assert.is_true(w.prev:IsShown())
        -- shut to begin with: the shut doors show and the gear doesn't
        assert.same({ 0, 1 }, { w.cab.door.at, w.cab.door.to })
        assert.same({ true, false, false }, { w.cab.shutL:IsShown(), w.cab.openL:IsShown(), w.cab.inside:IsShown() })
        w.cab:Step(0.15) -- half way: the shut doors are narrower
        assert.is_true(w.cab.shutL.wide < w.cab.shutL.full); assert.is_true(w.cab.shutL:IsShown())
        Doors(w)
        assert.equal(1, w.cab.door.at)
        assert.same({ false, true, true }, { w.cab.shutR:IsShown(), w.cab.openR:IsShown(), w.cab.inside:IsShown() })
        assert.equal(w.cab.openR.full, w.cab.openR.wide)
        assert.is_false(w.cab:Step(0.1)) -- and nothing more to do
        ns.bagWindow.wardrobe:Click(); assert.is_false(w:IsShown())
        assert.same({}, errors)
        assert.is_truthy(game)
    end)

    it("shuts its doors on one set and opens them on the next", function()
        local _, ns, errors = Game()
        ns.ToggleWardrobe()
        local w = Track(ns)
        Doors(w)
        w.nxt:Click()
        assert.equal("Holy", w.name:GetText()) -- not until the doors have shut
        assert.equal(0, w.cab.door.to)
        w.cab:Step(0.3)
        assert.equal("Shadow", w.name:GetText()); assert.equal(1, w.cab.door.to)
        Doors(w); assert.equal(1, w.cab.door.at)
        w.nxt:Click(); Doors(w); assert.equal("Holy", w.name:GetText()) -- and round again
        w.prev:Click(); Doors(w); assert.equal("Shadow", w.name:GetText())
        -- two quick clicks go two sets on, and a click on the wardrobe meanwhile doesn't lose them
        w.nxt:Click(); w.cab:Click(); w.nxt:Click()
        assert.equal(0, w.cab.door.to)
        Doors(w); assert.equal("Shadow", w.name:GetText()); assert.equal(1, w.cab.door.at) -- Holy, then round to Shadow
        w.prev:Click(); w.cab:Click(); Doors(w); assert.equal("Holy", w.name:GetText())
        w.nxt:Click(); Doors(w)
        -- a click on the wardrobe shuts it, and another opens it
        w.cab:Click(); Doors(w); assert.equal(0, w.cab.door.at); assert.is_false(w.cab.inside:IsShown())
        w.nxt:Click(); assert.equal("Holy", w.name:GetText()) -- shut already: no wait
        Doors(w); assert.equal(1, w.cab.door.at)
        assert.same({}, errors)
    end)

    it("has its button at the foot of the list, or by the free space when the list is hidden", function()
        local game, ns, errors = Game()
        local b, main = ns.bagWindow.wardrobe, ns.bagWindow
        local at
        rawset(b, "ClearAllPoints", function() at = {} end)
        rawset(b, "SetPoint", function(_, point, to) at[#at + 1] = { point, to } end)
        ns.Refresh(); game.RunTimers()
        assert.equal("Armory", b:GetText())
        assert.same({ { "BOTTOM", main.side } }, at)
        game.env.dbagDB.sidebar = false
        ns.Refresh(); game.RunTimers()
        assert.same({ { "LEFT", main.specialText } }, at); assert.is_true(b:IsShown())
        assert.same({}, errors)
    end)

    it("has no button where the game has no sets", function()
        local _, ns, errors = Load()
        ns.ShowBags()
        assert.is_false(ns.bagWindow.wardrobe:IsShown())
        assert.is_false(ns.IsLocked(SWORD))
        assert.same({}, errors)
    end)

    it("wears the set that's showing, but not in a fight", function()
        local _, ns, errors, _, used, Fight = Game()
        ns.ToggleWardrobe()
        local w = Track(ns)
        ns.PickGearSet(0); Doors(w)
        assert.equal("Shadow", w.name:GetText()); assert.is_true(w.wear:IsEnabled()); assert.is_false(w.worn:IsShown())
        Fight(true); w.wear:Click(); assert.same({}, used)
        Fight(false); w.wear:Click(); assert.same({ 0 }, used)
        assert.same({}, errors)
    end)

    it("puts the set's pieces on the shelves, and says which are in the bank or missing", function()
        local game, ns, errors = Game()
        local rec = game.env.dbagInventory[ns.MyKey()]
        rec.bank = { [111] = 1 } -- the chest piece is in the bank; the sword is in the bags
        ns.ToggleWardrobe()
        local w = Track(ns)
        ns.PickGearSet(0); Doors(w) -- Shadow
        assert.equal(2, Shown(w.pieces))
        assert.same({ 111, "bank", SWORD, "here" }, { w.pieces[1].item, w.pieces[1].where, w.pieces[2].item, w.pieces[2].where })
        assert.same({ true, false }, { w.pieces[1].flag:IsShown(), w.pieces[2].flag:IsShown() })
        local text = w.counts:GetText()
        assert.is_truthy(text:find("1 with you", 1, true)); assert.is_truthy(text:find("1 in the bank", 1, true))
        assert.is_nil(text:find("missing", 1, true))
        ns.PickGearSet(1); Doors(w) -- Holy: its one piece is nowhere
        assert.equal(1, Shown(w.pieces)); assert.equal("missing", w.pieces[1].where)
        assert.is_truthy(w.counts:GetText():find("1 missing", 1, true))
        assert.same({}, errors)
    end)

    it("shows one set without arrows, and none at all without an error", function()
        local game, ns, errors, sets = Game()
        game.env.dbagDB.armouryLayout = "parade" -- left by a test build
        ns.ToggleWardrobe()
        local w = Track(ns)
        assert.is_nil(game.env.dbagDB.armouryLayout)
        sets[0] = nil; game.Event("EQUIPMENT_SETS_CHANGED")
        assert.equal("Holy", w.name:GetText()); assert.is_false(w.nxt:IsShown())
        sets[1] = nil; game.Event("EQUIPMENT_SETS_CHANGED")
        assert.equal("No sets yet", w.name:GetText()); assert.equal(0, Shown(w.pieces))
        assert.equal("Put your gear on and click New set.", w.counts:GetText())
        assert.is_false(w.wear:IsEnabled()); assert.is_false(w.worn:IsShown())
        assert.same({}, errors)
    end)

    it("makes, saves and deletes sets", function()
        local asked
        local game, ns, errors, sets = Game({ StaticPopup_Show = function(which, name) asked = { which, name }; return {} end })
        ns.ToggleWardrobe()
        local w = Track(ns)
        w.new:Click(); assert.same({ "DBAG_NEW_GEAR_SET" }, asked)
        assert.is_false(ns.NewGearSet("  ")); assert.is_false(ns.NewGearSet("Holy")) -- no name, or one that's taken
        assert.is_true(ns.NewGearSet(" Fishing ")); assert.same({ "Fishing", 55 }, { sets[2].name, sets[2].icon })
        game.Event("EQUIPMENT_SETS_CHANGED")
        ns.PickGearSet(0); Doors(w) -- Shadow
        w.save:Click(); assert.same({ "DBAG_SAVE_GEAR_SET", "Shadow" }, asked)
        game.env.StaticPopupDialogs.DBAG_SAVE_GEAR_SET.OnAccept(nil, 0); assert.is_true(sets[0].saved)
        w.delete:Click(); assert.same({ "DBAG_DELETE_GEAR_SET", "Shadow" }, asked)
        game.env.StaticPopupDialogs.DBAG_DELETE_GEAR_SET.OnAccept(nil, 0)
        game.Event("EQUIPMENT_SETS_CHANGED")
        assert.is_nil(sets[0])
        assert.equal("Fishing", w.name:GetText()) -- back to the one you're wearing
        assert.same({}, errors)
    end)

    it("keeps a new set's pieces safe with no word from the game", function()
        local game, ns, errors, sets = Game()
        sets[0] = nil; game.Event("EQUIPMENT_SETS_CHANGED")
        assert.is_false(ns.IsLocked(SWORD))
        assert.is_true(ns.NewGearSet("Swords")) -- dBag made it: no event follows
        sets[2].items[16] = SWORD
        assert.is_true(ns.IsLocked(SWORD))
        assert.same({}, errors)
    end)

    it("keeps set pieces safe when the sets turn up after the first look", function()
        local now = 100
        local game, ns, errors, sets = Game({ GetTime = function() return now end })
        local shadow = sets[0]
        sets[0] = nil; game.Event("EQUIPMENT_SETS_CHANGED")
        assert.is_false(ns.IsLocked(SWORD)) -- the first look: not there yet
        sets[0] = shadow -- made in the game's own window, and no event
        now = now + 2
        assert.is_true(ns.IsLocked(SWORD))
        ns.ToggleAssign(0, 2, "vendor"); assert.is_nil(ns.Marks()["0:2"])
        assert.same({}, errors)
    end)

    it("keeps set pieces out of Vendor and Mail to Alt, until the set goes", function()
        local game, ns, errors, sets = Game()
        assert.is_true(ns.IsLocked(SWORD)); assert.is_false(ns.IsLocked(CLOTH))
        ns.ToggleAssign(0, 2, "vendor"); assert.is_nil(ns.Marks()["0:2"])
        ns.ToggleLock(SWORD); assert.is_nil(ns.Locks()[SWORD]) -- nothing to lock or unlock
        sets[0] = nil; game.Event("EQUIPMENT_SETS_CHANGED")
        assert.is_false(ns.IsLocked(SWORD))
        assert.same({}, errors)
    end)
end)

describe("a /reload in the middle of a fight", function()
    it("makes the item buttons once the fight ends, ready for the next one", function()
        local fighting = true
        local game, ns, errors = Load({ InCombatLockdown = function() return fighting end })
        game.Event("PLAYER_ENTERING_WORLD")
        assert.equal(0, ns.ButtonCount()) -- making one now would block it for good
        fighting = false
        game.Event("PLAYER_REGEN_ENABLED")
        assert.equal(16, ns.ButtonCount())
        fighting = true
        ns.ShowBags()
        game.RunTimers()
        assert.equal(16, ns.ButtonCount())
        assert.same({}, errors)
    end)

    it("makes them at login when the game still allows it", function()
        local fighting = false
        local game, ns = Load({ InCombatLockdown = function() return fighting end })
        fighting = true
        game.Event("PLAYER_ENTERING_WORLD")
        assert.equal(16, ns.ButtonCount())
    end)
end)

describe("the view buttons", function()
    it("are straps on painted themes and a strip on Blizzard's, and follow what's showing", function()
        local game, ns, errors = Load()
        ns.ShowBags(); game.RunTimers()
        local main = ns.bagWindow
        local bags, bank = main.viewSwitch.bags, main.viewSwitch.bank
        for _, th in ipairs(ns.THEMES) do
            ns.SetTheme(th.id); game.RunTimers()
            local plain = th.native or false
            assert.equal(plain, main.tabs[1].wash:IsShown(), th.id)
            assert.equal(plain and 8 or 16, main.pickerGap)
            assert.same({ plain, false, false, plain, false }, { main.tabs[1].bg:IsShown(), main.tabs[2].bg:IsShown(), main.tabs[3].bg:IsShown(),
                bags.bg:IsShown(), bank.bg:IsShown() }, th.id)
        end
        ns.SetTheme("blizzard"); game.RunTimers()
        main.tabs[2]:Click(); assert.is_true(main.tabs[2].bg:IsShown()); assert.is_false(main.tabs[1].bg:IsShown())
        assert.equal("onebag", game.env.dbagDB.view)
        ns.ShowView(nil, "bank"); game.RunTimers()
        assert.is_true(bank.bg:IsShown()); assert.is_false(bags.bg:IsShown())
        assert.same({}, errors)
    end)
end)

describe("the window's width", function()
    after_each(function() SCREEN.w = 1365 end)
    it("follows the biggest bag, whatever the old Columns setting was, in every view", function()
        for _, columns in ipairs({ 6, 14, 24 }) do
            local game, ns, errors = Load()
            game.env.dbagDB.columns = columns
            ns.ShowBags(); game.RunTimers()
            for _, view in ipairs({ "categories", "onebag", "bags" }) do
                game.env.dbagDB.view = view
                ns.Refresh(); game.RunTimers()
                assert.equal(16, (ns.ShownSize())) -- the backpack here
            end
            assert.equal(columns, game.env.dbagDB.columns) -- left for going back to 1.6.1
            assert.same({}, errors)
        end
    end)

    it("stays the same at the bank and for another character", function()
        local game, ns, errors = Load()
        ns.ShowBags(); game.RunTimers()
        ns.ShowView(nil, "bank"); game.RunTimers()
        assert.equal(16, (ns.ShownSize()))
        ns.ShowView("Alt-Forever#1", "bags"); game.RunTimers()
        assert.equal(16, (ns.ShownSize()))
        assert.same({}, errors)
    end)

    it("changes when a bigger bag is worn, and says so if the screen's too narrow", function()
        local game, ns, errors = Load()
        ns.ShowBags(); game.RunTimers()
        worn[1] = { size = 28, items = {} }
        ns.Refresh(); game.RunTimers()
        assert.equal(28, (ns.ShownSize()))
        worn[1] = { size = 12, items = {} }
        ns.Refresh(); game.RunTimers()
        assert.equal(16, (ns.ShownSize()))
        SCREEN.w = 700
        ns.Refresh(); game.RunTimers()
        local cols, _, wanted = ns.ShownSize()
        assert.equal(16, wanted); assert.is_true(cols < 16)
        assert.is_true(ns.bagWindow.fitted)
        SCREEN.w = 1365
        ns.Refresh(); game.RunTimers()
        assert.equal(16, (ns.ShownSize())); assert.is_false(ns.bagWindow.fitted)
        assert.same({}, errors)
    end)

    it("leaves the size alone when Auto-size, Undo and /dbag cols are used", function()
        local game, ns, errors = Load()
        ns.ShowBags(); game.RunTimers()
        assert.is_table(ns.AutoSizeWindow()); game.RunTimers()
        assert.equal(16, (ns.ShownSize()))
        ns.UndoWindow(); game.RunTimers()
        assert.equal(37, game.env.dbagDB.slotSize)
        game.env.SlashCmdList.DBAG("cols 8"); game.RunTimers()
        assert.equal(16, (ns.ShownSize())); assert.equal(14, game.env.dbagDB.columns)
        assert.same({}, errors)
    end)
end)

describe("the buttons on Blizzard's theme", function()
    after_each(function() SCREEN.w = 1365 end)
    -- where the X is; the cog, search, the envelope, sort and the lock follow it
    local function Watch(main)
        local at = {}
        rawset(main.closeButton, "ClearAllPoints", function() at.point = nil end)
        rawset(main.closeButton, "SetPoint", function(_, ...)
            assert.is_nil(at.point, "placed twice without clearing")
            at.point = { ... }
        end)
        return at
    end
    local function InRow(at, main)
        return at.point[2] == main and at.point[1] == "RIGHT" and at.point[3] == "TOPRIGHT" and at.point[4] == -22 and at.point[5] == -47
    end

    it("sit at the end of the tabs row, and by the X on painted themes", function()
        local game, ns, errors = Load()
        ns.ShowBags(); game.RunTimers()
        local main = ns.bagWindow
        local at = Watch(main)
        ns.SetTheme("blizzard"); game.RunTimers()
        for _ = 1, 2 do -- there and back again
            for _, th in ipairs(ns.THEMES) do
                ns.SetTheme(th.id); game.RunTimers()
                assert.equal(th.native or false, InRow(at, main), th.id)
                if not th.native then assert.equal("RIGHT", at.point[1], th.id) end
            end
        end
        assert.same({}, errors)
    end)

    it("go back to the title bar when the window's too narrow, and return when it isn't", function()
        local game, ns, errors = Load()
        ns.ShowBags(); game.RunTimers()
        local main, db = ns.bagWindow, game.env.dbagDB
        ns.SetTheme("blizzard"); game.RunTimers()
        local at = Watch(main)
        local width
        rawset(main, "SetSize", function(_, w) width = w end)
        db.sidebar, SCREEN.w = false, 300
        ns.Refresh(); game.RunTimers()
        assert.same({ "TOPRIGHT", -3, -1 }, at.point); assert.equal(104, ns.TopFor(width)) -- the title bar's corner
        local cols, size = ns.ShownSize()
        assert.equal(22 + cols * (size + 4) - 4 + 22, width) -- and it isn't made any wider
        SCREEN.w = 1365
        ns.Refresh(); game.RunTimers()
        assert.is_true(InRow(at, main)); assert.equal(74, ns.TopFor(width))
        assert.same({}, errors)
    end)

    it("open and close search in the row without an error", function()
        local game, ns, errors = Load()
        ns.ShowBags(); game.RunTimers()
        ns.SetTheme("blizzard"); game.RunTimers()
        local main = ns.bagWindow
        main.searchButton:Click(); assert.is_true(main.searchBar:IsShown())
        assert.is_true(main.charPicker:IsShown()); assert.is_true(main.sendToAlts:IsShown())
        ns.CloseSearch(); assert.is_false(main.searchBar:IsShown())
        assert.same({}, errors)
    end)
end)

describe("every class", function()
    it("opens the bags and settings without an error, at level 1 and 60", function()
        for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
            for _, level in ipairs({ 1, 60 }) do
                local game, ns, errors = Load({ UnitClass = function() return class, class end, UnitLevel = function() return level end })
                ns.ShowBags()
                ns.ToggleSettings()
                game.RunTimers()
                assert.same({}, errors)
            end
        end
    end)
end)

describe("locked items in the window", function()
    local ctrl
    local KEYS = { IsControlKeyDown = function() return ctrl end, IsAltKeyDown = function() return false end,
        IsShiftKeyDown = function() return false end }
    before_each(function() ctrl = false end)
    local function LockCover(game, slot)
        for _, f in ipairs(game.frames) do if f.shade and f.slot == slot and f:IsShown() then return f end end
    end
    local function Click(f, mouse) f:GetScript("OnClick")(f, mouse) end

    it("locks every copy, and keeps them out of Vendor, Auction House and Mail to Alt", function()
        local game, ns, errors = Load(KEYS)
        ns.ShowBags(); game.RunTimers()
        ns.ToggleAssign(0, 1, "vendor")
        assert.is_table(ns.Marks()["0:1"])
        ns.ToggleAssign(0, 3, "keep"); game.RunTimers()
        assert.is_true(ns.IsLocked(CLOTH)); assert.is_nil(ns.Marks()["0:1"])
        for _, to in ipairs({ "vendor", "ah", "mail" }) do ns.ToggleAssign(0, 1, to) end
        assert.same({}, ns.Marks()); assert.is_nil(game.env.dbagDB.assign[CLOTH])
        assert.is_false(ns.AskWho(0, 1, game.env.C_Container.GetContainerItemInfo(0, 1)))
        game.env.dbagDB.assign[CLOTH] = "mail" -- set on another character
        assert.is_nil(ns.MailWho(0, 1, CLOTH)); assert.equal(0, #ns.MailQueue())
        ns.ToggleAssign(0, 1, "keep")
        assert.is_false(ns.IsLocked(CLOTH)); assert.equal("", ns.MailWho(0, 1, CLOTH))
        assert.same({}, errors)
    end)

    it("lock from a real Ctrl+right-click, and only then, with settings saved before locking existed", function()
        local extra = { dbagDB = { schema = 4, keys = { ah = "ctrl", vendor = "alt", mail = "altright" } } }
        for k, v in pairs(KEYS) do extra[k] = v end
        local game, ns, errors = Load(extra)
        ns.ShowBags(); game.RunTimers()
        assert.equal("ctrlright", game.env.dbagDB.keys.keep)
        local button
        for _, f in ipairs(game.frames) do if f.GetName and f:GetName() == "dbagItem_0_1" then button = f end end
        rawset(button, "GetID", function() return 1 end)
        rawset(button, "GetParent", function() return { GetID = function() return 0 end } end)
        local function Press() button:GetScript("PreClick")(button, "RightButton"); game.RunTimers() end
        Press(); assert.is_false(ns.IsLocked(CLOTH)) -- a plain right-click is the game's
        ctrl = true
        Press(); assert.is_true(ns.IsLocked(CLOTH))
        Press(); assert.is_false(ns.IsLocked(CLOTH))
        assert.same({}, errors)
    end)

    it("can't be dropped on Vendor, or on an alt's name", function()
        local held
        local extra = { GetCursorInfo = function() if held then return "item", held end end }
        for k, v in pairs(KEYS) do extra[k] = v end
        local game, ns, errors = Load(extra)
        ns.ShowBags(); ns.SetLocked(CLOTH, true); game.RunTimers()
        held, ns.lastPickup = CLOTH, { 0, 1 }
        local row = ns.bagWindow.side.rows.vendor
        row:Click()
        assert.same({}, ns.Marks())
        assert.is_true(ns.DropOnAlt("Alt-Forever#1")); assert.same({}, ns.Marks())
        assert.same({}, errors)
    end)

    it("are covered at a vendor, where only the lock shortcut does anything", function()
        local game, ns, errors = Load(KEYS)
        ns.ShowBags(); ns.SetLocked(CLOTH, true); game.RunTimers()
        assert.is_nil(LockCover(game, 1))
        game.Event("MERCHANT_SHOW"); game.RunTimers()
        local c = LockCover(game, 1)
        assert.is_table(c); assert.is_nil(LockCover(game, 2)) -- the sword isn't locked
        Click(c, "RightButton"); Click(c, "LeftButton"); game.RunTimers()
        assert.is_true(ns.IsLocked(CLOTH)); assert.equal(0, #game.used)
        ctrl = true; Click(c, "RightButton"); game.RunTimers()
        assert.is_false(ns.IsLocked(CLOTH)); assert.is_nil(LockCover(game, 1))
        ns.SetLocked(CLOTH, true); game.RunTimers(); assert.is_table(LockCover(game, 1))
        game.env.dbagDB.openAtVendor = false
        game.Event("MERCHANT_CLOSED"); game.RunTimers()
        assert.is_nil(LockCover(game, 1))
        assert.same({}, errors)
    end)

    it("are never sold, even when they were on the list to sell", function()
        local game, ns, errors = Load(KEYS)
        local real = game.env.C_Container.GetContainerItemInfo
        ns.SetLocked(CLOTH, true)
        ns.GetVendorList = function() return { { 0, 1, CLOTH }, { 0, 2, SWORD } } end
        ns.InVendor = function() return true end
        ns.SellVendor(); game.RunTimers()
        assert.is_table(real(0, 1)); assert.equal(1, #game.used); assert.equal(SWORD, game.used[1].id)
        assert.same({}, errors)
    end)

    it("can be chosen from Settings, by clicking them in the bags", function()
        local game, ns, errors = Load(KEYS)
        ns.ToggleSettings()
        ns.StartLocking(); game.RunTimers()
        assert.is_true(ns.Locking()); assert.is_true(ns.BagsOpen())
        assert.equal("Click items to lock or unlock them.", ns.UpdateStrip(ns.bagWindow).text:GetText())
        Click(LockCover(game, 2), "LeftButton"); game.RunTimers()
        assert.is_true(ns.IsLocked(SWORD)); assert.equal("Sword", ns.LockedList()[1].name)
        Click(LockCover(game, 2), "LeftButton"); assert.is_false(ns.IsLocked(SWORD))
        ns.StopLocking(true); game.RunTimers()
        assert.is_nil(LockCover(game, 2)); assert.is_nil(ns.UpdateStrip(ns.bagWindow))
        -- a fight starting, picking for an alt and closing the bags all end it
        ns.StartLocking(); game.Event("PLAYER_REGEN_DISABLED"); assert.is_false(ns.Locking())
        ns.StartLocking(); ns.StartPicking(); assert.is_false(ns.Locking()); ns.StopPicking()
        ns.StartLocking(); ns.bagWindow:GetScript("OnHide")(ns.bagWindow); assert.is_false(ns.Locking())
        assert.same({}, errors)
    end)

    it("list in Settings, each with a way to unlock it", function()
        local game, ns, errors = Load(KEYS)
        game.env.dCoreDB = { pages = { dBag = "General" } }
        ns.TallestText = function() return 12 end
        ns.SetLocked(CLOTH, true); ns.SetLocked(SWORD, true); game.RunTimers()
        ns.ToggleSettings()
        game.env.dCore.SettingsWindow().navs.dBag.buttons.Vendor:Click()
        local rows = {}
        for _, f in ipairs(game.frames) do if f.unlock then rows[#rows + 1] = f end end
        assert.equal(2, #rows); assert.equal("Linen Cloth", rows[1].name:GetText())
        rows[1].unlock:Click(); assert.is_false(ns.IsLocked(CLOTH)); assert.is_true(ns.IsLocked(SWORD))
        game.env.StaticPopupDialogs.DBAG_UNLOCK_ALL.OnAccept(); assert.is_false(ns.IsLocked(SWORD))
        game.RunTimers()
        assert.same({}, errors)
    end)
end)

describe("Who's got it? and Post to me", function()
    local POTION = 929
    local NAMES = { [CLOTH] = "Linen Cloth", [SWORD] = "Sword", [POTION] = "Healing Potion" }
    local known
    -- saved bags hold item strings; the game turns them into links
    local function Open(extra)
        known = true
        local opts = extra or {}
        local game, ns, errors = Load(opts)
        game.env.C_Item.GetItemInfo = function(it)
            local id = tonumber(it) or tonumber(tostring(it):match("item:(%d+)"))
            if not known then return nil end
            return NAMES[id], "|cffffffff|Hitem:" .. id .. "|h[" .. NAMES[id] .. "]|h|r", 1, nil, nil, nil, nil, nil, nil, 134, 5, 0, 0, 0
        end
        local info = game.env.C_Item.GetItemInfoInstant
        game.env.C_Item.GetItemInfoInstant = function(it) return info(tonumber(it) or tonumber(tostring(it):match("item:(%d+)"))) end
        return game, ns, errors
    end
    local function Bag(...)
        local b = { id = 0, size = 16, items = {}, counts = {}, bound = {} }
        for i, it in ipairs({ ... }) do b.items[i], b.counts[i], b.bound[i] = "item:" .. it[1], it[2], it[3] end
        return { b }
    end
    local function Search(game, ns, text)
        local box = ns.bagWindow.search
        box:SetText(text); box:GetScript("OnTextChanged")(box)
        game.RunTimers()
    end
    local function Found(game)
        for _, f in ipairs(game.frames) do if f.holders and f.total then return f end end
    end
    local function Row(game, key)
        for _, r in ipairs(Found(game).holders) do if r:IsShown() and r.key == key then return r end end
    end
    local function Druid(game)
        local rec = game.env.dbagInventory["Alt-Forever#1"]
        rec.snapBags, rec.snapBank = Bag({ POTION, 2 }), Bag({ POTION, 4 })
        return rec
    end

    it("asks for an item clicked in an alt's bags, with no search", function()
        local game, ns, errors = Open({ IsModifierKeyDown = function() return false end })
        local rec = Druid(game)
        ns.ShowBags(); game.RunTimers()
        ns.ShowView("Alt-Forever#1", "bags"); game.RunTimers()
        local ghost
        for _, f in ipairs(game.frames) do if f.ask and f.item and f:IsShown() then ghost = f end end
        assert.is_truthy(ghost)
        ghost:Click(); game.RunTimers()
        local w = Found(game)
        assert.is_true(w:IsShown()); assert.equal("Healing Potion", w.items[1].name:GetText())
        local row = Row(game, "Alt-Forever#1")
        assert.is_true(row.yes:IsShown()); assert.is_true(w.note:IsShown()) -- their amount is open already
        row.yes:Click()
        local asked
        for _, r in pairs(rec.requests or {}) do asked = r end
        assert.equal(ns.MyKey(), asked and asked.who)
        ghost:Click(); game.RunTimers() -- asked already: the X to take it back, no amount
        row = Row(game, "Alt-Forever#1")
        assert.is_true(row.no:IsShown()); assert.is_false(row.yes:IsShown())
        assert.same({}, errors)
    end)

    it("opens when an alt has what you search for, and closes with the search", function()
        local game, ns, errors = Open()
        Druid(game)
        ns.ShowBags(); game.RunTimers()
        Search(game, ns, "p"); assert.is_nil(Found(game))     -- one letter is too few
        Search(game, ns, "potion")
        local w = Found(game)
        assert.is_true(w:IsShown()); assert.equal("Healing Potion", w.items[1].name:GetText()); assert.equal(6, w.items[1].total:GetText())
        local row = Row(game, "Alt-Forever#1")
        assert.equal("Alt One", row.name:GetText()); assert.equal("Bags 2, Bank 4", row.count:GetText()); assert.is_true(row.post:IsShown())
        assert.equal("6 elsewhere, on 1 character", w.total:GetText())
        row:Click(); assert.equal("Alt-Forever#1", ns.GetSnapshot().key); game.RunTimers(); assert.is_true(w:IsShown())
        Search(game, ns, ""); assert.is_false(w:IsShown())
        assert.same({}, errors)
    end)

    it("has the same envelope as the bags, with the count clear of it", function()
        local game, ns, errors = Open()
        Druid(game)
        local widths, icon = {}, ns.GoldIcon
        ns.GoldIcon = function(b, symbol, width)
            if symbol == "Letter" then widths[#widths + 1] = width or 22 end
            rawset(b, "SetSize", function(_, w, h) b.w, b.h = w, h end)
            return icon(b, symbol, width)
        end
        ns.ShowBags(); game.RunTimers()
        Search(game, ns, "potion")
        ns.GoldIcon = icon
        local post = Row(game, "Alt-Forever#1").post
        assert.same({ 36 }, widths)
        assert.same({ 36, 22 }, { post.w, post.h }) -- and nothing resizes it afterwards
        assert.same({}, errors)
    end)

    it("opens from the search button, and closes again when you're done", function()
        local game, ns, errors = Open()
        Druid(game); ns.ShowBags(); game.RunTimers()
        local w = ns.bagWindow
        local button, bar, box = w.searchButton, w.searchBar, w.search
        local focus = false
        rawset(box, "HasFocus", function() return focus end)
        rawset(bar, "IsMouseOver", function() return false end)
        local function Is(open) assert.equal(open, bar:IsShown()); assert.equal(not open, button:IsShown()) end
        local function Open_() button:Click(); focus = true; Is(true) end
        Is(false)
        Open_(); bar:Click(); Is(false)                                   -- its magnifying glass
        Open_(); bar:Fire("GLOBAL_MOUSE_DOWN"); Is(false)                 -- a click elsewhere, nothing typed
        Open_(); Search(game, ns, "po"); assert.is_true(Found(game):IsShown())
        Search(game, ns, ""); Is(true)                                    -- letters deleted: still typing
        Search(game, ns, "potion")
        bar:Fire("GLOBAL_MOUSE_DOWN"); focus = false; box:GetScript("OnEditFocusLost")(box); Is(true) -- the search stays
        ns.ShowBags(); game.RunTimers(); Is(true)
        box:GetScript("OnEscapePressed")(box); Is(false); assert.equal("", box:GetText())
        -- the game doesn't run OnTextChanged for a hidden box, so it isn't run here either
        game.RunTimers(); assert.is_false(Found(game):IsShown()); assert.equal("", ns.SearchText())
        Open_(); Search(game, ns, "potion"); focus = false; Search(game, ns, ""); Is(false) -- the box's own X
        Open_(); Search(game, ns, "potion"); w:GetScript("OnHide")(w); Is(false); assert.equal("", box:GetText())
        assert.equal("", ns.SearchText())
        assert.same({}, errors)
    end)

    it("stays open while you type, and says so when nothing matches", function()
        local game, ns, errors = Open()
        Druid(game); ns.ShowBags(); game.RunTimers()
        local hides = 0
        Search(game, ns, "sw")
        local w = Found(game)
        local hide = w.Hide
        rawset(w, "Hide", function(...) hides = hides + 1; return hide(...) end)
        assert.is_true(w:IsShown()); assert.is_true(w.none:IsShown())
        assert.equal('Nothing in your bank or on your other characters matches "sw".', w.none:GetText()); assert.equal("", w.total:GetText())
        for _, text in ipairs({ "swo", "s", "p", "po", "potion", "potionx", "potion", "potion ilvl>90", "potion" }) do
            Search(game, ns, text)
            assert.is_true(w:IsShown())
        end
        assert.is_false(w.none:IsShown()); assert.equal(6, w.items[1].total:GetText())
        -- cleared and typed again straight away
        local box = ns.bagWindow.search
        box:SetText(""); box:GetScript("OnTextChanged")(box)
        Search(game, ns, "po"); assert.is_true(w:IsShown())
        assert.equal(0, hides)
        Search(game, ns, "p"); assert.equal("Type at least 2 letters.", w.none:GetText())
        Search(game, ns, ""); assert.is_false(w:IsShown())
        assert.same({}, errors)
    end)

    it("doesn't open when there's nowhere else to look", function()
        local game, ns, errors = Open()
        ns.ShowBags(); game.RunTimers()
        Search(game, ns, "sword"); assert.is_nil(Found(game))
        assert.same({}, errors)
    end)

    it("stays closed once you close it, until you search for something else", function()
        local game, ns, errors = Open()
        Druid(game); ns.ShowBags(); Search(game, ns, "potion")
        local w = Found(game)
        w:Hide(); w:GetScript("OnHide")(w)
        Search(game, ns, "potions"); Search(game, ns, "potion"); assert.is_false(w:IsShown())
        Search(game, ns, ""); Search(game, ns, "potion"); assert.is_true(w:IsShown())
        w:Hide(); w:GetScript("OnHide")(w)
        Search(game, ns, "sword"); assert.is_true(w:IsShown()) -- typed over it, without clearing
        assert.same({}, errors)
    end)

    it("stays open beside Send to alts, and closes with the bags", function()
        local game, ns, errors = Open()
        Druid(game); ns.ShowBags(); Search(game, ns, "potion")
        local w = Found(game)
        local at; rawset(w, "SetPoint", function(_, ...) at = { ... } end)
        ns.StartPicking(); game.RunTimers(); assert.is_true(ns.Picking()); assert.is_true(w:IsShown())
        assert.equal("BOTTOMLEFT", at[1]) -- moved out of the way
        ns.StopPicking(); game.RunTimers(); assert.is_true(w:IsShown())
        assert.equal(ns.bagWindow, at[2]) -- and back beside the bags
        ns.bagWindow:Hide(); game.RunTimers()
        assert.is_false(w:IsShown())
        assert.same({}, errors)
    end)

    it("opens on the very first search and stays open: bags, search button, then a letter at a time", function()
        local game, ns, errors = Open()
        Druid(game); ns.ShowBags(); game.RunTimers()
        ns.bagWindow.searchButton:Click()
        for _, text in ipairs({ "p", "po", "pot", "poti", "potio", "potion" }) do Search(game, ns, text) end
        for _ = 1, 5 do game.RunTimers() end
        assert.is_true(Found(game):IsShown()); assert.equal("Healing Potion", Found(game).items[1].name:GetText())
        assert.same({}, errors)
    end)

    it("opens on the first search, whether or not you're picking for an alt, and keeps your picks", function()
        local game, ns, errors = Open()
        Druid(game); ns.ShowBags(); ns.StartPicking(); ns.ChooseAlt("Alt-Forever#1")
        ns.Marks()["0:1"] = { id = CLOTH, to = "mail", who = "Alt-Forever#1" }
        for _, text in ipairs({ "po", "pot", "potion" }) do Search(game, ns, text); assert.is_true(Found(game):IsShown()) end
        assert.is_true(ns.Picking()); assert.is_true(ns.PostShown()); assert.equal("Alt-Forever#1", ns.PickingFor().key)
        Search(game, ns, ""); assert.is_false(Found(game):IsShown())
        assert.is_true(ns.Picking()); assert.equal("Alt-Forever#1", ns.Marks()["0:1"].who)
        assert.same({}, errors)
    end)

    it("looks again when the game hasn't sent an item's name yet, but not for ever", function()
        local game, ns, errors = Open()
        Druid(game); ns.ShowBags(); known = false
        Search(game, ns, "potion"); assert.equal("Looking...", Found(game).none:GetText())
        known = true; game.RunTimers(); assert.is_false(Found(game).none:IsShown())
        assert.equal(6, Found(game).items[1].total:GetText())
        assert.same({}, errors)
        local game2, ns2 = Open()
        Druid(game2); ns2.ShowBags(); known = false; Search(game2, ns2, "potion")
        for _ = 1, 40 do game2.RunTimers() end
        assert.equal(0, #game2.timers)
        assert.is_truthy(Found(game2).none:GetText():find("^Nothing in"))
    end)

    it("has no envelope for soulbound or locked items, or the other faction", function()
        local game, ns, errors = Open()
        local rec = Druid(game)
        ns.ShowBags(); Search(game, ns, "potion")
        local function Can() ns.SearchChanged(); game.RunTimers(); return Row(game, "Alt-Forever#1").post:IsShown() end
        assert.is_true(Can())
        rec.locked = { [POTION] = true }; assert.is_false(Can()); rec.locked = nil
        rec.faction = "Horde"; assert.is_false(Can()); rec.faction = "Alliance"
        rec.snapBags, rec.snapBank = Bag({ POTION, 1, true }), nil; assert.is_false(Can())
        assert.same({}, errors)
    end)

    it("asks for nothing until the tick, and the X backs out or takes it back", function()
        local game, ns, errors = Open()
        local rec = Druid(game)
        ns.ShowBags(); Search(game, ns, "potion")
        local row, note = Row(game, "Alt-Forever#1"), Found(game).note
        local function Is(...) assert.same({ ... }, { row.post:IsShown(), row.yes:IsShown(), row.no:IsShown(), note:IsShown() }) end
        Is(true, false, false, false)
        row.post:Click(); Is(false, true, true, true)
        assert.is_nil(rec.requests); assert.equal("Bags 2, Bank 4", row.count:GetText())
        assert.equal("Click the tick to ask Alt for 6, or the X to cancel.", note.text:GetText())
        row.no:Click(); Is(true, false, false, false); assert.is_nil(rec.requests)
        row.post:Click(); row.yes:Click(); Is(false, false, true, false)
        assert.equal(ns.MyKey(), rec.requests[tostring(POTION)].who); assert.equal("Asked for all", row.count:GetText())
        Search(game, ns, ""); Search(game, ns, "potion"); Is(false, false, true, false) -- still says so later
        for _, b in ipairs({ row.no, row.yes, row.post }) do b:GetScript("OnEnter")(b) end
        rec.marks = { ["0:1"] = { id = POTION, to = "mail", who = ns.MyKey() }, ["0:2"] = { id = POTION, to = "mail", who = "x" } }
        rec.requests[tostring(POTION)].seen = { ["0:1"] = true } -- they'd logged on since
        row.no:Click()
        assert.same({}, rec.requests); assert.is_nil(rec.marks["0:1"]); assert.is_table(rec.marks["0:2"])
        Is(true, false, false, false); assert.equal("Bags 2, Bank 4", row.count:GetText())
        assert.same({}, errors)
    end)

    it("leaves someone else's request alone until the tick", function()
        local game, ns, errors = Open()
        local rec = Druid(game)
        rec.requests = { [tostring(POTION)] = { who = "New-Forever#2", id = POTION, name = "Healing Potion", at = 1, want = 2 } }
        ns.ShowBags(); Search(game, ns, "potion")
        local row = Row(game, "Alt-Forever#1")
        row.post:Click(); row.no:Click()
        assert.equal("New-Forever#2", rec.requests[tostring(POTION)].who); assert.equal(2, rec.requests[tostring(POTION)].want)
        row.post:Click(); row.yes:Click()
        assert.equal(ns.MyKey(), rec.requests[tostring(POTION)].who); assert.is_nil(rec.requests[tostring(POTION)].want)
        assert.same({}, errors)
    end)

    it("lets you choose how many first, with the buttons or by typing", function()
        local shift
        local game, ns, errors = Open({ IsShiftKeyDown = function() return shift end })
        local rec = Druid(game)
        ns.ShowBags(); Search(game, ns, "potion")
        local row = Row(game, "Alt-Forever#1")
        row.post:Click()
        local note = Found(game).note
        local function Is(n) assert.equal(n, note.amount:GetText()); assert.is_truthy(note.text:GetText():find("Alt for " .. n .. ",", 1, true)) end
        Is(6); note.more:Click(); Is(6)
        note.less:Click(); Is(5)
        shift = true; note.less:Click(); Is(1); shift = false -- never none
        note.more:Click(); Is(2); note.all:Click(); Is(6)
        local function Type(t) note.amount:SetText(t); note.amount:GetScript("OnTextChanged")(note.amount, true) end
        Type("3"); Type(""); Type("0")
        note.amount:GetScript("OnEditFocusLost")(note.amount); Is(3)
        Type("50"); Is(6); Type("4"); Is(4)
        assert.is_nil(rec.requests)
        row.yes:Click()
        assert.equal(4, rec.requests[tostring(POTION)].want); assert.equal("Asked for 4", row.count:GetText())
        -- another go starts afresh, at all of them
        row.no:Click(); row.post:Click(); Is(6); row.yes:Click(); assert.is_nil(rec.requests[tostring(POTION)].want)
        assert.same({}, errors)
    end)

    it("doesn't ask how many when there's only one", function()
        local game, ns, errors = Open()
        local rec = Druid(game)
        rec.snapBags, rec.snapBank = Bag({ POTION, 1 }), nil
        ns.ShowBags(); Search(game, ns, "potion")
        local row = Row(game, "Alt-Forever#1")
        row.post:Click(); assert.is_false(Found(game).note.pick:IsShown())
        assert.equal("Click the tick to ask Alt for it, or the X to cancel.", Found(game).note.text:GetText())
        row.yes:Click(); assert.is_table(rec.requests[tostring(POTION)])
        assert.same({}, errors)
    end)

    it("has a tick on every theme, from the theme's own symbols or dBag's", function()
        local game, ns, errors = Open()
        Druid(game); ns.ShowBags(); Search(game, ns, "potion")
        local icon, file = Row(game, "Alt-Forever#1").yes.face.icon, nil
        rawset(icon, "SetTexture", function(_, f) file = f end)
        ns.SetTheme(ns.THEMES[#ns.THEMES].id); game.RunTimers()
        for _ = 1, 2 do for _, th in ipairs(ns.THEMES) do -- there and back again
            ns.SetTheme(th.id); game.RunTimers()
            assert.is_truthy(file:find(th.art and "Icons\\" .. th.art or "dbag\\Media\\Tick", 1, true), th.id .. " " .. file)
        end end
        assert.same({}, errors)
    end)

    it("opens in every theme and both frame designs", function()
        local game, ns, errors = Open()
        Druid(game); ns.ShowBags(); Search(game, ns, "potion")
        ns.MyRecord().requests = { ["2589"] = { who = "Alt-Forever#1", id = CLOTH, name = "Linen Cloth", at = 1 } }
        assert.is_true(#ns.THEMES > 15)
        for _, design in ipairs({ "full", "mini" }) do
            game.env.dCore.PickLook({ design = design })
            for _, th in ipairs(ns.THEMES) do
                ns.SetTheme(th.id); game.RunTimers()
                Found(game).Dress()
                ns.StartLocking(); game.RunTimers(); ns.StopLocking(); game.RunTimers()
            end
        end
        assert.same({}, errors)
    end)

    it("stays quick with seven full characters", function()
        local game, ns, errors = Open()
        local full = {}
        for s = 1, 100 do full[s] = { s % 2 == 0 and CLOTH or SWORD, 1 } end
        for i = 1, 6 do
            local function Big() local b = Bag(unpack(full)); b[1].size = 100; return b end
            game.env.dbagInventory["Big-Forever#" .. i] = { name = "Big" .. i, class = "MAGE", faction = "Alliance", bags = {}, bank = {}, equipped = {},
                snapBags = Big(), snapBank = { Big()[1], Big()[1] } }
        end
        ns.ShowBags(); Search(game, ns, "linen")
        assert.equal(900, Found(game).items[1].total:GetText())
        local t = os.clock()
        for _ = 1, 10 do ns.SearchChanged(); game.RunTimers() end
        assert.is_true((os.clock() - t) / 10 < 0.1)
        assert.same({}, errors)
    end)

    describe("asking for gold", function()
        local ALT, NEW, G = "Alt-Forever#1", "New-Forever#2", 10000
        local function Rich(extra)
            extra = extra or {}
            extra.IsShiftKeyDown = function() return false end
            local game, ns, errors = Open(extra)
            game.env.dbagInventory[ALT].gold = 212 * G + 4000
            game.env.dbagInventory[NEW].gold = 8512
            ns.ShowBags(); game.RunTimers()
            return game, ns, errors, ns.CharacterRecord(ALT)
        end
        local function ClickGold(game, ns)
            local hover = ns.bagWindow.moneyHover
            hover:GetScript("OnMouseUp")(hover); game.RunTimers()
        end

        it("opens from your gold in the footer, richest first, and closes the same way", function()
            local game, ns, errors = Rich()
            ClickGold(game, ns)
            local w = Found(game)
            assert.is_true(w:IsShown())
            assert.same({ "Gold", (212 * G + 4000 + 8512) .. "c" }, { w.items[1].name:GetText(), w.items[1].total:GetText() })
            local alt, new = Row(game, ALT), Row(game, NEW)
            assert.same({ "Alt One", (212 * G + 4000) .. "c", true }, { alt.name:GetText(), alt.count:GetText(), alt.purse:IsShown() })
            assert.same({ "8512c", true }, { new.count:GetText(), new.purse:IsShown() }) -- silver and copper can be asked for too
            assert.equal("Gold on 2 characters", w.total:GetText())
            assert.is_false(w.none:IsShown())
            w.items[1]:GetScript("OnEnter")(w.items[1]) -- no item to show a tooltip for
            game.Event("BAG_UPDATE_DELAYED"); game.RunTimers(); assert.is_true(w:IsShown()) -- looting doesn't close it
            ClickGold(game, ns); assert.is_false(w:IsShown())
            ClickGold(game, ns); assert.is_true(w:IsShown())
            assert.same({}, errors)
        end)

        it("asks for an amount with the envelope, the amount and the tick, and the X takes it back", function()
            local game, ns, errors, rec = Rich()
            ClickGold(game, ns)
            local w, row = Found(game), Row(game, ALT)
            row.purse:Click()
            local note = w.note
            assert.is_true(note:IsShown()); assert.is_true(note.gold:IsShown()); assert.is_false(note.how:IsShown())
            local p = note.gold -- Tab goes round the three coins
            local focus
            for _, k in ipairs({ "gold", "silver", "copper" }) do rawset(p[k], "SetFocus", function() focus = k end) end
            p.gold:GetScript("OnTabPressed")(p.gold); assert.equal("silver", focus)
            p.silver:GetScript("OnTabPressed")(p.silver); assert.equal("copper", focus)
            p.copper:GetScript("OnTabPressed")(p.copper); assert.equal("gold", focus)
            assert.equal("How much?", note.label:GetText())
            local ALL = 212 * G + 4000 - 30 -- all they have, less the postage
            assert.equal("Click the tick to ask Alt for " .. ALL .. "c, or the X to cancel.", note.text:GetText())
            assert.same({ 212, 39, 70 }, { note.gold.gold:GetText(), note.gold.silver:GetText(), note.gold.copper:GetText() })
            assert.is_nil(rec.goldRequests) -- nothing before the tick
            local function Type(g, s, c)
                local m = note.gold
                m.gold:SetText(g); m.silver:SetText(s); m.copper:SetText(c)
                m.copper:GetScript("OnTextChanged")(m.copper, true)
            end
            Type("150", "50", "3")
            assert.equal("Click the tick to ask Alt for 1505003c, or the X to cancel.", note.text:GetText())
            Type("999", "0", "0") -- more than they can send: all of it
            assert.equal("Click the tick to ask Alt for " .. ALL .. "c, or the X to cancel.", note.text:GetText())
            Type("", "", "") -- nothing typed yet: never nothing
            assert.equal("Click the tick to ask Alt for 1c, or the X to cancel.", note.text:GetText())
            Type("0", "45", "0"); note.gold.all:Click()
            assert.equal("Click the tick to ask Alt for " .. ALL .. "c, or the X to cancel.", note.text:GetText())
            Type("0", "45", "0")
            note.gold.silver:GetScript("OnEnterPressed")(note.gold.silver) -- Enter in a coin box is the tick
            assert.same({ who = ns.MyKey(), want = 4500, at = 1000 }, rec.goldRequests[ns.MyKey()])
            assert.equal("Asked for 4500c", row.count:GetText())
            assert.same({ false, false, true }, { row.purse:IsShown(), row.yes:IsShown(), row.no:IsShown() })
            assert.is_false(note:IsShown())
            row.no:Click()
            assert.is_nil(rec.goldRequests[ns.MyKey()]); assert.is_true(row.purse:IsShown())
            -- All: everything they can send
            row.purse:Click(); row.yes:Click()
            assert.equal(ALL, rec.goldRequests[ns.MyKey()].want)
            -- and backing out with the X asks for nothing
            row.no:Click(); row.purse:Click(); row.no:Click()
            assert.is_nil(rec.goldRequests[ns.MyKey()])
            assert.same({}, errors)
        end)

        it("heads the list when you search for gold, and leaves an item's amount as it was", function()
            local game, ns, errors = Rich()
            Druid(game)
            Search(game, ns, "Gold")
            local w = Found(game)
            assert.equal("Gold", w.items[1].name:GetText()); assert.is_true(Row(game, ALT).purse:IsShown())
            Search(game, ns, "potion")
            assert.equal("Healing Potion", w.items[1].name:GetText())
            Row(game, ALT).post:Click()
            assert.is_true(w.note.how:IsShown()); assert.is_false(w.note.gold:IsShown())
            assert.equal("How many?", w.note.label:GetText())
            ClickGold(game, ns) -- with a search on, gold joins it
            assert.same({ "Gold", "Healing Potion" }, { w.items[1].name:GetText(), w.items[2].name:GetText() })
            assert.equal("6 elsewhere, on 1 character", w.total:GetText())
            Search(game, ns, "potio"); assert.equal("Healing Potion", w.items[1].name:GetText()) -- a new search: back to following it
            Search(game, ns, ""); assert.is_false(w:IsShown())
            assert.same({}, errors)
        end)

        it("has a coin purse beside each alt in the character list, which opens their amount", function()
            local game, ns, errors, rec = Rich()
            ns.OpenCharacterMenu()
            local function Listed(key)
                for _, f in ipairs(game.frames) do if f.ask and f.forget and f.key == key and f:IsShown() then return f end end
            end
            assert.is_true(Listed(ALT).ask:IsShown()); assert.is_true(Listed(NEW).ask:IsShown())
            assert.is_false(Listed(ns.MyKey()).ask:IsShown()) -- not yourself
            Listed(ALT).ask:Click(); game.RunTimers()
            local w, row = Found(game), Row(game, ALT)
            assert.is_true(w:IsShown()); assert.equal("Gold", w.items[1].name:GetText())
            assert.is_true(w.note:IsShown()); assert.is_true(row.yes:IsShown()) -- their amount, ready to tick
            assert.is_nil(rec.goldRequests)
            row.yes:Click()
            local asked = rec.goldRequests[ns.MyKey()].want
            assert.equal(212 * G + 4000 - 30, asked)
            -- the list says so, and the purse now opens the window without a new amount
            ns.OpenCharacterMenu()
            assert.truthy(Listed(ALT).info:GetText():find("Asked for " .. asked .. "c", 1, true))
            Listed(ALT).ask:Click(); game.RunTimers()
            assert.is_false(w.note:IsShown()); assert.is_true(Row(game, ALT).no:IsShown())
            assert.equal(asked, rec.goldRequests[ns.MyKey()].want)
            -- none for an alt the postage would clean out, or on the other faction
            game.env.dbagInventory[NEW].gold = 30
            game.env.dbagInventory[ALT].faction = "Horde"
            ns.OpenCharacterMenu()
            assert.is_false(Listed(NEW).ask:IsShown()); assert.is_false(Listed(ALT).ask:IsShown())
            assert.same({}, errors)
        end)

        it("sends gold from an alt's pouch in Send to alts: purse, amount, tick, Send now", function()
            local game, ns, errors = Rich({ SetSendMailMoney = function() end })
            game.env.SetSendMailMoney = function(c) game.letterMoney = c end
            game.env.GetSendMailPrice = function() return 30 end
            local rec = ns.MyRecord()
            ns.StartPicking(); game.RunTimers()
            AltRow(game, ALT):Click(); game.RunTimers() -- their pouch opens
            local pouch = AltRow(game, ALT)
            assert.is_true(pouch.purse:IsShown()); assert.is_false(pouch.coins:IsShown())
            pouch.purse:Click()
            assert.is_true(pouch.coins:IsShown()); assert.is_false(pouch.purse:IsShown())
            local pick = pouch.coins.pick
            assert.same({ 1, 0, 0 }, { pick.gold:GetText(), pick.silver:GetText(), pick.copper:GetText() }) -- 1 gold to start from
            assert.is_nil(rec.goldRequests) -- nothing before the tick
            pick.gold:SetText("25"); pick.silver:SetText("50"); pick.copper:SetText("0")
            pick.gold:GetScript("OnTextChanged")(pick.gold, true)
            pick.gold:GetScript("OnEnterPressed")(pick.gold) -- Enter sends it, like the tick
            assert.same({ who = ALT, want = 255000, at = 1000, gift = true }, rec.goldRequests[ALT])
            assert.equal(255000, ns.GoldGift(ALT)); assert.is_false(pouch.coins:IsShown())
            assert.is_nil(ns.RequestStrip()) -- your own idea: nothing to be told
            -- more than you have: all you can send
            pouch.purse:Click()
            pick.gold:SetText("9999"); pick.gold:GetScript("OnTextChanged")(pick.gold, true)
            pouch.coins.yes:Click()
            assert.equal(1000000 - 30, ns.GoldGift(ALT))
            -- the purse again, then the X: no gold after all
            pouch.purse:Click(); pouch.coins.no:Click()
            assert.is_nil(ns.GoldGift(ALT)); assert.is_nil(rec.goldRequests[ALT])
            -- and the X on a new amount just closes it
            pouch.purse:Click(); pouch.coins.no:Click(); assert.is_false(pouch.coins:IsShown())
            -- set it, go to a mailbox, one click
            pouch.purse:Click()
            pick.gold:SetText("5"); pick.silver:SetText("0"); pick.gold:GetScript("OnTextChanged")(pick.gold, true)
            pouch.coins.yes:Click()
            ns.DonePicking(); game.RunTimers()
            game.Event("MAIL_SHOW"); game.RunTimers()
            pouch = AltRow(game, ALT)
            assert.is_true(pouch.send:IsShown()); assert.equal("50000c · 1 letter", pouch.info:GetText())
            pouch.send:Click(); game.RunTimers(); game.RunTimers()
            assert.same({ "Alt One", 50000 }, { game.posted[1].to, game.posted[1].money })
            game.LetterGoes(); game.RunTimers()
            assert.is_nil(rec.goldRequests[ALT]); assert.equal(1, #game.posted)
            assert.equal(1000000 - 50000 - 30, game.money)
            assert.same({}, errors)
        end)

        it("leaves gold you chose to send alone when you say Not now to what was asked for", function()
            local _, ns, errors = Rich()
            local rec = ns.MyRecord()
            rec.goldRequests = { [NEW] = { who = NEW, want = 7, at = 1 } }
            ns.SendGold(ALT, 50000)
            ns.RequestStrip().click("RightButton") -- no, for good
            assert.is_nil(rec.goldRequests[NEW]); assert.equal(50000, ns.GoldGift(ALT))
            assert.equal(50000, ns.GoldQueue()[ALT])
            -- what you choose replaces what they asked for
            rec.goldRequests[NEW] = { who = NEW, want = 7, at = 1 }
            ns.SendGold(NEW, 900); assert.equal(900, ns.GoldQueue()[NEW])
            ns.CancelSendGold(NEW); assert.is_nil(rec.goldRequests[NEW])
            assert.same({}, errors)
        end)

        it("says so when nobody else has any, and offers no envelope to the other faction", function()
            local game, ns, errors = Open()
            ns.ShowBags(); game.RunTimers()
            ClickGold(game, ns)
            local w = Found(game)
            assert.is_true(w.none:IsShown()); assert.equal("None of your other characters has any gold.", w.none:GetText())
            ClickGold(game, ns)
            game.env.dbagInventory[ALT].gold = 50 * G
            game.env.dbagInventory[ALT].faction = "Horde"
            ClickGold(game, ns)
            assert.is_false(Row(game, ALT).purse:IsShown()); assert.equal("faction", Row(game, ALT).why)
            -- and none to an alt the postage would clean out
            game.env.dbagInventory[ALT].faction, game.env.dbagInventory[ALT].gold = "Alliance", 30
            game.env.dbagInventory[NEW].gold = 31
            ClickGold(game, ns); ClickGold(game, ns)
            assert.is_false(Row(game, ALT).purse:IsShown()); assert.equal("poor", Row(game, ALT).why)
            assert.is_true(Row(game, NEW).purse:IsShown())
            assert.same({}, errors)
        end)

        it("is ready on the alt at a mailbox, says so, and goes with one click", function()
            local game, ns, errors = Open({ SetSendMailMoney = function() end })
            game.env.SetSendMailMoney = function(c) game.letterMoney = c end
            game.env.GetSendMailPrice = function() return 30 end
            local rec = ns.MyRecord()
            rec.goldRequests = { [ALT] = { who = ALT, want = 50 * G, at = 1 }, ["Gone-Forever#9"] = { who = "Gone-Forever#9", want = 5, at = 1 } }
            game.Event("PLAYER_LOGIN"); rec = ns.MyRecord(); game.RunTimers()
            local function Said() local s = ns.UpdateStrip(ns.bagWindow); return s and s.text:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
            assert.equal("Alt One wants " .. 50 * G .. "c. Ready to send at a mailbox.", Said())
            local n = 0
            for _, line in ipairs(game.printed) do if line:find("wants " .. 50 * G .. "c", 1, true) then n = n + 1 end end
            assert.equal(1, n)
            game.Event("MAIL_SHOW"); game.RunTimers()
            local pouch = AltRow(game, ALT)
            assert.is_true(pouch.send:IsShown())
            assert.equal(50 * G .. "c · 1 letter", pouch.info:GetText())
            pouch.send:Click(); game.RunTimers(); game.RunTimers()
            assert.same({ "Alt One", 50 * G }, { game.posted[1].to, game.posted[1].money })
            game.LetterGoes(); game.RunTimers(); game.Event("BAG_UPDATE_DELAYED"); game.RunTimers()
            assert.is_nil(rec.goldRequests[ALT]); assert.is_nil(Said())
            assert.equal(1, #game.posted)
            assert.same({}, errors)
        end)

        -- The game's answer can be missed. The same gold must never be posted twice.
        describe("when dBag can't tell whether the letter went", function()
            -- on the alt at a mailbox, Send now pressed, the letter handed to the game
            local function Sending(want, extra)
                extra = extra or {}
                extra.SetSendMailMoney = function() end
                local game, ns, errors = Open(extra)
                game.env.SetSendMailMoney = function(c) game.letterMoney = c end
                game.env.GetSendMailPrice = function() return 30 end
                local rec = ns.MyRecord()
                rec.goldRequests = { [ALT] = { who = ALT, want = want or 50 * G, at = 1 } }
                game.Event("PLAYER_LOGIN"); rec = ns.MyRecord(); game.RunTimers()
                game.Event("MAIL_SHOW"); game.RunTimers()
                AltRow(game, ALT).send:Click(); game.RunTimers(); game.RunTimers()
                return game, ns, errors, rec
            end
            -- the letter really leaves, with or without the game saying so
            local function Leaves(game, quietly)
                local money = game.letterMoney
                game.money = game.money - money - 30
                game.letterMoney, game.letter = nil, {}
                game.Event("PLAYER_MONEY")
                if not quietly then game.Event("MAIL_SEND_SUCCESS") end
            end
            local function Later(game, sec) game.now = game.now + sec end
            local function Offered(ns) return ns.GoldQueue()[ALT] end

            it("notes the gold as leaving before the letter goes", function()
                local game, _, errors, rec = Sending()
                assert.equal(1, #game.posted)
                assert.same({ 50 * G, 1000000 }, { rec.goldRequests[ALT].out.n, rec.goldRequests[ALT].out.had })
                assert.same({}, errors)
            end)

            it("doesn't post it again when the mailbox closes before the answer", function()
                local game, ns, errors, rec = Sending()
                game.Event("MAIL_CLOSED")
                Leaves(game) -- the answer comes too late to be heard
                assert.is_nil(rec.goldRequests[ALT])
                Later(game, 60); game.Event("MAIL_SHOW"); game.RunTimers()
                assert.is_nil(Offered(ns))
                assert.is_false(ns.PostShown()); assert.equal(0, #ns.MailQueue()) -- nothing waiting, so no list
                assert.equal(1, #game.posted)
                assert.same({}, errors)
            end)

            it("doesn't offer it straight away at a mailbox reopened before your gold has changed", function()
                local game, ns, errors, rec = Sending()
                game.Event("MAIL_CLOSED"); game.Event("MAIL_SHOW"); game.RunTimers()
                assert.is_nil(Offered(ns)) -- too soon to know
                Leaves(game, true)
                Later(game, 60); assert.is_nil(Offered(ns)); assert.is_nil(rec.goldRequests[ALT])
                assert.same({}, errors)
            end)

            it("doesn't post it again when an unrelated error stops dBag waiting and the letter goes anyway", function()
                local game, ns, errors, rec = Sending()
                game.Event("UI_ERROR_MESSAGE", 50, "Inventory is full.")
                game.RunTimers() -- dBag gives up on the letter
                assert.equal("failed", (ns.MailResult(ALT)))
                assert.is_nil(Offered(ns))
                Leaves(game)
                assert.is_nil(rec.goldRequests[ALT])
                Later(game, 60); assert.is_nil(Offered(ns))
                assert.same({}, errors)
            end)

            it("doesn't post it again when the game never answers and you press Send now once more", function()
                local game, ns, errors, rec = Sending()
                Leaves(game, true) -- it went, but nothing said so
                game.RunTimers()   -- no answer: "press Send on the mail window"
                local pouch = AltRow(game, ALT)
                if pouch and pouch.send:IsShown() then pouch.send:Click(); game.RunTimers(); game.RunTimers() end
                ns.PostTo(ALT); game.RunTimers(); game.RunTimers()
                assert.equal(1, #game.posted)
                assert.is_nil(rec.goldRequests[ALT])
                assert.same({}, errors)
            end)

            it("posts it after all when the game never answers and your gold never left", function()
                local game, ns, errors, rec = Sending()
                game.RunTimers() -- no answer
                assert.equal("manual", (ns.MailResult(ALT)))
                game.env.ClearSendMail(); game.letterMoney = nil
                ns.PostTo(ALT); game.RunTimers(); game.RunTimers()
                assert.equal(2, #game.posted); assert.equal(50 * G, game.posted[2].money)
                Leaves(game); game.RunTimers()
                assert.is_nil(rec.goldRequests[ALT]); assert.equal(1000000 - 50 * G - 30, game.money)
                assert.same({}, errors)
            end)

            it("ends the request after a /reload in the middle of a letter, whichever way it went", function()
                for _, went in ipairs({ true, false }) do
                    local game, ns, errors = Sending(); local rec
                    if went then game.money = game.money - 50 * G - 30 end
                    game.Event("MAIL_CLOSED")
                    game.Event("PLAYER_LOGIN"); rec = ns.MyRecord(); game.RunTimers()
                    assert.is_nil(rec.goldRequests[ALT])
                    Later(game, 60); assert.is_nil(Offered(ns))
                    assert.same({}, errors)
                end
            end)

            it("isn't fooled by gold you pick up after the letter has gone", function()
                local game, ns, errors, rec = Sending()
                game.Event("MAIL_CLOSED")
                Leaves(game, true)
                game.money = game.money + 80 * G; game.Event("PLAYER_MONEY") -- more than went out
                Later(game, 60); assert.is_nil(Offered(ns)); assert.is_nil(rec.goldRequests[ALT])
                assert.same({}, errors)
            end)

            it("keeps the request when the game really refuses the letter, and offers it again at once", function()
                local game, ns, errors, rec = Sending()
                game.Event("UI_ERROR_MESSAGE", 464, "Cannot find mail recipient")
                game.Event("MAIL_FAILED")
                assert.equal("failed", (ns.MailResult(ALT)))
                assert.same({ 50 * G, nil }, { rec.goldRequests[ALT].want, rec.goldRequests[ALT].out })
                assert.equal(50 * G, Offered(ns))
                assert.equal(1000000, game.money)
                assert.same({}, errors)
            end)

            it("offers it again a moment after the mailbox closed on a letter that never went", function()
                local game, ns, errors, rec = Sending()
                game.Event("MAIL_CLOSED")
                assert.is_nil(Offered(ns))
                Later(game, 4); assert.equal(50 * G, Offered(ns))
                -- and if it turns out to have gone after all, that's still noticed
                game.money = game.money - 50 * G - 30; game.Event("PLAYER_MONEY")
                assert.is_nil(rec.goldRequests[ALT])
                assert.same({}, errors)
            end)

            it("takes the gold off the request once, whichever of the game's two answers comes first", function()
                local PART = 1000000 - 30 -- all this character can pay
                for _, want in ipairs({ 50 * G, 150 * G, 250 * G }) do
                    for _, moneyFirst in ipairs({ true, false }) do
                        local game, ns, errors, rec = Sending(want)
                        local sent = math.min(want, PART)
                        assert.equal(sent, game.posted[1].money)
                        game.money = game.money - sent - 30
                        game.letterMoney, game.letter = nil, {}
                        if moneyFirst then game.Event("PLAYER_MONEY"); game.Event("MAIL_SEND_SUCCESS")
                        else game.Event("MAIL_SEND_SUCCESS"); game.Event("PLAYER_MONEY") end
                        game.RunTimers(); game.RunTimers()
                        local left = rec.goldRequests[ALT]
                        if want > PART then assert.same({ want - PART, nil }, { left.want, left.out })
                        else assert.is_nil(left) end
                        assert.equal("sent", (ns.MailResult(ALT)))
                        assert.equal(1, #game.posted)
                        assert.same({}, errors)
                    end
                end
            end)

            it("keeps asking for the rest when only part could be paid, and never repeats the part that went", function()
                local game, ns, errors, rec = Sending(150 * G) -- this character has 100g
                assert.equal(1000000 - 30, game.posted[1].money)
                game.Event("MAIL_CLOSED")
                Leaves(game) -- too late to be heard
                assert.same({ 150 * G - (1000000 - 30), nil }, { rec.goldRequests[ALT].want, rec.goldRequests[ALT].out })
                assert.equal(0, game.money)
                Later(game, 60); assert.equal(150 * G - (1000000 - 30), Offered(ns))
                assert.same({}, errors)
            end)
        end)

        it("is put off with Not now until you next log on, or for good with a right-click", function()
            local game, ns, errors = Open()
            local rec = ns.MyRecord()
            rec.goldRequests = { [ALT] = { who = ALT, want = 50 * G, at = 1 } }
            game.Event("PLAYER_LOGIN"); rec = ns.MyRecord(); game.RunTimers()
            local strip = ns.RequestStrip()
            strip.click("LeftButton")
            assert.is_nil(ns.RequestStrip()); assert.same({}, ns.GoldQueue()); assert.is_table(rec.goldRequests[ALT])
            assert.equal(0, #ns.MailQueue())
            assert.same({}, errors)
        end)
    end)

    describe("on the character who has it", function()
        local ALT = "Alt-Forever#1"
        -- logs on to a character who's been asked for their linen
        local function Asked(before)
            local game, ns, errors = Open()
            local rec = ns.MyRecord()
            rec.requests = { [tostring(CLOTH)] = { who = ALT, id = CLOTH, name = "Linen Cloth", at = 1 } }
            rec.snapBank = Bag({ CLOTH, 4 })
            if before then before(game, ns, rec) end
            game.Event("PLAYER_LOGIN"); rec = ns.MyRecord(); game.RunTimers()
            return game, ns, errors, rec
        end
        local function Said(ns) local s = ns.UpdateStrip(ns.bagWindow); return s and s.text:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end

        it("has it picked at login, says so once, and sends it with one click", function()
            local game, ns, errors, rec = Asked()
            assert.equal(ALT, ns.MailWho(0, 1, CLOTH)); assert.equal(ALT, ns.MailWho(0, 3, CLOTH))
            assert.equal("Alt One wants Linen Cloth x29. 4 are in your bank.", Said(ns))
            local n = 0
            for _, line in ipairs(game.printed) do if line:find("wants Linen Cloth", 1, true) then n = n + 1 end end
            assert.equal(1, n)
            rec.snapBank = nil; game.Event("BAG_UPDATE_DELAYED"); game.RunTimers()
            game.Event("MAIL_SHOW"); game.RunTimers()
            assert.equal("Alt One wants Linen Cloth x25. Ready to send.", Said(ns))
            AltRow(game, ALT).send:Click(); game.RunTimers(); game.RunTimers()
            assert.equal("Alt One", game.posted[1].to)
            game.LetterGoes(); game.RunTimers(); game.Event("BAG_UPDATE_DELAYED"); game.RunTimers()
            assert.same({}, rec.requests); assert.is_nil(Said(ns))
            assert.same({}, errors)
        end)

        it("keeps asking for what's still in the bank after the first letter", function()
            local game, ns, errors, rec = Asked()
            game.Event("MAIL_SHOW"); game.RunTimers()
            AltRow(game, ALT).send:Click(); game.RunTimers(); game.RunTimers()
            game.LetterGoes(); game.RunTimers(); game.Event("BAG_UPDATE_DELAYED"); game.RunTimers()
            assert.is_table(rec.requests[tostring(CLOTH)])
            assert.equal("Alt One wants Linen Cloth x4. They're in your bank.", Said(ns))
            assert.same({}, errors)
        end)

        it("lets you keep a stack by taking it off", function()
            local game, ns, errors, rec = Asked()
            ns.MailTakeOff(0, 1, CLOTH)
            for _ = 1, 3 do game.Event("BAG_UPDATE_DELAYED"); game.RunTimers() end
            assert.is_nil(ns.MailWho(0, 1, CLOTH)); assert.equal(ALT, ns.MailWho(0, 3, CLOTH))
            assert.same({}, rec.requests)
            assert.same({}, errors)
        end)

        local function Want(n) return function(_, _, rec) rec.requests[tostring(CLOTH)].want = n; rec.snapBank = nil end end
        local function SendAll(game)
            AltRow(game, ALT).send:Click()
            for _ = 1, 30 do
                game.RunTimers(); game.Event("BAG_UPDATE_DELAYED")
                if game.posted and #game.posted > (game.gone or 0) then game.gone = #game.posted; game.LetterGoes() end
            end
        end
        local function Sent(game)
            local n = 0
            for _, p in ipairs(game.posted or {}) do n = n + (p.count or 0) end
            return n
        end

        it("splits a stack at the mailbox and sends only what was asked for", function()
            split = true
            local game, ns, errors, rec = Asked(Want(7))
            split = nil
            assert.equal("Alt One wants Linen Cloth x7. Ready to send at a mailbox.", Said(ns))
            game.Event("MAIL_SHOW"); game.RunTimers()
            assert.equal(20, game.env.C_Container.GetContainerItemInfo(0, 1).stackCount) -- untouched until Send now
            SendAll(game)
            assert.equal(1, #game.posted); assert.equal(7, Sent(game))
            assert.equal(18, game.Count(CLOTH)); assert.same({}, rec.requests); assert.same({}, ns.Marks())
            assert.is_nil(Said(ns)); assert.same({}, errors)
        end)

        it("sends nothing, and says why, when a stack can't be split", function()
            local game, _, errors, rec = Asked(Want(3))
            game.Event("MAIL_SHOW"); game.RunTimers()
            SendAll(game)
            assert.is_nil(game.posted); assert.equal(25, game.Count(CLOTH)); assert.equal(3, rec.requests[tostring(CLOTH)].want)
            assert.same({}, errors)
            split = true
            local game2, _, errors2 = Asked(Want(3))
            split = nil
            local free = game2.env.C_Container.GetContainerNumFreeSlots
            game2.env.C_Container.GetContainerNumFreeSlots = function(b) return 0, select(2, free(b)) end
            game2.Event("MAIL_SHOW"); game2.RunTimers(); SendAll(game2)
            assert.is_nil(game2.posted); assert.equal(25, game2.Count(CLOTH)); assert.same({}, errors2)
            local said = false
            for _, line in ipairs(game2.printed) do said = said or line:find("needs a free bag slot", 1, true) end
            assert.is_truthy(said)
        end)

        it("Not now puts it off until you next log on; a right-click ends it", function()
            local game, ns, errors, rec = Asked()
            local strip = ns.UpdateStrip(ns.bagWindow)
            strip.link:GetScript("OnClick")(strip.link, "LeftButton")
            game.Event("BAG_UPDATE_DELAYED"); game.RunTimers()
            assert.is_nil(Said(ns)); assert.same({}, ns.Marks()); assert.is_table(rec.requests[tostring(CLOTH)])
            local game2, ns2, errors2, rec2 = Asked()
            strip = ns2.UpdateStrip(ns2.bagWindow)
            strip.link:GetScript("OnClick")(strip.link, "RightButton")
            game2.Event("BAG_UPDATE_DELAYED"); game2.RunTimers()
            assert.same({}, rec2.requests); assert.same({}, ns2.Marks())
            assert.same({}, errors); assert.same({}, errors2)
        end)

        it("does nothing for a locked item, or an alt who's been forgotten or changed sides", function()
            for _, change in ipairs({
                function(_, _, rec) rec.locked[CLOTH] = true end,
                function(game) game.env.dbagInventory[ALT] = nil end,
                function(game) game.env.dbagInventory[ALT].faction = "Horde" end,
            }) do
                local _, ns, errors, rec = Asked(change)
                assert.same({}, ns.Marks()); assert.same({}, rec.requests); assert.same({}, errors)
            end
        end)
    end)

    it("only draws pictures that dBag or dCore really has, in every theme", function()
        forever.pictures = {}
        local game, ns, errors = Load()
        for _, design in ipairs({ "full", "mini" }) do
            game.env.dCore.PickLook({ design = design })
            for _, th in ipairs(ns.THEMES) do ns.SetTheme(th.id); ns.ShowBags(); game.RunTimers() end
        end
        ns.bagWindow.find:Open(); ns.CloseSearch(); ns.LockBadge(ns.bagWindow); ns.ToggleSettings(); game.RunTimers()
        local checked = 0
        for file in pairs(forever.pictures) do
            local own = file:match("^Interface\\AddOns\\dbag\\(.+)$")
            if own then
                own = own:gsub("\\", "/")
                local f = io.open(own, "rb") or io.open(own .. ".tga", "rb")
                assert.is_truthy(f, file); f:close(); checked = checked + 1
            elseif file:find("AddOns\\dCore\\", 1, true) then
                assert.is_truthy(helper.DCoreFile(file), file); checked = checked + 1
            end
        end
        assert.is_true(checked > 100, checked)
        assert.same({}, errors)
    end)
end)

-- Updating from 1.6.1: the theme, frame design and font move to dCore, and
-- everything else stays where it was. fixtures/settings-1.6.1.lua is a file
-- 1.6.1 saved in game.
describe("settings from 1.6.1", function()
    local function Copy(v)
        if type(v) ~= "table" then return v end
        local out = {}
        for k, x in pairs(v) do out[k] = Copy(x) end
        return out
    end
    local function Saved()
        local env = {}
        setfenv(assert(loadfile("tests/fixtures/settings-1.6.1.lua")), env)()
        return env
    end
    -- Logs in on one character with these saved settings, and opens the bags
    local function LogIn(saved, key)
        local rec = saved.dbagInventory[key]
        local game, ns, errors = Load({ dbagDB = saved.dbagDB, dbagInventory = saved.dbagInventory, dCoreDB = saved.dCoreDB,
            UnitGUID = function() return key:match("#(.+)$") end, UnitName = function() return rec.name, rec.surname end, GetRealmName = function() return "" end, -- as Forever does
            UnitClass = function() return rec.class, rec.class end })
        ns.ShowBags()
        game.RunTimers()
        assert.same({}, errors)
        saved.dCoreDB = game.env.dCoreDB
        return ns, game.env.dCore
    end
    local KEYS = { "Alda-#Player-1-0000000A", "Brisa-#Player-1-0000000B", "Corin-#Player-1-0000000C" }

    it("gives each character its own theme, and them all the same font and frame design", function()
        local saved = Saved()
        for i, theme in ipairs({ "druid", "mage", "hunterpack" }) do
            local ns, dCore = LogIn(saved, KEYS[i])
            assert.equal(theme, ns.Theme().id)
            assert.equal("philosopherall", dCore.LookFont().id)
            assert.equal("mini", dCore.LookDesign())
        end
    end)

    it("keeps a theme that isn't the class's own", function()
        local saved = Saved()
        saved.dbagInventory[KEYS[2]].theme = "ironforge"
        assert.equal("ironforge", (LogIn(saved, KEYS[2])).Theme().id)
    end)

    it("keeps Blizzard's theme, the game's font and the full frames", function()
        local saved = Saved()
        local native
        for _, t in ipairs((LogIn(Saved(), KEYS[1])).THEMES) do if t.native then native = t.id end end
        saved.dbagInventory[KEYS[1]].theme, saved.dbagDB.font, saved.dbagDB.frameDesign = native, "game", "full"
        local ns, dCore = LogIn(saved, KEYS[1])
        assert.equal(native, ns.Theme().id)
        assert.equal("game", dCore.LookFont().id)
        assert.equal("full", dCore.LookDesign())
    end)

    it("changes nothing else, and leaves the old look there for going back to 1.6.1", function()
        local before, saved = Saved(), Saved()
        for _, key in ipairs(KEYS) do LogIn(saved, key) end
        local after = Copy(saved.dbagDB)
        assert.equal("ctrlright", after.keys.keep) -- the new shortcut
        assert.is_true(after.junkCoin) -- new since: the coin on junk starts on
        assert.is_false(after.autoRepair) -- new since: Auto-repair starts off, as it spends gold
        after.keys.keep, after.seenVersion, after.junkCoin, after.autoRepair = nil, before.dbagDB.seenVersion, nil, nil
        assert.same(before.dbagDB, after)
        for _, key in ipairs(KEYS) do
            local was, now = before.dbagInventory[key], saved.dbagInventory[key]
            for _, field in ipairs({ "name", "surname", "class", "theme", "bank" }) do
                assert.same(was[field], now[field], key .. " " .. field)
            end
            assert.same({}, now.locked)
        end
    end)

    it("doesn't take a click you already use for the new lock shortcut", function()
        local saved = Saved()
        saved.dbagDB.keys.vendor = "ctrlright"
        LogIn(saved, KEYS[1])
        assert.equal("ctrlright", saved.dbagDB.keys.vendor)
        assert.equal("off", saved.dbagDB.keys.keep)
    end)

    it("doesn't undo a look picked since in the shared settings", function()
        local saved = Saved()
        local _, dCore = LogIn(saved, KEYS[1])
        dCore.PickLook({ theme = "ironforge", font = "marcellus", design = "full" })
        local ns, again = LogIn(saved, KEYS[1])
        assert.equal("ironforge", ns.Theme().id)
        assert.equal("marcellus", again.LookFont().id)
        assert.equal("full", again.LookDesign())
    end)
end)

-- Update notes: shown in dCore's window, or a line in chat if dCore is too old
describe("update notes", function()
    local with = helper.Old() == "0.5.0" and pending or it -- these need dCore's window
    local LINE = "dBag 1.7.0 is installed. Update dCore to see what's new."
    -- Logs in, and waits for the few seconds before notes are shown
    local function LogIn(db, extra)
        local all = { VERSION = "1.7.0", dbagDB = db }
        for k, v in pairs(extra or {}) do all[k] = v end
        local game, ns, errors = Load(all)
        game.RunTimers()
        assert.same({}, errors)
        return game, ns, game.env.dbagDB, game.env.dCore
    end
    local function Said(game)
        local n = 0
        for _, line in ipairs(game.printed) do if tostring(line):find("Update dCore to see", 1, true) then n = n + 1 end end
        return n
    end
    local function Section(w, name) for _, s in ipairs(w.sections) do if s.title == name then return s end end end
    -- dCore 0.6.0 has the window, but dBag's own tick and buttons for it on its General
    -- page. A newer one has them on its Help tab, and dBag's page has none
    local onPage = helper.Old() == "0.6.0" and it or pending
    -- dBag's General page, and the tick on it
    local function Setting(game, ns)
        ns.OpenSettings(); game.RunTimers()
        for _, f in ipairs(game.frames) do
            if f.label and f.tick and f.label:GetText() == "Show what's new after updates" then return f end
        end
    end
    local function HasButton(game, words)
        for _, f in ipairs(game.frames) do if f.GetText and f:GetText() == words then return true end end
        return false
    end

    with("opens dCore's window once after an update, with every release missed", function()
        local _, ns, db, dCore = LogIn({ seenVersion = "1.6.0" })
        local w = dCore.NewsWindow()
        assert.is_true(w:IsShown())
        local s = Section(w, "dBag")
        -- these tests log in as 1.7.0, so newer notes are left out
        local notes
        for _, release in ipairs(ns.CHANGELOG) do if release.version == "1.7.0" then notes = release.notes end end
        assert.equal("1.7.0", s.entries[1].version); assert.equal(notes, s.entries[1].notes)
        assert.equal("1.6.1", s.entries[2].version); assert.equal(2, #s.entries)
        assert.equal("1.7.0", db.seenVersion)
        local again, _, _, same = LogIn(db)
        assert.is_nil(same.NewsWindow()); assert.equal(0, Said(again))
    end)

    with("welcomes a brand-new install", function()
        local _, _, db, dCore = LogIn(nil)
        assert.is_truthy(Section(dCore.NewsWindow(), "Welcome to dBag"))
        assert.equal("1.7.0", db.seenVersion)
    end)

    with("keeps notes off for someone who had turned them off", function()
        local game, ns, db, dCore = LogIn({ seenVersion = "1.6.1", showNotes = false })
        assert.is_nil(dCore.NewsWindow()); assert.is_false(dCore.WantsNews()); assert.equal("1.7.0", db.seenVersion)
        local tick = Setting(game, ns)
        if helper.Old() then assert.is_false(tick.tick:IsShown()) else assert.is_nil(tick) end
    end)

    with("opens from /dbag changes and Settings, with dBag first", function()
        local game, ns, _, dCore = LogIn({ seenVersion = "1.7.0" })
        assert.is_nil(dCore.NewsWindow())
        game.env.SlashCmdList.DBAG("changes")
        assert.equal("dBag", dCore.NewsWindow().sections[1].title); assert.equal(3, #dCore.NewsWindow().sections[1].entries)
        Setting(game, ns)
        assert.equal(helper.Old() == "0.6.0", HasButton(game, "What's new")) -- on dCore's Help tab since
    end)

    onPage("keeps the tick in Settings and the one in the window the same, whichever is clicked", function()
        for _, first in ipairs({ "settings", "news" }) do
            local game, ns, _, dCore = LogIn({ seenVersion = "1.7.0" })
            if first == "news" then dCore.ShowNews("dRotation") end -- opened by another addon
            local tick = Setting(game, ns)
            if first == "settings" then ns.ShowWhatsNew() end
            local keep = dCore.NewsWindow().keep
            local function Both(on)
                assert.equal(on, dCore.WantsNews()); assert.equal(on, tick.tick:IsShown()); assert.equal(on, keep.tick:IsShown())
            end
            Both(true)
            keep:Click(); Both(false)
            tick:Click(); Both(true)
            tick:Click(); Both(false)
            keep:Click(); Both(true)
        end
    end)

    describe("with dCore 0.5.0", function()
        local OLD = { OLD_DCORE = true }
        it("says so in chat once, and opens nothing", function()
            local game, _, db = LogIn({ seenVersion = "1.6.1" }, OLD)
            assert.equal(1, Said(game)); assert.equal(LINE, game.printed[#game.printed])
            assert.equal("1.7.0", db.seenVersion)
            assert.equal(0, Said((LogIn(db, OLD))))
        end)

        it("says nothing on a new install, or with notes turned off", function()
            local game, _, db = LogIn(nil, OLD)
            assert.equal(0, Said(game)); assert.equal("1.7.0", db.seenVersion)
            game, _, db = LogIn({ seenVersion = "1.6.1", showNotes = false }, OLD)
            assert.equal(0, Said(game)); assert.equal("1.7.0", db.seenVersion)
        end)

        it("keeps its own tick, hides the button, and answers /dbag changes", function()
            local game, ns, db = LogIn({ seenVersion = "1.7.0" }, OLD)
            local tick = Setting(game, ns)
            assert.is_true(tick.tick:IsShown())
            tick:Click()
            assert.is_false(db.showNotes); assert.is_false(tick.tick:IsShown())
            assert.is_false(HasButton(game, "What's new")); assert.is_true(HasButton(game, "Troubleshooting report"))
            game.env.SlashCmdList.DBAG("changes")
            assert.equal(1, Said({ printed = { (game.printed[#game.printed]:gsub("update dCore", "Update dCore")) } }))
        end)
    end)
end)

-- The report: on dCore's Feedback page, or in dBag's own window if dCore is too old.
-- Players post it in public.
describe("the report", function()
    local with = helper.Old() == "0.5.0" and pending or it -- these need dCore's page
    -- Logged in as Me Smith, with alts, one of them picked for Mail to Alt, and names in the log
    local function Start(extra)
        local all = { VERSION = "1.7.0", dbagDB = { seenVersion = "1.7.0", mailTo = "Alt One", theme = "druid", mailRecent = { ["Typed Name"] = 1 } },
            UnitName = function() return "Me", "Smith" end }
        for k, v in pairs(extra or {}) do all[k] = v end
        local game, ns, errors = Load(all)
        game.RunTimers()
        ns.Log("ERROR", "an early mistake")
        for i = 1, 60 do ns.Log("INFO", "line %d", i) end
        ns.Log("ERROR", "x: Alt One, Alt, New, Me Smith and Typed Name in Alternate, Alt-Forever#Player-1-0ABC")
        return game, ns, errors
    end
    local function Check(text)
        for _, name in ipairs({ "Alt One", "%f[%w]Alt%f[%W]", "Me Smith", "Smith", "Typed Name", "0ABC", "mailTo", "theme = " }) do
            assert.is_nil(text:find(name), name)
        end
        for _, part in ipairs({ "x: <alt>, <alt>, <alt>, <me> and <alt> in Alternate", "Mail to: set", "Showing: bags", "slotSize = 37",
            "errors this session)", "an early mistake", "line 60" }) do
            assert.is_truthy(text:find(part, 1, true), part)
        end
        assert.is_nil(text:find("line 20", 1, true)) -- only the newest, but every error
    end
    local function Own(game)
        for _, f in ipairs(game.frames) do if f:GetName() == "dbagReportFrame" then return f end end
    end

    with("adds dBag's part to dCore's, without names or what's already there", function()
        local game, _, errors = Start()
        local text = game.env.dCore.Report()
        Check(text)
        assert.is_truthy(text:find("dBag 1.7.0", 1, true)); assert.is_truthy(text:find("\n-- dBag\n", 1, true))
        local _, games = text:gsub("Game 1", "")
        assert.equal(1, games); assert.is_nil(text:find("Character:", 1, true)); assert.is_nil(text:find("couldn't be made", 1, true))
        assert.same({}, errors)
    end)

    with("opens dCore's page from Settings and /dbag report", function()
        for _, way in ipairs({ "settings", "slash" }) do
            local game, ns, errors = Start()
            if way == "slash" or not helper.Old() then -- a newer dCore has the report on its Help tab, and dBag no button
                game.env.SlashCmdList.DBAG("report")
            else
                ns.OpenSettings()
                for _, f in ipairs({ unpack(game.frames) }) do if f.GetText and f:GetText() == "Troubleshooting report" then f:Click() end end
            end
            assert.equal("feedback", (select(2, game.env.dCore.SettingsPage()))); assert.is_nil(Own(game))
            assert.same({}, errors)
        end
    end)

    it("keeps dBag's own window with dCore 0.5.0, without names there too", function()
        local game, _, errors = Start({ OLD_DCORE = true })
        game.env.SlashCmdList.DBAG("report")
        local f = Own(game)
        assert.is_true(f:IsShown())
        Check(f.text)
        assert.is_truthy(f.text:find("dBag 1.7.0, dCore", 1, true)); assert.is_truthy(f.text:find("Theme: ", 1, true))
        assert.same({}, errors)
    end)

    it("says when Mail to Alt asks each time, and when another character's bags are open", function()
        local game, ns = Start({ OLD_DCORE = true, dbagDB = { seenVersion = "1.7.0" } })
        ns.SetSnapshot({ key = "Alt-Forever#1", src = "bags", rec = game.env.dbagInventory["Alt-Forever#1"], bags = {}, info = {} })
        game.env.SlashCmdList.DBAG("report")
        assert.is_truthy(Own(game).text:find("Showing: another character   Mail to: not set", 1, true))
    end)
end)

-- Settings, What's New and the report window draw their own close button, so it
-- can't go missing with the game's (Dave, on Blizzard's theme, 30 December)
describe("a window's close button", function()
    local function Try(old)
        local game, ns, errors = Load({ OLD_DCORE = old, VERSION = "1.7.0", dbagDB = { seenVersion = "1.6.1" } })
        local templates, create = {}, game.env.CreateFrame
        game.env.CreateFrame = function(kind, name, parent, template, ...)
            if template then templates[template] = true end
            local f = create(kind, name, parent, template, ...)
            rawset(f, "SetSize", function(self, w, h) rawset(self, "size", { w, h }) end)
            rawset(f, "SetPoint", function(self, ...) rawset(self, "at", { ... }) end)
            rawset(f, "SetScale", function(self, k) rawset(self, "scaled", k) end)
            return f
        end
        forever.pictures = {}
        game.RunTimers() -- What's New opens, with a dCore that has it
        ns.OpenSettings()
        local dCore = game.env.dCore
        local windows = { dCore.SettingsWindow() }
        if dCore.NewsWindow then windows[2] = dCore.NewsWindow() else game.env.SlashCmdList.DBAG("report") end
        for _, f in ipairs(game.frames) do if f:GetName() == "dbagReportFrame" then windows[#windows + 1] = f end end
        assert.equal(2, #windows)
        for _ = 1, 2 do -- there and back again
            for _, th in ipairs(ns.THEMES) do
                ns.SetTheme(th.id); game.RunTimers()
                for _, f in ipairs(windows) do
                    local close = f.closeButton
                    assert.is_true(f:IsShown() and close:IsShown(), th.id)
                    assert.same({ 22, 22 }, close.size); assert.is_nil(close.scaled)
                    assert.same({ "CENTER", f, "TOPRIGHT" }, { close.at[1], close.at[2], close.at[3] })
                end
            end
        end
        -- Window scale changes nothing on these windows: they don't resize with it
        local db = game.env.dbagDB
        for _, f in ipairs(windows) do
            local close = f.closeButton
            local x, y = close.at[4], close.at[5]
            for _, scale in ipairs({ 1.25, 0.6, 0.9, 1 }) do
                db.scale = scale; ns.ApplyLook()
                assert.same({ 22, 22 }, close.size); assert.is_nil(close.scaled)
                assert.same({ x, y }, { close.at[4], close.at[5] })
            end
        end
        for _, f in ipairs(windows) do f.closeButton:Click(); assert.is_false(f:IsShown()) end
        assert.is_nil(templates.UIPanelCloseButton)
        local red -- the button on Blizzard's theme is a picture of dCore's
        for file in pairs(forever.pictures) do red = red or file:find("dCore\\Media\\.*RedButton") ~= nil end
        assert.is_true(red)
        assert.same({}, errors)
    end
    -- The bag window's too: on Blizzard's theme it used the X of the game's own frame
    local function Bags(old)
        local gameX = forever.FakeFrame()
        local game, ns, errors = Load({ OLD_DCORE = old })
        ns.ShowBags(); game.RunTimers()
        local main = ns.bagWindow
        local close, at = main.closeButton, nil
        local cog
        rawset(close, "SetPoint", function(_, ...) at = { ... } end)
        rawset(main.gear, "SetPoint", function(_, ...) cog = { ... } end)
        ns.SetTheme("blizzard"); game.RunTimers() -- so that every theme below is a change
        for _, withFrame in ipairs({ false, true }) do -- the game's frame may or may not come with an X
            if withFrame then rawset(main.native, "CloseButton", gameX) end
            for _ = 1, 2 do
                for _, th in ipairs(ns.THEMES) do
                    ns.SetTheme(th.id); game.RunTimers()
                    assert.is_true(close:IsShown(), th.id)
                    if th.native then -- at the end of the buttons' row, the cog beside it
                        assert.same({ "RIGHT", main, "TOPRIGHT", -22, -47 }, at)
                    end
                    assert.same({ "RIGHT", close, "LEFT", -3, 0 }, cog)
                end
            end
        end
        -- too narrow for the row: all the buttons go up to the title bar, the X in the corner
        ns.SetTheme("blizzard"); game.env.dbagDB.sidebar, SCREEN.w = false, 300
        ns.Refresh(); game.RunTimers()
        SCREEN.w = 1365
        assert.same({ "CENTER", gameX, "CENTER" }, at); assert.same({ "RIGHT", close, "LEFT", -3, 0 }, cog)
        close:Click()
        assert.is_false(main:IsShown())
        assert.same({}, errors)
    end
    it("is dBag's own on the bag window, on every theme", function() Bags(false) end)
    it("is dBag's own on the bag window with dCore 0.5.0", function() Bags(true) end)
    it("is dBag's or dCore's own on every theme", function() Try(false) end)
    it("is the same with dCore 0.5.0", function() Try(true) end)
end)

-- The settings pages as boxes of rows, which need a dCore that has them. An
-- older one keeps the pages 1.8.0 had.
describe("the settings pages", function()
    local boxed = helper.Old() and pending or it
    local older = helper.Old() and it or pending
    local IDS = { "General", "Window", "Icons", "Categories", "Vendor", "Characters", "Shortcuts", "Ammo" }
    local function Open(game, _, id)
        game.env.dCore.OpenSettings("dBag", id); game.RunTimers()
        return game.env.dCore.SettingsWindow()
    end
    -- a row's tick, by the row's words
    local function Tick(game, words)
        local found
        for _, f in ipairs(game.frames) do
            if f.tick and f.label and f.label.GetText and f.label:GetText() == words then found = f end
        end
        return found
    end
    local function Button(game, words, nth)
        local n = 0
        for _, f in ipairs(game.frames) do
            if f.GetText and f:GetText() == words and f.GetScript and f:GetScript("OnClick") then
                n = n + 1
                if n == (nth or 1) then return f end
            end
        end
    end
    local function Words(game)
        local all = {}
        for _, f in ipairs(game.frames) do
            for _, part in ipairs({ f, f.label, f.hint }) do
                local text = type(part) == "table" and part.GetText and part:GetText()
                if type(text) == "string" then all[text] = true end
            end
        end
        return all
    end

    boxed("all open without an error, each with Reset this page but Categories", function()
        local game, ns, errors = Load()
        local names = {}
        for _, id in ipairs(IDS) do
            local w = Open(game, ns, id)
            assert.same({ "dBag", id }, { game.env.dCore.SettingsPage() })
            assert.is_number(w.page.bottom, id)
            assert.equal(id ~= "Categories", w.reset:IsShown(), id)
            names[#names + 1] = w.page.name
        end
        assert.same({ "General", "Bag window", "Item labels", "Categories", "Vendors", "Mail and alts", "Click shortcuts", "Ammo" }, names)
        assert.same({}, errors)
    end)

    boxed("say categories, never sections, and give no sizes in px or pt", function()
        local game, ns, errors = Load()
        for _, id in ipairs(IDS) do Open(game, ns, id) end
        for text in pairs(Words(game)) do
            assert.is_nil(text:lower():find("section", 1, true), text)
            assert.is_nil(text:find("%dpx"), text); assert.is_nil(text:find("%dpt"), text)
        end
        assert.same({}, errors)
    end)

    boxed("leave What's New and the report to dCore's Help tab", function()
        local game, ns = Load()
        Open(game, ns, "General")
        assert.is_nil(Tick(game, "Show what's new after updates"))
        assert.is_nil(Button(game, "What's new")); assert.is_nil(Button(game, "Troubleshooting report"))
        assert.is_table(Tick(game, "Debug messages in chat"))
    end)

    boxed("have a tick for each place the bags open, which change nothing until one is clicked", function()
        local game, ns, errors = Load()
        local db = game.env.dbagDB
        Open(game, ns, "General")
        for _, words in ipairs({ "Vendors", "The Auction House", "Mailboxes", "The bank" }) do
            assert.is_true(Tick(game, words).tick:IsShown(), words)
        end
        assert.is_nil(db.openAtAH); assert.is_nil(db.openAtMail); assert.is_nil(db.openAtBank)
        Tick(game, "The Auction House"):Click()
        assert.same({ true, false, true }, { db.openAtVendor, db.openAtAH, db.openAtMail })
        assert.is_false(Tick(game, "The Auction House").tick:IsShown()); assert.is_true(Tick(game, "Mailboxes").tick:IsShown())
        game.env.dCore.CloseSettings()
        game.Event("AUCTION_HOUSE_SHOW"); game.RunTimers(); assert.is_false(ns.BagsOpen())
        game.Event("AUCTION_HOUSE_CLOSED")
        game.Event("MAIL_SHOW"); game.RunTimers(); assert.is_true(ns.BagsOpen())
        ns.bagWindow:Hide()
        game.Event("MERCHANT_SHOW"); game.RunTimers(); assert.is_true(ns.BagsOpen())
        game.Event("MERCHANT_CLOSED"); game.RunTimers(); assert.is_false(ns.BagsOpen())
        assert.same({}, errors)
    end)

    -- a vendor who repairs, as extra game functions for Load
    local function Repairer(cost, db)
        local calls = { n = 0 }
        return { dbagDB = db, GetRepairAllCost = function() return cost, true end,
            RepairAllItems = function() calls.n = calls.n + 1; cost = 0 end }, calls
    end
    local function Said(game, words)
        for _, line in ipairs(game.printed) do if line:find(words, 1, true) then return true end end
        return false
    end

    it("repair nothing at a vendor until Auto-repair is ticked, as after an update", function()
        local extra, calls = Repairer(500, { openAtVendor = true, autoSell = true })
        local game, _, errors = Load(extra)
        assert.is_false(game.env.dbagDB.autoRepair)
        game.Event("MERCHANT_SHOW"); for _ = 1, 10 do game.RunTimers() end
        assert.equal(0, calls.n); assert.is_false(Said(game, "repair"))
        assert.same({}, errors)
    end)

    it("repair once at a vendor with Auto-repair ticked, with or without Auto-sell", function()
        for _, sell in ipairs({ false, true }) do
            local extra, calls = Repairer(500, { autoRepair = true, autoSell = sell })
            local game, _, errors = Load(extra)
            game.Event("MERCHANT_SHOW"); for _ = 1, 10 do game.RunTimers() end
            assert.equal(1, calls.n, tostring(sell)); assert.is_true(Said(game, "repaired your gear for"))
            game.Event("MERCHANT_CLOSED"); game.Event("MERCHANT_SHOW"); for _ = 1, 10 do game.RunTimers() end
            assert.equal(1, calls.n) -- nothing left to repair
            assert.same({}, errors)
        end
    end)

    it("repair without trouble on a game with no repair functions", function()
        local game, _, errors = Load({ dbagDB = { autoRepair = true } })
        game.Event("MERCHANT_SHOW"); for _ = 1, 10 do game.RunTimers() end
        assert.is_false(Said(game, "repair")); assert.same({}, errors)
    end)

    boxed("have an Auto-repair tick on the Vendors page that Reset this page unticks", function()
        local game, ns, errors = Load()
        local db = game.env.dbagDB
        Open(game, ns, "Vendor")
        local row = Tick(game, "Auto-repair")
        assert.is_table(row); assert.is_false(row.tick:IsShown())
        row:Click(); assert.is_true(db.autoRepair)
        local w = Open(game, ns, "Vendor")
        w.reset:Click(); w.ask.yes:Click()
        assert.is_false(db.autoRepair)
        assert.same({}, errors)
    end)

    older("keep the old Selling page without the new tick on an older dCore", function()
        local game, ns, errors = Load()
        Open(game, ns, "Vendor")
        assert.is_nil(Tick(game, "Auto-repair"))
        assert.same({}, errors)
    end)

    it("open the bags nowhere for someone who had the one old tick off", function()
        local game, ns, errors = Load({ dbagDB = { openAtVendor = false } })
        for _, event in ipairs({ "AUCTION_HOUSE_SHOW", "MAIL_SHOW", "MERCHANT_SHOW" }) do
            game.Event(event); game.RunTimers(); assert.is_false(ns.BagsOpen(), event)
        end
        assert.is_nil(game.env.dbagDB.openAtAH); assert.is_nil(game.env.dbagDB.openAtMail)
        assert.same({}, errors)
    end)

    boxed("keep the bank's tick on, and greyed out, while the bank shows in dBag", function()
        local reloads = 0
        local game, ns = Load({ ReloadUI = function() reloads = reloads + 1 end })
        Open(game, ns, "General")
        local bank, enabled = Tick(game, "The bank"), nil
        rawset(bank, "SetEnabled", function(_, on) enabled = on end)
        Tick(game, "Debug messages in chat"):Click() -- anything that has the page read its settings again
        assert.is_true(bank.tick:IsShown()); assert.is_false(enabled)
        Tick(game, "Show the bank in dBag"):Click()
        assert.is_false(bank.tick:IsShown()); assert.is_true(enabled)
        Button(game, "Reload now"):Click(); assert.equal(1, reloads)
        bank:Click(); assert.is_true(game.env.dbagDB.openAtBank)
    end)

    boxed("put a page back from Reset this page, after asking, and leave the other pages alone", function()
        local game, ns, errors = Load()
        local db = game.env.dbagDB
        ns.SetLocked(SWORD, true)
        db.autoSell, db.vendorGearIlvl, db.showIlvl = true, 20, false
        local w = Open(game, ns, "Vendor")
        w.reset:Click()
        assert.is_true(db.autoSell) -- it asked first
        w.ask.yes:Click()
        assert.same({ false, 0, -1 }, { db.autoSell, db.vendorGearIlvl, db.vendorGearQuality })
        assert.is_false(db.showIlvl); assert.is_true(ns.IsLocked(SWORD))
        assert.is_false(Tick(game, "Auto-sell to Vendor").tick:IsShown())
        assert.same({}, errors)
    end)

    boxed("ask in dCore's box before the three big resets", function()
        local game, ns, errors = Load()
        local db = game.env.dbagDB
        db.catName.misc, db.assign[CLOTH] = "Bits", "vendor"
        ns.SetLocked(SWORD, true)
        Open(game, ns, "Categories")
        local ask = game.env.dCore.Ask
        local asked
        game.env.dCore.Ask = function(o) asked = o; return ask(o) end
        Button(game, "Reset", 1):Click()
        assert.equal("Bits", db.catName.misc); assert.is_truthy(asked.text:find("category's colour", 1, true))
        asked.go(); assert.is_nil(db.catName.misc); assert.equal("vendor", db.assign[CLOTH])
        Button(game, "Reset", 2):Click()
        assert.is_truthy(asked.text:find("automatic sorting", 1, true))
        asked.go(); assert.is_nil(db.assign[CLOTH])
        Open(game, ns, "Vendor")
        Button(game, "Unlock all"):Click()
        assert.is_true(ns.IsLocked(SWORD)); assert.is_truthy(asked.text:find("Unlock every item", 1, true))
        asked.go(); assert.is_false(ns.IsLocked(SWORD))
        assert.same({}, errors)
    end)

    older("stay as they were in 1.8.0 with a dCore that has no boxes", function()
        local game, ns, errors = Load()
        local names = {}
        for _, id in ipairs({ "General", "Window", "Icons", "Categories", "Shortcuts", "Ammo", "Characters", "Vendor" }) do
            names[#names + 1] = Open(game, ns, id).page and id
            assert.same({ "dBag", id }, { game.env.dCore.SettingsPage() })
        end
        local words = Words(game)
        for _, text in ipairs({ "Open bags at vendors, the Auction House and mailboxes", "Section heading size", "Show empty slots after each section",
            "Hide empty sections", "Reset to defaults", "Troubleshooting report" }) do
            assert.is_true(words[text], text)
        end
        for _, text in ipairs({ "Vendors", "Show a coin on junk", "Reset this page" }) do assert.is_nil(words[text], text) end
        assert.same({}, errors)
    end)
end)
