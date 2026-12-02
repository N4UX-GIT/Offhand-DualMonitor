-- AtlasLoot bridge (built into Offhand).
-- Two AtlasLootClassic forks are in use on Forever: AtlasLoot Classic Forever (addon folder
-- AtlasLootClassic) and AtlasLootClassic Continued (folder AtlasLootContinued). Both open
-- their windows on UIParent's centre, which with Offhand is the seam between monitors:
-- - the loot browser AtlasLoot_GUI-Frame (GUI/GUI.lua, default point { "CENTER" } in db.lua,
--   also restored by its frame reset, GUI.ResetFrames),
-- - the favourites window AtlasLoot_GUI-FavouritesFrame (Favourites_GUI.lua),
-- - Continued only: the changelog windows AtlasLootChangelogFrame (Core/Changelog.lua) and
--   AtlasLootChangelogNavFrame (GUI/NavChangelog.lua), the theme choice
--   AtlasLoot_ThemeChoice-Frame (GUI/NavThemeChoice.lua), the settings window
--   AtlasLoot_Settings-Frame (AtlasLootContinued_Options/SettingsNav.lua) and the Forever
--   favourites window AtlasLoot_GUI-FavouritesForeverFrame (Favourites_Forever.lua).
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- AtlasLoot's default (or where this file last put it). Both forks use the same frame names,
-- so one fitter serves whichever fork is loaded.
-- The loot browser saves GetPoint() on every mouse up (GUI.lua FrameOnDragStop), so a click on
-- a moved browser saves the moved spot; while this file still holds the browser, the next
-- refresh puts AtlasLoot's default offsets back into the saved spot, so the next login starts
-- from the default and follows the current game monitor. A click just before logout, with no
-- refresh between, still saves the moved spot (there is no save function to hook).
-- Left alone: a window the player dragged, the AceConfigDialog and AceGUI windows of the options
-- module, the item preview side picked from GetScreenWidth() (Button/Item_type.lua), and
-- Continued's full-screen dropdown click catcher (GUI/NavKit.lua), which is invisible.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" then return end
local classic = Shared.Available("AtlasLootClassic")
local continued = Shared.Available("AtlasLootContinued")
if not (classic or continued) then return end

-- The loot browser's saved spot: GUI.lua FrameOnDragStop (both forks) sets
-- AtlasLoot.db.GUI.point = { point, nil, relativePoint, x, y } on every mouse up; db.lua's
-- default is { "CENTER" }. AtlasLoot.db is the current profile (AtlasLoot.lua).
local function savedPoint()
    local atlasLoot = _G.AtlasLoot
    local db = type(atlasLoot) == "table" and type(atlasLoot.db) == "table" and atlasLoot.db.GUI
    local point = type(db) == "table" and db.point
    if type(point) ~= "table" or point[1] ~= "CENTER" or point[3] ~= "CENTER" then return nil end
    return point
end

-- frame name -> { point, relativePoint, x, y }: AtlasLoot's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    ["AtlasLoot_GUI-Frame"] = { "CENTER", "CENTER", 0, 0, saved = {           -- GUI/GUI.lua, db.lua GUI.point
        read = function()
            local point = savedPoint()
            if point then return point[4], point[5] end
        end,
        write = function(x, y)
            local point = savedPoint()
            if point then point[4], point[5] = x, y end
        end,
    } },
    ["AtlasLoot_GUI-FavouritesFrame"] = { "CENTER", "CENTER", 0, 0 },         -- Favourites_GUI.lua GUI:Create
    AtlasLootChangelogFrame = { "CENTER", "CENTER", 0, 40 },                  -- Continued Core/Changelog.lua
    AtlasLootChangelogNavFrame = { "CENTER", "CENTER", 0, 40 },               -- Continued GUI/NavChangelog.lua
    ["AtlasLoot_ThemeChoice-Frame"] = { "CENTER", "CENTER", 0, 30 },          -- Continued GUI/NavThemeChoice.lua
    ["AtlasLoot_Settings-Frame"] = { "CENTER", "CENTER", 0, 0 },              -- Continued Options SettingsNav.lua
    ["AtlasLoot_GUI-FavouritesForeverFrame"] = { "CENTER", "CENTER", 0, 0 },  -- Continued Favourites_Forever.lua
})
local bridge = {}
local fork = (classic and continued and "Both") or (classic and "Classic") or "Continued"

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("AtlasLootAnchors", fitter) .. " AtlasLootFork=" .. fork
        .. " AtlasLootSaves=" .. tostring(fitter.saves)
end

if Shared.Register("AtlasLoot", bridge, fitter, { "AtlasLootClassic", "AtlasLootContinued" }) then bridge:Refresh("load") end
