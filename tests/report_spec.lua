-- Keeping names out of reports, and which log lines go in
local Logic = require("tests.helper").Logic()

describe("a report", function()
    it("takes out whole names only, the longest first", function()
        local names = { Art = "<alt>", ["Art Ley"] = "<alt>", ["D'or"] = "<alt>", ["Zoë"] = "<me>", x = "<alt>" }
        assert.equal("<alt>: Artisan, <alt>, <alt>. <me>! x", Logic.Nameless("Art Ley: Artisan, Art, D'or. Zoë! x", names))
        assert.equal("100% <alt>", Logic.Nameless("100% Art", { Art = "<alt>" }))
        assert.equal("a <id> b", Logic.Nameless("a Player-6855-01017F57 b", {}))
    end)

    it("keeps the newest lines, and every error", function()
        assert.same({ "[ERROR] a", "[INFO] c", "[INFO] d" }, Logic.LogForReport({ "[ERROR] a", "[INFO] b", "[INFO] c", "[INFO] d" }, 2))
        assert.same({}, Logic.LogForReport({}, 40))
    end)
end)

describe("the X on other windows", function()
    it("is as big on screen as the bag window's, but never too small to hit", function()
        for scale = 0.6, 1.2501, 0.05 do
            local across = 22 * Logic.CloseScale(scale)
            assert.is_true(across >= 18 - 1e-9)
            if scale * 22 >= 18 then assert.is_true(math.abs(across - 22 * scale) < 1e-9) end
        end
        assert.equal(1, Logic.CloseScale(nil))
    end)
end)
