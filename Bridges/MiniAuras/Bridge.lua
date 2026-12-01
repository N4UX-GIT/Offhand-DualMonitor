-- MiniAuras bridge (built into Offhand).
-- MiniAuras (formerly MiniCC) shows crowd control, defensive and important auras on unit frames
-- and nameplates, which need nothing, but several of its displays sit at fixed spots of UIParent
-- out of the box (Config/Defaults.lua): the alerts bar (CENTER -> UIParent TOP 0,-150, or the split
-- defensives / important bars at -220,-150 and 220,-150), the healer in CC warning (CENTER -> TOP
-- 0,-220), the enemy kick bar (CENTER -> CENTER 0,-200) and screen-anchored personal aura groups
-- (Modules/PersonalAuras/Groups.lua: CENTER -> CENTER 0,80 for the starter groups, 0,220 for a new
-- one). Its options window and its pickers and import/export windows (Config/) open at UIParent's
-- centre. With Offhand, UIParent spans every monitor, so those spots are on the seam.
-- This file moves each of them to the same spot of the game rectangle while it is still at the
-- MiniAuras default (or where this file last put it). The named windows and the healer warning
-- (MiniAurasHealerContainer) are listed below. The alert, kick and personal aura frames are named
-- with a running number (Core/Display/IconSlotContainer.lua "MiniAuras_Container_<n>",
-- Modules/PersonalAuras/Display.lua "MiniAurasPersonalAura<group id>"), so this file looks for them
-- among UIParent's children after a loading screen or zone change, when the options window closes
-- and on refreshes that are not ticks, never from a tick, and adds those it finds at one of those
-- defaults. A display the player dragged in test mode is saved by MiniAuras at another spot and is
-- left alone, and so is the ally kick tracker (unnamed, Dungeons only by default) and the test mode
-- party frames, whose spot is worked out at run time (Core/Frames/TestFrames.lua).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("MiniAuras") then return end

local CONFIG = "MiniAurasConfigFrame"

local fitter = Shared.NewAnchorFitter({
    [CONFIG] = { "CENTER", "CENTER", 0, 0 },                       -- Config/Config.lua EnsureWindow (OnShow)
    MiniAurasIconSelector = { "CENTER", "CENTER", 0, 0 },          -- Config/Panels/IconSelector.lua
    MiniAurasAddonUrlWindow = { "CENTER", "CENTER", 0, 0 },        -- Config/Panels/OtherAddons.lua
    MiniAurasAuraIOWindow = { "CENTER", "CENTER", 0, 0 },          -- Config/Panels/PersonalAuras/ImportExport.lua
    MiniAurasProfileIOWindow = { "CENTER", "CENTER", 0, 0 },       -- Config/Panels/Profiles.lua
    MiniAurasTexturePicker = { "CENTER", "CENTER", 0, 0 },         -- Config/Panels/TexturePicker.lua
    MiniAurasHealerContainer = { "CENTER", "TOP", 0, -220 },       -- Config/Defaults.lua HealerCrowdControl
})

-- Displays named with a running number, and the factory anchors they may sit at.
local DISPLAY_PREFIXES = { "MiniAuras_Container_", "MiniAurasPersonalAura" }
local DISPLAY_DEFAULTS = {
    { "CENTER", "TOP", 0, -150 },        -- Config/Defaults.lua Alerts (one combined bar)
    { "CENTER", "TOP", -220, -150 },     -- Config/Defaults.lua Alerts.Defensives (split bars)
    { "CENTER", "TOP", 220, -150 },      -- Config/Defaults.lua Alerts.Important (split bars)
    { "CENTER", "CENTER", 0, -200 },     -- Config/Defaults.lua EnemyKickTracker
    { "CENTER", "CENTER", 0, 80 },       -- Modules/PersonalAuras/Groups.lua DEFAULT_ROW_X, DEFAULT_ROW_Y
    { "CENTER", "CENTER", 0, 220 },      -- Modules/PersonalAuras/Groups.lua DEFAULT_POSITION_Y
}
local SETTLE = 1                         -- seconds after a loading screen before looking

local bridge = {}
local displays = 0
local configHooked

local function isDisplayName(name)
    if type(name) ~= "string" then return false end
    for _, prefix in ipairs(DISPLAY_PREFIXES) do
        if name:sub(1, #prefix) == prefix then return true end
    end
    return false
end

local function factoryDefault(f)
    if f:GetNumPoints() ~= 1 then return nil end
    local point, rel, relPoint, x, y = f:GetPoint(1)
    if rel ~= nil and rel ~= UIParent then return nil end
    for _, spot in ipairs(DISPLAY_DEFAULTS) do
        if point == spot[1] and relPoint == spot[2] and Shared.Near(x, spot[3]) and Shared.Near(y, spot[4]) then
            return spot
        end
    end
    return nil
end

local function consider(f)
    if type(f) ~= "table" or (f.IsForbidden and f:IsForbidden()) then return end
    local name = f:GetName()
    if not isDisplayName(name) or _G[name] ~= f then return end
    local spot = factoryDefault(f)
    if not spot then return end
    if not fitter.spots[name] then displays = displays + 1 end
    -- A known display that MiniAuras put back at another default (split bars switched) takes it.
    fitter.spots[name] = { spot[1], spot[2], spot[3], spot[4] }
end

-- Walks every UIParent child: never call it from a tick.
local function search()
    local ok, kids = pcall(function() return { UIParent:GetChildren() } end)
    if not ok or type(kids) ~= "table" then return end
    for _, kid in ipairs(kids) do
        pcall(consider, kid)
    end
end

local function searchAndFit()
    pcall(search)
    fitter:Refresh()
end

local function later()
    if C_Timer and C_Timer.After then C_Timer.After(SETTLE, searchAndFit) end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:SetScript("OnEvent", later)

local function hookConfig()
    local window = _G[CONFIG]
    if configHooked or type(window) ~= "table" or type(window.HookScript) ~= "function" then return end
    if window.IsForbidden and window:IsForbidden() then return end
    configHooked = true
    -- Settings changes and test mode can make or move displays; look once the window closes.
    window:HookScript("OnHide", later)
end

function bridge:Refresh(reason)
    if reason ~= "tick" then pcall(search) end
    pcall(hookConfig)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("MiniAurasAnchors", fitter) .. " MiniAurasDisplays=" .. tostring(displays)
end

if Shared.Register("MiniAuras", bridge, fitter) then bridge:Refresh("load") end
