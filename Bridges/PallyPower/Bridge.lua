-- PallyPower bridge (built into Offhand).
-- PallyPower opens its buff buttons and its assignment window on UIParent's centre, which with
-- Offhand is the seam between monitors:
-- - the button header PallyPowerFrame (PallyPower_Vanilla.xml: CENTER 0,0; PallyPower.lua
--   OnInitialize and Reset: CENTER at opt.display.offsetX, offsetY, 0,0 by default in
--   PallyPowerValues.lua). Every class, aura, seal and auto button hangs off it.
-- - the assignment window PallyPowerBlessingsFrame (PallyPower.lua PallyPowerBlessings_Toggle,
--   PallyPower_StartScaling and Reset: CENTER 0,0 on every open and on a right-click of its
--   resize grip; the XML spot TOPLEFT 400,400 is never what the player sees).
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it), and fits the assignment window again
-- at once after the addon re-anchors it.
-- A left-click on PallyPowerAnchor that locks the buttons stores the header's current CENTER
-- offsets as opt.display.offsetX, offsetY (PallyPower.lua). For a header this file moved, those
-- are its offsets, not the player's; while it still holds the header and the stored offsets are
-- exactly the ones it gave, this file writes the default 0,0 back.
-- Left alone: a header the player dragged and its offsets; the assignment window after a drag or
-- a resize with the grip (PallyPower.lua PallyPower_ScaleFrame adds a TOPLEFT anchor); the
-- buttons, pop-outs, aura containers and timers (children of the header); the options and
-- drop-downs (Bridges/Ace3, Bridges/LibUIDropDownMenu). The header holds secure buttons, so the
-- shared fitter never moves it in combat.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("PallyPower") then return end

-- PallyPower.opt is the AceDB profile (PallyPower.lua OnInitialize, OnProfileChanged);
-- display.offsetX, offsetY are the header's CENTER offsets.
local function display()
    local addon = _G.PallyPower
    local opt = type(addon) == "table" and addon.opt
    local d = type(opt) == "table" and opt.display
    return type(d) == "table" and d or nil
end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    PallyPowerFrame = { "CENTER", "CENTER", 0, 0,                           -- PallyPower.lua OnInitialize, Reset
        saved = {
            read = function()
                local d = display()
                if d and type(d.offsetX) == "number" and type(d.offsetY) == "number" then return d.offsetX, d.offsetY end
            end,
            write = function(x, y)
                local d = display()
                if d then d.offsetX, d.offsetY = x, y end
            end,
        } },
    PallyPowerBlessingsFrame = { "CENTER", "CENTER", 0, 0, refit = true },  -- PallyPower.lua PallyPowerBlessings_Toggle
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("PallyPowerAnchors", fitter)
end

if Shared.Register("PallyPower", bridge, fitter) then bridge:Refresh("load") end
