-- WIM (WoW Instant Messenger) bridge (built into Offhand).
-- WIM opens its history viewer, WIM3_HistoryFrame (Modules/History.lua), and
-- its filter editor, WIM3_FilterFrame (Modules/Filters.lua), with one anchor
-- on UIParent's centre until the player moves them (Sources/EditMode.lua keeps
-- the stock centred spot while the saved position is unset). With Offhand
-- spanning UIParent across monitors, that centre is the seam between them.
-- This file moves each of them to the centre of the game rectangle while it
-- still sits at WIM's default (or where this file last put it). Both are built
-- on first open, so the next refresh picks them up. A dragged window is saved
-- by WIM as an absolute spot and is left alone.
-- WIM's "expose" border (Modules/Expose.lua), a dark frame drawn around the
-- screen's edges while WIM hides its windows in combat, fills UIParent and so
-- runs around every monitor. While Offhand is spanned this file anchors it to
-- the game rectangle instead, and gives it back WIM's own SetAllPoints() when
-- not spanned. It is purely visual and takes no mouse input; it is not touched
-- while something else has re-anchored it.
-- Left alone: the message windows. WIM places them from an absolute spot
-- measured from the left edge of its full-screen container WIM_UIParent
-- (Sources/WindowHandler.lua winLoc, default 217,664), saved the same way when
-- the player moves them, which is not a default anchor this file can follow.
-- Also left alone: the menus that open toward the screen centre
-- (Sources/ContextMenu.lua) and the minimap button.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("WIM") then return end

-- frame name -> { point, relativePoint, x, y }: WIM's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    WIM3_HistoryFrame = { "CENTER", "CENTER", 0, 0 },   -- Modules/History.lua (historyLoc unset)
    WIM3_FilterFrame = { "CENTER", "CENTER", 0, 0 },    -- Modules/Filters.lua (filterLoc unset)
})
local bridge = {}

-- ---------------------------------------------------------------------
-- Expose border: SetAllPoints() on UIParent
-- ---------------------------------------------------------------------

local EXPOSE = "WIM_UIParent_Expose"   -- Modules/Expose.lua
local given          -- { left, bottom, right, top } this file gave the border
local exposeState = "-"
local fills = 0

local function pointIs(frame, i, point, relPoint, x, y)
    local p, rel, rp, px, py = frame:GetPoint(i)
    return p == point and rp == relPoint and (rel == nil or rel == UIParent)
        and Shared.Near(px, x) and Shared.Near(py, y)
end

local function hasPoints(frame, a, b)
    if frame:GetNumPoints() ~= 2 then return false end
    return (pointIs(frame, 1, unpack(a)) and pointIs(frame, 2, unpack(b)))
        or (pointIs(frame, 1, unpack(b)) and pointIs(frame, 2, unpack(a)))
end

-- Returns "game", "screen", "other" (re-anchored by someone else) or "-".
local function fitExpose()
    local frame = _G[EXPOSE]
    if type(frame) ~= "table" or type(frame.GetPoint) ~= "function" then return "-" end
    if frame.IsForbidden and frame:IsForbidden() then return "-" end
    local own = hasPoints(frame, { "TOPLEFT", "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0 })
    local ours = given ~= nil and hasPoints(frame, { "BOTTOMLEFT", "BOTTOMLEFT", given[1], given[2] },
        { "TOPRIGHT", "BOTTOMLEFT", given[3], given[4] })
    if not (own or ours) then
        given = nil
        return "other"
    end
    local want
    if Shared.IsSpanned() then
        local scale, base = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
        if type(scale) ~= "number" or scale <= 0 or type(base) ~= "number" or base <= 0 then return "-" end
        local l, b, r, t = Shared.GameRect()
        local k = base / scale
        want = { l * k, b * k, r * k, t * k }
        if ours and Shared.Near(given[1], want[1]) and Shared.Near(given[2], want[2])
            and Shared.Near(given[3], want[3]) and Shared.Near(given[4], want[4]) then return "game" end
    elseif own then
        return "screen"
    end
    if frame.IsProtected and frame:IsProtected() and InCombatLockdown() then return "-" end
    frame:ClearAllPoints()
    fills = fills + 1
    if not want then
        frame:SetAllPoints(UIParent)
        given = nil
        return "screen"
    end
    frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", want[1], want[2])
    frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", want[3], want[4])
    given = want
    return "game"
end

function bridge:Refresh(reason)
    fitter:Refresh()
    local ok, state = pcall(fitExpose)
    exposeState = ok and state or "-"
end

function bridge:GetDiagnostics()
    return Shared.Describe("WIMAnchors", fitter) .. " WIMExpose=" .. tostring(exposeState) .. "/" .. tostring(fills)
end

if Shared.Register("WIM", bridge, fitter) then bridge:Refresh("load") end
