-- MaxDps bridge (built into Offhand).
-- MaxDps centres several frames on UIParent. With Offhand, UIParent spans every
-- monitor, so they open on the seam between monitors:
-- - the spell frame MaxDpsSpellFrame (SpellFrame.lua: CENTER, offsets from
--   spellFrame.pos, factory default 0,0). MaxDps:UpdateSpellFrame re-anchors it
--   to that spot on every rotation update, so this file also fits it right after
--   each of those calls instead of waiting for the next refresh,
-- - the custom rotations window (Modules/Window.lua: StdUi window, CENTER),
--   reached through the AceAddon module "Window",
-- - the profiler window (Modules/Profiler.lua: StdUi window, CENTER), reached
--   through the AceAddon module "Profiler".
-- Each is moved to the centre of the game rectangle while it is still at MaxDps's
-- default (or where this file last put it). A frame the player dragged is left
-- alone; MaxDps saves a dragged spell frame as offsets from UIParent's centre,
-- which stays consistent with its CENTER anchor.
-- Left alone on purpose: the StdUi confirm dialog (Modules/Window.lua, placed
-- by the StdUi library), the options panels (Settings canvas categories), the
-- rotation glow overlays (parented to action buttons) and the hidden scanning
-- tooltips.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("MaxDps") then return end

local SPELL_FRAME = "MaxDpsSpellFrame"

local function addon()
    local lib = LibStub and LibStub("AceAddon-3.0", true)
    if type(lib) ~= "table" or type(lib.GetAddon) ~= "function" then return nil end
    local ok, maxdps = pcall(lib.GetAddon, lib, "MaxDps", true)
    if ok and type(maxdps) == "table" then return maxdps end
    return nil
end

local function module(name)
    local maxdps = addon()
    if not maxdps or type(maxdps.GetModule) ~= "function" then return nil end
    local ok, found = pcall(maxdps.GetModule, maxdps, name, true)
    if ok and type(found) == "table" then return found end
    return nil
end

local fitter = Shared.NewAnchorFitter({
    MaxDpsSpellFrame = { "CENTER", "CENTER", 0, 0 },                        -- SpellFrame.lua
    ["MaxDps window"] = { "CENTER", "CENTER", 0, 0, get = function()        -- Modules/Window.lua
        local window = module("Window")
        return window and window.window or nil
    end },
    ["MaxDps profiler"] = { "CENTER", "CENTER", 0, 0, get = function()      -- Modules/Profiler.lua
        local profiler = module("Profiler")
        return profiler and profiler.frame or nil
    end },
})
local bridge = {}

-- ---------------------------------------------------------------------
-- The spell frame goes back to its default on every rotation update
-- ---------------------------------------------------------------------

local hooked = false

local function hookUpdate()
    local maxdps = addon()
    if not maxdps or type(maxdps.UpdateSpellFrame) ~= "function" then return end
    hooksecurefunc(maxdps, "UpdateSpellFrame", function()
        fitter:Fit(SPELL_FRAME)
    end)
    hooked = true
end

-- ---------------------------------------------------------------------
-- Bridge
-- ---------------------------------------------------------------------

function bridge:Refresh(reason)
    fitter:Refresh()
    if not hooked then pcall(hookUpdate) end
end

function bridge:GetDiagnostics()
    return Shared.Describe("MaxDpsAnchors", fitter) .. " MaxDpsUpdateHook=" .. (hooked and "on" or "off")
end

if Shared.Register("MaxDps", bridge, fitter) then bridge:Refresh("load") end
