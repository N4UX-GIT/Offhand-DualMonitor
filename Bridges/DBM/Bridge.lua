-- Deadly Boss Mods bridge (built into Offhand).
-- DBM places its warnings, timers and helper windows with one anchor on UIParent's centre, top or
-- top-right. With Offhand, UIParent spans every monitor, so those spots land on the seam between
-- monitors, and the timer bars (top-right) land on the far monitor:
-- - raid warnings DBMWarning and special warnings DBMSpecialWarning (Announce.lua, SpecialWarning.lua,
--   defaults from CoreOptions.lua), the info frame, range frame and radar, the arrow (DBM-InfoFrame.lua,
--   DBM-RangeCheck.lua, DBM-Arrow.lua), the link, update and notes popups, the debug log, raid checks
--   and battle res windows (Hyperlinks.lua, UpdateReminder.lua, Notes.lua, DevTools.lua, RaidChecks.lua,
--   BattleRezTimer.lua) and the options window DBM_GUI_OptionsFrame (DBM-GUI MainFrame.lua),
-- - the two unnamed bar anchors of DBM-StatusBarTimers (DBT.lua: small bars TOPRIGHT -223,-260, huge
--   bars CENTER 0,-120), found through the live bars in DBT.bars: every bar frame is a child of the
--   small anchor, and an enlarged bar hangs on the huge anchor.
-- This file moves each of them to the same spot of the game rectangle while it still sits at DBM's
-- default (or where this file last put it). DBT also saves both anchors on every mouse-up on a bar
-- (DBT:SavePosition), not only after a drag, which would write the moved spot into the profile; so
-- while an anchor still sits where this file put it, the saved spot is set back to DBT's default.
-- The full-screen flash DBMFlash (DBM-Flash.lua, SetAllPoints(UIParent)) is fitted to the game rectangle.
-- A frame the player dragged is left alone. Not handled: the opt-in text timers and the zone popup
-- (unnamed locals of DBM-TextTimers.lua and AnnoyingPopup.lua), the options import popup
-- (DBM-GUI.lua), and boss-module frames such as the Thaddius arrows of DBM-Raids-Vanilla.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("DBM-Core") then return end

local SMALL, HUGE = "DBT small bars", "DBT huge bars"
local smallAnchor, hugeAnchor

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
    DBMDebugLogFrame = { "CENTER", "CENTER", 0, 0 },            -- DevTools.lua
    DBMRaidChecksFrame = { "CENTER", "CENTER", 0, 170 },        -- RaidChecks.lua defaultPosition, CoreOptions.lua
    DBMBattleRezTimerFrame = { "CENTER", "CENTER", 0, 100 },    -- BattleRezTimer.lua ApplyPosition
    DBM_GUI_OptionsFrame = { "CENTER", "CENTER", 0, 0 },        -- DBM-GUI MainFrame.lua, when no GUIPoint is saved
    [SMALL] = { "TOPRIGHT", "TOPRIGHT", -223, -260, get = function() return smallAnchor end },   -- DBT.lua DefaultOptions, Rearrange
    [HUGE] = { "CENTER", "CENTER", 0, -120, get = function() return hugeAnchor end },            -- DBT.lua DefaultOptions, Rearrange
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

local hookedDBT = false
local barSaves = 0

-- DBT:SavePosition writes both anchors' GetPoint(1) into DBT.Options.
local function keepDefaults()
    local options = _G.DBT and _G.DBT.Options
    if type(options) ~= "table" then return end
    if fitter:Holds(SMALL) then
        local spot = fitter.spots[SMALL]
        options.TimerPoint, options.TimerX, options.TimerY = spot[1], spot[3], spot[4]
        barSaves = barSaves + 1
    end
    if fitter:Holds(HUGE) then
        local spot = fitter.spots[HUGE]
        options.HugeTimerPoint, options.HugeTimerX, options.HugeTimerY = spot[1], spot[3], spot[4]
        barSaves = barSaves + 1
    end
end

local function hookDBT()
    local dbt = _G.DBT
    if type(dbt) ~= "table" or type(dbt.SavePosition) ~= "function" or type(dbt.Rearrange) ~= "function" then return end
    hooksecurefunc(dbt, "SavePosition", function() pcall(keepDefaults) end)
    -- Rearrange puts both anchors back at the profile's spot (profile change, options load).
    hooksecurefunc(dbt, "Rearrange", function() fitter:Refresh() end)
    hookedDBT = true
end

-- ---------------------------------------------------------------------
-- Full-screen flash
-- ---------------------------------------------------------------------

local FLASH = "DBMFlash"
local FULL = { { "TOPLEFT", "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0 } }   -- SetAllPoints(UIParent)
local flashLast

-- True when the frame has exactly the anchors in want, in any order, all on UIParent.
local function anchorsAre(frame, want)
    if frame:GetNumPoints() ~= #want then return false end
    for _, w in ipairs(want) do
        local found = false
        for i = 1, #want do
            local point, rel, relPoint, x, y = frame:GetPoint(i)
            if point == w[1] and relPoint == w[2] and (rel == nil or rel == UIParent)
                and Shared.Near(x, w[3]) and Shared.Near(y, w[4]) then found = true end
        end
        if not found then return false end
    end
    return true
end

-- Only while the flash fills UIParent as DBM made it, or sits where this file put it.
local function fitFlash()
    local frame = _G[FLASH]
    if type(frame) ~= "table" or type(frame.GetPoint) ~= "function" then return end
    if (frame.IsForbidden and frame:IsForbidden()) or (frame.IsProtected and frame:IsProtected()) then return end
    local scale, base = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(scale) ~= "number" or scale <= 0 or type(base) ~= "number" or base <= 0 then return end
    local full = anchorsAre(frame, FULL)
    if not full and not (flashLast and anchorsAre(frame, flashLast)) then
        flashLast = nil
        return
    end
    if not Shared.IsSpanned() then
        if full then return end
        frame:ClearAllPoints()
        frame:SetAllPoints(UIParent)
        flashLast = nil
        return
    end
    local k = base / scale
    local l, b, r, t = Shared.GameRect()
    local want = { { "BOTTOMLEFT", "BOTTOMLEFT", l * k, b * k }, { "TOPRIGHT", "BOTTOMLEFT", r * k, t * k } }
    if anchorsAre(frame, want) then
        flashLast = want
        return
    end
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", want[1][3], want[1][4])
    frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", want[2][3], want[2][4])
    flashLast = want
end

-- ---------------------------------------------------------------------
-- Bridge
-- ---------------------------------------------------------------------

function bridge:Refresh(reason)
    pcall(findAnchors)
    fitter:Refresh()
    if not hookedDBT then pcall(hookDBT) end
    pcall(fitFlash)
end

function bridge:GetDiagnostics()
    return Shared.Describe("DBMAnchors", fitter)
        .. " DBMBarAnchors=" .. ((smallAnchor and 1 or 0) + (hugeAnchor and 1 or 0))
        .. " DBMBarSaves=" .. tostring(barSaves)
        .. " DBMFlash=" .. (flashLast and "game" or "-")
end

if Shared.Register("DBM", bridge, fitter) then bridge:Refresh("load") end
