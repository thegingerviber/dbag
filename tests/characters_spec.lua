-- Logging in: how each character is saved and which theme it starts on,
-- run against the WoW Forever stand-in.
local forever = require("tests.forever")

local function LogIn(opts, inventory, db)
    local game = forever.Game(opts)
    game.env.dbagInventory = inventory
    game.env.dbagDB = db or {}
    local ns = { SafeCall = function(_, fn, ...) return fn(...) end,
        CLASS_THEMES = { MAGE = "mage", SHAMAN = "shaman", HUNTER = "hunterpack" } }
    forever.Load(game, "Inventory.lua", ns)
    game.frames[1]:Fire("PLAYER_LOGIN")
    return game, ns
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

    it("gives each character its own theme, a new one starting on its class", function()
        local inv, db = {}, { theme = "hunterpack" }
        local _, mage = LogIn({ me = "Swift", class = "MAGE", guid = "Player-1-0001" }, inv, db)
        assert.equal("mage", mage.MyRecord().theme)
        mage.MyRecord().theme = "kaldorei" -- changed on the mage
        local _, shaman = LogIn({ me = "Swift", class = "SHAMAN", guid = "Player-1-0002" }, inv, db)
        assert.equal("shaman", shaman.MyRecord().theme) -- unaffected by the mage's choice
    end)

    it("hands a character saved before 1.2.0 its old record and the theme it had", function()
        local inv = { ["Swift-Forever"] = { name = "Swift", class = "MAGE", snapBankAt = 50 } }
        local _, ns = LogIn({ me = "Swift", class = "MAGE", guid = "Player-1-0001" }, inv, { theme = "skyborne" })
        assert.equal(50, ns.MyRecord().snapBankAt) -- the saved bank came across
        assert.equal("skyborne", ns.MyRecord().theme)
        assert.is_nil(inv["Swift-Forever"])
    end)

    it("still works if the game has no character id", function()
        local inv = {}
        local _, ns = LogIn({ me = "Swift", class = "MAGE" }, inv)
        assert.equal("Swift-Forever", ns.MyKey())
    end)
end)
