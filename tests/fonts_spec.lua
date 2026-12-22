-- The font choices, and the crash found on 22 December 2026: giving an edit
-- box its own font object makes it copy itself without end, and WoW closes.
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

    it("ship with their files and licences", function()
        local seen = 0
        for line in io.lines("Fonts.lua") do
            for name in line:gmatch('"([%w%-]+%.ttf)"') do
                seen = seen + 1
                local f = io.open("Media/Fonts/" .. name, "rb")
                assert.is_truthy(f, name .. " is missing"); f:close()
                local licence = io.open("Media/Fonts/OFL-" .. name:match("^[^-]+") .. ".txt", "rb")
                assert.is_truthy(licence, name .. " has no licence file"); licence:close()
            end
        end
        assert.is_true(seen >= 5, "found only " .. seen .. " font files named in Fonts.lua")
    end)
end)
