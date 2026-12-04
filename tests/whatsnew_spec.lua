-- The What's New window: who sees what at login
local helper = require("tests.helper")

describe("what's new", function()
    local Logic
    before_each(function() Logic = helper.Logic() end)
    local LOG = {
        { version = "1.10.0", notes = { "c" } },
        { version = "1.2.0", notes = { "b" } },
        { version = "1.1.0", notes = { "a" } },
        { version = "1.0.0", notes = { "first" } },
    }

    it("compares version numbers part by part", function()
        assert.is_true(Logic.VersionLess("1.9.0", "1.10.0"))
        assert.is_true(Logic.VersionLess("1.0", "1.0.1"))
        assert.is_false(Logic.VersionLess("1.2.0", "1.2.0"))
        assert.is_false(Logic.VersionLess("2.0.0", "1.99.9"))
    end)

    it("welcomes a brand-new install instead of listing changes", function()
        assert.equal("welcome", Logic.WhatsNew(LOG, nil, "1.2.0", true))
    end)

    it("stays quiet for someone who had dBag before notes existed", function()
        assert.is_nil(Logic.WhatsNew(LOG, nil, "1.2.0", false))
    end)

    it("stays quiet when nothing has changed", function()
        assert.is_nil(Logic.WhatsNew(LOG, "1.2.0", "1.2.0", false))
    end)

    it("lists every release missed, newest first, but nothing past this version", function()
        local kind, missed = Logic.WhatsNew(LOG, "1.0.0", "1.2.0", false)
        assert.equal("notes", kind)
        assert.equal(2, #missed)
        assert.equal("1.2.0", missed[1].version)
        assert.equal("1.1.0", missed[2].version)
    end)

    it("ships notes for the version in the .toc, newest first", function()
        local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
        _G.CreateFrame = function()
            return setmetatable({}, { __index = function() return function() end end })
        end
        assert(loadfile("WhatsNew.lua"))("dbag", ns)
        local toc = io.open("dbag.toc"):read("*a")
        local version = toc:match("## Version: ([%d%.]+)")
        assert.equal(version, ns.CHANGELOG[1].version, "add notes for " .. tostring(version) .. " to WhatsNew.lua")
        for i = 2, #ns.CHANGELOG do
            assert.is_true(Logic.VersionLess(ns.CHANGELOG[i].version, ns.CHANGELOG[i - 1].version))
        end
        for _, entry in ipairs(ns.CHANGELOG) do
            assert.is_true(#entry.notes >= 1 and #entry.notes <= 6, entry.version .. " needs 1 to 6 short notes")
        end
    end)
end)
