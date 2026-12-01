-- Simulationcraft bridge (built into Offhand).
-- Simulationcraft shows its export string in one window, SimcFrame (core.lua), created the first
-- time /simc runs and placed from its profile, whose factory default is CENTER -> UIParent CENTER
-- 0,0 (core.lua OnInitialize). With Offhand, UIParent spans every monitor, so that spot is the
-- seam between monitors instead of the game monitor.
-- This file moves the window to the centre of the game rectangle while it still sits at that
-- default (or where this file last put it).
-- Simulationcraft saves the window's first anchor into its profile on every mouse up over the
-- window (core.lua), a plain click included, so a window clicked while this file holds it comes
-- back at the next login at the moved offsets. That saved spot is no longer the default and is
-- left alone, as is a window the player dragged. The minimap button is LibDBIcon's and is not
-- handled here.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Simulationcraft") then return end

local fitter = Shared.NewAnchorFitter({
    SimcFrame = { "CENTER", "CENTER", 0, 0 },    -- core.lua (profile.frame defaults)
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("SimulationcraftAnchors", fitter)
end

if Shared.Register("Simulationcraft", bridge, fitter) then bridge:Refresh("load") end
