-- Painted themes: dbag's own parts must never touch the artwork.
-- Every theme in Art.lua is checked at many window sizes, so a new theme
-- (or a moved ornament) that would overlap fails here before it ships.
local helper = require("tests.helper")

local function Load()
    local ns, env = {}, setmetatable({}, { __index = _G }) -- dCore makes one global, so keep it to this test
    setfenv(assert(loadfile("tests/dCore.lua")), env)("dCore", {})
    setfenv(assert(loadfile("Theme.lua")), env)("dbag", ns)
    assert(loadfile("Logic.lua"))("dbag", ns)
    assert(loadfile("Art.lua"))("dbag", ns)
    return ns.Logic, ns.ART_SETS, ns.ArtFile
end

-- the window's real layout sizes (Core.lua) and the room dbag's parts need
local K = { BORDER = 10, TITLE_H = 34, PADDING = 22, HEADER_H = 104, SIDE_BOTTOM = 44,
    buttonsW = 161, footerLeftW = 200, footerRightW = 130, textH = 12, gap = 3, rowW = 540 }

-- What's in one of a theme's pictures, given the path the game loads: from here,
-- or from dCore. nil if it's missing; "" for one of dCore's that can't be read here
local function Picture(path)
    local own = path:match("^Interface\\AddOns\\dbag\\(.+)$")
    if not own then
        local size, data = helper.DCoreFile(path)
        return size and (data or "")
    end
    local f = io.open((own:gsub("\\", "/")) .. ".tga", "rb"); if not f then return nil end
    local data = f:read("*a"); f:close()
    return data
end

-- Reads an uncompressed 32-bit TGA strip; says whether every line across
-- its repeating direction has something drawn in it.
local function ReadStrip(data, across)
    local b = function(i) return data:byte(i + 1) end
    if b(2) ~= 2 or b(16) ~= 32 then return nil end
    local w, h = b(12) + b(13) * 256, b(14) + b(15) * 256
    local start = 18 + b(0)
    local seen = {}
    for y = 0, h - 1 do
        for x = 0, w - 1 do
            if data:byte(start + (y * w + x) * 4 + 4) > 0 then seen[across and x or y] = true end
        end
    end
    for i = 0, (across and w or h) - 1 do if not seen[i] then return w, h, false end end
    return w, h, true
end

describe("painted themes", function()
    local Logic, SETS, ArtFile = Load()

    it("leave the settings window's tabs, close button and pages clear, without a gap above", function()
        local n = 0
        for id, set in pairs(SETS) do
            if not set.mini then
                n = n + 1
                local S, w = 0.55, 660
                local row, top = Logic.ArtTabsRow(set, S, w, 22, 340)
                assert.is_true(row >= 22 and row <= 58, id .. " tabs at " .. row)
                assert.is_true(top >= row + 22 and top <= row + 30, id .. " pages at " .. top)
                for h = 500, 640, 70 do
                    for _, box in ipairs({ { 22, row - 12, 362, row + 12 }, { w - 50, row - 12, w - 26, row + 12 }, { 22, top, w - 22, top + 20 } }) do
                        for i = 1, 4 do box[i] = box[i] / S end
                        local clear, what = Logic.ClearOfArt(box, Logic.ArtParts(set, w / S, (top + h) / S), 0)
                        assert.is_true(clear, id .. " touches " .. tostring(what))
                    end
                end
            end
        end
        assert.is_true(n >= 20)
    end)

    it("reads a corner given as several boxes", function()
        local set = { scale = 1, outset = 10, inner = { 20, 20, 20, 20 }, ornaments = {},
            corners = { tl = { 30, 40 }, tr = { 30, 40 }, bl = { { 100, 15 }, { 25, 60 } }, br = { 30, 40 } } }
        local bl = {}
        for _, p in ipairs(Logic.ArtParts(set, 400, 300)) do
            if p.name == "bottom-left corner" then bl[#bl + 1] = p end
        end
        assert.equal(2, #bl)
        assert.same({ -10, 295, 90, 310 }, { bl[1][1], bl[1][2], bl[1][3], bl[1][4] }) -- wide, short
        assert.same({ -10, 250, 15, 310 }, { bl[2][1], bl[2][2], bl[2][3], bl[2][4] }) -- narrow, tall
    end)

    for id, set in pairs(SETS) do if set.accents then describe(id .. " top-bar accents", function()
        local keep = set.accent
        after_each(function() set.accent = keep end)

        it("are none when switched off or not chosen", function()
            set.accent = nil; assert.same({}, Logic.ArtAccents(set, 1200))
            set.accent = "off"; assert.same({}, Logic.ArtAccents(set, 1200))
        end)

        local keys = {}
        for k in pairs(set.accents) do keys[#keys + 1] = k end
        table.sort(keys)
        for _, key in ipairs(keys) do
            it("pair " .. key .. " hides on a narrow window", function()
                set.accent = key
                assert.same({}, Logic.ArtAccents(set, 700))
            end)

            it("pair " .. key .. " gives way to the tabs row and buttons", function()
                set.accent = key
                for w = set.minWidth, 1600, 10 do
                    local top = Logic.ArtTopRow(set, w, K)
                    local shown = Logic.ArtAccents(set, w)
                    if top and #shown > 0 then
                        local parts = Logic.ArtParts(set, w, 2000)
                        for _, r in ipairs({ { top.rowX, top.rowY - 11, top.rowX + K.rowW, top.rowY + 11 },
                            { w - top.closeOffset - K.buttonsW, top.buttonsY - 11, w - top.closeOffset, top.buttonsY + 11 } }) do
                            local ok, hit = Logic.ClearOfArt(r, parts, 0)
                            assert.is_true(ok, ("the tabs row or buttons hit the %s at width %d"):format(tostring(hit), w))
                        end
                    end
                end
            end)

            it("pair " .. key .. " never reaches the title plate", function()
                set.accent = key
                local plateHalf
                for _, o in ipairs(set.ornaments) do if o[1] == "Plate" then plateHalf = o[6] / 2 end end
                for w = set.minWidth, 1400, 10 do
                    for _, a in ipairs(Logic.ArtAccents(set, w)) do
                        local inner = math.abs(a[8]) + a[6] / 2 -- from the frame's edge
                        assert.is_true(inner <= w / 2 + set.outset - plateHalf, ("touches the plate at width %d"):format(w))
                    end
                end
            end)

            it("pair " .. key .. " leaves room for the buttons, footer and items", function()
                set.accent = key
                for w = set.minWidth, set.minWidth + 600, 20 do
                    for h = 480, 1100, 155 do
                        local lay, why = Logic.ArtLayout(set, w, h, K)
                        assert.is_not_nil(lay, ("%dx%d: %s"):format(w, h, tostring(why)))
                        local parts = Logic.ArtParts(set, w, h + lay.extraBottom)
                        local r = { w - lay.closeOffset - K.buttonsW, lay.buttonsY - 11, w - lay.closeOffset, lay.buttonsY + 11 }
                        assert.is_true(Logic.ClearOfArt(r, parts, 0), ("buttons hit an accent at %dx%d"):format(w, h))
                    end
                end
            end)
        end
    end) end end

    it("lays the top out in one line, measured from the frame's borders (Dave, 18 Dec)", function()
        -- the minimalist frames share their own distances (set.top), so each
        -- design is the same across all its themes
        for id, set in pairs(SETS) do
            local F = set.top or Logic.ART_TOP
            assert.equal(set.mini ~= nil, set.top ~= nil, id .. ": only the minimalist frames have their own distances")
            local left = set.inner[1] * set.scale - set.outset
            local right = set.inner[2] * set.scale - set.outset
            local topB = set.inner[3] * set.scale - set.outset
            for w = set.minWidth or Logic.ArtMinWidth(set, 800, K), 1600, 30 do
                local top = Logic.ArtTopRow(set, w, K)
                assert.is_table(top, id .. " has no room for the top at width " .. w)
                -- one line for the tabs and buttons, the same place at every width
                assert.is_true(math.abs(topB + Logic.ArtTopGap(set, K) - top.buttonsY) < 0.01, id)
                assert.equal(top.buttonsY, top.rowY, id)
                -- the same distance in from the side borders
                assert.equal(left + F.borderGap, top.rowX, id)
                assert.equal(right + F.borderGap, top.closeOffset, id)
                -- the items start straight under the line, or lower where the frame's corners
                -- hang into them, but never lower than when every theme had the same gap
                local below, was = top.headerH - top.buttonsY, (id == "horde" or id == "zandalari") and 95 or 77
                assert.is_true(below >= 22.99 and (set.mini ~= nil or top.headerH - topB <= was + 0.01), id .. " at width " .. w)
            end
        end
    end)

    it("sits the tabs and buttons as close under the top border as the art allows (Dave, 28 Dec)", function()
        local F = Logic.ART_TOP
        assert.equal(34, Logic.ArtTopGap(SETS.hunter, K)) -- it was 54
        for id, set in pairs(SETS) do
            local gap = Logic.ArtTopGap(set, K)
            if set.mini then assert.equal(set.top.topGap, gap, id)
            else assert.is_true(gap >= F.leastGap and gap <= 50, id .. " leaves " .. gap) end
        end
    end)

    it("leaves the same room under the items for the footer on every theme, unless the art needs more", function()
        for id, set in pairs(SETS) do
            local F = set.top or Logic.ART_TOP
            local lay = Logic.ArtLayout(set, 1000, 800, K)
            local barTop = set.inner[4] * set.scale - set.outset
            local room = K.SIDE_BOTTOM + lay.extraBottom - barTop
            assert.is_true(room >= F.bottomBand - 1, id .. " leaves only " .. room)
        end
    end)

    it("come in both designs, full and minimalist", function()
        for id, set in pairs(SETS) do
            if set.mini then assert.is_table(SETS[(id:gsub("_mini$", ""))], id .. " has no full frame")
            else assert.is_table(SETS[id .. "_mini"], id .. " has no minimalist frame") end
        end
    end)

    it("have at least one theme to check", function()
        assert.is_not_nil(next(SETS))
    end)

    for id, set in pairs(SETS) do
        describe(id, function()
            it("has the measurements the layout needs", function()
                assert.is_table(set.inner, "inner (run tools/measure_frame.py)")
                assert.equal(4, #set.inner)
                for _, c in ipairs({ "tl", "tr", "bl", "br" }) do
                    assert.is_table(set.corners and set.corners[c], "corners." .. c .. " (run tools/measure_frame.py)")
                end
            end)

            it("tucks the dark panel under every bar", function()
                local fill = Logic.ArtFill(set, 10)
                for i = 1, 4 do
                    local barInner = set.inner[i] * set.scale - set.outset
                    assert.is_true(fill[i] <= barInner - 2, "side " .. i .. " leaves a gap")
                end
            end)

            it("has every picture it uses", function()
                local names = { set.picture or "Frame" }
                for _, o in ipairs(set.ornaments) do names[#names + 1] = o[1] end
                for _, pair in pairs(set.accents or {}) do for _, o in ipairs(pair) do names[#names + 1] = o[1] end end
                for _, t in pairs(set.tiles or {}) do if type(t) == "table" then names[#names + 1] = t[1] end end
                if set.mini then names[#names + 1] = "MiniHeader"; names[#names + 1] = "MiniEtch" end
                for _, name in ipairs(names) do assert.is_truthy(Picture(ArtFile(set, name)), name .. " is missing") end
            end)

            if set.tiles then
                it("has repeating edges as thick as the frame's slices", function()
                    local _, _, _, _, SL, SR, ST, SB = unpack(set.frame)
                    local want = { top = ST, bottom = SB, left = SL, right = SR }
                    for edge, thick in pairs(want) do
                        local t = set.tiles[edge]
                        assert.is_table(t, "tiles." .. edge)
                        assert.equal(thick, t[3], edge .. " strip thickness")
                        assert.is_true(t[3] <= t[4] and t[2] > 0, edge .. " strip sizes")
                        local data = assert(Picture(ArtFile(set, t[1])), t[1] .. " is missing")
                        local w, filled, _ = 0, true, nil
                        if data ~= "" then w, _, filled = ReadStrip(data, edge == "top" or edge == "bottom") end
                        assert.is_truthy(w, t[1] .. " is not a plain TGA")
                        -- the game repeats the whole file, so the strip must fill it along
                        -- its length or a gap shows between repeats
                        assert.is_true(filled, t[1] .. ".tga leaves a see-through gap where it repeats")
                    end
                end)
            end

            local minW = Logic.ArtMinWidth(set, 800, K)
            it("states its narrowest window correctly (minWidth = " .. minW .. ")", function()
                if set.mini then
                    -- worked out as dBag runs, so there's no number to go stale;
                    -- a slim frame must never need a wider window than the full one
                    assert.is_nil(set.minWidth)
                    assert.is_true(minW <= SETS[(id:gsub("_mini$", ""))].minWidth, "wider than the full frame")
                else
                    assert.equal(minW, set.minWidth)
                end
            end)
            it("fits a normal-sized bag window (narrowest " .. minW .. ")", function()
                assert.is_true(minW <= 1000, "needs a window at least " .. minW .. " wide")
            end)
            for w = minW, minW + 600, 60 do
                for h = 480, 1100, 155 do
                    it(("keeps buttons, footer and items clear of the art at %dx%d"):format(w, h), function()
                        local lay, why = Logic.ArtLayout(set, w, h, K)
                        assert.is_not_nil(lay, why)
                        local H = h + lay.extraBottom
                        local parts = Logic.ArtParts(set, w, H)
                        local function clear(rect, what)
                            local ok, hit = Logic.ClearOfArt(rect, parts, 0)
                            assert.is_true(ok, what .. " touches the " .. tostring(hit))
                        end
                        local by = lay.buttonsY
                        assert.is_true(by - 11 >= K.BORDER, "buttons too high")
                        clear({ w - lay.closeOffset - K.buttonsW, by - 11, w - lay.closeOffset, by + 11 }, "title-bar buttons")
                        clear({ lay.rowX, by - 11, lay.rowX + K.rowW, by + 11 }, "tabs row")
                        assert.is_true(lay.rowX + K.rowW + 8 <= w - lay.closeOffset - K.buttonsW, "tabs run into the buttons")
                        assert.is_true(lay.headerH >= by + 11 + 12, "items run into the buttons")
                        local fb, ft = H - lay.footerY, H - lay.footerY - K.textH
                        clear({ lay.footerLeft, ft, lay.footerLeft + K.footerLeftW, fb }, "slots used")
                        clear({ w - lay.footerRight - K.footerRightW, ft, w - lay.footerRight, fb }, "gold")
                        clear({ K.PADDING, lay.headerH, w - K.PADDING, H - K.SIDE_BOTTOM - lay.extraBottom }, "items and sidebar")

                        -- the footer is centred between the bottom bar and the sidebar
                        local barTop = set.inner[4] * set.scale - set.outset
                        local sideBottom = K.SIDE_BOTTOM + lay.extraBottom
                        local centre = lay.footerY + K.textH / 2
                        assert.is_true(math.abs(centre - (barTop + sideBottom) / 2) <= 1, "footer isn't centred")
                        assert.is_true(lay.footerY >= barTop and lay.footerY + K.textH <= sideBottom, "footer outside its gap")
                    end)
                end
            end
        end)
    end

    it("works out every theme's top at any tabs-row width without calling itself forever", function()
        -- the tabs row follows the character's name; the Horde theme used to
        -- overflow the stack at 580 (found 17 Dec)
        for id, set in pairs(SETS) do
            for rowW = 460, 660, 20 do
                for _, s in pairs(SETS) do s._topK = nil end
                local k = {}
                for key, v in pairs(K) do k[key] = v end
                k.rowW = rowW
                for w = 400, 1600, 30 do
                    local ok, err = pcall(Logic.ArtTopRow, set, w, k)
                    assert(ok, ("%s, tabs row %d, %d wide: %s"):format(id, rowW, w, tostring(err)))
                end
            end
        end
        for _, s in pairs(SETS) do s._topK = nil end
    end)

    -- The Send to alts window (MailPost.lua's sizes). Full designs are drawn at
    -- 0.55 there and minimalist ones at full size (ns.DressWindow, Window.lua).
    for id, set in pairs(SETS) do it(id .. " stays clear of the Send to alts window", function()
        local W, h, SIDE, TOP, FOOT = 360, 400, 24, 64, 36
        local k = set.mini and 1 or 0.55
        for _, p in ipairs(Logic.ArtParts(set, W / k, h / k, true)) do
            local x = math.min(W - SIDE, p[3] * k) - math.max(SIDE, p[1] * k)
            local y = math.min(h - FOOT, p[4] * k) - math.max(TOP, p[2] * k)
            assert.is_false(x > 0.5 and y > 0.5, p.name .. " touches it")
        end
    end) end
end)
