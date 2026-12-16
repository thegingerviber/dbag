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
-- files, add an entry to ART_SETS below, and a palette in Theme.lua with
-- art = "<the entry's key>".

local ADDON, ns = ...
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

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
        minWidth = 430,
        grip = { "Plate", "Crest" },
        title = { 1, 0.86, 0.55 },
        titleY = 0,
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
        minWidth = 670,
        grip = { "Plate", "Crest" },
        title = { 1, 0.86, 0.55 },
        titleY = 0,
        tiles = { -- plain iron bars repeat; the daggers, cloth and buckles stay in the corners
            top = { "EdgeTop", 139.3, 177, 256 }, bottom = { "EdgeBottom", 139.3, 182, 256 },
            left = { "EdgeLeft", 139.3, 146, 256 }, right = { "EdgeRight", 139.3, 146, 256 },
        },
        ornaments = {
            { "SideLeft",   67, 148, 128, 256,  60, "LEFT",       16,    0, 1 },
            { "SideRight",  67, 148, 128, 256,  60, "RIGHT",     -16,    0, 1 },
            { "Gem",        85,  84, 128, 128,  76, "BOTTOM",      0,   50, 1 },
            { "Crest",  256, 129, 256, 256, 215, "TOP",        0,   56, 3 },
            { "Plate",  512, 166, 512, 256, 420, "TOP",        0,  -22, 2 },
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
        minWidth = 680,
        grip = { "Plate", "Crest" },
        title = { 1, 0.86, 0.5 },
        titleY = 0,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 92.6, 200, 256 }, bottom = { "EdgeBottom", 92.6, 199, 256 },
            left = { "EdgeLeft", 94.1, 187, 256 }, right = { "EdgeRight", 94.1, 187, 256 },
        },
        ornaments = {
            { "SideLeft",   78, 172, 128, 256,  72, "LEFT",       35,    0, 1 },
            { "SideRight",  78, 172, 128, 256,  72, "RIGHT",     -35,    0, 1 },
            { "Gem",       162,  95, 256, 128, 150, "BOTTOM",      0,   54, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   56, 3 },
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
        minWidth = 700,
        grip = { "Plate", "Crest" },
        title = { 1, 0.84, 0.5 },
        titleY = 0,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 100.4, 188, 256 }, bottom = { "EdgeBottom", 100.4, 186, 256 },
            left = { "EdgeLeft", 95.4, 189, 256 }, right = { "EdgeRight", 95.4, 189, 256 },
        },
        ornaments = {
            { "SideLeft",   62, 109,  64, 128,  55, "LEFT",       40,    0, 1 },
            { "SideRight",  62, 109,  64, 128,  55, "RIGHT",     -40,    0, 1 },
            { "Gem",       161,  81, 256, 128, 143, "BOTTOM",      0,   57, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   56, 3 },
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
        minWidth = 420,
        grip = { "Plate", "Crest" },
        title = { 1, 0.86, 0.55 },
        titleY = 0,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 106.9, 200, 256 }, bottom = { "EdgeBottom", 106.9, 183, 256 },
            left = { "EdgeLeft", 110.9, 173, 256 }, right = { "EdgeRight", 110.9, 173, 256 },
        },
        ornaments = {
            { "SideLeft",   62, 155,  64, 256,  56, "LEFT",       41,    0, 1 },
            { "SideRight",  62, 155,  64, 256,  56, "RIGHT",     -41,    0, 1 },
            { "Gem",       159,  89, 256, 128, 143, "BOTTOM",      0,   57, 1 },
            { "Crest",  256, 142, 256, 256, 215, "TOP",        0,   56, 3 },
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
        minWidth = 660,
        grip = { "Plate", "Crest" },
        title = { 0.95, 0.88, 1 },
        titleY = 0,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 97.9, 170, 256 }, bottom = { "EdgeBottom", 97.9, 167, 256 },
            left = { "EdgeLeft", 86.8, 161, 256 }, right = { "EdgeRight", 86.8, 161, 256 },
        },
        ornaments = {
            { "SideLeft",   77, 172, 128, 256,  69, "LEFT",       34,    0, 1 },
            { "SideRight",  77, 172, 128, 256,  69, "RIGHT",     -34,    0, 1 },
            { "Gem",       126,  91, 128, 128, 112, "BOTTOM",      0,   28, 1 },
            { "Crest",  256, 139, 256, 256, 215, "TOP",        0,   56, 3 },
            { "Plate",  512, 167, 512, 256, 420, "TOP",        0,  -22, 2 },
        },
    },
    horde = {
        folder = "Horde",
        frame = { 512, 512, 512, 512, 203, 203, 210, 196 },
        scale = 0.89, outset = 80,
        inner = { 88, 88, 68, 70 },
        corners = { tl = { 141, 170 }, tr = { 141, 170 }, bl = { 115, 121 }, br = { 115, 121 } },
        minWidth = 420,
        grip = { "Plate", "Crest" },
        title = { 1, 0.85, 0.55 },
        titleY = 0,
        tiles = { -- plain beams repeat; the spikes and drapes stay in the corners
            top = { "EdgeTop", 62.3, 210, 256 }, bottom = { "EdgeBottom", 62.3, 196, 256 },
            left = { "EdgeLeft", 62.3, 203, 256 }, right = { "EdgeRight", 62.3, 203, 256 },
        },
        -- small trophies on the top bar, a pair chosen with /dbag accents;
        -- hidden when the window is too narrow for them (Logic.ArtAccents)
        accents = {
            a = { { "AccentAxe", 256, 230, 256, 256, 139, "TOPLEFT", 209, -79.2, 1 },
                { "AccentSpears", 256, 250, 256, 256, 137, "TOPRIGHT", -208, -68.3, 1 } },
            b = { { "AccentSkull", 244, 256, 256, 256, 119, "TOPLEFT", 199, -79.2, 1 },
                { "AccentDrum", 256, 249, 256, 256, 128, "TOPRIGHT", -203, -79.2, 1 } },
            c = { { "AccentHorn", 256, 246, 256, 256, 140, "TOPLEFT", 209, -68.3, 1 },
                { "AccentTrophies", 241, 256, 256, 256, 129, "TOPRIGHT", -204, -69.0, 1 } },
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
        minWidth = 690,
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
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   56, 3 },
            { "Plate",  512, 171, 512, 256, 420, "TOP",        0,  -22, 2 },
        },
    },
    forsaken = {
        folder = "Forsaken",
        frame = { 512, 512, 512, 512, 194, 194, 188, 207 },
        scale = 0.89, outset = 64,
        inner = { 62, 62, 49, 66 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 184, 52 }, { 100, 182 } }, tr = { { 184, 52 }, { 100, 183 } },
            bl = { { 190, 77 }, { 93, 200 } }, br = { { 190, 77 }, { 93, 202 } },
        },
        minWidth = 680,
        grip = { "Plate", "Crest" },
        title = { 1, 0.88, 0.6 },
        titleY = 2,
        tiles = { -- plain rails repeat; the lanterns stay whole on top
            top = { "EdgeTop", 50.8, 188, 256 }, bottom = { "EdgeBottom", 50.8, 207, 256 },
            left = { "EdgeLeft", 57.8, 194, 256 }, right = { "EdgeRight", 57.8, 194, 256 },
        },
        ornaments = {
            { "SideLeft",   67, 181, 128, 256,  60, "LEFT",       40,    0, 1 },
            { "SideRight",  67, 181, 128, 256,  60, "RIGHT",     -40,    0, 1 },
            { "Gem",       130,  98, 256, 128, 116, "BOTTOM",      0,   41, 1 },
            { "Crest",     256, 136, 256, 256, 215, "TOP",        0,   56, 3 },
            { "Plate",     512, 169, 512, 256, 420, "TOP",        0,  -22, 2 },
        },
    },
    zandalari = {
        folder = "Zandalari",
        frame = { 512, 512, 512, 512, 192, 192, 220, 203 },
        scale = 1.025, outset = 75,
        inner = { 68, 68, 55, 50 },
        corners = { -- a wide, short box and a narrow, tall one (tools/corner_steps.py)
            tl = { { 175, 57 }, { 96, 143 } }, tr = { { 175, 57 }, { 96, 143 } },
            bl = { { 190, 52 }, { 101, 137 } }, br = { { 190, 52 }, { 101, 137 } },
        },
        minWidth = 420,
        grip = { "Plate", "Crest" },
        title = { 1, 0.88, 0.55 },
        titleY = 0,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 82.1, 220, 256 }, bottom = { "EdgeBottom", 82.1, 203, 256 },
            left = { "EdgeLeft", 72.9, 192, 256 }, right = { "EdgeRight", 72.9, 192, 256 },
        },
        ornaments = {
            { "SideLeft",   67, 164, 128, 256,  69, "LEFT",       58,    0, 1 },
            { "SideRight",  67, 164, 128, 256,  69, "RIGHT",     -58,    0, 1 },
            { "Gem",       167, 120, 256, 128, 171, "BOTTOM",      0,   43, 1 },
            { "Crest",  256, 133, 256, 256, 215, "TOP",        0,   56, 3 },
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
        minWidth = 420,
        grip = { "Plate", "Crest" },
        title = { 1, 0.9, 0.6 },
        titleY = 0,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 101.7, 186, 256 }, bottom = { "EdgeBottom", 101.7, 185, 256 },
            left = { "EdgeLeft", 99.2, 197, 256 }, right = { "EdgeRight", 99.2, 197, 256 },
        },
        ornaments = {
            { "SideLeft",   82, 176, 128, 256,  85, "LEFT",       59,    0, 1 },
            { "SideRight",  82, 176, 128, 256,  85, "RIGHT",     -59,    0, 1 },
            { "Gem",       187,  94, 256, 128, 194, "BOTTOM",      0,   39, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   56, 3 },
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
        minWidth = 420,
        grip = { "Plate", "Crest" },
        title = { 1, 0.82, 0.55 },
        titleY = 0,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 91.3, 199, 256 }, bottom = { "EdgeBottom", 91.3, 192, 256 },
            left = { "EdgeLeft", 78.2, 193, 256 }, right = { "EdgeRight", 78.2, 193, 256 },
        },
        ornaments = {
            { "SideLeft",   98, 239, 128, 256,  87, "LEFT",       53,    0, 1 },
            { "SideRight",  98, 239, 128, 256,  87, "RIGHT",     -53,    0, 1 },
            { "Gem",       159, 109, 256, 128, 142, "BOTTOM",      0,   46, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   56, 3 },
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
            bl = { { 210, 59 }, { 90, 79 } }, br = { { 210, 59 }, { 90, 152 } },
        },
        minWidth = 420,
        grip = { "Plate", "Crest" },
        title = { 1, 0.88, 0.55 },
        titleY = 0,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 76.0, 152, 256 }, bottom = { "EdgeBottom", 76.0, 155, 256 },
            left = { "EdgeLeft", 74.2, 211, 256 }, right = { "EdgeRight", 74.2, 211, 256 },
        },
        -- small trophies on the top bar, a pair chosen with /dbag accents;
        -- hidden when the window is too narrow for them (Logic.ArtAccents)
        accents = {
            a = { { "AccentSwords", 176, 189, 256, 256, 94, "TOPLEFT", 210, -50.3, 1 },
                { "AccentLantern", 98, 188, 256, 256, 52, "TOPRIGHT", -189, -68.2, 1 } },
            b = { { "AccentFeathers", 204, 189, 256, 256, 109, "TOPLEFT", 218, -50.3, 1 },
                { "AccentTrumpet", 162, 188, 256, 256, 88, "TOPRIGHT", -207, -68.4, 1 } },
            c = { { "AccentShield", 127, 189, 256, 256, 69, "TOPLEFT", 198, -50.7, 1 },
                { "AccentMedals", 237, 188, 256, 256, 127, "TOPRIGHT", -227, -68.2, 1 } },
        },
        ornaments = {
            { "SideLeft",   74, 142, 128, 256,  87, "LEFT",       39,    0, 1 },
            { "SideRight",  74, 142, 128, 256,  87, "RIGHT",     -39,    0, 1 },
            { "Gem",       177,  92, 256, 128, 208, "BOTTOM",      0,   50, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   56, 3 },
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
        minWidth = 660,
        grip = { "Plate", "Crest" },
        title = { 1, 0.9, 0.6 },
        titleY = 0,
        tiles = { -- plain silver and gold bars repeat; the wings and hammers stay in the corners
            top = { "EdgeTop", 84.0, 156, 256 }, bottom = { "EdgeBottom", 84.0, 129, 256 },
            left = { "EdgeLeft", 86.8, 145, 256 }, right = { "EdgeRight", 86.8, 145, 256 },
        },
        ornaments = {
            { "SideLeft",   62, 135,  64, 256,  55, "LEFT",       35,    0, 1 },
            { "SideRight",  62, 135,  64, 256,  55, "RIGHT",     -35,    0, 1 },
            { "Gem",        96,  78, 128, 128,  85, "BOTTOM",      0,   28, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   56, 3 },
            { "Plate",  512, 171, 512, 256, 420, "TOP",        0,  -22, 2 },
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
        minWidth = 420,
        grip = { "Plate", "Crest" },
        title = { 1, 0.86, 0.55 },
        titleY = 0,
        tiles = { -- plain wood and steel bars repeat; the shields and weapons stay in the corners
            top = { "EdgeTop", 99.1, 181, 256 }, bottom = { "EdgeBottom", 99.1, 173, 256 },
            left = { "EdgeLeft", 90.1, 167, 256 }, right = { "EdgeRight", 90.1, 167, 256 },
        },
        ornaments = {
            { "SideLeft",   69, 147, 128, 256,  61, "LEFT",       56,    0, 1 },
            { "SideRight",  69, 147, 128, 256,  61, "RIGHT",     -56,    0, 1 },
            { "Gem",        93,  82, 128, 128,  83, "BOTTOM",      0,   44, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   56, 3 },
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
        minWidth = 700,
        grip = { "Plate", "Crest" },
        title = { 1, 0.9, 0.65 },
        titleY = 0,
        tiles = { -- plain marble bars repeat; the sunbursts and books stay in the corners
            top = { "EdgeTop", 90.1, 198, 256 }, bottom = { "EdgeBottom", 90.1, 194, 256 },
            left = { "EdgeLeft", 80.7, 200, 256 }, right = { "EdgeRight", 80.7, 200, 256 },
        },
        ornaments = {
            { "SideLeft",   87, 171, 128, 256,  77, "LEFT",        7,    0, 1 },
            { "SideRight",  87, 171, 128, 256,  77, "RIGHT",      -7,    0, 1 },
            { "Gem",       104, 112, 128, 128,  93, "BOTTOM",      0,   33, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   56, 3 },
            { "Plate",  512, 171, 512, 256, 420, "TOP",        0,  -22, 2 },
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
        minWidth = 690,
        grip = { "Plate", "Crest" },
        title = { 1, 0.88, 0.6 },
        titleY = 0,
        tiles = { -- plain blue stone bars repeat; the crystals and books stay in the corners
            top = { "EdgeTop", 100.4, 172, 256 }, bottom = { "EdgeBottom", 100.4, 167, 256 },
            left = { "EdgeLeft", 101.6, 157, 256 }, right = { "EdgeRight", 101.6, 157, 256 },
        },
        ornaments = {
            { "SideLeft",   74, 173, 128, 256,  66, "LEFT",       28,    0, 1 },
            { "SideRight",  74, 173, 128, 256,  66, "RIGHT",     -28,    0, 1 },
            { "Gem",       100, 108, 128, 128,  89, "BOTTOM",      0,   24, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   56, 3 },
            { "Plate",  512, 171, 512, 256, 420, "TOP",        0,  -22, 2 },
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
        minWidth = 660,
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
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   56, 3 },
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
        minWidth = 420,
        grip = { "Plate", "Crest" },
        title = { 1, 0.88, 0.6 },
        titleY = 0,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 98.7, 182, 256 }, bottom = { "EdgeBottom", 98.7, 203, 256 },
            left = { "EdgeLeft", 93.0, 161, 256 }, right = { "EdgeRight", 93.0, 161, 256 },
        },
        ornaments = {
            { "SideLeft",   58, 168,  64, 256,  52, "LEFT",       61,    0, 1 },
            { "SideRight",  58, 168,  64, 256,  52, "RIGHT",     -61,    0, 1 },
            { "Gem",       140,  56, 256,  64, 125, "BOTTOM",      0,   65, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   56, 3 },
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
        minWidth = 720,
        grip = { "Plate", "Crest" },
        title = { 1, 0.9, 0.65 },
        titleY = 0,
        tiles = { -- plain bars repeat; the corner pieces stay whole
            top = { "EdgeTop", 92.6, 202, 256 }, bottom = { "EdgeBottom", 92.6, 193, 256 },
            left = { "EdgeLeft", 100.4, 197, 256 }, right = { "EdgeRight", 100.4, 197, 256 },
        },
        ornaments = {
            { "SideLeft",   80, 187, 128, 256,  75, "LEFT",       33,    0, 1 },
            { "SideRight",  80, 187, 128, 256,  75, "RIGHT",     -33,    0, 1 },
            { "Gem",       197, 102, 256, 128, 184, "BOTTOM",      0,   39, 1 },
            { "Crest",  256, 141, 256, 256, 215, "TOP",        0,   56, 3 },
            { "Plate",  512, 171, 512, 256, 420, "TOP",        0,  -22, 2 },
        },
    },
}
ns.ART_SETS = ART_SETS

-- The frame's 9-slice: corners keep their size, edges stretch between them
local function BuildSlices(art, set)
    local path = MEDIA .. set.folder .. "\\Frame"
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
        e:SetTexture(MEDIA .. set.folder .. "\\" .. spec[1], across and "REPEAT" or "CLAMP", across and "CLAMP" or "REPEAT")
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
                if i.across then e:SetTexCoord(0, n, 0, i.used) else e:SetTexCoord(0, i.used, 0, n) end
            end
        end
        art:HookScript("OnSizeChanged", Fit)
        art:HookScript("OnShow", Fit)
    end
end

-- The top piece and title plate also move the window. Blizzard's StartMoving
-- snaps the window when a drag starts outside it (these sit above it), so
-- this moves it by hand.
local function BuildGrip(main, art, set)
    local plate, top = art[set.grip[1]], art[set.grip[2]]
    if not (plate and top) then return end
    local grip = CreateFrame("Frame", nil, art)
    grip:SetPoint("BOTTOMLEFT", plate, "BOTTOMLEFT", 30, 0)
    grip:SetPoint("BOTTOMRIGHT", plate, "BOTTOMRIGHT", -30, 0)
    grip:SetPoint("TOP", top, "TOP", 0, -10)
    grip:SetFrameLevel(art:GetFrameLevel() + 1)
    grip:EnableMouse(true)
    grip:RegisterForDrag("LeftButton")
    grip:SetScript("OnDragStart", function(self)
        if dbagDB.locked then return end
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

-- Builds one set's frame (hidden). The returned frame carries the set's
-- settings as art.set, its ornaments by file name and its title as art.title.
function ns.BuildArtFrame(main, id)
    local set = ART_SETS[id]
    if not set then return nil end
    local art = CreateFrame("Frame", nil, main)
    art:SetPoint("TOPLEFT", -set.outset, set.outset)
    art:SetPoint("BOTTOMRIGHT", set.outset, -set.outset)
    art:SetFrameLevel(main:GetFrameLevel() + 14) -- over the window's edge, under the buttons
    art:Hide()
    art.set = set

    BuildSlices(art, set)
    for _, o in ipairs(set.ornaments) do
        local file, uw, uh, fw, fh, dw, point, x, y, sub = unpack(o)
        local tex = art:CreateTexture(nil, "ARTWORK", nil, sub)
        tex:SetTexture(MEDIA .. set.folder .. "\\" .. file)
        tex:SetTexCoord(0, uw / fw, 0, uh / fh)
        tex:SetSize(dw, dw * uh / uw)
        tex:SetPoint("CENTER", art, point, x, y)
        art[file] = tex
    end

    -- the accents on the top bar: every pair is made, the chosen one shown
    -- while the window is wide enough for it
    if set.accents then
        art.accents = {}
        for key, pair in pairs(set.accents) do
            for _, o in ipairs(pair) do
                local file, uw, uh, fw, fh, dw, point, x, y, sub = unpack(o)
                local tex = art:CreateTexture(nil, "ARTWORK", nil, sub)
                tex:SetTexture(MEDIA .. set.folder .. "\\" .. file)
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
    set.accent = dbagDB and dbagDB.accents

    -- the window title sits on the plate
    art.title = art:CreateFontString(nil, "OVERLAY")
    art.title:SetFont(ns.HEADING_FONT or STANDARD_TEXT_FONT, 15, "")
    art.title:SetShadowColor(0, 0, 0, 1)
    art.title:SetShadowOffset(1, -1)
    art.title:SetTextColor(unpack(set.title))
    art.title:SetPoint("CENTER", art[set.grip[1]], "CENTER", 0, set.titleY or 1)

    BuildGrip(main, art, set)
    return art
end

-- Picks the pair of accents shown on the top bar in every theme that has them
-- ("off" for none). The window is laid out again so its buttons stay clear.
function ns.SetAccents(key)
    for _, set in pairs(ART_SETS) do set.accent = key end
end
