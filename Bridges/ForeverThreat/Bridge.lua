-- ForeverThreat bridge (built into Offhand).
-- The CurseForge release by Loyftwa (1.17.2) creates its meter from FT.defaults and
-- saves its position after a drag. The Foxfair port uses a different default and error
-- window. Select the placement contract before interpreting either version's coordinates.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("ForeverThreat") then return end

local addon = _G.ForeverThreat
local defaults = type(addon) == "table" and addon.defaults
local spots
if type(defaults) == "table" and defaults.point == "CENTER" and defaults.x == 0 and defaults.y == 0 then
    spots = {
        ForeverThreatFrame = { "CENTER", "CENTER", 0, 0 },           -- UI.lua CreateUI, Core.lua ResetPosition
        ForeverThreatWarningFrame = { "CENTER", "CENTER", 0, 120 }, -- UI.lua
        ForeverThreatFunFrame = { "CENTER", "CENTER", 0, 62 },      -- UI.lua
    }
elseif type(defaults) ~= "table" then
    spots = {
        ForeverThreatFrame = { "CENTER", "CENTER", 250, -50 },      -- Foxfair 1.3.3 Core.lua
        ForeverThreatErrorFrame = { "CENTER", "CENTER", 0, 0 },
    }
else
    return  -- an addon publishing different defaults needs its own placement check
end
local fitter = Shared.NewAnchorFitter(spots)
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("ForeverThreatAnchors", fitter)
end

if Shared.Register("ForeverThreat", bridge, fitter) then bridge:Refresh("load") end
