-- MRT (Method Raid Tools) bridge (built into Offhand).
-- Method Raid Tools places its windows and raid displays at fixed spots on UIParent's centre or
-- top: the options window MRTOptionsFrame (Options.lua), the fight log GMRTBWInterfaceFrame
-- (BossWatcher.lua), the send-to-chat window MRTToChatWindow (Functions.lua), the battle res
-- tracker MRTBattleRes (BattleRes.lua), the raid marks bar MRTMarksBar (MarksBar.lua), the combat
-- timer MRTCombatTimer (Timers.lua), the note windows MRTNote and MRTNotePersonal (Note.lua), and
-- the unnamed ready check window, raid cooldowns frame, reminder text and bar anchors and the two
-- share popups that the addon keeps in its module tables (RaidCheck.lua, ExCD2.lua, Reminder.lua,
-- VisNote.lua). With Offhand, UIParent spans every monitor, so those spots land on the seam between
-- monitors. This file moves each of them to the same spot of the game rectangle while it still
-- sits at the addon's own default (or where this file last put it); the addon's "reset position"
-- buttons put a frame back at that default and it moves again.
-- Once the player drags a frame, MRT saves its GetLeft()/GetTop() and restores it as TOPLEFT ->
-- BOTTOMLEFT; the fitter no longer matches it and leaves it alone.
-- Left alone: the many ExLib popups (ELib:Popup, centred or opened at the cursor) inside the options
-- window, the easter egg overlay in Options.lua, the minimap button and the StaticPopups.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("MRT") then return end

-- A frame MRT keeps in one of its modules: GMRT.A[module][field].
local function moduleFrame(module, field)
    return function()
        local mrt = _G.GMRT
        local modules = type(mrt) == "table" and mrt.A
        local m = type(modules) == "table" and modules[module]
        local f = type(m) == "table" and m[field]
        return type(f) == "table" and f or nil
    end
end

-- frame name (or label) -> { point, relativePoint, x, y }: MRT's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    MRTOptionsFrame = { "CENTER", "CENTER", 0, 0 },                   -- Options.lua
    GMRTBWInterfaceFrame = { "CENTER", "CENTER", 0, 0 },              -- BossWatcher.lua
    MRTToChatWindow = { "CENTER", "CENTER", 0, 0 },                   -- Functions.lua CreateChatWindow
    MRTBattleRes = { "TOP", "TOP", 0, -200 },                         -- BattleRes.lua
    MRTMarksBar = { "CENTER", "CENTER", 0, 0 },                       -- MarksBar.lua (also its reset button)
    MRTCombatTimer = { "CENTER", "CENTER", 0, 0 },                    -- Timers.lua (also its reset button)
    MRTNote = { "TOPLEFT", "CENTER", -150, 250 },                     -- Note.lua NoteWindow_UpdateVisual
    MRTNotePersonal = { "TOPLEFT", "CENTER", -150, 250 },             -- Note.lua NoteWindow_UpdateVisual
    ["RaidCheck.frame"] = { "CENTER", "CENTER", 0, 0, get = moduleFrame("RaidCheck", "frame") },        -- RaidCheck.lua
    ["ExCD2.frame"] = { "CENTER", "CENTER", 0, 0, get = moduleFrame("ExCD2", "frame") },                -- ExCD2.lua
    ["Reminder2.frame"] = { "CENTER", "TOP", 0, -100, get = moduleFrame("Reminder2", "frame") },        -- Reminder.lua
    ["Reminder2.frameBars"] = { "CENTER", "TOP", 0, -250, get = moduleFrame("Reminder2", "frameBars") },   -- Reminder.lua
    ["Reminder2.popup"] = { "RIGHT", "CENTER", -200, 0, get = moduleFrame("Reminder2", "popup") },      -- Reminder.lua
    ["VisNote.popup"] = { "RIGHT", "CENTER", -200, 0, get = moduleFrame("VisNote", "popup") },          -- VisNote.lua
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("MRTAnchors", fitter)
end

if Shared.Register("MRT", bridge, fitter) then bridge:Refresh("load") end
