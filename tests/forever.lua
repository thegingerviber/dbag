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
}

-- Builds a fake game. opts:
--   bags     = { [bag] = { size = 16, family = 0, items = { [slot] = { id, count } } } }
--   merchant = { { id = 3033, price = 100, per = 200 }, ... } (price for `per` items)
--   money, level, ranged (item id), items = { [id] = { classID, subclassID, stack, family, name } }
function forever.Game(opts)
    local g = { bought = {}, printed = {}, money = opts.money or 1000000 }
    local items = opts.items or {}
    local bags = opts.bags or {}

    local function Info(id) return items[id] or {} end
    local C_Container = {
        GetContainerNumSlots = function(bag) return bags[bag] and bags[bag].size or 0 end,
        GetContainerItemInfo = function(bag, slot)
            local it = bags[bag] and bags[bag].items[slot]
            return it and { itemID = it[1], stackCount = it[2] } or nil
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
        MerchantFrame = { IsShown = function() return true end },
        GetMoney = function() return g.money end,
        GetMoneyString = function(c) return c .. "c" end,
        UnitLevel = function() return opts.level or 60 end,
        UnitClass = function() return "Hunter", "HUNTER" end,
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
