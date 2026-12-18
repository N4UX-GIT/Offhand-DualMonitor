-- Common UIParent geometry and Forever Edit Mode projection for HUD bridges.
local _, Offhand = ...
local API = Offhand.API
if not API or API.BRIDGE_CONTRACT ~= 1 or not API.IsForeverClient() then return end
local HUD = API.GetBridgeNamespace("HUD")

local points = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true,
    RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

local function PublicNumber(value)
    return (not issecretvalue or not issecretvalue(value)) and type(value) == "number"
        and value == value and math.abs(value) < math.huge
end

local function FindSystem(layout, map)
    local system = map.system and Enum.EditModeSystem and Enum.EditModeSystem[map.system]
    local indices = map.indices and Enum[map.indices]
    local index
    if type(map.index) == "table" and indices then
        for _, candidate in ipairs(map.index) do
            if indices[candidate] ~= nil then index = indices[candidate]; break end
        end
    elseif indices and map.index then
        index = indices[map.index]
    end
    if not layout or system == nil or (map.index and index == nil) then return nil end
    for _, entry in ipairs(layout.systems or {}) do
        if entry.system == system and (not map.index or entry.systemIndex == index) then return entry end
    end
end

local function SameAnchor(a, b)
    return a and b and a.point == b.point and a.relativePoint == b.relativePoint
        and a.relativeTo == b.relativeTo and PublicNumber(a.offsetX) and PublicNumber(a.offsetY)
        and PublicNumber(b.offsetX) and PublicNumber(b.offsetY)
        and a.offsetX == b.offsetX and a.offsetY == b.offsetY
end

local function PointOrigin(point, left, bottom, right, top)
    return point:find("LEFT") and left or point:find("RIGHT") and right or (left + right) / 2,
        point:find("BOTTOM") and bottom or point:find("TOP") and top or (bottom + top) / 2
end

local function Scale(frame)
    if not frame or not frame.GetEffectiveScale or (frame.IsForbidden and frame:IsForbidden()) then return end
    local value = frame:GetEffectiveScale()
    if PublicNumber(value) and value > 0 then return value end
end

local function FrameBounds(frame, uiScale)
    local scale = Scale(frame)
    if not scale or not frame.GetRect then return end
    local left, bottom, width, height = frame:GetRect()
    if not PublicNumber(left) or not PublicNumber(bottom) or not PublicNumber(width)
        or not PublicNumber(height) or width <= 0 or height <= 0 then
        -- Empty cooldown containers can have no resolved left edge. Their
        -- public UIParent anchor still describes the mover without reading icons.
        if not (frame.GetPoint and frame.GetWidth and frame.GetHeight) then return end
        local point, relative, relativePoint, x, y = frame:GetPoint()
        width, height = frame:GetWidth(), frame:GetHeight()
        if relative ~= UIParent or not points[point] or not points[relativePoint]
            or not PublicNumber(x) or not PublicNumber(y) or not PublicNumber(width)
            or not PublicNumber(height) or width <= 0 or height <= 0 then return end
        local ratio = scale / uiScale
        local rx, ry = PointOrigin(relativePoint, 0, 0, UIParent:GetWidth(), UIParent:GetHeight())
        local dx, dy = PointOrigin(point, 0, 0, width * ratio, height * ratio)
        return {left = rx + x * ratio - dx, bottom = ry + y * ratio - dy,
            width = width * ratio, height = height * ratio}
    end
    local ratio = scale / uiScale
    return {left = left * ratio, bottom = bottom * ratio, width = width * ratio, height = height * ratio}
end

local function NativeReferenceOrigin(frame, point, uiScale)
    if not frame or not frame.IsVisible or not frame:IsVisible() then return end
    local b = FrameBounds(frame, uiScale)
    if b then return PointOrigin(point, b.left, b.bottom, b.left + b.width, b.bottom + b.height) end
end

local function SerializedMenuOrigin(context, point, uiScale)
    local entry = FindSystem(context.transferLayout or context.generated, {system = "MicroMenu"})
    local anchor = entry and entry.anchorInfo
    if not anchor or entry.anchorInfo2 or (anchor.relativeTo and anchor.relativeTo ~= "UIParent")
        or not points[anchor.point] or not points[anchor.relativePoint]
        or not PublicNumber(anchor.offsetX) or not PublicNumber(anchor.offsetY) then return end
    local frame = _G.MicroMenuContainer
    local scale = Scale(frame)
    if not scale or not frame.GetWidth or not frame.GetHeight then return end
    local width, height = frame:GetWidth(), frame:GetHeight()
    if not PublicNumber(width) or not PublicNumber(height) or width <= 0 or height <= 0 then return end
    width, height = width * scale / uiScale, height * scale / uiScale
    local x, y = PointOrigin(anchor.relativePoint, 0, 0, context.rect.screenWidth, context.rect.screenHeight)
    local dx, dy = PointOrigin(anchor.point, 0, 0, width, height)
    return PointOrigin(point, x + anchor.offsetX - dx, y + anchor.offsetY - dy,
        x + anchor.offsetX - dx + width, y + anchor.offsetY - dy + height)
end

local function Position(context, map, target, offsetScale)
    local raw = FindSystem(context.source, map)
    local generated = FindSystem(context.generated, map)
    -- Offhand leaves suite-owned rows equal to their source. Project those
    -- rows once, even when a generated layout already exists.
    local original = raw and raw.anchorInfo
    local relative = original and original.relativeTo
    local projected = raw and raw.isInDefaultPosition ~= false and (not generated or ((not relative or relative == "UIParent")
        and SameAnchor(original, generated.anchorInfo)))
    local entry = FindSystem(context.transferLayout, map) or (projected and raw or generated)
    if context.transferLayout then projected = false end
    local anchor = entry and entry.anchorInfo
    if not anchor or entry.anchorInfo2
        or not points[anchor.point] or not points[anchor.relativePoint]
        or not PublicNumber(anchor.offsetX) or not PublicNumber(anchor.offsetY) then return end

    local targetScale, uiScale = Scale(target), Scale(UIParent)
    if not targetScale or not uiScale then return end
    local rect = context.rect
    local relativePoint = anchor.relativePoint
    local screenX, screenY = PointOrigin(relativePoint, 0, 0, rect.screenWidth, rect.screenHeight)
    -- Blizzard divides serialized offsets by its system scale on apply.
    -- UIParent-relative layout offsets are therefore already in UIParent units.
    local x, y = anchor.offsetX, anchor.offsetY
    if anchor.relativeTo and anchor.relativeTo ~= "UIParent" then
        -- This Forever layout places Action Bar 1 beside the Micro Menu.
        -- Resolve that reference only while this generated layout is active.
        if projected or anchor.relativeTo ~= map.nativeReference then return end
        local refX, refY = SerializedMenuOrigin(context, relativePoint, uiScale)
        if not refX and context.generatedActive then
            refX, refY = NativeReferenceOrigin(_G[anchor.relativeTo], relativePoint, uiScale)
        end
        if not refX then return end
        x, y = x + refX, y + refY
        relativePoint, screenX, screenY = "BOTTOMLEFT", 0, 0
    elseif projected then
        local gameX, gameY = PointOrigin(relativePoint, rect.left, rect.bottom, rect.right, rect.top)
        x, y = x + gameX - screenX, y + gameY - screenY
    end
    local edgeEpsilon = 0.5
    if x + screenX < rect.left - edgeEpsilon or x + screenX > rect.right + edgeEpsilon
        or y + screenY < rect.bottom - edgeEpsilon or y + screenY > rect.top + edgeEpsilon then return end
    local ratio = offsetScale and offsetScale(map, targetScale, uiScale) or 1
    return {point = anchor.point, relPoint = relativePoint, x = x * ratio, y = y * ratio}, x + screenX, y + screenY
end

local function Fits(b, rect, tolerance)
    local margin = tolerance or 0
    return rect and b.left >= rect.left - margin and b.bottom >= rect.bottom - margin
        and b.left + b.width <= rect.right + margin and b.bottom + b.height <= rect.top + margin
end

local function GetWorkspaceRect()
    local metrics = API.GetViewportMetrics()
    if metrics and metrics.isSpanned and metrics.workspaceRight > metrics.workspaceLeft
        and metrics.workspaceTop > metrics.workspaceBottom then
        return {left = metrics.workspaceLeft, bottom = metrics.workspaceBottom,
            right = metrics.workspaceRight, top = metrics.workspaceTop}
    end
end

local function Fallback(row, context, bounds)
    local map, rect = row.map, context.rect
    local entry = FindSystem(context.generated, map)
    if entry and not entry.anchorInfo2 and (Fits(bounds, rect) or Fits(bounds, context.workspace)) then
        local x, y = bounds.left + bounds.width / 2, bounds.bottom + bounds.height / 2
        row.system, row.systemIndex = entry.system, entry.systemIndex
        row.anchor = {point = "CENTER", relativePoint = "BOTTOMLEFT", relativeTo = "UIParent",
            offsetX = x, offsetY = y}
        -- The native frame can have a different size. Show the destination anchor.
        row.proposed = {left = x, bottom = y, width = 0, height = 0}
    end
end

HUD.PublicNumber = PublicNumber
HUD.PointOrigin = PointOrigin
HUD.FindSystem = FindSystem
HUD.Scale = Scale
HUD.FrameBounds = FrameBounds
HUD.Fits = Fits
HUD.Position = Position
HUD.GetWorkspaceRect = GetWorkspaceRect
HUD.Fallback = Fallback
