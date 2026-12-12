-- VuhDo bridge (built into Offhand).
-- With Offhand, UIParent spans every monitor. VuhDo and VuhDoOptions centre their
-- windows on UIParent (seam between monitors), put the buff watch at UIParent's
-- top-left corner (off the game monitor when the game rectangle is not the
-- leftmost or top one), and VuhDoTooltip's factory "standard" position copies
-- GameTooltip_SetDefaultAnchor: BOTTOMRIGHT -CONTAINER_OFFSET_X - 13,
-- CONTAINER_OFFSET_Y (VuhDoTooltip.lua), the far corner of the far monitor.
-- This file moves each frame to the same spot of the game rectangle while it is
-- still at VuhDo's default (or where this file last put it): the options window
-- (VuhDoNewOptionsTabbedFrame.xml, VuhDoEventHandler.lua), the colour picker,
-- share and font dialogs when they open alone (VuhDoLookAndFeel.lua,
-- VuhDoLookAndFeelStandardFont.lua), the debug output window VuhDoDebugOutputFrame
-- (VuhDoEventHandler.lua; named VuhDoProfilingFrame in 3.223 and earlier, both kept),
-- the buff watch (VuhDoDefaults.lua; secure buttons inside, so out of combat
-- only) and the tooltip (offsets read from the live globals on each refresh).
-- Left alone on purpose: dragged frames, the heal panels Vd1 to Vd10 (secure;
-- VuhDoPanelRedraw.lua writes their anchor into the profile on every redraw, so
-- a moved panel would be saved off a single screen), the buff watch's "/vd reset"
-- spot TOPLEFT 100,-100, debug test frames, LibDBIcon and dropdown menus.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("VuhDo") then return end

-- VuhDoTooltip.lua: BOTTOMRIGHT -CONTAINER_OFFSET_X - 13, CONTAINER_OFFSET_Y; the offsets are
-- filled in from the live globals before each fit.
local TOOLTIP = { "BOTTOMRIGHT", "BOTTOMRIGHT", -13, 0 }

local fitter = Shared.NewAnchorFitter({
    VuhDoNewOptionsTabbedFrame = { "CENTER", "CENTER", 0, 0 },   -- VuhDoOptions/VuhDoNewOptionsTabbedFrame.xml
    VuhDoNewColorPicker = { "CENTER", "CENTER", 0, 0 },          -- VuhDoOptions/VuhDoLookAndFeel.lua
    VuhDoLnfShareDialog = { "CENTER", "CENTER", 0, 0 },          -- VuhDoOptions/VuhDoLookAndFeel.lua
    VuhDoLnfIconTextDialog = { "CENTER", "CENTER", 0, 0 },       -- VuhDoOptions/VuhDoLookAndFeelStandardFont.lua
    VuhDoProfilingFrame = { "CENTER", "CENTER", 0, 0 },          -- VuhDoEventHandler.lua, 3.223 and earlier
    VuhDoDebugOutputFrame = { "CENTER", "CENTER", 0, 0 },        -- VuhDoEventHandler.lua, 3.225 and later
    VuhDoBuffWatchMainFrame = { "TOPLEFT", "TOPLEFT", 130, -130, get = function()   -- VuhDoDefaults.lua
        if InCombatLockdown() then return nil end                -- secure buttons inside
        return _G.VuhDoBuffWatchMainFrame
    end },
    VuhDoTooltip = TOOLTIP,                                      -- VuhDoTooltip.lua
})
local bridge = {}

local function readTooltipDefault()
    local x, y = tonumber(_G.CONTAINER_OFFSET_X), tonumber(_G.CONTAINER_OFFSET_Y)
    TOOLTIP[3], TOOLTIP[4] = -(x or 0) - 13, y or 0
end

function bridge:Refresh(reason)
    pcall(readTooltipDefault)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("VuhDoAnchors", fitter)
end

if Shared.Register("VuhDo", bridge, fitter) then bridge:Refresh("load") end
