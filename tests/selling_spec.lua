-- Selling and Mail to Alt, run against the WoW Forever stand-in
-- (tests/forever.lua), which has only game functions confirmed there.
local forever = require("tests.forever")

local GREY, CLOTH, SWORD = 100, 200, 300
local logic = {}
assert(loadfile("Logic.lua"))("dbag", logic)
logic = logic.Logic

describe("selling on WoW Forever", function()
    local function Setup(vendorList, bags, merchantOpen)
        local game = forever.Game({ bags = bags, merchantOpen = merchantOpen })
        local ns = { GetVendorList = function() return vendorList end, Logic = logic }
        forever.Load(game, "Selling.lua", ns)
        return game, ns
    end

    it("sells what's listed in the Vendor section", function()
        local bags = { [0] = { size = 4, items = { [1] = { GREY, 1 }, [2] = { SWORD, 1 } } } }
        local game, ns = Setup({ { 0, 1, GREY }, { 0, 2, SWORD } }, bags)
        assert.has_no.errors(function() ns.SellVendor() end)
        assert.equal(2, #game.used)
    end)

    it("never sells something that has taken the listed item's place", function()
        -- the list says slot 1 holds GREY, but a sort has put CLOTH there
        local bags = { [0] = { size = 4, items = { [1] = { CLOTH, 20 } } } }
        local game, ns = Setup({ { 0, 1, GREY } }, bags)
        ns.SellVendor()
        assert.equal(0, #game.used)
    end)

    it("skips locked items", function()
        local bags = { [0] = { size = 4, items = { [1] = { GREY, 1, locked = true } } } }
        local game, ns = Setup({ { 0, 1, GREY } }, bags)
        ns.SellVendor()
        assert.equal(0, #game.used)
    end)

    describe("with more than one batch", function()
        local game, ns, items, done
        before_each(function()
            items, done = {}, 0
            local list = {}
            for s = 1, 15 do items[s] = { GREY, 1 }; list[s] = { 0, s, GREY } end
            game, ns = Setup(list, { [0] = { size = 16, items = items } })
        end)
        local function Start() ns.SellVendor(function() done = done + 1 end) end

        it("sells 12, waits, then sells the rest without another click", function()
            Start()
            assert.equal(12, #game.used)
            game.RunTimers()
            assert.equal(15, #game.used)
            game.RunTimers()
            assert.equal(1, done)
            assert.equal(0, #game.printed)
        end)

        it("stops when the vendor window closes", function()
            Start()
            game.env.MerchantFrame.IsShown = function() return false end
            game.RunTimers()
            assert.equal(12, #game.used)
            assert.equal(1, done)
        end)

        it("stops when combat starts", function()
            Start()
            game.env.InCombatLockdown = function() return true end
            game.RunTimers()
            assert.equal(12, #game.used)
            assert.equal(1, done)
        end)

        it("leaves alone something moved out of Vendor while it waits", function()
            Start()
            ns.InVendor = function(_, slot) return slot ~= 14 end
            game.RunTimers()
            assert.equal(14, #game.used)
        end)

        it("tries refused items three times, then says how many are left", function()
            local clicks = 0
            game.env.C_Container.UseContainerItem = function() clicks = clicks + 1 end -- the vendor won't take them
            Start()
            for _ = 1, 12 do game.RunTimers() end
            assert.equal(45, clicks)
            assert.equal(1, done)
            assert.matches("15 items didn't sell", game.printed[1], 1, true)
        end)

        it("ignores a second press while it's still selling", function()
            Start()
            Start()
            assert.equal(12, #game.used)
        end)
    end)

    it("does nothing away from a vendor", function()
        local bags = { [0] = { size = 4, items = { [1] = { GREY, 1 } } } }
        local game, ns = Setup({ { 0, 1, GREY } }, bags, false)
        ns.SellVendor()
        assert.equal(0, #game.used)
        assert.matches("open a vendor first", game.printed[1], 1, true)
    end)
end)

describe("Mail to Alt on WoW Forever", function()
    local function Setup(mailList, bags, db)
        local game = forever.Game({ bags = bags })
        game.env.dbagDB = db or { mailTo = "" }
        local ns = { GetMailList = function() return mailList end, Logic = nil }
        forever.Load(game, "Selling.lua", ns) -- for ns.StillThere
        forever.Load(game, "Mail.lua", ns)
        game.frames[#game.frames]:Fire("MAIL_SHOW")
        return game, ns
    end

    it("fills in the letter: name, subject and the items", function()
        local bags = { [0] = { size = 4, items = { [1] = { CLOTH, 20 }, [2] = { SWORD, 1 } } } }
        local game, ns = Setup({ { 0, 1, CLOTH }, { 0, 2, SWORD } }, bags)
        assert.has_no.errors(function() ns.SendMailBatch("Grizzwald") end)
        assert.equal("Grizzwald", game.to)
        assert.matches("2 items", game.subject, 1, true)
        assert.equal(CLOTH, game.letter[1].id)
        assert.equal(SWORD, game.letter[2].id)
        assert.matches("press Send", game.printed[#game.printed], 1, true)
    end)

    it("uses the alt from settings when no name is clicked", function()
        local bags = { [0] = { size = 4, items = { [1] = { CLOTH, 20 } } } }
        local game, ns = Setup({ { 0, 1, CLOTH } }, bags, { mailTo = "Grizzwald" })
        ns.SendMailBatch()
        assert.equal("Grizzwald", game.to)
    end)

    it("puts at most 12 items on a letter", function()
        local items, list = {}, {}
        for s = 1, 15 do items[s] = { CLOTH, 20 }; list[s] = { 0, s, CLOTH } end
        local game, ns = Setup(list, { [0] = { size = 16, items = items } })
        ns.SendMailBatch("Grizzwald")
        local n = 0
        for _ in pairs(game.letter) do n = n + 1 end
        assert.equal(12, n)
    end)

    it("skips an item that has moved since the last redraw", function()
        local bags = { [0] = { size = 4, items = { [1] = { SWORD, 1 } } } }
        local game, ns = Setup({ { 0, 1, CLOTH } }, bags)
        ns.SendMailBatch("Grizzwald")
        assert.is_nil(game.letter[1])
        assert.matches("couldn't attach", game.printed[#game.printed], 1, true)
    end)

    it("clears an unsent letter first, then fills a fresh one", function()
        local bags = { [0] = { size = 4, items = { [1] = { CLOTH, 20 } } } }
        local game, ns = Setup({ { 0, 1, CLOTH } }, bags)
        ns.SendMailBatch("Grizzwald")
        ns.SendMailBatch("Grizzwald") -- clicked again before sending
        game.RunTimers()
        assert.equal(CLOTH, game.letter[1].id)
    end)

    it("won't mail yourself, or with no name, or away from a mailbox", function()
        local bags = { [0] = { size = 4, items = { [1] = { CLOTH, 20 } } } }
        local game, ns = Setup({ { 0, 1, CLOTH } }, bags)
        ns.SendMailBatch("Honkychonk")
        ns.SendMailBatch("")
        game.frames[#game.frames]:Fire("MAIL_CLOSED")
        ns.SendMailBatch("Grizzwald")
        assert.is_nil(game.letter[1])
        assert.equal(3, #game.printed)
    end)

    it("notes the alt you mailed once the letter is sent", function()
        local db = { mailTo = "" }
        local bags = { [0] = { size = 4, items = { [1] = { CLOTH, 20 } } } }
        local game, ns = Setup({ { 0, 1, CLOTH } }, bags, db)
        ns.SendMailBatch("Grizzwald")
        game.frames[#game.frames]:Fire("MAIL_SEND_SUCCESS")
        assert.equal(1000, db.mailRecent.Grizzwald)
    end)
end)

describe("Mail to Alt heading buttons on WoW Forever", function()
    local function Setup()
        local bags = { [0] = { size = 4, items = { [1] = { CLOTH, 20 } } } }
        local game = forever.Game({ bags = bags })
        game.env.dbagDB = { mailTo = "" }
        local ns = {
            GetMailList = function() return { { 0, 1, CLOTH } } end,
            Characters = function()
                return { { key = "Honkychonk-Realm", rec = { name = "Honkychonk", faction = "Alliance" } },
                         { key = "Grizzwald-Realm", rec = { name = "Grizzwald", faction = "Alliance" } } }
            end,
            MyKey = function() return "Honkychonk-Realm" end,
        }
        forever.Load(game, "Selling.lua", ns)
        forever.Load(game, "Mail.lua", ns)
        game.frames[1]:Fire("MAIL_SHOW")
        local sec = forever.FakeFrame()
        sec.title, sec.count, sec.extra, sec.send = forever.FakeFrame(), forever.FakeFrame(), forever.FakeFrame(), forever.FakeFrame()
        return game, ns, sec
    end

    it("clicking an alt's name fills a letter to that alt", function()
        local game, ns, sec = Setup()
        ns.PaintMailHeader(sec, 1, false, 400)
        local b = sec.alts and sec.alts[1]
        assert.is_truthy(b)
        assert.is_true(b:IsShown())
        b:Click()
        assert.equal("Grizzwald", game.to)
    end)

    it("doesn't offer a button for the character you're on", function()
        local _, ns, sec = Setup()
        ns.PaintMailHeader(sec, 1, false, 400)
        assert.is_nil(sec.alts[2])
    end)
end)
