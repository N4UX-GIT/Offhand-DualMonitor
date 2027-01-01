-- Kiwi Farm bridge (built into Offhand).
-- Kiwi Farm shows its stats window KiwiFarm at login with its top-left corner on UIParent's
-- centre, which with Offhand is the seam between monitors (KiwiFarm.lua RestorePosition:
-- framePos anchor on UIParent's CENTER, default framePos TOPLEFT 0,0; re-applied by the login
-- setup, after a drag, after an anchor change and by /kfarm resetpos).
-- This file moves it to the same spot of the game rectangle while it still sits at the
-- addon's default (or where this file last put it).
-- Left alone: a window the player dragged or gave another anchor corner (KiwiFarm.lua
-- SavePosition, run only from OnDragStop and the menu's anchor change, stores non-zero
-- offsets from UIParent's centre); the window as a Details plugin (reparented to the plugin
-- frame with SetAllPoints); the dropdown menu, the StaticPopup and the minimap button.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("KiwiFarm") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    KiwiFarm = { "TOPLEFT", "CENTER", 0, 0, refit = true },   -- KiwiFarm.lua RestorePosition, default framePos
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("KiwiFarmAnchors", fitter)
end

Shared.Start("KiwiFarm", bridge, fitter)
