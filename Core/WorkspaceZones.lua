local _, Offhand = ...
if not Offhand.isForever then return end
local Zones = {}
Offhand.WorkspaceZones = Zones

local chatName = "PrimaryChatWindow"
local panelNames = {"WorldMapFrame", "ContainerFrameCombinedBags", "CharacterFrame", "PlayerSpellsFrame", chatName}
Zones.panelNames = panelNames
local mapName, bagName = panelNames[1], panelNames[2]
local legacyInset, defaultInset, maxInset = 12, 6, 24
local minMapScale, maxMapScale = .55, 3
local maxZones = 6
local zoneOwner = "Offhand.WorkspaceZones"
local mapLease
local bagLease
Zones.maxZones = maxZones
Zones.maxInset = maxInset

function Zones:Labels()
    local L=Offhand.L
    return {WorldMapFrame=L.WORKSPACE_ROUTE_MAP,ContainerFrameCombinedBags=L.WORKSPACE_ZONES_BAGS,
        CharacterFrame=L.WORKSPACE_ROUTE_CHARACTER,PlayerSpellsFrame=L.WORKSPACE_ROUTE_SPELLS,
        PrimaryChatWindow=L.WORKSPACE_ZONES_CHAT}
end

-- Split paths keep the whole layout shallow enough for Forever's profile snapshot.
local function Percent(value)
    return type(value) == "number" and value >= 20 and value <= 80
end

local function Fraction(value)
    return type(value) == "number" and value >= 0 and value <= 1
end

local function KnownPanel(name)
    for _, known in ipairs(panelNames) do
        if name == known then return true end
    end
    return false
end

function Zones:Copy(layout)
    if not self:Valid(layout) then return end
    if not layout.nodes then
        return {inset = layout.inset, nodes = {
            A = {axis = "y", percent = layout.top},
            AL = panelNames[layout[1]],
            AR = {axis = "x", percent = layout.left},
            ARL = panelNames[layout[2]],
            ARR = panelNames[layout[3]],
        }}
    end
    local copy = {nodes = {}, mapScale = layout.mapScale, inset = layout.inset,
        gridSize = layout.gridSize, showGrid = layout.showGrid, gridMode = layout.gridMode, snapGrid = layout.snapGrid}
    if layout.placements then
        copy.placements = {}
        for name, point in pairs(layout.placements) do
            copy.placements[name] = {x = point.x, y = point.y}
        end
    end
    for path, node in pairs(layout.nodes) do
        copy.nodes[path] = type(node) == "table" and {axis = node.axis, percent = node.percent} or node
    end
    return copy
end

function Zones:Default()
    return self:Copy({top = 50, left = 50, inset = defaultInset, 1, 2, 3})
end

function Zones:GetInset(layout)
    return layout and layout.inset or legacyInset
end

function Zones:Valid(layout)
    if type(layout) ~= "table" then return false end
    local step = layout.gridSize
    if step ~= nil and step ~= 8 and step ~= 16 and step ~= 32 and step ~= 64 then return false end
    if layout.showGrid ~= nil and type(layout.showGrid) ~= "boolean" then return false end
    local mode = layout.gridMode
    if mode ~= nil and mode ~= "selected" and mode ~= "all" and mode ~= "preview" then return false end
    if layout.snapGrid ~= nil and type(layout.snapGrid) ~= "boolean" then return false end
    if layout.placements ~= nil then
        if type(layout.placements) ~= "table" then return false end
        for name, point in pairs(layout.placements) do
            if not KnownPanel(name) or type(point) ~= "table"
                or not Fraction(point.x) or not Fraction(point.y) then return false end
        end
    end
    local scale = layout.mapScale
    if scale ~= nil and scale ~= "AUTO"
        and (type(scale) ~= "number" or not (scale >= minMapScale and scale <= maxMapScale)) then return false end
    local inset = layout.inset
    if inset ~= nil
        and not (type(inset) == "number" and inset >= 0 and inset <= maxInset and inset % 1 == 0) then return false end
    local seen = {}
    local nodes = layout.nodes
    if nodes == nil then
        if not Percent(layout.top) or not Percent(layout.left) then return false end
        for index = 1, 3 do
            local panel = panelNames[layout[index]]
            if not panel or seen[panel] then return false end
            seen[panel] = true
        end
        return true
    end
    if type(nodes) ~= "table" then return false end
    local entries, visited = 0, 0
    for path in pairs(nodes) do
        entries = entries + 1
        if entries > maxZones * 2 - 1 or type(path) ~= "string" or #path > maxZones then return false end
    end
    local function Validate(path)
        visited = visited + 1
        local node = nodes[path]
        if type(node) == "table" then
            return (node.axis == "x" or node.axis == "y") and Percent(node.percent)
                and Validate(path .. "L") and Validate(path .. "R")
        end
        if node == false then return true end
        if type(node) ~= "string" or seen[node] then return false end
        if not KnownPanel(node) then return false end
        seen[node] = true
        return true
    end
    return Validate("A") and visited == entries
end

function Zones:Layout()
    local layout = Offhand.db and Offhand.db.workspaceZones
    return self:Valid(layout) and layout or nil
end

function Zones:Leaves(layout, left, bottom, right, top, fit)
    if not layout then return end
    local nodes = (layout.nodes and layout or self:Copy(layout)).nodes
    local leaves, dividers = {}, {}
    local function Add(path, x1, y1, x2, y2)
        local node = nodes[path]
        if type(node) ~= "table" then
            leaves[#leaves + 1] = {x1, y1, x2, y2, path = path, panel = node}
        elseif node.axis == "x" then
            local split = x1 + (x2 - x1) * node.percent / 100
            if fit and path == fit.path and x2 - x1 >= fit.width + fit.minimum then
                if fit.left then split = math.max(split, x1 + fit.width)
                else split = math.min(split, x2 - fit.width) end
            end
            dividers[#dividers + 1] = {path=path,axis="x",at=split,first=x1,last=x2,bottom=y1,top=y2}
            Add(path .. "L", x1, y1, split, y2)
            Add(path .. "R", split, y1, x2, y2)
        else
            local split = y2 - (y2 - y1) * node.percent / 100
            dividers[#dividers + 1] = {path=path,axis="y",at=split,first=y2,last=y1,left=x1,right=x2}
            Add(path .. "L", x1, split, x2, y2)
            Add(path .. "R", x1, y1, x2, split)
        end
    end
    Add("A", left or 0, bottom or 0, right or 1, top or 1)
    return leaves, dividers
end

function Zones:ResizeDivider(layout, divider, position)
    local node = layout.nodes[divider.path]
    if type(node) ~= "table" or node.axis ~= divider.axis or divider.first == divider.last then return false end
    -- Preserve sub-percent cursor and grid positions, including on nested splits.
    local percent = math.floor(1e6 * (position - divider.first) / (divider.last - divider.first) + .5) / 1e4
    percent = math.max(20, math.min(80, percent))
    if node.percent == percent then return false end
    node.percent = percent
    return true
end

function Zones:Split(layout, path, axis)
    local node = layout.nodes[path]
    if node == nil or type(node) == "table" or #self:Leaves(layout) >= maxZones then return false end
    if axis ~= "x" and axis ~= "y" then return false end
    layout.nodes[path] = {axis = axis, percent = 50}
    layout.nodes[path .. "L"], layout.nodes[path .. "R"] = node, false
    return true
end

function Zones:Remove(layout, path)
    local nodes = layout.nodes
    if path == "A" or nodes[path] ~= false then return false end
    local parent = path:sub(1, -2)
    local sibling = parent .. (path:sub(-1) == "L" and "R" or "L")
    local replacement = {}
    for source, node in pairs(nodes) do
        if source:sub(1, #sibling) == sibling then
            replacement[parent .. source:sub(#sibling + 1)] = node
        elseif source ~= parent and source ~= path then
            replacement[source] = node
        end
    end
    layout.nodes = replacement
    return true
end

local legacyPaths = {"AL", "ARL", "ARR"}
function Zones:Assigned(layout, name)
    if not layout then return end
    if layout.nodes then
        for path, node in pairs(layout.nodes) do
            if node == name then return path end
        end
    else
        for index, path in ipairs(legacyPaths) do
            if panelNames[layout[index]] == name then return path end
        end
    end
end

function Zones:HasPanel(name, metrics)
    if not self:Assigned(self:Layout(), name) then return false end
    metrics = metrics or Offhand.Viewport:GetMetrics()
    return metrics and metrics.isSpanned or false
end

function Zones:Bounds(layout, metrics, fit)
    if not layout or not metrics or not metrics.isSpanned then return end
    if Offhand.WorkspaceRegions then metrics = Offhand.WorkspaceRegions:ForRegion(metrics) end
    local left, bottom, right, top = metrics.workspaceLeft, metrics.workspaceBottom,
        metrics.workspaceRight, metrics.workspaceTop
    if not left or not bottom or not right or not top then return end
    local themes = Offhand.Themes
    if themes and themes.GetCanvasContentInsets then
        local inset = themes:GetCanvasContentInsets(metrics.workspaceRegionID or metrics.primaryWorkspaceRegion)
        left, bottom, right, top = left + inset.left, bottom + inset.bottom, right - inset.right, top - inset.top
    end
    if right <= left or top <= bottom then return end
    return self:Leaves(layout, left, bottom, right, top, fit)
end

local function Readable(value)
    return not (issecretvalue and issecretvalue(value)) and type(value) == "number"
        and value > 0 and value < math.huge
end

local function MapDock(frame)
    local compatibility = Offhand.CanvasCompatibility
    local bridges = Offhand.Bridges
    local owner = compatibility.GetWorldMapExternalOwner and compatibility.GetWorldMapExternalOwner()
    if not owner or not bridges then return end
    local held = mapLease and mapLease.owner == owner and mapLease.frame == frame and mapLease.api or nil
    return bridges:CallMap(owner, "GetWorkspaceDock", frame, held), owner
end

local function ExternalBackpack()
    local compatibility = Offhand.CanvasCompatibility
    local bridges = Offhand.Bridges
    local owners = compatibility and compatibility.GetActiveBagOwners and compatibility.GetActiveBagOwners()
    if not bridges or not owners or #owners ~= 1 then return end
    for _, entry in ipairs(bridges:GetBagProviders()) do
        if entry.id == owners[1] then
            local ok, frame = bridges:CallBagProvider(entry, "GetWorkspaceZoneBackpack")
            if ok and frame then return frame, entry end
            return
        end
    end
end

local function ChatZoneProvider()
    local bridges = Offhand.Bridges
    local owner = bridges and bridges.FirstRoleOwner and bridges:FirstRoleOwner("chat.workspaceZone")
    local namespace = owner and Offhand.API.GetBridgeNamespace(owner)
    return namespace and namespace.WorkspaceZone
end

local function PanelFrame(name)
    if name == bagName then
        local external = ExternalBackpack()
        if external then return external end
        if Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon() then return end
    elseif name == chatName then
        local provider = ChatZoneProvider()
        return provider and provider:GetWindow()
    end
    return _G[name]
end

function Zones:CanOffer(name)
    return PanelFrame(name) ~= nil
end

function Zones:IsExternalBackpackZoned(frame)
    return self:HasPanel(bagName) and ExternalBackpack() == frame
end

function Zones:CanPlace(frame, name)
    local canvas = Offhand.Canvas
    local state = Offhand.CanvasFrameState
    if not canvas or not frame or frame ~= PanelFrame(name) or not Offhand.db or not Offhand.db.enabled
        or InCombatLockdown() or not canvas.CanManagePanelsFromAddon()
        or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved())
        or (Offhand.Bridges and Offhand.Bridges.IsExternallyMoving(frame))
        or (frame.IsForbidden and frame:IsForbidden()) or state.IsDragging(frame) or state.IsRestoring(frame) then
        return false
    end
    local compatibility = Offhand.CanvasCompatibility
    if name == bagName then
        if frame ~= _G[name] then
            local helpers = Offhand.API and Offhand.API.GetOptionsWindowHelpers()
            return helpers and helpers.CanLayoutAddonOptions(frame)
                and not (IsMouseButtonDown and IsMouseButtonDown("LeftButton"))
        end
        return not (GetCVarBool and not GetCVarBool("combinedBags"))
            and not (Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon())
            and not compatibility.ShouldYieldNativeContainer(frame, name)
            and not compatibility.ShouldYieldFrameToExternalOwner(frame, name)
    end
    if name == chatName then return true end
    if name == mapName then
        if MapDock(frame) then return true end
        if compatibility.HasWorldMapConfigurationOwner()
            or (Offhand.Bridges and Offhand.Bridges:HasRole("map.scaleOwner")) then return false end
    end
    if name == "CharacterFrame" and Offhand.Bridges and Offhand.Bridges:HasRole("character.blocksZones") then return false end
    return canvas:CanPreviewPanel(frame, name)
end

function Zones:MeasurePanel(name, frame)
    frame = frame or PanelFrame(name)
    if not self:CanPlace(frame, name) then return nil, "WORKSPACE_ZONES_UNAVAILABLE" end
    local width, height = frame:GetWidth(), frame:GetHeight()
    local scale, parentScale = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if not Readable(width) or not Readable(height) or not Readable(scale) or not Readable(parentScale) then
        return nil, "WORKSPACE_ZONES_UNAVAILABLE"
    end
    local persistence = Offhand.CanvasPersistence
    width, height = persistence.CharacterOpenSize(frame, width, height)
    local api, owner
    if name == mapName then api, owner = MapDock(frame) end
    if name == mapName and not api and frame.ShouldBeMinimized and frame:ShouldBeMinimized()
        and frame.ShouldShowQuestLogPanel and Readable(frame.minimizedWidth) and Readable(frame.minimizedHeight)
        and Readable(frame.questLogWidth) then
        width = frame.minimizedWidth + (frame:ShouldShowQuestLogPanel() and frame.questLogWidth or 0)
        height = frame.minimizedHeight
    end
    local sideTabWidth = persistence.SideTabWidth(frame)
    if not Readable(width) or not Readable(height) or (issecretvalue and issecretvalue(sideTabWidth)) then
        return nil, "WORKSPACE_ZONES_UNAVAILABLE"
    end
    width = width + sideTabWidth
    local chat = name == chatName and ChatZoneProvider()
    local current = (chat or name == mapName) and frame:GetScale() or 1
    if not Readable(current) then return nil, "WORKSPACE_ZONES_UNAVAILABLE" end
    return {frame=frame, name=name, width=width, height=height, current=current, ratio=scale/parentScale,
        mapAPI=api, mapOwner=owner, chat=chat}
end

-- Preview and placement use the same dimensions in UIParent coordinates.
-- A drag uses the measurement made before mouse-down, without acquiring a window.
function Zones:Geometry(measure, bounds, layout)
    local width, height, ratio = measure.width, measure.height, measure.ratio
    local name, frame, chat = measure.name, measure.frame, measure.chat
    local inset = self:GetInset(layout)
    local availableWidth, availableHeight = bounds[3] - bounds[1] - inset * 2, bounds[4] - bounds[2] - inset * 2
    local targetScale, scaleLimit
    if chat then
        targetScale = chat:FitScale(frame, availableWidth / width, availableHeight / height, ratio)
        if not targetScale then return nil, "WORKSPACE_ZONES_TOO_SMALL" end
        ratio = ratio * targetScale / measure.current
    end
    if name == mapName then
        local inherited = ratio / measure.current
        scaleLimit = math.min(availableWidth / width / inherited, availableHeight / height / inherited, maxMapScale)
        local preferred = layout and layout.mapScale
        if preferred == nil then
            local legacy = tonumber(Offhand.db.workspaceMapScale)
            if legacy and legacy > 0 then preferred = legacy / inherited end
        end
        targetScale = math.min(scaleLimit, tonumber(preferred) or scaleLimit)
        targetScale = math.max(targetScale, minMapScale)
        ratio = targetScale * inherited
    end
    local freeX, freeY = availableWidth - width * ratio, availableHeight - height * ratio
    if freeX < -.01 or freeY < -.01 or (scaleLimit and scaleLimit < minMapScale) then
        return nil, "WORKSPACE_ZONES_TOO_SMALL", math.max(0,-freeX), math.max(0,-freeY)
    end
    freeX, freeY = math.max(0,freeX), math.max(0,freeY)
    local point = layout and layout.placements and layout.placements[name]
    local dx, dy = freeX * (point and point.x or 0), freeY * (point and point.y or 0)
    return {name=name, left=bounds[1]+inset+dx, top=bounds[4]-inset-dy, width=width*ratio, height=height*ratio,
        freeX=freeX, freeY=freeY, dx=dx, dy=dy, ratio=ratio, scale=targetScale, scaleLimit=scaleLimit}
end

function Zones:Align(layout, name, x, y)
    if not self:Assigned(layout,name) or not Fraction(x) or not Fraction(y) then return false end
    layout.placements = layout.placements or {}
    layout.placements[name] = {x=x, y=y}
    return true
end

function Zones:Offset(layout, rect, dx, dy)
    local old = layout.placements and layout.placements[rect.name]
    -- Keep alignment on a filled axis and on an axis the user didn't touch.
    local function Position(distance, travel, previous)
        if not distance or travel < .001 then return previous or 0 end
        return math.max(0,math.min(1,distance/travel))
    end
    return self:Align(layout, rect.name, Position(dx,rect.freeX,old and old.x),
        Position(dy,rect.freeY,old and old.y))
end

-- One manual edit to the backpack's immediate parent. Round towards the bag
-- and validate the affected sibling subtree before changing the draft.
function Zones:FitBackpack(layout, metrics)
    local path = self:Assigned(layout,bagName)
    local leaves, splits = self:Bounds(layout,metrics)
    local bag = path and self:MeasurePanel(bagName)
    if not bag or not bag.frame:IsShown() or not leaves or #path < 2 then
        return false,"WORKSPACE_ZONES_UNAVAILABLE",bagName
    end
    local parent = path:sub(1,-2)
    local trial = self:Copy(layout)
    for _, split in ipairs(splits) do
        if split.path == parent then
            local extent = split.axis == "x" and bag.width or bag.height
            local total = extent * bag.ratio + self:GetInset(layout) * 2
            local part = math.ceil(1e6 * total / math.abs(split.last - split.first)) / 1e4
            if part > 80 then return false,"WORKSPACE_ZONES_TOO_SMALL",bagName end
            part = math.max(20,part)
            trial.nodes[parent].percent = path:sub(-1) == "L" and part or 100-part
            break
        end
    end
    for _, leaf in ipairs(self:Bounds(trial,metrics)) do
        if leaf.panel and leaf.path:sub(1,#parent) == parent then
            local measure = leaf.panel == bagName and bag or self:MeasurePanel(leaf.panel)
            if not measure then return false,"WORKSPACE_ZONES_UNAVAILABLE",leaf.panel end
            local rect, reason = self:Geometry(measure,leaf,trial)
            if not rect then return false,reason,leaf.panel end
        end
    end
    layout.nodes[parent].percent = trial.nodes[parent].percent
    return true
end

function Zones:Target(frame, name, bounds, layout)
    if not frame then return nil, "WORKSPACE_ZONES_UNAVAILABLE" end
    local measure, err = self:MeasurePanel(name,frame)
    if not measure then return nil, err end
    local target, reason = self:Geometry(measure,bounds,layout)
    if not target then return nil, reason end
    local ratio = target.ratio
    local origin = name == bagName and Offhand.Canvas.GetWorkspaceZoneBagOrigin
        and Offhand.Canvas.GetWorkspaceZoneBagOrigin(frame) or UIParent
    target.x, target.y = target.left/ratio, target.top/ratio
    target.origin, target.mapAPI, target.mapOwner, target.chat = origin, measure.mapAPI, measure.mapOwner, measure.chat
    if name == bagName and frame ~= _G[name] and frame:IsShown() then
        local helpers = Offhand.API.GetOptionsWindowHelpers()
        local point = helpers.ReadWindowPoint(frame)
        local left, _, actualTop = helpers.FrameBounds(frame)
        -- The ordinary workspace restore can use a different relative corner.
        -- Translate the current anchor without changing either of its points.
        if not point or point[2] ~= UIParent or not left or not actualTop then
            return nil, "WORKSPACE_ZONES_UNAVAILABLE"
        end
        target.point, target.relativePoint = point[1], point[3]
        target.x, target.y = point[4] + target.x - left / ratio, point[5] + target.y - actualTop / ratio
        local root, provider = ExternalBackpack()
        if root ~= frame then return nil, "WORKSPACE_ZONES_UNAVAILABLE" end
        target.bagProvider = provider
    end
    return target
end

-- A fixed-width backpack can outgrow its column when switching displays.
-- Share one runtime divider with the scalable map. Keep the saved percentage
-- and draft validation unchanged, and never borrow from unrelated columns.
local function FitBagColumn(layout)
    if not layout.nodes then return end -- legacy map and bags occupy separate rows
    local bag, map = Zones:Assigned(layout, bagName), Zones:Assigned(layout, mapName)
    if not bag or not map then return end
    local nodes = layout.nodes
    local i = 1
    while i <= #bag and bag:sub(i,i) == map:sub(i,i) do i = i + 1 end
    local path = bag:sub(1,i-1)
    if type(nodes[path]) ~= "table" or nodes[path].axis ~= "x" then return end
    for _, leaf in ipairs({bag,map}) do
        for j = i,#leaf-1 do
            if nodes[leaf:sub(1,j)].axis == "x" then return end
        end
    end
    local frame, world = PanelFrame(bagName), _G[mapName]
    if not frame or not world or (frame.IsForbidden and frame:IsForbidden())
        or (world.IsForbidden and world:IsForbidden()) then return end
    local width, scale, parent = frame:GetWidth(), frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local mapWidth, mapScale, effective = world:GetWidth(), world:GetScale(), world:GetEffectiveScale()
    if not Readable(width) or not Readable(scale) or not Readable(parent)
        or not Readable(mapWidth) or not Readable(mapScale) or not Readable(effective) then return end
    local padding = 2 * Zones:GetInset(layout)
    return {path=path, left=bag:sub(i,i)=="L", width=math.ceil(width*scale/parent)+padding,
        minimum=mapWidth*minMapScale*effective/mapScale/parent+padding}
end

-- Runtime placement and readback must use the same effective divider.
-- The settings draft retains the user's requested split on every display.
function Zones:RuntimeBounds(layout, metrics)
    return self:Bounds(layout,metrics or Offhand.Viewport:GetMetrics(),FitBagColumn(layout))
end

function Zones:GetTarget(frame, name, metrics, layout)
    layout = layout or self:Layout()
    if not layout then return end
    local bounds = self:RuntimeBounds(layout,metrics)
    for _, zone in ipairs(bounds or {}) do
        if zone.panel == name then return self:Target(frame, name, zone, layout) end
    end
end

local function Matches(frame, target)
    if target.chat then return target.chat:Matches(frame, target.left, target.top, target.scale) end
    local point, relative, relativePoint, x, y = frame:GetPoint(1)
    if issecretvalue and (issecretvalue(x) or issecretvalue(y)) then return false end
    return point == (target.point or "TOPLEFT") and relative == target.origin
        and relativePoint == (target.relativePoint or "BOTTOMLEFT")
        and type(x) == "number" and type(y) == "number" and math.abs(x - target.x) < .1
        and math.abs(y - target.y) < .1 and (not target.scale or math.abs(frame:GetScale() - target.scale) < .001)
end

local function Write(frame, action)
    local state = Offhand.CanvasFrameState
    local restoring = state.IsRestoring(frame)
    state.SetRestoring(frame, true)
    local ok, result = pcall(action)
    state.SetRestoring(frame, restoring)
    return ok and result
end

local function Snapshot(frame, target)
    local points = {}
    for index = 1, frame:GetNumPoints() do points[index] = {frame:GetPoint(index)} end
    return {frame = frame, target = target, points = points, scale = target.scale and frame:GetScale()}
end

local function RestoreSnapshot(snapshot)
    local frame = snapshot.frame
    Write(frame, function()
        if snapshot.scale and math.abs(frame:GetScale() - snapshot.scale) >= .001 then frame:SetScale(snapshot.scale) end
        frame:ClearAllPoints()
        for _, point in ipairs(snapshot.points) do frame:SetPoint(unpack(point, 1, 5)) end
    end)
end

local function PlaceExternalBackpack(provider, frame, point)
    local ok, placed = Offhand.Bridges:CallBagProvider(provider, "PlaceWorkspaceZoneBackpack", frame, point)
    return ok and placed
end

function Zones:ReleaseMap()
    if not mapLease or InCombatLockdown() then return end
    local lease = mapLease
    local stillPlaced = lease.target and Matches(lease.frame, lease.target)
    local ok = pcall(lease.api.HoldWindow, zoneOwner, false)
    if not ok then return end
    mapLease = nil
    -- A second docking owner may have acquired a hold after us. The vendor
    -- restores its own saved geometry when the last holder lets go.
    local read, held = pcall(lease.api.IsWindowHeld)
    if read and held == false and stillPlaced and Matches(lease.frame, lease.target)
        and not (lease.frame.IsMaximized and lease.frame:IsMaximized())
        and Offhand.CanvasCompatibility.GetWorldMapExternalOwner() == lease.owner then
        RestoreSnapshot(lease.original)
    end
end

function Zones:ObserveExternalMap(frame, shown, maximized)
    -- Control loss (including taxi travel) pauses placement. Releasing during
    -- that pause lets the map provider restore its free-window position and scale.
    if InCombatLockdown() or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved()) then return end
    if not shown or maximized or not self:HasPanel(mapName) or not MapDock(frame) then
        self:ReleaseMap()
        return
    end
    local target, reason = self:GetTarget(frame, mapName)
    if not target then
        if reason then self:ReleaseMap() end
        return
    end
    -- On Forever the external map can still occupy Blizzard's left slot
    -- when login finishes. Once held, slot maintenance must defer and the
    -- first Character open can displace the map. Only preflight a committed
    -- zone, never a draft, another holder or an existing lease.
    local canvas, db = Offhand.Canvas, Offhand.db
    if Offhand.isForever and target.mapAPI and not mapLease and db.independentWorkspacePanels
        and db.persistentWorkspacePanels ~= false and canvas.PrepareExternalMapDock then
        local layout = self:Layout()
        if not canvas:PrepareExternalMapDock(frame) then return end
        -- Eviction runs the provider's hide/show handlers synchronously.
        if mapLease or self:Layout() ~= layout or not frame:IsShown() then return end
        local fresh = self:GetTarget(frame, mapName)
        if not fresh or fresh.mapAPI ~= target.mapAPI or fresh.mapOwner ~= target.mapOwner then return end
        if self:Place(frame, fresh) then canvas:ConfirmExternalMapDock(frame) end
        return
    end
    self:Place(frame, target)
end

function Zones:ReleaseExternalBackpack()
    if not bagLease or InCombatLockdown() then return end
    local lease = bagLease
    bagLease = nil
    if Matches(lease.frame, lease.target) then
        local helpers = Offhand.API.GetOptionsWindowHelpers()
        if helpers and helpers.CanLayoutAddonOptions(lease.frame) then
            local point = lease.original.points[1]
            if point then PlaceExternalBackpack(lease.target.bagProvider, lease.frame, point) end
        end
    end
end

function Zones:RestoreExternalBackpack(frame)
    if not self:IsExternalBackpackZoned(frame) then return end
    local target = self:GetTarget(frame,bagName)
    if target then return self:Place(frame,target) end
    if bagLease and bagLease.frame == frame then self:ReleaseExternalBackpack() end
end

function Zones:Place(frame, target, previous)
    if InCombatLockdown() then return false end
    if target.chat then return target.chat:Place(frame, target.left, target.top, target.scale) end
    if target.bagProvider then
        if bagLease and bagLease.frame ~= frame then self:ReleaseExternalBackpack() end
        if Matches(frame,target) then return true end
        if not bagLease or not Matches(frame,bagLease.target) then
            bagLease = nil
            previous = previous or Snapshot(frame,target)
        end
        local point={target.point,target.origin,target.relativePoint,target.x,target.y}
        if not PlaceExternalBackpack(target.bagProvider, frame, point) or not Matches(frame,target) then
            return false
        end
        if not bagLease then bagLease={frame=frame,original=previous} end
        bagLease.target=target
        return true
    end
    local acquired
    if target.mapAPI and mapLease and (mapLease.frame ~= frame or mapLease.api ~= target.mapAPI) then
        self:ReleaseMap()
        if mapLease then return false end
    end
    if target.mapAPI and not mapLease then
        previous = previous or Snapshot(frame,target)
        local ok = pcall(target.mapAPI.HoldWindow, zoneOwner, true)
        local read, held = pcall(target.mapAPI.IsWindowHeld)
        if not ok or not read or held ~= true then
            pcall(target.mapAPI.HoldWindow, zoneOwner, false)
            return false
        end
        mapLease = {frame=frame,api=target.mapAPI,owner=target.mapOwner,original=previous}
        acquired = true
    end
    if Matches(frame, target) then
        if target.mapAPI then mapLease.target=target end
        return true
    end
    previous = previous or Snapshot(frame, target)
    local placed = Write(frame, function()
        if target.scale and math.abs(frame:GetScale() - target.scale) >= .001 then frame:SetScale(target.scale) end
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", target.origin, "BOTTOMLEFT", target.x, target.y)
        return Matches(frame, target)
    end)
    if not placed then
        RestoreSnapshot(previous)
        if acquired then self:ReleaseMap() end
    elseif target.mapAPI then
        mapLease.target=target
    end
    return placed
end

function Zones:Restore(frame, name, metrics)
    local target, err = self:GetTarget(frame, name, metrics)
    if target then return self:Place(frame, target) end
    return nil, err
end

-- A provider can clamp a scaled frame even when its anchor readback matches.
-- Observe the actual edges once. Never fight the provider with a retry loop.
function Zones:CheckPlacement(layout, report)
    if not Offhand.db or not Offhand.db.enabled or self:Layout() ~= layout or InCombatLockdown() then return end
    local helpers = Offhand.API and Offhand.API.GetOptionsWindowHelpers and Offhand.API.GetOptionsWindowHelpers()
    if not helpers or not helpers.FrameBounds then return end
    local metrics = Offhand.Viewport:GetMetrics()
    local leaves = self:RuntimeBounds(layout,metrics)
    if not leaves then return end
    local toleranceX = metrics.physicalWidth and metrics.screenWidth and metrics.screenWidth/metrics.physicalWidth or 1
    local toleranceY = metrics.physicalHeight and metrics.screenHeight and metrics.screenHeight/metrics.physicalHeight or 1
    for _, leaf in ipairs(leaves) do
        local name = leaf.panel
        local frame = name and PanelFrame(name)
        if frame and self:CanPlace(frame,name) and frame:IsShown() then
            local left,right,top,bottom = helpers.FrameBounds(frame)
            if left and right and top and bottom and (left < leaf[1]-toleranceX or right > leaf[3]+toleranceX
                or top > leaf[4]+toleranceY or bottom < leaf[2]-toleranceY) then report(name) end
        end
    end
end

function Zones:Apply(layout)
    if InCombatLockdown() then return false, "WORKSPACE_COMBAT" end
    if not Offhand.db or not self:Valid(layout) then return false, "WORKSPACE_ZONES_UNAVAILABLE" end
    local bounds = self:Bounds(layout, Offhand.Viewport:GetMetrics())
    if not bounds then return false, "WORKSPACE_ZONES_UNAVAILABLE" end

    local pending, pendingChat = {}
    local previous = self:Layout()
    local appliedZones = {}
    for _, zone in ipairs(self:Bounds(previous, Offhand.Viewport:GetMetrics()) or {}) do
        if zone.panel then appliedZones[zone.panel] = zone end
    end
    local previousLease, previousBagLease = mapLease, bagLease
    local previousMapTarget = previousLease and previousLease.target
    local previousBagTarget = previousBagLease and previousBagLease.target
    for _, zone in ipairs(bounds) do
        local name = zone.panel
        if name then
            local frame = PanelFrame(name)
            local target, err = self:Target(frame, name, zone, layout)
            if not target then
                -- An unrelated edit can leave a closed or unavailable provider in its existing slot.
                local old, currentFrame = appliedZones[name], frame or _G[name]
                if (currentFrame and currentFrame:IsShown()) or not old or old[1] ~= zone[1] or old[2] ~= zone[2]
                    or old[3] ~= zone[3] or old[4] ~= zone[4] then return false, err, name end
            elseif frame:IsShown() and (not Matches(frame, target) or (target.mapAPI and not mapLease)) then
                local entry = Snapshot(frame, target)
                entry.name = name
                -- The chat bridge rolls its own anchor back. Place it after the other windows.
                if target.chat then pendingChat = entry else pending[#pending + 1] = entry end
            end
        end
    end
    if pendingChat then pending[#pending + 1] = pendingChat end
    for index, entry in ipairs(pending) do
        if not self:Place(entry.frame, entry.target, entry) then
            for previous = index - 1, 1, -1 do
                local entry = pending[previous]
                if entry.target.bagProvider then
                    if entry.points[1] then PlaceExternalBackpack(entry.target.bagProvider, entry.frame, entry.points[1]) end
                else RestoreSnapshot(entry) end
            end
            if bagLease ~= previousBagLease then self:ReleaseExternalBackpack() end
            bagLease = previousBagLease
            if bagLease then bagLease.target = previousBagTarget end
            if mapLease ~= previousLease then self:ReleaseMap() end
            if mapLease and mapLease == previousLease then mapLease.target = previousMapTarget end
            return false, "WORKSPACE_ZONES_UNAVAILABLE", entry.name
        end
    end
    Offhand.db.workspaceZones = self:Copy(layout)
    if previous then self:ReturnUnassigned(previous) end
    if Offhand.ForeverPersistence then Offhand.ForeverPersistence:SaveProfileSnapshot(true) end
    if C_Timer and C_Timer.After and Offhand.Print and Offhand.L then
        local saved = Offhand.db.workspaceZones
        C_Timer.After(.4,function()
            self:CheckPlacement(saved,function(name)
                Offhand:Print(string.format(Offhand.L.WORKSPACE_ZONES_CROSSED,self:Labels()[name]))
            end)
        end)
    end
    return true
end

function Zones:GetMapScale(frame, metrics)
    if not frame or not frame:IsShown() then return end
    local layout = self:Layout()
    local target = self:GetTarget(frame, mapName, metrics, layout)
    if target then
        return target.scale, target.scaleLimit, layout.mapScale == "AUTO"
            or (layout.mapScale == nil and not tonumber(Offhand.db.workspaceMapScale)), minMapScale
    end
end

function Zones:SetMapScale(value)
    if InCombatLockdown() then return false end
    local frame, layout = _G[mapName], self:Copy(self:Layout())
    if not layout or not frame or not frame:IsShown() then return false end
    if value ~= "AUTO" then
        if not Readable(value) then return false end
        value = math.max(minMapScale, math.min(maxMapScale, value))
    end
    layout.mapScale = value
    local target = self:GetTarget(frame, mapName, nil, layout)
    if not target or not self:Place(frame, target) then return false end
    Offhand.db.workspaceZones = layout
    if Offhand.ForeverPersistence then Offhand.ForeverPersistence:SaveProfileSnapshot(true) end
    return true
end

function Zones:SwapDraft(layout, first, second)
    if not layout or not layout.nodes or first == second then return false end
    local slots = self:Leaves(layout)
    first = type(first) == "number" and slots[first] and slots[first].path or first
    second = type(second) == "number" and slots[second] and slots[second].path or second
    local a, b = layout.nodes[first], layout.nodes[second]
    if a == nil or b == nil or type(a) == "table" or type(b) == "table" then
        return false, "WORKSPACE_ZONES_UNAVAILABLE"
    end
    layout.nodes[first], layout.nodes[second] = b, a
    return true
end

function Zones:Swap(first, second)
    if InCombatLockdown() then return false, "WORKSPACE_COMBAT" end
    local layout = self:Copy(self:Layout())
    if not self:SwapDraft(layout, first, second) then return false, "WORKSPACE_ZONES_UNAVAILABLE" end
    return self:Apply(layout)
end

function Zones:ReturnUnassigned(previous)
    local current = self:Layout()
    for _, leaf in ipairs(self:Leaves(previous) or {}) do
        if leaf.panel and not self:Assigned(current, leaf.panel) then
            if leaf.panel == mapName then self:ReleaseMap() end
            if leaf.panel == bagName then self:ReleaseExternalBackpack() end
            if leaf.panel == chatName then
                local provider = ChatZoneProvider()
                if provider then provider:Release() end
            end
            self:RefreshPanel(leaf.panel, false)
        end
    end
end

function Zones:Disable()
    if InCombatLockdown() then return false, "WORKSPACE_COMBAT" end
    local previous = self:Layout()
    Offhand.db.workspaceZones = nil
    self:ReturnUnassigned(previous)
    if Offhand.ForeverPersistence then Offhand.ForeverPersistence:SaveProfileSnapshot(true) end
    return true
end

function Zones:RefreshPanel(name, zoned)
    local canvas, db = Offhand.Canvas, Offhand.db
    local frame = PanelFrame(name)
    if not frame or not frame:IsShown() or not self:CanPlace(frame, name) then return end
    if name == chatName then
        if zoned then self:Restore(frame, name) end
    elseif name == mapName and MapDock(frame) then
        if zoned then self:ObserveExternalMap(frame,true,false) end
    elseif name == bagName then
        if frame == _G[name] then canvas:RefreshForeverNativeBagPlacement(frame)
        elseif zoned then self:RestoreExternalBackpack(frame) end
    elseif zoned or name == mapName or (db.savedWorkspacePositions or {})[name]
        or (db.savedMainPositions or {})[name] then
        canvas:RestoreWorkspacePosition(frame)
    else
        canvas:PlacePanelOnMainhand(frame)
    end
end

function Zones:Refresh(previous)
    if InCombatLockdown() then return end
    if not Offhand.db or not Offhand.db.enabled or not self:HasPanel(mapName) then self:ReleaseMap() end
    if bagLease and (not Offhand.db or not Offhand.db.enabled or not self:HasPanel(bagName)
        or ExternalBackpack() ~= bagLease.frame) then self:ReleaseExternalBackpack() end
    if not Offhand.db or not Offhand.db.enabled then return end
    if previous then self:ReturnUnassigned(previous) end
    for _, leaf in ipairs(self:Leaves(self:Layout()) or {}) do
        if leaf.panel then self:RefreshPanel(leaf.panel, true) end
    end
end
