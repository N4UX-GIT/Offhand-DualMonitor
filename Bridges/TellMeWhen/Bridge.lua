-- TellMeWhen bridge (built into Offhand).
-- TellMeWhen opens its icon groups, its cursor dummy and its notices on UIParent's centre or top,
-- which with Offhand is the seam between monitors:
-- - the icon groups TellMeWhen_Group<n> (profile) and TellMeWhen_GlobalGroup<n> (global), made
--   by Components/Core/Group.lua Group:GetOrCreate under the TMW frame and anchored by
--   GroupModule_GroupPosition SetPos on every group setup from the saved gs.Point, CENTER of
--   UIParent at 0,0 by default (Components/GroupModules/GroupModule_GroupPosition/module.lua),
-- - the "TMW" cursor dummy TMW_CursorAnchor (same module.lua CheckState: CENTER 0,100 while
--   unlocked, saved only on a drag),
-- - the "icons are unlocked" notice TellMeWhen_ConfigWarning (Options/TellMeWhen_Options.xml:
--   TOP 0,-60), the no-groups notice TellMeWhen_NoGroupsWarning (Options/GroupConfig.xml: TOP
--   0,-180), the restored-settings notice TellMeWhen_DBRestoredNofication and the CPU profiler
--   TellMeWhen_CpuProfileDialog (Options/TellMeWhen_Options.xml: CENTER 0,50), the changelog
--   TellMeWhen_ChangelogStandalone (Options/MainConfig.xml: CENTER) and the colour picker
--   TellMeWhen_ColorPicker (Options/TellMeWhen_Options.xml: CENTER).
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it).
-- TellMeWhen measures a group's rectangle and stores it as gs.Point after a drag, a resize, a
-- scale change and an edit of the anchor fields (module.lua UpdatePositionAfterMovement,
-- SetNewScale; Components/GroupModules/GroupModule_Resizer/module.lua; GroupModule_GroupPosition/
-- Config.xml). On a group this file moved, that would store the moved spot as the player's own.
-- None of those can run while TellMeWhen is locked with its icon editor closed (the mover and the
-- resizer test TMW.Locked; the anchor fields and the scale slider are in the editor), so a group
-- is held only then: as the icons are unlocked or the editor opens (Options/TellMeWhen_Options.lua
-- IE:Load, post-hooked), every group goes back to the spot TellMeWhen stored, and whatever it
-- measures there is the player's own. Only a group whose stored point is still the untouched
-- default is moved, and never in combat (a group may hold protected icons).
-- Left alone: a group the player placed (another stored point); the icon editor
-- TellMeWhen_IconEditor, TellMeWhen_GUIDConflictResolveDialog and
-- TellMeWhen_ConfirmImportedLuaDialog, which have two anchors each (CENTER and TOP on UIParent,
-- Options/TellMeWhen_Options.xml) that the shared fitter does not take; the Screen Flash
-- animation, a texture made on UIParent itself (Components/EventHandlers/Animations/
-- Animations.lua); the Screen Shake animation's cached WorldFrame anchors (same file); TMW's own
-- drop-down lists, kept inside the whole spanned screen (Options/TMWUIDropDownMenu.lua);
-- frames that hang off a group or the editor; tooltips on their owners.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("TellMeWhen") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    TMW_CursorAnchor = { "CENTER", "CENTER", 0, 100 },                    -- GroupModule_GroupPosition/module.lua CheckState
    TellMeWhen_ConfigWarning = { "TOP", "TOP", 0, -60 },                  -- Options/TellMeWhen_Options.xml
    TellMeWhen_NoGroupsWarning = { "TOP", "TOP", 0, -180 },               -- Options/GroupConfig.xml
    TellMeWhen_DBRestoredNofication = { "CENTER", "CENTER", 0, 50 },      -- Options/TellMeWhen_Options.xml (the addon's spelling)
    TellMeWhen_CpuProfileDialog = { "CENTER", "CENTER", 0, 50 },          -- Options/TellMeWhen_Options.xml
    TellMeWhen_ChangelogStandalone = { "CENTER", "CENTER", 0, 0 },        -- Options/MainConfig.xml
    TellMeWhen_ColorPicker = { "CENTER", "CENTER", 0, 0 },                -- Options/TellMeWhen_Options.xml
})
local bridge = {}

-- ---------------------------------------------------------------------
-- Icon groups
-- ---------------------------------------------------------------------

local function tmw()
    local t = _G.TMW
    return type(t) == "table" and t or nil
end

local function shown(frame)
    return type(frame) == "table" and type(frame.IsShown) == "function" and frame:IsShown() == true
end

-- Groups are held while TellMeWhen is locked and its icon editor is closed (TellMeWhen.lua
-- TMW:LockToggle; Options/TellMeWhen_Options.lua IE). Otherwise every held group goes back to
-- its stored spot.
local function groupsHeld()
    local t = tmw()
    if not t or t.Locked ~= true then return false end
    return not (shown(_G.TellMeWhen_IconEditor) or shown(t.IE))
end

-- Icon groups can own protected buttons. Even an out-of-combat hook must stop
-- before the fitter reads an anchor during lockdown.
local function outOfCombatGroup(name)
    return function()
        if not InCombatLockdown() then return _G[name] end
    end
end

-- The group's stored point is still the untouched default (Components/Core/Group.lua
-- Group.GetSettings), so the CENTER 0,0 anchor is TellMeWhen's and not a fallback.
local function untouched(frame)
    if type(frame.GetSettings) ~= "function" then return false end
    local gs = frame:GetSettings()
    local p = type(gs) == "table" and gs.Point
    return type(p) == "table" and p.point == "CENTER" and p.relativePoint == "CENTER"
        and p.relativeTo == "UIParent" and Shared.Near(p.x, 0) and Shared.Near(p.y, 0)
end

local groups = Shared.NewAnchorFitter({}, groupsHeld)

-- TMW.profile and TMW.global hold the group frames by id (TellMeWhen.lua, Group:GetOrCreate).
local function learnGroups()
    if InCombatLockdown() then return end
    local t = tmw()
    if not t then return end
    for _, domain in ipairs({ "profile", "global" }) do
        local list = t[domain]
        if type(list) == "table" then
            for _, group in pairs(list) do
                local name = type(group) == "table" and type(group.GetName) == "function" and group:GetName()
                if type(name) == "string" and groups.spots[name] == nil then
                    groups:Add(name, {
                        "CENTER", "CENTER", 0, 0, get = outOfCombatGroup(name),
                        refit = true, when = untouched,
                    })
                end
            end
        end
    end
end

-- The editor opens from IE:Load (Options/TellMeWhen_Options.lua), loaded on demand: the groups
-- go back at once, before any of its fields can measure them.
local editorHooked = false
local function hookEditor()
    local t = tmw()
    local editor = t and t.IE
    if type(editor) ~= "table" then return end
    editorHooked = Shared.HookOnce(editor, "Load", "TellMeWhen", function() groups:Refresh() end)
end

-- ---------------------------------------------------------------------
-- Bridge
-- ---------------------------------------------------------------------

function bridge:Refresh(reason)
    pcall(learnGroups)
    if not editorHooked then pcall(hookEditor) end
    fitter:Refresh()
    groups:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("TellMeWhenAnchors", fitter) .. " " .. Shared.Describe("TellMeWhenGroups", groups)
end

if Shared.Register("TellMeWhen", bridge, fitter, { "TellMeWhen_Options" }) then bridge:Refresh("load") end
