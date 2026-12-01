-- HealBot Continued bridge (built into Offhand).
-- HealBot's options window HealBot_Options is centred on UIParent by its XML
-- (HealBot_Options.xml: CENTER 0,0). With Offhand, UIParent spans every monitor,
-- so the window opens on the seam between monitors. This file moves it to the
-- centre of the game rectangle while it is still at HealBot's default (or where
-- this file last put it). The window is movable; once the player drags it, it
-- no longer matches and is left alone.
-- Left alone on purpose:
-- - the heal frames f1_HealBot_Action to f10_HealBot_Action (HealBot_Action.lua):
--   secure frames whose spot HealBot saves as a percentage of GetScreenWidth()
--   and GetScreenHeight() (or as offsets from the screen centre) and restores
--   against UIParent's bottom-left, so the saved spot itself depends on the
--   spanned screen width,
-- - the Forever party join holder HealBotForeverJoinPanelparty/raid
--   (HealBot_ForeverPartyJoin.lua): a secure 1x1 frame whose rows hang off the
--   heal frames,
-- - HealBot_TogglePanel's off-screen snap of the options window (HealBot.lua),
--   which measures against the whole spanned screen,
-- - the debug frames (HealBot_Debug.lua), placed from GetScreenWidth() math,
-- - the HealBot_Tips tooltip and its custom anchor (a separate addon folder).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("HealBot") then return end

local fitter = Shared.NewAnchorFitter({
    HealBot_Options = { "CENTER", "CENTER", 0, 0 },   -- HealBot_Options.xml
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("HealBotAnchors", fitter)
end

if Shared.Register("HealBot", bridge, fitter) then bridge:Refresh("load") end
