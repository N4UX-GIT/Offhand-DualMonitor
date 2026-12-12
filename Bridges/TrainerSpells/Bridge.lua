-- TrainerSpells bridge (built into Offhand).
-- TrainerSpells opens its windows on UIParent's centre, which with Offhand is the seam between
-- monitors. Most come from the author's D4Lib, embedded privately in the addon (libs/D4Lib, not
-- a LibStub library), whose CreateUIWindow and CreateUIWindowFrame make a frame on UIParent and
-- anchor it CENTER (libs/D4Lib/UI/D4UIWindow.lua):
-- - the settings window TrainerSpellsSettings (core/Settings.lua, /ts or the minimap button),
-- - the "What's New" window TrainerSpellsWhatsNew (core/Settings.lua through
--   libs/D4Lib/UI/D4UIWhatsNew.lua; it opens by itself after an update),
-- - the export window TrainerSpellsExportFrame (core/Export.lua),
-- - the price scan windows TrainerSpellsPriceScanFrame (CENTER 0,0) and
--   TrainerSpellsPetPriceScanFrame (CENTER 40,-40) (core/PriceScan.lua),
-- - the hunter beast windows TrainerSpellsBeastDetailFrame and TrainerSpellsBeastAbilityFrame
--   (ui/HunterBeasts.lua),
-- - D4Lib's /atlasviewer window D4AtlasViewerFrame (libs/D4Lib/D4AtlasViewer.lua).
-- None of them saves a position: the D4 windows keep only their size (onMove is not set).
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it).
-- Left alone: a window the player dragged, and a D4 window the player resized (the resize grip
-- re-anchors it TOPLEFT to UIParent's BOTTOMLEFT, libs/D4Lib/UI/D4UIWindow.lua MakeResizable);
-- the class list and profession panels, which sit inside the spell book and the profession
-- window (ui/Spellbook.lua, ui/Profession.lua); the D4Lib profiler window (TrainerSpellsProfiler,
-- libs/D4Lib/D4Profiler.lua), which saves its position on hide and while shown; the fallback
-- waypoint arrow D4WaypointArrow (libs/D4Lib/D4Waypoints.lua), re-anchored every 0.02 s from
-- the camera; menus and tooltips. D4Lib keeps its windows inside UIParent's whole width
-- (KeepWindowOnScreen) and flips its submenus by UIParent:GetWidth() (libs/D4Lib/D4Menus.lua),
-- so near the right edge of the game monitor a submenu opens onto the next monitor.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("TrainerSpells") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    TrainerSpellsSettings = { "CENTER", "CENTER", 0, 0 },               -- core/Settings.lua (libs/D4Lib/UI/D4UIWindow.lua CreateUIWindow)
    TrainerSpellsWhatsNew = { "CENTER", "CENTER", 0, 0 },               -- core/Settings.lua (libs/D4Lib/UI/D4UIWhatsNew.lua)
    TrainerSpellsExportFrame = { "CENTER", "CENTER", 0, 0 },            -- core/Export.lua CreateExportFrame
    TrainerSpellsPriceScanFrame = { "CENTER", "CENTER", 0, 0 },         -- core/PriceScan.lua (offsetX 0, offsetY 0)
    TrainerSpellsPetPriceScanFrame = { "CENTER", "CENTER", 40, -40 },   -- core/PriceScan.lua (offsetX 40, offsetY -40)
    TrainerSpellsBeastDetailFrame = { "CENTER", "CENTER", 0, 0 },       -- ui/HunterBeasts.lua Beasts.CreateDetailFrame
    TrainerSpellsBeastAbilityFrame = { "CENTER", "CENTER", 0, 0 },      -- ui/HunterBeasts.lua Beasts.CreateAbilityFrame
    D4AtlasViewerFrame = { "CENTER", "CENTER", 0, 0 },                  -- libs/D4Lib/D4AtlasViewer.lua (/atlasviewer)
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("TrainerSpellsAnchors", fitter)
end

if Shared.Register("TrainerSpells", bridge, fitter) then bridge:Refresh("load") end
