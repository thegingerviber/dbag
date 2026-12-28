-- Every dBag file loaded together, in the .toc's order, and the bag window
-- opened, in a stand-in where any frame method works. It can't check how
-- things look, but it catches code that would stop with an error.
local forever = require("tests.forever")
local helper = require("tests.helper")
local CLOTH, SWORD = 2589, 2488

local function Load(extra, onlyOne, more)
    local items = { [CLOTH] = { classID = 7, name = "Linen Cloth", stack = 20 }, [SWORD] = { classID = 2, name = "Sword" } }
    local game = forever.Game({ guid = "Player-1-ME", surname = "Smith", sendMail = true, items = items,
        bags = { [0] = { size = 16, items = { { CLOTH, 20 }, { SWORD, 1, bound = true }, { CLOTH, 5 } } } } })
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
    for k, v in pairs(extra or {}) do env[k] = v end
    local ns, errors = {}, {}
    -- the dCore addon, which the game loads first
    setfenv(assert(loadfile("tests/dCore.lua")), env)("dCore", {})
    for line in io.lines("dbag.toc") do
        local file = line:match("^(%w+%.lua)")
        if file then
            local chunk = assert(loadfile(file))
            setfenv(chunk, env)
            chunk("dbag", ns)
            if file == "Init.lua" then
                ns.VERSION = "test"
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
        for _, style in ipairs({ "GameFontDisableSmall", "GameFontHighlight", "GameFontHighlightLarge", "GameFontHighlightSmall",
            "GameFontNormal", "GameFontNormalLarge", "GameFontNormalSmall", "NumberFontNormal", "NumberFontNormalSmall" }) do
            game.env[style] = { GetFont = function() return "game.ttf", 12, "" end }
        end
        game.env.dbagDB.font = "marcellus"; ns.ApplyFonts(); assert.equal("marcellus", shared.font)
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
        local function Row(want)
            for _, f in ipairs(game.frames) do
                if f.tick and f:IsShown() and (f.alt and f.alt.key) == want then return f end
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
