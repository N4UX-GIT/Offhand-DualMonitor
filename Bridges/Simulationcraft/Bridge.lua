-- Simulationcraft bridge (built into Offhand).
-- Simulationcraft shows its export string in one window, SimcFrame (core.lua), created the first
-- time /simc runs and placed from its profile, whose factory default is CENTER -> UIParent CENTER
-- 0,0 (core.lua OnInitialize). With Offhand, UIParent spans every monitor, so that spot is the
-- seam between monitors instead of the game monitor.
-- This file moves the window to the centre of the game rectangle while it still sits at that
-- default (or where this file last put it).
-- Simulationcraft saves the window's first anchor into its profile on every mouse up over the
-- window (core.lua), a plain click included. While this file holds the window and the profile
-- holds the offsets this file gave it, the factory default 0,0 goes back into the profile, so the
-- window still opens at the default next login and keeps following the game rectangle. A window
-- the player dragged, and the spot Simulationcraft saved for it, are left alone. The minimap
-- button is LibDBIcon's and is not handled here.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Simulationcraft") then return end

-- core.lua: OnInitialize keeps the AceDB as Simulationcraft.db; GetMainFrame's OnMouseUp stores
-- the window's GetPoint() in db.profile.frame as point, relativeFrame, relativePoint, ofsx, ofsy.
local function profileFrame()
    local addon = _G.Simulationcraft
    local db = type(addon) == "table" and addon.db
    local profile = type(db) == "table" and db.profile
    local frame = type(profile) == "table" and profile.frame
    return type(frame) == "table" and frame or nil
end

local fitter = Shared.NewAnchorFitter({
    SimcFrame = { "CENTER", "CENTER", 0, 0, saved = {    -- core.lua (profile.frame defaults)
        read = function()
            local saved = profileFrame()
            if not saved or saved.point ~= "CENTER" or saved.relativePoint ~= "CENTER"
                or (saved.relativeFrame ~= nil and saved.relativeFrame ~= UIParent) then return nil end
            return saved.ofsx, saved.ofsy
        end,
        write = function(x, y)
            local saved = profileFrame()
            if saved then saved.ofsx, saved.ofsy = x, y end
        end,
    } },
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("SimulationcraftAnchors", fitter)
end

if Shared.Register("Simulationcraft", bridge, fitter) then bridge:Refresh("load") end
