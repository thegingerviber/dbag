-- Loads dbag's Logic.lua outside the game, the way WoW does: each addon
-- file is called with the addon name and a shared namespace table.
local helper = {}

function helper.Logic()
    local ns = {}
    local chunk = assert(loadfile("Logic.lua"))
    chunk("dbag", ns)
    return ns.Logic
end

-- A pretend bag: slots in order, each holding an item or nothing.
-- Items: { id = 1234, count = 5, max = 20, key = <sort key> }
function helper.Bags(contents)
    local bags, slots = {}, {}
    for i, item in ipairs(contents) do
        local slot = { 1, i }
        slots[i] = slot
        bags[slot] = item or false
    end
    return bags, slots
end

-- Plays a plan back the way the game would: picking an item up and putting
-- it on another slot moves it there, swaps with what was there, or tops up
-- a stack of the same item.
function helper.Apply(bags, steps)
    for _, step in ipairs(steps) do
        local from, to = step[1], step[2]
        local a, b = bags[from], bags[to]
        assert(a, "a move started from an empty slot")
        if b and b.id == a.id and b.count < b.max then
            local moved = math.min(b.max - b.count, a.count)
            b.count, a.count = b.count + moved, a.count - moved
            if a.count == 0 then bags[from] = false end
        else
            bags[from], bags[to] = b or false, a
        end
    end
end

-- What's in each slot, in order, as a list of ids (false for empty)
function helper.Ids(bags, slots)
    local out = {}
    for i, s in ipairs(slots) do out[i] = bags[s] and bags[s].id or false end
    return out
end

return helper
