-- dBag's buttons, view rows and symbols are drawn by dCore, which every addon
-- shares: see "Painted buttons" and "Rows of buttons" in its dCore.lua. On a painted
-- theme they're cut from the bag's own header; the Blizzard theme keeps the game's
-- red ones. Here they're only made to follow dBag's theme.

local _, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua

-- Dresses a button. Call it once, after the button has its own textures.
-- opts: see dCore.ButtonFace, which also says what's returned.
function ns.ButtonFace(b, opts)
    local face = dCore.ButtonFace(b, opts)
    ns.Themed(function(th) face:Paint(th) end)
    return face
end
