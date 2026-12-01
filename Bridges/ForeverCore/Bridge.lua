-- ForeverCore bridge (built into Offhand).
-- Forever Core UI (ForeverCore and the suite addons that depend on it) opens its windows through
-- the hub's UI.Window and UI.MenuWindow (ForeverCore/ForeverHub.lua), which anchor each window
-- once to UIParent's CENTER; the setup window adds a 40 px lift (ForeverCore/Setup.lua). The hub
-- saves a window's size and scale but not its spot, so every session it opens there again. With
-- Offhand, UIParent spans every monitor, so that spot is the seam between monitors.
-- This file moves each of them to the centre of the game rectangle while it still sits at that
-- default (or where this file last put it): the settings, conflicts, transfer, profiles and setup
-- windows of ForeverCore, and, when those suite addons are loaded, the spellbook
-- (ForeverSpellbook.lua), the chat copy box (ForeverChat/Copy.lua) and the alts window
-- (ForeverAlts/Window.lua). A window the player dragged or resized no longer matches and is left
-- alone.
-- Not handled here: the HUD frames the suite places through /fmove (unit frames, cast bar, bars,
-- minimap, bags), each with its own saved spot; the /fmove grid and guides that fill UIParent and
-- snap around UIParent:GetCenter(); the hub menu's click catcher that fills UIParent.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("ForeverCore") then return end

-- frame name -> { point, relativePoint, x, y }: the hub's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    ForeverSettingsWindow = { "CENTER", "CENTER", 0, 0 },     -- ForeverCore/ForeverHub.lua UI.Window
    ForeverHubConflicts = { "CENTER", "CENTER", 0, 0 },       -- ForeverCore/ForeverHub.lua UI.Window
    ForeverCoreTransfer = { "CENTER", "CENTER", 0, 0 },       -- ForeverCore/ForeverHub.lua UI.MenuWindow
    ForeverCoreProfiles = { "CENTER", "CENTER", 0, 0 },       -- ForeverCore/ForeverHub.lua UI.MenuWindow
    ForeverSetupWindow = { "CENTER", "CENTER", 0, 40 },       -- ForeverCore/Setup.lua
    ForeverSpellbookFrame = { "CENTER", "CENTER", 0, 0 },     -- ForeverSpellbook/ForeverSpellbook.lua UI.Window
    ForeverChatCopy = { "CENTER", "CENTER", 0, 0 },           -- ForeverChat/Copy.lua UI.Window
    ForeverAltsWindow = { "CENTER", "CENTER", 0, 0 },         -- ForeverAlts/Window.lua UI.Window
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("ForeverCoreAnchors", fitter)
end

if Shared.Register("ForeverCore", bridge, fitter, { "ForeverSpellbook", "ForeverChat", "ForeverAlts" }) then bridge:Refresh("load") end
