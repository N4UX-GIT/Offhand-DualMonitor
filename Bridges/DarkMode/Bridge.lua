-- DarkMode bridge (built into Offhand).
-- DarkMode opens its windows on UIParent's centre, which with Offhand is the seam between
-- monitors. They come from the author's D4Lib, embedded privately in the addon (libs/D4Lib, not
-- a LibStub library), whose CreateUIWindow makes a frame on UIParent and anchors it CENTER
-- (libs/D4Lib/UI/D4UIWindow.lua):
-- - the settings window DMSettings (settings.lua BuildDMSettings, /dm or the minimap button;
--   built at login and shown again if it was open),
-- - the "What's New" window DMWhatsNew (settings.lua through libs/D4Lib/UI/D4UIWhatsNew.lua;
--   it opens by itself two seconds after login when there are unseen notes).
-- DMSettings saves its point only when the player drags or resizes it (onMove, called from
-- OnDragStop and the resize grip) and restores that point when it is built (settings.lua); a
-- restored point is not the default and is left alone. DMWhatsNew keeps only its size.
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it).
-- Left alone: a window the player dragged or resized (the resize grip re-anchors it TOPLEFT to
-- UIParent's BOTTOMLEFT, libs/D4Lib/UI/D4UIWindow.lua MakeResizable); the D4Lib profiler
-- windows DarkModeProfiler and DarkModeProfilerReport (/dmprofile, libs/D4Lib/D4Profiler.lua),
-- which save their position on hide and while shown, so a moved spot would be kept as the
-- player's; D4Lib's drop-downs, menus and help tips, opened beside their control; the colour
-- picker (Blizzard's). D4Lib keeps its windows inside UIParent's whole width
-- (KeepWindowOnScreen), which never pulls a window off the game monitor.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("DarkMode") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    DMSettings = { "CENTER", "CENTER", 0, 0 },   -- settings.lua BuildDMSettings (libs/D4Lib/UI/D4UIWindow.lua CreateUIWindow), until dragged
    DMWhatsNew = { "CENTER", "CENTER", 0, 0 },   -- settings.lua InitDMSettings (libs/D4Lib/UI/D4UIWhatsNew.lua)
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("DarkModeAnchors", fitter)
end

if Shared.Register("DarkMode", bridge, fitter) then bridge:Refresh("load") end
