-- dbag painted themes: a painted frame with ornaments, one set per theme
-- (one for each class and race).
--
-- Each frame is a 9-slice: the four decorated corners keep their size and
-- the plain edges between them stretch, so it fits the window at any size.
-- The ornaments are separate pictures pinned to the frame, some reaching
-- past its edge. A theme's frame is built the first time it's chosen, and
-- simply shown or hidden after that.
--
-- Adding a theme: put its pictures in Media/<Folder>/ as power-of-two TGA
-- files (the ones ns.ArtFile lists as shared go in the dcore repo), add an entry
-- to ART_SETS below, and a palette in dCore.lua with art = "<the entry's key>".

local ADDON, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua

-- For each set:
--   folder:   its folder under Media
--   frame:    texture size (w, h), the picture's size inside it (w, h),
--             the slice lines from each edge (left, right, top, bottom)
--   scale:    texture pixels -> window units
--   outset:   how far the frame sits outside the window
--   inner:    how far in the frame's bars reach from each edge of the picture
--             (left, right, top, bottom), texture pixels
--   corners:  how far each corner piece reaches in (across, down/up) from
--             its corner of the picture. Measure both with
--             tools/measure_frame.py: dbag keeps its buttons, footer and items
--             clear of everything they mark out (Logic.ArtLayout), and the
--             tests check every theme at many window sizes.
--   minWidth: the narrowest window the theme fits (the tests say if it's wrong)
--   titleY:   where the window title sits on the plate, up from its middle
--   tiles:    optional repeating edge strips, for bars with a pattern:
--             { top/bottom/left/right = { file, repeat length, thickness used, file thickness } }
--             in texture pixels, at the frame picture's scale
--   grip:     the ornaments you can drag the window by (top piece, title plate)
--   ornaments: file, picture size in the file (w, h), file size (w, h),
--             width shown, where its centre goes (point on the frame, x, y),
--             and its layer (higher is drawn on top)
local ART_SETS = {
    hunter = {
        folder = "Hunter",
        frame = { 512, 512, 512, 512, 197, 197, 204, 192 },
        scale = 1.0, outset = 66,
        inner = { 74, 74, 72, 61 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 125, 100 }, { 93, 132 } }, tr = { { 125, 100 }, { 93, 132 } },
            bl = { { 109, 79 }, { 94, 117 } }, br = { { 109, 79 }, { 94, 117 } },
        },
        minWidth = 840,
        grip = { "Plate", "Crest" },
        title = { 1, 0.86, 0.55 },
        titleY = -1,
        tiles = { -- plain branches repeat; the antlers and wraps stay in the corners
            top = { "EdgeTop", 71.3, 204, 256 }, bottom = { "EdgeBottom", 71.3, 192, 256 },
            left = { "EdgeLeft", 73.9, 197, 256 }, right = { "EdgeRight", 73.9, 197, 256 },
        },
        ornaments = {
            { "SideLeft",   82, 182, 128, 256,  82, "LEFT",       42,    0, 1 },
            { "SideRight",  82, 182, 128, 256,  82, "RIGHT",     -42,    0, 1 },
            { "Gem",       123,  87, 128, 128, 123, "BOTTOM",      0,   35, 1 },
            { "Crest",  256, 139, 256, 256, 215, "TOP",        0,   56, 3 },
            { "Plate",  512, 170, 512, 256, 420, "TOP",        0,  -22, 2 },
        },
    },
    rogue = {
        folder = "Rogue",
        frame = { 512, 512, 512, 512, 146, 146, 177, 182 },
        scale = 0.89, outset = 38,
        inner = { 40, 40, 58, 66 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 64, 122 }, { 57, 135 } }, tr = { { 64, 122 }, { 57, 135 } },
            bl = { { 61, 74 }, { 54, 91 } }, br = { { 61, 74 }, { 54, 92 } },
        },
        minWidth = 820,
        grip = { "Plate", "Crest" },
        title = { 1, 0.86, 0.55 },
        titleY = 4,
        tiles = { -- plain iron bars repeat; the daggers, cloth and buckles stay in the corners
            top = { "EdgeTop", 139.3, 177, 256 }, bottom = { "EdgeBottom", 139.3, 182, 256 },
            left = { "EdgeLeft", 139.3, 146, 256 }, right = { "EdgeRight", 139.3, 146, 256 },
        },
        ornaments = {
            { "SideLeft",   67, 148, 128, 256,  60, "LEFT",       16,    0, 1 },
            { "SideRight",  67, 148, 128, 256,  60, "RIGHT",     -16,    0, 1 },
            { "Gem",        85,  84, 128, 128,  76, "BOTTOM",      0,   50, 1 },
            { "Crest",  256, 129, 256, 256, 215, "TOP",        0,   87, 3 },
            { "Plate",  512, 166, 512, 256, 420, "TOP",        0,  -7, 2 },
        },
    },
    stormwind = {
        folder = "Stormwind",
        frame = { 512, 512, 512, 512, 187, 187, 200, 199 },
        scale = 0.926, outset = 53,
        inner = { 53, 53, 62, 69 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 85, 102 }, { 73, 116 } }, tr = { { 85, 104 }, { 70, 117 } },
            bl = { { 92, 112 }, { 70, 127 } }, br = { { 92, 112 }, { 70, 127 } },
        },
        minWidth = 810,
        grip = { "Plate", "Crest" },
        title = { 1, 0.86, 0.5 },
        titleY = 2,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 92.6, 200, 256 }, bottom = { "EdgeBottom", 92.6, 199, 256 },
            left = { "EdgeLeft", 94.1, 187, 256 }, right = { "EdgeRight", 94.1, 187, 256 },
        },
        ornaments = {
            { "SideLeft",   78, 172, 128, 256,  72, "LEFT",       35,    0, 1 },
            { "SideRight",  78, 172, 128, 256,  72, "RIGHT",     -35,    0, 1 },
            { "Gem",       162,  95, 256, 128, 150, "BOTTOM",      0,   54, 1 },
            { "Crest",  256, 136, 256, 256, 250, "TOP",        0,   91, 3 }, -- a Stormwind knight in place of the lion (KAN-46), gauntlets on the plate's edge
            { "Plate",  512, 163, 512, 256, 420, "TOP",        0,  -22, 2 },
        },
    },
    ironforge = {
        folder = "Ironforge",
        frame = { 512, 512, 512, 512, 189, 189, 188, 186 },
        scale = 0.89, outset = 54,
        inner = { 64, 64, 85, 82 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 102, 112 }, { 88, 126 } }, tr = { { 102, 112 }, { 88, 126 } },
            bl = { { 104, 109 }, { 90, 123 } }, br = { { 104, 109 }, { 89, 124 } },
        },
        minWidth = 830,
        grip = { "Plate", "Crest" },
        title = { 1, 0.84, 0.5 },
        titleY = 2,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 100.4, 188, 256 }, bottom = { "EdgeBottom", 100.4, 186, 256 },
            left = { "EdgeLeft", 95.4, 189, 256 }, right = { "EdgeRight", 95.4, 189, 256 },
        },
        ornaments = {
            { "SideLeft",   62, 109,  64, 128,  55, "LEFT",       40,    0, 1 },
            { "SideRight",  62, 109,  64, 128,  55, "RIGHT",     -40,    0, 1 },
            { "Gem",       161,  81, 256, 128, 143, "BOTTOM",      0,   57, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   63, 3 },
            { "Plate",  512, 169, 512, 256, 420, "TOP",        0,  -22, 2 },
        },
    },
    gnomeregan = {
        folder = "Gnomeregan",
        frame = { 512, 512, 512, 512, 173, 173, 200, 183 },
        scale = 0.897, outset = 68,
        inner = { 65, 65, 104, 81 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 171, 114 }, { 91, 197 } }, tr = { { 171, 114 }, { 91, 198 } },
            bl = { { 170, 115 }, { 72, 180 } }, br = { { 170, 115 }, { 72, 181 } },
        },
        minWidth = 800,
        grip = { "Plate", "Crest" },
        title = { 1, 0.86, 0.55 },
        titleY = -2,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 106.9, 200, 256 }, bottom = { "EdgeBottom", 106.9, 183, 256 },
            left = { "EdgeLeft", 110.9, 173, 256 }, right = { "EdgeRight", 110.9, 173, 256 },
        },
        ornaments = {
            { "SideLeft",   62, 155,  64, 256,  56, "LEFT",       41,    0, 1 },
            { "SideRight",  62, 155,  64, 256,  56, "RIGHT",     -41,    0, 1 },
            { "Gem",       159,  89, 256, 128, 143, "BOTTOM",      0,   57, 1 },
            { "Crest",  256, 142, 256, 256, 215, "TOP",        0,   61, 3 },
            { "Plate",  512, 166, 512, 256, 420, "TOP",        0,  -22, 2 },
        },
    },
    kaldorei = {
        folder = "Kaldorei",
        frame = { 512, 512, 512, 512, 161, 161, 170, 167 },
        scale = 0.89, outset = 50,
        inner = { 52, 52, 61, 47 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 78, 74 }, { 75, 103 } }, tr = { { 78, 74 }, { 75, 104 } },
            bl = { { 98, 54 }, { 83, 92 } }, br = { { 98, 54 }, { 83, 92 } },
        },
        minWidth = 810,
        grip = { "Plate", "Crest" },
        title = { 0.95, 0.88, 1 },
        titleY = -3,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 97.9, 170, 256 }, bottom = { "EdgeBottom", 97.9, 167, 256 },
            left = { "EdgeLeft", 86.8, 161, 256 }, right = { "EdgeRight", 86.8, 161, 256 },
        },
        ornaments = {
            { "SideLeft",   77, 172, 128, 256,  69, "LEFT",       34,    0, 1 },
            { "SideRight",  77, 172, 128, 256,  69, "RIGHT",     -34,    0, 1 },
            { "Gem",       126,  91, 128, 128, 112, "BOTTOM",      0,   28, 1 },
            { "Crest",  256, 139, 256, 256, 215, "TOP",        0,   59, 3 },
            { "Plate",  512, 167, 512, 256, 420, "TOP",        0,  -19, 2 },
        },
    },
    horde = {
        folder = "Horde",
        frame = { 512, 512, 512, 512, 203, 203, 210, 196 },
        scale = 0.89, outset = 80,
        inner = { 88, 88, 68, 70 },
        corners = { tl = { 141, 170 }, tr = { 141, 170 }, bl = { 115, 121 }, br = { 115, 121 } },
        minWidth = 820,
        grip = { "Plate", "Crest" },
        title = { 1, 0.85, 0.55 },
        titleY = 0,
        tiles = { -- plain beams repeat; the spikes and drapes stay in the corners
            top = { "EdgeTop", 62.3, 210, 256 }, bottom = { "EdgeBottom", 62.3, 196, 256 },
            left = { "EdgeLeft", 62.3, 203, 256 }, right = { "EdgeRight", 62.3, 203, 256 },
        },
        -- a war horn and an axe on the top bar (Dave's pick);
        -- hidden when the window is too narrow for them (Logic.ArtAccents)
        accent = "a",
        accents = {
            a = { { "AccentHorn", 256, 246, 256, 256, 140, "TOPLEFT", 209, -68.3, 1 },
                { "AccentAxe", 256, 230, 256, 256, 139, "TOPRIGHT", -209, -79.2, 1 } },
        },
        ornaments = {
            { "SideLeft",   74, 117, 128, 128,  66, "LEFT",       65,    0, 1 },
            { "SideRight",  74, 117, 128, 128,  66, "RIGHT",     -65,    0, 1 },
            { "Spike",      99,  92, 128, 128,  88, "BOTTOM",      0,   41, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   56, 3 },
            { "Plate",  512, 170, 512, 256, 420, "TOP",        0,  -22, 2 },
        },
    },
    mulgore = {
        folder = "Mulgore",
        frame = { 512, 512, 512, 512, 147, 147, 175, 197 },
        scale = 0.897, outset = 55,
        inner = { 62, 62, 59, 95 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 92, 123 }, { 86, 135 } }, tr = { { 92, 123 }, { 86, 135 } },
            bl = { { 97, 134 }, { 90, 141 } }, br = { { 97, 134 }, { 90, 141 } },
        },
        minWidth = 820,
        grip = { "Plate", "Crest" },
        title = { 1, 0.86, 0.6 },
        titleY = 0,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 103.2, 175, 256 }, bottom = { "EdgeBottom", 103.2, 197, 256 },
            left = { "EdgeLeft", 123.1, 147, 256 }, right = { "EdgeRight", 123.1, 147, 256 },
        },
        ornaments = {
            { "SideLeft",   68, 191, 128, 256,  61, "LEFT",       43,    0, 1 },
            { "SideRight",  68, 191, 128, 256,  61, "RIGHT",     -43,    0, 1 },
            { "Gem",       146,  74, 256, 128, 131, "BOTTOM",      0,   84, 1 },
            { "Crest",  256, 141, 256, 256, 250, "TOP",        0,   87, 3 }, -- elder shaman-chieftain (KAN-48), sitting on top of the plate
            { "Plate",  512, 171, 512, 256, 360, "TOP",        0,  -22, 2 }, -- a little smaller than the others (KAN-48)
        },
    },
    forsaken = {
        folder = "Forsaken",
        frame = { 512, 512, 512, 512, 194, 194, 188, 207 },
        scale = 0.89, outset = 64,
        inner = { 62, 62, 49, 66 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            -- the top corners as steps, measured from the picture (one 100-wide box down to 182 was
            -- too cautious and kept the items off the skull's tip)
            tl = { { 184, 52 }, { 100, 72 }, { 94, 92 }, { 79, 110 }, { 65, 188 } },
            tr = { { 184, 52 }, { 100, 72 }, { 94, 92 }, { 79, 110 }, { 65, 188 } },
            bl = { { 190, 77 }, { 93, 200 } }, br = { { 190, 77 }, { 93, 202 } },
        },
        minWidth = 800,
        grip = { "Plate", "Crest" },
        title = { 1, 0.88, 0.6 },
        titleY = 4,
        tiles = { -- plain rails repeat; the lanterns stay whole on top
            top = { "EdgeTop", 50.8, 188, 256 }, bottom = { "EdgeBottom", 50.8, 207, 256 },
            left = { "EdgeLeft", 57.8, 194, 256 }, right = { "EdgeRight", 57.8, 194, 256 },
        },
        ornaments = {
            { "SideLeft",   67, 181, 128, 256,  60, "LEFT",       40,    0, 1 },
            { "SideRight",  67, 181, 128, 256,  60, "RIGHT",     -40,    0, 1 },
            { "Gem",       130,  98, 256, 128, 116, "BOTTOM",      0,   41, 1 },
            { "Crest",     256, 136, 256, 256, 215, "TOP",        0,   68, 3 },
            { "Plate",     512, 169, 512, 256, 420, "TOP",        0,  -10, 2 },
        },
    },
    zandalari = {
        folder = "Zandalari",
        frame = { 512, 512, 512, 512, 192, 192, 220, 203 },
        scale = 1.025, outset = 75,
        inner = { 68, 68, 55, 50 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 175, 57 }, { 96, 143 } }, tr = { { 175, 57 }, { 96, 143 } },
            bl = { 0, 0 }, br = { 0, 0 }, -- plain bars: the bottom masks are ornaments, so their beads can hang past the frame (KAN-49)
        },
        minWidth = 810,
        grip = { "Plate", "Crest" },
        title = { 1, 0.88, 0.55 },
        titleY = 8,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 82.1, 220, 256 }, bottom = { "EdgeBottom", 82.1, 203, 256 },
            left = { "EdgeLeft", 72.9, 192, 256 }, right = { "EdgeRight", 72.9, 192, 256 },
        },
        ornaments = {
            { "SideLeft",   67, 164, 128, 256,  69, "LEFT",       58,    0, 1 },
            { "SideRight",  67, 164, 128, 256,  69, "RIGHT",     -58,    0, 1 },
            { "Gem",       248, 176, 256, 256, 127, "BOTTOM",      0, 44.5, 1 }, -- crossed tusks (KAN-49)
            -- the top-left mask again, upright, its face over the bottom bars' crossing (mirrored on the right)
            { "MaskLeft",  106, 183, 128, 256, 109, "BOTTOMLEFT",  54.3, 28.7, 1 },
            { "MaskRight", 106, 183, 128, 256, 109, "BOTTOMRIGHT", -55.3, 28.7, 1 },
            { "Crest",  256, 133, 256, 256, 215, "TOP",        0,   62, 3 }, -- his hands rest on the top of the brown plate (Dave, 18 Dec)
            { "Plate",  512, 171, 512, 256, 420, "TOP",        0,  -22, 2 },
        },
    },
    skyborne = {
        folder = "Skyborne",
        frame = { 512, 512, 512, 512, 197, 197, 186, 185 },
        scale = 1.04, outset = 84,
        inner = { 74, 74, 75, 59 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 116, 96 }, { 101, 110 } }, tr = { { 116, 96 }, { 101, 111 } },
            bl = { { 126, 70 }, { 114, 92 } }, br = { { 126, 70 }, { 114, 92 } },
        },
        minWidth = 810,
        grip = { "Plate", "Crest" },
        title = { 1, 0.9, 0.6 },
        titleY = -2,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 101.7, 186, 256 }, bottom = { "EdgeBottom", 101.7, 185, 256 },
            left = { "EdgeLeft", 99.2, 197, 256 }, right = { "EdgeRight", 99.2, 197, 256 },
        },
        ornaments = {
            { "SideLeft",   82, 176, 128, 256,  85, "LEFT",       59,    0, 1 },
            { "SideRight",  82, 176, 128, 256,  85, "RIGHT",     -59,    0, 1 },
            { "Gem",       187,  94, 256, 128, 194, "BOTTOM",      0,   39, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",       16,   56, 3 }, -- her face is left of the picture's middle (KAN-47)
            { "Plate",  512, 176, 512, 256, 420, "TOP",        0,  -22, 2 },
        },
    },
    factionhorde = {
        folder = "FactionHorde",
        frame = { 512, 512, 512, 512, 193, 193, 199, 192 },
        scale = 0.89, outset = 78,
        inner = { 77, 77, 93, 72 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 80, 95 }, { 79, 96 } }, tr = { { 80, 95 }, { 79, 97 } },
            bl = { { 110, 103 }, { 101, 113 } }, br = { { 110, 103 }, { 101, 113 } },
        },
        minWidth = 800,
        grip = { "Plate", "Crest" },
        title = { 1, 0.82, 0.55 },
        titleY = 2,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 91.3, 199, 256 }, bottom = { "EdgeBottom", 91.3, 192, 256 },
            left = { "EdgeLeft", 78.2, 193, 256 }, right = { "EdgeRight", 78.2, 193, 256 },
        },
        ornaments = {
            { "SideLeft",   98, 239, 128, 256,  87, "LEFT",       53,    0, 1 },
            { "SideRight",  98, 239, 128, 256,  87, "RIGHT",     -53,    0, 1 },
            { "Gem",       159, 109, 256, 128, 142, "BOTTOM",      0,   46, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   60, 3 },
            { "Plate",  512, 171, 512, 256, 420, "TOP",        0,  -22, 2 },
        },
    },
    factionalliance = {
        folder = "FactionAlliance",
        frame = { 512, 512, 512, 512, 211, 211, 152, 155 },
        scale = 1.175, outset = 82,
        inner = { 72, 72, 53, 56 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 209, 55 }, { 97, 76 } }, tr = { { 209, 55 }, { 97, 76 } },
            bl = { { 210, 59 }, { 90, 79 } }, br = { { 210, 59 }, { 90, 79 } }, -- br was mismeasured at 152 (a mirror of bl)
        },
        minWidth = 830,
        grip = { "Plate", "Crest" },
        title = { 1, 0.88, 0.55 },
        titleY = 4,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 76.0, 152, 256 }, bottom = { "EdgeBottom", 76.0, 155, 256 },
            left = { "EdgeLeft", 74.2, 211, 256 }, right = { "EdgeRight", 74.2, 211, 256 },
        },
        -- crossed swords and a herald's trumpet on the top bar (Dave's pick);
        -- hidden when the window is too narrow for them (Logic.ArtAccents)
        accent = "a",
        accents = {
            a = { { "AccentSwords", 176, 189, 256, 256, 94, "TOPLEFT", 210, -50.3, 1 },
                { "AccentTrumpet", 162, 188, 256, 256, 88, "TOPRIGHT", -207, -68.4, 1 } },
        },
        ornaments = {
            { "SideLeft",   74, 142, 128, 256,  87, "LEFT",       39,    0, 1 },
            { "SideRight",  74, 142, 128, 256,  87, "RIGHT",     -39,    0, 1 },
            { "Gem",       177,  92, 256, 128, 208, "BOTTOM",      0,   50, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   66, 3 },
            { "Plate",  512, 167, 512, 256, 420, "TOP",        0,  -22, 2 },
        },
    },
    paladin = {
        folder = "Paladin",
        frame = { 512, 512, 512, 512, 145, 145, 156, 129 },
        scale = 0.89, outset = 48,
        inner = { 59, 59, 73, 47 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 76, 82 }, { 69, 93 } }, tr = { { 76, 84 }, { 67, 93 } },
            bl = { { 88, 91 }, { 70, 100 } }, br = { { 88, 91 }, { 70, 100 } },
        },
        minWidth = 830,
        grip = { "Plate", "Crest" },
        title = { 1, 0.9, 0.6 },
        titleY = -3,
        tiles = { -- plain silver and gold bars repeat; the wings and hammers stay in the corners
            top = { "EdgeTop", 84.0, 156, 256 }, bottom = { "EdgeBottom", 84.0, 129, 256 },
            left = { "EdgeLeft", 86.8, 145, 256 }, right = { "EdgeRight", 86.8, 145, 256 },
        },
        ornaments = {
            { "SideLeft",   62, 135,  64, 256,  55, "LEFT",       35,    0, 1 },
            { "SideRight",  62, 135,  64, 256,  55, "RIGHT",     -35,    0, 1 },
            { "Gem",        96,  78, 128, 128,  85, "BOTTOM",      0,   28, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   63, 3 },
            { "Plate",  512, 171, 512, 256, 420, "TOP",        0,  -15, 2 },
        },
    },
    warrior = {
        folder = "Warrior",
        frame = { 512, 512, 512, 512, 167, 167, 181, 173 },
        scale = 0.89, outset = 70,
        inner = { 77, 77, 89, 63 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 98, 104 }, { 91, 114 } }, tr = { { 98, 104 }, { 91, 114 } },
            bl = { { 119, 118 }, { 116, 120 } }, br = { { 119, 118 }, { 116, 120 } },
        },
        minWidth = 820,
        grip = { "Plate", "Crest" },
        title = { 1, 0.86, 0.55 },
        titleY = -6,
        tiles = { -- plain wood and steel bars repeat; the shields and weapons stay in the corners
            top = { "EdgeTop", 99.1, 181, 256 }, bottom = { "EdgeBottom", 99.1, 173, 256 },
            left = { "EdgeLeft", 90.1, 167, 256 }, right = { "EdgeRight", 90.1, 167, 256 },
        },
        ornaments = {
            { "SideLeft",   69, 147, 128, 256,  61, "LEFT",       56,    0, 1 },
            { "SideRight",  69, 147, 128, 256,  61, "RIGHT",     -56,    0, 1 },
            { "Gem",        93,  82, 128, 128,  83, "BOTTOM",      0,   44, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   61, 3 },
            { "Plate",  512, 171, 512, 256, 420, "TOP",        0,  -22, 2 },
        },
    },
    priest = {
        folder = "Priest",
        frame = { 512, 512, 512, 512, 200, 200, 198, 194 },
        scale = 0.89, outset = 46,
        inner = { 52, 52, 65, 54 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 105, 70 }, { 93, 137 } }, tr = { { 105, 70 }, { 93, 137 } },
            bl = { { 109, 84 }, { 77, 106 } }, br = { { 109, 84 }, { 77, 106 } },
        },
        minWidth = 820,
        grip = { "Plate", "Crest" },
        title = { 1, 0.9, 0.65 },
        titleY = -1,
        tiles = { -- plain marble bars repeat; the sunbursts and books stay in the corners
            top = { "EdgeTop", 90.1, 198, 256 }, bottom = { "EdgeBottom", 90.1, 194, 256 },
            left = { "EdgeLeft", 80.7, 200, 256 }, right = { "EdgeRight", 80.7, 200, 256 },
        },
        ornaments = {
            { "SideLeft",   87, 171, 128, 256,  77, "LEFT",        7,    0, 1 },
            { "SideRight",  87, 171, 128, 256,  77, "RIGHT",      -7,    0, 1 },
            { "Gem",       104, 112, 128, 128,  93, "BOTTOM",      0,   33, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   65, 3 },
            { "Plate",  512, 171, 512, 256, 420, "TOP",        0,  -13, 2 },
        },
    },
    mage = {
        folder = "Mage",
        frame = { 512, 512, 512, 512, 157, 157, 172, 167 },
        scale = 0.89, outset = 44,
        inner = { 50, 50, 55, 45 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 109, 63 }, { 82, 120 } }, tr = { { 109, 63 }, { 82, 120 } },
            bl = { { 100, 88 }, { 66, 120 } }, br = { { 100, 88 }, { 66, 120 } },
        },
        minWidth = 820,
        grip = { "Plate", "Crest" },
        title = { 1, 0.88, 0.6 },
        titleY = 1,
        tiles = { -- plain blue stone bars repeat; the crystals and books stay in the corners
            top = { "EdgeTop", 100.4, 172, 256 }, bottom = { "EdgeBottom", 100.4, 167, 256 },
            left = { "EdgeLeft", 101.6, 157, 256 }, right = { "EdgeRight", 101.6, 157, 256 },
        },
        ornaments = {
            { "SideLeft",   74, 173, 128, 256,  66, "LEFT",       28,    0, 1 },
            { "SideRight",  74, 173, 128, 256,  66, "RIGHT",     -28,    0, 1 },
            { "Gem",       100, 108, 128, 128,  89, "BOTTOM",      0,   24, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   77, 3 },
            { "Plate",  512, 171, 512, 256, 420, "TOP",        0,  -11, 2 },
        },
    },
    warlock = {
        folder = "Warlock",
        frame = { 512, 512, 512, 512, 176, 176, 188, 197 },
        scale = 0.89, outset = 56,
        inner = { 66, 66, 72, 80 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 82, 96 }, { 74, 103 } }, tr = { { 82, 96 }, { 74, 104 } },
            bl = { { 100, 91 }, { 90, 139 } }, br = { { 100, 91 }, { 90, 140 } },
        },
        minWidth = 830,
        grip = { "Plate", "Crest" },
        title = { 1, 0.88, 0.6 },
        titleY = 0,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 91.3, 188, 256 }, bottom = { "EdgeBottom", 91.3, 197, 256 },
            left = { "EdgeLeft", 92.6, 176, 256 }, right = { "EdgeRight", 92.6, 176, 256 },
        },
        ornaments = {
            { "SideLeft",   47, 182,  64, 256,  42, "LEFT",       42,    0, 1 },
            { "SideRight",  47, 182,  64, 256,  42, "RIGHT",     -42,    0, 1 },
            { "Gem",       149,  85, 256, 128, 133, "BOTTOM",      0,   57, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   62, 3 },
            { "Plate",  512, 171, 512, 256, 420, "TOP",        0,  -22, 2 },
        },
    },
    shaman = {
        folder = "Shaman",
        frame = { 512, 512, 512, 512, 161, 161, 182, 203 },
        scale = 0.89, outset = 73,
        inner = { 85, 85, 64, 89 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 108, 106 }, { 91, 109 } }, tr = { { 108, 106 }, { 91, 109 } },
            bl = { { 107, 120 }, { 98, 145 } }, br = { { 107, 120 }, { 98, 145 } },
        },
        minWidth = 830,
        grip = { "Plate", "Crest" },
        title = { 1, 0.88, 0.6 },
        titleY = 7,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 98.7, 182, 256 }, bottom = { "EdgeBottom", 98.7, 203, 256 },
            left = { "EdgeLeft", 93.0, 161, 256 }, right = { "EdgeRight", 93.0, 161, 256 },
        },
        ornaments = {
            { "SideLeft",   58, 168,  64, 256,  52, "LEFT",       61,    0, 1 },
            { "SideRight",  58, 168,  64, 256,  52, "RIGHT",     -61,    0, 1 },
            { "Gem",       140,  56, 256,  64, 125, "BOTTOM",      0,   65, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   71, 3 },
            { "Plate",  512, 167, 512, 256, 420, "TOP",        0,  -22, 2 },
        },
    },
    druid = {
        folder = "Druid",
        frame = { 512, 512, 512, 512, 197, 197, 202, 193 },
        scale = 0.933, outset = 53,
        inner = { 55, 55, 70, 55 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 101, 100 }, { 78, 131 } }, tr = { { 101, 100 }, { 78, 131 } },
            bl = { { 109, 71 }, { 77, 117 } }, br = { { 109, 71 }, { 77, 117 } },
        },
        minWidth = 820,
        grip = { "Plate", "Crest" },
        title = { 1, 0.9, 0.65 },
        titleY = 1,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 92.6, 202, 256 }, bottom = { "EdgeBottom", 92.6, 193, 256 },
            left = { "EdgeLeft", 100.4, 197, 256 }, right = { "EdgeRight", 100.4, 197, 256 },
        },
        ornaments = {
            { "SideLeft",   80, 187, 128, 256,  75, "LEFT",       33,    0, 1 },
            { "SideRight",  80, 187, 128, 256,  75, "RIGHT",     -33,    0, 1 },
            { "Gem",       197, 102, 256, 128, 184, "BOTTOM",      0,   39, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   68, 3 },
            { "Plate",  512, 171, 512, 256, 420, "TOP",        0,  -20, 2 },
        },
    },
}
ns.ART_SETS = ART_SETS

-- The minimalist frame design (Settings > Theme > Frame design): the same
-- theme with a slim border, its crest at the left of an etched header strip
-- with the title beside it, and a small clasp in the middle of each side.
-- Every theme's slim art is the same size and shape, so only these differ,
-- in texture pixels (two to a window unit):
--   corner: how far in the corner pieces reach (across, down)
--   clasp:  the clasp's picture size (w, h) and its file's height
--   header: how long the header strip is before it repeats
--   etch:   the etching's picture size (w, h)
--   crest:  the bottom of the crest in its picture, so it sits on the header
local MINI = {
    druid = {            corner = { 36, 37 }, clasp = { 142, 47, 64 }, header = 356.1, etch = { 512, 60 }, crest = 141 },
    factionalliance = {  corner = { 35, 35 }, clasp = { 141, 47, 64 }, header = 289.4, etch = { 512, 105 }, crest = 141 },
    factionhorde = {     corner = { 35, 35 }, clasp = { 161, 44, 64 }, header = 280.3, etch = { 512, 80 }, crest = 139 },
    forsaken = {         corner = { 35, 35 }, clasp = { 169, 61, 64 }, header = 384.8, etch = { 512, 62 }, crest = 135 },
    gnomeregan = {       corner = { 47, 37 }, clasp = { 114, 43, 64 }, header = 283.4, etch = { 512, 123 }, crest = 142 },
    horde = {            corner = { 41, 42 }, clasp = { 140, 50, 64 }, header = 274.8, etch = { 512, 80 }, crest = 141 },
    hunter = {           corner = { 40, 38 }, clasp = { 166, 50, 64 }, header = 356.6, etch = { 512, 55 }, crest = 138 },
    ironforge = {        corner = { 35, 35 }, clasp = { 172, 58, 64 }, header = 396.2, etch = { 512, 84 }, crest = 141 },
    kaldorei = {         corner = { 35, 35 }, clasp = { 167, 47, 64 }, header = 380, etch = { 512, 73 }, crest = 138 },
    mage = {             corner = { 35, 35 }, clasp = { 151, 67, 128 }, header = 315.4, etch = { 512, 97 }, crest = 141 },
    mulgore = {          corner = { 35, 35 }, clasp = { 133, 44, 64 }, header = 402.5, etch = { 512, 79 }, crest = 141 },
    paladin = {          corner = { 35, 35 }, clasp = { 130, 53, 64 }, header = 380.2, etch = { 512, 98 }, crest = 128 },
    priest = {           corner = { 35, 35 }, clasp = { 146, 44, 64 }, header = 329.1, etch = { 512, 84 }, crest = 141 },
    rogue = {            corner = { 35, 35 }, clasp = { 161, 53, 64 }, header = 303.7, etch = { 512, 58 }, crest = 128 },
    shaman = {           corner = { 37, 37 }, clasp = { 121, 37, 64 }, header = 361.5, etch = { 512, 66 }, crest = 140 },
    skyborne = {         corner = { 35, 35 }, clasp = { 137, 47, 64 }, header = 317.5, etch = { 512, 68 }, crest = 141 },
    stormwind = {        corner = { 35, 35 }, clasp = { 147, 45, 64 }, header = 262.4, etch = { 512, 87 }, crest = 135 },
    warlock = {          corner = { 35, 35 }, clasp = { 158, 44, 64 }, header = 256, etch = { 512, 72 }, crest = 131 },
    warrior = {          corner = { 35, 35 }, clasp = { 149, 43, 64 }, header = 263.5, etch = { 512, 76 }, crest = 139 },
    zandalari = {        corner = { 38, 37 }, clasp = { 163, 55, 64 }, header = 330, etch = { 512, 75 }, crest = 131 },
}
local MINI_HEADER = { top = 5, bottom = 45 } -- the header strip, down from the window's top
local MINI_CREST_W, MINI_CLASP_H = 132, 19
for id, set in pairs(ART_SETS) do set.art = id end -- the theme it belongs to, for ns.ArtFile
for id, m in pairs(MINI) do
    local full = ART_SETS[id]
    local crestH = MINI_CREST_W * m.crest / 256
    local cw, ch, cf = unpack(m.clasp)
    local claspW = math.min(MINI_CLASP_H * cw / ch, 64)
    ART_SETS[id .. "_mini"] = {
        folder = full.folder, art = id, mini = m,
        frame = { 256, 256, 256, 256, 124, 124, 124, 124 }, picture = "MiniFrame",
        scale = 0.5, outset = 10,
        inner = { 35, 35, 35, 35 },
        corners = { tl = m.corner, tr = m.corner, bl = m.corner, br = m.corner },
        top = { topGap = 60.5, borderGap = 14.5, bottomBand = 40 }, -- whole pixels, in line with the sidebar and items: the tabs start under the header, and sit closer to the slim sides
        title = full.title,
        tiles = {
            whole = true, -- a whole number of repeats, so each end meets its corner
            top = { "MiniTop", 240, 124, 128 }, bottom = { "MiniBottom", 240, 124, 128 },
            left = { "MiniLeft", 240, 124, 128 }, right = { "MiniRight", 240, 124, 128 },
        },
        ornaments = {
            { "MiniClasp", cw, ch, 256, cf, claspW, "TOP", 0, -10, 1 },
            { "MiniClasp", cw, ch, 256, cf, claspW, "BOTTOM", 0, 10, 1 },
            { "MiniClaspSide", ch, cw, cf, 256, claspW * ch / cw, "LEFT", 10, 0, 1 },
            { "MiniClaspSide", ch, cw, cf, 256, claspW * ch / cw, "RIGHT", -10, 0, 1 },
            { "Crest", 256, m.crest, 256, 256, MINI_CREST_W, "TOPLEFT", 20 + MINI_CREST_W / 2, crestH / 2 - MINI_HEADER.bottom - 8, 3 },
        },
    }
end

-- Which frame a theme uses: its painted one, or the slim one when the
-- minimalist design is chosen
function ns.ArtKey(id)
    if id and dCore.LookDesign() == "mini" and ART_SETS[id .. "_mini"] then return id .. "_mini" end
    return id
end

-- The frame's 9-slice: corners keep their size, edges stretch between them
local function BuildSlices(art, set)
    local path = ns.ArtFile(set, set.picture or "Frame")
    local TW, TH, PW, PH, SL, SR, ST, SB = unpack(set.frame)
    local D = set.scale
    local L, R, T, B = SL * D, SR * D, ST * D, SB * D
    local function Piece(x0, x1, y0, y1)
        local t = art:CreateTexture(nil, "BORDER")
        t:SetTexture(path)
        t:SetTexCoord(x0 / TW, x1 / TW, y0 / TH, y1 / TH)
        return t
    end
    local xl, xr, yt, yb = SL, PW - SR, ST, PH - SB
    local t
    t = Piece(0, xl, 0, yt);       t:SetSize(L, T); t:SetPoint("TOPLEFT")
    t = Piece(xr, PW, 0, yt);      t:SetSize(R, T); t:SetPoint("TOPRIGHT")
    t = Piece(0, xl, yb, PH);      t:SetSize(L, B); t:SetPoint("BOTTOMLEFT")
    t = Piece(xr, PW, yb, PH);     t:SetSize(R, B); t:SetPoint("BOTTOMRIGHT")
    -- the edges: stretched from the frame picture, or repeated from their
    -- own strips when the bars carry a pattern that mustn't smear
    local tiles = set.tiles
    local function Edge(name, x0, x1, y0, y1)
        if not tiles then return Piece(x0, x1, y0, y1) end
        local spec = tiles[name]
        local across = name == "top" or name == "bottom"
        local e = art:CreateTexture(nil, "BORDER")
        e:SetTexture(ns.ArtFile(set, spec[1]), across and "REPEAT" or "CLAMP", across and "CLAMP" or "REPEAT")
        e.tile = { across = across, period = spec[2] * D, used = spec[3] / spec[4] }
        art.tiles = art.tiles or {}
        art.tiles[#art.tiles + 1] = e
        return e
    end
    t = Edge("top", xl, xr, 0, yt);       t:SetHeight(T)
    t:SetPoint("TOPLEFT", L, 0);   t:SetPoint("TOPRIGHT", -R, 0)
    t = Edge("bottom", xl, xr, yb, PH);   t:SetHeight(B)
    t:SetPoint("BOTTOMLEFT", L, 0); t:SetPoint("BOTTOMRIGHT", -R, 0)
    t = Edge("left", 0, xl, yt, yb);      t:SetWidth(L)
    t:SetPoint("TOPLEFT", 0, -T);  t:SetPoint("BOTTOMLEFT", 0, B)
    t = Edge("right", xr, PW, yt, yb);    t:SetWidth(R)
    t:SetPoint("TOPRIGHT", 0, -T); t:SetPoint("BOTTOMRIGHT", 0, B)
    if tiles then
        -- as many repeats as the edge is long, kept up as the window resizes
        local function Fit()
            local w, h = art:GetSize()
            for _, e in ipairs(art.tiles) do
                local i = e.tile
                local n = math.max(((i.across and (w - L - R)) or (h - T - B)) / i.period, 0.01)
                if tiles.whole then n = math.max(1, math.floor(n + 0.5)) end
                if i.across then e:SetTexCoord(0, n, 0, i.used) else e:SetTexCoord(0, i.used, 0, n) end
            end
        end
        art:HookScript("OnSizeChanged", Fit)
        art:HookScript("OnShow", Fit)
    end
end

-- The top piece and title plate (or the slim frame's crest) also move the window. Blizzard's StartMoving
-- snaps the window when a drag starts outside it (these sit above it), so
-- this moves it by hand.
local function BuildGrip(main, art, plate, top, inset, free)
    if not (plate and top) then return end
    local grip = CreateFrame("Frame", nil, art)
    grip:SetPoint("BOTTOMLEFT", plate, "BOTTOMLEFT", inset, 0)
    grip:SetPoint("BOTTOMRIGHT", plate, "BOTTOMRIGHT", -inset, 0)
    grip:SetPoint("TOP", top, "TOP", 0, -10)
    grip:SetFrameLevel(art:GetFrameLevel() + 1)
    grip:EnableMouse(true)
    grip:RegisterForDrag("LeftButton")
    grip:SetScript("OnDragStart", function(self)
        if dbagDB.locked and not free then return end -- the lock is the bag window's
        local scale = main:GetEffectiveScale()
        local cx, cy = GetCursorPosition()
        local sx, sy, l, t = cx / scale, cy / scale, main:GetLeft(), main:GetTop()
        self:SetScript("OnUpdate", function()
            local x, y = GetCursorPosition()
            main:ClearAllPoints()
            main:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l + x / scale - sx, t + y / scale - sy)
        end)
    end)
    grip:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        local f = main:GetScript("OnDragStop"); if f then f(main) end -- saves the new spot
    end)
end

-- The slim frame's header: a dark strip across the top with the title beside
-- the crest, and an etching in the middle, under the clasp. Where the title
-- comes close, both ends of the etching stop early by the same amount and
-- fade out, so it stays centred. It hides when there's no room.
local function BuildMiniHeader(main, art, set, crest)
    local m, H = set.mini, MINI_HEADER
    local height = H.bottom - H.top
    local strip = art:CreateTexture(nil, "BACKGROUND", nil, 1)
    strip:SetTexture(ns.ArtFile(set, "MiniHeader"), "REPEAT", "CLAMP")
    strip:SetPoint("TOPLEFT", set.outset, -set.outset - H.top)
    strip:SetPoint("TOPRIGHT", -set.outset, -set.outset - H.top)
    strip:SetHeight(height)
    local uMid, vMax = m.etch[1] / 1024, m.etch[2] / 128
    local etchH = math.min(32, 340 * m.etch[2] / m.etch[1])
    local fullHalf = etchH * m.etch[1] / m.etch[2] / 2
    local pieces = {} -- left and right of the middle: a solid inner piece, and an outer one that can fade
    for i = 1, 4 do
        local tex = art:CreateTexture(nil, "BACKGROUND", nil, 2)
        tex:SetTexture(ns.ArtFile(set, "MiniEtch"))
        pieces[i] = { tex = tex, side = i <= 2 and -1 or 1, outer = i % 2 == 0 }
    end
    local solid, clear = CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 0)
    local middle = -(H.top + H.bottom) / 2
    local titleX = crest and 10 + MINI_CREST_W + 10 or 22 -- with no crest, in line with the window's contents
    ns.Heading(art.title, 17)
    art.title:SetPoint("LEFT", art, "TOPLEFT", set.outset + titleX, -set.outset + middle)
    art.Fit = function()
        local w = main:GetWidth()
        strip:SetTexCoord(0, w / (m.header / 2), 0, height * 2 / 128)
        local half = math.min(fullHalf, w / 2 - (titleX + art.title:GetStringWidth() + 10))
        local shown = half >= 30
        local tip = half < fullHalf and clear or solid
        for _, p in ipairs(pieces) do
            local tex, side = p.tex, p.side
            tex:SetShown(shown)
            if shown then
                local from, to = p.outer and half / 2 or 0, p.outer and half or half / 2 -- out from the middle
                local u0, u1 = uMid + side * uMid * from / fullHalf, uMid + side * uMid * to / fullHalf
                tex:SetSize(half / 2, etchH)
                tex:ClearAllPoints()
                tex:SetPoint(side < 0 and "RIGHT" or "LEFT", art, "TOP", side * from, -set.outset + middle)
                tex:SetTexCoord(math.min(u0, u1), math.max(u0, u1), 0, vMax)
                local far = p.outer and tip or solid
                tex:SetGradient("HORIZONTAL", side < 0 and far or solid, side < 0 and solid or far)
            end
        end
    end
    art:HookScript("OnSizeChanged", art.Fit)
    art:HookScript("OnShow", art.Fit)
end

-- Builds one set's frame (hidden). The returned frame carries the set's
-- settings as art.set, its ornaments by file name and its title as art.title.
-- `mover` is the window the title plate drags, when that isn't `main` itself: one
-- of dbag's smaller windows, which have the title and header but no crest.
function ns.BuildArtFrame(main, id, mover)
    local set = ART_SETS[id]
    if not set then return nil end
    local art = CreateFrame("Frame", nil, main)
    art:SetPoint("TOPLEFT", -set.outset, set.outset)
    art:SetPoint("BOTTOMRIGHT", set.outset, -set.outset)
    art:SetFrameLevel(main:GetFrameLevel() + 14) -- over the window's edge, under the buttons
    art:Hide()
    art.set = set

    BuildSlices(art, set)
    local crest = mover == nil
    for _, o in ipairs(set.ornaments) do
        local file, uw, uh, fw, fh, dw, point, x, y, sub = unpack(o)
        if crest or file ~= "Crest" then
            local tex = art:CreateTexture(nil, "ARTWORK", nil, sub)
            tex:SetTexture(ns.ArtFile(set, file))
            tex:SetTexCoord(0, uw / fw, 0, uh / fh)
            tex:SetSize(dw, dw * uh / uw)
            tex:SetPoint("CENTER", art, point, x, y)
            art[file] = tex
        end
    end

    -- the accents on the top bar: every pair is made, the chosen one shown
    -- while the window is wide enough for it
    if set.accents then
        art.accents = {}
        for key, pair in pairs(set.accents) do
            for _, o in ipairs(pair) do
                local file, uw, uh, fw, fh, dw, point, x, y, sub = unpack(o)
                local tex = art:CreateTexture(nil, "ARTWORK", nil, sub)
                tex:SetTexture(ns.ArtFile(set, file))
                tex:SetTexCoord(0, uw / fw, 0, uh / fh)
                tex:SetSize(dw, dw * uh / uw)
                tex:SetPoint("CENTER", art, point, x, y)
                tex:Hide()
                tex.pair = key
                art.accents[#art.accents + 1] = tex
            end
        end
        local function Show()
            local shown = ns.Logic.ArtAccents(set, main:GetWidth())
            for _, tex in ipairs(art.accents) do tex:SetShown(shown[1] ~= nil and tex.pair == set.accent) end
        end
        art:HookScript("OnSizeChanged", Show)
        art:HookScript("OnShow", Show)
        art.ShowAccents = Show
    end

    -- the window title sits on the plate
    art.title = art:CreateFontString(nil, "OVERLAY")
    ns.Heading(art.title, 15)
    art.title:SetShadowColor(0, 0, 0, 1)
    art.title:SetShadowOffset(1, -1)
    art.title:SetTextColor(unpack(set.title))
    if set.mini then
        BuildMiniHeader(main, art, set, crest)
        BuildGrip(mover or main, art, art.Crest, art.Crest, 10, mover ~= nil)
    else
        art.title:SetPoint("CENTER", art[set.grip[1]], "CENTER", 0, set.titleY or 1)
        BuildGrip(mover or main, art, art[set.grip[1]], art[set.grip[2]] or art[set.grip[1]], 30, mover ~= nil)
    end
    return art
end
