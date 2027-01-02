-- InFlight bridge (built into Offhand).
-- InFlight Taxi Timer shows its flight timer bar InFlightBar on UIParent's top centre, which
-- with Offhand is the seam between monitors (InFlight.lua CreateBar and ApplyBarPosition put
-- the profile's p, rp, x, y on UIParent: TOP 0,-36 by default (Defaults.lua), BOTTOM on TOP
-- 0,-170 in profiles carried over from before settings version 2 (InFlight.lua
-- replacedDefaults[1], written in by MigrateSettings)). ApplyBarPosition re-applies it on a
-- profile change and from the Edit Mode integration.
-- This file moves the bar to the same spot of the game rectangle while it still sits at one of
-- those defaults (or where this file last put it).
-- Left alone: a bar the player Shift-dragged (InFlight.lua OnDragStop saves GetPoint to the
-- profile) or placed in Edit Mode (EditMode.lua hands the chosen offsets to the profile);
-- nothing reads the bar's anchor on hide or logout. The settings menu, the settings page and
-- the export popup are core's.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("InFlight") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    InFlightBar = { "TOP", "TOP", 0, -36, refit = true,   -- InFlight.lua CreateBar, ApplyBarPosition; Defaults.lua
        also = { { "BOTTOM", "TOP", 0, -170 } } },        -- InFlight.lua replacedDefaults[1]: pre-v2 profiles
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("InFlightAnchors", fitter)
end

Shared.Start("InFlight", bridge, fitter)
