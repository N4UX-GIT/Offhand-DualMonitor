-- ALL THE THINGS bridge (built into Offhand).
-- ATT builds every list window as a frame named "ATTWindow" .. suffix on UIParent (src/UI/Window
-- Definitions.lua). ApplyWindowSettings anchors a movable window with one point on UIParent from its
-- settings, which fall back to the window definition's Defaults and then to CENTER 0,0. With Offhand,
-- UIParent spans every monitor, so those spots land on the seam between monitors or on the far monitor:
-- - the main list ATTWindowPrime: CENTER 0,20 (src/UI/Windows/Prime.lua),
-- - the mini list ATTWindowMiniList, shown at login by default, and the local list: BOTTOMRIGHT 0,0
--   (src/UI/Windows/Mini List.lua, Local List.lua), the far monitor's bottom right corner,
-- - every other list window, popouts included: its Defaults, else CENTER 0,0,
-- - the settings window ATTSettingsWindow and the copy box ATTEditBox: CENTER (src/Settings/Settings
--   Window.lua, src/base.lua).
-- This file moves each of them to the same spot of the game rectangle while it still sits at ATT's
-- default (or where this file last put it). List windows built later are picked up through ATT's own
-- OnWindowCreated event (src/Events.lua).
-- ATT records a window's anchor offsets on hide, after a drag and at logout (RecordSettings) and
-- restores them at the next login. While this file holds a window, the default offsets are recorded
-- instead, so the next login starts from ATT's default and follows the current game monitor.
-- Left alone on purpose: windows the player dragged, windows ATT docks to the auction house or a
-- profession window (Defaults movable = false), row tooltips, whose side ATT picks from half of
-- UIParent:GetWidth() in a local row handler, the minimap button (LibDBIcon or the minimap) and the
-- Blizzard Settings entry.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("AllTheThings") then return end

local fitter = Shared.NewAnchorFitter({
    ATTWindowPrime = { "CENTER", "CENTER", 0, 20 },                     -- src/UI/Windows/Prime.lua
    ATTWindowMiniList = { "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0 },         -- src/UI/Windows/Mini List.lua
    ["ATTWindowLocal List"] = { "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0 },   -- src/UI/Windows/Local List.lua
    ATTSettingsWindow = { "CENTER", "CENTER", 0, 0 },                   -- src/Settings/Settings Window.lua
    ATTEditBox = { "CENTER", "CENTER", 0, 0 },                          -- src/base.lua
})
local bridge = {}

local recorded = setmetatable({}, { __mode = "k" })
local listening = false
local saves = 0

local function app()
    local att = _G.AllTheThings
    return type(att) == "table" and att or nil
end

-- RecordSettings writes the window's anchor into its settings (and the profile).
-- While this file holds the window, ATT's default offsets go there instead.
local function keepDefault(window, name)
    if not fitter:Holds(name) then return end
    local settings, spot = window.Settings, fitter.spots[name]
    if type(settings) ~= "table" or settings.point ~= spot[1] or settings.relativePoint ~= spot[2] then return end
    settings.x, settings.y = spot[3], spot[4]
    local att = app()
    local store = att and type(att.Settings) == "table" and att.Settings.SetWindowSettingsToProfile
    if type(store) == "function" then pcall(store, window.Suffix, settings) end
    saves = saves + 1
end

-- A list window of ATT: its default spot from its definition's Defaults, as
-- ApplyWindowSettings falls back (point and relativePoint CENTER, x and y 0).
local function adopt(window, suffix)
    if type(window) ~= "table" or type(suffix) ~= "string" then return end
    local name = "ATTWindow" .. suffix
    if _G[name] ~= window then return end
    if not fitter.spots[name] then
        local d = type(window.Defaults) == "table" and window.Defaults or {}
        if d.movable == false then return end           -- docked to a Blizzard frame
        local point, relativePoint = d.point or "CENTER", d.relativePoint or "CENTER"
        local x, y = d.x or 0, d.y or 0
        if type(point) ~= "string" or type(relativePoint) ~= "string" or type(x) ~= "number" or type(y) ~= "number" then return end
        fitter.spots[name] = { point, relativePoint, x, y }
    end
    if not recorded[window] and type(window.RecordSettings) == "function" then
        recorded[window] = true
        hooksecurefunc(window, "RecordSettings", function(self) pcall(keepDefault, self, name) end)
    end
end

local function sweep()
    local att = app()
    if not att or type(att.Windows) ~= "table" then return end
    for suffix, window in pairs(att.Windows) do pcall(adopt, window, suffix) end
end

local function listen()
    local att = app()
    if not att or type(att.AddEventHandler) ~= "function" then return false end
    att.AddEventHandler("OnWindowCreated", function(window, suffix) pcall(adopt, window, suffix) end)
    listening = true
    return true
end

function bridge:Refresh(reason)
    if not listening then
        local ok, now = pcall(listen)
        if ok and now then pcall(sweep) end
    elseif reason ~= "tick" then
        pcall(sweep)
    end
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("AllTheThingsAnchors", fitter) .. " AllTheThingsSaves=" .. tostring(saves)
end

if Shared.Register("AllTheThings", bridge, fitter) then bridge:Refresh("load") end
