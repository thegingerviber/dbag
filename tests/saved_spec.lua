-- Saving characters' bags compactly, and only re-reading bags that changed
local helper = require("tests.helper")

describe("saved bags", function()
    local Logic
    before_each(function() Logic = helper.Logic() end)

    local link = "|cff1eff00|Hitem:2589:0:0:0:0:0:0:0:34|h[Linen Cloth]|h|r"

    it("stores an item string instead of the whole link", function()
        assert.equal("item:2589:0:0:0:0:0:0:0:34", Logic.ItemString(link))
        assert.equal(2589, Logic.ItemIDOf(Logic.ItemString(link)))
        assert.is_nil(Logic.ItemIDOf(nil))
    end)

    it("reads both the new compact form and the older form", function()
        local new = { items = { [3] = "item:2589" }, counts = { [3] = 12 }, bound = {} }
        assert.same({ "item:2589", 12, false }, { Logic.SavedSlot(new, 3) })
        local single = { items = { [1] = "item:6948" } }
        assert.same({ "item:6948", 1, false }, { Logic.SavedSlot(single, 1) })
        local old = { items = { [2] = { l = link, c = 5, b = true } } }
        assert.same({ "item:2589:0:0:0:0:0:0:0:34", 5, true }, { Logic.SavedSlot(old, 2) })
        assert.is_nil(Logic.SavedSlot(new, 9))
    end)

    it("totals each item across saved bags", function()
        local bags = {
            { items = { [1] = "item:2589", [2] = "item:2589" }, counts = { [1] = 20, [2] = 7 } },
            { items = { [5] = "item:6948" } },
        }
        assert.same({ [2589] = 27, [6948] = 1 }, Logic.CountsIn(bags))
    end)

    describe("re-reading only what changed", function()
        local function reader(log)
            return function(id) log[#log + 1] = id; return { id = id, size = 10, items = {} } end
        end

        it("reads every bag the first time", function()
            local log = {}
            local list, reads = Logic.RefreshContainers(nil, { 0, 1, 2 }, {}, reader(log))
            assert.equal(3, reads)
            assert.same({ 0, 1, 2 }, log)
            assert.equal(3, #list)
        end)

        it("keeps unchanged bags and reads only the changed ones", function()
            local old = { { id = 0, tag = "kept" }, { id = 1, tag = "kept" }, { id = 2, tag = "kept" } }
            local log = {}
            local list, reads = Logic.RefreshContainers(old, { 0, 1, 2 }, { [1] = true }, reader(log))
            assert.equal(1, reads)
            assert.same({ 1 }, log)
            assert.equal("kept", list[1].tag)
            assert.is_nil(list[2].tag)
            assert.equal("kept", list[3].tag)
        end)

        it("drops a bag that's been taken out, and reads a new one", function()
            local old = { { id = 0 }, { id = 1 } }
            local log = {}
            local list = Logic.RefreshContainers(old, { 0, 3 }, {}, reader(log))
            assert.same({ 3 }, log)
            assert.equal(0, list[1].id)
            assert.equal(3, list[2].id)
        end)

        it("leaves out bags with no slots", function()
            local list = Logic.RefreshContainers(nil, { 0, 4 }, {}, function(id)
                if id == 4 then return nil end
                return { id = id }
            end)
            assert.equal(1, #list)
        end)
    end)
end)
