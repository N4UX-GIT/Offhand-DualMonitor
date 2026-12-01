-- NorthernSkyRaidTools bridge (built into Offhand).
-- Northern Sky Raid Tools opens a few of its own frames on UIParent's centre: the pace comparison
-- display NSRTPaceComparisonFrame (PaceComparison.lua, factory spot CENTER -400,400 from
-- Profiles.lua) and the timeline's reminder, rename and delete popups NSRTReminderDialogPopup,
-- NSRTRenameNotePopup and NSRTDeleteNotePopup (NorthernSkyRaidTools_UI Timeline.lua, re-anchored
-- at CENTER on every open). With Offhand, UIParent spans every monitor, so those spots land on the
-- seam between monitors. This file moves each of them to the same spot of the game rectangle while
-- it still sits at the addon's own default (or where this file last put it). A frame the player
-- dragged is left alone.
-- Left alone: the main window NSUI, the timeline and the other DetailsFramework panels (library
-- windows); NSI.NSRTFrame, an invisible frame set to SetAllPoints(UIParent) that the break timer,
-- interrupt display and encounter alerts anchor to (re-anchoring it would shift positions NSRT saves
-- from GetPoint() after a drag); the reminder texts, icons, bars and their movers, which NSRT places
-- from its profile settings and stacks at run time (Reminders.lua); the dialogs of
-- NorthernSkyRaidTools_UI UI/Components.lua (names built from setting keys); the click-away overlays
-- and the minimap button.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("NorthernSkyRaidTools") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    NSRTPaceComparisonFrame = { "CENTER", "CENTER", -400, 400 },   -- PaceComparison.lua, Profiles.lua default
    NSRTReminderDialogPopup = { "CENTER", "CENTER", 0, 0 },        -- NorthernSkyRaidTools_UI Timeline.lua
    NSRTRenameNotePopup = { "CENTER", "CENTER", 0, 0 },            -- NorthernSkyRaidTools_UI Timeline.lua
    NSRTDeleteNotePopup = { "CENTER", "CENTER", 0, 0 },            -- NorthernSkyRaidTools_UI Timeline.lua
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("NorthernSkyRaidToolsAnchors", fitter)
end

if Shared.Register("NorthernSkyRaidTools", bridge, fitter, { "NorthernSkyRaidTools_UI" }) then bridge:Refresh("load") end
