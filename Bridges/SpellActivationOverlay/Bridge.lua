-- SpellActivationOverlay bridge (built into Offhand).
-- SpellActivationOverlay draws its spell alerts around one box on UIParent's centre, which with
-- Offhand is the seam between monitors: SpellActivationOverlayContainerFrame
-- (SpellActivationOverlay.xml: CENTER on its parent UIParent, never anchored again in Lua; the
-- addon only resizes it, SpellActivationOverlay.lua SpellActivationOverlay_OnChangeGeometry).
-- This file moves the box to the centre of the game rectangle while it still sits at the
-- addon's default (or where this file last put it). Nothing about it is saved or draggable.
-- On Forever the box may hold AuraContainer frames driven by RegisterStateDriver
-- (components/auracontainer.lua); if they make it protected, the shared fitter never moves it
-- in combat and gives it no OnShow hook, and the next refresh out of combat moves it.
-- Left alone: the overlays, the aura containers and the glowing action buttons (children of the
-- box or of the buttons); the options page; the debug text box (components/util.lua, no parent).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("SpellActivationOverlay") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    SpellActivationOverlayContainerFrame = { "CENTER", "CENTER", 0, 0 },  -- SpellActivationOverlay.xml
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("SpellActivationOverlayAnchors", fitter)
end

if Shared.Register("SpellActivationOverlay", bridge, fitter) then bridge:Refresh("load") end
