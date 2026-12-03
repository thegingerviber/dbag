-- Feedback links: the text a player types turned into a GitHub issue link
local helper = require("tests.helper")

describe("feedback links", function()
    local Logic
    before_each(function() Logic = helper.Logic() end)
    local BASE = "https://github.com/thegingerviber/dbag/issues/new"

    local function Decode(s)
        return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
    end

    it("encodes spaces, symbols and new lines", function()
        assert.equal("a%20b%26c%3Dd%3F", Logic.UrlEncode("a b&c=d?"))
        assert.equal("one%0D%0Atwo", Logic.UrlEncode("one\ntwo"))
        assert.equal("keep-these_.~", Logic.UrlEncode("keep-these_.~"))
    end)

    it("leaves only safe characters in the link", function()
        local url = Logic.IssueURL(BASE, "bug", "Window won't close", "It's 100% broken\n<b>&</b> #1")
        assert.is_nil(url:sub(#BASE + 1):find("[^%w%-%._~%%%?&=]"))
    end)

    it("fills in the label, title and text", function()
        local url = Logic.IssueURL(BASE, "bug", "Sort skips ammo", "Steps:\n1. sort")
        assert.truthy(url:find(BASE .. "?labels=bug&title=", 1, true))
        local body = Decode(url:match("&body=(.*)$"))
        assert.equal("Steps:\r\n1. sort", body)
    end)

    it("cuts a long report to fit, keeping the start", function()
        local lines = { "What happened: the bank tab is empty" }
        for i = 1, 400 do lines[#lines + 1] = "log line " .. i .. " with some detail in it" end
        local url = Logic.IssueURL(BASE, "bug", "Bank empty", table.concat(lines, "\n"), 3000)
        assert.is_true(#url <= 3000)
        local body = Decode(url:match("&body=(.*)$"))
        assert.truthy(body:find("What happened: the bank tab is empty", 1, true))
        assert.truthy(body:find("(cut to fit the link)", 1, true))
        assert.is_nil(body:find("log line 400 ", 1, true))
    end)

    it("keeps a short report whole", function()
        local url = Logic.IssueURL(BASE, "enhancement", "Idea", "Add a bigger font", 3000)
        assert.is_nil(Decode(url):find("cut to fit", 1, true))
    end)
end)
