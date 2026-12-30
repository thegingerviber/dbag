-- The update notes themselves. Who sees them, and where, is in window_spec.lua
local helper = require("tests.helper")

describe("what's new", function()
    local Logic
    before_each(function() Logic = helper.Logic() end)

    it("compares version numbers part by part", function()
        assert.is_true(Logic.VersionLess("1.9.0", "1.10.0"))
        assert.is_true(Logic.VersionLess("1.0", "1.0.1"))
        assert.is_false(Logic.VersionLess("1.2.0", "1.2.0"))
        assert.is_false(Logic.VersionLess("2.0.0", "1.99.9"))
    end)

    it("ships notes for the version in the .toc, newest first", function()
        local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
        _G.CreateFrame = function()
            return setmetatable({}, { __index = function() return function() end end })
        end
        _G.dCore = {}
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
