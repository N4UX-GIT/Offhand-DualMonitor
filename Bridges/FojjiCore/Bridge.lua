-- FojjiCore bridge (built into Offhand).
-- FojjiCore and its module folders open their windows, notices and bars with one anchor on
-- UIParent's centre, top, top-left or right edge. With Offhand, UIParent spans every monitor, so
-- those spots land on the seam between monitors (centre, top) or on another monitor (left and
-- right edges) instead of the game monitor.
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- FojjiCore's default (or where this file last put it): the options window (Options.lua), the look
-- picker (Options.lua), the loot notice and fishing log (QoL.lua), the party helper (Vendor.lua),
-- the version check (VersionCheck.lua), the copy and news boxes (UIKit.lua), the mover bar
-- (Movers.lua), and, when their modules are loaded, the battleground log, the raid assignment
-- window, toast and import box, the group rename box, the layout bar, the chess challenge,
-- the professions window and the tracked items list (FojjiCore_Professions/Tracker.lua). A window
-- the player dragged no longer matches and is left alone.
-- Not handled here: "/fc position reset" (UIKit.lua ResetWindows) centres every window on
-- UIParent and saves that seam spot; the mover grid and guides fill UIParent (Movers.lua) and the
-- mover saves spots as offsets from UIParent's centre; the raid-pack layout editor's alignment
-- grid (unnamed, FojjiCore_RaidTools/RaidPacksLayout.lua buildGrid) fills UIParent; click catchers fill UIParent
-- (OptionsMenu.lua and the modules); the colour picker opens at the cursor.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("FojjiCore") then return end

-- frame name -> { point, relativePoint, x, y }: FojjiCore's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    FojjiCoreOptionsFrame = { "CENTER", "CENTER", 0, 0 },           -- Options.lua
    FojjiCoreLookPicker = { "CENTER", "CENTER", 0, 40 },            -- Options.lua
    FojjiCoreLootNotice = { "TOP", "TOP", 0, -150 },                -- QoL.lua
    FojjiCoreFishingLog = { "RIGHT", "RIGHT", -260, 60 },           -- QoL.lua, until fishLogPos is saved
    FojjiCorePartyHelper = { "CENTER", "CENTER", 0, -180 },         -- Vendor.lua, until partyHelperPos is saved
    FojjiCoreVersionCheck = { "CENTER", "CENTER", 0, 40 },          -- VersionCheck.lua
    FojjiCoreCopyBox = { "CENTER", "CENTER", 0, 60 },               -- UIKit.lua, re-anchored on every open
    FojjiCoreNewsBox = { "CENTER", "CENTER", 0, 120 },              -- UIKit.lua, re-anchored on every open
    FojjiCoreMoversBar = { "TOP", "TOP", 0, -90 },                  -- Movers.lua
    FojjiCoreBattlegroundLog = { "CENTER", "CENTER", 0, 40 },       -- FojjiCore_Battlegrounds/Log.lua
    FojjiCoreAssignments = { "CENTER", "CENTER", 0, 0 },            -- FojjiCore_RaidTools/AssignmentsUI.lua, until saved
    FojjiCoreAssignImport = { "CENTER", "CENTER", 0, 80 },          -- FojjiCore_RaidTools/AssignmentsUI.lua
    FojjiCoreAssignToast = { "TOP", "TOP", 0, -120 },               -- FojjiCore_RaidTools/Assignments.lua
    FojjiCoreGroupRename = { "CENTER", "CENTER", 0, 120 },          -- FojjiCore_RaidTools/GroupSetups.lua
    FojjiCoreLayoutBar = { "TOPLEFT", "TOPLEFT", 24, -24 },         -- FojjiCore_RaidTools/RaidPacksLayout.lua
    FojjiCoreChessChallenge = { "TOP", "TOP", 0, -150 },            -- FojjiCore_Games/Chess.lua, until saved
    FojjiCoreProfessionsWindow = { "CENTER", "CENTER", 0, 0 },      -- FojjiCore_Professions/GuideUI.lua, until saved
    FojjiCoreProfTracker = { "RIGHT", "RIGHT", -260, 80 },          -- FojjiCore_Professions/Tracker.lua, until saved
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("FojjiCoreAnchors", fitter)
end

-- The module folders whose windows are in the table above.
local MODULES = { "FojjiCore_Battlegrounds", "FojjiCore_RaidTools", "FojjiCore_Games", "FojjiCore_Professions" }
if Shared.Register("FojjiCore", bridge, fitter, MODULES) then bridge:Refresh("load") end
