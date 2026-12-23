-- Post for your alts: picking, the waiting list and sending, run against the
-- WoW Forever stand-in.
local forever = require("tests.forever")
local Logic = require("tests.helper").Logic()
local CLOTH, SWORD, POTION = 2589, 2488, 118

local HUNTER, DRUID = "Grizzwald-Forever#1", "Grizzwald-Forever#2"
local function Alts()
    return {
        [HUNTER] = { name = "Grizzwald", surname = "Oakheart", class = "HUNTER", faction = "Alliance", bags = {}, bank = {}, equipped = {} },
        [DRUID] = { name = "Grizzwald", surname = "Fenwick", class = "DRUID", faction = "Alliance", bags = {}, bank = {}, equipped = {} },
    }
end

local function Setup(items, opts, inv, db)
    opts = opts or {}
    opts.bags = { [0] = { size = 40, items = items } }
    opts.guid = "Player-1-ME"
    local game = forever.Game(opts)
    game.env.dbagInventory = inv or Alts()
    game.env.dbagDB = db or { mailTo = "", assign = {} }
    local ns = { SafeCall = function(_, fn, ...) return fn(...) end, CLASS_THEMES = {},
        Picking = function() return false end, ShowPost = function() end, HidePost = function() end }
    forever.Load(game, "Inventory.lua", ns)
    forever.Load(game, "Selling.lua", ns)
    forever.Load(game, "Mail.lua", ns)
    game.frames[1]:Fire("PLAYER_LOGIN")
    game.timers = {}
    function game.Event(...) for _, f in ipairs(game.frames) do f:Fire(...) end end
    return game, ns
end
local function Pick(ns, slot, id, who) return Logic.PickMail(ns.Marks(), "0:" .. slot, id, who) end

describe("choosing an alt", function()
    local alts = { { name = "Ann A", class = "MAGE" }, { name = "Bob B", class = "ROGUE" }, { name = "Cat C", class = "MAGE" } }
    local function Names(l) local o = {}; for i, a in ipairs(l) do o[i] = a.name end return table.concat(o, ",") end

    it("puts the latest mailed first, up to a limit", function()
        local recent, rest = Logic.RecentAlts(alts, { ["Cat C"] = 9, ["Bob B"] = 5, ["Gone G"] = 10 }, 4)
        assert.equal("Cat C,Bob B", Names(recent)); assert.equal("Ann A", Names(rest))
        recent, rest = Logic.RecentAlts(alts, { ["Cat C"] = 9, ["Bob B"] = 5 }, 1)
        assert.equal("Cat C", Names(recent)); assert.equal("Ann A,Bob B", Names(rest))
        recent, rest = Logic.RecentAlts(alts, nil, 4)
        assert.equal("", Names(recent)); assert.equal("Ann A,Bob B,Cat C", Names(rest))
    end)

    it("finds them by name or class, every word", function()
        assert.equal("Ann A,Cat C", Names(Logic.FindAlts(alts, " Mage ")))
        assert.equal("Cat C", Names(Logic.FindAlts(alts, "mage cat")))
        assert.equal("", Names(Logic.FindAlts(alts, "%")))
    end)
end)

describe("picking items for alts", function()
    it("puts a stack on an alt's list, moves it to another's, and takes it off", function()
        local marks = {}
        assert.is_true(Logic.PickMail(marks, "0:1", CLOTH, HUNTER))
        assert.equal(HUNTER, Logic.MailWho(marks, {}, "0:1", CLOTH))
        assert.is_true(Logic.PickMail(marks, "0:1", CLOTH, DRUID))
        assert.equal(DRUID, Logic.MailWho(marks, {}, "0:1", CLOTH))
        assert.is_false(Logic.PickMail(marks, "0:1", CLOTH, DRUID))
        assert.is_nil(Logic.MailWho(marks, {}, "0:1", CLOTH))
    end)

    it("ignores a mark left behind by an item that's no longer there", function()
        local marks = { ["0:1"] = { id = CLOTH, to = "mail", who = HUNTER } }
        assert.is_nil(Logic.MailWho(marks, {}, "0:1", SWORD))
    end)

    it("tells alts with the same first name apart by surname", function()
        local _, ns = Setup({})
        local list = ns.MailAltList()
        assert.same({ "Grizzwald Fenwick", "Grizzwald Oakheart" }, { list[1].name, list[2].name })
        assert.is_true(list[1].known)
    end)

    it("keeps each character's picks apart", function()
        local inv = Alts()
        local _, a = Setup({ { CLOTH, 20 } }, nil, inv)
        Pick(a, 1, CLOTH, HUNTER)
        local game = forever.Game({ me = "Other", guid = "Player-1-OTHER", bags = {} })
        game.env.dbagInventory, game.env.dbagDB = inv, {}
        local b = { SafeCall = function(_, fn, ...) return fn(...) end, CLASS_THEMES = {} }
        forever.Load(game, "Inventory.lua", b)
        game.frames[1]:Fire("PLAYER_LOGIN")
        assert.same({}, b.Marks())
        assert.is_table(a.Marks()["0:1"])
    end)

    it("hands marks from before 1.6.0 to the first character that logs in", function()
        local db = { mailTo = "", assign = {}, slotAssign = { ["0:1"] = { id = CLOTH, to = "vendor" } } }
        local _, ns = Setup({ { CLOTH, 20 } }, nil, nil, db)
        assert.equal("vendor", ns.Marks()["0:1"].to)
        assert.is_nil(db.slotAssign)
    end)
end)

describe("the waiting list", function()
    it("groups the items by alt and leaves out soulbound ones", function()
        local _, ns = Setup({ { CLOTH, 20 }, { SWORD, 1, bound = true }, { POTION, 5 }, { CLOTH, 3 } })
        Pick(ns, 1, CLOTH, HUNTER); Pick(ns, 2, SWORD, HUNTER); Pick(ns, 3, POTION, DRUID)
        local q = ns.MailQueue()
        assert.equal(2, #q)
        assert.equal("Grizzwald Fenwick", q[1].name)
        assert.equal(POTION, q[1].items[1][3])
        assert.equal(1, #q[2].items)
    end)

    it("keeps items with no alt picked in their own group, unless settings name one", function()
        local _, ns = Setup({ { CLOTH, 20 } })
        ns.Marks()["0:1"] = { id = CLOTH, to = "mail" }
        assert.is_true(ns.MailQueue()[1].none)
        local _, always = Setup({ { CLOTH, 20 } }, nil, nil, { mailTo = "grizzwald oakheart", assign = {} })
        always.Marks()["0:1"] = { id = CLOTH, to = "mail" }
        assert.equal(HUNTER, always.MailQueue()[1].id)
    end)
end)

describe("Send now", function()
    local function ManyPicked(n, opts)
        local items = {}
        for s = 1, n do items[s] = { CLOTH, 20 } end
        local game, ns = Setup(items, opts)
        for s = 1, n do Pick(ns, s, CLOTH, HUNTER) end
        game.Event("MAIL_SHOW")
        return game, ns
    end

    it("sends 15 stacks as two letters, to the full name, one after the other", function()
        local game, ns = ManyPicked(15, { sendMail = true })
        ns.PostTo(HUNTER)
        game.RunTimers(); game.RunTimers() -- clear, fill, settle
        assert.equal(1, #game.posted)
        assert.equal("Grizzwald Oakheart", game.posted[1].to)
        assert.equal(12, #game.posted[1].items)
        assert.is_true(ns.MailBusy())
        game.LetterGoes()
        assert.equal(1, #game.posted) -- not straight from the event
        game.RunTimers(); game.RunTimers()
        assert.equal(2, #game.posted)
        assert.equal(3, #game.posted[2].items)
        game.LetterGoes(); game.RunTimers()
        assert.equal("sent", (ns.MailResult(HUNTER)))
        assert.equal(0, #ns.MailQueue())
        assert.same({}, ns.Marks())
        assert.equal(1000, game.env.dbagDB.mailRecent["Grizzwald Oakheart"])
    end)

    it("only sends that alt's items", function()
        local game, ns = Setup({ { CLOTH, 20 }, { POTION, 5 } }, { sendMail = true })
        Pick(ns, 1, CLOTH, HUNTER); Pick(ns, 2, POTION, DRUID)
        game.Event("MAIL_SHOW")
        ns.PostTo(DRUID)
        game.RunTimers(); game.RunTimers()
        assert.equal(1, #game.posted[1].items)
        assert.equal(POTION, game.posted[1].items[1].id)
        game.LetterGoes(); game.RunTimers()
        assert.equal(HUNTER, ns.MailQueue()[1].id)
    end)

    it("leaves the letter filled in for your own press of Send when the game won't let dBag send", function()
        local game, ns = ManyPicked(2) -- no SendMail
        ns.PostTo(HUNTER)
        game.RunTimers(); game.RunTimers()
        assert.equal("manual", (ns.MailResult(HUNTER)))
        assert.equal("Grizzwald Oakheart", game.to)
        assert.equal(2, #game.letter)
        game.LetterGoes() -- you pressed Send
        game.RunTimers(); game.RunTimers()
        assert.equal("sent", (ns.MailResult(HUNTER)))
    end)

    it("falls back the same way when the game blocks it", function()
        local game, ns = ManyPicked(2, { sendMail = true })
        ns.PostTo(HUNTER)
        game.RunTimers(); game.RunTimers()
        game.Event("ADDON_ACTION_FORBIDDEN", "dbag", "SendMail()")
        assert.equal("manual", (ns.MailResult(HUNTER)))
        assert.equal(2, #game.letter)
    end)

    it("keeps the picks when the game refuses the letter, and says why", function()
        local game, ns = ManyPicked(2, { sendMail = true })
        ns.PostTo(HUNTER)
        game.RunTimers(); game.RunTimers()
        game.Event("UI_ERROR_MESSAGE", 464, "Cannot find mail recipient")
        game.Event("MAIL_FAILED")
        local state, text = ns.MailResult(HUNTER)
        assert.same({ "failed", "Cannot find mail recipient" }, { state, text })
        assert.equal(2, #ns.MailQueue()[1].items)
        assert.is_false(ns.MailBusy())
    end)

    it("doesn't take another letter you send yourself for this one", function()
        local game, ns = ManyPicked(1)
        ns.PostTo(HUNTER)
        game.RunTimers(); game.RunTimers()
        game.env.ClearSendMail() -- you took it off and sent something else
        game.LetterGoes()
        game.RunTimers()
        assert.equal(1, #ns.MailQueue()[1].items)
        assert.equal("manual", (ns.MailResult(HUNTER)))
    end)

    it("won't send without the surname, in combat, or away from a mailbox", function()
        local inv = Alts()
        inv[HUNTER].surname = nil
        local game, ns = Setup({ { CLOTH, 20 } }, { sendMail = true }, inv)
        Pick(ns, 1, CLOTH, HUNTER)
        ns.PostTo(HUNTER)
        game.Event("MAIL_SHOW")
        ns.PostTo(HUNTER)
        game.combat = true
        ns.PostTo(HUNTER)
        assert.equal(3, #game.printed)
        game.RunTimers()
        assert.is_nil(game.posted)
    end)

    it("stops when the mailbox closes and keeps what's left", function()
        local game, ns = ManyPicked(15, { sendMail = true })
        ns.PostTo(HUNTER)
        game.RunTimers(); game.RunTimers()
        game.LetterGoes()
        game.Event("MAIL_CLOSED")
        game.RunTimers(); game.RunTimers()
        assert.equal(1, #game.posted)
        assert.equal(3, #ns.MailQueue()[1].items)
    end)
end)
