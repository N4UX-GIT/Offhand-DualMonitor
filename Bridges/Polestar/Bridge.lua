-- Polestar bridge (built into Offhand).
-- Polestar parents its windows to its own full-screen layer, PolestarUIParent (Core/Init.lua), but
-- anchors each one with a single point on UIParent itself. With Offhand, UIParent spans every monitor,
-- so the centred windows open on the seam between monitors and the corner ones on the far monitor:
-- the guide window PolestarGuideFrame (UI/GuideFrameWindow.lua: TOPRIGHT -64,-240 until dragged into
-- ui.pos), the waypoint arrow PolestarNavArrow (Nav/Arrow.lua: TOP 0,-140), the floating launcher, the
-- compact trackers (Maps/Maps.lua CompactFrame defaults), the settings and guide picker shells
-- (Theme/Widgets.lua W.Shell: CENTER 0,20), the modal box, the toast line, and a dozen dialogs.
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- Polestar's default (or where this file last put it). Polestar saves a spot only when the player
-- drags a frame or places it with its Move frames mode, so a saved spot is left alone.
-- The travel button under the arrow (Nav/Prompts.lua) works its spot out from the arrow's anchor, so it
-- follows the moved arrow by itself.
-- Left alone on purpose: frames Polestar animates from a remembered anchor (Anim.Anchor: the guide end
-- card, the toasts, the transport banner, the "While you're here" card), frames whose spot is worked
-- out from UIParent's size (the report window, GearScales' resize, the Move frames overlay), the secure
-- quest button set (QoL/Buttons.lua, an unnamed protected holder), the drowning edge glow and the modal
-- scrim (full-screen, QoL/Breath.lua and Theme/Widgets.lua), the gamepad input catchers, and tooltip
-- sides picked from half of UIParent (UI/GuideFrame.lua, UI/ClassToast.lua).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Polestar") then return end

local fitter = Shared.NewAnchorFitter({
    PolestarGuideFrame = { "TOPRIGHT", "TOPRIGHT", -64, -240 },             -- UI/GuideFrameWindow.lua
    PolestarNavArrow = { "TOP", "TOP", 0, -140 },                           -- Nav/Arrow.lua
    PolestarLauncher = { "CENTER", "TOPRIGHT", -440, -256 },                -- UI/Launcher.lua
    PolestarFlightTimer = { "TOP", "TOP", 0, -140 },                        -- Maps/FlightTimer.lua, Maps/Maps.lua
    PolestarInstanceTracker = { "TOPRIGHT", "TOPRIGHT", -220, -220 },       -- Maps/Instances.lua, Maps/Maps.lua
    PolestarDungeonTracker = { "TOPRIGHT", "TOPRIGHT", -220, -290 },        -- UI/DungeonTracker.lua, Maps/Maps.lua
    PolestarPartyPanel = { "TOPLEFT", "TOPLEFT", 280, -220 },               -- UI/PartyPanel.lua, Maps/Maps.lua
    PolestarOptions = { "CENTER", "CENTER", 0, 20 },                        -- Polestar_Options/UI/Options.lua, Theme/Widgets.lua
    PolestarPicker = { "CENTER", "CENTER", 0, 20 },                         -- UI/Picker.lua, Theme/Widgets.lua
    PolestarToastLine = { "TOP", "TOP", 0, -72 },                           -- UI/Toasts.lua
    PolestarAuctionBuys = { "CENTER", "CENTER", 0, 120 },                   -- UI/AuctionBuys.lua
    PolestarCommandBox = { "CENTER", "CENTER", 0, 120 },                    -- UI/CommandBox.lua
    PolestarCopy = { "CENTER", "CENTER", 0, 120 },                          -- UI/Copy.lua
    PolestarQuestRoom = { "CENTER", "CENTER", 0, 120 },                     -- UI/QuestRoom.lua
    PolestarAdjust = { "CENTER", "CENTER", 0, 20 },                         -- UI/GearAdjust.lua
    PolestarScales = { "CENTER", "CENTER", 0, 20 },                         -- UI/GearScales.lua
    PolestarQuickSettings = { "CENTER", "CENTER", 0, 0 },                   -- UI/QuickSettings.lua
    PolestarRouteChoice = { "CENTER", "CENTER", 0, 40 },                    -- UI/RouteChoice.lua
    PolestarWelcome = { "CENTER", "CENTER", 0, 0 },                         -- UI/Welcome.lua
    PolestarWhatsNew = { "CENTER", "CENTER", 0, 0 },                        -- UI/WhatsNew.lua
    PolestarMark = { "TOP", "TOP", 0, -120 },                               -- UI/Report.lua
    PolestarLootNeeds = { "TOP", "TOP", 0, -160 },                          -- UI/PartyLoot.lua
    PolestarRecorderPanel = { "CENTER", "CENTER", 300, 80 },                -- Polestar_Recorder/Panel.lua
    ["PolestarModal.Box"] = { "CENTER", "CENTER", 0, 40, get = function()  -- Theme/Widgets.lua
        local modal = _G.PolestarModal
        return type(modal) == "table" and modal.Box or nil
    end },
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("PolestarAnchors", fitter)
end

if Shared.Register("Polestar", bridge, fitter) then bridge:Refresh("load") end
