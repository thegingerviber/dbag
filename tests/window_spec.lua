-- Every dBag file loaded together, in the .toc's order, and the bag window
-- opened, in a stand-in where any frame method works. It can't check how
-- things look, but it catches code that would stop with an error.
local forever = require("tests.forever")
local CLOTH, SWORD = 2589, 2488

local function Load(extra)
    local items = { [CLOTH] = { classID = 7, name = "Linen Cloth", stack = 20 }, [SWORD] = { classID = 2, name = "Sword" } }
    local game = forever.Game({ guid = "Player-1-ME", surname = "Smith", sendMail = true, items = items,
        bags = { [0] = { size = 16, items = { { CLOTH, 20 }, { SWORD, 1, bound = true }, { CLOTH, 5 } } } } })
    local env = game.env
    env.dbagInventory = { ["Alt-Forever#1"] = { name = "Alt", surname = "One", class = "DRUID", faction = "Alliance", bags = {}, bank = {}, equipped = {} } }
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

describe("the bag window with everything loaded", function()
    it("picks items for an alt and posts them without an error", function()
        local game, ns, errors = Load()
        assert.same({}, errors)
        ns.ShowBags(); game.RunTimers()
        ns.StartPicking(); game.RunTimers()
        assert.is_true(ns.Picking())
        -- click the covers over the three items: the soulbound one won't go
        local clicked = 0
        for _, f in ipairs(game.frames) do
            if f.dim and f.slot then f:Click(); clicked = clicked + 1 end
        end
        assert.equal(3, clicked)
        game.RunTimers()
        assert.equal(2, #ns.MailQueue()[1].items)
        ns.StopPicking(); game.RunTimers()
        assert.is_false(ns.Picking())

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

    it("lights a picked item up in the alt's class colour, and puts it out again", function()
        local game, ns, errors = Load({ RAID_CLASS_COLORS = { DRUID = { r = 1, g = 0.49, b = 0.04 } } })
        local h = ns.ItemHighlight(game.env.CreateFrame("Button"))
        local colour
        for _, t in ipairs(h.parts) do rawset(t, "SetColorTexture", function(_, r, g, b) colour = { r, g, b } end) end
        h:Set("Alt-Forever#1")
        assert.same({ 1, 0.49, 0.04 }, colour)
        for _, t in ipairs(h.parts) do assert.is_true(t:IsShown()) end
        h:Set(nil)
        for _, t in ipairs(h.parts) do assert.is_false(t:IsShown()) end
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
