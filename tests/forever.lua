-- A stand-in for the WoW Forever game, for testing dBag's game-facing code
-- outside the game. It holds ONLY game functions confirmed to exist on
-- Forever. Anything else is missing here, exactly as in the game, so code
-- that calls a function Forever doesn't have fails its test instead of
-- failing in front of a player.
--
-- CONFIRMED lists where each function was seen working on Forever. Add to it
-- only after it's been checked in game (by Dave, or a /dump he ran).
local forever = {}

forever.CONFIRMED = {
    -- in use since 1.0 and working in game
    "C_Container.GetContainerNumSlots", "C_Container.GetContainerItemInfo", "C_Container.GetContainerNumFreeSlots",
    "C_Item.GetItemInfoInstant", "C_Item.GetItemInfo", "C_Item.GetItemNameByID",
    "GetMoney", "GetMoneyString", "UnitLevel", "UnitClass", "InCombatLockdown", "GetInventoryItemID",
    -- seen working in the ammo restock test, 14 December 2026
    "GetMerchantNumItems", "BuyMerchantItem", "C_MerchantFrame.GetItemInfo", "MerchantFrame",
    -- selling, working in game since 1.0
    "C_Container.UseContainerItem",
    -- Mail to Alt letter filling, seen working 4 December 2026
    "C_Container.PickupContainerItem", "ClickSendMailItemButton", "CursorHasItem", "ClearCursor", "ClearSendMail",
    "SendMailNameEditBox", "SendMailSubjectEditBox", "MailFrameTab2", "UnitName", "UnitFactionGroup",
    "CreateFrame", "C_Timer.After", "time",
    -- saving each character's bags, working since 1.0
    "GetRealmName", "Enum.BagIndex",
}
-- Used by dBag but NOT yet confirmed on Forever. The stand-in leaves these
-- out, so dBag's code must work without them:
--   HasSendMailItem, GetMerchantItemID, C_Item.GetItemFamily,
--   C_Item.DoesItemExistByID, MenuUtil, UnitGUID

-- A frame that accepts any method call and remembers its scripts, enough
-- for files that make an event frame when they load
local FakeFrame
local SIZES = { GetStringWidth = 40, GetWidth = 40, GetHeight = 18 }
FakeFrame = function()
    local scripts, frame, shown, text = {}, {}, true, nil
    return setmetatable(frame, { __index = function(_, k)
        if not k:match("^%u") then return nil end -- fields (b.name, sec.alts) are plain values; methods start with a capital
        if k == "SetScript" or k == "HookScript" then return function(_, name, fn) scripts[name] = fn end end
        if k == "GetScript" then return function(_, name) return scripts[name] end end
        if k == "Fire" then return function(_, event, ...) if scripts.OnEvent then scripts.OnEvent(frame, event, ...) end end end
        if k == "Click" then return function(self) if scripts.OnClick then scripts.OnClick(self, "LeftButton") end end end
        if k == "Show" then return function() shown = true end end
        if k == "Hide" then return function() shown = false end end
        if k == "SetShown" then return function(_, v) shown = v and true or false end end
        if k == "IsShown" then return function() return shown end end
        if k == "SetText" then return function(_, t) text = t end end
        if k == "GetText" then return function() return text end end
        if SIZES[k] then return function() return SIZES[k] end end
        if k == "GetFontString" or k:match("^Create") then return function() return FakeFrame() end end
        return function() end
    end })
end
forever.FakeFrame = FakeFrame

-- Builds a fake game. opts:
--   bags     = { [bag] = { size = 16, family = 0, items = { [slot] = { id, count } } } }
--   merchant = { { id = 3033, price = 100, per = 200 }, ... } (price for `per` items)
--   money, level, ranged (item id), items = { [id] = { classID, subclassID, stack, family, name } }
function forever.Game(opts)
    local g = { bought = {}, printed = {}, money = opts.money or 1000000 }
    local items = opts.items or {}
    local bags = opts.bags or {}

    local function Info(id) return items[id] or {} end
    g.used, g.cursor, g.letter, g.timers, g.frames = {}, nil, {}, {}, {}
    local C_Container = {
        UseContainerItem = function(bag, slot)
            local it = bags[bag] and bags[bag].items[slot]
            g.used[#g.used + 1] = { bag = bag, slot = slot, id = it and it[1] }
            if bags[bag] then bags[bag].items[slot] = nil end -- sold
        end,
        PickupContainerItem = function(bag, slot)
            local it = bags[bag] and bags[bag].items[slot]
            if it and not it.locked then g.cursor = { bag = bag, slot = slot, id = it[1], bound = it.bound } end
        end,
        GetContainerNumSlots = function(bag) return bags[bag] and bags[bag].size or 0 end,
        GetContainerItemInfo = function(bag, slot)
            local it = bags[bag] and bags[bag].items[slot]
            return it and { itemID = it[1], stackCount = it[2], isLocked = it.locked or false } or nil
        end,
        GetContainerNumFreeSlots = function(bag)
            local b = bags[bag]
            if not b then return 0, 0 end
            local free = 0
            for s = 1, b.size do if not b.items[s] then free = free + 1 end end
            return free, b.family or 0
        end,
    }
    local C_Item = {
        GetItemInfoInstant = function(id) local i = Info(id); return id, nil, nil, nil, nil, i.classID, i.subclassID end,
        GetItemInfo = function(id) local i = Info(id); return i.name, nil, nil, nil, i.minLevel, nil, nil, i.stack end,
        GetItemNameByID = function(id) return Info(id).name end,
        -- not confirmed on Forever: dBag must cope without it
        GetItemFamily = nil,
    }
    local merchant = opts.merchant or {}
    local env = {
        C_Container = C_Container, C_Item = C_Item,
        C_MerchantFrame = { GetItemInfo = function(i)
            local m = merchant[i]
            return m and { price = m.price, stackCount = m.per or 1 } or nil
        end },
        GetMerchantNumItems = function() return #merchant end,
        -- item ids come from links on clients without GetMerchantItemID
        GetMerchantItemLink = function(i) return merchant[i] and ("|Hitem:" .. merchant[i].id .. ":|h") end,
        BuyMerchantItem = function(i, n)
            local m = merchant[i]
            g.bought[#g.bought + 1] = { id = m.id, n = n }
            g.money = g.money - math.floor(m.price / (m.per or 1) * n)
        end,
        MerchantFrame = { IsShown = function() return opts.merchantOpen ~= false end },
        -- mail
        CursorHasItem = function() return g.cursor ~= nil end,
        ClearCursor = function() g.cursor = nil end,
        ClickSendMailItemButton = function(n)
            -- puts the held item on the letter; soulbound items stay on the cursor
            if g.cursor and not g.cursor.bound then
                g.letter[n] = g.cursor
                bags[g.cursor.bag].items[g.cursor.slot].locked = true
                g.cursor = nil
            end
        end,
        ClearSendMail = function()
            for _, it in pairs(g.letter) do bags[it.bag].items[it.slot].locked = nil end
            g.letter = {}
        end,
        SendMailNameEditBox = { SetText = function(_, t) g.to = t end },
        SendMailSubjectEditBox = { SetText = function(_, t) g.subject = t end },
        MailFrameTab2 = { Click = function() end },
        UnitName = function() return opts.me or "Honkychonk" end,
        UnitFactionGroup = function() return "Alliance" end,
        CreateFrame = function() local f = FakeFrame(); g.frames[#g.frames + 1] = f; return f end,
        C_Timer = { After = function(sec, fn) g.timers[#g.timers + 1] = { sec = sec, fn = fn } end },
        time = function() return 1000 end,
        GetMoney = function() return g.money end,
        GetMoneyString = function(c) return c .. "c" end,
        UnitLevel = function() return opts.level or 60 end,
        UnitClass = function() return opts.class or "Hunter", opts.class or "HUNTER" end,
        GetRealmName = function() return opts.realm or "Forever" end,
        -- not confirmed on Forever: only there when a test says so
        UnitGUID = opts.guid and function() return opts.guid end or nil,
        Enum = { BagIndex = {} },
        InCombatLockdown = function() return false end,
        GetInventoryItemID = function(_, slot) return slot == 18 and opts.ranged or nil end,
        NUM_BAG_SLOTS = 4,
        bit = { band = function(a, b) -- Lua 5.1 has no bitwise ops; enough for item families
            local r, p = 0, 1
            while a > 0 and b > 0 do
                if a % 2 == 1 and b % 2 == 1 then r = r + p end
                a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2
            end
            return r
        end },
        print = function(msg) g.printed[#g.printed + 1] = msg end,
        math = math, string = string, table = table, pairs = pairs, ipairs = ipairs, select = select,
        tonumber = tonumber, tostring = tostring, type = type, wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    }
    env._G = env
    -- runs any C_Timer.After waits, as if the time passed
    function g.RunTimers()
        local t = g.timers
        g.timers = {}
        for _, w in ipairs(t) do w.fn() end
    end
    g.env = env
    return g
end

-- Loads a dBag file into a fake game, with the namespace and Logic it needs
function forever.Load(game, file, ns)
    ns = ns or {}
    ns.L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
    ns.TAG = ns.TAG or "dbag: "
    ns.Log = ns.Log or function() end
    if not ns.Logic then
        local logic = assert(loadfile("Logic.lua"))
        logic("dbag", ns)
    end
    local chunk = assert(loadfile(file))
    setfenv(chunk, game.env)
    chunk("dbag", ns)
    return ns
end

return forever
