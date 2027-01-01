-- GoldScout bridge (built into Offhand).
-- GoldScout opens its hunt panel GoldScoutHuntPanel (the tracker shown while a hunt is active)
-- on UIParent's top centre, which with Offhand is the seam between monitors (Hunt.lua
-- CreatePanel: TOP 0,-150 unless GoldScoutDB.settings.huntPanelPos is set, anchored once).
-- This file moves it to the same spot of the game rectangle while it still sits at the
-- addon's default (or where this file last put it).
-- Left alone: a panel the player dragged (Hunt.lua OnDragStop saves its point pair to
-- huntPanelPos, restored at creation; nothing is saved on hide or logout); the main window,
-- the mob drops window and the export window (CENTER 0,0 in UISpecialFrames, re-centred by
-- core; the main window docked beside AuctionHouseFrame follows that frame); nameplate
-- markers, the world map overlay, the minimap button and the settings page.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("GoldScout") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    GoldScoutHuntPanel = { "TOP", "TOP", 0, -150 },   -- Hunt.lua CreatePanel
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("GoldScoutAnchors", fitter)
end

Shared.Start("GoldScout", bridge, fitter)
