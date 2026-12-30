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

-- Loads the dCore addon into a pretend game, as the game would before dBag.
-- old: 0.5.0 as it was released, which has no What's New window or Feedback page. To run every
-- test with that one: OLD_DCORE=1 busted
function helper.LoadDCore(env, old)
    old = old or os.getenv("OLD_DCORE")
    local folder = old and "tests/fixtures/dcore-0.5.0/" or "tests/"
    for _, file in ipairs(old and { "dCore", "dCoreSettings" } or { "dCore", "dCoreSettings", "dCoreWhatsNew", "dCoreFeedback" }) do
        setfenv(assert(loadfile(folder .. file .. ".lua")), env)("dCore", {})
    end
end

-- A file of dCore's, by the path the game would load ("Interface\\AddOns\\dCore\\Media\\...").
-- Returns its size in bytes (nil if dCore has no such file) from the list in
-- dCore-media.txt, and its contents if the dcore repo is next to this one. On
-- GitHub it isn't, so checks of what's in a picture only run on a computer with both.
local sizes
function helper.DCoreFile(path)
    if not sizes then
        sizes = {}
        for line in io.lines("tests/dCore-media.txt") do
            local file, size = line:match("^(%S+) (%d+)$")
            if file then sizes[file] = tonumber(size) end
        end
    end
    local file = path:match("^Interface\\AddOns\\dCore\\Media\\(.+)$")
    if not file then return nil end
    file = file:gsub("\\", "/")
    if not file:find("%.%w+$") then file = file .. ".tga" end -- the game adds it for pictures
    local f = io.open((os.getenv("DCORE") or "../dcore") .. "/Media/" .. file, "rb")
    local data = f and f:read("*a")
    if f then f:close() end
    return sizes[file], data
end

return helper
