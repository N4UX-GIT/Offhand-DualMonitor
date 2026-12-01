-- Attune bridge (built into Offhand).
-- Attune places two of its own frames on UIParent's edges (Attune.lua). With Offhand, UIParent spans
-- every monitor, so those spots land on the far monitor or on the seam between monitors:
-- - the next-steps window Attune_NextFrame: TOPRIGHT -> UIParent TOPRIGHT -40,-220 until the player
--   moves it, then the spot Attune saved in Attune_DB.nextFrame,
-- - the sync progress box Attune_SyncProgress_Frame: BOTTOM -> UIParent BOTTOM 0,150.
-- This file moves each of them to the same spot of the game rectangle while it still sits at Attune's
-- default (or where this file last put it).
-- Attune saves the next-steps window's anchor at logout, after a drag and after a resize
-- (Attune_NextFrameSave). While this file holds the window, the default offsets are saved instead of
-- the moved ones, so the next login starts from Attune's default and follows the current game monitor.
-- The next-steps rows pick their tooltip side from half of UIParent:GetWidth() (Attune_NextFrameTip);
-- on the game monitor the side is corrected to the game rectangle's own middle.
-- Left alone on purpose: the main window and the raid planner (AceGUI Frame containers), the options
-- (AceConfigDialog), the minimap button (LibDBIcon), Attune's StaticPopups, the quest reward panel
-- that slides left when UIParent:GetWidth() leaves no room (rewardUi.Attune_FitRewardFrame, local),
-- and windows the player dragged.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Attune") then return end

local NEXT = "Attune_NextFrame"

local fitter = Shared.NewAnchorFitter({
    Attune_NextFrame = { "TOPRIGHT", "TOPRIGHT", -40, -220 },          -- Attune.lua
    Attune_SyncProgress_Frame = { "BOTTOM", "BOTTOM", 0, 150 },        -- Attune.lua
})
local bridge = {}

local saveHooked, tipHooked = false, false
local saves, tips = 0, 0

-- ---------------------------------------------------------------------
-- The next-steps window's saved spot (Attune_DB.nextFrame)
-- ---------------------------------------------------------------------

local function keepDefault(frame)
    if frame == nil or frame ~= _G[NEXT] or not fitter:Holds(NEXT) then return end
    local db = _G.Attune_DB
    local pos = type(db) == "table" and db.nextFrame
    if type(pos) ~= "table" or pos.point ~= "TOPRIGHT" or pos.rel ~= "TOPRIGHT" then return end
    local spot = fitter.spots[NEXT]
    pos.x, pos.y = spot[3], spot[4]
    saves = saves + 1
end

local function hookSave()
    if type(_G.Attune_NextFrameSave) ~= "function" then return end
    hooksecurefunc("Attune_NextFrameSave", function(frame) pcall(keepDefault, frame) end)
    saveHooked = true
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

local function hookTip()
    if type(_G.Attune_NextFrameTip) ~= "function" then return end
    hooksecurefunc("Attune_NextFrameTip", function(row) pcall(fixTip, row) end)
    tipHooked = true
end

-- ---------------------------------------------------------------------

function bridge:Refresh(reason)
    fitter:Refresh()
    if not saveHooked then pcall(hookSave) end
    if not tipHooked then pcall(hookTip) end
end

function bridge:GetDiagnostics()
    return Shared.Describe("AttuneAnchors", fitter)
        .. " AttuneSaves=" .. tostring(saves)
        .. " AttuneTooltips=" .. tostring(tips)
end

if Shared.Register("Attune", bridge, fitter) then bridge:Refresh("load") end
