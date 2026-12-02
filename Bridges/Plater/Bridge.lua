-- Plater bridge (built into Offhand).
-- Plater draws its nameplates on Blizzard's nameplate frames, and its personal resource bar
-- (Plater_Resources.lua) is parented to a nameplate too, so they follow the game world. A few of
-- its own windows sit on UIParent at fixed spots instead: the "exporting profile" alert
-- (Plater_OptionsPanel.lua) and the performance profiling result panel (Plater_Profiling.lua) at
-- UIParent's centre, and the colour palette (Plater_ColorFrame.lua) at UIParent's top left corner.
-- With Offhand, UIParent spans every monitor, so the centre is the seam between monitors and the
-- top left corner is on the leftmost monitor even when the game is on another one.
-- This file moves each of those frames to the same spot of the game rectangle while it is still at
-- Plater's default (or where this file last put it). A panel the player dragged is left alone.
-- Plater's options window and its other dialogs are DetailsFramework panels (DF:CreateSimplePanel)
-- and are not handled here. The personal bar position guide (Plater_OptionsPanel.lua,
-- options/Plater_O_Advanced.lua) is sized from GetScreenWidth() and placed from GetScreenHeight()
-- at run time, so it is left alone too.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Plater") then return end

local fitter = Shared.NewAnchorFitter({
    PlaterExportingProfileAlert = { "CENTER", "CENTER", 0, 0 },             -- Plater_OptionsPanel.lua
    PlaterPerformanceProfilingResultPanel = { "CENTER", "CENTER", 0, 0 },   -- Plater_Profiling.lua
    PlaterColorPreview = { "TOPLEFT", "TOPLEFT", 0, 0 },                    -- Plater_ColorFrame.lua
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("PlaterAnchors", fitter)
end

if Shared.Register("Plater", bridge, fitter) then bridge:Refresh("load") end
