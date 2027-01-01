-- Polestar bridge (built into Offhand).
-- Polestar parents its windows to its own full-screen layer, PolestarUIParent (Core/Init.lua), but
-- anchors each one with a single point on UIParent itself. With Offhand, UIParent spans every monitor,
-- so the centred windows open on the seam between monitors and the corner ones on the far monitor:
-- the guide window PolestarGuideFrame (UI/GuideFrameWindow.lua GF.ApplyPosition: TOPRIGHT -inset,-240
-- until dragged into ui.pos, where the inset is 64, or more when the right-hand action bars are wider;
-- set again after action bar changes), the waypoint arrow PolestarNavArrow (Nav/Arrow.lua: TOP 0,-140),
-- the floating launcher, the compact trackers (Maps/Maps.lua CompactFrame defaults), the settings and
-- guide picker shells (Theme/Widgets.lua W.Shell: CENTER 0,20), the modal box, the toast line, and a
-- dozen dialogs, among them the "Go to", marks and upgrades windows, the Atlas layout's Quick settings
-- panel PolestarQuickPanel_atlas (UI/QuickSettings.lua: CENTER 0,40 on every open; the id comes from
-- Polestar_Skins' Atlas layout), the ground trail intro (Polestar_GroundTrail/Intro.lua), and the
-- group finder's panel and party box (GroupFinder/UI/Panel.lua: CENTER 260,60 on every placement
-- while no guide window is beside it; GroupFinder/UI/PartyBox.lua: TOP 0,-140).
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- Polestar's default (or where this file last put it). Polestar saves a spot only when the player
-- drags a frame or places it with its Move frames mode, so a saved spot is left alone.
-- The travel button under the arrow (Nav/Prompts.lua) works its spot out from the arrow's anchor, so it
-- follows the moved arrow by itself.
-- Left alone on purpose: frames Polestar animates from a remembered anchor (Anim.Anchor: the guide end
-- card, the toasts, the transport banner, the "While you're here" card), frames whose spot is worked
-- out from UIParent's size (the report window, the Move frames overlay), the guide window's ui.growUp
-- spot (BOTTOMRIGHT), the secure quest button set (QoL/Buttons.lua, an unnamed protected holder), the
-- drowning edge glow, the modal scrim and the Quick settings panel's click-to-close shade (full-screen,
-- QoL/Breath.lua, Theme/Widgets.lua, UI/QuickSettings.lua), the group finder panel's spot beside the
-- guide window (made absolute), the gamepad input catchers, and tooltip sides picked from half of
-- UIParent (UI/GuideFrame.lua, UI/ClassToast.lua). The ground trail canvas fills WorldFrame
-- (Polestar_GroundTrail/Render.lua), so it needs nothing here.
-- Read against Polestar 0.5.1 (fitzforge/polestar faf271e).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Polestar") then return end

-- UI/GuideFrameWindow.lua GF.ApplyPosition: 64 from the right edge, or 5 past the right-hand action
-- bars (EditModeUtil:GetRightActionBarWidth, in the window's own units) when they are wider.
local function guideInset(frame)
    local util, scale = _G.EditModeUtil, frame:GetScale()
    local width = type(util) == "table" and type(util.GetRightActionBarWidth) == "function"
        and util:GetRightActionBarWidth()
    if type(width) == "number" and width > 0 and type(scale) == "number" and scale > 0 then
        return math.max(64, (width + 5) / scale)
    end
    return 64
end

local fitter = Shared.NewAnchorFitter({
    PolestarGuideFrame = { "TOPRIGHT", "TOPRIGHT", -64, -240, refit = true,  -- UI/GuideFrameWindow.lua ApplyPosition
        default = function(frame) return -guideInset(frame), -240 end },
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
    PolestarQuickSettings = { "CENTER", "CENTER", 0, 0 },                   -- UI/QuickSettings.lua
    PolestarRouteChoice = { "CENTER", "CENTER", 0, 40 },                    -- UI/RouteChoice.lua
    PolestarWelcome = { "CENTER", "CENTER", 0, 0 },                         -- UI/Welcome.lua
    PolestarWhatsNew = { "CENTER", "CENTER", 0, 0 },                        -- UI/WhatsNew.lua
    PolestarMark = { "TOP", "TOP", 0, -120 },                               -- UI/Report.lua
    PolestarLootNeeds = { "TOP", "TOP", 0, -160 },                          -- UI/PartyLoot.lua
    PolestarRecorderPanel = { "CENTER", "CENTER", 300, 80 },                -- Polestar_Recorder/Panel.lua
    PolestarGoTo = { "CENTER", "CENTER", 0, 120 },                          -- UI/GoTo.lua
    PolestarMarks = { "CENTER", "CENTER", 0, 120 },                         -- UI/Marks.lua
    PolestarUpgrades = { "CENTER", "CENTER", 0, 20 },                       -- UI/Upgrades.lua
    PolestarQuickPanel_atlas = { "CENTER", "CENTER", 0, 40, refit = true }, -- UI/QuickSettings.lua, Polestar_Skins Atlas
    PolestarTrailIntro = { "CENTER", "CENTER", 0, 0 },                      -- Polestar_GroundTrail/Intro.lua
    PSGroupFinderPanel = { "CENTER", "CENTER", 260, 60, refit = true },     -- GroupFinder/UI/Panel.lua
    PSGroupFinderPartyBox = { "TOP", "TOP", 0, -140 },                      -- GroupFinder/UI/PartyBox.lua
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

Shared.Start("Polestar", bridge, fitter)
