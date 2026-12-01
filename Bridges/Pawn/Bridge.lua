-- Pawn bridge (built into Offhand).
-- Pawn's own windows sit on UIParent's centre. With Offhand, UIParent spans every monitor, so that
-- spot is the seam between monitors instead of the game monitor:
-- - the main window PawnUIFrame (PawnUI.xml: CENTER -> UIParent CENTER), opened by /pawn, the
--   character sheet button, and two seconds after login when Pawn finds an incompatible addon
--   (Pawn.lua),
-- - the copy and paste dialogs PawnUIStringDialogSingleLine and PawnUIStringDialogMultiLine
--   (PawnUI.xml, both from PawnUIDialogTemplate: CENTER -> UIParent CENTER), used to import and
--   export scales.
-- This file moves each of them to the centre of the game rectangle while it still sits at Pawn's
-- default (or where this file last put it). Pawn saves no window position of its own.
-- A window the player dragged is left alone. Everything else Pawn shows hangs off Blizzard frames
-- (the character sheet, inspect and socketing buttons, the group loot advisors, the tooltip icon),
-- its options page lives in Blizzard's Settings panel, and "/pawn tooltip" reuses ItemRefTooltip
-- where it already is; none of that is handled here.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Pawn") then return end

local fitter = Shared.NewAnchorFitter({
    PawnUIFrame = { "CENTER", "CENTER", 0, 0 },                     -- PawnUI.xml
    PawnUIStringDialogSingleLine = { "CENTER", "CENTER", 0, 0 },    -- PawnUI.xml (PawnUIDialogTemplate)
    PawnUIStringDialogMultiLine = { "CENTER", "CENTER", 0, 0 },     -- PawnUI.xml (PawnUIDialogTemplate)
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("PawnAnchors", fitter)
end

if Shared.Register("Pawn", bridge, fitter) then bridge:Refresh("load") end
