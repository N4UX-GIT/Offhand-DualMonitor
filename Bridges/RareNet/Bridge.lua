-- RareNet bridge (built into Offhand).
-- RareNet opens its alert, prompt and windows on UIParent's centre, top or top-right corner,
-- which with Offhand is the seam between monitors or the far monitor:
-- - the sighting alert banner RareNetBanner (Alert.lua buildBanner: TOP 0,-110),
-- - the nameplate prompt RareNetAskFrame (Scan.lua: TOP 0,-160),
-- - the options window RareNetOptions (Options.lua: CENTER, again by its "Reset positions"),
-- - the database window RareNetDatabase (Database.lua: CENTER),
-- - the sightings list RareNetFrame (UI.lua: TOPRIGHT -220,-200, again in ns.UI.ResetPosition).
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it). RareNet saves no position: the windows
-- are dragged with StartMoving, so a dragged window no longer matches and is left alone.
-- Left alone: the model preview (Map.lua, hangs under GameTooltip), the minimap button and
-- pins (Minimap.lua, MinimapPins.lua), the world map pins (Map.lua).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("RareNet") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    RareNetBanner = { "TOP", "TOP", 0, -110 },                 -- Alert.lua buildBanner
    RareNetAskFrame = { "TOP", "TOP", 0, -160 },               -- Scan.lua
    RareNetOptions = { "CENTER", "CENTER", 0, 0 },             -- Options.lua build, "Reset positions"
    RareNetDatabase = { "CENTER", "CENTER", 0, 0 },            -- Database.lua build
    RareNetFrame = { "TOPRIGHT", "TOPRIGHT", -220, -200 },     -- UI.lua build, ns.UI.ResetPosition
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("RareNetAnchors", fitter)
end

if Shared.Register("RareNet", bridge, fitter) then bridge:Refresh("load") end
