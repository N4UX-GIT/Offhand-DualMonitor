-- ThreatClassic2 bridge (built into Offhand).
-- ThreatClassic2 places its threat meter ThreatClassic2BarFrame at UIParent's
-- top-left corner (config.lua default position TOPLEFT 50,-200, applied by
-- core.lua SetupFrame and UpdateFrame). With Offhand, UIParent spans every
-- monitor, and the game rectangle is not always the leftmost or top one, so that
-- corner can be off the game monitor. Its aggro warning flash Tc2FlashFrame
-- (core.lua FlashScreen) fills the whole UIParent with SetAllPoints, and so does
-- its texture, so under a span the red flash covers every monitor.
-- This file moves the meter to the same corner of the game rectangle while it
-- is still at ThreatClassic2's default (or where this file last put it), and
-- fits the flash frame (Shared.NewRectFitter) to the game rectangle and its
-- texture to the frame; when not spanned the flash gets ThreatClassic2's own
-- SetAllPoints(UIParent) back. The flash is made on the first warning and
-- fitted as it shows.
-- Left alone on purpose: a meter the player dragged (ThreatClassic2 saves the
-- dragged TOPLEFT offsets itself), the options (AceConfigDialog and the
-- Blizzard settings panel), the header's context menu (MenuUtil), and the
-- position sliders whose range core.lua takes from GetScreenWidth().
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("ThreatClassic2") then return end

local fitter = Shared.NewAnchorFitter({
    ThreatClassic2BarFrame = { "TOPLEFT", "TOPLEFT", 50, -200 },   -- config.lua, core.lua
})
local bridge = {}

-- core.lua FlashScreen: the warning flash and its texture fill UIParent.
local FLASH = "Tc2FlashFrame"
local rect = Shared.NewRectFitter({
    Flash = { name = FLASH, regions = { "texture" } },
}, "ThreatClassic2")

function bridge:Refresh(reason)
    fitter:Refresh()
    rect:Refresh()
end

function bridge:GetDiagnostics()
    local flash = "none"
    if type(_G[FLASH]) == "table" then flash = rect:State("Flash") == "game" and "fitted" or "default" end
    return Shared.Describe("ThreatClassic2Anchors", fitter) .. " ThreatClassic2Flash=" .. flash
        .. " ThreatClassic2FlashFits=" .. tostring(rect.fits)
end

if Shared.Register("ThreatClassic2", bridge, fitter) then bridge:Refresh("load") end
