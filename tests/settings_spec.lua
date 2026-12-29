-- Settings: defaults, and upgrading from older versions of dbag
local helper = require("tests.helper")

describe("settings", function()
    local Logic
    before_each(function() Logic = helper.Logic() end)

    local defaults = { schema = 4, theme = "hunterpack", columns = 14, hidden = nil, assign = {}, minimap = { angle = 200 } }
    local function themeExists(id) return id == "hunterpack" or id == "blizzard" end

    it("fills in everything for a new install", function()
        local db = {}
        Logic.MigrateSettings(db, defaults, 4, themeExists)
        assert.equal("hunterpack", db.theme)
        assert.equal(14, db.columns)
        assert.same({ angle = 200 }, db.minimap)
    end)

    it("gives each setting its own copy, so changing one never changes the defaults", function()
        local db = {}
        Logic.MigrateSettings(db, defaults, 4, themeExists)
        db.minimap.angle = 10
        db.assign[123] = "ah"
        assert.equal(200, defaults.minimap.angle)
        assert.is_nil(defaults.assign[123])
    end)

    it("keeps your existing choices", function()
        local db = { schema = 4, theme = "blizzard", columns = 18, assign = { [5] = "vendor" } }
        Logic.MigrateSettings(db, defaults, 4, themeExists)
        assert.equal("blizzard", db.theme)
        assert.equal(18, db.columns)
        assert.equal("vendor", db.assign[5])
    end)

    it("removes settings for features that were taken out", function()
        local db = { schema = 3, model = 1, noModel = true, ahPost = true, ahUndercut = 5, ahDuration = 2,
            headingFont = "fancy", hidden = { ammo = true }, shortcutHint = true }
        Logic.MigrateSettings(db, defaults, 4, themeExists)
        for _, key in ipairs({ "model", "noModel", "ahPost", "ahUndercut", "ahDuration", "headingFont",
            "hidden", "shortcutHint" }) do
            assert.is_nil(db[key], key .. " should be gone")
        end
    end)

    it("widens 12 columns to 14 only when upgrading from before schema 4", function()
        local old = { schema = 3, columns = 12 }
        Logic.MigrateSettings(old, defaults, 4, themeExists)
        assert.equal(14, old.columns)
        local chosen = { schema = 4, columns = 12 }
        Logic.MigrateSettings(chosen, defaults, 4, themeExists)
        assert.equal(12, chosen.columns)
    end)

    it("falls back to the default theme if the saved one no longer exists", function()
        local db = { schema = 4, theme = "rifle" }
        Logic.MigrateSettings(db, defaults, 4, themeExists)
        assert.equal("hunterpack", db.theme)
    end)

    it("reports the version it upgraded from", function()
        local db = { schema = 2 }
        assert.equal(2, Logic.MigrateSettings(db, defaults, 4, themeExists))
        assert.equal(4, db.schema)
    end)
    describe("reset window to defaults", function()
        local shipped = { columns = 14, slotSize = 37, headerSize = 13, scale = 1, bgAlpha = 0.97, locked = false, point = nil,
            theme = "hunterpack", view = "categories" }

        it("puts every Window setting back", function()
            local db = { columns = 16, slotSize = 33, headerSize = 10, scale = 1.2, bgAlpha = 0.5, locked = true,
                point = { "CENTER", 10, 20 } }
            Logic.ResetWindow(db, shipped)
            assert.equal(14, db.columns); assert.equal(37, db.slotSize); assert.equal(13, db.headerSize)
            assert.equal(1, db.scale); assert.equal(0.97, db.bgAlpha); assert.is_false(db.locked)
            assert.is_nil(db.point)
        end)

        it("leaves everything else alone", function()
            local db = { theme = "horde", view = "onebag", pins = { [123] = true }, autoSell = true, columns = 20 }
            Logic.ResetWindow(db, shipped)
            assert.equal("horde", db.theme); assert.equal("onebag", db.view)
            assert.is_true(db.pins[123]); assert.is_true(db.autoSell)
        end)
    end)
end)

describe("auto-size window (KAN-52)", function()
    local L2 = require("tests.helper").Logic()
    -- a plain theme on a usual screen: 1024x768 window units
    local function Need(counts, over)
        local n = { counts = counts, roomW = 1365, roomH = 768, chromeW = 160, chromeH = 150,
            perSection = 26, spacing = 4, minH = 300 }
        for k, v in pairs(over or {}) do n[k] = v end
        return n
    end

    it("a light bag gets big slots", function()
        local r = L2.RecommendWindow(Need({ 8, 12, 4 }))
        assert.equal(40, r.slotSize)
        assert.equal(10, r.columns)
        assert.equal(1, r.scale)
    end)

    it("always fits inside 80% of the screen's height and 60% of its width", function()
        for _, counts in ipairs({ { 8 }, { 20, 40, 12, 6, 30 }, { 60, 60, 60, 20, 10, 10, 5 } }) do
            local need = Need(counts)
            local r = L2.RecommendWindow(need)
            local w, h = L2.WindowSizeFor(need, r.columns, r.slotSize)
            assert.is_true(w * r.scale <= need.roomW * 0.6 + 0.01, "too wide")
            assert.is_true(h * r.scale <= need.roomH * 0.8 + 0.01, "too tall")
        end
    end)

    it("a fuller bag gets more columns or smaller slots, never bigger ones", function()
        local light = L2.RecommendWindow(Need({ 8, 12, 4 }))
        local full = L2.RecommendWindow(Need({ 30, 50, 20, 12, 16 }))
        assert.is_true(full.slotSize <= light.slotSize)
        assert.is_true(full.columns >= light.columns or full.slotSize < light.slotSize)
    end)

    it("stays within the settings' own limits", function()
        for _, counts in ipairs({ {}, { 1 }, { 200, 200, 200 } }) do
            local r = L2.RecommendWindow(Need(counts))
            assert.is_true(r.columns >= 6 and r.columns <= 24)
            assert.is_true(r.slotSize >= 28 and r.slotSize <= 48)
            assert.is_true(r.scale >= 0.6 and r.scale <= 1.25)
        end
    end)

    it("turns the scale down only when even small slots won't fit", function()
        local r = L2.RecommendWindow(Need({ 200, 200, 200, 100 }, { roomH = 600 }))
        assert.equal(28, r.slotSize)
        assert.is_true(r.scale < 1)
        local need = Need({ 200, 200, 200, 100 }, { roomH = 600 })
        local _, h = L2.WindowSizeFor(need, r.columns, r.slotSize)
        assert.is_true(h * r.scale <= 600 * 0.8 + 0.01 or r.scale == 0.6)
    end)

    it("a narrow screen gets fewer columns than a wide one", function()
        local counts = { 30, 50, 20, 12, 16 }
        local wide = L2.RecommendWindow(Need(counts, { roomW = 1820 }))
        local narrow = L2.RecommendWindow(Need(counts, { roomW = 1024 }))
        local wW = L2.WindowSizeFor(Need(counts), wide.columns, wide.slotSize)
        local nW = L2.WindowSizeFor(Need(counts), narrow.columns, narrow.slotSize)
        assert.is_true(nW <= wW)
    end)

    -- a painted theme whose top is 45 taller below 760 wide
    local function Merge(a, b) for k, v in pairs(b or {}) do a[k] = v end return a end
    local function Painted(counts, over)
        return Need(counts, Merge({ chromeH = 60, headerH = 0, artMinW = 630,
            topFor = function(w) if w >= 760 then return 70 end return 115 end }, over))
    end

    it("opens the search bar over the character picker only when there's no room", function()
        local function Bar(...) return { L2.SearchBar(...) } end
        assert.same({ 172, false, false }, Bar(nil, 90))
        assert.same({ 172, false, false }, Bar(158, 90))
        assert.same({ 172, true, false }, Bar(157, 90))
        assert.same({ 148, true, false }, Bar(16, 110)) -- a long name's picker is room enough
        assert.same({ 141, true, true }, Bar(5, 75))    -- a short one's isn't: the envelope's place too
        for room = -10, 200 do for picker = 60, 200, 10 do
            local w, over, letter = L2.SearchBar(room, picker)
            assert.is_true(w <= 172 and w >= 120)
            assert.is_true(w - 22 - (letter and 39 or 0) <= math.max(room, 0) + (over and picker or 0), "runs into Bags/Bank")
        end end
    end)

    it("never lets the buttons touch the tabs on Blizzard's theme", function()
        local k = { PADDING = 22, buttonsW = 161, BORDER = 10, TITLE_H = 34, HEADER_H = 104 }
        for rowW = 400, 800, 10 do for w = 240, 1400, 5 do
            k.rowW = rowW
            local x, y, header, room = L2.PlainTop(w, k)
            local buttons = w - 22 - (22 + 36 + 3 * 22 + 4 * 3) -- search, envelope, sort, lock, cog
            if room then assert.is_true(room >= 8); assert.equal(buttons - x - rowW, room)
            else assert.is_true(buttons - 22 - rowW < 8) end
            assert.is_true(x >= 58 or y >= 52, "under the bag picture") -- it reaches 56 across and 50 down
            assert.equal(y == 32 and 12 or 18, header - y - 30) -- the tabs are 30 tall
            assert.equal(buttons - 64 - rowW >= 8, y == 32)
        end end
        k.rowW = 490 -- Dave's; the window as dBag ships it is 760 wide
        assert.same({ 64, 32, 74, 48 }, { L2.PlainTop(760, k) })
    end)

    it("lets the window shrink with the columns (no gap down the right)", function()
        local need = Painted({ 3, 1, 6, 5, 12, 9, 1, 5 })
        local w14 = L2.WindowSizeFor(need, 14, 31)
        local w15 = L2.WindowSizeFor(need, 15, 31)
        assert.equal(35, w15 - w14)
    end)

    it("gives the same answer when asked again, whatever the window looks like now", function()
        -- the measurements no longer depend on the current size, so the
        -- answer after applying it is the answer again
        local counts = { 3, 1, 6, 5, 12, 9, 1, 5 }
        local first = L2.RecommendWindow(Painted(counts))
        local again = L2.RecommendWindow(Painted(counts))
        assert.same(first, again)
    end)

    it("works out the top for each width it tries", function()
        -- 8 one-row sections: only fits once wide enough for the shorter top
        local need = Painted({ 3, 1, 6, 5, 12, 9, 1, 5 }, { roomH = 700 })
        local r = L2.RecommendWindow(need)
        local w, h = L2.WindowSizeFor(need, r.columns, r.slotSize)
        assert.is_true(h * r.scale <= 700 * 0.8 + 0.01)
        assert.is_true(w * r.scale <= need.roomW * 0.6 + 0.01)
    end)

    it("when nothing fits, takes the narrowest window that's as short as it gets, not the widest", function()
        -- every section is one row from 12 columns on: wider gains nothing
        local need = Need({ 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5 }, { roomH = 400, plus = 1 })
        local r = L2.RecommendWindow(need)
        assert.equal(28, r.slotSize)
        assert.equal(10, r.columns)
        assert.is_true(r.scale < 1)
    end)

    it("leaves no gap down the right when the window is held wider than the grid", function()
        -- Dave's screen: 13 columns at 31px left a gap; 14 filled it
        for _, counts in ipairs({ { 3, 1, 6, 5, 12, 9, 1, 5 }, { 8 }, { 40, 40, 40 } }) do
            local need = Painted(counts)
            local r = L2.RecommendWindow(need)
            local w = L2.WindowSizeFor(need, r.columns, r.slotSize)
            local grid = need.chromeW + r.columns * (r.slotSize + 4) - 4
            assert.is_true(w - grid < r.slotSize + 4 or r.columns == 24,
                ("%d cols at %dpx leaves %d spare in a %d window"):format(r.columns, r.slotSize, w - grid, w))
        end
    end)

    it("sizes for the tallest of Categories, One Bag and By Bag, whichever is showing (KAN-52)", function()
        local views = { { counts = { 3, 1, 6, 5, 12, 9, 1, 5 }, plus = 1 },           -- Categories
            { counts = { 16, 16, 16, 16, 16 }, plus = 0 },                              -- By Bag
            { counts = { 66 }, plus = 0, perSection = 3 } }                             -- One Bag
        local need = Painted({}, { views = views })
        local r = L2.RecommendWindow(need)
        for i, v in ipairs(views) do
            local one = Painted(v.counts, { plus = v.plus, perSection = v.perSection or 26 })
            local w, h = L2.WindowSizeFor(one, r.columns, r.slotSize)
            assert.is_true(h * r.scale <= one.roomH * 0.8 + 0.01, "view " .. i .. " too tall")
            assert.is_true(w * r.scale <= one.roomW * 0.6 + 0.01, "view " .. i .. " too wide")
        end
        -- and it's the same answer whichever view's counts come first
        local flipped = Painted({}, { views = { views[3], views[1], views[2] } })
        assert.same(r, L2.RecommendWindow(flipped))
    end)
end)
