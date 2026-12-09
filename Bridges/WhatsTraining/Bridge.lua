-- What's Training? bridge (built into Offhand).
-- What's Training? opens its windows on UIParent's centre or top, which with Offhand is the
-- seam between monitors:
-- - the /wt training window WhatsTrainingFloatingFrame (FloatingFrame.lua through wt.MakeMovable,
--   Utils.lua: CENTER until the player drags it, then the dragged spot saved in
--   WT_FloatingFramePoint),
-- - the recipe source popup WhatsTrainingRecipeSources (Crafting/RecipeSources/Popup.lua through
--   wt.MakeMovable: CENTER 0,30 until the player drags it, then saved in
--   WT_Crafting.recipeSourcePopup),
-- - the Forever settings window WhatsTrainingSettings (Forever/Settings.lua: CENTER),
-- - the "Train All" confirmation WhatsTrainingTrainAllConfirmation (Forever/Trainer.lua:
--   TOP 0,-135).
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it).
-- Left alone: a window the player dragged; the frames that hang off the spell book, the
-- trainer window and the profession window (Forever/SpellBook.lua, Forever/Trainer.lua,
-- Forever/Controller.lua); the recipe source map pane parented to its popup; the mouse
-- pinned-sources list, which opens beside the world map's pins button; tooltips anchored to
-- their owners. The controller pinned-sources list (unnamed, Crafting/RecipeSources/
-- PinsWindow.lua) opens at CENTER 0,30 but cannot be reached. Three side choices use the whole
-- spanned width and are not changed: the rank compare tooltip (Compare.lua, GetScreenWidth),
-- the recipe source map pane (Crafting/RecipeSources/MapPane.lua, UIParent:GetWidth) and
-- submenus of the Forever menus (Forever/Menu.lua, UIParent:GetRight), so near the right
-- edge of the game monitor they open onto the next monitor instead of flipping left.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("WhatsTraining") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    WhatsTrainingFloatingFrame = { "CENTER", "CENTER", 0, 0 },             -- FloatingFrame.lua (wt.MakeMovable, Utils.lua)
    WhatsTrainingRecipeSources = { "CENTER", "CENTER", 0, 30 },            -- Crafting/RecipeSources/Popup.lua (wt.MakeMovable defaultY 30)
    WhatsTrainingSettings = { "CENTER", "CENTER", 0, 0 },                  -- Forever/Settings.lua
    WhatsTrainingTrainAllConfirmation = { "TOP", "TOP", 0, -135 },         -- Forever/Trainer.lua createConfirmation
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("WhatsTrainingAnchors", fitter)
end

if Shared.Register("WhatsTraining", bridge, fitter) then bridge:Refresh("load") end
