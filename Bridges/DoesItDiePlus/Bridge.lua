-- DoesItDiePlus bridge (built into Offhand). The addon's folder is UsefulPlatesAndTooltips.
-- DoesItDiePlus opens its windows and dialogs on UIParent's centre, which with Offhand is the
-- seam between monitors:
-- - the settings window UsefulPlatesAndTooltipsSettings (Core/Settings.lua applyWindowPoint, /upt;
--   CENTER until the player drags it, then the dragged spot it saved),
-- - the confirmation box UsefulPlatesAndTooltipsConfirm (Core/UI.lua UI.Confirm, CENTER 0,30),
-- - the colour dialog UsefulPlatesAndTooltipsColorPicker (Core/Looks.lua openCustomColorDialog,
--   CENTER 0,30; used in Gamepad Mode or when ColorPickerFrame is missing),
-- - the learned tick viewer UsefulPlatesAndTooltipsTickViewer (Modules/DoTInfo/TickViewer.lua
--   toggleTickViewer, anchored CENTER again before every open),
-- - the preset picker UsefulPlatesAndTooltipsPresetPicker (Core/Presets.lua createPicker, CENTER
--   once at creation; opens by itself once after login, and from /upt preset and the settings).
-- The two boxes are children of a full-screen click catcher but anchored to UIParent itself.
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it).
-- Left alone: a window the player dragged, including a settings window restored from its saved
-- spot; the dim click catchers behind the confirmation box and the colour dialog (Core/UI.lua,
-- Core/Looks.lua), which fill UIParent and dismiss the box on a click anywhere; the kill icons and
-- execute icon on the target frame (Modules/DoTInfo, Modules/CastPrediction); the Hunter range
-- HUD in screen mode (Modules/HunterRangeFinder/HunterRangeFinder.lua) and the frame picker's hint
-- label (Core/Frames.lua), both on unnamed local frames that nothing reaches; the drop-down list;
-- nameplate and unit frame widgets.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("UsefulPlatesAndTooltips") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    UsefulPlatesAndTooltipsSettings = { "CENTER", "CENTER", 0, 0 },      -- Core/Settings.lua applyWindowPoint, until dragged
    UsefulPlatesAndTooltipsConfirm = { "CENTER", "CENTER", 0, 30 },      -- Core/UI.lua UI.Confirm
    UsefulPlatesAndTooltipsColorPicker = { "CENTER", "CENTER", 0, 30 },  -- Core/Looks.lua openCustomColorDialog
    UsefulPlatesAndTooltipsTickViewer = { "CENTER", "CENTER", 0, 0 },    -- Modules/DoTInfo/TickViewer.lua toggleTickViewer, re-anchored before every Show
    UsefulPlatesAndTooltipsPresetPicker = { "CENTER", "CENTER", 0, 0 },  -- Core/Presets.lua createPicker; opens once by itself after login
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("DoesItDiePlusAnchors", fitter)
end

Shared.Start("DoesItDiePlus", bridge, fitter, { "UsefulPlatesAndTooltips" })
