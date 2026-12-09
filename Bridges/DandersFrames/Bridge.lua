-- DandersFrames bridge (built into Offhand). Read from source only, never run in a live client.
-- DandersFrames places its party and raid frames, alerts, settings window and dialogs on
-- UIParent's centre, which with Offhand is the seam between monitors:
-- - the party container DandersFramesContainer (Frames/Init.lua, Frames/Position.lua
--   UpdateContainerPosition: CENTER -> UIParent CENTER x / s, y / s, the record { CENTER, 0, -325 }
--   of Core/Config.lua divided by the container scale s = frameScale) and the raid container
--   DandersRaidFramesContainer (Init.lua, Position.lua UpdateRaidContainerPosition: the record
--   { CENTER, -6.67, -25 } plus DF:GetRaidContainerOffset(), divided likewise). Both are put back
--   at the record on every layout, profile and roster pass (Init.lua, Core.lua FullProfileRefresh);
--   a record is written only when the player moves the frames, never on hide or logout,
-- - the Options test containers DandersTestPartyContainer and DandersTestRaidContainer
--   (DandersFrames_Options/TestMode/TestFramePool.lua: the same spots),
-- - the incoming-spell alerts DandersFramesPersonalTargetedSpells (Features/TargetedSpells.lua
--   GetPersonalContainerPoint: the record 0,-150 moved against the growth direction) and
--   DandersFramesTargetedListContainer (TargetedSpells.lua TargetedList_LayoutBars: 0,-10 on every
--   render pass), the cast history and the nickname conflict alert (TargetedSpells.lua,
--   Features/Nicknames.lua: CENTER),
-- - the DandersUI popup DFPopupFrame (DandersUI/Popup.lua: CENTER again on every show) and colour
--   picker DFColorPickerTest (DandersUI/ColorPicker.lua: CENTER on its first open of a session),
-- - the Options companion's settings window, test panel and dialogs (DandersFrames_Options:
--   GUI/Panel.lua, TestMode/TestMode.lua CENTER 300,0, ClickCasting/UI/Dialogs.lua,
--   AuraDesigner/UI/Options.lua, GUI/Pages/NicknamesPicker.lua), including the two unnamed
--   click-cast popups kept in DandersFrames.ClickCast (a new frame on every call).
-- This file moves each of them to the same spot of the game rectangle while it still sits at the
-- addon's default (or where this file last put it). The two containers are protected (secure
-- headers inside), so the shared helper hooks neither of them: they are only looked at out of
-- combat, and their own SetPoint is post-hooked here so the addon's re-anchor is fitted again at
-- once. In combat nothing of them is touched; the first tick after combat catches up.
-- Known limitation: both of the addon's movers save "record at drag start + visual movement"
-- (DandersMover/Session.lua, Frames/Position.lua permanent handle), so a container this file holds
-- on Mainhand jumps back by the Mainhand shift the first time the player moves it. Nothing here
-- writes the addon's saved position (DandersFramesDB_v2) to avoid that.
-- Left alone: frames the player moved; raid auto layouts with their own raidAnchorX/Y; the
-- pinned sets (Features/PinnedFrames.lua, anchored by their growth corner); the Unit Frames
-- module (DandersFrames_UnitFrames, records solved by DandersMover against each other); the
-- full-screen catchers (DFKeybindCapture, picker overlays, the permanent mover's closer); dialogs
-- centred on the settings window; the pet group container, permanent mover handles, tooltips,
-- DFHovercastButton, ColorPickerFrame and the /df debug tools.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("DandersFrames") then return end

local function addon()                               -- Core/Config.lua: DandersFrames = DF
    local df = _G.DandersFrames
    return type(df) == "table" and df or nil
end

local function scaleOf(f)
    local s = f:GetScale()
    return (type(s) == "number" and s > 0) and s or 1
end

-- Frames/Position.lua UpdateContainerPosition: the record { CENTER, 0, -325 } (Core/Config.lua
-- position) divided by the container's own scale.
local function partyDefault(f)
    local s = scaleOf(f)
    return 0, -325 / s
end

-- Frames/Position.lua UpdateRaidContainerPosition: the record { CENTER, -6.666610717773438, -25 }
-- (Core/Config.lua raid position) plus DF:GetRaidContainerOffset(), divided by the scale.
local function raidDefault(f)
    local s = scaleOf(f)
    local ax, ay = 0, 0
    local df = addon()
    if df and type(df.GetRaidContainerOffset) == "function" then
        local x, y = df:GetRaidContainerOffset()
        if type(x) == "number" and type(y) == "number" then ax, ay = x, y end
    end
    return (-6.666610717773438 + ax) / s, (-25 + ay) / s
end

-- Features/TargetedSpells.lua GetPersonalContainerPoint for the record 0,-150, with the
-- addon's own fallbacks.
local function personalDefault()
    local df = addon()
    if not df or type(df.GetPersonalTargetedDB) ~= "function" then return nil end
    local db = df:GetPersonalTargetedDB()
    if type(db) ~= "table" then return nil end
    local size = tonumber(db.personalTargetedSpellSize) or 40
    local scale = tonumber(db.personalTargetedSpellScale) or 1
    local maxIcons = tonumber(db.personalTargetedSpellMaxIcons) or 5
    local spacing = tonumber(db.personalTargetedSpellSpacing) or 4
    local half = (maxIcons - 1) / 2 * (size * scale + spacing * scale)
    local growth = db.personalTargetedSpellGrowth or "RIGHT"
    local x, y = 0, -150
    if growth == "RIGHT" then x = x - half
    elseif growth == "LEFT" then x = x + half
    elseif growth == "UP" then y = y - half
    elseif growth == "DOWN" then y = y + half end
    return x, y
end

-- The group containers hold secure headers: looked at only out of combat.
local function outOfCombat(name)
    return function()
        if InCombatLockdown() then return nil end
        local f = _G[name]
        return type(f) == "table" and f or nil
    end
end

-- DandersFrames_Options/ClickCasting/UI/Dialogs.lua: CC.conflictPopup, CC.blizzardWarningPopup.
local function clickCast(field)
    return function()
        local df = addon()
        local cc = df and df.ClickCast
        local f = type(cc) == "table" and cc[field]
        if type(f) == "table" and type(f.GetPoint) == "function" then return f end
        return nil
    end
end

local CONTAINERS = { "DandersFramesContainer", "DandersRaidFramesContainer" }

local fitter = Shared.NewAnchorFitter({
    -- Group frames: protected, re-anchored on every layout pass (SetPoint hooks below).
    DandersFramesContainer = { "CENTER", "CENTER", default = partyDefault,
        get = outOfCombat("DandersFramesContainer") },                                  -- Frames/Init.lua, Frames/Position.lua UpdateContainerPosition
    DandersRaidFramesContainer = { "CENTER", "CENTER", default = raidDefault,
        get = outOfCombat("DandersRaidFramesContainer") },                              -- Frames/Init.lua, Frames/Position.lua UpdateRaidContainerPosition
    DandersTestPartyContainer = { "CENTER", "CENTER", default = partyDefault, refit = true },   -- DandersFrames_Options/TestMode/TestFramePool.lua
    DandersTestRaidContainer = { "CENTER", "CENTER", default = raidDefault, refit = true },     -- TestFramePool.lua, Frames/Position.lua

    -- Alerts (both targeted displays ship switched off).
    DandersFramesPersonalTargetedSpells = { "CENTER", "CENTER", default = personalDefault, refit = true },   -- Features/TargetedSpells.lua
    DandersFramesTargetedListContainer = { "CENTER", "CENTER", 0, -10, refit = true },  -- Features/TargetedSpells.lua TargetedList_LayoutBars
    DFNicknameConflictPopup = { "CENTER", "CENTER", 0, 0 },                             -- Features/Nicknames.lua
    DFCastHistoryFrame = { "CENTER", "CENTER", 0, 0 },                                  -- Features/TargetedSpells.lua

    -- DandersUI (embedded library).
    DFPopupFrame = { "CENTER", "CENTER", 0, 0, refit = true },                          -- DandersUI/Popup.lua, CENTER again on every show
    DFColorPickerTest = { "CENTER", "CENTER", 0, 0 },                                   -- DandersUI/ColorPicker.lua, first open of a session

    -- Options companion (load on demand).
    DandersFramesGUI = { "CENTER", "CENTER", 0, 0 },                                    -- DandersFrames_Options/GUI/Panel.lua, unless a position is stored
    DandersFramesTestPanel = { "CENTER", "CENTER", 300, 0 },                            -- DandersFrames_Options/TestMode/TestMode.lua
    DFClickCastingImportPopup = { "CENTER", "CENTER", 0, 0 },                           -- DandersFrames_Options/ClickCasting/UI/Dialogs.lua
    DFClickCastConflictPopup = { "CENTER", "CENTER", 0, 0, get = clickCast("conflictPopup") },          -- Dialogs.lua ShowClickCastConflictPopup (unnamed)
    DFBlizzardClickCastWarning = { "CENTER", "CENTER", 0, 0, get = clickCast("blizzardWarningPopup") }, -- Dialogs.lua ShowBlizzardClickCastWarning (unnamed)
    DFMacroEditorDialog = { "CENTER", "CENTER", 0, 50 },                                -- Dialogs.lua ShowMacroEditorDialog
    DFIconPickerDialog = { "CENTER", "CENTER", 0, 50 },                                 -- Dialogs.lua ShowIconPickerDialog
    DFImportMacroDialog = { "CENTER", "CENTER", 0, 50 },                                -- Dialogs.lua ShowImportMacroDialog
    DFQuickMacroDialog = { "CENTER", "CENTER", 0, 50 },                                 -- Dialogs.lua ShowQuickMacroDialog
    DFADBuffPopup = { "CENTER", "CENTER", 0, 0 },                                       -- DandersFrames_Options/AuraDesigner/UI/Options.lua
    DFURLPopup = { "CENTER", "CENTER", 0, 0 },                                          -- DandersFrames_Options/GUI/Panel.lua ShowURLPopup
    DFNicknamePicker = { "CENTER", "CENTER", 0, 0 },                                    -- DandersFrames_Options/GUI/Pages/NicknamesPicker.lua
})
local bridge = {}

-- The helper hooks no protected frame, so each container's own SetPoint is post-hooked here:
-- the addon's ClearAllPoints + SetPoint back to the record is fitted again at once. The fitter's
-- own SetPoint runs with fitter.fitting set and is ignored. Out of combat only, like the fit.
local function hookContainers()
    if InCombatLockdown() then return end
    for _, name in ipairs(CONTAINERS) do
        local f = _G[name]
        if type(f) == "table" then
            Shared.HookOnce(f, "SetPoint", "DandersFrames", function()
                if fitter.fitting then return end
                if fitter:Fit(name) then fitter.refits = fitter.refits + 1 end
            end)
        end
    end
end

-- The click-cast popups are new frames on every call: fitted as they open, not on the next tick.
local function hookClickCast()
    local df = addon()
    local cc = df and df.ClickCast
    if type(cc) ~= "table" then return end
    Shared.HookOnce(cc, "ShowClickCastConflictPopup", "DandersFrames", function()
        fitter:Watch("DFClickCastConflictPopup")
    end)
    Shared.HookOnce(cc, "ShowBlizzardClickCastWarning", "DandersFrames", function()
        fitter:Watch("DFBlizzardClickCastWarning")
    end)
end

function bridge:Refresh(reason)
    pcall(hookContainers)
    pcall(hookClickCast)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("DandersFramesAnchors", fitter)
end

-- The load-on-demand options folder, whose windows are listed here.
if Shared.Register("DandersFrames", bridge, fitter, { "DandersFrames_Options" }) then bridge:Refresh("load") end
