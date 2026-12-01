-- MinimapButtonButton bridge (built into Offhand).
-- MinimapButtonButton gathers the minimap buttons of other addons into one small button,
-- MinimapButtonButtonButton (Logic/Main.lua). Until the player drags it, that button sits at
-- CENTER -> UIParent CENTER 0,0, and "/mbb reset" puts it back there. With Offhand, UIParent spans
-- every monitor, so that spot is the seam between monitors instead of the middle of the game monitor.
-- This file moves the button to the centre of the game rectangle while it still sits at
-- MinimapButtonButton's default (or where this file last put it). A button the player dragged
-- (MinimapButtonButton saves it with its own anchor in options.position) no longer matches and is
-- left alone. The button list hangs off the button (Layouts/Gridlayouts.lua) and follows it; the
-- collected minimap buttons are reparented into that list. The Blizzard Settings page
-- (Settings/SettingsMenu.lua) is left to Offhand's core.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("MinimapButtonButton") then return end

local fitter = Shared.NewAnchorFitter({
    MinimapButtonButtonButton = { "CENTER", "CENTER", 0, 0 },   -- Logic/Main.lua setDefaultPosition
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("MinimapButtonButtonAnchors", fitter)
end

if Shared.Register("MinimapButtonButton", bridge, fitter) then bridge:Refresh("load") end
