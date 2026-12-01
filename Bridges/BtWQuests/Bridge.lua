-- BtWQuests bridge (built into Offhand).
-- BtWQuests opens its quest chain journal, BtWQuestsFrame (BtWQuests.xml), at UIParent's centre:
-- CENTER 0,0, parent UIParent, not a Blizzard managed panel. With Offhand, UIParent spans every
-- monitor, so that spot is the seam between monitors instead of the middle of the game monitor.
-- This file moves the journal to the same spot of the game rectangle while it still sits at
-- BtWQuests' default (or where this file last put it). BtWQuests saves no position of its own;
-- a journal the player dragged is left alone.
-- Left alone on purpose: the chain tooltip, which hangs off the journal and picks its side from
-- UIParent:GetWidth() while the journal is dragged (BtWQuests.lua), the addon's own dropdown lists,
-- which clamp themselves to GetScreenWidth() (BtWQuestsTemplates.lua), and the minimap button
-- (BtWQuestsMinimapButton.xml, parented to the minimap). The BtWQuestsClassic data folder creates
-- no frames.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("BtWQuests") then return end

local fitter = Shared.NewAnchorFitter({
    BtWQuestsFrame = { "CENTER", "CENTER", 0, 0 },          -- BtWQuests.xml
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("BtWQuestsAnchors", fitter)
end

if Shared.Register("BtWQuests", bridge, fitter) then bridge:Refresh("load") end
