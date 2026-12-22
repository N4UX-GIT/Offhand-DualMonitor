--[[
    Offhand: Multi-Monitor Setup Addon
    Bridges/OpenMap/Recovery.lua: version-scoped compatibility for OpenMap's
    saved window placement

    Save native and third-party drops in OpenMap's own window settings. Keep a
    transferred window inside the chosen monitor. Creates no frame or timer.

    Registered on every client, like the core module it replaces; OpenMap is
    read when asked.
--]]

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.GetBridgeNamespace) ~= "function" then return end

local namespace = API.GetBridgeNamespace("OpenMap")
local Contract = namespace.Contract
if type(Contract) ~= "table" then return end
local Recovery = {}
namespace.Recovery = Recovery

local function Number(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then return nil end
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return nil end
    return value
end

local dragObservers = setmetatable({}, { __mode = "k" })
local Place
local mainhandSize
local lastDrop
local panelShowHooked
local restoreAttempts = 3

local function IsValidSize(size)
    return type(size) == "table" and Number(size[1]) ~= nil and Number(size[2]) ~= nil
        and size[1] >= 1 and size[2] >= 1
end

function namespace.GetWorkspaceSnapshot()
    if type(API.GetBridgeStorage) ~= "function" then return nil end
    local storage = API.GetBridgeStorage("OpenMap")
    local snap = type(storage) == "table" and storage.workspaceSnapshot
    if type(snap) ~= "table" or not Number(snap.x) or not Number(snap.y) then return nil end
    return snap
end

function namespace.ClearWorkspaceSnapshot()
    if type(API.GetBridgeStorage) ~= "function" then return end
    local storage = API.GetBridgeStorage("OpenMap")
    if type(storage) == "table" then storage.workspaceSnapshot = nil end
end

function namespace.SaveWorkspaceSnapshot(map, db, region)
    if not map or type(db) ~= "table" or type(region) ~= "table"
        or region.id == "MAINHAND" or type(API.GetBridgeStorage) ~= "function" then return end
    local storage = API.GetBridgeStorage("OpenMap")
    if type(storage) ~= "table" then return end
    local scale = map.GetEffectiveScale and Number(map:GetEffectiveScale())
    local parentScale = UIParent and UIParent.GetEffectiveScale and Number(UIParent:GetEffectiveScale())
    local left, top = map.GetLeft and Number(map:GetLeft()), map.GetTop and Number(map:GetTop())
    local w, h = map.GetWidth and Number(map:GetWidth()), map.GetHeight and Number(map:GetHeight())
    local savedScale = Number(db.windowScale)
    local rLeft, rRight = Number(region.left), Number(region.right)
    local rBottom, rTop = Number(region.bottom), Number(region.top)
    if not scale or not parentScale or scale <= 0 or parentScale <= 0
        or not left or not top or not w or not h or w <= 0 or h <= 0
        or not savedScale or savedScale < .5 or savedScale > 1.6
        or not rLeft or not rRight or not rBottom or not rTop then return end
    local rw, rh = rRight - rLeft, rTop - rBottom
    if rw <= 0 or rh <= 0 then return end
    local factor = scale / parentScale
    local widthRule = Contract.GetConfirmedWidthRule and Contract.GetConfirmedWidthRule(map, db) or nil
    storage.workspaceSnapshot = {
        x = left * factor,
        y = top * factor,
        width = w * factor,
        height = h * factor,
        canvasLeft = rLeft,
        canvasBottom = rBottom,
        canvasWidth = rw,
        canvasHeight = rh,
        regionId = region.id ~= "WORKSPACE" and region.id or nil,
        windowScale = savedScale,
        windowSize = IsValidSize(db.windowSize) and { db.windowSize[1], db.windowSize[2] } or false,
        version = _G.OpenMap and _G.OpenMap.version or nil,
        widthRule = widthRule,
    }
end

local function ScreenRegions(metrics)
    local regions = API.GetWorkspaceRects()
    table.insert(regions, 1, {id="MAINHAND", left=metrics.gameLeft, right=metrics.gameRight,
        top=metrics.gameTop, bottom=metrics.gameBottom})
    return regions
end

-- Use the dragged title under the cursor to choose the monitor, even for a
-- window larger than its destination. Fall back to the frame centre when
-- cursor input is unavailable in the native move callback.
local function DragDestination(map, left, top, preferred, explicit)
    local metrics = API.GetViewportMetrics()
    if not metrics or (not explicit and not metrics.isSpanned) then return end
    local parentScale = UIParent:GetEffectiveScale()
    local factor = map:GetEffectiveScale() / parentScale
    local w, h = map:GetWidth() * factor, map:GetHeight() * factor
    left, top = left * factor, top * factor
    local x, y = left + w / 2, top - h / 2
    if not explicit and GetCursorPosition then
        local ok, cx, cy = pcall(GetCursorPosition)
        if ok and Number(cx) and Number(cy) then
            cx, cy = cx / parentScale, cy / parentScale
            if cx >= left and cx <= left + w and cy >= top - h and cy <= top then x, y = cx, cy end
        end
    end
    local regions = ScreenRegions(metrics)
    local best, area
    for _, r in ipairs(regions) do
        if r.id == preferred then return r.id, r end
        if x >= r.left and x <= r.right and y >= r.bottom and y <= r.top then best, area = r, math.huge end
        local overlap = math.max(0, math.min(left+w,r.right) - math.max(left,r.left))
            * math.max(0, math.min(top,r.top) - math.max(top-h,r.bottom))
        if overlap > (area or 0) then best, area = r, overlap end
    end
    if not best and explicit then best = regions[1] end
    if best then return best.id, best end
end

local function GetDraggableOpenMapDB(map)
    if API.IsLoggingOut() or not API.IsEnabled() or InCombatLockdown()
        or API.IsGamepadUIEnabled()
        or map:IsForbidden() or not map:IsShown() or map:IsMaximized() then return end
    local module, db = Contract.GetOpenMapWindowModule()
    if not module then return end
    local scale, savedScale = Number(map:GetScale()), Number(db.windowScale)
    if scale and savedScale and savedScale > 0 and math.abs(scale - savedScale) < .001
        and Contract.GetWindowSidebarWidth(map, db) ~= nil then return db end
end

-- OneForAll stores GetLeft/GetTop as integers. At a fractional monitor edge,
-- select an in-bounds coordinate that also survives its rounded next-frame
-- restore. Keep the player's precise offset everywhere else.
local function FitDropOffset(value, low, high, snapDistance)
    value = math.max(low, math.min(value, high))
    if snapDistance and high >= low then
        local nearLow, nearHigh = value - low, high - value
        if math.min(nearLow, nearHigh) <= snapDistance then
            value = nearLow <= nearHigh and low or high
        end
    end
    local rounded = math.floor(value + .5)
    if rounded < low and math.ceil(low) <= high then return math.ceil(low) end
    if rounded > high and math.floor(high) >= low then return math.floor(high) end
    return value
end

local function MatchesWindow(map, saved)
    if not saved or map:GetNumPoints() ~= 1 then return false end
    local p, rel, rp, x, y = map:GetPoint(1)
    return rel == UIParent and p == saved[1] and rp == saved[2] and Number(x) and Number(y)
        and math.abs(x-saved[3]) <= .5 and math.abs(y-saved[4]) <= .5
end

-- Read the owner's save directly. Do not load the map, install observers,
-- invoke vendor modules or create storage just to collect a support report.
function namespace.PlacementDiagnostics()
    local db = type(_G.OpenMapDB) == "table" and _G.OpenMapDB.worldmap
    if type(db) ~= "table" then return "unavailable" end
    local w, s = db.window, Number(db.windowScale)
    local saved = type(w) == "table" and Number(w[3]) and Number(w[4])
    local kind = saved and w[2] == "BOTTOMLEFT" and (w[1]=="TOPLEFT" or w[1]=="TOP") and w[1] or "other"
    local text = string.format("autoFit=%s savedScale=%s anchor=%s",
        API.AutoFitsMapOnTransfer("OpenMap") and "yes" or "no", s and string.format("%.3f",s) or "?",
        saved and string.format("%s(%.1f,%.1f)",kind,w[3],w[4]) or "none")
    local map = _G.WorldMapFrame
    if not map or (map.IsForbidden and map:IsForbidden()) or not map:IsShown() then return text .. " hidden" end
    if map:IsMaximized() then return text .. " maximized" end
    local parent, effective = Number(UIParent:GetEffectiveScale()), Number(map:GetEffectiveScale())
    local l, t, width, height = Number(map:GetLeft()), Number(map:GetTop()), Number(map:GetWidth()), Number(map:GetHeight())
    if not parent or parent <= 0 or not effective or not l or not t or not width or not height then return text end
    local factor = effective / parent
    return text .. string.format(" liveScale=%.3f rectUI(L/T/W/H)=%.1f/%.1f/%.1f/%.1f anchorMatch=%s",
        Number(map:GetScale()) or 0, l*factor, t*factor, width*factor, height*factor,
        saved and MatchesWindow(map,w) and "yes" or "no")
end

-- OpenMap saves offsets in map units. Keep a copy in UIParent units across
-- one explicit scale change or one grip gesture, never across a title drag.
function Recovery:WindowPlacement()
    local map, metrics = _G.WorldMapFrame, API.GetViewportMetrics()
    if not map or not map.IsForbidden or not map.GetNumPoints or not map.GetPoint
        or not metrics or not metrics.isSpanned or API.IsGeometryTransitionActive()
        or API.GetMapScaleOwner() or API.HasOtherMapPositionOwner("OpenMap")
        or self:IsDragging(map) or (map.IsVisible and not map:IsVisible()) then return end
    local db = GetDraggableOpenMapDB(map)
    if not db or not MatchesWindow(map, db.window) or db.window[2] ~= "BOTTOMLEFT"
        or (db.window[1] ~= "TOPLEFT" and db.window[1] ~= "TOP") then return end
    local l, t, w, h = Number(map:GetLeft()), Number(map:GetTop()), Number(map:GetWidth()), Number(map:GetHeight())
    local effective, parent = Number(map:GetEffectiveScale()), Number(UIParent:GetEffectiveScale())
    if not l or not t or not w or not h or w <= 0 or h <= 0 or not effective or not parent
        or effective <= 0 or parent <= 0 then return end
    local factor = effective / parent
    local _, region = DragDestination(map, l, t, nil, true)
    if not region or region.right <= region.left or region.top <= region.bottom then return end
    return {map=map, db=db, anchor=db.window, size=db.windowSize, scale=map:GetScale(), factor=factor,
        left=l*factor, top=t*factor, width=w*factor, height=h*factor, region=region}
end

-- A position-only correction uses the same single root write as Place. OpenMap
-- can then defend the new point during the call, even if a second SetPoint
-- hook reapplies its own pin. Inside the scale setter that guard is suspended.
local function SetWindowAnchor(map, anchor)
    map:ClearAllPoints()
    map:SetPoint(anchor[1], UIParent, anchor[2], anchor[3], anchor[4])
end

-- Supply the point before the vendor calls Apply. Applying the old offsets
-- even once at the new scale can schedule OpenMap's next-frame ResetWindow.
function Recovery:ApplyWindowPlacement(state, scale, apply, info)
    local db, r = state.db, state.region
    local ratio = scale / state.scale
    local factor, w, h = state.factor*ratio, state.width*ratio, state.height*ratio
    local centered = state.anchor[1] == "TOP"
    local left = state.left + (centered and (state.width-w)/2 or 0)
    -- Never shrink a numeric scale or overwrite the user's custom dimensions.
    left = math.max(r.left, math.min(left, r.right-w))
    local top = math.min(r.top, math.max(state.top, r.bottom+h))
    local previous, previousScale = db.window, db.windowScale
    db.window = {state.anchor[1], "BOTTOMLEFT", (left + (centered and w/2 or 0))/factor, top/factor}
    -- Stage the pair together, as in Place. OpenMap's SetPoint hook sees the
    -- final scale even when another mover has a saved point of its own.
    db.windowScale = scale
    local ok, result = pcall(SetWindowAnchor, state.map, db.window)
    if ok and apply then ok, result = pcall(apply, info, scale) end
    if not ok or result == false then
        db.window, db.windowScale = previous, previousScale
        pcall(SetWindowAnchor, state.map, previous)
        return false
    end
    if MatchesWindow(state.map, db.window) and math.abs(state.map:GetScale()-scale) <= .001 then
        if r.id == "MAINHAND" then namespace.ClearWorkspaceSnapshot()
        else namespace.SaveWorkspaceSnapshot(state.map, db, r) end
    end
    return true
end

-- Shifter can put the window back on its pin between OpenMap's SetPoint
-- and SetSize. OpenMap then saves that rendered rectangle before EndResize.
-- Only track a real bottom grip, starting on a known, owned window.
local function MapPin()
    local eui = API.GetBridgeNamespace("EllesmereUI")
    local pins = eui.ShifterSettings and eui.ShifterSettings()
    local pin = pins and pins.WorldMapFrame
    if type(pin) == "table" and Number(pin.x) and Number(pin.y) then return pin end
end

function Recovery:BeginResize()
    local start = self:WindowPlacement()
    if not start or not GetCursorPosition or not start.map.AdjustPointsOffset then return start end
    local pin = MapPin()
    if not pin then return start end
    local ok, x, y = pcall(GetCursorPosition)
    if not ok or not Number(x) or not Number(y) then return start end
    local map, s = start.map, start.map:GetEffectiveScale()
    -- The expanded right grip covers 30 map units plus a 10-unit inset.
    if math.abs(y/s - map:GetBottom()) > 42 then return start end
    if math.abs(x/s - map:GetLeft()) <= 42 then start.grip = "left"
    elseif math.abs(x/s - map:GetRight()) <= 42 then start.grip = "right" end
    if start.grip then start.pin, start.savedScale = pin, start.db.windowScale end
    return start
end

local function SameResize(start)
    local map = start.map
    if map ~= _G.WorldMapFrame or InCombatLockdown() or API.IsLoggingOut() or not API.IsEnabled()
        or API.IsGeometryTransitionActive() or API.IsGamepadUIEnabled() or API.GetMapScaleOwner()
        or API.HasOtherMapPositionOwner("OpenMap") or map:IsForbidden() or not map:IsVisible()
        or map:IsMaximized() or map:GetNumPoints() ~= 1 or map:GetScale() ~= start.scale
        or map:GetEffectiveScale()/UIParent:GetEffectiveScale() ~= start.factor
        or MapPin() ~= start.pin or Recovery:IsDragging(map) then return false end
    local _, db = Contract.GetOpenMapWindowModule()
    local metrics = API.GetViewportMetrics()
    return metrics and metrics.isSpanned and db == start.db and db.windowScale == start.savedScale
end

function Recovery:FollowResize(start)
    local map, db, pin = start.map, start.db, start.pin
    if not pin or db.window ~= start.anchor or db.windowSize ~= start.size or not SameResize(start) then return end
    local p, rel, rp, x, y = map:GetPoint(1)
    if rel ~= UIParent or p ~= pin.point or rp ~= pin.relPoint or not Number(x) or not Number(y)
        or math.abs(x-pin.x) > .01 or math.abs(y-pin.y) > .01 then return end
    local left = start.left/start.factor
    if start.grip == "left" then left = left + start.width/start.factor - map:GetWidth() end
    local dx, dy = left-map:GetLeft(), start.top/start.factor-map:GetTop()
    if not Number(dx) or not Number(dy) or (math.abs(dx)<.01 and math.abs(dy)<.01) then return end
    -- Like OpenMap's MoveAny path, avoid another SetPoint hook cycle.
    map:AdjustPointsOffset(dx,dy)
    start.adjusted = {p, rp, x+dx, y+dy}
end

function Recovery:FinishResize(start)
    -- Normalize only our own adjusted anchor, after OpenMap has saved
    -- the same rectangle in its native TOPLEFT representation.
    if start.adjusted and SameResize(start) then
        local map, db = start.map, start.db
        local w = db.window
        if w and w ~= start.anchor and db.windowSize ~= start.size and w[1] == "TOPLEFT"
            and w[2] == "BOTTOMLEFT" and MatchesWindow(map,start.adjusted)
            and math.abs(w[3]-map:GetLeft()) < .5 and math.abs(w[4]-map:GetTop()) < .5
            and GetDraggableOpenMapDB(map) == db then
            SetWindowAnchor(map,w)
        end
    end
    local now = self:WindowPlacement()
    if not now or now.db ~= start.db or now.map ~= start.map or now.scale ~= start.scale
        or now.factor ~= start.factor or not now.size or now.size == start.size or now.anchor == start.anchor
        or now.anchor[1] ~= "TOPLEFT" or (math.abs(now.width-start.width) < .5*start.factor
            and math.abs(now.height-start.height) < .5*start.factor) then return end
    -- Both bottom grips preserve the top and one side. A panel reflow while
    -- OpenMap suspends Apply can instead get committed by its final Save.
    local tolerance = start.factor
    local sameLeft = math.abs(now.left-start.left) <= tolerance
    local sameRight = math.abs(now.left+now.width-start.left-start.width) <= tolerance
    if (sameLeft or sameRight) and math.abs(now.top-start.top) <= tolerance then return end
    local r = start.region
    if start.left < r.left-.5 or start.left+start.width > r.right+.5
        or start.top > r.top+.5 or start.top-start.height < r.bottom-.5 then return end
    local _, current = DragDestination(now.map, now.left/now.factor, now.top/now.factor, r.id, true)
    if not current or current.id ~= r.id or current.left ~= r.left or current.right ~= r.right
        or current.top ~= r.top or current.bottom ~= r.bottom then return end
    now.region, now.top = r, start.top
    now.left = sameRight and start.left+start.width-now.width or start.left
    self:ApplyWindowPlacement(now, now.scale)
end

function Recovery:ObserveUserDrag(map)
    if dragObservers[map] or not hooksecurefunc
        or not map.StartMoving or not map.StopMovingOrSizing then return end
    local observer = {}
    dragObservers[map] = observer
    -- Never install a script on the native map tree. The public panel call
    -- catches rapid reopens between polls; direct Show is read by the ticker.
    if not panelShowHooked and type(ShowUIPanel) == "function" then
        hooksecurefunc("ShowUIPanel", function(frame)
            local shown = frame == _G.WorldMapFrame and dragObservers[frame]
            if shown then
                shown.pendingRestore = restoreAttempts
                shown.width, shown.height = nil, nil
            end
        end)
        panelShowHooked = true
    end
    hooksecurefunc(map, "StartMoving", function()
        if namespace.Provider then namespace.Provider:CancelWorkspaceReopen() end
        observer.pendingRestore = nil
        observer.drag = nil
        local ok, db, left, top = pcall(function()
            -- A paired native move is enough. Querying the mouse button from
            -- this post-hook can fail under Forever's limited input rules.
            return GetDraggableOpenMapDB(map), Number(map:GetLeft()), Number(map:GetTop())
        end)
        if ok and db and left and top then
            local known, source = pcall(DragDestination, map, left, top)
            observer.drag = { db = db, window = db.window, left = left, top = top, source = known and source }
        end
    end)
    hooksecurefunc(map, "StopMovingOrSizing", function()
        local completed = observer.drag
        observer.drag = nil
        if not completed then return end
        -- Other movers can bypass OpenMap's title script. Store the released
        -- point in the same owner settings that OpenMap reads on panel reflow.
        pcall(function()
            local db = GetDraggableOpenMapDB(map)
            if db ~= completed.db or db.window ~= completed.window or map:GetNumPoints() ~= 1 then return end
            local left, top = Number(map:GetLeft()), Number(map:GetTop())
            if not left or not top
                or (math.abs(left - completed.left) < .5 and math.abs(top - completed.top) < .5) then return end
            local point, relative, relativePoint, x, y = map:GetPoint(1)
            if issecretvalue and (issecretvalue(point) or issecretvalue(relative) or issecretvalue(relativePoint)) then return end
            -- StopMovingOrSizing may omit the relative frame for a screen anchor.
            if (relative == UIParent or relative == nil) and type(point) == "string"
                and type(relativePoint) == "string" and Number(x) and Number(y) then
                db.window = { point, relativePoint, x, y }
                local target, rect = DragDestination(map, left, top)
                if target then
                    if API.AutoFitsMapOnTransfer("OpenMap") then
                        -- Both OpenMap and OneForAll save the actual point after
                        -- StopMovingOrSizing returns. Fit before those saves.
                        Place(true, rect, left, top, completed.source, target)
                    end
                    if target == "MAINHAND" then
                        namespace.ClearWorkspaceSnapshot()
                    else
                        namespace.SaveWorkspaceSnapshot(map, db, rect)
                    end
                    lastDrop = {db=db, target=target, point={unpack(db.window)}}
                    if API.NotifyExternalPanelMoved then API.NotifyExternalPanelMoved(map) end
                end
            end
        end)
    end)
end

local function Inspect(workspace, droppedRegion, dropLeft, dropTop, source, target, autoCurrent)
    if not API.IsEnabled() or API.IsLoggingOut() then return nil, "disabled" end
    if API.IsGamepadUIEnabled() then return nil, "gamepad" end
    local _, db, reason = Contract.GetOpenMapWindowModule()
    if not db then return nil, reason end
    local map = _G.WorldMapFrame
    if map and map.IsForbidden and map:IsForbidden() then return end
    if not map or not map:IsShown() or not map:IsVisible() then return nil, "hidden" end
    if map:IsMaximized() then return nil, "maximized" end
    if dragObservers[map] and dragObservers[map].drag then return nil, "busy" end
    if not droppedRegion and IsMouseButtonDown then
        local ok, held = pcall(IsMouseButtonDown, "LeftButton")
        if ok and held then return nil, "busy" end
    end
    -- A SetPoint post-hook can also reapply the owner's saved size/scale. Refuse
    -- unsettled or malformed state rather than implicitly changing those values.
    local localScale, mapWidth, mapHeight = Number(map:GetScale()), Number(map:GetWidth()), Number(map:GetHeight())
    local restoring = autoCurrent == "restore"
    local scaleOwner = API.GetMapScaleOwner()
    if scaleOwner and (autoCurrent or localScale ~= db.windowScale) then return nil, "owner" end
    if localScale and math.abs(localScale - db.windowScale) > .001 then
        -- A disabled mover can leave its zoom on the visible frame until
        -- OpenMap opens again. Don't turn that transient scale into a save.
        return nil, restoring and "settling" or "scale-mismatch"
    end
    if not localScale or not mapWidth or not mapHeight or mapWidth <= 0 or mapHeight <= 0 then
        return nil, restoring and "settling" or nil
    end
    local sidebarWidth = Contract.GetWindowSidebarWidth(map, db)
    if sidebarWidth == nil then
        return nil, restoring and "settling" or nil
    end
    local scale, parentScale = Number(map:GetEffectiveScale()), Number(UIParent:GetEffectiveScale())
    local width, height = Number(UIParent:GetWidth()), Number(UIParent:GetHeight())
    if not scale or not parentScale or scale <= 0 or parentScale <= 0
        or not width or not height or width <= 0 or height <= 0 then return end
    local factor = Number(scale / parentScale)
    if not factor or factor <= 0 then return end
    local metrics = API.GetViewportMetrics()
    if not metrics then return end
    if autoCurrent then
        if restoring then
            if not metrics.isSpanned or API.HasOtherMapPositionOwner("OpenMap") then return nil, "owner" end
            -- Vendor Apply has finished when its saved point, scale and size
            -- agree with the actual native window. Never claim an alien point.
            if not MatchesWindow(map, db.window) then return nil, "owner" end
        end
        dropLeft, dropTop = Number(map:GetLeft()), Number(map:GetTop())
        if not dropLeft or not dropTop then return end
        local saved = not restoring and lastDrop and lastDrop.db == db and db.window
        local p = saved and lastDrop.point
        local preferred = p and saved[1] == p[1] and saved[2] == p[2]
            and math.abs(saved[3]-p[3]) <= .5 and math.abs(saved[4]-p[4]) <= .5 and lastDrop.target
        target, droppedRegion = DragDestination(map, dropLeft, dropTop, preferred, true)
        if not droppedRegion then return end
    end
    local left, right, bottom, top
    if droppedRegion then
        if not autoCurrent and not metrics.isSpanned then return nil, "unspanned" end
        left, right, bottom, top = droppedRegion.left, droppedRegion.right, droppedRegion.bottom, droppedRegion.top
    elseif workspace then
        if not metrics.isSpanned then return nil, "unspanned" end
        local region = API.GetWorkspaceRegion(metrics)
        if region then
            left, bottom = Number(region.x), Number(region.y)
            local regionWidth, regionHeight = Number(region.width), Number(region.height)
            if not left or not bottom or not regionWidth or not regionHeight then return end
            right, top = left + regionWidth, bottom + regionHeight
        else
            left, right = Number(metrics.workspaceLeft), Number(metrics.workspaceRight)
            bottom, top = Number(metrics.workspaceBottom), Number(metrics.workspaceTop)
        end
    else
        left, right = Number(metrics.gameLeft), Number(metrics.gameRight)
        bottom, top = Number(metrics.gameBottom), Number(metrics.gameTop)
    end
    if not left or not right or not bottom or not top then return end
    -- Metrics are UIParent units. Intersect with the current canvas; never use a
    -- stale saved desktop rectangle or the center of a span's physical void.
    left, right = math.max(0, left), math.min(width, right)
    bottom, top = math.max(0, bottom), math.min(height, top)
    if right - left < 160 or top - bottom < 100 then return end
    if restoring then
        local x, y = dropLeft * factor, dropTop * factor
        if x >= left and x + mapWidth * factor <= right and y <= top and y - mapHeight * factor >= bottom then
            return {alreadyFits=true}
        end
    end
    local count = Number(map:GetNumPoints())
    if not count or count < 1 or count > 16 or count % 1 ~= 0 then return end
    local points = {}
    for i = 1, count do points[i] = {map:GetPoint(i)} end
    local areaWidth, areaHeight = right - left, top - bottom
    local scale, w, h = localScale, mapWidth, mapHeight
    local inherited = factor / localScale
    if mainhandSize and (mainhandSize.db ~= db or mainhandSize.sidebarWidth ~= sidebarWidth
        or math.abs(mainhandSize.fittedScale - localScale) > .001
        or math.abs(mainhandSize.fittedW - w) > .5 or math.abs(mainhandSize.fittedH - h) > .5) then
        mainhandSize = nil
    end
    if not droppedRegion then
        target = workspace and "WORKSPACE" or "MAINHAND"
        if workspace and map:GetLeft() and map:GetTop() then
            source = DragDestination(map, map:GetLeft(), map:GetTop())
        end
    end
    local restore = not autoCurrent and not scaleOwner and target == "MAINHAND" and mainhandSize
    if restore then
        scale, w, h = restore.scale, restore.w, restore.h
        factor = inherited * scale
    end
    local autoFit = not restore and (autoCurrent or (workspace and API.AutoFitsMapOnTransfer("OpenMap")))
    local overflow = w * factor > areaWidth or h * factor > areaHeight
    if autoFit or (target == "MAINHAND" and overflow) then
        if scaleOwner then return nil, "owner" end
        -- Match the scale control's Auto Fit: 24 UIParent units of clearance
        -- and the supported numeric range. Preserve logical map dimensions
        -- unless the frame would overflow even at the minimum scale.
        -- Mainhand recovery may shrink a numeric scale, never enlarge it.
        local ceiling = autoFit and 1.6 or scale
        scale = math.max(.5, math.min(ceiling, (areaWidth - 24) / w / inherited, (areaHeight - 24) / h / inherited))
        factor = inherited * scale
    end
    if w * factor > areaWidth or h * factor > areaHeight then
        -- OpenMap's own corner grips bottom out at 480 x 320. Preserve its
        -- text scale where possible; reduce it only if the minimum frame
        -- cannot fit. A smaller, existing native frame need never grow.
        local minW, minH = math.min(w, Contract.GetMinimumWindowWidth(map, db, sidebarWidth)), math.min(h, 320)
        local keepNativeSize = not db.windowSize and map.QuestLog and map.QuestLog:IsShown()
        if keepNativeSize then
            -- No saved/live pair establishes the encoding of a first custom
            -- width. Keep the native dimensions and fit by scale alone.
            minW, minH = w, h
        end
        local fitFactor = math.min(factor, areaWidth / minW, areaHeight / minH)
        if scaleOwner and fitFactor < factor then return nil, "owner" end
        scale = fitFactor / inherited
        if scale < .5 - .000001 then return nil, "workspace-fit" end
        factor = fitFactor
        if not keepNativeSize then
            w, h = math.min(w, math.floor(areaWidth / factor + .000001)), math.min(h, math.floor(areaHeight / factor + .000001))
        end
    end
    local anchor
    if droppedRegion then
        local oldFactor = map:GetEffectiveScale() / parentScale
        local x, y = dropLeft * oldFactor, dropTop * oldFactor
        -- Snap only an opted-in workspace drop. Button-driven fitting and
        -- reopen recovery retain their existing placement policy.
        local snap = not autoCurrent and target ~= "MAINHAND" and 8 / factor -- UIParent units
        local fitX = FitDropOffset(x / factor, left / factor, right / factor - w, snap)
        local fitY = FitDropOffset(y / factor, bottom / factor + h, top / factor, snap)
        if w == mapWidth and h == mapHeight and scale == localScale
            and math.abs(fitX - dropLeft) < .000001 and math.abs(fitY - dropTop) < .000001 then return {alreadyFits=true} end
        anchor = {"TOPLEFT", "BOTTOMLEFT", fitX, fitY}
    else
        local inset = math.min(24, math.max(0, areaHeight - h * factor))
        anchor = {"TOP", "BOTTOMLEFT", (left + right) / 2 / factor, (top - inset) / factor}
    end
    return {map=map, db=db, points=points, factor=factor, anchor=anchor, scale=scale, w=w, h=h,
        source=source, target=target, restore=restore, sidebarWidth=sidebarWidth,
        oldScale=localScale, oldW=mapWidth, oldH=mapHeight, left=left, right=right, bottom=bottom, top=top}
end

Place = function(workspace, droppedRegion, dropLeft, dropTop, source, target, autoCurrent)
    if InCombatLockdown and InCombatLockdown() then return false, "combat" end
    local read, state, reason = pcall(Inspect, workspace, droppedRegion, dropLeft, dropTop, source, target, autoCurrent)
    if not read or not state then return false, read and reason or "unavailable" end
    if state.alreadyFits then return true end
    local map, db, anchor = state.map, state.db, state.anchor
    local previous, previousSize, previousScale = db.window, db.windowSize, db.windowScale
    -- Set the owner's saved anchor BEFORE touching the root. Its existing Hold
    -- hook now agrees with the recovery instead of restoring the hidden anchor.
    local moved = pcall(function()
        db.window = anchor
        db.windowScale = state.scale
        if state.restore and state.w == state.restore.w and state.h == state.restore.h then
            db.windowSize = state.restore.savedSize
        elseif state.w ~= state.oldW or state.h ~= state.oldH then
            db.windowSize = {state.w - state.sidebarWidth, state.h}
        end
        SetWindowAnchor(map, anchor)
        -- OpenMap's SetPoint hook usually applies these together. Its own title
        -- drag suppresses that hook until after StopMovingOrSizing returns.
        if math.abs(map:GetScale() - state.scale) > .001 then map:SetScale(state.scale) end
        if math.abs(map:GetWidth() - state.w) > .01 or math.abs(map:GetHeight() - state.h) > .01 then
            map:SetSize(state.w, state.h)
        end
        if math.abs(map:GetScale() - state.scale) > .001 or math.abs(map:GetWidth() - state.w) > .5
            or math.abs(map:GetHeight() - state.h) > .5 then error("size rejected") end
        local point, relative, relativePoint, x, y = map:GetPoint(1)
        if map:GetNumPoints() ~= 1 or point ~= anchor[1] or relative ~= UIParent
            or relativePoint ~= anchor[2] or not Number(x) or not Number(y)
            or math.abs(x - anchor[3]) > .5 or math.abs(y - anchor[4]) > .5 then error("anchor rejected") end
        local titleTop = Number(map:GetTop())
        local mapLeft, mapWidth = Number(map:GetLeft()), Number(map:GetWidth())
        if not titleTop or not mapLeft or not mapWidth or mapWidth <= 0 then error("bounds unavailable") end
        local mapHeight = Number(map:GetHeight())
        if not mapHeight or mapLeft * state.factor < state.left - .5
            or (mapLeft + mapWidth) * state.factor > state.right + .5
            or titleTop * state.factor > state.top + .5 or (titleTop - mapHeight) * state.factor < state.bottom - .5 then
            error("map outside destination")
        end
    end)
    if not moved then
        db.window, db.windowSize, db.windowScale = previous, previousSize, previousScale
        pcall(function()
            map:ClearAllPoints()
            for _, point in ipairs(state.points) do map:SetPoint(unpack(point, 1, 5)) end
            if map:GetScale() ~= state.oldScale then map:SetScale(state.oldScale) end
            if map:GetWidth() ~= state.oldW or map:GetHeight() ~= state.oldH then map:SetSize(state.oldW, state.oldH) end
        end)
        return false, "unavailable"
    end
    if state.target == "MAINHAND" then
        mainhandSize = nil
        namespace.ClearWorkspaceSnapshot()
    else
        if state.source == "MAINHAND" and (state.scale ~= state.oldScale or state.w ~= state.oldW or state.h ~= state.oldH) then
            mainhandSize = {db=db, scale=state.oldScale, w=state.oldW, h=state.oldH, savedSize=previousSize,
                sidebarWidth=state.sidebarWidth}
        end
        namespace.SaveWorkspaceSnapshot(map, db, {
            id = state.target,
            left = state.left,
            right = state.right,
            bottom = state.bottom,
            top = state.top,
        })
    end
    if mainhandSize then mainhandSize.fittedScale, mainhandSize.fittedW, mainhandSize.fittedH = state.scale, state.w, state.h end
    return true
end

function Recovery:Run(workspace)
    local moved, reason = Place(workspace)
    -- Place also runs during passive resizes and reopens. Only a completed
    -- user move can supersede the prior panel ownership record.
    if moved and API.NotifyExternalPanelMoved then API.NotifyExternalPanelMoved(_G.WorldMapFrame) end
    return moved, reason
end

function Recovery:IsDragging(map)
    local observer = map and dragObservers[map]
    return observer ~= nil and observer.drag ~= nil
end

function Recovery:FitCurrentWindow()
    local fitted, reason = Place(true, nil, nil, nil, nil, nil, true)
    if fitted then self:ObserveUserDrag(_G.WorldMapFrame) end
    return fitted, reason
end

-- A change in UIParent scale can move the monitor boundary across a valid
-- OpenMap save. Only translate a window that still matches a fully contained
-- workspace snapshot. A later manual move or resize always takes precedence.
local function RemapChangedWorkspace(map, db, metrics, left, top)
    local snap = namespace.GetWorkspaceSnapshot()
    if not snap or snap.windowScale ~= db.windowScale or not Number(snap.canvasLeft)
        or not Number(snap.canvasBottom) or not Number(snap.canvasWidth) or not Number(snap.canvasHeight)
        or not Number(snap.width) or not Number(snap.height) or snap.width <= 0 or snap.height <= 0
        or snap.canvasWidth <= 0 or snap.canvasHeight <= 0 then return end
    if not snap.regionId and snap.canvasLeft == metrics.workspaceLeft and snap.canvasBottom == metrics.workspaceBottom
        and snap.canvasWidth == metrics.workspaceWidth and snap.canvasHeight == metrics.workspaceHeight then return end
    local dx, dy = snap.x-snap.canvasLeft, snap.y-snap.canvasBottom
    if dx < -.5 or dx+snap.width > snap.canvasWidth+.5 or dy > snap.canvasHeight+.5 or dy-snap.height < -.5 then return end
    local factor = map:GetEffectiveScale()/UIParent:GetEffectiveScale()
    if math.abs(left*factor-snap.x) > .5 or math.abs(top*factor-snap.y) > .5
        or math.abs(map:GetWidth()*factor-snap.width) > .5 or math.abs(map:GetHeight()*factor-snap.height) > .5 then return end
    for _,r in ipairs(API.GetWorkspaceRects()) do
        if r.id == (snap.regionId or "WORKSPACE") then
            if snap.x >= r.left-.5 and snap.x+snap.width <= r.right+.5
                and snap.y <= r.top+.5 and snap.y-snap.height >= r.bottom-.5 then return end
            if IsMouseButtonDown then
                local ok, held = pcall(IsMouseButtonDown, "LeftButton")
                -- Keep the old snapshot until it is safe to try again.
                if not ok or held then return true end
            end
            local state = Recovery:WindowPlacement()
            if not state or state.db ~= db then return end
            state.region = r
            state.left = r.left + dx*(r.right-r.left)/snap.canvasWidth
            state.top = r.bottom + dy*(r.top-r.bottom)/snap.canvasHeight
            return Recovery:ApplyWindowPlacement(state, state.scale)
        end
    end
end

local function ObserveSettledWindow(map, observer)
    if not map or not API.IsEnabled() or not API.IsForeverClient() or API.IsLoggingOut()
        or (InCombatLockdown and InCombatLockdown()) or API.IsGamepadUIEnabled()
        or API.IsGeometryTransitionActive() or API.GetMapScaleOwner()
        or API.HasOtherMapPositionOwner("OpenMap")
        or (dragObservers[map] and dragObservers[map].drag)
        or (namespace.Provider and namespace.Provider:IsResizing())
        or (map.IsForbidden and map:IsForbidden())
        or not (map.IsShown and map:IsShown()) or (map.IsVisible and not map:IsVisible())
        or (map.IsMaximized and map:IsMaximized()) then return end
    local metrics = API.GetViewportMetrics()
    if not metrics or not metrics.isSpanned then return end
    local _, db = Contract.GetOpenMapWindowModule()
    if type(db) ~= "table" or not MatchesWindow(map, db.window) then return end
    local localScale = map.GetScale and Number(map:GetScale())
    if not localScale or math.abs(localScale - db.windowScale) > .001 then return end
    local left, top = map.GetLeft and Number(map:GetLeft()), map.GetTop and Number(map:GetTop())
    if not left or not top then return end
    if RemapChangedWorkspace(map, db, metrics, left, top) then return end
    -- OpenMap can change the outer footprint without another Show (for
    -- example when widening for the quest log). Only compare settled sizes
    -- at the owner's point. Reuse the bounded reopen check on each change.
    if observer then
        local w, h = Number(map:GetWidth()), Number(map:GetHeight())
        if not w or not h or Contract.GetWindowSidebarWidth(map, db) == nil then return end
        if observer.width and (math.abs(w - observer.width) > .5 or math.abs(h - observer.height) > .5) then
            observer.pendingRestore = restoreAttempts
        end
        observer.width, observer.height = w, h
        if observer.pendingRestore then return end
    end
    local target, rect = DragDestination(map, left, top)
    if target and target ~= "MAINHAND" and rect then
        namespace.SaveWorkspaceSnapshot(map, db, rect)
    end
end

function Recovery:RestoreDragObservation(reason)
    local map = _G.WorldMapFrame
    if reason == "tick" and API.IsEnabled() and API.IsForeverClient() and _G.OpenMap
        and Contract.NeedsSizingObservation() then
        local module, db
        if map and map.IsShown and map:IsShown() and not InCombatLockdown() and not API.IsLoggingOut()
            and not API.IsGamepadUIEnabled() and not API.IsGeometryTransitionActive()
            and not (dragObservers[map] and dragObservers[map].drag) then
            module, db = Contract.GetOpenMapWindowModule()
        end
        if db then Contract.GetWindowSidebarWidth(map, db, true) else Contract.ClearSizingObservation() end
    end
    if not map or not API.IsForeverClient() then return end
    if not API.AutoFitsMapOnTransfer("OpenMap") then
        if reason == "tick" then ObserveSettledWindow(map) end
        return
    end
    if not dragObservers[map] then self:ObserveUserDrag(map) end
    local observer = dragObservers[map]
    if reason ~= "tick" then return end
    ObserveSettledWindow(map, observer)
    if not observer or (map.IsForbidden and map:IsForbidden()) then return end
    local metrics = API.GetViewportMetrics()
    if not metrics or not metrics.isSpanned or not map:IsShown() or map:IsMaximized() then
        observer.wasShownSpanned = nil
        observer.width, observer.height = nil, nil
        return
    end
    if not observer.wasShownSpanned then
        observer.wasShownSpanned, observer.pendingRestore = true, restoreAttempts
    end
    if observer.pendingRestore and not observer.drag and not API.IsGeometryTransitionActive()
        and not InCombatLockdown() and not (namespace.Provider and namespace.Provider:IsResizing()) then
        local _, why = Place(true, nil, nil, nil, nil, nil, "restore")
        if why == "settling" and observer.pendingRestore > 1 then
            observer.pendingRestore = observer.pendingRestore - 1
        elseif why ~= "busy" then
            observer.pendingRestore = nil
        end
    end
end

local reasonKeys = {
    combat="OPENMAP_RECOVERY_COMBAT", hidden="OPENMAP_RECOVERY_HIDDEN", maximized="OPENMAP_RECOVERY_MAXIMIZED",
    unspanned="OPENMAP_RECOVERY_UNSPANNED", owner="OPENMAP_RECOVERY_OWNER", busy="OPENMAP_RECOVERY_BUSY",
    contract="OPENMAP_RECOVERY_CONTRACT", blizzard="OPENMAP_RECOVERY_BLIZZARD", disabled="OPENMAP_RECOVERY_DISABLED",
    gamepad="OPENMAP_RECOVERY_GAMEPAD", ["workspace-fit"]="OPENMAP_WORKSPACE_FIT",
    ["scale-mismatch"]="OPENMAP_RECOVERY_SCALE_MISMATCH",
}

function Recovery:ReportFailure(reason)
    API.Print(API.GetText(reasonKeys[reason] or "OPENMAP_RECOVERY_UNAVAILABLE"))
end

function Recovery:RunAndReport(workspace)
    local ok, reason = self:Run(workspace)
    if ok then API.Print(API.GetText(workspace and "OPENMAP_WORKSPACE_DONE" or "OPENMAP_RECOVERY_DONE"))
    else self:ReportFailure(reason) end
    return ok, reason
end
