-- ForeverDungeonJournal default anchors (built into Offhand, beside Bridge.lua).
-- Dungeon Journal opens its journal, settings, favourites, run log, export and import windows,
-- confirm boxes, toasts, the waypoint arrow and its run and quest trackers with one anchor on
-- UIParent's centre, top or top right (Core/Journal.lua, Core/Bootstrap.lua and, under Systems/,
-- CharacterExport.lua, Favourites.lua, HomeEdit.lua, LFGButton.lua, MapMarkers.lua,
-- OnyxiaAttunement.lua, ProgressTransfer.lua, QuestText.lua, RPGMode.lua, RunLogUI.lua and
-- SettingsPanel.lua). Systems/RouteReady.lua adds the route ready box
-- ForeverDungeonJournalRouteReady (CENTER 0,120 when the arrow has no place, else centred on the
-- arrow and left alone) and the route note ForeverDungeonJournalRouteNote (TOP 0,-190). The small
-- map ForeverDungeonJournalSmallMap (Systems/WorldMapOverlay.lua SmallPlace) sits at TOPRIGHT
-- -24,-250 until the player moves it, the offsets divided by its own scale. With Offhand, UIParent
-- spans every monitor, so those spots land on the seam or on the far monitor.
-- This file moves each of them to the same spot of the game rectangle while it still sits at the
-- addon's own default (or where this file last put it). Bridge.lua, the journal's window, Escape
-- and catalog bridge, is a separate registration and is not changed. A window Offhand's Addon
-- windows placement has moved is anchored TOPLEFT to BOTTOMLEFT, no longer matches its default and
-- is left alone, so the two never act on the same anchor.
-- A window the player dragged or resized, the arrow and the run and quest trackers at a saved spot,
-- and the confirm boxes and notices the addon centres on the journal or the tracker are left alone.
-- The journal's centre the addon saves in ForeverDungeonJournalDB.journalPos on a drag, a scale
-- change or a resize (Systems/Resize.lua) is not touched: once saved, the journal opens there.
-- The addon's own screen-size maths (the journal's resize limits, the quest trackers' on-screen
-- clamp, the side of the tracker hints) is not changed.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("ForeverDungeonJournal") then return end

-- A default the addon divides by the frame's own scale (the factory offsets while it has none).
local function scaled(x, y)
    return function(frame)
        local scale = frame:GetScale()
        if type(scale) ~= "number" or scale <= 0 then return x, y end
        return x / scale, y / scale
    end
end

local fitter = Shared.NewAnchorFitter({
    ForeverDungeonJournalFrame = { "CENTER", "CENTER", 0, 10 },                     -- Core/Journal.lua
    ForeverDungeonJournalNotice = { "CENTER", "CENTER", 0, 120 },                   -- Core/Bootstrap.lua
    FDJExportFrame = { "CENTER", "CENTER", 0, 0 },                                  -- Systems/CharacterExport.lua
    ForeverDungeonJournalFavourites = { "CENTER", "CENTER", -260, 20 },             -- Systems/Favourites.lua
    ForeverDungeonJournalResetUIAsk = { "TOP", "TOP", 0, -135 },                    -- Systems/HomeEdit.lua
    ForeverDungeonJournalCopyBox = { "CENTER", "CENTER", 0, 0 },                    -- Systems/LFGButton.lua
    ForeverDungeonJournalArrow = { "TOP", "TOP", 0, -150 },                         -- Systems/MapMarkers.lua
    ForeverDungeonJournalOnyxiaPopup = { "TOP", "TOP", 0, -100 },                   -- Systems/OnyxiaAttunement.lua
    FDJProgressExportFrame = { "CENTER", "CENTER", 0, 0 },                          -- Systems/ProgressTransfer.lua
    FDJProgressImportFrame = { "CENTER", "CENTER", 0, 0 },                          -- Systems/ProgressTransfer.lua
    ForeverDungeonJournalQuestTracker = { "TOPRIGHT", "TOPRIGHT", -330, -230 },     -- Systems/QuestText.lua
    ForeverDungeonJournalUnlockToast = { "CENTER", "CENTER", 0, 170 },              -- Systems/RPGMode.lua
    ForeverDungeonJournalModeChooser = { "CENTER", "CENTER", 0, 60 },               -- Systems/RPGMode.lua
    ForeverDungeonJournalRPGConfirm = { "CENTER", "CENTER", 0, 0 },                 -- Systems/RPGMode.lua
    ForeverDungeonJournalRPGDone = { "CENTER", "CENTER", 0, 0 },                    -- Systems/RPGMode.lua
    ForeverDungeonJournalRouteReady = { "CENTER", "CENTER", 0, 120 },               -- Systems/RouteReady.lua
    ForeverDungeonJournalRouteNote = { "TOP", "TOP", 0, -190 },                     -- Systems/RouteReady.lua
    ForeverDungeonJournalRunLog = { "CENTER", "CENTER", 0, 20 },                    -- Systems/RunLogUI.lua
    ForeverDungeonJournalResetAsk = { "TOP", "TOP", 0, -135 },                      -- Systems/RunLogUI.lua
    ForeverDungeonJournalTrackerClosedNotice = { "CENTER", "CENTER", 0, 0 },        -- Systems/RunLogUI.lua
    ForeverDungeonJournalRunTracker = { "TOPRIGHT", "TOPRIGHT", -260, -220 },       -- Systems/RunLogUI.lua
    ForeverDungeonJournalSettings = { "CENTER", "CENTER", 0, 40 },                  -- Systems/SettingsPanel.lua
    ForeverDungeonJournalSmallMap = { "TOPRIGHT", "TOPRIGHT", -24, -250, default = scaled(-24, -250) }, -- Systems/WorldMapOverlay.lua
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("ForeverDungeonJournalAnchors", fitter)
end

Shared.Start("ForeverDungeonJournalAnchors", bridge, fitter, { "ForeverDungeonJournal" })
