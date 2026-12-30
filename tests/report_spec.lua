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
