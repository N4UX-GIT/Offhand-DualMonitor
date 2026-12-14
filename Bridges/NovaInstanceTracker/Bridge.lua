-- NovaInstanceTracker bridge (built into Offhand).
-- Nova Instance Tracker opens its windows at fixed spots measured from UIParent's centre
-- (NovaInstanceTracker.lua: instance log, alts, trade log, trade copy, copy paste, the two delete
-- confirmations, the raid lockouts window; Modules/LevelLog.lua: level log; Modules/LootReminder.lua:
-- loot reminder list and remnants; Modules/Options.lua: the "new in this version" notes). With
-- Offhand, UIParent spans every monitor, so those spots land on the seam between monitors. This
-- file moves each of them to the same spot of the game rectangle while it still sits at the
-- addon's own default (or where this file last put it). A window the player dragged is left alone.
--
-- The loot reminder text NITLootReminderFrame (Modules/LootReminder.lua) is a 1x1 frame on
-- UIParent's centre that the addon re-anchors on every frame of its bounce animation, from the
-- spot it captured when the frame was made, and again from its own settings. The fitter cannot
-- hold it, so this file post-hooks the frame's SetPoint: every centre anchor the addon writes is
-- shifted by the game rectangle's offset from the screen centre. The player cannot drag it.
--
-- Left alone: the minimap/broker tooltips (LibDBIcon, GameTooltip on the minimap button), the
-- per-line tooltips and the post-stats menu that follow the cursor, the Blizzard options panel
-- (AceConfigDialog AddToBlizOptions) and the StaticPopup used to reset trade data.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("NovaInstanceTracker") then return end

-- frame name -> { point, relativePoint, x, y }: Nova Instance Tracker's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    NITInstanceFrame = { "CENTER", "CENTER", 0, 100 },               -- NovaInstanceTracker.lua (also Options.lua reset)
    NITAltsFrame = { "CENTER", "CENTER", 0, 100 },                   -- NovaInstanceTracker.lua
    NITTradeLogFrame = { "CENTER", "CENTER", 20, 120 },              -- NovaInstanceTracker.lua
    NITTradeCopyFrame = { "CENTER", "CENTER", -70, 150 },            -- NovaInstanceTracker.lua
    NITCopyFrame = { "CENTER", "CENTER", -100, 100 },                -- NovaInstanceTracker.lua (no parent)
    NITInstanceFrameDC = { "CENTER", "CENTER", 0, 200 },             -- NovaInstanceTracker.lua delete confirm
    NITCharsFrameDC = { "CENTER", "CENTER", 0, 200 },                -- NovaInstanceTracker.lua delete confirm
    NRCLockoutsFrame = { "TOP", "CENTER", 0, 270 },                  -- NovaInstanceTracker.lua openLockoutsFrame
    NITLevelLogFrame = { "CENTER", "CENTER", 0, 100 },               -- Modules/LevelLog.lua
    NITLootReminderListFrame = { "CENTER", "CENTER", 0, 100 },       -- Modules/LootReminder.lua
    NITRemantsFrame = { "CENTER", "CENTER", 0, 100 },                -- Modules/LootReminder.lua
    NovaInstanceTrackerUpdateNotesFrame = { "TOP", "CENTER", 30, 200 },   -- Modules/Options.lua loadNewVersionFrame
})
local bridge = {}

-- ---------------------------------------------------------------------
-- Loot reminder text
-- ---------------------------------------------------------------------

local REMINDER = "NITLootReminderFrame"

local hooked                     -- the reminder frame whose SetPoint is hooked
local base, given                -- the addon's last centre offsets, and the offsets this file gave
local busy = false
local shifts = 0

-- Shifts the reminder's single centre anchor by the game rectangle's offset. An anchor equal to
-- the one this file gave is recomputed from the addon's own offsets (the geometry may have changed).
local function placeReminder(f)
    if busy or f:GetNumPoints() ~= 1 then return end
    local point, rel, relPoint, x, y = f:GetPoint(1)
    if point ~= "CENTER" or relPoint ~= "CENTER" or (rel ~= nil and rel ~= UIParent) then return end
    if type(x) ~= "number" or type(y) ~= "number" then return end
    if not (given and Shared.Near(x, given[1]) and Shared.Near(y, given[2]) and base) then
        base = { x, y }
    end
    local scale, uiScale = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(scale) ~= "number" or scale <= 0 or type(uiScale) ~= "number" or uiScale <= 0 then return end
    local dx, dy = Shared.PointDelta("CENTER")
    local k = uiScale / scale
    local nx, ny = base[1] + dx * k, base[2] + dy * k
    if Shared.Near(x, nx) and Shared.Near(y, ny) then given = { nx, ny }; return end
    busy = true
    local ok = API.UpdateBridgePoint("NovaInstanceTracker", "reminder", f, {"CENTER", UIParent, "CENTER", nx, ny})
    busy = false
    if ok then given, shifts = { nx, ny }, shifts + 1 end
end

local function hookReminder()
    local f = _G[REMINDER]
    if type(f) ~= "table" or type(f.SetPoint) ~= "function" or type(f.GetPoint) ~= "function" then return end
    if f.IsForbidden and f:IsForbidden() then return end
    if f == hooked then
        placeReminder(f)
        return
    end
    if hooked then return end
    hooked = f
    hooksecurefunc(f, "SetPoint", function(frame)
        if busy then return end
        pcall(placeReminder, frame)
    end)
    placeReminder(f)
end

-- ---------------------------------------------------------------------
-- Bridge
-- ---------------------------------------------------------------------

function bridge:Refresh(reason)
    fitter:Refresh()
    pcall(hookReminder)
end

function bridge:GetDiagnostics()
    return Shared.Describe("NovaInstanceTrackerAnchors", fitter)
        .. " NovaInstanceTrackerReminder=" .. (hooked and tostring(shifts) or "-")
end

Shared.Start("NovaInstanceTracker", bridge, fitter)
