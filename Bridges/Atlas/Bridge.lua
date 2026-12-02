-- Atlas bridge (built into Offhand).
-- Atlas opens its map windows AtlasFrame, AtlasFrameLarge and AtlasFrameSmall (Core/UI.lua)
-- at UIParent's top-left corner, 104 below the top. With Offhand, UIParent spans every monitor,
-- so when the game monitor is not the leftmost one those windows open on another monitor. Its
-- map pack guide AtlasMapPackGuideFrame (Modules/StaticPopup.lua) opens on UIParent's centre,
-- which is the seam between monitors.
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- Atlas's default (or where this file last put it). When the game monitor is the leftmost one,
-- the map windows already sit on it and nothing moves.
-- Left alone: a window the player dragged (Atlas saves no spot itself), the map module's
-- frames parented to AtlasFrame, the AceConfigDialog options window (Core/Config.lua), the
-- minimap button (LibDBIcon) and Atlas's StaticPopup dialogs, which Offhand core handles.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Atlas") then return end

-- frame name -> { point, relativePoint, x, y }: Atlas's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    AtlasFrame = { "TOPLEFT", "TOPLEFT", 0, -104 },               -- Core/UI.lua CreateAtlasFrame
    AtlasFrameLarge = { "TOPLEFT", "TOPLEFT", 0, -104 },          -- Core/UI.lua CreateAtlasFrameLarge
    AtlasFrameSmall = { "TOPLEFT", "TOPLEFT", 0, -104 },          -- Core/UI.lua CreateAtlasFrameSmall
    AtlasMapPackGuideFrame = { "CENTER", "CENTER", 0, 0 },        -- Modules/StaticPopup.lua ShowAtlasMapPackGuide
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("AtlasAnchors", fitter)
end

if Shared.Register("Atlas", bridge, fitter) then bridge:Refresh("load") end
