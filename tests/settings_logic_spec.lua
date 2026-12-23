-- The settings pages' and selling order's pure logic (Logic.lua).
local ns = {}
assert(loadfile("Logic.lua"))("dbag", ns)
local Logic = ns.Logic

describe("the order things are sold in", function()
    it("is grey junk first, then anything else, then gear from the lowest quality", function()
        local list = {
            { 0, 1, 1, quality = 3, gear = true }, { 0, 2, 2, quality = 1 }, { 0, 3, 3, quality = 0, gear = true },
            { 0, 4, 4, quality = 2, gear = true }, { 0, 5, 5, quality = 0 }, { 0, 6, 6, quality = 4 },
        }
        local slots = {}
        for i, e in ipairs(Logic.SellOrder(list)) do slots[i] = e[2] end
        assert.same({ 3, 5, 2, 6, 4, 1 }, slots)
        assert.equal(1, list[1][2]) -- the list itself is left as it was
    end)

    it("copes with an item that hasn't loaded", function()
        assert.equal(2, #Logic.SellOrder({ { 0, 1, 1 }, { 0, 2, 2, quality = 0 } }))
    end)
end)

describe("the line of item names", function()
    it("names three at most and counts the rest", function()
        local line, more = Logic.NamesLine({ "A", "B", "C", "D", "E" })
        assert.equal("A, B, C", line)
        assert.equal(2, more)
    end)

    it("names fewer when they're long, but always one", function()
        local line, more = Logic.NamesLine({ ("x"):rep(60), "B" })
        assert.equal(60, #line)
        assert.equal(1, more)
        assert.equal("", (Logic.NamesLine({})))
    end)
end)

describe("the Window page", function()
    it("knows what had to shrink to fit the screen", function()
        assert.is_nil(Logic.FitNote(14, 37, 14, 37))
        assert.equal("slots", Logic.FitNote(14, 28, 14, 37))
        assert.equal("columns", Logic.FitNote(12, 37, 14, 37))
        assert.equal("both", Logic.FitNote(12, 28, 14, 37))
    end)

    it("keeps its own copy of the settings for Undo", function()
        local db = { columns = 14, slotSize = 37 }
        local s = Logic.WindowSnapshot(db)
        db.columns = 20
        assert.equal(14, s.columns)
        assert.equal(37, s.slotSize)
    end)
end)
