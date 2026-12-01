-- GatherLite bridge (built into Offhand).
-- GatherLite opens its main window GatherLiteWindow (scripts/window.lua) at the
-- centre of UIParent and anchors its two HUDs (scripts/modules/hud.lua, factory
-- offsets 0,0 in scripts/config.lua) at UIParent's top middle (the compass bar
-- GatherLiteHUD) and centre (the round route HUD GatherLiteCircularHUD). With
-- Offhand, UIParent spans every monitor, so those spots are on the seam between
-- monitors. Each one still at GatherLite's own default spot (or where this file
-- last put it) is moved to the same spot of the game rectangle. A HUD the player
-- dragged in move mode is saved by GatherLite from UIParent's centre and top and
-- no longer matches, so it is left alone.
--
-- GatherLite also recycles one pool of node pins (scripts/frame.lua) between
-- the minimap and the world map, and its fishing plugin (plugins/fishing/maps.lua)
-- keeps its own. World map pins go through HereBeDragons-Pins-2.0, which puts a
-- pin back under UIParent when it leaves the map, so a zone with many nodes
-- leaves as many hidden children on UIParent. This file moves every pin
-- GatherLite hands to HereBeDragons for the world map under a holder frame of
-- its own, and back there whenever it is returned to UIParent.
--
-- Left alone: tooltip and reminder sides picked from UIParent's width or centre
-- (scripts/modules/worldmap.lua, scripts/tracking.lua), the full-width compass
-- bar option (sized to the whole UIParent), and the window scale capped by
-- UIParent's size (scripts/window.lua).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("GatherLite") then return end

-- frame name -> { point, relativePoint, x, y }: GatherLite's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    GatherLiteWindow = { "CENTER", "CENTER", 0, 0 },        -- scripts/window.lua Window:Create
    GatherLiteHUD = { "TOP", "TOP", 0, 0 },                 -- scripts/modules/hud.lua anchor(), config.lua hud x,y
    GatherLiteCircularHUD = { "CENTER", "CENTER", 0, 0 },   -- scripts/modules/hud.lua anchor(), config.lua circularHUD x,y
})
local bridge = {}

-- ---------------------------------------------------------------------
-- World-map pins kept off UIParent
-- ---------------------------------------------------------------------

local OWNER = "GatherLite"           -- the node pins' HereBeDragons ref (scripts/config.lua _GatherLite.name)

local holder = Shared.NewParentHolder("OffhandGatherLitePins")
local hooked = false

-- The fishing plugin registers its pins with itself as the ref.
local function mine(ref)
    if ref == OWNER then return true end
    local addon = _G.GatherLite
    local plugins = type(addon) == "table" and addon.plugins
    return type(ref) == "table" and type(plugins) == "table" and ref == plugins.Fishing
end

local function start()
    local Pins = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
    if type(Pins) ~= "table" then return end
    if not hooked then
        hooked = true
        local function added(_, ref, icon)
            if mine(ref) then pcall(holder.Adopt, holder, icon) end
        end
        if type(Pins.AddWorldMapIconMap) == "function" then hooksecurefunc(Pins, "AddWorldMapIconMap", added) end
        if type(Pins.AddWorldMapIconWorld) == "function" then hooksecurefunc(Pins, "AddWorldMapIconWorld", added) end
    end
    if type(Pins.worldmapPinRegistry) ~= "table" then return end
    for ref, icons in pairs(Pins.worldmapPinRegistry) do
        if mine(ref) and type(icons) == "table" then
            for icon in pairs(icons) do pcall(holder.Adopt, holder, icon) end
        end
    end
end

function bridge:Refresh(reason)
    fitter:Refresh()
    -- The registry sweep loops over every pin, too heavy for twice a second:
    -- once the hooks are in, only other refreshes sweep.
    if not hooked or reason ~= "tick" then pcall(start) end
end

function bridge:GetDiagnostics()
    return Shared.Describe("GatherLiteAnchors", fitter) .. " GatherLitePins=" .. tostring(holder.taken)
end

if Shared.Register("GatherLite", bridge, fitter) then bridge:Refresh("load") end
