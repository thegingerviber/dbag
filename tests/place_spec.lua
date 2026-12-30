local Logic = require("tests.helper").Logic()
describe("finding room for the search results", function()
    local function Clear(x, y, o) return x + 360 <= o[1] or o[1] + o[3] <= x or y + 400 <= o[2] or o[2] + o[4] <= y end
    it("keeps the place you want when it's free", function()
        local x, y, covers = Logic.FreeSpot(360, 400, 1980, 900, 24, { { 500, 400 } }, { { 44, 400, 360, 400 }, { 888, 100, 1000, 700 } })
        assert.same({ 500, 400, 0 }, { x, y, covers })
    end)
    it("goes beside the other window when they'd share a place", function()
        local post, bags = { 504, 400, 360, 400 }, { 888, 100, 1000, 700 }
        local x, y, covers = Logic.FreeSpot(360, 400, 1980, 900, 24, { { 504, 400 } }, { post, bags })
        assert.same({ 120, 400, 0 }, { x, y, covers })
    end)
    it("never covers anything when there's a clear place, and always stays on the screen", function()
        for bx = 0, 1000, 125 do for px = 0, 1600, 100 do for py = 0, 500, 100 do
            local post, bags = { px, py, 360, 400 }, { bx, 100, 700, 600 }
            local x, y, covers = Logic.FreeSpot(360, 400, 1980, 900, 24, { { px, py } }, { post, bags })
            assert.is_true(x >= 0 and x <= 1620 and y >= 0 and y <= 500)
            assert.equal(covers == 0, Clear(x, y, post) and Clear(x, y, bags))
        end end end
    end)
    it("covers as little as it can on a small screen", function()
        local x, y, covers = Logic.FreeSpot(360, 400, 1100, 768, 24, { { 0, 300 } }, { { 0, 300, 360, 400 }, { 380, 100, 700, 600 } })
        assert.is_true(covers < 360 * 400); assert.is_true(x >= 0 and y >= 0)
    end)
end)
