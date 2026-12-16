-- Keep transient unit context menus inside the physical Mainhand rectangle,
-- and pull other menus and tooltips back when they spilled out of it.
-- Blizzard evaluates overflow against the complete spanned top-level parent,
-- including the Offhand monitor and any physical void between displays.
local _, Offhand = ...
local PopupBounds = {}
Offhand.modules.PopupBounds = PopupBounds
Offhand.PopupBounds = PopupBounds

local unitMenuTags = {
    "MENU_UNIT_TARGET", "MENU_UNIT_PLAYER", "MENU_UNIT_SELF", "MENU_UNIT_PET",
    "MENU_UNIT_FOCUS", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER",
    "MENU_UNIT_FRIEND", "MENU_UNIT_CHAT_ROSTER",
}

local function Active()
    if not Offhand.db or not Offhand.db.enabled or not Offhand.db.seamRedirect then return false end
    local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
        and Offhand.Viewport:GetMetrics() or nil
    return metrics and metrics.isSpanned and metrics or false
end

-- The first present owner of the bridges' tooltip.owner role: an addon that
-- positions tooltips itself.
local function ExternalTooltipOwner()
    local bridges = Offhand.Bridges
    if bridges then return (bridges:FirstRoleOwner("tooltip.owner")) end
end

local function Positionable(frame)
    if not frame or not frame.GetLeft or not frame.GetRight
        or not frame.GetTop or not frame.GetBottom or not frame.GetEffectiveScale
        or not frame.ClearAllPoints or not frame.SetPoint then return false end
    if frame.IsForbidden and frame:IsForbidden() then return false end
    return true
end

local function Accessible(frame)
    if not Positionable(frame) then return false end
    if frame.IsShown and not frame:IsShown() then return false end
    return true
end

local function PublicNumber(value)
    -- Retail may expose secret coordinates even outside combat (for example
    -- encounter-warning previews in Edit Mode). Never compare or calculate
    -- with these values; leave their tooltip placement to Blizzard.
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if not ok or secret then return false end
    end
    return type(value) == "number" and value == value
        and value > -math.huge and value < math.huge
end

local function FrameBounds(frame)
    if not Accessible(frame) then return nil end
    local uiScale = 1
    if UIParent and UIParent.GetEffectiveScale then uiScale = UIParent:GetEffectiveScale() end
    local frameScale = frame:GetEffectiveScale()
    if not PublicNumber(uiScale) or not PublicNumber(frameScale)
        or uiScale <= 0 or frameScale <= 0 then return nil end
    local left, right = frame:GetLeft(), frame:GetRight()
    local top, bottom = frame:GetTop(), frame:GetBottom()
    if not PublicNumber(left) or not PublicNumber(right)
        or not PublicNumber(top) or not PublicNumber(bottom) then return nil end
    local toUI = frameScale / uiScale
    return left * toUI, right * toUI, top * toUI, bottom * toUI, uiScale, frameScale
end

local function TooltipRootAndOwner(frame)
    if not frame or not frame.GetOwner then return nil end
    local root, owner, seen = frame, frame:GetOwner(), {}
    while owner and not seen[owner] do
        seen[owner] = true
        local isTooltip = owner.IsObjectType and owner:IsObjectType("GameTooltip")
        if not isTooltip then return root, owner end
        root = owner
        owner = owner.GetOwner and owner:GetOwner() or nil
    end
    return root, owner
end

local function FrameCenterInside(frame, left, bottom, right, top)
    local frameLeft, frameRight, frameTop, frameBottom = FrameBounds(frame)
    if not frameLeft then return false end
    local x, y = (frameLeft + frameRight) / 2, (frameBottom + frameTop) / 2
    return x >= left and x <= right and y >= bottom and y <= top
end

local comparisonTooltipNames = {
    "ShoppingTooltip1", "ShoppingTooltip2", "ShoppingTooltip3",
}
local tooltipAnchorPoints = {TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true,
    RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true}

local function IsComparisonCard(root, frame)
    if type(root.shoppingTooltips) == "table" then
        for _, card in ipairs(root.shoppingTooltips) do if card == frame then return true end end
    else
        for _, name in ipairs(comparisonTooltipNames) do if _G[name] == frame then return true end end
    end
    return false
end

local classicClampState = setmetatable({}, { __mode = "k" })
local classicClampUpdating
local comparisonClampState = setmetatable({}, { __mode = "k" })
local comparisonClampUpdating
local tooltipFitState = setmetatable({}, { __mode = "k" })
local tooltipFitYielded = setmetatable({}, { __mode = "k" })
local tooltipFitUpdating
function PopupBounds:PreservesTooltipFitScale(frame)
    if tooltipFitUpdating == frame or tooltipFitYielded[frame] then return true end
    local state = tooltipFitState[frame]
    local current = state and frame.GetScale and frame:GetScale()
    return state and PublicNumber(current)
        and math.abs(current - state.applied) <= 0.00001 or false
end
local function RestoreTooltipFit(frame)
    local state = tooltipFitState[frame]
    if not state or tooltipFitUpdating
        or (InCombatLockdown and InCombatLockdown()) then return false end
    if (frame.IsForbidden and frame:IsForbidden())
        or (frame.IsProtected and frame:IsProtected()) then return false end
    local current = frame.GetScale and frame:GetScale()
    if not PublicNumber(current) or math.abs(current - state.applied) > 0.00001 then
        tooltipFitState[frame] = nil
        return false
    end
    tooltipFitUpdating = frame
    local ok = pcall(frame.SetScale, frame, state.original)
    tooltipFitUpdating = nil
    if ok then tooltipFitState[frame] = nil end
    return ok
end

local function FitNativeTooltip(frame, width, height, availableWidth, availableHeight)
    if not Offhand.isRetail and not Offhand.isForever then return false end
    local known = frame == _G.GameTooltip or frame == _G.ItemRefTooltip
    for _, name in ipairs(comparisonTooltipNames) do known = known or frame == _G[name] end
    if not known or tooltipFitYielded[frame] or not frame.GetScale or not frame.SetScale then return false end
    local current = frame:GetScale()
    if not PublicNumber(current) or current <= 0 then return false end
    local state = tooltipFitState[frame]
    if state and math.abs(current - state.applied) > 0.00001 then
        tooltipFitState[frame], tooltipFitYielded[frame] = nil, true
        return false
    end
    local original = state and state.original or current
    local baselineWidth, baselineHeight = width * original / current, height * original / current
    local desired = original * math.min(1, availableWidth / baselineWidth, availableHeight / baselineHeight)
    if desired <= 0 or math.abs(current - desired) < 0.00001 then return true end
    tooltipFitUpdating = frame
    local ok = pcall(frame.SetScale, frame, desired)
    tooltipFitUpdating = nil
    if not ok then return false end
    if math.abs(desired - original) < 0.00001 then tooltipFitState[frame] = nil
    else tooltipFitState[frame] = {original = original, applied = desired} end
    return true
end

local function SameInsets(a, b)
    if not a or not b then return false end
    for i = 1, 4 do if math.abs(a[i] - b[i]) > 0.01 then return false end end
    return true
end

local function MatchesClampReadback(current, expected, rounding)
    for i = 1, 4 do
        if not PublicNumber(current[i])
            or math.abs(current[i] - expected[i]) > math.abs(expected[i]) * rounding then return false end
    end
    return true
end

-- A tooltip's own clamp insets, recorded once before PopupBounds first changes
-- them. Every clamp is built from this baseline. Never adopt the insets found
-- on the frame later: a previous Offhand clamp, or the comparison layout's own
-- inset change, can still be there, and min/max with it would carry an
-- Offhand-workspace limit into a Mainhand (world) tooltip.
local nativeClampBaseline = setmetatable({}, { __mode = "k" })
local function RecordNativeClamp(frame)
    if nativeClampBaseline[frame] or not frame.GetClampRectInsets then return nativeClampBaseline[frame] end
    local insets = { frame:GetClampRectInsets() }
    for i = 1, 4 do
        if not PublicNumber(insets[i]) then return nil end
    end
    nativeClampBaseline[frame] = { insets = insets }
    return nativeClampBaseline[frame]
end
function PopupBounds:RestoreClassicTooltipClamp(frame)
    local state = classicClampState[frame]
    if not state and not tooltipFitState[frame] then return false end
    if InCombatLockdown and InCombatLockdown() then
        local pending = state or tooltipFitState[frame]
        if Offhand.RunOrQueueCombat and not pending.restoreQueued then
            pending.restoreQueued = true
            Offhand:RunOrQueueCombat(function()
                pending.restoreQueued = nil
                if state and classicClampState[frame] ~= state then return end
                if not state and tooltipFitState[frame] ~= pending then return end
                if frame.IsShown and frame:IsShown() then PopupBounds:UpdateClassicTooltipClamp(frame)
                else PopupBounds:RestoreClassicTooltipClamp(frame) end
            end)
        end
        return false
    end
    if (frame.IsForbidden and frame:IsForbidden())
        or (frame.IsProtected and frame:IsProtected()) then return false end
    local fitRestored = RestoreTooltipFit(frame)
    if not state then return fitRestored end
    classicClampState[frame] = nil
    local current = {frame:GetClampRectInsets()}
    if (state.ownedInsets and MatchesClampReadback(current, state.ownedInsets, 0))
        or (not state.ownedInsets and SameInsets(current, state.applied)) then
        frame:SetClampRectInsets(unpack(state.original))
        if state.changedClamped and frame:IsClampedToScreen() then frame:SetClampedToScreen(false) end
    end
    return true
end
local cursorTooltipAnchors = {
    ANCHOR_CURSOR = true,
    ANCHOR_CURSOR_LEFT = true,
    ANCHOR_CURSOR_RIGHT = true,
}
local cursorTooltipAnchorState = setmetatable({}, { __mode = "k" })

local function CursorPointInUI()
    if type(GetCursorPosition) ~= "function" or not UIParent or not UIParent.GetEffectiveScale then return nil end
    local okScale, uiScale = pcall(UIParent.GetEffectiveScale, UIParent)
    if not okScale or not PublicNumber(uiScale) or uiScale <= 0 then return nil end
    local okPos, x, y = pcall(GetCursorPosition)
    if not okPos or not PublicNumber(x) or not PublicNumber(y) then return nil end
    return x / uiScale, y / uiScale
end

-- Minimap tracking tooltips call GameTooltip:SetOwner(UIParent, "ANCHOR_CURSOR").
-- Resolve cursor-anchored world tooltips against the physical display under the
-- pointer so Offhand minimap blips clamp inside Offhand instead of Mainhand.
local function ResolveWorldTooltipMetrics(frame, metrics, anchor)
    local anchorType = type(anchor) == "string" and anchor or nil
    if not anchorType and frame and type(frame.GetAnchorType) == "function" then
        local ok, value = pcall(frame.GetAnchorType, frame)
        if ok and type(value) == "string" then anchorType = value end
    end
    if not anchorType and frame then anchorType = cursorTooltipAnchorState[frame] end
    if not cursorTooltipAnchors[anchorType] then return metrics, false end
    local cx, cy = CursorPointInUI()
    if not cx then return metrics, false end
    if metrics.workspaceRegions and Offhand.WorkspaceRegions then
        local id = Offhand.WorkspaceRegions:Destination(metrics, cx, cy, 0, 0)
        if id and id ~= "MAINHAND" then
            return Offhand.WorkspaceRegions:ForRegion(metrics, id), true
        end
        return metrics, false
    end
    if PublicNumber(metrics.gameLeft) and PublicNumber(metrics.gameRight)
        and PublicNumber(metrics.gameBottom) and PublicNumber(metrics.gameTop)
        and cx >= metrics.gameLeft and cx <= metrics.gameRight
        and cy >= metrics.gameBottom and cy <= metrics.gameTop then
        return metrics, false
    end
    if PublicNumber(metrics.workspaceLeft) and PublicNumber(metrics.workspaceRight)
        and PublicNumber(metrics.workspaceBottom) and PublicNumber(metrics.workspaceTop)
        and cx >= metrics.workspaceLeft and cx <= metrics.workspaceRight
        and cy >= metrics.workspaceBottom and cy <= metrics.workspaceTop then
        return metrics, true
    end
    return metrics, false
end

function PopupBounds:UpdateClassicTooltipClamp(frame, preparing, anchor)
    if classicClampUpdating or tooltipFitUpdating or comparisonClampUpdating
        or (InCombatLockdown and InCombatLockdown()) or not frame
        or not frame.GetClampRectInsets or not frame.SetClampRectInsets
        or not frame.IsClampedToScreen or not frame.SetClampedToScreen then return false end
    if (frame.IsForbidden and frame:IsForbidden())
        or (frame.IsProtected and frame:IsProtected()) then return false end
    local metrics = Active()
    local root, owner = TooltipRootAndOwner(frame)
    -- Modern shopping cards belong to one native anchor chain. Restrict only
    -- its root; independently clamping a card can slide it over its neighbour.
    if (Offhand.isRetail or Offhand.isForever) and root and root ~= frame then
        return self:RestoreClassicTooltipClamp(frame)
    end
    local worldOwner = owner and (owner == UIParent or owner == _G.WorldFrame)
    local worldOnWorkspace = false
    if metrics and worldOwner then
        metrics, worldOnWorkspace = ResolveWorldTooltipMetrics(root or frame, metrics, anchor)
    elseif metrics and Offhand.WorkspaceRegions then
        metrics = Offhand.WorkspaceRegions:ForFrame(metrics, owner or frame)
    end
    local external = ExternalTooltipOwner()
    local mainhandOwner = (worldOwner and not worldOnWorkspace)
        or (not worldOwner and metrics and (Offhand.isRetail or Offhand.isForever)
            and FrameCenterInside(owner, metrics.gameLeft, metrics.gameBottom, metrics.gameRight, metrics.gameTop))
    local workspaceOwner = (worldOwner and worldOnWorkspace)
        or (not worldOwner and metrics and FrameCenterInside(owner, metrics.workspaceLeft, metrics.workspaceBottom,
            metrics.workspaceRight, metrics.workspaceTop))
    if not metrics or not owner or frame.IsEmbedded or external
        or (not mainhandOwner and not workspaceOwner) then
        comparisonClampState[frame] = nil
        return self:RestoreClassicTooltipClamp(frame)
    end
    local left = mainhandOwner and metrics.gameLeft or metrics.workspaceLeft
    local right = mainhandOwner and metrics.gameRight or metrics.workspaceRight
    local bottom = mainhandOwner and metrics.gameBottom or metrics.workspaceBottom
    local top = mainhandOwner and metrics.gameTop or metrics.workspaceTop
    if type(left) ~= "number" or type(right) ~= "number"
        or type(bottom) ~= "number" or type(top) ~= "number" then return false end
    -- SetOwner runs before native item sizing/show. Prepare the policy there,
    -- without using the hidden tooltip's stale or unresolved rectangle.
    local uiScale = UIParent:GetEffectiveScale()
    local frameScale = frame.GetEffectiveScale and frame:GetEffectiveScale()
    if not uiScale or uiScale <= 0 or not frameScale or frameScale <= 0 then return false end
    local margin = 12 * (metrics.hudScale or 1)
    local minX, maxX = left + margin, right - margin
    local minY, maxY = bottom + margin, top - margin
    local group = comparisonClampState[frame]
    if group then
        for _, card in ipairs(group.cards) do
            if (card.IsForbidden and card:IsForbidden()) or (card.IsProtected and card:IsProtected()) then return false end
            if not IsComparisonCard(frame, card) or not card.IsShown or not card:IsShown() or TooltipRootAndOwner(card) ~= frame then
                comparisonClampState[frame], group = nil, nil
                break
            end
        end
        if group then
            -- Oversized groups retain the native full-window policy rather
            -- than compressing independent cards into an overlapping stack.
            if group.nativeOnly or group.width > maxX - minX or group.height > maxY - minY then return self:RestoreClassicTooltipClamp(frame) end
            minX, maxX = minX + group.left, maxX - group.right
            minY, maxY = minY + group.bottom, maxY - group.top
        end
    end
    if not preparing and (not frame.IsShown or frame:IsShown()) then
        local left, right, top, bottom = FrameBounds(frame)
        if not left or right <= left or top <= bottom then return false end
        local fitted = FitNativeTooltip(frame, right - left, top - bottom, maxX - minX, maxY - minY)
        if not fitted and (right - left > maxX - minX or top - bottom > maxY - minY) then
            return self:RestoreClassicTooltipClamp(frame)
        end
        frameScale = frame:GetEffectiveScale()
        if not PublicNumber(frameScale) or frameScale <= 0 then return false end
    end
    local native = RecordNativeClamp(frame)
    local current = { frame:GetClampRectInsets() }
    local state = classicClampState[frame]
    if state and not SameInsets(current, state.applied) then
        -- Something else changed the insets (the comparison layout does).
        -- Rebuild from the native baseline below instead of keeping theirs.
        classicClampState[frame] = nil
        state = nil
    end
    if not native then return false end
    state = state or { original = { unpack(native.insets) }, changedClamped = not frame:IsClampedToScreen() }
    local factor = uiScale / frameScale
    local desired = {
        math.min(state.original[1], -minX * factor),
        math.max(state.original[2], (UIParent:GetWidth() - maxX) * factor),
        math.max(state.original[3], (UIParent:GetHeight() - maxY) * factor),
        math.min(state.original[4], -minY * factor),
    }
    local rememberMainhand = Offhand.isForever and frame == _G.GameTooltip and mainhandOwner
    local superseded = false
    classicClampUpdating = true
    local ok = pcall(function()
        if not SameInsets(current, desired) then
            frame:SetClampRectInsets(unpack(desired))
            -- The client can round to a different precision. Keep the exact
            -- readback of our own write for a workspace bag hover in combat.
            if rememberMainhand then
                local readback = {frame:GetClampRectInsets()}
                -- Allow the native single-precision rounding of our request.
                -- A hook that substituted other insets owns the result.
                if not MatchesClampReadback(readback, desired, 2^-24) then
                    superseded = true
                    return
                end
                state.ownedInsets = readback
            end
        end
        if not frame:IsClampedToScreen() then frame:SetClampedToScreen(true) end
    end)
    classicClampUpdating = nil
    if superseded then classicClampState[frame] = nil; return false end
    if not ok then return false end
    state.applied = desired
    if not rememberMainhand then state.ownedInsets = nil end
    state.mainhand = rememberMainhand and state.ownedInsets ~= nil
    classicClampState[frame] = state
    return true
end

local function SpellTooltipFitsAboveRight(tooltip, owner, insets, x, y)
    local left, right, top, bottom, uiScale, frameScale = FrameBounds(tooltip)
    local _, ownerRight, ownerTop = FrameBounds(owner)
    if not left or not ownerRight then return false end
    local scale = frameScale / uiScale
    local tooltipLeft, tooltipBottom = ownerRight + x * scale, ownerTop + y * scale
    return tooltipLeft >= -insets[1] * scale
        and tooltipLeft + (right - left) <= UIParent:GetWidth() - insets[2] * scale
        and tooltipBottom >= -insets[4] * scale
        and tooltipBottom + (top - bottom) <= UIParent:GetHeight() - insets[3] * scale
end

function PopupBounds:RefreshMovedSpellBookTooltip(panel)
    local tooltip = _G.GameTooltip
    local clamp = tooltip and classicClampState[tooltip]
    if not clamp then return end

    pcall(function()
        local book = panel.SpellBookFrame
        if not book or not tooltip:IsShown() or tooltip:GetNumPoints() ~= 1 then return end
        local owner = tooltip:GetOwner()
        local _, relative = tooltip:GetPoint(1)
        if not owner or relative ~= owner then return end
        local ancestor = owner
        for _ = 1, 12 do
            if ancestor == book then break end
            ancestor = ancestor.GetParent and ancestor:GetParent()
            if not ancestor or ancestor == panel then return end
        end
        if ancestor ~= book then return end

        local previousInsets = clamp.applied
        if not self:UpdateClassicTooltipClamp(tooltip) then return end
        local updatedClamp = classicClampState[tooltip]
        if not updatedClamp or SameInsets(previousInsets, updatedClamp.applied)
            or tooltip:GetOwner() ~= owner or tooltip:GetNumPoints() ~= 1 then return end

        -- Reapply the point to invalidate the rectangle from the old clamp.
        -- Match the interacted tooltip's right side when it fits after the move.
        local point, target, relativePoint, x, y = tooltip:GetPoint(1)
        if target ~= owner or not point or not relativePoint
            or not PublicNumber(x) or not PublicNumber(y) then return end
        if point == "BOTTOMRIGHT" and relativePoint == "TOPLEFT"
            and SpellTooltipFitsAboveRight(tooltip, owner, updatedClamp.applied, -x, y) then
            point, relativePoint, x = "BOTTOMLEFT", "TOPRIGHT", -x
        end
        self:SetTooltipPoint(tooltip, point, owner, relativePoint, x, y)
    end)
end

local tooltipCapture
local detachedTooltipScales = setmetatable({}, { __mode = "k" })
local detachedTooltipYielded = setmetatable({}, { __mode = "k" })
local function UpdateDetachedTooltipScale(frame, restoreOnly)
    if not frame or (InCombatLockdown and InCombatLockdown())
        or (frame.IsForbidden and frame:IsForbidden())
        or (frame.IsProtected and frame:IsProtected())
        or not frame.GetScale or not frame.SetScale then return false end
    local state = detachedTooltipScales[frame]
    if state and state.applying then return false end
    local scale = frame:GetScale()
    if not PublicNumber(scale) or scale <= 0 then return false end
    if state and math.abs(scale - state.applied) > 0.0001 then
        detachedTooltipScales[frame] = nil
        detachedTooltipYielded[frame] = true
        return false
    end
    local parent = frame.GetParent and frame:GetParent()
    local metrics = not restoreOnly and (not parent or parent == UIParent)
        and Offhand.db and Offhand.db.enabled and not ExternalTooltipOwner()
        and Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
    if not metrics or not metrics.isSpanned then
        detachedTooltipYielded[frame] = nil
        if state then
            state.applying = true
            local ok = pcall(frame.SetScale, frame, state.original)
            state.applying = false
            if ok then detachedTooltipScales[frame] = nil end
            return ok
        end
        return false
    end
    if detachedTooltipYielded[frame] or (not state and math.abs(scale - 1) > 0.0001) then return false end
    local desired = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
    local ignores = frame.IsIgnoringParentScale and frame:IsIgnoringParentScale()
    local parentScale = not ignores and parent and parent.GetEffectiveScale and parent:GetEffectiveScale() or 1
    if not PublicNumber(desired) or desired <= 0 or not PublicNumber(parentScale) or parentScale <= 0 then return false end
    desired = desired / parentScale
    if math.abs(scale - desired) <= 0.0001 then return false end
    state = state or { original = scale }
    local previous = state.applied
    state.applied, state.applying = desired, true
    detachedTooltipScales[frame] = state
    local ok = pcall(frame.SetScale, frame, desired)
    state.applying = false
    if not ok then
        state.applied = previous
        if not previous then detachedTooltipScales[frame] = nil end
    end
    return ok
end

function PopupBounds:UpdateSettingsTooltipScale(frame, restoreOnly)
    -- Anniversary's parentless SettingsTooltip needs scaling before text layout.
    local toc = tonumber(Offhand.tocVersion) or 0
    if frame ~= _G.SettingsTooltip or toc < 20500 or toc >= 20600
        or Offhand.isRetail or Offhand.isForever then return false end
    return UpdateDetachedTooltipScale(frame, restoreOnly)
end

function PopupBounds:ArmTooltipPresentationCapture()
    if InCombatLockdown and InCombatLockdown() then return false end
    local token = {}
    tooltipCapture = token
    if C_Timer and C_Timer.After then
        C_Timer.After(30, function() if tooltipCapture == token then tooltipCapture = nil end end)
    end
    return true
end

function PopupBounds:GetTooltipPresentationDiagnostics()
    if InCombatLockdown and InCombatLockdown() then return { "deferred:combat" } end
    local reports = {}
    local metrics = Active()
    local function FrameName(frame)
        if not frame then return "none" end
        if frame.IsForbidden and frame:IsForbidden() then return "forbidden" end
        return frame.GetName and frame:GetName() or "unnamed"
    end
    local function OwnerPath(frame)
        local names = {}
        for _ = 1, 8 do
            local name = FrameName(frame)
            names[#names + 1] = name
            if not frame or name == "forbidden" or frame == UIParent or frame == _G.WorldFrame
                or not frame.GetParent then break end
            frame = frame:GetParent()
            if not frame then break end
        end
        return table.concat(names, ">")
    end
    local function PlacementDetails(frame)
        local owner = frame.GetOwner and frame:GetOwner()
        local anchor = frame.GetAnchorType and frame:GetAnchorType()
        local point, relative, relativePoint, x, y
        if frame.GetNumPoints and frame.GetPoint and frame:GetNumPoints() > 0 then
            point, relative, relativePoint, x, y = frame:GetPoint(1)
        end
        local ownerLeft, ownerRight, ownerTop, ownerBottom = FrameBounds(owner)
        local bounds = ownerLeft and string.format("%.0f/%.0f/%.0f/%.0f",
            ownerLeft, ownerBottom, ownerRight - ownerLeft, ownerTop - ownerBottom) or "unresolved"
        local function Offset(value)
            return PublicNumber(value) and string.format("%.1f", value) or "?"
        end
        return string.format("owner=%s;ownerRect=%s;anchor=%s;point=%s/%s/%s/%s/%s;clamped=%s;offhandBounds=%s;external=%s",
            OwnerPath(owner), bounds, tostring(anchor or "?"), tostring(point or "?"), FrameName(relative),
            tostring(relativePoint or "?"), Offset(x), Offset(y),
            frame.IsClampedToScreen and tostring(frame:IsClampedToScreen()) or "?",
            metrics and "on" or "off", ExternalTooltipOwner() or "none")
    end
    local function Describe(frame)
        if not frame then return "absent" end
        if frame.IsForbidden and frame:IsForbidden() then return "forbidden" end
        local shown = frame.IsShown and frame:IsShown()
        local alpha = frame.GetEffectiveAlpha and frame:GetEffectiveAlpha()
        local left, right, top, bottom = FrameBounds(frame)
        local bounds = left and string.format("%.0f/%.0f/%.0f/%.0f", left, bottom, right - left, top - bottom)
            or "unresolved"
        return string.format("%s,alpha=%s,strata=%s,level=%s,scale=%s,rect=%s", shown and "shown" or "hidden",
            alpha and string.format("%.2f", alpha) or "unknown",
            frame.GetFrameStrata and frame:GetFrameStrata() or "unknown",
            frame.GetFrameLevel and tostring(frame:GetFrameLevel()) or "unknown",
            frame.GetEffectiveScale and string.format("%.3f", frame:GetEffectiveScale()) or "unknown", bounds)
    end
    local function ScaleDetails(frame)
        local function Number(v)return type(v)=='number' and v==v and math.abs(v)<math.huge and string.format('%.3f',v) or 'unknown' end
        local parent=frame.GetParent and frame:GetParent()
        local parentAllowed=parent and not (parent.IsForbidden and parent:IsForbidden())
        local parentName=parentAllowed and parent.GetName and parent:GetName() or 'unknown'
        local fontHeight
        if frame.GetRegions then
            local regions={frame:GetRegions()}
            for i=1,math.min(32,#regions) do
                local region=regions[i]
                if region and not (region.IsForbidden and region:IsForbidden()) and region.GetFont then
                    local _,height=region:GetFont();fontHeight=height;break
                end
            end
        end
        return string.format('localScale=%s;parent=%s;parentScale=%s;uiScale=%s;ignoreParentScale=%s;fontHeight=%s',
            Number(frame.GetScale and frame:GetScale()),tostring(parentName),
            Number(parentAllowed and parent.GetEffectiveScale and parent:GetEffectiveScale()),
            Number(UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()),
            frame.IsIgnoringParentScale and tostring(frame:IsIgnoringParentScale()) or 'unknown',Number(fontHeight))
    end
    local names = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "SettingsTooltip" }
    if Offhand.isForever and _G.PartyMemberBuffTooltip then names[#names + 1] = "PartyMemberBuffTooltip" end
    for _, name in ipairs(names) do
        local ok, detail = pcall(function()
            local frame = _G[name]
            if not frame then return "absent" end
            if frame.IsForbidden and frame:IsForbidden() then return "forbidden" end
            local slice = frame.NineSlice
            if slice and slice.IsForbidden and slice:IsForbidden() then
                return Describe(frame) .. ";backdrop=forbidden"
            end
            local _, _, _, centerAlpha
            if slice and slice.GetCenterColor then _, _, _, centerAlpha = slice:GetCenterColor() end
            local clamp = frame.GetClampRectInsets
                and string.format("%.1f/%.1f/%.1f/%.1f", frame:GetClampRectInsets()) or "unavailable"
            local detail = string.format("%s;embedded=%s;backdrop=%s;centerAlpha=%s;clamp=%s;%s",
                Describe(frame), frame.IsEmbedded and "yes" or "no", Describe(slice),
                centerAlpha and string.format("%.2f", centerAlpha) or "unknown", clamp, ScaleDetails(frame))
            if frame.IsShown and frame:IsShown() and frame.GetOwner then
                return detail .. ";" .. PlacementDetails(frame)
            end
            return detail
        end)
        reports[#reports + 1] = name .. "=" .. (ok and detail or "unavailable")
    end
    return reports
end

local function CaptureVisibleTooltip(frame)
    local token = tooltipCapture
    if not token then return end
    local function Capture()
        if tooltipCapture ~= token or (InCombatLockdown and InCombatLockdown())
            or not frame.IsShown or not frame:IsShown() then return end
        tooltipCapture = nil
        if Offhand.Print then
            for _, report in ipairs(PopupBounds:GetTooltipPresentationDiagnostics()) do
                Offhand:Print("Hovered tooltip presentation: %s.", report)
            end
        end
    end
    -- Let the native item content and NineSlice finish the current show turn.
    if C_Timer and C_Timer.After then C_Timer.After(0, Capture) else Capture() end
end

function PopupBounds:ClearManagedTooltip(frame)
    if not frame then return end
    frame._OffhandManagedOwner = nil
    frame._OffhandOwnerDirection = nil
end

function PopupBounds:SetTooltipPoint(frame, point, relative, relativePoint, x, y)
    if self.placingTooltipPoint or not Positionable(frame) then return false end
    self.placingTooltipPoint = true
    local ok = pcall(function()
        frame:ClearAllPoints()
        frame:SetPoint(point, relative, relativePoint, x, y)
    end)
    self.placingTooltipPoint = nil
    return ok
end

function PopupBounds:PlaceTooltipByDirection(frame, owner, direction)
    if not frame or not owner or not direction then return false end
    if direction == "ANCHOR_LEFT" then
        return self:SetTooltipPoint(frame, "TOPRIGHT", owner, "TOPLEFT", -4, 0)
    end
    return self:SetTooltipPoint(frame, "TOPLEFT", owner, "TOPRIGHT", 4, 0)
end

-- Forever's native bag-slot helper picks a side using the full canvas after
-- SetOwner. Replacement bag slots can inherit that helper. The clamp from a
-- Mainhand hover can survive combat entry until ordinary hide cleanup runs.
local function UnrestrictedBagAnchor(frame)
    local forbidden = frame:IsForbidden()
    if hasanysecretvalues(forbidden) or forbidden ~= false then return false end
    local protected, mutable = frame:IsProtected(), frame:CanChangeProtectedState()
    local restricted, secret = frame:IsAnchoringRestricted(), frame:IsAnchoringSecret()
    return not hasanysecretvalues(protected, mutable, restricted, secret)
        and protected == false and mutable == true and restricted == false and secret == false
end

local bagPoints = {
    ANCHOR_LEFT = {"BOTTOMRIGHT", "TOPLEFT"},
    ANCHOR_RIGHT = {"BOTTOMLEFT", "TOPRIGHT"},
}

local function ReadBagAnchor(slot, tip)
    if not UnrestrictedBagAnchor(tip) or not UnrestrictedBagAnchor(slot) then return end
    local owner, anchor = tip:GetOwner(), tip:GetAnchorType()
    local count = tip:GetNumPoints()
    if hasanysecretvalues(owner, anchor, count, tip.IsEmbedded) or tip.IsEmbedded or owner ~= slot
        or not bagPoints[anchor] then return end
    if count == 0 then return anchor, "empty" end
    if count ~= 1 then return end
    local point, relative, relativePoint, dx, dy = tip:GetPoint(1)
    if hasanysecretvalues(point, relative, relativePoint, dx, dy) or relative ~= slot or dx ~= 0 or dy ~= 0 then return end
    for side, points in pairs(bagPoints) do
        if point == points[1] and relativePoint == points[2] then return anchor, side end
    end
end

local function SetBagSide(slot, tip, side)
    local anchor, point = ReadBagAnchor(slot, tip)
    if not anchor then return false end
    if anchor ~= side then
        tip:SetAnchorType(side, 0, 0)
        anchor, point = ReadBagAnchor(slot, tip)
        if anchor ~= side then return false end
    end
    if point == side then return true end
    if point ~= "empty" then
        tip:ClearAllPoints()
        anchor, point = ReadBagAnchor(slot, tip)
        if anchor ~= side or point ~= "empty" then return false end
    end
    local points = bagPoints[side]
    tip:SetPoint(points[1], slot, points[2], 0, 0)
    anchor, point = ReadBagAnchor(slot, tip)
    return anchor == side and point == side
end

local function OwnsMainhandBagClamp(tip, state)
    local clamped = tip:IsClampedToScreen()
    if hasanysecretvalues(clamped) or clamped ~= true then return false end
    return MatchesClampReadback({tip:GetClampRectInsets()}, state.ownedInsets, 0)
end

local function AdjustCombatBagTooltip(slot, tip)
    local metrics = Active()
    if not metrics or ExternalTooltipOwner() then return end
    local anchor, point = ReadBagAnchor(slot, tip)
    if not anchor or point ~= anchor then return end
    local x, y = slot:GetCenter()
    local scale, uiScale = slot:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not PublicNumber(x) or not PublicNumber(y) or not PublicNumber(scale)
        or not PublicNumber(uiScale) or scale <= 0 or uiScale <= 0 then return end
    x, y = x * scale / uiScale, y * scale / uiScale
    if metrics.workspaceRegions and Offhand.WorkspaceRegions then
        local id = Offhand.WorkspaceRegions:Destination(metrics, x, y, 0, 0)
        if not id or id == "MAINHAND" then return end
        metrics = Offhand.WorkspaceRegions:ForRegion(metrics, id)
    end
    if x < metrics.workspaceLeft or x > metrics.workspaceRight
        or y < metrics.workspaceBottom or y > metrics.workspaceTop then return end
    local state = classicClampState[tip]
    if state and state.mainhand and not OwnsMainhandBagClamp(tip, state) then return end
    local side = x >= (metrics.workspaceLeft + metrics.workspaceRight) / 2 and "ANCHOR_LEFT" or "ANCHOR_RIGHT"
    if side ~= anchor then
        local ok, changed = pcall(SetBagSide, slot, tip, side)
        if not ok or not changed then
            -- If a write failed after removing the old point, restore the
            -- native pair. ReadBagAnchor yields to a hook's custom placement.
            pcall(SetBagSide, slot, tip, anchor)
            return
        end
    end
    if state and state.mainhand then
        -- A tooltip hook can change the clamp during the anchor writes.
        if classicClampState[tip] ~= state or not OwnsMainhandBagClamp(tip, state) then return end
        tip:SetClampRectInsets(unpack(state.original))
        if not MatchesClampReadback({tip:GetClampRectInsets()}, state.original, 0) then
            classicClampState[tip] = nil
            return
        end
        state.applied, state.ownedInsets, state.mainhand = state.original, state.original, false
    end
end

-- Blizzard chooses tooltip direction against the complete spanned UIParent.
-- Reverse the native left/right owner anchor while it is being assigned so an
-- Offhand item opens toward the middle of that physical display. The later
-- group constraint remains responsible for long text and comparison cards.
function PopupBounds:RedirectTooltipOwner(frame, owner, anchor)
    if not Offhand.isRetail and not Offhand.isForever then return false end
    if self.redirectingTooltipOwner or (InCombatLockdown and InCombatLockdown()) then return false end
    if not Positionable(frame) or frame.IsEmbedded or (frame.IsProtected and frame:IsProtected()) then return false end
    local metrics = Active()
    if not metrics or ExternalTooltipOwner() or not owner or owner == UIParent or owner == _G.WorldFrame
        or (owner.IsForbidden and owner:IsForbidden()) then
        self:ClearManagedTooltip(frame)
        return false
    end
    if Offhand.WorkspaceRegions then metrics = Offhand.WorkspaceRegions:ForFrame(metrics, owner) end
    -- Comparison tooltips are already attached to the primary tooltip. Moving
    -- their owner anchor independently makes Blizzard's comparison layout and
    -- our group bounds correction fight each other.
    if owner.IsObjectType and owner:IsObjectType("GameTooltip") then return false end
    local ownerLeft, ownerRight = FrameBounds(owner)
    if not ownerLeft or not FrameCenterInside(owner,
        metrics.workspaceLeft, metrics.workspaceBottom,
        metrics.workspaceRight, metrics.workspaceTop) then
        self:ClearManagedTooltip(frame)
        return false
    end

    local center = (ownerLeft + ownerRight) / 2
    local desired = center >= (metrics.workspaceLeft + metrics.workspaceRight) / 2
        and "ANCHOR_LEFT" or "ANCHOR_RIGHT"

    -- Direct SetPoint correction leaves Blizzard's directional owner mode
    -- active, so Retail can reapply that native anchor during every item-data
    -- refresh and visibly alternate across the seam. Switch the primary
    -- tooltip to Blizzard's supported manual-owner mode once, then establish
    -- the inward point. Native content and comparison layout remain intact,
    -- while no competing automatic owner anchor remains active.
    self.redirectingTooltipOwner = true
    local ownerChanged = pcall(frame.SetOwner, frame, owner, "ANCHOR_NONE")
    self.redirectingTooltipOwner = nil
    if not ownerChanged then
        self:ClearManagedTooltip(frame)
        return false
    end
    frame._OffhandManagedOwner = owner
    frame._OffhandOwnerDirection = desired
    return self:PlaceTooltipByDirection(frame, owner, desired)
end

-- Blizzard chooses the side for equipped-item comparisons from GetScreenWidth,
-- which is the complete spanned window. Preserve Blizzard's comparison anchor
-- graph exactly: reversing ShoppingTooltip1/2 can leave the next data refresh
-- trying to anchor each frame to the other. Move only the manually-owned root
-- after the completed comparison transaction, which translates the intact
-- graph as one unit and leaves a small physical margin at the seam.
local function ComparisonEnvelope(root, cards)
    local left, right, top, bottom = FrameBounds(root)
    if not left then return end
    local bounds = {[root] = {left = left, right = right, top = top, bottom = bottom}}
    local allowed, visiting = {}, {}
    for _, card in ipairs(cards) do allowed[card] = true end
    local function Fractions(point)
        return point:find("LEFT", 1, true) and 0 or point:find("RIGHT", 1, true) and 1 or .5,
            point:find("BOTTOM", 1, true) and 0 or point:find("TOP", 1, true) and 1 or .5
    end
    local function Resolve(card)
        if bounds[card] then return bounds[card] end
        if not allowed[card] or visiting[card] or not card.GetPoint or not card.GetNumPoints then return end
        local l, r, t, b, uiScale, frameScale = FrameBounds(card)
        if not l then return end
        local ok, count = pcall(card.GetNumPoints, card)
        if not ok or not PublicNumber(count) or count < 1 or count > 8 or count % 1 ~= 0 then return end
        visiting[card] = true
        local x, y, xPriority, yPriority
        for index = 1, count do
            local read, point, relative, relativePoint, dx, dy = pcall(card.GetPoint, card, index)
            if not read or (issecretvalue and (issecretvalue(point) or issecretvalue(relativePoint)
                    or issecretvalue(relative) or issecretvalue(dx) or issecretvalue(dy)))
                or type(point) ~= "string" or type(relativePoint) ~= "string"
                or not PublicNumber(dx or 0) or not PublicNumber(dy or 0) then visiting[card] = nil; return end
            if not tooltipAnchorPoints[point] or not tooltipAnchorPoints[relativePoint] then visiting[card] = nil; return end
            local parent = relative == root and bounds[root] or Resolve(relative)
            if not parent then visiting[card] = nil; return end
            local px, py = Fractions(point)
            local rx, ry = Fractions(relativePoint)
            local cx = parent.left + rx * (parent.right - parent.left) + (dx or 0) * frameScale / uiScale - px * (r - l)
            local cy = parent.bottom + ry * (parent.top - parent.bottom) + (dy or 0) * frameScale / uiScale - py * (t - b)
            -- Native TOP + RIGHT anchors constrain separate axes. Prefer the
            -- edge-specific point over the other point's implicit centre.
            local xp, yp = px ~= .5 and 1 or 0, py ~= .5 and 1 or 0
            if xPriority == nil or xp > xPriority then x, xPriority = cx, xp
            elseif xp == xPriority and math.abs(cx - x) > .1 then visiting[card] = nil; return end
            if yPriority == nil or yp > yPriority then y, yPriority = cy, yp
            elseif yp == yPriority and math.abs(cy - y) > .1 then visiting[card] = nil; return end
        end
        visiting[card] = nil
        bounds[card] = {left = x, right = x + r - l, bottom = y, top = y + t - b}
        return bounds[card]
    end
    local minLeft, maxRight, maxTop, minBottom = left, right, top, bottom
    for _, card in ipairs(cards) do
        local rect = Resolve(card)
        if not rect then return end
        minLeft, maxRight = math.min(minLeft, rect.left), math.max(maxRight, rect.right)
        maxTop, minBottom = math.max(maxTop, rect.top), math.min(minBottom, rect.bottom)
    end
    return {cards = cards, left = left - minLeft, right = maxRight - right,
        top = maxTop - top, bottom = bottom - minBottom, width = maxRight - minLeft, height = maxTop - minBottom}
end

local function NativeComparisonBounds(root)
    if not root.GetClampRectInsets or not root.SetClampRectInsets
        or not root.IsClampedToScreen or not root.SetClampedToScreen then return false end
    local cards = {}
    local candidates = type(root.shoppingTooltips) == "table" and root.shoppingTooltips or nil
    for index = 1, candidates and #candidates or #comparisonTooltipNames do
        local card = candidates and candidates[index] or _G[comparisonTooltipNames[index]]
        if card and ((card.IsForbidden and card:IsForbidden()) or (card.IsProtected and card:IsProtected())) then return true end
        if card and card ~= root and card.IsShown and card:IsShown()
            and TooltipRootAndOwner(card) == root then
            cards[#cards + 1] = card
        end
    end
    -- Validate the complete transaction before restoring any owned bounds.
    for _, tooltip in ipairs({root, unpack(cards)}) do
        if tooltip.IsEmbedded or (tooltip.IsForbidden and tooltip:IsForbidden())
            or (tooltip.IsProtected and tooltip:IsProtected()) or not FrameBounds(tooltip) then return true end
    end
    if #cards == 0 then
        comparisonClampState[root] = nil
        PopupBounds:UpdateClassicTooltipClamp(root)
        return true
    end
    local previous, current = comparisonClampState[root], ComparisonEnvelope(root, cards)
    local unchanged = previous and current and #previous.cards == #cards
    if unchanged and not previous.nativeOnly then
        for index, card in ipairs(cards) do
            if previous.cards[index] ~= card or classicClampState[card] or tooltipFitState[card] then unchanged = false end
        end
        for _, key in ipairs({"left", "right", "top", "bottom", "width", "height"}) do
            if math.abs(previous[key] - current[key]) > 0.01 then unchanged = false end
        end
    elseif previous and previous.nativeOnly then unchanged = false end
    if unchanged then PopupBounds:UpdateClassicTooltipClamp(root); return true end
    comparisonClampState[root] = nil
    comparisonClampUpdating = true
    local ok, state = pcall(function()
        PopupBounds:RestoreClassicTooltipClamp(root)
        for _, card in ipairs(cards) do PopupBounds:RestoreClassicTooltipClamp(card) end
        return ComparisonEnvelope(root, cards) or {cards = cards, nativeOnly = true}
    end)
    comparisonClampUpdating = nil
    if ok then
        comparisonClampState[root] = state
        PopupBounds:UpdateClassicTooltipClamp(root)
    end
    return true
end

function PopupBounds:ArrangeTooltipComparisons(frame)
    if not Offhand.isRetail and not Offhand.isForever then return false end
    if InCombatLockdown and InCombatLockdown() then return false end
    local metrics = Active()
    if not metrics then return false end
    local root, owner = TooltipRootAndOwner(frame)
    if Offhand.WorkspaceRegions then metrics=Offhand.WorkspaceRegions:ForFrame(metrics,owner or frame) end
    local external = ExternalTooltipOwner()
    if root and external then
        comparisonClampState[root] = nil
        self:RestoreClassicTooltipClamp(root)
        return false
    end
    if not root or not owner or external or root.IsEmbedded
        or (root.IsForbidden and root:IsForbidden()) or (root.IsProtected and root:IsProtected()) then return false end
    local inside = owner == UIParent or owner == _G.WorldFrame
        or FrameCenterInside(owner, metrics.gameLeft, metrics.gameBottom, metrics.gameRight, metrics.gameTop)
        or FrameCenterInside(owner, metrics.workspaceLeft, metrics.workspaceBottom, metrics.workspaceRight, metrics.workspaceTop)
    if inside and NativeComparisonBounds(root) then return true end
    if root and owner and (owner == UIParent or owner == _G.WorldFrame) then
        -- Apply native bounds only after the comparison manager has completed
        -- its anchor graph. Do not install intermediate shopping-card observers.
        local changed = self:UpdateClassicTooltipClamp(root)
        for _, name in ipairs(comparisonTooltipNames) do
            local comparison = _G[name]
            if comparison and comparison.IsShown and comparison:IsShown() then
                changed = self:UpdateClassicTooltipClamp(comparison) or changed
            end
        end
        return changed
    end
    if not root or not owner or root._OffhandManagedOwner ~= owner
        or not root._OffhandOwnerDirection then return false end

    local rootLeft, rootRight, rootTop, rootBottom, uiScale, rootScale = FrameBounds(root)
    if not rootLeft then return false end
    local minLeft, maxRight = rootLeft, rootRight
    local maxTop, minBottom = rootTop, rootBottom
    for _, name in ipairs(comparisonTooltipNames) do
        local comparison = _G[name]
        if comparison and comparison ~= root and comparison.IsShown
            and comparison:IsShown() then
            local left, right, top, bottom = FrameBounds(comparison)
            if not left then return false end
            minLeft = math.min(minLeft, left)
            maxRight = math.max(maxRight, right)
            maxTop = math.max(maxTop, top)
            minBottom = math.min(minBottom, bottom)
        end
    end

    local margin = 12 * (tonumber(metrics.hudScale) or 1)
    local minX, maxX = metrics.workspaceLeft + margin, metrics.workspaceRight - margin
    local minY, maxY = metrics.workspaceBottom + margin, metrics.workspaceTop - margin
    local groupWidth, groupHeight = maxRight - minLeft, maxTop - minBottom
    local availableWidth, availableHeight = maxX - minX, maxY - minY
    local targetLeft, targetBottom = minLeft, minBottom

    if groupWidth <= availableWidth then
        targetLeft = math.max(minX, math.min(minLeft, maxX - groupWidth))
    elseif metrics.workspaceRight <= metrics.gameLeft then
        targetLeft = maxX - groupWidth
    else
        targetLeft = minX
    end
    if groupHeight <= availableHeight then
        targetBottom = math.max(minY, math.min(minBottom, maxY - groupHeight))
    else
        targetBottom = minY
    end

    local dx, dy = targetLeft - minLeft, targetBottom - minBottom
    if math.abs(dx) < 0.01 and math.abs(dy) < 0.01 then return false end
    local fromUI = uiScale / rootScale
    return self:SetTooltipPoint(root, "TOPLEFT", UIParent, "BOTTOMLEFT",
        (rootLeft + dx) * fromUI, (rootTop + dy) * fromUI)
end

function PopupBounds:ApplyLayout()
    -- Forever's native party hover panel is a parentless Frame containing aura
    -- buttons. Prepare it with the HUD so a first hover in combat needs no write.
    if Offhand.isForever and _G.PartyMemberBuffTooltip then
        local customParty = Offhand.HUDCompatibility and Offhand.HUDCompatibility.HasCustomPartyFrames
        local groupOwner = Offhand.Bridges and Offhand.Bridges:FirstRoleOwner("hud.groupFrames")
        UpdateDetachedTooltipScale(_G.PartyMemberBuffTooltip, groupOwner or (customParty and customParty()))
    end
    self:RefreshAddonOptions()
    if not Active() then
        for _, name in ipairs({"GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ShoppingTooltip3"}) do
            local tooltip = _G[name]
            if tooltip then
                comparisonClampState[tooltip] = nil
                self:RestoreClassicTooltipClamp(tooltip)
            end
        end
        return
    end
    for _, name in ipairs({"GameTooltip", "ItemRefTooltip"}) do
        local tooltip = _G[name]
        if tooltip and not (tooltip.IsForbidden and tooltip:IsForbidden()) and tooltip.IsShown and tooltip:IsShown() then
            self:ArrangeTooltipComparisons(tooltip)
        end
    end
end

-- The SetOwner post-hook of an observed tooltip. Also run once by the shared
-- SetOwner hook for the call that first observed a late tooltip.
local function OnTooltipSetOwner(self, owner, anchor)
    comparisonClampState[self] = nil
    cursorTooltipAnchorState[self] = cursorTooltipAnchors[anchor] and anchor or nil
    -- Settings builds its lines immediately after SetOwner. Scaling on
    -- show, even next turn, leaves native wrapping/height inconsistent
    -- on Anniversary. Prepare scale before native text construction.
    if self==_G.SettingsTooltip then PopupBounds:UpdateSettingsTooltipScale(self) end
    PopupBounds:UpdateClassicTooltipClamp(self, true, anchor)
    if not Offhand.isRetail and not Offhand.isForever then
        return
    end
    if not PopupBounds.redirectingTooltipOwner then
        PopupBounds:RedirectTooltipOwner(self, owner, anchor)
    end
end

function PopupBounds:ObserveTooltip(tooltip)
    if not tooltip or tooltip._OffhandBoundsObserved then return false end
    tooltip._OffhandBoundsObserved = true
    RecordNativeClamp(tooltip) -- before any clamp or comparison layout touches it
    if tooltip.HookScript then
        if tooltip == _G.SettingsTooltip then
            tooltip:HookScript('OnShow',function(self)
                CaptureVisibleTooltip(self)
            end)
        end
        -- Shopping-tooltip OnShow fires while Retail's comparison manager is
        -- still constructing its layout. Reanchoring from that intermediate
        -- callback makes the manager and Offhand visibly alternate. Root
        -- OnShow remains a fallback for clients without a comparison manager;
        -- completed comparison transactions are handled below.
        if tooltip == _G.GameTooltip or tooltip == _G.ItemRefTooltip then
            tooltip:HookScript("OnShow", function(self)
                PopupBounds:UpdateClassicTooltipClamp(self)
                PopupBounds:ArrangeTooltipComparisons(self)
                CaptureVisibleTooltip(self)
            end)
        elseif not Offhand.isRetail and not Offhand.isForever then
            tooltip:HookScript("OnShow", function(self) PopupBounds:UpdateClassicTooltipClamp(self) end)
        end
        tooltip:HookScript("OnHide", function(self)
            comparisonClampState[self] = nil
            cursorTooltipAnchorState[self] = nil
            if self==_G.SettingsTooltip then
                PopupBounds:UpdateSettingsTooltipScale(self,true)
                detachedTooltipYielded[self]=nil
            end
            PopupBounds:RestoreClassicTooltipClamp(self)
            tooltipFitYielded[self] = nil
            PopupBounds:ClearManagedTooltip(self)
        end)
        if tooltip == _G.GameTooltip or tooltip == _G.ItemRefTooltip
            or (not Offhand.isRetail and not Offhand.isForever) then
            tooltip:HookScript("OnSizeChanged", function(self) PopupBounds:UpdateClassicTooltipClamp(self) end)
        end
    end
    if tooltip.SetOwner and hooksecurefunc then
        hooksecurefunc(tooltip, "SetOwner", OnTooltipSetOwner)
    end
    return true
end

-- A spill-only popup was placed by its addon from the whole spanned width.
-- Move it only when it clearly spilled out of the game rectangle.
local function SpillsFromGame(metrics, visualLeft, visualRight, visualTop, visualBottom)
    local gameLeft, gameRight = metrics.gameLeft, metrics.gameRight
    local gameBottom, gameTop = metrics.gameBottom, metrics.gameTop
    if not PublicNumber(gameLeft) or not PublicNumber(gameRight)
        or not PublicNumber(gameBottom) or not PublicNumber(gameTop) then return false end
    -- The pointer is on the game monitor: a popup opened from something on a
    -- workspace monitor belongs there.
    local x, y = CursorPointInUI()
    if not x or x < gameLeft or x > gameRight or y < gameBottom or y > gameTop then return false end
    -- It overlaps the game rectangle: one wholly on a workspace monitor stays.
    if math.min(visualRight, gameRight) - math.max(visualLeft, gameLeft) <= 1
        or math.min(visualTop, gameTop) - math.max(visualBottom, gameBottom) <= 1 then return false end
    -- It crosses an edge: one wholly inside needs no move.
    if visualLeft >= gameLeft - 0.5 and visualRight <= gameRight + 0.5
        and visualBottom >= gameBottom - 0.5 and visualTop <= gameTop + 0.5 then return false end
    -- It fits: an oversized popup is left as its addon made it.
    return visualRight - visualLeft <= gameRight - gameLeft
        and visualTop - visualBottom <= gameTop - gameBottom
end

function PopupBounds:Constrain(frame, attachedFrame, fitScale, spillOnly)
    if InCombatLockdown and InCombatLockdown() then return false end
    local metrics = Active()
    if not metrics or not Accessible(frame) then return false end

    local left, right, top, bottom, uiScale, frameScale = FrameBounds(frame)
    if not left then return false end
    if right <= left or top <= bottom then return false end
    local visualLeft, visualRight, visualTop, visualBottom = left, right, top, bottom
    if attachedFrame then
        local l, r, t, b = FrameBounds(attachedFrame)
        if l and r > l and t > b then
            visualLeft, visualRight = math.min(left, l), math.max(right, r)
            visualTop, visualBottom = math.max(top, t), math.min(bottom, b)
        end
    end
    local width, height = visualRight - visualLeft, visualTop - visualBottom
    if spillOnly and not SpillsFromGame(metrics, visualLeft, visualRight, visualTop, visualBottom) then
        return false
    end

    local margin = 4 * (tonumber(metrics.hudScale) or 1)
    local minLeft, maxRight = metrics.gameLeft + margin, metrics.gameRight - margin
    local minBottom, maxTop = metrics.gameBottom + margin, metrics.gameTop - margin
    if fitScale and frame.GetScale and maxRight > minLeft and maxTop > minBottom then
        local scale = frame:GetScale()
        if PublicNumber(scale) and scale > 0 then
            local limit = scale * math.min((maxRight - minLeft) / width, (maxTop - minBottom) / height)
            local ok, changed = pcall(fitScale, frame, limit)
            if ok and changed then
                -- Scaling changes both the root and its attached preview. Read
                -- their new bounds before deciding where to put the root.
                self:Constrain(frame, attachedFrame)
                return true
            end
        end
    end
    -- Move only the root. If the complete visual exceeds Mainhand, retain its
    -- scale and keep its top-left visible just as for an oversized root.
    local newLeft = left + (math.max(minLeft, math.min(visualLeft, maxRight - width)) - visualLeft)
    local newTop = top + (math.min(maxTop, math.max(visualTop, minBottom + height)) - visualTop)
    if math.abs(newLeft - left) < 0.01 and math.abs(newTop - top) < 0.01 then return false end

    local fromUI = uiScale / frameScale
    local ok = pcall(function()
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", newLeft * fromUI, newTop * fromUI)
    end)
    return ok
end

function PopupBounds:Queue(frame, getAttachedFrame, fitScale, spillOnly)
    if not frame then return end
    local function constrain()
        if frame.IsShown and not frame:IsShown() then return end
        local attached
        if getAttachedFrame then
            local ok, result = pcall(getAttachedFrame, frame)
            if ok then attached = result end
        end
        PopupBounds:Constrain(frame, attached, fitScale, spillOnly)
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, constrain) else constrain() end
end

local function Fits(left, right, top, bottom, minLeft, maxRight, maxTop, minBottom)
    return left >= minLeft and right <= maxRight and top <= maxTop and bottom >= minBottom
end

local function SetWindowPoint(frame, point, owner)
    if owner then return Offhand.API.PlaceBridgeWindow(owner, "options", frame, point) end
    -- Older external v1 callers do not provide a bridge id.
    frame:ClearAllPoints()
    frame:SetPoint(unpack(point, 1, 5))
end

local function CanLayoutAddonOptions(frame)
    return Positionable(frame) and frame.IsProtected and not frame:IsProtected()
        and not (InCombatLockdown and InCombatLockdown())
end

local function ReadWindowPoint(frame)
    if frame:GetNumPoints() ~= 1 then return end
    local point, relative, relativePoint, x, y = frame:GetPoint(1)
    if point and PublicNumber(x) and PublicNumber(y) then
        return {point, relative, relativePoint, x, y}
    end
end

local function OwnsOptionsPoint(frame, state)
    local current = ReadWindowPoint(frame)
    local applied = state.applied
    return current and applied and current[1] == applied[1] and current[2] == applied[2]
        and current[3] == applied[3] and math.abs(current[4] - applied[4]) < 0.01
        and math.abs(current[5] - applied[5]) < 0.01
end

local function Intersects(left, right, bottom, top, x1, x2, y1, y2)
    return left < x2 and right > x1 and bottom < y2 and top > y1
end

local function AnchorShift(point, low, high, full, lowName, highName)
    if point:find(lowName, 1, true) then return low end
    if point:find(highName, 1, true) then return high - full end
    return (low + high - full) / 2
end

local function FitPaddedWindow(frame, state, m, owner)
    if not CanLayoutAddonOptions(frame) or not frame:IsShown()
        or (IsMouseButtonDown and IsMouseButtonDown("LeftButton")) then return end
    local owned = state.frame == frame and OwnsOptionsPoint(frame, state)
    if not owned then state.original, state.applied, state.frame = nil, nil, nil end
    if not (m and m.paddedDualDisplay) then
        if owned and SetWindowPoint(frame, state.original, owner) ~= false then state.frame, state.original, state.applied = nil, nil, nil end
        return
    end
    local p = state.original or ReadWindowPoint(frame)
    if not p or p[2] ~= UIParent then return end
    local l, r, t, b, us, fs = FrameBounds(frame)
    if not l then return end
    local scale = fs / us
    if owned then
        local dx, dy = (state.applied[4] - p[4]) * scale, (state.applied[5] - p[5]) * scale
        l, r, b, t = l - dx, r - dx, b - dy, t - dy
    end
    local function Visible(dx, dy)
        return Intersects(l+dx, r+dx, b+dy, t+dy, m.workspaceLeft, m.workspaceRight, m.workspaceBottom, m.workspaceTop)
            or Intersects(l+dx, r+dx, b+dy, t+dy, m.gameLeft, m.gameRight, m.gameBottom, m.gameTop)
    end
    local dx, dy = 0, 0
    if not Visible(0, 0) then
        dx = AnchorShift(p[3], math.min(m.workspaceLeft, m.gameLeft), math.max(m.workspaceRight, m.gameRight), m.screenWidth, "LEFT", "RIGHT")
        dy = AnchorShift(p[3], math.min(m.workspaceBottom, m.gameBottom), math.max(m.workspaceTop, m.gameTop), m.screenHeight, "BOTTOM", "TOP")
        if not Visible(dx, dy) then dx, dy = 0, 0 end
    end
    if dx == 0 and dy == 0 then
        if owned and SetWindowPoint(frame, p, owner) ~= false then state.frame, state.original, state.applied = nil, nil, nil end
        return
    end
    local applied = {p[1], p[2], p[3], p[4] + dx / scale, p[5] + dy / scale}
    if owned and math.abs(applied[4]-state.applied[4]) < 0.01 and math.abs(applied[5]-state.applied[5]) < 0.01 then return end
    if SetWindowPoint(frame, applied, owner) == false then return end
    state.frame, state.original, state.applied = frame, p, applied
end

local function FitAddonOptions(frame, state, metrics, owner)
    if not OwnsOptionsPoint(frame, state) then state.original, state.applied = nil, nil end
    local left, right, top, bottom, uiScale, frameScale = FrameBounds(frame)
    if not left then return end
    local workspace = Offhand.WorkspaceRegions and Offhand.WorkspaceRegions:ForFrame(metrics, frame) or metrics
    if Fits(left, right, top, bottom, metrics.gameLeft, metrics.gameRight, metrics.gameTop, metrics.gameBottom)
        or Fits(left, right, top, bottom, workspace.workspaceLeft, workspace.workspaceRight,
            workspace.workspaceTop, workspace.workspaceBottom) then return end
    local point = state.original or ReadWindowPoint(frame)
    if not point then return end
    local margin = 4
    local width, height = right - left, top - bottom
    if point[1] == "CENTER" and (not point[2] or point[2] == UIParent) then
        left = (metrics.gameLeft + metrics.gameRight - width) / 2
        top = (metrics.gameBottom + metrics.gameTop + height) / 2
    end
    local newLeft = math.max(metrics.gameLeft + margin,
        math.min(left, metrics.gameRight - margin - width))
    local newTop = math.min(metrics.gameTop - margin,
        math.max(top, metrics.gameBottom + margin + height))
    local fromUI = uiScale / frameScale
    local applied = {"TOPLEFT", UIParent, "BOTTOMLEFT", newLeft * fromUI, newTop * fromUI}
    if SetWindowPoint(frame, applied, owner) == false then return end
    state.original, state.applied = point, ReadWindowPoint(frame)
end

local function GetOptionsMetrics()
    local viewport = Offhand.Viewport
    local metrics = Offhand.db and Offhand.db.enabled and viewport and viewport:GetMetrics()
    return metrics and metrics.isSpanned and metrics or nil
end

local function GetOptionsBounds(frame, metrics)
    if FrameCenterInside(frame, metrics.gameLeft, metrics.gameBottom, metrics.gameRight, metrics.gameTop) then
        return metrics.gameLeft, metrics.gameRight, metrics.gameTop, metrics.gameBottom
    end
    if Offhand.WorkspaceRegions then metrics = Offhand.WorkspaceRegions:ForFrame(metrics, frame) end
    if FrameCenterInside(frame, metrics.workspaceLeft, metrics.workspaceBottom,
        metrics.workspaceRight, metrics.workspaceTop) then
        return metrics.workspaceLeft, metrics.workspaceRight, metrics.workspaceTop, metrics.workspaceBottom
    end
end

-- The generic addon options window fitting helpers, for the bridges that fit
-- an addon's own options window (Offhand.API.GetOptionsWindowHelpers()).
PopupBounds.optionsWindowHelpers = {
    CanLayoutAddonOptions = CanLayoutAddonOptions,
    ReadWindowPoint = ReadWindowPoint,
    SetWindowPoint = SetWindowPoint,
    OwnsOptionsPoint = OwnsOptionsPoint,
    FitAddonOptions = FitAddonOptions,
    FitPaddedWindow = FitPaddedWindow,
    GetOptionsBounds = GetOptionsBounds,
    FrameBounds = FrameBounds,
    Fits = Fits,
    PublicNumber = PublicNumber,
}

-- Addon options windows are fitted by their bridges. The metrics are read at
-- most once per pass, and only when a bridge asks for them.
function PopupBounds:RefreshAddonOptions()
    if not Offhand.isForever then return end
    local bridges = Offhand.Bridges
    if not bridges or not bridges.RefreshAddonOptions then return end
    local metrics, read
    bridges:RefreshAddonOptions(function()
        if not read then metrics, read = GetOptionsMetrics(), true end
        return metrics
    end)
end

-- Leaving combat refits the options windows a combat layout pass skipped.
-- The bridges install their own addon hooks from InitializePopupWindows().
local function InitializeAddonOptions()
    if not Offhand.isForever or not hooksecurefunc or not CreateFrame then return end
    local observer = CreateFrame("Frame")
    observer:RegisterEvent("PLAYER_REGEN_ENABLED")
    observer:SetScript("OnEvent", function()
        PopupBounds:RefreshAddonOptions()
    end)
end

local function LegacyUnitMenu(dropdown)
    if not dropdown then return false end
    return dropdown.unit ~= nil or dropdown.which ~= nil
        or dropdown == _G.PlayerFrameDropDown or dropdown == _G.TargetFrameDropDown
        or dropdown == _G.FocusFrameDropDown
end

function PopupBounds:Initialize()
    if self.initialized then return end
    self.initialized = true
    InitializeAddonOptions()

    -- A bridge may observe an addon's presentation windows from its own timer.
    local bridges = Offhand.Bridges
    if bridges and bridges.InitializePopupWindows then bridges:InitializePopupWindows() end

    -- Mainline and current Classic branches expose the acquired menu frame as a
    -- supported proxy. Registering against unit-menu tags avoids scanning _G or
    -- touching unrelated addon menus.
    if Menu and Menu.ModifyMenu then
        for _, tag in ipairs(unitMenuTags) do
            pcall(Menu.ModifyMenu, tag, function(_, rootDescription)
                if rootDescription and rootDescription.AddMenuAcquiredCallback then
                    rootDescription:AddMenuAcquiredCallback(function(menuFrame)
                        PopupBounds:Queue(menuFrame)
                    end)
                end
            end)
        end
    end

    -- Every other menu of the menu system is pulled in only when it spilled
    -- out of the game rectangle while opened from the game monitor. A unit
    -- menu is queued twice, by its tag above and here; the spill-only pass
    -- then finds it inside and leaves it.
    if Menu and type(Menu.GetManager) == "function" and hooksecurefunc then
        local okManager, manager = pcall(Menu.GetManager)
        if okManager and type(manager) == "table" then
            local function QueueOpenMenu()
                local ok, menu = pcall(function() return manager:GetOpenMenu() end)
                if ok and type(menu) == "table" and menu.GetLeft then
                    PopupBounds:Queue(menu, nil, nil, true)
                end
            end
            for _, method in ipairs({ "OpenMenu", "OpenContextMenu" }) do
                if type(manager[method]) == "function" then
                    pcall(hooksecurefunc, manager, method, QueueOpenMenu)
                end
            end
        end
    end

    -- Legacy UnitPopup uses the shared DropDownList frames. Observe the native
    -- open transaction after Blizzard has sized them: unit menus are moved
    -- inside, every other dropdown only when it spilled out of the game.
    if ToggleDropDownMenu and hooksecurefunc then
        hooksecurefunc("ToggleDropDownMenu", function(_, _, dropdown)
            local spillOnly = not LegacyUnitMenu(dropdown)
            for index = 1, 3 do
                local menuFrame = _G["DropDownList" .. index]
                if menuFrame and (not menuFrame.IsShown or menuFrame:IsShown()) then
                    PopupBounds:Queue(menuFrame, nil, nil, spillOnly)
                end
            end
        end)
    end

    -- Known Blizzard tooltip roots are sufficient for item/comparison routing;
    -- avoid another recurring global scan.
    for _, name in ipairs({ "GameTooltip", "ItemRefTooltip",
        "ShoppingTooltip1", "ShoppingTooltip2", "ShoppingTooltip3" }) do
        PopupBounds:ObserveTooltip(_G[name])
    end

    -- An addon's own GameTooltip created after login shares the tooltip
    -- methods. Observe it on its first SetOwner and handle that call as the
    -- instance hook, installed only now, would have.
    local tooltipMeta = _G.GameTooltip and getmetatable and getmetatable(_G.GameTooltip)
    local tooltipMethods = type(tooltipMeta) == "table" and tooltipMeta.__index
    if type(tooltipMethods) == "table" and type(tooltipMethods.SetOwner) == "function" and hooksecurefunc then
        pcall(hooksecurefunc, tooltipMethods, "SetOwner", function(self, owner, anchor)
            if type(self) ~= "table" or self._OffhandBoundsObserved then return end
            local ok, forbidden = pcall(function() return self.IsForbidden and self:IsForbidden() end)
            if not ok or forbidden then return end
            PopupBounds:ObserveTooltip(self)
            OnTooltipSetOwner(self, owner, anchor)
        end)
    end

    -- Retail anchors all comparison cards before returning from this function.
    -- A post-hook therefore corrects the completed layout in the same UI
    -- transaction, without a timer or a visible native/corrected alternation.
    if (Offhand.isRetail or Offhand.isForever) and GameTooltip_ShowCompareItem and hooksecurefunc then
        hooksecurefunc("GameTooltip_ShowCompareItem", function(tooltip)
            PopupBounds:ArrangeTooltipComparisons(tooltip or _G.GameTooltip)
        end)
    end

    -- Current Retail and Forever builds finalize equipped-item cards through
    -- TooltipComparisonManager after the individual ShoppingTooltip OnShow
    -- scripts have fired. Constrain the completed group synchronously by moving
    -- only its root; never rewrite the manager-owned comparison dependencies.
    if (Offhand.isRetail or Offhand.isForever) and TooltipComparisonManager
        and type(TooltipComparisonManager.AnchorShoppingTooltips) == "function"
        and hooksecurefunc then
        hooksecurefunc(TooltipComparisonManager, "AnchorShoppingTooltips",
            function(manager)
                local tooltip = manager and manager.tooltip or _G.GameTooltip
                PopupBounds:ArrangeTooltipComparisons(tooltip)
            end)
    end

    -- Combined Backpack item buttons use GameTooltip_SetDefaultAnchor on
    -- Retail. That helper calls SetOwner(ANCHOR_NONE) and then assigns its own
    -- full-screen BOTTOMRIGHT point, so correcting only SetOwner is overwritten
    -- later in the same function. Reapply the physical-workspace direction
    -- after the complete helper transaction, before the tooltip is shown.
    if (Offhand.isRetail or Offhand.isForever) and GameTooltip_SetDefaultAnchor and hooksecurefunc then
        hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tooltip, owner)
            PopupBounds:RedirectTooltipOwner(tooltip, owner, "ANCHOR_NONE")
        end)
    end
    if Offhand.isForever and type(ContainerFrameItemButton_CalculateItemTooltipAnchors) == "function"
        and hooksecurefunc and type(hasanysecretvalues) == "function" then
        hooksecurefunc("ContainerFrameItemButton_CalculateItemTooltipAnchors", function(slot, tip)
            if InCombatLockdown() and not hasanysecretvalues(slot, tip) and slot and tip == _G.GameTooltip then
                pcall(AdjustCombatBagTooltip, slot, tip)
            end
        end)
    end
end
