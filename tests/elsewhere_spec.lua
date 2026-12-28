-- Locked items, searching your other characters, and asking them to post
-- something to you: the decisions, in Logic.lua. The windows are in
-- tests/window_spec.lua.
local helper = require("tests.helper")
local POTION, CLOTH = 929, 2589
local function Has() return true end

describe("locked items", function()
    local Logic = helper.Logic()
    local rule = { quality = 1, ilvl = 0 }
    local sword = { classID = 2, subclassID = 7, equipLoc = "INVTYPE_WEAPON", sell = 10, ilvl = 5 }

    it("stay in their own category, whatever would have moved them", function()
        local function Where(info, f, assign, locked, r)
            return Logic.Categorize(info, f, { locked = locked, vendorRule = r }, assign, Has)
        end
        assert.equal("vendor", Where({ itemID = 1, quality = 1 }, sword, {}, false, rule))
        assert.equal("equip", Where({ itemID = 1, quality = 1 }, sword, {}, true, rule))
        for _, to in ipairs({ "ah", "mail", "vendor" }) do
            assert.equal(to, Where({ itemID = 1, quality = 1 }, sword, { to }, false))
            assert.equal("equip", Where({ itemID = 1, quality = 1 }, sword, { to }, true))
        end
        assert.equal("vendor", Where({ itemID = 2, quality = 0 }, { classID = 15 }, {}, false))
        assert.equal("misc", Where({ itemID = 2, quality = 0 }, { classID = 15 }, {}, true)) -- grey junk too
        assert.equal("pinned", Where({ itemID = 1, quality = 1 }, sword, { "pinned" }, true, rule))
    end)
end)

describe("telling items apart", function()
    local Logic = helper.Logic()
    it("goes by id, and by the random ending on gear", function()
        assert.equal("2589", Logic.ItemKey("item:2589"))
        assert.equal("2589", Logic.ItemKey("|cffffffff|Hitem:2589::::::::60:::::|h[Linen Cloth]|h|r"))
        assert.equal("15210:587", Logic.ItemKey("item:15210::::::587:99:60"))
        assert.equal("15210", Logic.ItemKey("item:15210:22::::::60")) -- an enchant doesn't make it another item
        assert.is_nil(Logic.ItemKey(nil))
    end)
end)

describe("found elsewhere", function()
    local Logic = helper.Logic()
    local NAMES = { [POTION] = "Healing Potion", [CLOTH] = "Linen Cloth" }
    local function Bag(items, bound)
        local b = { size = 10, items = {}, counts = {}, bound = bound or {} }
        for i, it in ipairs(items) do b.items[i], b.counts[i] = "item:" .. it[1], it[2] end
        return { b }
    end
    local function Look(want)
        return function(bag, slot)
            local str, n, bound = Logic.SavedSlot(bag, slot)
            local id = Logic.ItemIDOf(str)
            if id and (not want or id == want) then
                return { itemID = id, link = str, name = NAMES[id], count = n, bound = bound }
            end
        end
    end
    local chars = {
        { key = "me", rec = { snapBags = Bag({ { POTION, 9 } }), snapBank = Bag({ { POTION, 20 } }) } },
        { key = "ann", rec = { snapBags = Bag({ { POTION, 2 }, { CLOTH, 5 } }), snapBank = Bag({ { POTION, 4 } }) } },
        { key = "bob", rec = { snapBags = Bag({ { POTION, 5 }, { POTION, 1 } }, { true }) } }, -- never been to the bank
        { key = "cat", rec = {} },
    }

    it("groups by item, with your own bank first and how many each has", function()
        local found = Logic.FindElsewhere(chars, "me", "bank", Look())
        assert.equal(2, #found)
        local g = found[1]
        assert.equal("Healing Potion", g.name); assert.equal(32, g.total); assert.equal(3, #g.holders)
        assert.is_true(g.holders[1].me); assert.equal(20, g.holders[1].bank); assert.equal(0, g.holders[1].bags)
        assert.equal("ann", g.holders[2].key); assert.equal(2, g.holders[2].bags); assert.equal(4, g.holders[2].bank)
        assert.equal(6, g.holders[3].bags); assert.equal(1, g.holders[3].free) -- the rest are soulbound
        assert.same({ 37, 2, true }, { Logic.ElsewhereTotals(found) })
    end)

    it("looks in your bags instead while you're using your bank", function()
        assert.equal(9, Logic.FindElsewhere(chars, "me", "bags", Look(POTION))[1].holders[1].bags)
    end)

    it("knows who can't post it to you, and why", function()
        local can = { ann = true, bob = true }
        local h = { key = "ann", free = 3, rec = {} }
        assert.is_true(Logic.CanAsk(h, POTION, can))
        h.rec.locked = { [POTION] = true }
        assert.same({ false, "locked" }, { Logic.CanAsk(h, POTION, can) })
        assert.same({ false, "bound" }, { Logic.CanAsk({ key = "bob", free = 0, rec = {} }, POTION, can) })
        assert.same({ false, "faction" }, { Logic.CanAsk({ key = "cat", free = 3, rec = {} }, POTION, can) })
        assert.same({ false, "me" }, { Logic.CanAsk({ key = "me", me = true, free = 3, rec = {} }, POTION, can) })
    end)
end)

describe("being asked to post something", function()
    local Logic = helper.Logic()
    local requests, marks, bank
    local function Slot(n, id, count, bound) return { key = "0:" .. n, item = tostring(id), id = id, count = count, bound = bound } end
    local function Apply(slots, settled, ok)
        return Logic.ApplyRequests(requests, marks, slots, bank, ok or Has, settled ~= false)
    end
    before_each(function()
        requests = { [tostring(POTION)] = { who = "me", id = POTION, name = "Healing Potion", at = 1 } }
        marks, bank = {}, { { size = 4, items = { "item:" .. POTION, "item:" .. POTION }, counts = { 4, 9 }, bound = { [2] = true } } }
    end)
    local function R() return requests[tostring(POTION)] end

    it("picks every stack that can be posted, and counts what's in the bank", function()
        assert.is_true(Apply({ Slot(1, POTION, 2), Slot(2, CLOTH, 5), Slot(3, POTION, 1, true) }))
        assert.same({ ["0:1"] = { id = POTION, to = "mail", who = "me" } }, marks)
        assert.equal(2, R().ready); assert.equal(4, R().banked)
        assert.is_false(Apply({ Slot(1, POTION, 2) })) -- nothing new
    end)

    it("picks what comes out of the bank later, and follows a stack that moves", function()
        Apply({ Slot(1, POTION, 2) })
        assert.is_true(Apply({ Slot(1, POTION, 2), Slot(5, POTION, 4) }))
        assert.equal("me", marks["0:5"].who)
        marks["0:1"] = nil -- slot 1 is empty now
        Apply({ Slot(5, POTION, 4), Slot(7, POTION, 2) })
        assert.equal("me", marks["0:7"].who); assert.is_table(R())
    end)

    it("ends once you take a stack off, and never puts it back", function()
        Apply({ Slot(1, POTION, 2), Slot(2, POTION, 2) })
        marks["0:1"] = nil
        Apply({ Slot(1, POTION, 2), Slot(2, POTION, 2) })
        assert.is_nil(R()); assert.is_nil(marks["0:1"]); assert.is_table(marks["0:2"])
        Apply({ Slot(1, POTION, 2), Slot(2, POTION, 2) })
        assert.is_nil(marks["0:1"])
    end)

    it("leaves alone a stack that's already for somebody else, or for sale", function()
        marks["0:1"], marks["0:2"] = { id = POTION, to = "mail", who = "bob" }, { id = POTION, to = "ah" }
        Apply({ Slot(1, POTION, 2), Slot(2, POTION, 2), Slot(3, POTION, 2) })
        assert.equal("bob", marks["0:1"].who); assert.equal("ah", marks["0:2"].to); assert.equal("me", marks["0:3"].who)
        assert.is_table(R())
    end)

    it("ends when there's nothing left to send, but not while the bags are loading", function()
        bank = {}
        Apply({}, false); assert.is_table(R())
        Apply({}); assert.is_nil(R())
    end)

    it("ends when they can't be posted to any more", function()
        Apply({ Slot(1, POTION, 2) }, true, function() return false end)
        assert.is_nil(R()); assert.same({}, marks)
    end)

    it("takes only as many as they asked for, splitting as few stacks as it can", function()
        R().want = 5
        Apply({ Slot(1, POTION, 20), Slot(2, POTION, 3), Slot(3, POTION, 1), Slot(4, POTION, 8) })
        assert.is_nil(marks["0:1"])
        assert.equal(3, marks["0:2"].n); assert.equal(1, marks["0:3"].n); assert.equal(1, marks["0:4"].n)
        assert.equal(5, R().ready); assert.equal(0, R().banked)
        marks, R().seen = {}, nil
        Apply({ Slot(1, POTION, 20), Slot(2, POTION, 3), Slot(3, POTION, 5) }) -- one that's exactly right
        assert.same({ ["0:3"] = { id = POTION, to = "mail", who = "me", n = 5 } }, marks)
        marks, R().seen, R().want = {}, nil, 6
        Apply({ Slot(1, POTION, 4) }); assert.equal(4, R().ready); assert.equal(2, R().banked) -- 2 of the bank's 4
        assert.is_false(Apply({ Slot(1, POTION, 4) }))
        Apply({ Slot(1, POTION, 4), Slot(2, POTION, 4) }); assert.equal(2, marks["0:2"].n); assert.equal(0, R().banked)
        Apply({ Slot(1, POTION, 9), Slot(2, POTION, 4) }) -- a stack has grown: still only 6
        assert.equal(6, R().ready)
    end)

    it("leaves whole a stack you picked for them yourself", function()
        R().want = 5
        marks["0:1"] = { id = POTION, to = "mail", who = "me" }
        Apply({ Slot(1, POTION, 20), Slot(2, POTION, 3) })
        assert.is_nil(marks["0:1"].n); assert.is_nil(marks["0:2"])
    end)

    it("keeps an amount between 1 and all of them", function()
        assert.equal(5, Logic.AskAmount("5", 20)); assert.equal(1, Logic.AskAmount(0, 20)); assert.equal(1, Logic.AskAmount(-4, 20))
        assert.is_nil(Logic.AskAmount(20, 20)); assert.is_nil(Logic.AskAmount(99, 20)); assert.is_nil(Logic.AskAmount("", 20))
    end)

    it("lists the oldest first, without the ones put off", function()
        requests.a = { at = 5, ready = 1 }; requests.b = { at = 3, ready = 1 }; requests.c = { at = 1, ready = 1 }
        local list = Logic.RequestList(requests, { c = true })
        assert.equal(2, #list); assert.equal("b", list[1].item); assert.equal("a", list[2].item)
    end)
end)
