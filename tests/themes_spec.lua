-- The theme list: every theme sits in a group, and painted ones have art
describe("themes", function()
    local ns = {}
    -- dCore makes one global, so keep it to this test
    local env = setmetatable({}, { __index = _G })
    setfenv(assert(loadfile("tests/dCore.lua")), env)("dCore", {})
    setfenv(assert(loadfile("Theme.lua")), env)("dbag", ns)
    local ans = {}
    assert(loadfile("Logic.lua"))("dbag", ans)
    assert(loadfile("Art.lua"))("dbag", ans)

    it("are each in the Standard, Classes, Factions or Races group", function()
        local ok = { Standard = true, Classes = true, Factions = true, Races = true }
        for _, th in ipairs(ns.THEMES) do
            assert.is_true(ok[th.group] == true, th.id .. " has no group")
        end
    end)

    it("have unique ids and names", function()
        local ids, names = {}, {}
        for _, th in ipairs(ns.THEMES) do
            assert.is_nil(ids[th.id], th.id .. " twice"); ids[th.id] = true
            assert.is_nil(names[th.name], th.name .. " twice"); names[th.name] = true
        end
    end)

    it("point painted themes at artwork that exists", function()
        for _, th in ipairs(ns.THEMES) do
            if th.art then assert.is_table(ans.ART_SETS[th.art], th.id .. " art") end
        end
    end)
end)
