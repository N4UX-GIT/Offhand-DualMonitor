-- GearScore Forever bridge (built into Offhand).
-- GearScore Forever (folder Gearscore_Forever) opens three windows on UIParent's top centre or
-- centre, which with Offhand is the seam between monitors:
-- - the options window GearscoreForeverOptions (Core/Skin.lua movable: TOP 0,-130 kept in
--   frame.home; S.FitScreen rescales home by old/new scale, so -162.5 at the window's 0.8;
--   the open and close tweens, OnHide and OnDragStart all re-apply home),
-- - the inspected talents window GearscoreForeverTalents (Modules/Talents.lua CreateWindow:
--   TOP 0,-104; Open puts it back there when it leaves the inspect window),
-- - the bug report card GearscoreForeverBug of the default theme (Modules/Bug.lua CreateCard:
--   CENTER 0,120).
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it). The options window is matched against
-- its own frame.home and fitted again each time the addon re-applies home, so it rests on the
-- game monitor; its open and close tweens still run from home, on the seam.
-- Left alone: a dragged options window (OnDragStop makes home TOPLEFT on BOTTOMLEFT); a dragged
-- talents window; the talents window docked beside InspectFrame (anchored to that frame); the
-- dropdown click catcher (fills UIParent on purpose) and menus; the confirm card (a child of the
-- options window); the StaticPopups of the "forever" theme; the minimap button and the inspect
-- tab. The addon saves no window position.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Gearscore_Forever") then return end

-- The options window's default is whatever frame.home holds while it is still the addon's
-- TOP on UIParent's TOP (Core/Skin.lua movable, S.FitScreen); nil once a drag replaced it.
local function optionsHome(frame)
    local h = frame.home
    if type(h) == "table" and h[1] == "TOP" and h[2] == UIParent and h[3] == "TOP" then return h[4], h[5] end
end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    GearscoreForeverOptions = { "TOP", "TOP", 0, -130, refit = true,   -- Core/Skin.lua movable, restoreHome, S.FitScreen
        default = optionsHome },
    GearscoreForeverTalents = { "TOP", "TOP", 0, -104, refit = true }, -- Modules/Talents.lua CreateWindow, Open
    GearscoreForeverBug = { "CENTER", "CENTER", 0, 120 },              -- Modules/Bug.lua CreateCard
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("GearscoreForeverAnchors", fitter)
end

Shared.Start("GearscoreForever", bridge, fitter, { "Gearscore_Forever" })
