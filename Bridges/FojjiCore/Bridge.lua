-- FojjiCore bridge (built into Offhand).
-- FojjiCore and its module folders open their windows, notices and bars with one anchor on
-- UIParent's centre, top, top-left, left or right edge. With Offhand, UIParent spans every monitor,
-- so those spots land on the seam between monitors (centre, top) or on another monitor (left and
-- right edges) instead of the game monitor.
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- FojjiCore's default (or where this file last put it): the options window (Options.lua), the look
-- picker (Options.lua), the loot notice and fishing log (QoL.lua), the party helper (Vendor.lua),
-- the version check (VersionCheck.lua), the copy and news boxes (UIKit.lua), the mover bar
-- (Movers.lua), the Onyxia and Might of Stormwind buff bars (Forever/Timers.lua layout, the second
-- bar stacked one bar height above the first), and, when their modules are loaded, the
-- battleground log, the raid assignment window, toast and import box, the group rename box, the
-- layout bar, the ready check window (FojjiCore_RaidTools/ReadyCheckUI.lua), the Drakefire Amulet
-- prompt (RaidLead.lua), the loot post box (RaidLoot.lua, when it does not sit above the loot
-- window), the raid and personal note windows (RaidNoteWindow.lua), the chess challenge, the
-- professions window and the tracked items list (FojjiCore_Professions/Tracker.lua). The news
-- box's own SetPoint is post-hooked too: UIKit.lua W.NewsBox writes CENTER 0,120 and snaps it to a
-- whole pixel before it shows, so it is fitted as soon as the anchor is written. A window the
-- player dragged no longer matches and is left alone.
-- Not handled here: "/fc position reset" (UIKit.lua ResetWindows) centres every window on
-- UIParent and saves that seam spot; the mover grid and guides fill UIParent (Movers.lua) and the
-- mover saves spots as offsets from UIParent's centre; the raid-pack layout editor's alignment
-- grid (unnamed, FojjiCore_RaidTools/RaidPacksLayout.lua buildGrid) fills UIParent; click catchers fill UIParent
-- (OptionsMenu.lua and the modules, AssignmentsUI.lua, FojjiCore_DungeonJournal/SkyPage.lua); the
-- colour picker opens at the cursor; the raid button (FojjiCore_RaidTools/RaidButton.lua, TOP 0,-14)
-- and the marker strip FojjiCore places beside it (RaidMarkers.lua); the Games module's spectator
-- notice (unnamed, FojjiCore_Games/GamesUI.lua, RIGHT -24,0).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("FojjiCore") then return end

-- Forever/Timers.lua layout: CENTER 384,84 in the bar's own units (scale 1.2); while both bars run,
-- the one shown second is stacked one bar height above the first.
local function BuffBar()
    return { "CENTER", "CENTER", 384, 84,
        also = { { "CENTER", "CENTER", default = function(frame) return 384, 84 + frame:GetHeight() end } } }
end

-- frame name -> { point, relativePoint, x, y }: FojjiCore's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    FojjiCoreOptionsFrame = { "CENTER", "CENTER", 0, 0 },           -- Options.lua
    FojjiCoreLookPicker = { "CENTER", "CENTER", 0, 40 },            -- Options.lua
    FojjiCoreLootNotice = { "TOP", "TOP", 0, -150 },                -- QoL.lua
    FojjiCoreFishingLog = { "RIGHT", "RIGHT", -260, 60 },           -- QoL.lua, until fishLogPos is saved
    FojjiCorePartyHelper = { "CENTER", "CENTER", 0, -180 },         -- Vendor.lua, until partyHelperPos is saved
    FojjiCoreVersionCheck = { "CENTER", "CENTER", 0, 40 },          -- VersionCheck.lua
    FojjiCoreCopyBox = { "CENTER", "CENTER", 0, 60 },               -- UIKit.lua, re-anchored on every open
    FojjiCoreNewsBox = { "CENTER", "CENTER", 0, 120, refit = true }, -- UIKit.lua W.NewsBox, re-anchored and snapped on every open
    FojjiCoreMoversBar = { "TOP", "TOP", 0, -90 },                  -- Movers.lua
    FojjiCoreOnyxiaBar = BuffBar(),                                 -- Forever/Timers.lua, until onyxiaBar is saved
    FojjiCoreMightBar = BuffBar(),                                  -- Forever/Timers.lua, until onyxiaBar is saved
    FojjiCoreBattlegroundLog = { "CENTER", "CENTER", 0, 40 },       -- FojjiCore_Battlegrounds/Log.lua
    FojjiCoreAssignments = { "CENTER", "CENTER", 0, 0 },            -- FojjiCore_RaidTools/AssignmentsUI.lua, until saved
    FojjiCoreAssignImport = { "CENTER", "CENTER", 0, 80 },          -- FojjiCore_RaidTools/AssignmentsUI.lua
    FojjiCoreAssignToast = { "TOP", "TOP", 0, -120 },               -- FojjiCore_RaidTools/Assignments.lua
    FojjiCoreGroupRename = { "CENTER", "CENTER", 0, 120 },          -- FojjiCore_RaidTools/GroupSetups.lua
    FojjiCoreLayoutBar = { "TOPLEFT", "TOPLEFT", 24, -24 },         -- FojjiCore_RaidTools/RaidPacksLayout.lua
    FojjiCoreReadyCheck = { "TOP", "TOP", 0, -140 },                -- FojjiCore_RaidTools/ReadyCheckUI.lua, until saved
    FojjiCoreNeckAsk = { "TOP", "TOP", 0, -150 },                   -- FojjiCore_RaidTools/RaidLead.lua
    FojjiCoreLootPost = { "TOP", "TOP", 0, -210 },                  -- FojjiCore_RaidTools/RaidLoot.lua, re-anchored on every show
    FojjiCoreRaidNote = { "LEFT", "LEFT", 24, 90 },                 -- FojjiCore_RaidTools/RaidNoteWindow.lua, until pos is saved
    FojjiCoreRaidNotePersonal = { "LEFT", "LEFT", 24, -80 },        -- FojjiCore_RaidTools/RaidNoteWindow.lua, until ppos is saved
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
Shared.Start("FojjiCore", bridge, fitter, MODULES)
