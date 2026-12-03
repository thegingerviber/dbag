-- The category sort: stack merging, then putting items in section order
local helper = require("tests.helper")

-- sort key for an item: section rank, then name
local function Key(rank, name, count)
    return { rank = rank, class = 0, sub = 0, q = 1, name = name, count = count or 1 }
end
local function Item(id, rank, name, count, max)
    return { id = id, count = count or 1, max = max or 1, key = Key(rank, name, count) }
end

describe("the category sort", function()
    local Logic
    before_each(function() Logic = helper.Logic() end)

    local function Sort(bags, slots)
        local steps = Logic.PlanSort(slots, function(s) return bags[s] and bags[s].key or nil end)
        helper.Apply(bags, steps)
        return steps
    end
    local function Merge(bags, slots)
        local steps = Logic.PlanMerges(slots,
            function(s) local it = bags[s]; return it and { itemID = it.id, stackCount = it.count } or nil end,
            function(id) for _, s in ipairs(slots) do if bags[s] and bags[s].id == id then return bags[s].max end end end)
        helper.Apply(bags, steps)
        return steps
    end

    it("puts items in section order", function()
        local bags, slots = helper.Bags {
            Item(30, 3, "Potion"), Item(10, 1, "Sword"), Item(20, 2, "Bread"),
        }
        Sort(bags, slots)
        assert.same({ 10, 20, 30 }, helper.Ids(bags, slots))
    end)

    it("shifts everything left, leaving the empty slots at the end", function()
        local bags, slots = helper.Bags { false, Item(10, 1, "A"), false, false, Item(20, 1, "B"), false }
        Sort(bags, slots)
        assert.same({ 10, 20, false, false, false, false }, helper.Ids(bags, slots))
    end)

    it("tidies a special bag on its own (the ammo pouch case)", function()
        -- an ammo pouch with a gap at the front, sorted as its own group
        local bags, slots = helper.Bags { false, Item(1, 4, "Arrow", 200, 200), Item(1, 4, "Arrow", 200, 200), false }
        Sort(bags, slots)
        assert.same({ 1, 1, false, false }, helper.Ids(bags, slots))
    end)

    it("does nothing when the bags are already in order", function()
        local bags, slots = helper.Bags { Item(10, 1, "A"), Item(20, 2, "B"), false }
        assert.same({}, Sort(bags, slots))
    end)

    it("never touches a locked slot (it isn't in the list it's given)", function()
        local bags, slots = helper.Bags { Item(30, 3, "C"), Item(99, 9, "Locked"), Item(10, 1, "A") }
        local unlocked = { slots[1], slots[3] }
        local steps = Logic.PlanSort(unlocked, function(s) return bags[s] and bags[s].key or nil end)
        for _, step in ipairs(steps) do
            assert.is_not.equal(slots[2], step[1])
            assert.is_not.equal(slots[2], step[2])
        end
        helper.Apply(bags, steps)
        assert.same({ 10, 99, 30 }, helper.Ids(bags, slots))
    end)

    it("handles a full, jumbled bag without losing or duplicating anything", function()
        local contents, ids = {}, {}
        for i = 1, 30 do
            local rank = (i * 7) % 5 + 1
            contents[i] = (i % 4 == 0) and false or Item(i, rank, ("item%02d"):format(i))
            if contents[i] then ids[#ids + 1] = i end
        end
        local bags, slots = helper.Bags(contents)
        Sort(bags, slots)
        local seen, after = {}, helper.Ids(bags, slots)
        local lastRank, gap = 0, false
        for _, s in ipairs(slots) do
            local it = bags[s]
            if it then
                assert.is_false(gap, "an item came after an empty slot")
                assert.is_true(it.key.rank >= lastRank, "items are out of section order")
                lastRank = it.key.rank
                assert.is_nil(seen[it.id], "an item was duplicated")
                seen[it.id] = true
            else
                gap = true
            end
        end
        for _, id in ipairs(ids) do assert.is_true(seen[id], "item " .. id .. " went missing") end
        assert.equal(30, #after)
    end)

    describe("merging stacks", function()
        it("combines partial stacks of the same item", function()
            local bags, slots = helper.Bags { Item(1, 1, "Arrow", 150, 200), Item(1, 1, "Arrow", 30, 200),
                Item(1, 1, "Arrow", 100, 200) }
            Merge(bags, slots)
            local total, stacks = 0, 0
            for _, s in ipairs(slots) do if bags[s] then total = total + bags[s].count; stacks = stacks + 1 end end
            assert.equal(280, total)  -- nothing lost
            assert.equal(2, stacks)   -- 200 + 80
        end)

        it("leaves full stacks and different items alone", function()
            local bags, slots = helper.Bags { Item(1, 1, "Arrow", 200, 200), Item(2, 1, "Bullet", 5, 200),
                Item(1, 1, "Arrow", 200, 200) }
            assert.same({}, Merge(bags, slots))
        end)

        it("ignores items that don't stack", function()
            local bags, slots = helper.Bags { Item(5, 1, "Sword", 1, 1), Item(5, 1, "Sword", 1, 1) }
            assert.same({}, Merge(bags, slots))
        end)
    end)
end)
