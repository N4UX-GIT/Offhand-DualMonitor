-- Mount Route Planner bridge (built into Offhand).
-- Mount Route Planner opens its windows with one anchor on UIParent's centre or top. With
-- Offhand, UIParent spans every monitor, so those spots are the seam between monitors:
-- - the route window (MRP_UI.lua: CENTER, never saved),
-- - the wrong-difficulty warning (MRP_UI.lua: TOP 0,-150),
-- - the nearby-source alert popup (MRP_Alert.lua: TOP 0,-80 until the player drags it, then the
--   dragged spot saved in MRP_Settings.alertPopup*, applied by Alert:ApplySavedPosition),
-- - the changelog window (MRP_Changelog.lua: CENTER, built on first use),
-- - the update sources window MRPUpdateSourcesFrame (MRP_Update.lua: CENTER, built on first use).
-- Only the last has a global name. The other four are reached through the addon's public table
-- MRP_API.Frames (MRP_API.lua), not the global MRP, which MRP.d.lua defines and the toc drops
-- at packaging.
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it). The alert popup's spot is saved only
-- by a real drag (MRP_Alert.lua OnDragStop) or as the defaults by its reset button, so a moved
-- popup is never recorded.
-- Left alone: a dragged window, an alert popup restored from a dragged saved spot; the settings
-- category frames (placed by the Settings window, MRP_Options.lua); the minimap button and the
-- minimap and world map pins (MRP_Minimap.lua, MRP_Map.lua).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("MountRoutePlanner") then return end

-- A get function for the unnamed frame MRP_API.Frames[key].
local function mrpFrame(key)
    return function()
        local api = _G.MRP_API
        local frames = type(api) == "table" and api.Frames
        local frame = type(frames) == "table" and frames[key]
        if type(frame) == "table" and type(frame.GetPoint) == "function" then return frame end
        return nil
    end
end

-- frame name (or label) -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    ["MRP_API.Frames.MainFrame"] = { "CENTER", "CENTER", 0, 0, get = mrpFrame("MainFrame") },        -- MRP_UI.lua
    ["MRP_API.Frames.WarningFrame"] = { "TOP", "TOP", 0, -150, get = mrpFrame("WarningFrame") },     -- MRP_UI.lua
    ["MRP_API.Frames.AlertFrame"] = { "TOP", "TOP", 0, -80, get = mrpFrame("AlertFrame") },          -- MRP_Alert.lua ALERT_DEFAULT_*
    ["MRP_API.Frames.ChangelogFrame"] = { "CENTER", "CENTER", 0, 0, get = mrpFrame("ChangelogFrame") }, -- MRP_Changelog.lua CreateChangelogFrame
    MRPUpdateSourcesFrame = { "CENTER", "CENTER", 0, 0 },                                            -- MRP_Update.lua createSourceFrame
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("MountRoutePlannerAnchors", fitter)
end

if Shared.Register("MountRoutePlanner", bridge, fitter) then bridge:Refresh("load") end
