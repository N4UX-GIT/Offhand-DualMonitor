-- Cooldown Manager Centered bridge (built into Offhand).
-- Cooldown Manager Centered restyles Blizzard's cooldown viewers, which Edit Mode places. Its own
-- custom trackers (modules/Tracker/TrackerItemViewer.lua, CMCTracker1 to CMCTracker10) and custom
-- buff containers (modules/Buffs/BuffContainerViewer.lua, CMCBuffContainer1 to CMCBuffContainer10)
-- are placed by core/uiCore.lua ApplyFramePosition from their saved Edit Mode spot, which out of the
-- box is CENTER -> UIParent CENTER 0,200 for a tracker and 0,-150 for a buff container. With
-- Offhand, UIParent spans every monitor, so that centre is the seam between monitors.
-- This file moves each of them to the same spot of the game rectangle while it is still at that
-- default (or where this file last put it). A tracker or container the player dragged in Edit Mode,
-- or tied to another frame with Cooldown Manager Centered's anchoring, is left alone; a tracker
-- holding secure buttons is only moved out of combat. Its options window
-- (WilduSettingsLib-1.0_Frame.lua) is a library window and is not handled here, and neither is its
-- aura tracking sensor, an invisible container set to UIParent's full size (modules/auraTracking.lua).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("CooldownManagerCentered") then return end

local COUNT = 10                     -- core/config.lua MAX_TRACKERS; modules/Buffs/BuffData.lua MAX_CONTAINERS
local spots = {}
for i = 1, COUNT do
    spots["CMCTracker" .. i] = { "CENTER", "CENTER", 0, 200 }          -- TrackerItemViewer.lua TRACKER_FRAME_DEFAULT_CONFIG
    spots["CMCBuffContainer" .. i] = { "CENTER", "CENTER", 0, -150 }   -- BuffContainerViewer.lua DEFAULT_CONFIG
end

local fitter = Shared.NewAnchorFitter(spots)
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("CooldownManagerCenteredAnchors", fitter)
end

if Shared.Register("CooldownManagerCentered", bridge, fitter) then bridge:Refresh("load") end
