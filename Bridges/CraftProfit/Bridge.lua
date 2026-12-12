-- CraftProfit bridge (built into Offhand).
-- CraftProfit opens two windows of its own on UIParent's centre, which with Offhand is the seam
-- between monitors:
-- - the /cf options window CraftProfitOptionsWindow (Options.lua Options:Open: CENTER 0,40),
-- - the copyable blocked-actions report CraftProfitBlockedCopy (Blocked.lua Blocked:ShowCopy:
--   CENTER 0,0).
-- Both are built on first use, anchored once and never saved. This file moves each of them to
-- the same spot of the game rectangle while it still sits at the addon's default (or where this
-- file last put it). A window the player dragged is left alone.
-- Left alone: everything parented to the profession window, the auction house or the Settings
-- panel (ProfessionUI.lua, ProfitList.lua, Unlearned.lua, Shopping.lua, Scanner.lua,
-- Options.lua); tooltips. One side choice uses the whole spanned width and is not changed: the
-- dock's below-or-right test against UIParent's rectangle (ProfessionUI.lua), so near the game
-- monitor's right edge the dock may open onto the next monitor.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("CraftProfit") then return end

-- frame name -> { point, relativePoint, x, y }: CraftProfit's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    CraftProfitOptionsWindow = { "CENTER", "CENTER", 0, 40 },   -- Options.lua Options:Open
    CraftProfitBlockedCopy = { "CENTER", "CENTER", 0, 0 },      -- Blocked.lua Blocked:ShowCopy
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("CraftProfitAnchors", fitter)
end

if Shared.Register("CraftProfit", bridge, fitter) then bridge:Refresh("load") end
