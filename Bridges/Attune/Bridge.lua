-- Attune bridge (built into Offhand).
-- Attune places two of its own frames on UIParent's edges (Attune.lua). With Offhand, UIParent spans
-- every monitor, so those spots land on the far monitor or on the seam between monitors:
-- - the next-steps window Attune_NextFrame: TOPRIGHT -> UIParent TOPRIGHT -40,-220 until the player
--   moves it, then the spot Attune saved in Attune_DB.nextFrame,
-- - the sync progress box Attune_SyncProgress_Frame: BOTTOM -> UIParent BOTTOM 0,150.
-- This file moves each of them to the same spot of the game rectangle while it still sits at Attune's
-- default (or where this file last put it).
-- Attune saves the next-steps window's anchor at logout, after a drag and after a resize
-- (Attune_NextFrameSave). While this file holds the window and the saved spot holds the moved
-- offsets, the default offsets are saved instead (a saved spot, also kept from a post-hook of
-- Attune_NextFrameSave), so the next login starts from Attune's default and follows the current game
-- monitor.
-- The next-steps rows pick their tooltip side from half of UIParent:GetWidth() (Attune_NextFrameTip);
-- on the game monitor the side is corrected to the game rectangle's own middle.
-- Left alone on purpose: the main window and the raid planner (AceGUI Frame containers), the options
-- (AceConfigDialog), the minimap button (LibDBIcon), Attune's StaticPopups, the quest reward panel
-- that slides left when UIParent:GetWidth() leaves no room (rewardUi.Attune_FitRewardFrame, local),
-- and dragged windows that still overlap a display.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Attune") then return end

local NEXT = "Attune_NextFrame"

-- The next-steps window's saved spot: Attune_DB.nextFrame = { point, rel, x, y, ... } (Attune.lua
-- Attune_NextFrameSave).
local function savedPos()
    local db = _G.Attune_DB
    local pos = type(db) == "table" and db.nextFrame
    if type(pos) ~= "table" or pos.point ~= "TOPRIGHT" or pos.rel ~= "TOPRIGHT" then return nil end
    return pos
end

local fitter = Shared.NewAnchorFitter({
    Attune_NextFrame = { "TOPRIGHT", "TOPRIGHT", -40, -220, saved = {        -- Attune.lua
        read = function()
            local pos = savedPos()
            if pos then return pos.x, pos.y end
        end,
        write = function(x, y)
            local pos = savedPos()
            if pos then pos.x, pos.y = x, y end
        end,
    } },
    Attune_SyncProgress_Frame = { "BOTTOM", "BOTTOM", 0, 150 },        -- Attune.lua
})
local bridge = {}

local tips = 0
local rescues = 0

-- A mixed-height span can contain empty space inside UIParent. Only reclaim
-- Attune's own saved anchor, never an in-progress drag or another addon's anchor.
local function recoverTracker()
    local f, db = _G[NEXT], _G.Attune_DB
    local pos = type(db) == "table" and db.nextFrame
    if type(pos) ~= "table" or db.showNextSteps == false or type(f) ~= "table"
        or (f.IsForbidden and f:IsForbidden()) or not f.placed or not f:IsShown()
        or InCombatLockdown() or f:GetNumPoints() ~= 1 or fitter:Holds(NEXT)
        or type(_G.Attune_NextFrameSave) ~= "function" then return end
    local point, parent, rel, x, y = f:GetPoint(1)
    if parent ~= UIParent or point ~= pos.point or rel ~= (pos.rel or pos.point)
        or not Shared.Near(x, pos.x) or not Shared.Near(y, pos.y) then return end

    local l, b, r, t = f:GetLeft(), f:GetBottom(), f:GetRight(), f:GetTop()
    local scale, base = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not (l and b and r and t and r > l and t > b and scale and scale > 0 and base and base > 0) then return end
    local k = scale / base
    l, b, r, t = l*k, b*k, r*k, t*k
    local function overlaps(rect)
        return l < rect.right and r > rect.left and b < rect.top and t > rect.bottom
    end
    local game = API.GetGameRect()
    if not game.isSpanned or overlaps(game) then return end
    local workspaces = API.GetWorkspaceRects()
    if #workspaces == 0 then return end
    for _, rect in ipairs(workspaces) do
        if overlaps(rect) then return end
    end

    -- Reuse the default fitter and its logout handling so the repaired
    -- position follows Mainhand across subsequent layout changes.
    local default = { "TOPRIGHT", UIParent, "TOPRIGHT", -40, -220 }
    if not API.PlaceBridgeWindow("Attune", "restoreDefault", f, default) then return end
    local dx, dy = Shared.PointDelta("TOPRIGHT")
    if not fitter:Fit(NEXT) and (not Shared.Near(dx / k, 0) or not Shared.Near(dy / k, 0)) then
        API.PlaceBridgeWindow("Attune", "undoRecovery", f, {point, parent, rel, x, y})
        return
    end
    if not API.CallBridgeFeature("Attune", "saveTracker", _G.Attune_NextFrameSave, f) then return end
    rescues = rescues + 1
end

-- ---------------------------------------------------------------------
-- Next-steps row tooltips: Attune anchors the tooltip left of a window
-- right of half of UIParent's width, else right of it.
-- ---------------------------------------------------------------------

local function fixTip(row)
    if type(GameTooltip) ~= "table" or GameTooltip:GetOwner() ~= row then return end
    if not Shared.IsSpanned() then return end
    local frame = _G[NEXT]
    if type(frame) ~= "table" or type(frame.GetCenter) ~= "function" then return end
    local cx = frame:GetCenter()
    if type(cx) ~= "number" then return end
    local scale, base = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(scale) ~= "number" or type(base) ~= "number" or base <= 0 then return end
    local ux = cx * scale / base
    local left, _, right = Shared.GameRect()
    if ux < left or ux > right then return end   -- the window lives on another monitor: Attune's choice stands
    local wantLeft = ux > (left + right) / 2
    local hadLeft = cx > UIParent:GetWidth() / 2
    if wantLeft == hadLeft or type(GameTooltip.SetAnchorType) ~= "function" then return end
    GameTooltip:SetAnchorType(wantLeft and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    tips = tips + 1
end

-- ---------------------------------------------------------------------

function bridge:Refresh(reason)
    fitter:Refresh()
    -- The save hook catches the save at logout, which no refresh sees.
    Shared.HookOnce(nil, "Attune_NextFrameSave", "Attune", function() fitter:KeepSaved(NEXT) end)
    Shared.HookOnce(nil, "Attune_NextFrameTip", "Attune", fixTip)
    Shared.HookOnce(nil, "Attune_NextFrameRefresh", "Attune", function()
        API.CallBridgeFeature("Attune", "recoverTracker", recoverTracker)
    end)
    API.CallBridgeFeature("Attune", "recoverTracker", recoverTracker)
end

function bridge:GetDiagnostics()
    return Shared.Describe("AttuneAnchors", fitter)
        .. " AttuneSaves=" .. tostring(fitter.saves)
        .. " AttuneTooltips=" .. tostring(tips)
        .. " AttuneRescues=" .. tostring(rescues)
end

Shared.Start("Attune", bridge, fitter)
