--[[
    Offhand: Multi-Monitor Setup Addon
    Core/MainhandGeometry.lua: Mainhand rectangle and public geometry service
--]]

local _, Offhand = ...

local Mainhand = Offhand.Mainhand or {}
Offhand.Mainhand = Mainhand
Offhand.API = Offhand.API or {}

local Geometry = {}
Offhand.MainhandGeometry = Geometry

local anchor
local geometrySignature
local geometryRevision = 0
local geometryCallbacks = {}
local updatePending = false
local layoutPass = 0

function Geometry.Number(value)
    value = tonumber(value)
    if not value or value ~= value then return nil end
    return value
end

function Geometry.IsPlayerCombatRestricted()
    if InCombatLockdown and InCombatLockdown() then return true end
    if UnitAffectingCombat then
        local ok, active = pcall(UnitAffectingCombat, "player")
        if ok and active then return true end
    end
    return false
end

function Geometry.ValidMetrics(metrics)
    return type(metrics) == "table"
        and Geometry.Number(metrics.gameLeft) and Geometry.Number(metrics.gameBottom)
        and Geometry.Number(metrics.gameRight) and Geometry.Number(metrics.gameTop)
        and metrics.gameRight > metrics.gameLeft
        and metrics.gameTop > metrics.gameBottom
end

function Geometry.GetCurrentRect()
    local width = UIParent and UIParent.GetWidth and UIParent:GetWidth() or 0
    local height = UIParent and UIParent.GetHeight and UIParent:GetHeight() or 0
    local metrics = Offhand.db and Offhand.Viewport and Offhand.Viewport.GetMetrics
        and Offhand.Viewport:GetMetrics() or nil
    local active = Offhand.db and Offhand.db.enabled and metrics and metrics.isSpanned
        and Geometry.ValidMetrics(metrics) or false
    if active then
        return {
            left = metrics.gameLeft, bottom = metrics.gameBottom,
            right = metrics.gameRight, top = metrics.gameTop,
            width = metrics.gameRight - metrics.gameLeft,
            height = metrics.gameTop - metrics.gameBottom,
            screenWidth = width, screenHeight = height,
            isSpanned = true,
        }, metrics
    end
    return {
        left = 0, bottom = 0, right = width, top = height,
        width = width, height = height,
        screenWidth = width, screenHeight = height,
        isSpanned = false,
    }, metrics
end

function Geometry.Signature(rect)
    return string.format("%.1f:%.1f:%.1f:%.1f:%.1f:%.1f:%s",
        rect.left, rect.bottom, rect.right, rect.top,
        UIParent:GetWidth(), UIParent:GetHeight(), rect.isSpanned and "1" or "0")
end

local function ParseSignature(sig)
    if type(sig) ~= "string" then return nil end
    local l, b, r, t, sw, sh, sp = sig:match("^([%-%d%.]+):([%-%d%.]+):([%-%d%.]+):([%-%d%.]+):([%-%d%.]+):([%-%d%.]+):([01])$")
    if not l then return nil end
    return tonumber(l), tonumber(b), tonumber(r), tonumber(t), tonumber(sw), tonumber(sh), sp == "1"
end

-- Manual window drags across monitors can land a few pixels off the saved
-- span (e.g., 3999x2480 vs 3995x2480). Treat spanned signatures within 1.5%
-- (min 16 UI units) as matching so the saved HUD layout is not flagged stale.
function Geometry.SignaturesMatch(saved, current)
    if saved == current then return true end
    local sl, sb, sr, st, ssw, ssh, ssp = ParseSignature(saved)
    local cl, cb, cr, ct, csw, csh, csp = ParseSignature(current)
    if not sl or not cl or not ssp or not csp then return false end
    local function Close(a, b, scale)
        return math.abs(a - b) <= math.max(16, math.abs(scale) * 0.015)
    end
    return Close(ssw, csw, ssw) and Close(ssh, csh, ssh)
        and Close(sl, cl, ssw) and Close(sr, cr, ssw)
        and Close(sb, cb, ssh) and Close(st, ct, ssh)
        and Close(sr - sl, cr - cl, sr - sl) and Close(st - sb, ct - cb, st - sb)
end

function Geometry.CopyRect(rect)
    local copy = {}
    for key, value in pairs(rect or {}) do copy[key] = value end
    return copy
end

function Geometry.IsAnchor(frame)
    return frame == anchor
end

function Geometry.GetRevision()
    return geometryRevision
end

function Mainhand:CreateAnchor()
    if anchor or not CreateFrame or not UIParent then return anchor end
    anchor = CreateFrame("Frame", "OffhandMainhandFrame", UIParent)
    anchor:SetFrameStrata("BACKGROUND")
    anchor:SetFrameLevel(0)
    if anchor.EnableMouse then anchor:EnableMouse(false) end
    anchor:SetAllPoints(UIParent)
    Offhand.mainhandFrame = anchor
    return anchor
end

local function NotifyGeometry(rect, reason)
    for owner, callback in pairs(geometryCallbacks) do
        local ok, keep = pcall(callback, Geometry.CopyRect(rect),
            reason or "update", geometryRevision)
        if not ok or keep == false then geometryCallbacks[owner] = nil end
    end
end

function Mainhand:Update(reason)
    -- Early consumers can use the UIParent-sized anchor. Publish the first
    -- layout and notify its listeners only after the saved profile is ready.
    if not Offhand.db or Offhand._loggingOut then return false end
    local region = self:CreateAnchor()
    if not region then return false end
    local rect, metrics = Geometry.GetCurrentRect()
    local signature = Geometry.Signature(rect)

    if InCombatLockdown and InCombatLockdown() then
        if signature == geometrySignature and not (Offhand.Bridges and Offhand.Bridges.WorkspaceGeometryChanged
            and Offhand.Bridges:WorkspaceGeometryChanged(metrics)) then return false end
        if not updatePending then
            updatePending = true
            local apply = function()
                updatePending = false
                Mainhand:Update("combat-ended")
            end
            if Offhand.RunOrQueueCombat then Offhand:RunOrQueueCombat(apply) end
        end
        return false
    end
    updatePending = false
    layoutPass = layoutPass + 1
    local pass = layoutPass

    local changed = signature ~= geometrySignature
    if changed then
        region:ClearAllPoints()
        region:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", rect.left, rect.bottom)
        region:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", rect.right, rect.top)
        geometrySignature = signature
        geometryRevision = geometryRevision + 1
        self.rect = rect
        NotifyGeometry(rect, reason)
    end
    -- A Mainhand listener may synchronously apply another layout, even one
    -- with identical Mainhand bounds. Only the latest pass owns the workspaces.
    if pass == layoutPass and Offhand.Bridges and Offhand.Bridges.UpdateWorkspaceGeometry then
        Offhand.Bridges:UpdateWorkspaceGeometry(metrics, reason)
    end
    return changed
end

function Mainhand:GetRect()
    if not self.rect then self:Update("read") end
    return Geometry.CopyRect(self.rect or Geometry.GetCurrentRect())
end

function Mainhand:GetGeometrySignature()
    return Geometry.Signature(self:GetRect())
end

function Mainhand:GetGeometryRevision()
    return geometryRevision
end

function Offhand.API.GetMainhandFrame()
    return Mainhand:CreateAnchor()
end

function Offhand.API.GetMainhandRect()
    return Mainhand:GetRect()
end

function Offhand.API.GetGeometryRevision()
    return Mainhand:GetGeometryRevision()
end

function Offhand.API.RegisterGeometryCallback(owner, callback)
    if owner == nil or type(callback) ~= "function" then return false end
    geometryCallbacks[owner] = callback
    return true
end

function Offhand.API.UnregisterGeometryCallback(owner)
    geometryCallbacks[owner] = nil
end

function Offhand.API.AnchorToMainhand(frame, point, relativePoint, x, y)
    if not frame or not frame.ClearAllPoints or not frame.SetPoint then return false, "frame" end
    if frame.IsForbidden and frame:IsForbidden() then return false, "forbidden" end
    if frame.IsProtected and frame:IsProtected() then return false, "protected" end
    if InCombatLockdown and InCombatLockdown() then return false, "combat" end
    local region = Mainhand:CreateAnchor()
    if not region then return false, "unavailable" end
    point = point or "CENTER"
    relativePoint = relativePoint or point
    frame:ClearAllPoints()
    frame:SetPoint(point, region, relativePoint, x or 0, y or 0)
    return true
end
