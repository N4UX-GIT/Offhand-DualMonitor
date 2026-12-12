-- Capping bridge (built into Offhand).
-- Capping stacks its battleground timer bars on one anchor frame on UIParent's centre, which
-- with Offhand is the seam between monitors: CappingFrame (Core.lua, defaults.profile.position
-- CENTER 0,0 on UIParent until the player drags its "Capping" header or types a position).
-- RefixPosition (Core.lua) clears and sets that anchor again on every profile update and after
-- every position change in the options (Options/Options.lua SetPosition).
-- This file moves the frame to the same spot of the game rectangle while it still sits at the
-- addon's default (or where this file last put it), and fits it again at once after each
-- RefixPosition. The position is saved only by the header's drag (Core.lua OnDragStop) or the
-- options, never on hide or logout, so a fitted frame is not recorded as the player's choice.
-- Left alone: a frame the player dragged or typed a position for, and one anchored to another
-- frame by name (position[5], Core.lua RefixPosition); the bars, the mover header and the click
-- proxies (anchored to CappingFrame); CappingDebugPopup (Debug.lua, never shown on Forever). The
-- bar tooltip side is chosen against UIParent:GetWidth() * 0.5 (Core.lua), so it opens to the
-- right of a bar even at the game monitor's right edge.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Capping") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    CappingFrame = { "CENTER", "CENTER", 0, 0, refit = true },  -- Core.lua defaults.profile.position, RefixPosition
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("CappingAnchors", fitter)
end

-- The load-on-demand options folder, whose position settings move CappingFrame.
if Shared.Register("Capping", bridge, fitter, { "Capping_Options" }) then bridge:Refresh("load") end
