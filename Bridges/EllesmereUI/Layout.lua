--[[
    Offhand: Multi-Monitor Setup Addon
    Bridges/EllesmereUI/Layout.lua: built-in HUD layout transfer for EllesmereUI

    This is the former Core/ForeverEllesmereLayout.lua moved behind the bridge
    contract; its behaviour is unchanged. It reads the layout transfer source,
    Offhand's enabled, input and viewport state and its locale text, and prints,
    through Offhand.API only.

    Like the core module it exists on the Forever client only, whether or not
    EllesmereUI is loaded (IsAvailable checks EllesmereUI when it is asked). It
    registers as Offhand's HUD transfer provider (Offhand.API.RegisterHUDTransfer)
    and adds the /offhand ellesmere command to the suite's bridge. Preview.lua
    beside this file adds the visual preview. See README.md.
--]]

-- One-time handoffs between Forever Edit Mode and EllesmereUI profiles.
local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.RegisterBridge) ~= "function"
    or type(API.RegisterHUDTransfer) ~= "function" or type(API.GetBridgeNamespace) ~= "function"
    or type(API.IsForeverClient) ~= "function" or type(API.GetHUDTransferSource) ~= "function" then return end
if not API.IsForeverClient() then return end
local Transfer = {}

local actionBars = "EllesmereUIActionBars"
local minimap = "EllesmereUIMinimap"
local units = "EllesmereUIUnitFrames"
local cooldowns = "EllesmereUICooldownManager"
local resources = "EllesmereUIResourceBars"
local raidFrames = "EllesmereUIRaidFrames"
local chat = "EllesmereUIChat"
local blizzardSkin = "EllesmereUIBlizzardSkin"
local mappings = {
    {system = "ActionBar", indices = "EditModeActionBarSystemIndices", index = "MainBar",
        label = "ELLESMERE_HUD_MAIN_BAR", folder = actionBars, key = "MainBar",
        positionTable = "barPositions", positionKey = "MainBar", nativeReference = "MicroMenuContainer"},
    {system = "Minimap", label = "ELLESMERE_HUD_MINIMAP", folder = minimap,
        key = "EBS_Minimap", positionTable = "minimap", positionKey = "position"},
    {system = "UnitFrame", indices = "EditModeUnitFrameSystemIndices", index = "Player",
        label = "ELLESMERE_HUD_PLAYER", folder = units, key = "player",
        positionTable = "positions", positionKey = "player"},
    {system = "UnitFrame", indices = "EditModeUnitFrameSystemIndices", index = "Target",
        label = "ELLESMERE_HUD_TARGET", folder = units, key = "target",
        positionTable = "positions", positionKey = "target"},
    {system = "UnitFrame", indices = "EditModeUnitFrameSystemIndices", index = "Focus",
        label = "ELLESMERE_HUD_FOCUS", folder = units, key = "focus",
        positionTable = "positions", positionKey = "focus"},
}
for number, index in ipairs({"Bar2", "Bar3", "RightBar1", "RightBar2", "ExtraBar1", "ExtraBar2", "ExtraBar3"}) do
    local key = "Bar" .. (number + 1)
    mappings[#mappings + 1] = {system = "ActionBar", indices = "EditModeActionBarSystemIndices", index = index,
        label = "ELLESMERE_HUD_NUMBERED_BAR", number = number + 1, folder = actionBars, key = key,
        positionTable = "barPositions", positionKey = key, optional = true}
end

-- Only providers whose profile position schema has been inspected are included.
-- Do not call vendor savePos callbacks: those edit the active profile immediately.
local cooldownViewerIndices = {
    CDM_cooldowns = "Essential",
    CDM_utility = "Utility",
    CDM_buffs = "BuffIcon",
}

local function Mappings(eui)
    local result, seen = {}, {}
    for _, map in ipairs(mappings) do result[#result + 1], seen[map.key] = map, true end
    local keys = {}
    for key in pairs(eui._unlockRegisteredElements or {}) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local folder, positions, positionKey, localOffsets, profileRoot, centerXY, extraLeft
        local system, indices, index, nativeReference
        if key == "StanceBar" then
            folder, positions, positionKey = actionBars, "barPositions", key
            system, indices, index, nativeReference = "ActionBar", "EditModeActionBarSystemIndices", {"StanceBar", "Stance"}, "MicroMenuContainer"
        elseif key == "PetBar" then
            folder, positions, positionKey = actionBars, "barPositions", key
            system, indices, index, nativeReference = "ActionBar", "EditModeActionBarSystemIndices", {"PetActionBar", "PetBar"}, "MicroMenuContainer"
        elseif key == "boss" then
            folder, positions, positionKey = units, "positions", key
            system, indices, index = "UnitFrame", "EditModeUnitFrameSystemIndices", {"Boss", "BossFrame", "BossFrames"}
        elseif key == "pet" or key == "targettarget"
            or key == "playerCastbar" or key == "targetCastbar" or key == "focusCastbar" or key == "petCastbar" then
            folder, positions, positionKey = units, "positions", key
            localOffsets = key:find("Castbar", 1, true) ~= nil
        elseif key:match("^CDM_[%w_]+$") then
            folder, positions, positionKey = cooldowns, "cdmBarPositions", key:sub(5)
            local cdmIndex = cooldownViewerIndices[key]
            if cdmIndex then
                system, indices, index = "CooldownViewer", "EditModeCooldownViewerSystemIndices", cdmIndex
            end
        elseif key == "ERB_CastBar" then
            folder, positions, positionKey = resources, "castBar", "unlockPos"
            system, nativeReference = "CastBar", "MicroMenuContainer"
        elseif key == "RF_PartyFrames" then
            folder, positions, positionKey = raidFrames, nil, "partyUnlockPos"
            system, indices, index = "UnitFrame", "EditModeUnitFrameSystemIndices", {"Party", "PartyFrame", "PartyFrames"}
        elseif key == "RF_RaidFrames" then
            folder, positions, positionKey = raidFrames, nil, "unlockPos"
            system, indices, index = "UnitFrame", "EditModeUnitFrameSystemIndices", {"Raid", "RaidFrame", "RaidFrames"}
        elseif key == "ECHAT_BNToast" then
            folder, positions, positionKey = chat, "chat", "toastPosition"
        elseif key == "EBS_ShardTransfer" then
            folder, positionKey = blizzardSkin, "shardTransferPos"
            profileRoot, centerXY, extraLeft = true, true, 29
        end
        if folder and not seen[key] then
            result[#result + 1] = {key = key, folder = folder, positionTable = positions,
                positionKey = positionKey, optional = true, fitFallback = true, localOffsets = localOffsets,
                profileRoot = profileRoot, centerXY = centerXY, extraLeft = extraLeft,
                system = system, indices = indices, index = index, nativeReference = nativeReference,
                displayLabel = eui._unlockRegisteredElements[key].label}
        elseif key:match("^TBB_%d+$") then
            local ns = eui._ModuleNS and eui._ModuleNS[cooldowns]
            local spec = ns and ns.GetActiveSpecKey and ns.GetActiveSpecKey()
            if spec then
                result[#result + 1] = {key = key, folder = cooldowns, optional = true, fitFallback = true,
                    specKey = spec, positionTable = "tbbPositions", positionKey = key:sub(5),
                    system = "CooldownViewer", indices = "EditModeCooldownViewerSystemIndices", index = "BuffBar",
                    displayLabel = eui._unlockRegisteredElements[key].label}
            end
        end
    end
    return result
end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for key, child in pairs(value) do out[key] = Copy(child) end
    return out
end

local function UnavailableReason(folder)
    local api = C_AddOns
    if not (api and api.GetAddOnInfo and api.GetAddOnEnableState and api.IsAddOnLoaded) then
        return "ELLESMERE_HUD_MODULE_MISSING"
    end
    local function State(name)
        local installed, title, _, _, loadReason = api.GetAddOnInfo(name)
        if not installed then return "ELLESMERE_HUD_INSTALL_MODULE", name end
        -- Forever's incarnation name can differ from UnitName("player").
        -- The loader's current DISABLED reason is authoritative; passing the
        -- shortened character name can incorrectly report another scope enabled.
        if loadReason == "DISABLED" or api.GetAddOnEnableState(name) == 0 then
            return "ELLESMERE_HUD_ENABLE_MODULE", title or name
        end
    end
    local reason, name = State(folder)
    if reason then return reason, {name} end
    if api.GetAddOnDependencies then
        for _, dependency in ipairs({api.GetAddOnDependencies(folder)}) do
            reason, name = State(dependency)
            if reason then return reason, {name} end
        end
    end
    local _, title = api.GetAddOnInfo(folder)
    return api.IsAddOnLoaded(folder) and "ELLESMERE_HUD_CHECK_MODULE" or "ELLESMERE_HUD_RELOAD_MODULE",
        {title or folder}
end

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

local function ProfileOffsetScale(map, targetScale, uiScale)
    -- Unit Frames and profile-root UIParent centers (e.g. World Refresh Timer)
    -- store UIParent-space offsets; Action Bars and Minimap store frame-local offsets.
    return (map.centerXY or (map.folder == units and not map.localOffsets)) and 1 or uiScale / targetScale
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

local function Position(context, map, target)
    local raw = FindSystem(context.source, map)
    local generated = FindSystem(context.generated, map)
    -- Offhand leaves EUI-owned rows equal to their source. Project those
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
    local ratio = ProfileOffsetScale(map, targetScale, uiScale)
    return {point = anchor.point, relPoint = relativePoint, x = x * ratio, y = y * ratio}, x + screenX, y + screenY
end

local function Fits(b, rect)
    return rect and b.left >= rect.left and b.bottom >= rect.bottom
        and b.left + b.width <= rect.right and b.bottom + b.height <= rect.top
end

local function HasOverrideData(value, depth)
    if type(value) ~= "table" then return value ~= nil end
    if depth > 12 then return next(value) ~= nil end
    for _, child in pairs(value) do
        if HasOverrideData(child, depth + 1) then return true end
    end
    return false
end

local function HasOverrides(profile)
    if type(profile) ~= "table" then return false end
    -- The vendor lazily creates empty stores, including layouts = {}. Those
    -- do not override anything. Nonempty stores must still block the import:
    -- partial imports retain them and could overwrite the new positions later.
    -- Group names/spec assignments alone are metadata, not overridden values.
    for _, key in ipairs({"specOverrides", "condOverrides",
        "specUnlockOverrides", "condUnlockOverrides", "specBmOverrides", "condBmOverrides",
        "specDmOverrides", "condDmOverrides", "unlockOverrideAnchors"}) do
        if profile[key] and HasOverrideData(profile[key], 0) then return true end
    end
    return false
end

local function ElementFrame(eui, key)
    local element = eui._unlockRegisteredElements and eui._unlockRegisteredElements[key]
    if element and type(element.getFrame) == "function" then
        local ok, frame = pcall(element.getFrame, key)
        if ok then return frame end
    end
end

local function ElementHidden(eui, key)
    local element = eui._unlockRegisteredElements and eui._unlockRegisteredElements[key]
    if element and type(element.isHidden) == "function" then
        local ok, hidden = pcall(element.isHidden, key)
        return ok and hidden == true
    end
end

local function ElementName(eui, key)
    local element = key and eui._unlockRegisteredElements and eui._unlockRegisteredElements[key]
    return element and element.label or key
end

local function ElementOverhang(eui, key, frame, uiScale, map)
    local element = eui._unlockRegisteredElements and eui._unlockRegisteredElements[key]
    local padL, padR, padT, padB = map and map.extraLeft or 0, 0, 0, 0
    if element and type(element.getInsets) == "function" then
        local ok, l, r, t, b = pcall(element.getInsets, key)
        if ok and PublicNumber(l) then
            local scale = Scale(frame)
            local ratio = scale and uiScale and (scale / uiScale) or 1
            if l < 0 then padL = padL - l * ratio end
            if PublicNumber(r) and r < 0 then padR = padR - r * ratio end
            if PublicNumber(t) and t < 0 then padT = padT - t * ratio end
            if PublicNumber(b) and b < 0 then padB = padB - b * ratio end
        end
    end
    return padL, padR, padT, padB
end

local function GamepadMinimapObstacles(eui, uiScale)
    local obstacles = {}
    for _, map in ipairs(Mappings(eui)) do
        if map.folder == actionBars and not ElementHidden(eui, map.key) then
            local bounds = FrameBounds(ElementFrame(eui, map.key), uiScale)
            if bounds then
                bounds.key = map.key
                obstacles[#obstacles + 1] = bounds
            end
        end
    end
    for _, name in ipairs({"BuffFrame", "DebuffFrame"}) do
        local frame = _G[name]
        if frame and frame.IsVisible and not (frame.IsForbidden and frame:IsForbidden()) and frame:IsVisible() then
            local bounds = FrameBounds(frame, uiScale)
            if bounds then obstacles[#obstacles + 1] = bounds end
        end
    end
    return obstacles
end

local frameClearance = 8

local function Overlaps(left, bottom, group, obstacle)
    return left < obstacle.left + obstacle.width + frameClearance and left > obstacle.left - group.width - frameClearance
        and bottom < obstacle.bottom + obstacle.height + frameClearance
        and bottom > obstacle.bottom - group.height - frameClearance
end

local function ClearsObstacles(left, bottom, group, obstacles, members)
    for _, obstacle in ipairs(obstacles) do
        if not members[obstacle.key] and Overlaps(left, bottom, group, obstacle) then
            return false
        end
    end
    return true
end

local function ClearPosition(left, bottom, group, rect, obstacles, members)
    if ClearsObstacles(left, bottom, group, obstacles, members) then return left, bottom end
    local xs, ys = {left}, {bottom}
    -- Any nearest clear position keeps a preferred axis or touches a padded
    -- obstacle edge. Check combinations to fit between several frames.
    for _, obstacle in ipairs(obstacles) do
        if not members[obstacle.key] then
            xs[#xs + 1] = obstacle.left - group.width - frameClearance
            xs[#xs + 1] = obstacle.left + obstacle.width + frameClearance
            ys[#ys + 1] = obstacle.bottom - group.height - frameClearance
            ys[#ys + 1] = obstacle.bottom + obstacle.height + frameClearance
        end
    end
    local bestX, bestY, bestDistance
    for _, x in ipairs(xs) do
        if x >= rect.left and x <= rect.right - group.width then
            for _, y in ipairs(ys) do
                local distance = (x - left) ^ 2 + (y - bottom) ^ 2
                if y >= rect.bottom and y <= rect.top - group.height and (not bestDistance or distance < bestDistance)
                    and ClearsObstacles(x, y, group, obstacles, members) then
                    bestX, bestY, bestDistance = x, y, distance
                end
            end
        end
    end
    return bestX or left, bestY or bottom
end

local function PlaceGroup(row, bounds, group, rect, ratio, obstacles, members)
    if group.width > rect.width or group.height > rect.height then
        row.position, row.proposed = nil, nil
        return
    end
    local dx, dy = row.proposed.left - bounds.left, row.proposed.bottom - bounds.bottom
    local left = math.max(rect.left, math.min(group.left + dx, rect.right - group.width))
    local bottom = math.max(rect.bottom, math.min(group.bottom + dy, rect.top - group.height))
    if obstacles then left, bottom = ClearPosition(left, bottom, group, rect, obstacles, members) end
    dx, dy = left - group.left, bottom - group.bottom
    row.position.x = row.position.x + (bounds.left + dx - row.proposed.left) * ratio
    row.position.y = row.position.y + (bounds.bottom + dy - row.proposed.bottom) * ratio
    row.proposed.left, row.proposed.bottom = bounds.left + dx, bounds.bottom + dy
    row.groupProposed = {left = left, bottom = bottom, width = group.width, height = group.height}
end

local function FitDefaultFocus(row, targetRow, rect)
    local focus = row.groupProposed
    local target = targetRow and (targetRow.groupProposed or targetRow.groupCurrent or targetRow.current)
    if not focus or not target or not Overlaps(focus.left, focus.bottom, focus, target) then return end
    -- Keep the stock horizontal relationship if the wider replacement fits.
    local left, bottom = target.left + target.width + frameClearance, focus.bottom
    if left + focus.width > rect.right then
        left, bottom = focus.left, target.bottom + target.height + frameClearance
    end
    if left < rect.left or left + focus.width > rect.right or bottom + focus.height > rect.top then return end
    local dx, dy = left - focus.left, bottom - focus.bottom
    row.position.x, row.position.y = row.position.x + dx, row.position.y + dy
    row.proposed.left, row.proposed.bottom = row.proposed.left + dx, row.proposed.bottom + dy
    focus.left, focus.bottom = left, bottom
end

local function GroupBounds(eui, key, bounds, uiScale, map)
    local anchors = EllesmereUIDB and EllesmereUIDB.unlockAnchors
    if eui.IsUnlockAnchored(key) then
        local link = type(anchors) == "table" and anchors[key]
        local target = type(link) == "table" and link.target or nil
        if target ~= nil and type(target) ~= "string" then return nil, nil, "ELLESMERE_HUD_ANCHOR_GRAPH" end
        local cursor, seen, count = key, {}, 0
        while type(anchors) == "table" and type(anchors[cursor]) == "table" and anchors[cursor].target do
            if seen[cursor] or count >= 100 then return nil, nil, "ELLESMERE_HUD_ANCHOR_GRAPH" end
            if type(anchors[cursor].target) ~= "string" then return nil, nil, "ELLESMERE_HUD_ANCHOR_GRAPH" end
            seen[cursor], cursor, count = true, anchors[cursor].target, count + 1
        end
        if target and type(eui.IsScreenEdgeKey) == "function" and eui.IsScreenEdgeKey(target) then
            return nil, nil, "ELLESMERE_HUD_SCREEN_EDGE", {ElementName(eui, target)}
        end
        return nil, nil, target and "ELLESMERE_HUD_FOLLOWS" or "ELLESMERE_HUD_ANCHORED",
            target and {ElementName(eui, target)} or nil
    end
    if not bounds then return nil, nil, "ELLESMERE_HUD_BOUNDS" end
    local padL, padR, padT, padB = ElementOverhang(eui, key, ElementFrame(eui, key), uiScale, map)
    local group = {left = bounds.left - padL, bottom = bounds.bottom - padB,
        width = bounds.width + padL + padR, height = bounds.height + padT + padB}
    local keys, members = {key}, {[key] = true}
    if key:match("^TBB_%d+$") then
        local ns = eui._ModuleNS and eui._ModuleNS[cooldowns]
        local tbb = ns and ns.GetTrackedBuffBars and ns.GetTrackedBuffBars()
        local bars = tbb and tbb.bars
        local cfg = bars and bars[tonumber(key:sub(5))]
        local gid = cfg and ns.TBBBarGroupID and ns.TBBBarGroupID(cfg)
        if gid and gid ~= 0 then
            for index, member in ipairs(bars) do
                local child = "TBB_" .. index
                if child ~= key and ns.TBBBarGroupID(member) == gid then
                    local b = FrameBounds(ElementFrame(eui, child), uiScale)
                    if not b then return nil, nil, "ELLESMERE_HUD_CHILD_BOUNDS", {ElementName(eui, child)} end
                    local right, top = math.max(group.left + group.width, b.left + b.width),
                        math.max(group.bottom + group.height, b.bottom + b.height)
                    group.left, group.bottom = math.min(group.left, b.left), math.min(group.bottom, b.bottom)
                    group.width, group.height = right - group.left, top - group.bottom
                    members[child], keys[#keys + 1] = true, child
                end
            end
        end
    end
    if type(anchors) == "table" then
        local i = 1
        while i <= #keys do
            for child, link in pairs(anchors) do
                if type(link) == "table" and link.target == keys[i] then
                    if members[child] or #keys >= 100 then return nil, nil, "ELLESMERE_HUD_ANCHOR_GRAPH" end
                    members[child], keys[#keys + 1] = true, child
                    local childFrame = ElementFrame(eui, child)
                    local b = FrameBounds(childFrame, uiScale)
                    if b then
                        local cl, cr, ct, cb = ElementOverhang(eui, child, childFrame, uiScale)
                        local right = math.max(group.left + group.width, b.left + b.width + cr)
                        local top = math.max(group.bottom + group.height, b.bottom + b.height + ct)
                        group.left, group.bottom = math.min(group.left, b.left - cl), math.min(group.bottom, b.bottom - cb)
                        group.width, group.height = right - group.left, top - group.bottom
                    elseif not ElementHidden(eui, child) then
                        return nil, nil, "ELLESMERE_HUD_CHILD_BOUNDS", {ElementName(eui, child)}
                    end
                end
            end
            i = i + 1
        end
    end
    return group, #keys > 1, nil, nil, members
end


local function FitPosition(map, left, bottom, bounds, rect, ratio)
    if map.centerXY then
        return {point = "CENTER", relPoint = "CENTER",
            x = left + bounds.width / 2 - rect.screenWidth / 2,
            y = bottom + bounds.height / 2 - rect.screenHeight / 2}
    end
    return {point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = left * ratio, y = bottom * ratio}
end

local function GetWorkspaceRect()
    local metrics = API.GetViewportMetrics()
    if metrics and metrics.isSpanned and metrics.workspaceRight > metrics.workspaceLeft
        and metrics.workspaceTop > metrics.workspaceBottom then
        return {left = metrics.workspaceLeft, bottom = metrics.workspaceBottom,
            right = metrics.workspaceRight, top = metrics.workspaceTop}
    end
end

function Transfer:IsAvailable()
    local eui = _G.EllesmereUI
    return API.IsEnabled() and eui and type(eui.IsUnlockAnchored) == "function"
end

function Transfer:Preview(direction)
    direction = direction or "fit"
    local eui = _G.EllesmereUI
    if not self:IsAvailable() or not Enum then return nil, "ELLESMERE_HUD_UNAVAILABLE" end
    local manager = _G.EditModeManagerFrame
    if InCombatLockdown() or (manager and (manager.editModeActive or (manager.IsShown and manager:IsShown())))
        or (eui.IsUnlockModeActive and eui:IsUnlockModeActive())
        or (eui.SpecOverrides_EditSessionActive and eui.SpecOverrides_EditSessionActive())
        or API.IsInputReserved() then
        return nil, "ELLESMERE_HUD_BUSY"
    end
    local targetSizes = {}
    local uiScale = Scale(UIParent)
    for _, map in ipairs(Mappings(eui)) do
        if map.index == "RightBar1" or map.index == "RightBar2" then
            local bounds = uiScale and FrameBounds(ElementFrame(eui, map.key), uiScale)
            local index = Enum.EditModeActionBarSystemIndices and Enum.EditModeActionBarSystemIndices[map.index]
            if bounds and index then targetSizes[index] = {width = bounds.width, height = bounds.height} end
        end
    end
    local context = API.GetHUDTransferSource(direction == "fit", targetSizes)
    if not context and direction ~= "fit" then
        context = API.GetHUDTransferSource(true)
    end
    if not context then return nil, "ELLESMERE_HUD_NO_LAYOUT" end
    local rect = context.rect
    context.unavailable = nil
    context.block = nil
    context.workspace = GetWorkspaceRect()
    context.profileName = eui.GetActiveProfileName and eui.GetActiveProfileName()
    local profile = eui.GetActiveProfileData and eui.GetActiveProfileData()
    if HasOverrides(profile) then context.block = "ELLESMERE_HUD_OVERRIDES" end
    if (direction == "ellesmere" or direction == "blizzard") and not context.generated then
        context.block = "ELLESMERE_HUD_NEED_NATIVE"
    end
    local minimapObstacles = context.controller and direction ~= "blizzard" and uiScale and GamepadMinimapObstacles(eui, uiScale)
    local rows, targetRow = {}
    for _, map in ipairs(Mappings(eui)) do
        local destination = rect
        if map.fitFallback and rect.width > 32 and rect.height > 32 then
            destination = {left = rect.left + 8, bottom = rect.bottom + 8,
                right = rect.right - 8, top = rect.top - 8, width = rect.width - 16, height = rect.height - 16}
        end
        local row = {map = map}
        local frame = ElementFrame(eui, map.key)
        if not map.optional or (frame and not ElementHidden(eui, map.key)) then
            local bounds = uiScale and FrameBounds(frame, uiScale)
            row.current = bounds
            local group, members
            if direction ~= "blizzard" then
                group, row.linkedGroup, row.reason, row.reasonArgs, members = GroupBounds(eui, map.key, bounds, uiScale, map)
                if row.linkedGroup or (group and bounds and (group.left ~= bounds.left or group.bottom ~= bounds.bottom
                    or group.width ~= bounds.width or group.height ~= bounds.height)) then
                    row.groupCurrent = group
                end
            end
            local obstacles = map.folder == minimap and minimapObstacles
            if context.controller and map.folder == actionBars then
                row.reason = "ELLESMERE_HUD_NATIVE_PAD"
            elseif not frame then
                row.reason, row.reasonArgs = UnavailableReason(map.folder)
                context.unavailable = true
            elseif direction ~= "blizzard" and not group then
                row.reason = row.reason or "ELLESMERE_HUD_BOUNDS"
            elseif direction ~= "blizzard" and not Fits(group, rect)
                and (group.width > destination.width or group.height > destination.height) then
                row.reason = "ELLESMERE_HUD_GROUP_TOO_LARGE"
            elseif direction == "fit" and bounds then
                if Fits(group, rect) and (not obstacles
                    or ClearsObstacles(group.left, group.bottom, group, obstacles, members)) then
                    row.reason = "ELLESMERE_HUD_KEEP"
                elseif group.width <= destination.width and group.height <= destination.height then
                    local left = math.max(destination.left, math.min(bounds.left, destination.right - bounds.width))
                    local bottom = math.max(destination.bottom, math.min(bounds.bottom, destination.top - bounds.height))
                    row.proposed = {left = left, bottom = bottom, width = bounds.width, height = bounds.height}
                    local ratio = ProfileOffsetScale(map, Scale(frame), uiScale)
                    row.position = FitPosition(map, left, bottom, bounds, rect, ratio)
                    PlaceGroup(row, bounds, group, destination, ratio, obstacles, members)
                end
            elseif direction == "blizzard" and bounds then
                local entry = FindSystem(context.generated, map)
                if entry and not entry.anchorInfo2 and (Fits(bounds, rect) or Fits(bounds, context.workspace)) then
                    local x, y = bounds.left + bounds.width / 2, bounds.bottom + bounds.height / 2
                    row.system, row.systemIndex = entry.system, entry.systemIndex
                    row.anchor = {point = "CENTER", relativePoint = "BOTTOMLEFT", relativeTo = "UIParent",
                        offsetX = x, offsetY = y}
                    -- The native frame can have a different size. Show the destination anchor.
                    row.proposed = {left = x, bottom = y, width = 0, height = 0}
                end
            elseif direction == "ellesmere" and not context.block then
                local x, y
                row.position, x, y = Position(context, map, frame)
                if row.position then
                    local width, height = bounds and bounds.width or 0, bounds and bounds.height or 0
                    local dx, dy = PointOrigin(row.position.point, 0, 0, width, height)
                    row.proposed = {left = x - dx, bottom = y - dy, width = width, height = height}
                    PlaceGroup(row, bounds, group, destination, ProfileOffsetScale(map, Scale(frame), uiScale),
                        obstacles, members)
                    if context.controller and map.key == "focus" and context.transferDefaults
                        and context.transferDefaults[FindSystem(context.transferLayout, map)] then
                        FitDefaultFocus(row, targetRow, rect)
                    end
                elseif map.fitFallback and bounds and Fits(group, rect) then
                    row.reason = "ELLESMERE_HUD_KEEP"
                elseif map.fitFallback and bounds and group.width <= destination.width and group.height <= destination.height then
                    -- EUI-only elements have no serialized Blizzard equivalent.
                    -- Project their screen proportions into Mainhand once, then
                    -- keep their linked group fully inside the viewport.
                    local left = rect.left + (bounds.left + bounds.width / 2) / rect.screenWidth * rect.width - bounds.width / 2
                    local bottom = rect.bottom + (bounds.bottom + bounds.height / 2) / rect.screenHeight * rect.height - bounds.height / 2
                    local ratio = ProfileOffsetScale(map, Scale(frame), uiScale)
                    row.proposed = {left = left, bottom = bottom, width = bounds.width, height = bounds.height}
                    row.position = FitPosition(map, left, bottom, bounds, rect, ratio)
                    PlaceGroup(row, bounds, group, destination, ratio, obstacles, members)
                end
            end
            if not (row.position or row.anchor or row.reason) then row.reason = "ELLESMERE_HUD_NO_ANCHOR" end
            if map.key == "target" then targetRow = row end
            rows[#rows + 1] = row
        end
    end
    -- A mapped child follows the selected root rather than receiving its own
    -- saved position. Show that movement even when the child is not selectable.
    local roots = {}
    for _, row in ipairs(rows) do
        if row.position then roots[row.map.key] = row end
    end
    local links = EllesmereUIDB and EllesmereUIDB.unlockAnchors
    for _, row in ipairs(rows) do
        if direction ~= "blizzard" and not row.position and row.current and type(links) == "table" then
            local key, seen = row.map.key, {}
            while type(links[key]) == "table" and links[key].target and not seen[key] do
                seen[key], key = true, links[key].target
                local root = roots[key]
                if root then
                    row.followKey = key
                    row.reason, row.reasonArgs = "ELLESMERE_HUD_MOVES_WITH", {ElementName(eui, key) or key}
                    row.proposed = {left = row.current.left + root.proposed.left - root.current.left,
                        bottom = row.current.bottom + root.proposed.bottom - root.current.bottom,
                        width = row.current.width, height = row.current.height}
                    break
                end
            end
        end
    end
    local native = context.generated or context.source
    return rows, native and native.layoutName, context
end

function Transfer:HasPendingReload()
    local eui = _G.EllesmereUI
    return self.reloadProfile ~= nil and eui and eui.GetActiveProfileName
        and eui.GetActiveProfileName() == self.reloadProfile
end

local function ApplyProfileRootPositions(eui, rootRows)
    for _, row in ipairs(rootRows) do
        local map = row.map
        local element = eui._unlockRegisteredElements and eui._unlockRegisteredElements[map.key]
        if element and type(element.savePos) == "function" then
            pcall(element.savePos, map.key, row.position.point, row.position.relPoint, row.position.x, row.position.y)
        elseif eui.GetActiveProfileData then
            local profile = eui.GetActiveProfileData()
            if type(profile) == "table" then
                profile[map.positionKey] = map.centerXY
                    and {centerX = row.position.x, centerY = row.position.y}
                    or Copy(row.position)
            end
        end
        if element and type(element.applyPos) == "function" then
            pcall(element.applyPos)
        end
    end
end

function Transfer:OpenImport(rows, onComplete)
    local eui = _G.EllesmereUI
    local addons, cdmSpells, rootRows = {}, {}, {}
    local snapshot
    for _, row in ipairs(rows) do
        if row.position then
            local map = row.map
            if map.profileRoot then
                rootRows[#rootRows + 1] = row
            else
                if not snapshot then
                    if not (eui.SnapshotAllAddons and eui.EncodePayload and eui.ImportProfileInteractive
                        and eui.GetActiveProfileData) then return false end
                    snapshot = eui.SnapshotAllAddons()
                    if not snapshot or not snapshot.addons then return false end
                    if HasOverrides(snapshot) then
                        return false, "ELLESMERE_HUD_OVERRIDES"
                    end
                end
                local profile = snapshot.addons[map.folder]
                if type(profile) ~= "table" then return false end
                if map.specKey then
                    local ns = eui._ModuleNS and eui._ModuleNS[cooldowns]
                    if not ns or not ns.GetActiveSpecKey or ns.GetActiveSpecKey() ~= map.specKey then return false end
                    local store = EllesmereUIDB and EllesmereUIDB.spellAssignments
                    local bucket = store and store.profiles and store.profiles[eui.GetActiveProfileName()]
                    local spec = bucket and bucket.specProfiles and bucket.specProfiles[map.specKey]
                    if type(spec) ~= "table" then return false end
                    -- Vendor imports replace a spec bucket. Include its full copy,
                    -- preserving spell assignments and every unrelated setting.
                    cdmSpells[map.specKey] = cdmSpells[map.specKey] or Copy(spec)
                    profile = cdmSpells[map.specKey]
                end
                local positions
                if map.positionTable then
                    positions = profile[map.positionTable]
                    if not positions then positions = {}; profile[map.positionTable] = positions end
                    if type(positions) ~= "table" then return false end
                    positions[map.positionKey] = row.position
                else
                    profile[map.positionKey] = row.position
                end
                if map.specKey then
                    local ns = eui._ModuleNS[cooldowns]
                    local bars = profile.trackedBuffBars and profile.trackedBuffBars.bars
                    local cfg = bars and bars[tonumber(map.positionKey)]
                    local gid = cfg and ns.TBBBarGroupID and ns.TBBBarGroupID(cfg)
                    if gid and gid ~= 0 then
                        for index, member in ipairs(bars) do
                            if ns.TBBBarGroupID(member) == gid then positions[tostring(index)] = Copy(row.position) end
                        end
                    end
                end
                addons[map.folder] = snapshot.addons[map.folder]
            end
        end
    end
    if not next(addons) and #rootRows == 0 then return false, "ELLESMERE_HUD_NO_CHANGES" end
    if not next(addons) then
        ApplyProfileRootPositions(eui, rootRows)
        if onComplete then onComplete("applied") end
        return true
    end
    local base = eui.GetActiveProfileData()
    local payload = {version = 3, type = "full", data = {
        addons = addons, partialImport = true, layoutExcluded = true, overridesExcluded = true,
        windowSkinLook = base and base.windowSkinLook,
    }}
    if next(cdmSpells) then payload.data.cdmSpells = cdmSpells end
    if eui.StampPayloadClient then eui.StampPayloadClient(payload) end
    local encoded = eui.EncodePayload(payload)
    if not encoded then return false end

    local activeBefore = eui.GetActiveProfileName and eui.GetActiveProfileName()
    -- A name supplied by a partner addon can authorize replacing that profile
    -- in EllesmereUI. User-entered names go through its duplicate-name check.
    return eui.ImportProfileInteractive({
        importString = encoded, source = "Offhand",
        callback = function(accepted)
            local result
            if accepted then
                -- Spec assignments can leave the new profile inactive.
                local activeAfter = eui.GetActiveProfileName and eui.GetActiveProfileName()
                if activeBefore and activeAfter and activeAfter ~= activeBefore then
                    self.reloadProfile = activeAfter
                    result = "reload"
                    if #rootRows > 0 then
                        ApplyProfileRootPositions(eui, rootRows)
                    end
                else
                    result = "inactive"
                end
                if result == "inactive" then API.Print(API.GetText("ELLESMERE_HUD_SAVED_INACTIVE")) end
            end
            if onComplete then
                onComplete(result)
            elseif result == "reload" then
                if self.PromptImportReload then self:PromptImportReload()
                else API.Print(API.GetText("ELLESMERE_HUD_RELOAD")) end
            end
        end,
    })
end

function Transfer:Run(action)
    if action ~= "" and action ~= "preview" and action ~= "import" and action ~= "fallback" then
        API.Print(API.GetText("ELLESMERE_HUD_HELP"))
        return
    end
    if self.ShowPreview then
        self:ShowPreview(action == "import" and "ellesmere" or action == "fallback" and "blizzard" or "fit")
    else
        API.Print(API.GetText("ELLESMERE_HUD_UNAVAILABLE"))
    end
end

-- What core reads from the HUD transfer provider (docs/BRIDGES.md): the addon
-- whose load and enable state show the transfer controls, the import reload
-- popup, the preview direction that copies Offhand's native layout into the
-- profile, and the locale keys of the provider's texts (Bridge.lua beside this
-- file names them).
local ns = API.GetBridgeNamespace("EllesmereUI")
Transfer.id = "EllesmereUI"
Transfer.addon = "EllesmereUI"
Transfer.reloadPopup = "OFFHAND_ELLESMERE_HUD_RELOAD"
Transfer.copyDirection = "ellesmere"
Transfer.text = ns.transferText

-- The EllesmereUI files share one bridge object (the namespace's bridge).
local bridge = ns.bridge or { contract = API.BRIDGE_CONTRACT }
ns.bridge = bridge

if API.RegisterHUDTransfer(Transfer) then
    ns.Transfer = Transfer
    bridge.slashCommands = {
        ellesmere = function(arg) Transfer:Run(strtrim(arg or "")) end,
    }
    API.RegisterBridge("EllesmereUI", bridge)
end
