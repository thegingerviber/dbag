-- A stand-in for the WoW Forever game, for testing dBag's game-facing code
-- outside the game. It holds ONLY game functions confirmed to exist on
-- Forever. Anything else is missing here, exactly as in the game, so code
-- that calls a function Forever doesn't have fails its test instead of
-- failing in front of a player.
--
-- CONFIRMED lists where each function was seen working on Forever. Add to it
-- only after it's been checked in game (by Dave, or a /dump he ran).
local forever = { pictures = {} } -- pictures: every picture file drawn since a test emptied it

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
    -- sorting, working since 1.0
    "C_Item.GetItemMaxStackSizeByID", "C_Timer.NewTicker", "GetTime",
}
-- Used by dBag but NOT yet confirmed on Forever. The stand-in leaves these
-- out, so dBag's code must work without them:
--   SendMail, GetSendMailPrice, SetSendMailMoney, SetSendMailCOD, HasSendMailItem, GetMerchantItemID, C_Item.GetItemFamily,
--   C_Item.DoesItemExistByID, MenuUtil, UnitGUID, C_Container.SplitContainerItem,
--   GetRepairAllCost, RepairAllItems (another addon on Dave's PC repairs with them, 1 January 2027)

-- A frame that accepts any method call and remembers its scripts, enough
-- for files that make an event frame when they load
local FakeFrame
local SIZES = { GetStringWidth = 40, GetWidth = 40, GetHeight = 18, GetStringHeight = 12, GetFrameLevel = 1,
    GetScale = 1, GetEffectiveScale = 1, GetLeft = 100, GetRight = 700, GetTop = 700, GetBottom = 100, GetValue = 0, GetUnboundedStringWidth = 40 }
FakeFrame = function()
    local scripts, frame, shown, text = {}, {}, true, nil
    return setmetatable(frame, { __index = function(_, k)
        if not k:match("^%u") then return nil end -- fields (b.name, sec.alts) are plain values; methods start with a capital
        if k == "SetScript" then return function(_, name, fn) scripts[name] = fn end end
        if k == "HookScript" then return function(_, name, fn) -- runs after what's there already
            local was = scripts[name]
            scripts[name] = was and function(...) was(...); fn(...) end or fn
        end end
        if k == "GetScript" then return function(_, name) return scripts[name] end end
        if k == "Fire" then return function(_, event, ...) if scripts.OnEvent then scripts.OnEvent(frame, event, ...) end end end
        if k == "Click" then return function(self) if scripts.OnClick then scripts.OnClick(self, "LeftButton") end end end
        -- like the game, these run OnShow and OnHide at once, but only when it changes. A new
        -- frame counts as shown, so hiding it after setting OnHide runs that too
        if k == "Show" or k == "Hide" or k == "SetShown" then return function(_, v)
            local to = k == "Show" or (k == "SetShown" and v and true or false)
            if to == shown then return end
            shown = to
            local fn = scripts[to and "OnShow" or "OnHide"]
            if fn then fn(frame) end
        end end
        if k == "IsShown" then return function() return shown end end
        if k == "SetTexture" then return function(_, file) if type(file) == "string" then forever.pictures[file] = true end end end
        if k == "SetText" then return function(_, t) text = t end end
        if k == "GetText" then return function() return text end end
        if k == "GetSize" then return function() return SIZES.GetWidth, SIZES.GetHeight end end
        if SIZES[k] then return function() return SIZES[k] end end
        if k == "GetFontString" or k == "GetThumbTexture" or k:match("^Create") then
            return function() local c = FakeFrame(); rawset(c, "GetParent", function() return frame end); return c end
        end
        if k == "GetRegions" then return function() end end
        return function() end
    end })
end
forever.FakeFrame = FakeFrame

-- Builds a fake game. opts:
--   bags     = { [bag] = { size = 16, family = 0, items = { [slot] = { id, count } } } }
--   merchant = { { id = 3033, price = 100, per = 200 }, ... } (price for `per` items)
--   money, level, ranged (item id), items = { [id] = { classID, subclassID, stack, family, name } }
function forever.Game(opts)
    local g = { bought = {}, printed = {}, money = opts.money or 1000000, repairs = {}, repairCost = opts.repair and opts.repair.cost or 0 }
    local items = opts.items or {}
    local bags = opts.bags or {}

    local function Info(id) return items[id] or {} end
    g.used, g.cursor, g.letter, g.timers, g.frames, g.tickers, g.now = {}, nil, {}, {}, {}, {}, 0
    local C_Container = {
        UseContainerItem = function(bag, slot)
            local it = bags[bag] and bags[bag].items[slot]
            g.used[#g.used + 1] = { bag = bag, slot = slot, id = it and it[1] }
            if bags[bag] then bags[bag].items[slot] = nil end -- sold
        end,
        -- Like the game: the first call picks an item up (it stays in its slot,
        -- held); the next puts it down: into an empty slot, onto the same item
        -- (stacks merge up to the stack size), or swapping with another item.
        PickupContainerItem = function(bag, slot)
            local b = bags[bag]
            if not b then return end
            local it = b.items[slot]
            if not g.cursor then
                if it and not it.locked then g.cursor = { bag = bag, slot = slot, id = it[1], bound = it.bound } end
                return
            end
            local from = g.cursor
            g.cursor = nil
            if from.bag == bag and from.slot == slot then return end
            if from.part then -- some of a stack, from SplitContainerItem
                local src = bags[from.bag].items[from.slot]
                if it and it[1] ~= src[1] then return end
                if it then it[2] = it[2] + from.part else b.items[slot] = { src[1], from.part } end
                src[2] = src[2] - from.part
                return
            end
            local src = bags[from.bag].items[from.slot]
            if not it then
                b.items[slot], bags[from.bag].items[from.slot] = src, nil
            elseif it[1] == src[1] then
                local max = (items[it[1]] or {}).stack or 1
                local moved = math.min(src[2], max - it[2])
                it[2], src[2] = it[2] + moved, src[2] - moved
                if src[2] <= 0 then bags[from.bag].items[from.slot] = nil end
            else
                b.items[slot], bags[from.bag].items[from.slot] = src, it
            end
            g.moves = (g.moves or 0) + 1
        end,
        -- not confirmed on Forever by dBag yet: only there when a test says so
        SplitContainerItem = opts.split and function(bag, slot, n)
            local it = bags[bag].items[slot]
            if it and not it.locked and not g.cursor and n < it[2] then
                g.cursor = { bag = bag, slot = slot, id = it[1], bound = it.bound, part = n }
            end
        end or nil,
        GetContainerNumSlots = function(bag) return bags[bag] and bags[bag].size or 0 end,
        GetContainerItemInfo = function(bag, slot)
            local it = bags[bag] and bags[bag].items[slot]
            if not it then return nil end
            local name = (items[it[1]] or {}).name or ("item " .. it[1])
            return { itemID = it[1], stackCount = it[2], isLocked = it.locked or false, isBound = it.bound or false,
                hyperlink = "|cffffffff|Hitem:" .. it[1] .. "::::|h[" .. name .. "]|h|r", quality = 1 }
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
        GetItemMaxStackSizeByID = function(id) return Info(id).stack or 1 end,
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
        -- repairs: not confirmed on Forever by dBag yet, so only there when a
        -- test says so. opts.repair = { cost = copper, can = false for a vendor who can't }
        GetRepairAllCost = opts.repair and function() return g.repairCost, opts.repair.can ~= false end or nil,
        RepairAllItems = opts.repair and function(guild)
            g.repairs[#g.repairs + 1] = { cost = g.repairCost, guild = guild }
            if g.money >= g.repairCost then g.money, g.repairCost = g.money - g.repairCost, 0 end
        end or nil,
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
        -- not confirmed on Forever by dBag yet (other addons use it): only there
        -- when a test says so. Like the game, it takes the letter away and
        -- answers with an event, which the test fires.
        SendMail = opts.sendMail and function(to, subject)
            g.posted = g.posted or {}
            local count = 0
            for _, it in pairs(g.letter) do count = count + bags[it.bag].items[it.slot][2] end
            g.posted[#g.posted + 1] = { to = to, subject = subject, items = g.letter, count = count, money = g.letterMoney }
        end or nil,
        -- gold on a letter: it exists on Forever (Dave's /dump, 1 Jan 2027) but dBag
        -- hasn't seen it work yet, so only there when a test says so. The gold and
        -- the postage leave when the letter goes (game.LetterGoes).
        SetSendMailMoney = opts.sendMoney and function(c) g.letterMoney = c end or nil,
        GetSendMailPrice = opts.sendMoney and function() return opts.postage or 30 end or nil,
        -- the gold boxes on Blizzard's letter, which its own Send button reads
        -- (game.PressSend). Not confirmed on Forever: only when a test says so
        MoneyInputFrame_SetCopper = opts.moneyBoxes and function(_, c) g.boxMoney = c end or nil,
        SendMailMoney = opts.moneyBoxes and {} or nil,
        MailFrameTab2 = { Click = function() end },
        UnitName = function() return opts.me or "Honkychonk", opts.surname end, -- Forever: the second value is the surname
        UnitFactionGroup = function() return "Alliance" end,
        CreateFrame = function() local f = FakeFrame(); g.frames[#g.frames + 1] = f; return f end,
        C_Timer = {
            After = function(sec, fn) g.timers[#g.timers + 1] = { sec = sec, fn = fn } end,
            NewTicker = function(_, fn)
                local t = { fn = fn }
                function t.Cancel() t.cancelled = true end
                g.tickers[#g.tickers + 1] = t
                return t
            end,
        },
        GetTime = function() return g.now end,
        time = function() return 1000 end,
        GetMoney = function() return g.money end,
        GetMoneyString = function(c) return c .. "c" end,
        UnitLevel = function() return opts.level or 60 end,
        UnitClass = function() return opts.class or "Hunter", opts.class or "HUNTER" end,
        GetRealmName = function() return opts.realm or "Forever" end,
        -- not confirmed on Forever: only there when a test says so
        UnitGUID = opts.guid and function() return opts.guid end or nil,
        Enum = { BagIndex = {} },
        InCombatLockdown = function() return g.combat or false end,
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
        tonumber = tonumber, tostring = tostring, type = type, pcall = pcall, error = error, next = next,
        setmetatable = setmetatable, getmetatable = getmetatable, unpack = unpack, rawget = rawget, wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    }
    env._G = env
    -- runs every live ticker once per step, as if frames passed; stops when
    -- none are left running or after maxSteps
    function g.RunTickers(maxSteps)
        for _ = 1, maxSteps or 10000 do
            local live = false
            for _, t in ipairs(g.tickers) do
                if not t.cancelled then live = true; g.now = g.now + 0.05; t.fn() end
            end
            if not live then return end
        end
    end
    -- runs any C_Timer.After waits, as if the time passed
    function g.RunTimers()
        local t = g.timers
        g.timers = {}
        for _, w in ipairs(t) do w.fn() end
    end
    -- the game's answer to a letter: the items leave your bags
    function g.Count(id) -- how many are in your bags
        local n = 0
        for _, b in pairs(bags) do for _, it in pairs(b.items) do if it[1] == id then n = n + it[2] end end end
        return n
    end
    function g.LetterGoes()
        for _, it in pairs(g.letter) do bags[it.bag].items[it.slot] = nil end
        g.letter = {}
        if (g.letterMoney or 0) > 0 then g.money = g.money - g.letterMoney - (opts.postage or 30) end
        g.letterMoney = nil
        for _, f in ipairs(g.frames) do f:Fire("MAIL_SEND_SUCCESS") end
    end
    -- you press Blizzard's Send: what's in the gold boxes goes with the letter
    function g.PressSend()
        g.letterMoney = g.boxMoney
        g.LetterGoes()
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
    if not game.env.dCore then setfenv(assert(loadfile("tests/dCore.lua")), game.env)("dCore", {}) end -- the game loads it first
    local chunk = assert(loadfile(file))
    setfenv(chunk, game.env)
    chunk("dbag", ns)
    return ns
end

return forever
