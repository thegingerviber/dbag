-- Which section each kind of item lands in
local helper = require("tests.helper")

describe("sorting items into sections", function()
    local Logic
    before_each(function() Logic = helper.Logic() end)

    local function cat(info, f, ctx)
        return Logic.AutoCategory(info, f or {}, ctx)
    end

    it("puts quest items in Quest, whether the game flags the slot or the item is a quest item", function()
        assert.equal("quest", cat({ itemID = 1, quality = 1 }, { classID = 15 }, { quest = true }))
        assert.equal("quest", cat({ itemID = 1, quality = 1 }, { classID = 12 }))
    end)

    it("checks quest before junk, so grey quest items aren't sold", function()
        assert.equal("quest", cat({ itemID = 1, quality = 0 }, { classID = 12 }))
    end)

    it("puts arrows and bullets in Ammo, even grey ones", function()
        assert.equal("ammo", cat({ itemID = 2512, quality = 1 }, { classID = 6 }))
        assert.equal("ammo", cat({ itemID = 2512, quality = 0 }, { classID = 6 }))
    end)

    it("puts WoW Forever camping items in Camp Items", function()
        assert.equal("camp", cat({ itemID = 279956, quality = 1 }, { classID = 15 }))
        assert.equal("camp", cat({ itemID = 211527, quality = 1 }, { classID = 15 })) -- Cozy Sleeping Bag
    end)

    it("only sends grey items to Vendor automatically", function()
        assert.equal("vendor", cat({ itemID = 3, quality = 0 }, { classID = 15 }))
        assert.equal("misc", cat({ itemID = 3, quality = 1 }, { classID = 15 }))
    end)

    it("never sends soulbound gear to Vendor (it stays in Equipment)", function()
        assert.equal("equip", cat({ itemID = 4, quality = 2, isBound = true }, { classID = 4, equipLoc = "INVTYPE_CHEST" }))
    end)

    it("puts crafting materials, and anything in the Reagent Bag, in Reagents", function()
        assert.equal("reagent", cat({ itemID = 2318, quality = 1 }, { classID = 7 })) -- Light Leather
        assert.equal("reagent", cat({ itemID = 5, quality = 1 }, { classID = 5 }))
        assert.equal("reagent", cat({ itemID = 6, quality = 1 }, { classID = 0 }, { inReagentBag = true }))
    end)

    it("puts recipes, profession items and profession tools in Professions", function()
        assert.equal("prof", cat({ itemID = 7, quality = 1 }, { classID = 9 }))
        assert.equal("prof", cat({ itemID = 8, quality = 1 }, { classID = 19 }))
        assert.equal("prof", cat({ itemID = 2901, quality = 1 }, { classID = 15 })) -- Mining Pick
    end)

    it("puts wearable gear in Equipment and food or potions in Consumables", function()
        assert.equal("equip", cat({ itemID = 9, quality = 2 }, { classID = 2, equipLoc = "INVTYPE_RANGED" }))
        assert.equal("cons", cat({ itemID = 10, quality = 1 }, { classID = 0 }))
    end)

    it("never fills Auction House or Mail automatically", function()
        for _, classID in ipairs({ 0, 1, 2, 4, 5, 7, 9, 12, 15, 19 }) do
            local c = cat({ itemID = 11, quality = 3 }, { classID = classID })
            assert.is_not.equal("ah", c)
            assert.is_not.equal("mail", c)
        end
    end)

    describe("items you've put in a section yourself", function()
        local exists = function(id) return id ~= "removed" end

        it("stay in the section you chose", function()
            assert.equal("ah", Logic.Categorize({ itemID = 2318, quality = 1 }, { classID = 7 }, {}, { [2318] = "ah" }, exists))
        end)

        it("go back to automatic sorting if that section no longer exists", function()
            assert.equal("reagent",
                Logic.Categorize({ itemID = 2318, quality = 1 }, { classID = 7 }, {}, { [2318] = "removed" }, exists))
        end)
    end)
end)
