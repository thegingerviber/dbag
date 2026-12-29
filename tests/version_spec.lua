-- dBag needs a new enough dCore. With an old one it stays off: nothing loads,
-- nothing opens, saved settings aren't touched, and dCore says why in chat.
local forever = require("tests.forever")

local function Files()
    local files = {}
    for line in io.lines("dbag.toc") do files[#files + 1] = line:match("^(%w+%.lua)") end
    return files
end

local function Copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = Copy(x) end
    return out
end

-- The real dCore, pretending to be another version, in a stand-in game
local function DCore(version)
    local game = forever.Game({})
    game.env.date, game.env.UIParent = os.date, forever.FakeFrame()
    setfenv(assert(loadfile("tests/dCore.lua")), game.env)("dCore", {})
    game.env.dCore.VERSION = version
    return game
end

describe("with a dCore that's too old", function()
    local game, ns, touched, saved, env
    local SAVED = {
        dbagDB = { schema = 4, theme = "druid", font = "philosopherall", autoSell = true, assign = { [2589] = "reagent" } },
        dbagInventory = { ["Me-Forever#1"] = { name = "Me", theme = "mage", marks = { ["0:1"] = { id = 2589, to = "mail" } } } },
    }

    before_each(function()
        game, ns, touched = DCore("0.4.0"), {}, {}
        saved = Copy(SAVED)
        -- dBag's files get dCore and nothing else. Reading anything more of the
        -- game's, or setting a global, is noted here, so nothing slips through.
        env = setmetatable({}, {
            __index = function(_, k)
                if k == "dCore" then return game.env.dCore end
                touched[#touched + 1] = "read " .. k
                return saved[k] or game.env[k]
            end,
            __newindex = function(t, k, v)
                if k ~= "dbag_OnCompartmentClick" then touched[#touched + 1] = "set " .. k end
                rawset(t, k, v)
            end,
        })
        game.framesBefore = #game.frames
        for _, file in ipairs(Files()) do
            local ok, err = pcall(setfenv(assert(loadfile(file)), env), "dbag", ns)
            assert.is_true(ok, file .. ": " .. tostring(err))
        end
    end)

    local function LogIn()
        for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "BAG_UPDATE", "MERCHANT_SHOW",
            "MAIL_SHOW", "BANKFRAME_OPENED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_LOGOUT" }) do
            for _, f in ipairs({ unpack(game.frames) }) do
                -- dCore's own frame only registers for PLAYER_LOGIN; the stand-in doesn't check that
                if event == "PLAYER_LOGIN" or f ~= game.frames[game.framesBefore + 1] then f:Fire(event, "dbag") end
            end
        end
    end

    it("loads every file without an error, and does nothing in any of them", function()
        assert.is_true(#Files() >= 20, "couldn't read the file list in dbag.toc")
        assert.is_true(ns.off)
        assert.same({}, touched)
        assert.same({ off = true }, ns) -- no file added anything
    end)

    it("makes no windows: the only frame is dCore's, for its message", function()
        assert.equal(game.framesBefore + 1, #game.frames)
    end)

    it("leaves the saved settings exactly as they were", function()
        LogIn()
        assert.same(SAVED, saved)
        assert.is_nil(game.env.dCoreDB) -- and hands dCore no old theme or font
    end)

    it("says why once, at login", function()
        assert.equal(0, #game.printed)
        LogIn()
        assert.equal(1, #game.printed)
        assert.truthy(game.printed[1]:find("dBag is switched off: please update dCore", 1, true))
        assert.truthy(game.printed[1]:find("needs dCore 0.5.0 or newer, and you have 0.4.0", 1, true))
    end)

    it("does nothing when it's clicked in the game's addon menu", function()
        local name = io.open("dbag.toc"):read("*a"):match("## AddonCompartmentFunc: ([%w_]+)")
        local click = rawget(env, name)
        assert.is_function(click)
        assert.has_no.errors(function() click("dbag", "LeftButton") end)
        assert.same({}, touched)
    end)
end)

describe("with a new enough dCore", function()
    for _, version in ipairs({ "0.5.0", "0.5.1", "0.10.0", "1.0.0" }) do
        it("starts as usual on " .. version, function()
            local game, ns = DCore(version), {}
            setfenv(assert(loadfile("Init.lua")), game.env)("dbag", ns)
            assert.is_nil(ns.off)
            assert.is_function(ns.SafeCall)
            assert.is_nil(game.env.dbag_OnCompartmentClick) -- Core.lua makes the real one
            assert.equal(0, #game.printed)
        end)
    end

    it("the copy these tests use is one dBag accepts", function()
        local game = forever.Game({})
        setfenv(assert(loadfile("tests/dCore.lua")), game.env)("dCore", {})
        assert.is_true(game.env.dCore.Needs("dBag", "0.5.0"))
    end)
end)

it("every file stops before it uses anything when dBag is off", function()
    for _, file in ipairs(Files()) do
        if file ~= "Init.lua" then
            local code = {}
            for line in io.lines(file) do
                if not line:match("^%s*%-%-") and line:match("%S") then code[#code + 1] = line end
                if #code == 2 then break end
            end
            assert.truthy(code[1]:match("^local [%w_]+, ns = %.%.%."), file .. " starts with something else")
            assert.truthy(code[2]:match("^if ns%.off then return end"), file .. " doesn't stop when dBag is off")
        end
    end
end)
