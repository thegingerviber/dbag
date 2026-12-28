-- Logging in: how each character is saved and which theme it starts on,
-- run against the WoW Forever stand-in.
local forever = require("tests.forever")

-- look: what dCore has saved
local function LogIn(opts, inventory, db, look)
    local game = forever.Game(opts)
    game.env.dbagInventory = inventory
    game.env.dbagDB, game.env.dCoreDB = db or {}, look
    local ns = { SafeCall = function(_, fn, ...) return fn(...) end }
    forever.Load(game, "Inventory.lua", ns)
    game.frames[1]:Fire("PLAYER_LOGIN")
    return game, ns, game.env.dCore
end

describe("logging in on WoW Forever", function()
    it("keeps two characters with the same name on one realm apart", function()
        local inv = {}
        LogIn({ me = "Swift", class = "MAGE", guid = "Player-1-0001" }, inv)
        LogIn({ me = "Swift", class = "SHAMAN", guid = "Player-1-0002" }, inv)
        local n = 0
        for _, rec in pairs(inv) do n = n + 1; assert.equal("Swift", rec.name) end
        assert.equal(2, n)
    end)

    it("starts a new character on its class's theme, whatever others have picked", function()
        local inv, db, look = {}, { theme = "hunterpack" }, {}
        for _ = 1, 2 do -- the same the next time it logs in
            local _, _, d = LogIn({ me = "Swift", class = "MAGE", guid = "Player-1-0001" }, inv, db, look)
            assert.equal("mage", d.LookTheme().id)
        end
        local _, _, d = LogIn({ me = "Swift", class = "MAGE", guid = "Player-1-0001" }, inv, db, look)
        d.PickLook({ theme = "kaldorei" })
        _, _, d = LogIn({ me = "Swift", class = "SHAMAN", guid = "Player-1-0002" }, inv, db, look)
        assert.equal("shaman", d.LookTheme().id)
        _, _, d = LogIn({ me = "Swift", class = "MAGE", guid = "Player-1-0001" }, inv, db, look)
        assert.equal("kaldorei", d.LookTheme().id)
    end)

    it("hands the look picked in older versions to dCore, once", function()
        local key = "Swift-Forever#Player-1-0001"
        local inv, db, look = { [key] = { name = "Swift", class = "MAGE", theme = "druid" } }, { theme = "hunterpack", font = "marcellus", frameDesign = "mini" }, {}
        local _, _, d = LogIn({ me = "Swift", class = "MAGE", guid = "Player-1-0001" }, inv, db, look)
        assert.same({ "druid", "marcellus", "mini" }, { d.LookTheme().id, d.LookFont().id, d.LookDesign() })
        d.PickLook({ theme = "priest", font = "game", design = "full" })
        _, _, d = LogIn({ me = "Swift", class = "MAGE", guid = "Player-1-0001" }, inv, db, look)
        assert.same({ "priest", "game", "full" }, { d.LookTheme().id, d.LookFont().id, d.LookDesign() })
    end)

    it("hands a character saved before 1.2.0 its old record and the theme it had", function()
        local inv = { ["Swift-Forever"] = { name = "Swift", class = "MAGE", snapBankAt = 50 } }
        local _, ns, d = LogIn({ me = "Swift", class = "MAGE", guid = "Player-1-0001" }, inv, { theme = "skyborne" })
        assert.equal(50, ns.MyRecord().snapBankAt) -- the saved bank came across
        assert.equal("skyborne", d.LookTheme().id)
        assert.is_nil(inv["Swift-Forever"])
    end)

    it("still works if the game has no character id", function()
        local inv = {}
        local _, ns = LogIn({ me = "Swift", class = "MAGE" }, inv)
        assert.equal("Swift-Forever", ns.MyKey())
    end)
end)
