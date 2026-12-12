-- ForeverThreat bridge (built into Offhand).
-- ForeverThreat opens its two windows on UIParent's centre, which with Offhand is the seam
-- between monitors or (the meter, 250 right of centre) the inner edge of the far monitor:
-- - the threat meter ForeverThreatFrame (Core.lua frame construction: CENTER 250,-50; at
--   ADDON_LOADED Core.lua anchors it again from ForeverThreatDB.point, relativePoint, x, y,
--   which a first run seeds with that same CENTER 250,-50 and only the meter's OnDragStop
--   rewrites),
-- - the error and debug dump window ForeverThreatErrorFrame (Core.lua: CENTER 0,0, movable,
--   never saved).
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it). A meter the bridge moved is never
-- written to ForeverThreatDB, since the addon saves only on a drag.
-- Left alone: a meter the player dragged (restored from ForeverThreatDB at another spot), a
-- dragged dump window, the bars (children of the meter) and the Blizzard options category.
-- Read from github.com/foxfair/forever-threat-meter, whose author differs from the CurseForge
-- project's; the bridge only acts on frames with exactly these names and default anchors.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("ForeverThreat") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    ForeverThreatFrame = { "CENTER", "CENTER", 250, -50 },       -- Core.lua frame construction, ADDON_LOADED
    ForeverThreatErrorFrame = { "CENTER", "CENTER", 0, 0 },      -- Core.lua error dump window
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("ForeverThreatAnchors", fitter)
end

if Shared.Register("ForeverThreat", bridge, fitter) then bridge:Refresh("load") end
