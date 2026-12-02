-- Speedy AutoLoot bridge (built into Offhand).
-- Speedy AutoLoot's loot display (the feed of looted items, money and
-- currency) hangs below a small movable anchor, SpeedyAutoLoot_LootDisplayAnchor
-- (LootDisplay.lua). At load it places that anchor from its saved point, whose
-- factory default is CENTER -> UIParent CENTER 400,260. With Offhand spanning
-- UIParent across monitors, that spot is measured from the seam between them,
-- so the feed shows up near the seam or on the wrong monitor.
-- This file moves the anchor to the same spot of the game rectangle while it
-- still sits at Speedy AutoLoot's default (or where this file last put it); the
-- feed follows it. Speedy AutoLoot saves the anchor's point only when the
-- player drags it in its move mode, so an untouched anchor keeps the default in
-- the saved data and a dragged one is left alone.
-- Speedy AutoLoot also re-anchors the Blizzard loot window on every loot
-- (SpeedyAutoLoot.lua AutoLoot:AnchorLootFrame): without loot under the mouse
-- and without an Edit Mode loot window it puts LootFrame at TOPLEFT ->
-- UIParent TOPLEFT 20,-125, the top left corner of the whole span. That spot
-- is a fitter spot with refit, so a loot window there follows the game
-- rectangle at once each time Speedy AutoLoot sets it again. Left alone: a
-- loot window anywhere else (under the mouse, the Edit Mode position, or
-- where the player put it). Offhand core does not position LootFrame.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("SpeedyAutoLoot") then return end

-- frame name -> { point, relativePoint, x, y }: Speedy AutoLoot's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    SpeedyAutoLoot_LootDisplayAnchor = { "CENTER", "CENTER", 400, 260 },   -- LootDisplay.lua ADDON_LOADED uiPoint default
    LootFrame = { "TOPLEFT", "TOPLEFT", 20, -125, refit = true },           -- SpeedyAutoLoot.lua AutoLoot:AnchorLootFrame
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("SpeedyAutoLootAnchors", fitter)
end

if Shared.Register("SpeedyAutoLoot", bridge, fitter) then bridge:Refresh("load") end
