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
    if pass == layoutPass and self.RefreshModernRoots then self:RefreshModernRoots() end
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

-- The two managed columns are not Edit Mode systems. Leave their native
-- anchors and child stacks intact and constrain only displaced edges.
local columnClamps = setmetatable({}, { __mode = "k" })
local watchedClamps = setmetatable({}, { __mode = "k" })

-- On resize Forever silently contracts insets which no longer fit the
-- canvas. A Lua writer taking over the same frame must still win.
local function WatchClamp(frame)
    if watchedClamps[frame] or not hooksecurefunc then return end
    watchedClamps[frame] = pcall(hooksecurefunc, frame, "SetClampRectInsets", function()
        local state = columnClamps[frame]
        if state and not state.writing then state.yielded = true end
    end)
end

local function WriteInsets(frame, state, insets)
    state.writing = true
    local ok = pcall(frame.SetClampRectInsets, frame, unpack(insets))
    state.writing = nil
    return ok
end

local function SameInsets(a, b, factor)
    for i = 1, 4 do
        if type(a[i]) ~= "number" or math.abs(a[i] - b[i] * (factor or 1)) > 0.01 then return false end
    end
    return true
end

local function RightClearance(bar, rect, parentScale)
    if not bar or not bar.GetPoint or (bar.IsShown and not bar:IsShown())
        or (bar.IsForbidden and bar:IsForbidden()) then return 0 end
    local point, relative, corner, x = bar:GetPoint(1)
    -- Only account for the columns serialized by RefineForeverRightBars.
    if relative ~= UIParent or point ~= "RIGHT" or corner ~= "BOTTOMLEFT" then return 0 end
    local gap = rect.right - x * bar:GetEffectiveScale() / parentScale
    local width = bar:GetWidth() * bar:GetEffectiveScale() / parentScale
    if gap < 0 or gap > 2 * width + 10 then return 0 end
    return gap + width + 5
end

local function ColumnInsets(frame, rect, original, side)
    if not rect or frame:GetNumPoints() ~= 1 or (frame.IsUserPlaced and frame:IsUserPlaced()) then return end
    local point, relative, corner, x, y = frame:GetPoint(1)
    if relative ~= UIParent or corner ~= point then return end
    local scale, parentScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local width = frame:GetWidth()
    if scale <= 0 or parentScale <= 0 or width <= 0 then return end
    local factor = parentScale / scale
    if width > (rect.right - rect.left) * factor then return end
    local desired = {unpack(original)}
    if side then
        if point ~= "TOPRIGHT" or x > .1 or y > .1 then return end
        -- The manager can drop its own bar inset when the columns become
        -- explicit Edit Mode entries on a left or mixed-height Mainhand.
        local inset = math.max(-x, RightClearance(_G.MultiBarRight, rect, parentScale) * factor,
            RightClearance(_G.MultiBarLeft, rect, parentScale) * factor)
        desired[2] = (UIParent:GetWidth() - rect.right) * factor + inset
        desired[3] = (UIParent:GetHeight() - rect.top) * factor - y
    else
        if point ~= "BOTTOM" or math.abs(x) > .1 then return end
        local center = (rect.left + rect.right) / 2
        if center > UIParent:GetWidth()/2 + .1 then
            desired[1] = -center * factor + width/2
        elseif center < UIParent:GetWidth()/2 - .1 then
            desired[2] = (UIParent:GetWidth() - center) * factor - width/2
        end
        -- A stack already raised by the main bar retains its dynamic offset.
        if y < rect.bottom * factor then desired[4] = -rect.bottom * factor - y end
    end
    if not SameInsets(original, desired) then return desired end
end

local function UpdateColumnClamp(frame, rect, side)
    if (frame.IsForbidden and frame:IsForbidden())
        or (frame.IsProtected and frame:IsProtected()
            and not (frame.CanChangeProtectedState and frame:CanChangeProtectedState())) then return end
    local state = columnClamps[frame]
    if state and state.yielded then
        if not rect then columnClamps[frame] = nil end
        return
    end
    local current, clamped = {frame:GetClampRectInsets()}, frame:IsClampedToScreen()
    local scale = frame:GetEffectiveScale()
    local resized = state and watchedClamps[frame] and (
        (UIParent:GetWidth() < state.screenWidth and math.max(-state.applied[1],state.applied[2])
            > UIParent:GetWidth() * UIParent:GetEffectiveScale() / scale)
        or (UIParent:GetHeight() < state.screenHeight and math.max(state.applied[3],-state.applied[4])
            > UIParent:GetHeight() * UIParent:GetEffectiveScale() / scale))
    if state and (not clamped or not (resized or SameInsets(current, state.applied)
        or (scale > 0 and SameInsets(current, state.applied, state.scale / scale)))) then
        -- An external clamp policy takes precedence for the rest of the span.
        columnClamps[frame] = rect and {yielded = true} or nil
        return
    end
    if type(clamped) ~= "boolean" or not SameInsets(current, current) then return end
    local desired = ColumnInsets(frame, rect, state and state.original or current, side)
    if not desired then
        if state then
            if not WriteInsets(frame, state, state.original) then return end
            if not state.wasClamped then frame:SetClampedToScreen(false) end
            columnClamps[frame] = nil
        end
        return
    end
    WatchClamp(frame)
    state = state or {original = current, wasClamped = clamped}
    if not SameInsets(current, desired) and not WriteInsets(frame, state, desired) then return end
    if not clamped and not pcall(frame.SetClampedToScreen, frame, true) then
        WriteInsets(frame, state, current)
        return
    end
    state.screenWidth, state.screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
    -- Read the actual native representation. A root-scale transition can
    -- report these same insets in the new frame's coordinate system.
    state.applied, state.scale = {frame:GetClampRectInsets()}, scale
    columnClamps[frame] = state
end

function Mainhand:UpdateModernRoots(rect, provider)
    if not Offhand.isForever or Geometry.IsPlayerCombatRestricted() then return end
    if rect and (not rect.isSpanned or rect.left < -.1 or rect.right <= rect.left
        or rect.bottom < -.1 or rect.top <= rect.bottom or rect.top > UIParent:GetHeight()+.1
        or rect.right > UIParent:GetWidth()+.1) then rect = nil end
    local bottom = rect and (_G.BottomManagedFrameContainer or _G.UIParentBottomManagedFrameContainer)
    local side = rect and not provider and (rect.right < UIParent:GetWidth()-.1
        or rect.top < UIParent:GetHeight()-.1 or rect.bottom > .1)
        and (_G.RightManagedFrameContainer or _G.UIParentRightManagedFrameContainer)
    for frame in pairs(columnClamps) do
        if frame ~= bottom and frame ~= side then pcall(UpdateColumnClamp, frame, nil) end
    end
    if bottom then pcall(UpdateColumnClamp, bottom, rect) end
    if side then pcall(UpdateColumnClamp, side, rect, true) end

    -- The existing party dock clips the folded 200-unit drawer and tracks
    -- both native offsets. A screen clamp alone would expose it on Offhand.
    local drawer = rect and _G.CompactRaidFrameManager
    if drawer and self.RefreshLeaderTools and not (drawer.IsForbidden and drawer:IsForbidden())
        and not (drawer.IsProtected and drawer:IsProtected()) and drawer:GetParent() == UIParent then
        self:RefreshLeaderTools()
    end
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
