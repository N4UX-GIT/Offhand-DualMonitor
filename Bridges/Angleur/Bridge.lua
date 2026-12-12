-- Angleur bridge (built into Offhand).
-- Angleur's Forever build (Angleur_Camelot.toc) opens its windows with one anchor on UIParent's
-- centre or left edge. With Offhand, UIParent spans every monitor, so the centre is the seam
-- between monitors and the left edge is the leftmost monitor:
-- - the status button Angleur_Visual (AngleurForever.xml: CENTER until the player drags it, then
--   the dragged spot saved in AngleurConfig.visualLocation, modules/singular/visual.lua),
-- - the config panel Angleur_ConfigPanel (AngleurForever.xml: CENTER on UIParent's LEFT,
--   500,100; never saved),
-- - the Advanced Angling window Angleur_AdvancedAnglingPanel (modules/singular/advancedAngling.lua),
-- - the Plater notice Angleur_PlaterFrame (AngleurForever.xml: no parent, CENTER 0,40),
-- - the abandon-tutorial warning Angleur_HelpTip_CloseWarning (Legolando_HelpTipTemplate.xml,
--   created in modules/singular/firstInstall.lua: CENTER 0,100),
-- - the redo-tutorial warning Angleur_RedoTutorial_WarningFrame (tabs/tiny_base.lua: parented to
--   the config panel's redo button but anchored CENTER 0,100 on UIParent).
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it): the config panel goes 500 from the game
-- rectangle's left edge, 100 above its middle.
-- Left alone: a dragged or restored status button and the status button the tutorial or the
-- return button parks beside a config control (visual.lua Reset); the config panel while it
-- hangs under the Settings button (modules/singular/addonsTab.lua); the weapon swap overlays,
-- which copy the status button's and the minimap button's rectangle (eqMan/eqMan_base.lua); the
-- tutorial tip and everything parented to the config panel; tooltips; the minimap button.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Angleur") then return end

-- frame name -> { point, relativePoint, x, y }: Angleur's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    Angleur_Visual = { "CENTER", "CENTER", 0, 0 },                      -- AngleurForever.xml, until visualLocation is saved
    Angleur_ConfigPanel = { "CENTER", "LEFT", 500, 100 },               -- AngleurForever.xml
    Angleur_AdvancedAnglingPanel = { "CENTER", "CENTER", 0, 0 },        -- modules/singular/advancedAngling.lua
    Angleur_PlaterFrame = { "CENTER", "CENTER", 0, 40 },                -- AngleurForever.xml (shown by firstInstall.lua)
    Angleur_HelpTip_CloseWarning = { "CENTER", "CENTER", 0, 100 },      -- Legolando_HelpTipTemplate.xml (firstInstall.lua)
    Angleur_RedoTutorial_WarningFrame = { "CENTER", "CENTER", 0, 100 }, -- tabs/tiny_base.lua
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("AngleurAnchors", fitter)
end

if Shared.Register("Angleur", bridge, fitter) then bridge:Refresh("load") end
