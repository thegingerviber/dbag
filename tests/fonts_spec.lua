-- The font choices, and the crash found on 22 December 2026: giving an edit
-- box its own font object makes it copy itself without end, and WoW closes.
local helper = require("tests.helper")

local function Files()
    local list = {}
    for line in io.lines("dbag.toc") do
        local file = line:gsub("\r", ""):match("^([%w_/\\]+%.lua)$")
        if file then list[#list + 1] = (file:gsub("\\", "/")) end
    end
    return list
end

describe("fonts", function()
    it("are never set from a font object read back off a frame", function()
        local files = Files()
        assert.is_true(#files >= 10, "couldn't read the file list in dbag.toc")
        for _, file in ipairs(files) do
            local n = 0
            for line in io.lines(file) do
                n = n + 1
                local code = line:gsub("%-%-.*$", "")
                assert.is_nil(code:find("GetFontObject", 1, true), ("%s:%d: use ns.UseBoxFont instead"):format(file, n))
            end
        end
    end)

    it("are all in dCore, with their licences", function()
        local env = setmetatable({}, { __index = _G }) -- dCore makes one global, so keep it to this test
        setfenv(assert(loadfile("tests/dCore.lua")), env)("dCore", {})
        local seen = 0
        for _, font in ipairs(env.dCore.FONTS) do
            for _, path in ipairs({ font.head, font.body }) do
                if path:find("dCore", 1, true) then
                    seen = seen + 1
                    assert.is_truthy(helper.DCoreFile(path), path .. " is missing")
                    local licence = path:gsub("([^\\]-)%-[^\\]+$", "OFL-%1.txt")
                    assert.is_truthy(helper.DCoreFile(licence), path .. " has no licence file")
                end
            end
        end
        assert.is_true(seen >= 5, "found only " .. seen .. " font files")
    end)

    it("keep the ids saved in players' settings", function()
        local env = setmetatable({}, { __index = _G })
        setfenv(assert(loadfile("tests/dCore.lua")), env)("dCore", {})
        for _, id in ipairs({ "game", "philosopher", "marcellus", "almendra", "philosopherall", "barlow", "friz", "arial", "morpheus", "skurri" }) do
            assert.equal(id, env.dCore.Font(id).id)
        end
        assert.equal("game", env.dCore.Font(nil).id)
    end)
end)
