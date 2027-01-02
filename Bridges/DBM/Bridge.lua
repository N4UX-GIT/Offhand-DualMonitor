-- Deadly Boss Mods bridge (built into Offhand).
-- DBM places its warnings, timers and helper windows with one anchor on UIParent's centre, top or
-- top-right. With Offhand, UIParent spans every monitor, so those spots land on the seam between
-- monitors, and the timer bars (top-right) land on the far monitor:
-- - raid warnings DBMWarning and special warnings DBMSpecialWarning (Announce.lua, SpecialWarning.lua,
--   defaults from CoreOptions.lua), the info frame, range frame and radar, the arrow (DBM-InfoFrame.lua,
--   DBM-RangeCheck.lua, DBM-Arrow.lua), the link, update and notes popups, raid checks and battle res
--   windows (Hyperlinks.lua, UpdateReminder.lua, Notes.lua, RaidChecks.lua, BattleRezTimer.lua), the
--   options window DBM_GUI_OptionsFrame (DBM-GUI MainFrame.lua) and the mod options dialog
--   DBM_GUI_ModOptions (DBM-GUI modules/PanelPrototype.lua),
-- - the two unnamed bar anchors of DBM-StatusBarTimers (DBT.lua: small bars TOPRIGHT -223,-260, huge
--   bars CENTER 0,-120), found through the live bars in DBT.bars: every bar frame is a child of the
--   small anchor, and an enlarged bar hangs on the huge anchor.
-- This file moves each of them to the same spot of the game rectangle while it still sits at DBM's
-- default (or where this file last put it). DBT also saves both anchors on every mouse-up on a bar
-- (DBT:SavePosition), not only after a drag, which would write the moved spot into the profile; so
-- while an anchor still sits where this file put it and the profile holds that spot, the saved spot
-- is set back to DBT's default (a saved spot on each spot, kept from a post-hook of SavePosition).
-- The full-screen flash DBMFlash (DBM-Flash.lua, SetAllPoints(UIParent)) is fitted to the game
-- rectangle by the shared rect fitter.
-- A frame the player dragged is left alone. Not handled: the opt-in text timers and the zone popup
-- (unnamed locals of DBM-TextTimers.lua and AnnoyingPopup.lua), the options import popup
-- (DBM-GUI.lua), the debug log window drawn by the embedded LibExfiltrator (DevTools.lua), and
-- boss-module frames such as the Thaddius arrows of DBM-Raids-Vanilla.
-- Read against Deadly Boss Mods 12.1.31.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("DBM-Core") then return end

local SMALL, HUGE = "DBT small bars", "DBT huge bars"
local smallAnchor, hugeAnchor

-- DBT:SavePosition writes each bar anchor's GetPoint(1) into DBT.Options, and Rearrange uses the
-- saved point as both point and relative point (DBT.lua).
local function savedIn(pointKey, xKey, yKey, point)
    return {
        read = function()
            local options = _G.DBT and _G.DBT.Options
            if type(options) ~= "table" or options[pointKey] ~= point then return nil end
            return options[xKey], options[yKey]
        end,
        write = function(x, y)
            local options = _G.DBT.Options
            options[pointKey], options[xKey], options[yKey] = point, x, y
        end,
    }
end

local fitter = Shared.NewAnchorFitter({
    DBMWarning = { "CENTER", "CENTER", 0, 260 },                -- Announce.lua UpdateWarningOptions, CoreOptions.lua
    DBMSpecialWarning = { "CENTER", "CENTER", 0, 75 },          -- SpecialWarning.lua, CoreOptions.lua
    DBMInfoFrame = { "CENTER", "CENTER", 75, -75 },             -- DBM-InfoFrame.lua, CoreOptions.lua
    DBMRangeCheck = { "CENTER", "CENTER", 50, -50 },            -- DBM-RangeCheck.lua, CoreOptions.lua
    DBMRangeCheckRadar = { "CENTER", "CENTER", 100, -100 },     -- DBM-RangeCheck.lua, CoreOptions.lua
    DBMArrow = { "TOP", "TOP", 0, -150 },                       -- DBM-Arrow.lua LoadPosition, CoreOptions.lua
    DBMHyperLinks = { "TOP", "TOP", 0, -200 },                  -- Hyperlinks.lua
    DBMUpdateReminder = { "TOP", "TOP", 0, -230 },              -- UpdateReminder.lua
    DBMNotesEditor = { "TOP", "TOP", 0, -230 },                 -- Notes.lua
    DBMRaidChecksFrame = { "CENTER", "CENTER", 0, 170 },        -- RaidChecks.lua defaultPosition, CoreOptions.lua
    DBMBattleRezTimerFrame = { "CENTER", "CENTER", 0, 100 },    -- BattleRezTimer.lua ApplyPosition
    DBM_GUI_OptionsFrame = { "CENTER", "CENTER", 0, 0 },        -- DBM-GUI MainFrame.lua, when no GUIPoint is saved
    DBM_GUI_ModOptions = { "CENTER", "CENTER", 0, 0 },          -- DBM-GUI modules/PanelPrototype.lua createModOptionsDialog
    [SMALL] = { "TOPRIGHT", "TOPRIGHT", -223, -260, get = function() return smallAnchor end,     -- DBT.lua DefaultOptions, Rearrange
        saved = savedIn("TimerPoint", "TimerX", "TimerY", "TOPRIGHT") },
    [HUGE] = { "CENTER", "CENTER", 0, -120, get = function() return hugeAnchor end,              -- DBT.lua DefaultOptions, Rearrange
        saved = savedIn("HugeTimerPoint", "HugeTimerX", "HugeTimerY", "CENTER") },
})
local bridge = {}

-- ---------------------------------------------------------------------
-- Timer bar anchors
-- ---------------------------------------------------------------------

-- DBT's bar anchors are unnamed children of UIParent.
local function isAnchor(f)
    return type(f) == "table" and f ~= UIParent and type(f.GetName) == "function" and f:GetName() == nil
        and type(f.GetParent) == "function" and f:GetParent() == UIParent
end

-- Looks through the live bars (a short list) until both anchors are known.
local function findAnchors()
    if smallAnchor and hugeAnchor then return end
    local dbt = _G.DBT
    if type(dbt) ~= "table" or type(dbt.bars) ~= "table" then return end
    for bar in pairs(dbt.bars) do
        local frame = type(bar) == "table" and not bar.dummy and bar.frame
        if type(frame) == "table" and type(frame.GetParent) == "function" then
            if not smallAnchor and isAnchor(frame:GetParent()) then smallAnchor = frame:GetParent() end
            if not hugeAnchor and bar.enlarged and not bar.isHidden and frame:GetNumPoints() >= 1 then
                local _, rel = frame:GetPoint(1)
                if smallAnchor and rel ~= smallAnchor and isAnchor(rel) then hugeAnchor = rel end
            end
        end
        if smallAnchor and hugeAnchor then return end
    end
end

-- ---------------------------------------------------------------------
-- Bridge
-- ---------------------------------------------------------------------

-- DBM-Flash.lua: SetAllPoints(UIParent).
local rect = Shared.NewRectFitter({ Flash = "DBMFlash" }, "DBM")

-- A save at logout or on a click (no drag) would write the moved spot into the profile.
local function onSave()
    fitter:KeepSaved(SMALL)
    fitter:KeepSaved(HUGE)
end

function bridge:Refresh(reason)
    pcall(findAnchors)
    fitter:Refresh()
    local dbt = _G.DBT
    if type(dbt) == "table" then
        Shared.HookOnce(dbt, "SavePosition", "DBM", onSave)
        -- Rearrange puts both anchors back at the profile's spot (profile change, options load).
        Shared.HookOnce(dbt, "Rearrange", "DBM", function() fitter:Refresh() end)
    end
    rect:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("DBMAnchors", fitter)
        .. " DBMBarAnchors=" .. ((smallAnchor and 1 or 0) + (hugeAnchor and 1 or 0))
        .. " DBMBarSaves=" .. tostring(fitter.saves)
        .. " DBMFlash=" .. (rect:State("Flash") == "game" and "game" or "-")
end

Shared.Start("DBM", bridge, fitter, { "DBM-Core", "DBM-StatusBarTimers", "DBM-GUI" })
