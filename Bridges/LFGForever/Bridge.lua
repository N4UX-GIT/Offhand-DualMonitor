-- LFG Forever bridge (built into Offhand).
-- LFG Forever opens its group browser, LFGForeverFrame, with one anchor on
-- UIParent's centre (UI.lua CreateUI; "/lfg reset" in Core.lua puts it back
-- there). With Offhand spanning UIParent across monitors, that centre is the
-- seam between them, so the browser opens split across two monitors.
-- This file moves the browser to the centre of the game rectangle while it
-- still sits at LFG Forever's default (or where this file last put it). The
-- browser is built on first open, so the next refresh picks it up.
-- LFG Forever saves the browser's anchor only when the player drags it
-- (UI.lua OnDragStop) and restores that saved anchor at the next login; a
-- dragged browser is left alone. The minimap button (Minimap.lua) hangs off
-- the minimap, its menus come from MenuUtil and its tooltips from GameTooltip,
-- so none of them are handled here.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("LFGForever") then return end

-- frame name -> { point, relativePoint, x, y }: LFG Forever's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    LFGForeverFrame = { "CENTER", "CENTER", 0, 0 },   -- UI.lua CreateUI, Core.lua "/lfg reset"
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("LFGForeverAnchors", fitter)
end

if Shared.Register("LFGForever", bridge, fitter) then bridge:Refresh("load") end
