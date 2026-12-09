-- DoesItDie bridge (built into Offhand).
-- DoesItDie opens its windows on UIParent's centre, which with Offhand is the seam between
-- monitors:
-- - the options window DoesItDieOptions (Options.lua createWindow, /did; anchored CENTER once at
--   creation, movable, position not saved),
-- - the learned tick viewer DoesItDieLearnedTicks (Options.lua toggleTickViewer; anchored again
--   before every open, CENTER of UIParent, or CENTER of the options window while that is shown).
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it). A tick viewer centred on the options
-- window follows that window and is not touched.
-- Left alone: a window the player dragged; the kill icon DoesItDieSkull (Display.lua), whose
-- UIParent anchor is only the fallback behind TargetFrame; the damage marker and execute icon on
-- the target frame (Display.lua, Execute.lua); the options drop-down list; the frame picker's
-- hint label at UIParent's TOP 0,-120 (Frames.lua), a font string on an unnamed local frame that
-- nothing reaches; the focus host (Focus.lua), an empty frame that fills UIParent.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("DoesItDie") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    DoesItDieOptions = { "CENTER", "CENTER", 0, 0 },        -- Options.lua createWindow
    DoesItDieLearnedTicks = { "CENTER", "CENTER", 0, 0 },   -- Options.lua toggleTickViewer, re-anchored before every Show
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("DoesItDieAnchors", fitter)
end

if Shared.Register("DoesItDie", bridge, fitter) then bridge:Refresh("load") end
