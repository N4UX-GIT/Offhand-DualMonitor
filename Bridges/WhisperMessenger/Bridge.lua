-- Whisper Messenger bridge (built into Offhand).
-- Whisper Messenger names its frames through its own factory and places them on UIParent's
-- centre, which with Offhand is the seam between monitors:
-- - the floating button WhisperMessengerToggleIcon (UI/ToggleIcon/ToggleIcon.lua: CENTER at the
--   saved icon spot, 0,0 by default in Persistence/Schema.lua). In the default compact layout
--   the window opens on it (UI/MessengerWindow/MessengerWindow/CompactDockFlow.lua) and the
--   incoming whisper preview hangs off it.
-- - the window WhisperMessengerWindow (UI/MessengerWindow/ChromeBuilder.lua: CENTER at the saved
--   window state, 0,0 by default in Persistence/Schema.lua; WindowGeometry.lua applyState) and,
--   after "reset position" in the compact layout, its corner spot TOPLEFT on UIParent's CENTER
--   at -180,320 (UI/MessengerWindow/MessengerWindow/CompactDock.lua CompactDock.Center: half of
--   COMPACT_WINDOW_WIDTH 360 and COMPACT_WINDOW_HEIGHT 640, UI/Theme/Layout.lua).
-- - the export panel WhisperMessengerExportPanel (UI/ContactsList/ExportPanel.lua: CENTER 0,0)
--   and the two-field dialog WhisperMessengerTwoFieldDialog (UI/Shared/TwoFieldDialog.lua:
--   CENTER 0,120).
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it).
-- The classic window (compact layout off) stores its current anchor on a resize, a contacts pane
-- resize, a rail collapse and a drag (UI/Helpers/Base.lua captureFramePosition, through
-- Core/Bootstrap/WindowRuntime/WindowCallbacks.lua onPositionChanged and PositionSlots.lua), in
-- WhisperMessengerCharacterDB.window, or WhisperMessengerDB.sharedWindow with "share position" on.
-- For a window this file moved, those are its offsets, not the player's; while it still holds
-- the window and the stored offsets are exactly the ones it gave, this file writes the default
-- 0,0 back.
-- Left alone: a button or window the player dragged; the compact window's saved spot (absolute,
-- from its edges: CompactDock.lua CompactDock.CapturePosition); the button while it rides on the
-- window (UI/ToggleIcon/IconRide.lua: anchored to the window, back to the spot it had after);
-- menus and pickers (opened beside their control); StaticPopup prompts; the detached preview
-- holder (unnamed, opt-in: Core/Bootstrap/WindowRuntime/DetachedPreviewRuntime.lua); the
-- invisible secure helper buttons and the minimap button.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("WhisperMessenger") then return end

-- The classic window's saved state (Core/Bootstrap/WindowRuntime/PositionSlots.lua): the account
-- copy with "share position" on, else this character's. nil in the compact layout
-- (Core/Bootstrap/WindowRuntime/WindowBuilder.lua: compactLayout ~= false), whose spot is
-- absolute and not touched, and for any anchor other than CENTER on CENTER.
local function classicState()
    local account, character = _G.WhisperMessengerDB, _G.WhisperMessengerCharacterDB
    if type(account) ~= "table" or type(character) ~= "table" then return nil end
    local settings = account.settings
    if type(settings) ~= "table" or settings.compactLayout ~= false then return nil end
    local state
    if settings.shareWidgetPosition == true then state = account.sharedWindow else state = character.window end
    if type(state) ~= "table" then return nil end
    if state.anchorPoint ~= "CENTER" or (state.relativePoint or state.anchorPoint) ~= "CENTER" then return nil end
    return state
end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    WhisperMessengerToggleIcon = { "CENTER", "CENTER", 0, 0 },          -- UI/ToggleIcon/ToggleIcon.lua (Persistence/Schema.lua icon)
    WhisperMessengerWindow = { "CENTER", "CENTER", 0, 0,                -- UI/MessengerWindow/ChromeBuilder.lua, WindowGeometry.lua applyState
        saved = {
            read = function()
                local state = classicState()
                if state and type(state.x) == "number" and type(state.y) == "number" then return state.x, state.y end
            end,
            write = function(x, y)
                local state = classicState()
                if state then state.x, state.y = x, y end
            end,
        } },
    WhisperMessengerExportPanel = { "CENTER", "CENTER", 0, 0 },         -- UI/ContactsList/ExportPanel.lua
    WhisperMessengerTwoFieldDialog = { "CENTER", "CENTER", 0, 120 },    -- UI/Shared/TwoFieldDialog.lua
})

-- CompactDock.Center puts the same window at its corner spot. A second fitter, so each fitter
-- remembers its own spot for the same window.
local resetFitter = Shared.NewAnchorFitter({
    ["WhisperMessengerWindow compact reset"] = { "TOPLEFT", "CENTER", -180, 320,   -- UI/MessengerWindow/MessengerWindow/CompactDock.lua
        get = function() return _G.WhisperMessengerWindow end },
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
    resetFitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("WhisperMessengerAnchors", fitter) .. " " .. Shared.Describe("WhisperMessengerResets", resetFitter)
end

if Shared.Register("WhisperMessenger", bridge, fitter) then bridge:Refresh("load") end
