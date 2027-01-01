--[[
    Offhand: Multi-Monitor Setup Addon
    Bridges/OpenMap/Map.lua: OpenMap's world map provider

    The OpenMap parts of Core/CanvasForeverMap.lua, Core/CanvasCompatibility.lua,
    Core/MapScale.lua, Core/ExpandedMap.lua and Core/MainhandGamepad.lua, moved
    behind the bridge contract with unchanged behaviour: camera follow, the
    movement fade reader, the windowScale settings action, expanded map and
    windowed recovery, Forever fullscreen handling, the contract notice and
    the map diagnostics. Core reaches these through Bridges:CallMap("OpenMap",
    method, ...) only while OpenMap is the World Map owner, and through the
    map.fade entry Init.lua registers.

    Registered on every client, like the core code it replaces; OpenMap is read
    when asked.
--]]

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.GetBridgeNamespace) ~= "function" then return end

local namespace = API.GetBridgeNamespace("OpenMap")
local Contract, Recovery = namespace.Contract, namespace.Recovery
if type(Contract) ~= "table" or type(Recovery) ~= "table" then return end

local Provider = { owner = "OpenMap" }

function Provider:GetWorkspaceDock(frame, ownedAPI)
    if not frame.IsMaximized or frame:IsMaximized() then return end
    local api = _G.OpenMapAPI
    if type(api) ~= "table" or api.major ~= 1 or (tonumber(api.version) or 0) < 6
        or type(api.HoldWindow) ~= "function" or type(api.IsWindowHeld) ~= "function" then return end
    if api.Showing and api.Showing() == "pad" then return end
    if ownedAPI == api then
        local module = Contract.GetOpenMapWorldMapModule()
        if not module or module.enabled == false or (module.MoveAnyOn and module.MoveAnyOn())
            or (module.Skipped and module.Skipped("WindowPlace")) then return end
        if IsInInstance then
            local inside, kind = IsInInstance()
            if inside and (kind == "pvp" or kind == "arena") then return end
        end
        return api
    end
    if Contract.GetOpenMapWindowModule() then return api end
end
namespace.Provider = Provider
Provider.IsWindowHeld = Contract.IsWindowHeld

local function IsAddonLoaded(addonName)
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, addonName)
        if ok and loaded then return true end
    elseif IsAddOnLoaded then
        local ok, loaded = pcall(IsAddOnLoaded, addonName)
        if ok and loaded then return true end
    end
    return false
end

local function Finite(value)
    return not (issecretvalue and issecretvalue(value)) and type(value) == "number"
        and value > -math.huge and value < math.huge
end

local function Number(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then return nil end
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return nil end
    return value
end

local function IsSpanned()
    local metrics = API.GetViewportMetrics()
    return metrics and metrics.isSpanned
end

-- The player's opt-in to camera follow (data.settings in Init.lua, stored
-- key followPlayerWithOpenMap).
function namespace.FollowsPlayer()
    return API.GetBridgeSetting("OpenMap", "followPlayerWithOpenMap") == true
end

local centerOnEnable = false
local positionReads, glideRequests = 0, 0
function Provider:GetFollowDiagnostics()
    return positionReads, glideRequests, namespace.FollowsPlayer()
end
function namespace.SetFollow(enabled)
    enabled = enabled == true
    if enabled ~= namespace.FollowsPlayer() and API.SetBridgeSetting("OpenMap", "followPlayerWithOpenMap", enabled) then
        centerOnEnable = enabled
    end
end

function namespace.SupportsFollow()
    local api = _G.OpenMapAPI
    if type(api) ~= "table" or api.major ~= 1 then return false end
    if API.HasBridgeMethods then
        return API.HasBridgeMethods("OpenMap", "follow", api, "GetView", "WorldFromMap", "ShowWorld", "IsStitched")
    end
    return type(api.GetView) == "function" and type(api.WorldFromMap) == "function"
        and type(api.ShowWorld) == "function" and type(api.IsStitched) == "function"
end

-- OpenMap's camera glides for 0.4 seconds. A centered camera follows the
-- player; browsing away pauses follow until the player centers it again.
-- Returns true once it has handled the follow state.
function Provider:UpdateFollow(map, state)
    local api = _G.OpenMapAPI
    if not namespace.FollowsPlayer() then
        centerOnEnable, state.u = false, nil
        return true
    end
    if not namespace.SupportsFollow() or API.GetExternalMapOwner() ~= "OpenMap" then
        state.u = nil
        return true
    end
    -- Keep the last requested view while combat suspends camera updates. On
    -- return, the normal pan check can tell if the player browsed elsewhere.
    if InCombatLockdown() then
        state.combatPaused = state.u ~= nil
        return true
    end
    if IsInInstance() or not api.IsStitched() or not IsSpanned() or not API.IsFrameOnWorkspace(map) then
        state.u = nil
        return true
    end
    local id = C_Map.GetBestMapForUnit("player")
    if not Finite(id) then return true end
    positionReads = positionReads + 1
    local position = C_Map.GetPlayerMapPosition(id, "player")
    if (issecretvalue and issecretvalue(position)) or not position then return true end
    local x, y = position:GetXY()
    if not Finite(x) or not Finite(y) or (x == 0 and y == 0) then return true end
    local u, v = api.WorldFromMap(id, x, y)
    local cu, cv, zoom = api.GetView()
    if not Finite(u) or not Finite(v) or not Finite(cu) or not Finite(cv)
        or not Finite(zoom) or zoom <= 0 then state.u = nil; return true end
    if map:IsMouseOver() and IsMouseButtonDown("LeftButton") then state.u = nil; return true end
    local offset = math.max(math.abs(cu-u), math.abs(cv-v)) * zoom
    if centerOnEnable then state.u = nil end
    if state.u and not state.combatPaused and math.abs(state.zoom-zoom) > 0.00001 then
        state.u, state.v, state.zoom = cu, cv, zoom
        return true
    end
    state.combatPaused = nil
    if state.u and math.max(math.abs(cu-state.u), math.abs(cv-state.v)) * zoom > 0.015 then
        state.u = nil
    end
    if not state.u and not centerOnEnable and offset > 0.015 then return true end
    centerOnEnable = false
    if offset > 0.0005 then
        glideRequests = glideRequests + 1
        if not api.ShowWorld(u, v) then state.u = nil; return true end
        cu, cv = u, v
    end
    state.u, state.v, state.zoom = cu, cv, zoom
    return true
end

-- The map.fade reader: OpenMap's own moveFade preference while its world map
-- module is active, and the module, which holds mapFade itself meanwhile.
function namespace.ReadFade()
    if not IsAddonLoaded("OpenMap") then return end
    local module, db = Contract.GetOpenMapWorldMapModule()
    if module and module.enabled and type(module.RefreshExtras) == "function"
        and type(db.moveFade) == "number" and db.moveFade >= 0 and db.moveFade <= 0.9 then
        return db, module
    end
end

-- Its own refresh may have hidden the fader while the override was active.
-- Re-enable it through the vendor for a map that is still open.
function namespace.RefreshReleasedFade(module)
    module.RefreshExtras()
end

-- The windowScale range OpenMap's window options use.
function Provider:GetScaleRange()
    return 1.6, .05
end

-- OpenMap's windowScale settings action on Forever: the option, the settings
-- it writes, their current scale and the setting's key, or nothing.
function Provider:ReadScaleOption(allowNativeSize, restoring)
    -- Reviewed internal contract, not a public setter API. No mod:Refresh:
    -- rebuilding MapCanvas data providers is outside this settings action.
    local module, ownerDB = Contract.GetOpenMapWindowModule()
    if not module or not Number(ownerDB.windowScale) then return end
    if API.HasBridgeMethods then
        if not API.HasBridgeMethods("OpenMap", "scale", module, "WindowOptions") then return end
    elseif type(module.WindowOptions) ~= "function" then return end
    if not (allowNativeSize and not ownerDB.windowSize)
        and Contract.GetWindowSidebarWidth(_G.WorldMapFrame, ownerDB) == nil then return end
    local options = {}
    module:WindowOptions(options, function() return ownerDB.windowScale end,
        function(_, value) ownerDB.windowScale = value end,
        function() return ownerDB.enabled == false end)
    local option = options.windowScale
    if type(option) ~= "table" or option.min ~= .5 or option.max ~= 1.6
        or option.step ~= .05 or type(option.set) ~= "function"
        or type(option.disabled) ~= "function" or option.disabled() then return end
    if restoring then return option, ownerDB, ownerDB.windowScale, "windowScale" end
    -- WindowOptions builds a fresh options table for this settings action.
    -- Leave the vendor's own settings and late-span restore untouched.
    local apply = option.set
    option.set = function(info, value)
        if self:IsResizing() or Recovery:IsDragging(_G.WorldMapFrame) or API.IsGeometryTransitionActive() then
            return false
        end
        local placement = value ~= ownerDB.windowScale and Recovery:WindowPlacement()
        if placement and placement.db == ownerDB then
            return Recovery:ApplyWindowPlacement(placement, value, apply, info)
        end
        return apply(info, value)
    end
    return option, ownerDB, ownerDB.windowScale, "windowScale"
end

-- OpenMap 0.8.15 resets an unreachable saved title to Blizzard's defaults on
-- a shorter single screen. Supply the saved workspace point to its OnShow
-- when Offhand reopens that map after spanning. A valid vendor save wins.
local pendingReopen

function Provider:CancelWorkspaceReopen()
    pendingReopen = nil
end

local function ReopenPointUnchanged(request)
    local map = request.map
    local p, relative, rp, x, y = map:GetPoint(1)
    if map:GetNumPoints() ~= 1 or not p or (relative and relative ~= UIParent)
        or not Number(x) or not Number(y) then return false end
    local point = request.point
    if not point then
        request.point = {p, relative, rp, x, y}
        return true
    end
    return point[1] == p and point[2] == relative and point[3] == rp and point[4] == x and point[5] == y
end

local function IsPosition(pos)
    return type(pos) == "table" and Number(pos.x) ~= nil and Number(pos.y) ~= nil
end

local function IsValidSize(size)
    return type(size) == "table" and Number(size[1]) ~= nil and Number(size[2]) ~= nil
        and size[1] >= 1 and size[2] >= 1
end

local function IsSavedAnchorOffScreen(win, savedScale, map)
    if type(win) ~= "table" or win[2] ~= "BOTTOMLEFT"
        or (win[1] ~= "TOPLEFT" and win[1] ~= "TOP" and win[1] ~= "TOPRIGHT") then return false end
    local y, scale = Number(win[4]), Number(savedScale)
    if not y or not scale or scale <= 0 then return false end
    local frameScale = map.GetScale and Number(map:GetScale())
    local parentScale = UIParent and UIParent.GetEffectiveScale and Number(UIParent:GetEffectiveScale())
    local effective = map.GetEffectiveScale and Number(map:GetEffectiveScale())
    local uiH = UIParent and UIParent.GetHeight and Number(UIParent:GetHeight())
    if not frameScale or frameScale <= 0 or not parentScale or parentScale <= 0
        or not effective or effective <= 0 or not uiH or uiH <= 0 then return false end
    local top = y * effective / frameScale * scale / parentScale
    return top > uiH + 10 or top < 30
end

-- OpenMap queues ResetWindow during its first Show, before placement can
-- settle. A shorter window can lose the top of a portrait map. Removing aim
-- padding can also leave less than 40 UI units of its title inside the right
-- edge. Only translate a matching workspace save. Never show the map here.
function Provider:PrepareClosedWorkspace(resolve)
    local map = _G.WorldMapFrame
    if not API.IsEnabled() or API.IsLoggingOut() or InCombatLockdown() or API.IsGamepadUIEnabled()
        or not _G.OpenMap or type(resolve) ~= "function"
        or (map and (map:IsForbidden() or map:IsShown() or map:IsMaximized()))
        or API.HasOtherMapPositionOwner("OpenMap") or API.GetMapScaleOwner() then return end
    local snap = namespace.GetWorkspaceSnapshot()
    if not snap or snap.regionId or not Number(snap.width) or snap.width <= 0
        or not Number(snap.height) or snap.height <= 0 or not Number(snap.canvasLeft)
        or not Number(snap.canvasBottom) or not Number(snap.canvasWidth) or not Number(snap.canvasHeight)
        or snap.x < snap.canvasLeft-.5 or snap.x+snap.width > snap.canvasLeft+snap.canvasWidth+.5
        or snap.y > snap.canvasBottom+snap.canvasHeight+.5 or snap.y-snap.height < snap.canvasBottom-.5 then return end
    local metrics = API.GetViewportMetrics()
    if not metrics or not metrics.isSpanned or metrics.workspaceRegions
        or snap.width > metrics.workspaceWidth or snap.height > metrics.workspaceHeight then return end
    local _, db = Contract.GetOpenMapWindowModule()
    if not db or not db.window or not Number(db.windowScale) or db.windowScale ~= snap.windowScale
        or not Contract.CanRestoreSnapshotSize(db, snap) then return end
    local size, win, scale = db.windowSize, db.window, db.windowScale
    if size then
        if not IsValidSize(snap.windowSize) or size[1] ~= snap.windowSize[1]
            or size[2] ~= snap.windowSize[2] then return end
    elseif snap.windowSize then return end
    local dx = win[1] == "TOPLEFT" and 0 or win[1] == "TOP" and snap.width/2
        or win[1] == "TOPRIGHT" and snap.width
    if not dx or win[2] ~= "BOTTOMLEFT" or scale < .5 or scale > 1.6
        or math.abs(win[3]*scale-dx-snap.x) > .5 or math.abs(win[4]*scale-snap.y) > .5 then return end
    -- Use the vendor's actual point at the threshold, since the snapshot
    -- comparison permits half a unit of rounding.
    local uiWidth = UIParent.GetWidth and Number(UIParent:GetWidth())
    if win[4]*scale <= UIParent:GetHeight() + 10
        and (not uiWidth or win[3]*scale-dx <= uiWidth - 40) then return end
    local x, y = resolve(metrics, snap, snap.width, snap.height, false)
    if not Number(x) or not Number(y) or x < metrics.workspaceLeft or y > metrics.workspaceTop
        or x + snap.width > metrics.workspaceRight or y - snap.height < metrics.workspaceBottom then return end
    db.window = {"TOPLEFT", "BOTTOMLEFT", x / scale, y / scale}
end

-- Forever can initially report only a continent. OpenMap chooses its zoom
-- on first open, so let it resolve the player's zone before that decision.
function Provider:NeedsPlayerZone()
    local types = Enum and Enum.UIMapType
    if not types or not types.Continent or not C_Map or not C_Map.GetMapInfo or not C_Map.GetBestMapForUnit
        or API.IsGamepadUIEnabled() or (IsInInstance and IsInInstance()) then return false end
    local module = Contract.GetOpenMapWorldMapModule()
    if not module or not module.enabled or type(module.GetReopenView) ~= "function" then return false end
    local mode = module.GetReopenView()
    if mode ~= "player" and mode ~= "zoom" and mode ~= "inzone" then return false end
    local id = C_Map.GetBestMapForUnit("player")
    if not Finite(id) then return not (issecretvalue and issecretvalue(id)) and id == nil end
    local info = C_Map.GetMapInfo(id)
    if not info then return true end
    local kind = info.mapType
    return Finite(kind) and (kind == types.Continent or kind == types.World or kind == types.Cosmic)
end

function Provider:PrepareWorkspaceReopen(map, saved, resolve, request)
    pendingReopen = nil
    if not API.IsEnabled() or API.IsLoggingOut() or InCombatLockdown() or API.IsGamepadUIEnabled()
        or map:IsForbidden() or map:IsMaximized() or API.HasOtherMapPositionOwner("OpenMap")
        or API.GetMapScaleOwner() then return end
    local metrics = API.GetViewportMetrics()
    if not metrics or not metrics.isSpanned then return end
    if request and (request.left ~= metrics.workspaceLeft or request.right ~= metrics.workspaceRight
        or request.bottom ~= metrics.workspaceBottom or request.top ~= metrics.workspaceTop) then return end
    local _, db = Contract.GetOpenMapWindowModule()
    if not db or (request and request.db ~= db) then return end
    local offscreen = false
    if db.window then
        offscreen = not request and IsSavedAnchorOffScreen(db.window, db.windowScale, map)
        if not offscreen then return end
    end
    local snap = namespace.GetWorkspaceSnapshot and namespace.GetWorkspaceSnapshot()
    local position = IsPosition(snap) and snap or saved
    if type(position) ~= "table" then return end
    local shown = map:IsShown()
    if request and (not shown or not ReopenPointUnchanged(request)) then return end
    if shown then
        if not offscreen and API.IsFrameOnWorkspace(map) then return end
        if IsMouseButtonDown then
            local ok, held = pcall(IsMouseButtonDown, "LeftButton")
            if not ok or held then return end
        end
    end
    local wasReset = not db.window and not db.windowSize and Number(db.windowScale) and math.abs(db.windowScale - 1) < .001
    local sidebar = Contract.GetWindowSidebarWidth(map, db)
    local allowNativeSize = false
    local restoreSize
    if sidebar == nil then
        if not db.windowSize then
            if wasReset and snap and Contract.CanRestoreSnapshotSize(db, snap)
                and IsValidSize(snap.windowSize)
                and (snap.widthRule == "body" or snap.widthRule == "outer")
                and Contract.GetSidebarWidthForRule then
                sidebar = Contract.GetSidebarWidthForRule(map, snap.widthRule)
                if sidebar ~= nil then
                    restoreSize = { snap.windowSize[1], snap.windowSize[2] }
                    allowNativeSize = true
                end
            end
            if sidebar == nil then
                -- Future unreviewed OpenMap versions still allow position and scale
                -- recovery from the saved snapshot using OpenMap's live native size.
                sidebar = 0
                allowNativeSize = true
            end
        else
            -- Canvas opens the map immediately after this call. Give its own
            -- OnShow and deferred pane refit time to settle before seeding a save.
            request = request or {map=map, db=db, saved=position, resolve=resolve, remaining=4,
                left=metrics.workspaceLeft, right=metrics.workspaceRight,
                bottom=metrics.workspaceBottom, top=metrics.workspaceTop}
            if request.remaining > 0 and (not shown or request.point or ReopenPointUnchanged(request)) then
                request.remaining = request.remaining - 1
                pendingReopen = request
                Recovery:ObserveUserDrag(map)
            end
            return
        end
    end
    local option, _, scale = self:ReadScaleOption(allowNativeSize, true)
    if not option then return end
    local frameScale = Number(map:GetScale())
    local parentScale, effective = Number(UIParent:GetEffectiveScale()), Number(map:GetEffectiveScale())
    if not frameScale or frameScale <= 0 or not parentScale or parentScale <= 0 or not effective or effective <= 0 then return end
    if wasReset and snap then
        if Number(snap.windowScale) and snap.windowScale >= .5 and snap.windowScale <= 1.6 then
            scale = snap.windowScale
        end
        if not restoreSize and not allowNativeSize and IsValidSize(snap.windowSize)
            and Contract.CanRestoreSnapshotSize(db, snap) then
            restoreSize = { snap.windowSize[1], snap.windowSize[2] }
        end
    end
    local factor = effective / frameScale * scale / parentScale
    local size = restoreSize or db.windowSize
    local width = Number(size and size[1] + sidebar or map:GetWidth())
    local height = Number(size and size[2] or map:GetHeight())
    if not width or width <= 0 or not height or height <= 0 then return end
    local x, y = resolve(metrics, position, width * factor, height * factor, false)
    if not Number(x) or not Number(y) then return end
    local previous, previousScale, previousSize = db.window, db.windowScale, db.windowSize
    db.window = {"TOPLEFT", "BOTTOMLEFT", x / factor, y / factor}
    if wasReset then
        db.windowScale = scale
        if restoreSize then db.windowSize = restoreSize end
    end
    if shown then
        -- A map already open when the span arrived gets no OnShow. Reapply
        -- through the vendor's validated window option at its current scale.
        local ok = pcall(option.set, {"windowScale"}, scale)
        if not ok then
            db.window, db.windowScale, db.windowSize = previous, previousScale, previousSize
        end
    end
end

function Provider:RetryWorkspaceReopen()
    local request = pendingReopen
    if not request then return end
    pendingReopen = nil
    local map = request.map
    if map ~= _G.WorldMapFrame or not map:IsShown() or map:IsForbidden()
        or API.IsGeometryTransitionActive() then return end
    self:PrepareWorkspaceReopen(map, request.saved, request.resolve, request)
end

-- The expanded map hotkey supports OpenMap's world map on Forever.
function Provider:HandlesExpandedMap()
    return API.IsForeverClient() and Contract.GetOpenMapWorldMapModule() ~= nil
end

-- The vendor can restore both its stitched and ordinary windowed views.
function Provider:CanRecover()
    return Contract.GetOpenMapWindowModule() ~= nil
end

function Provider:Recover(workspace)
    return Recovery:Run(workspace)
end

function Provider:FitCurrentWindow()
    return Recovery:FitCurrentWindow()
end

function Provider:ReportRecoveryFailure(reason)
    Recovery:ReportFailure(reason)
end

-- Both OpenMap corner grips call BeginResize after taking the mouse and
-- EndResize on release, cancellation or hide. They resize with SetSize.
local gripResizing
local function ObserveResizeGrip()
    if gripResizing ~= nil or not API.IsForeverClient() or type(hooksecurefunc) ~= "function" then return end
    local module = Contract.GetOpenMapWorldMapModule()
    if not module or type(module.BeginResize) ~= "function" or type(module.EndResize) ~= "function" then return end
    local start
    hooksecurefunc(module, "BeginResize", function()
        gripResizing = true
        local ok, placement = pcall(Recovery.BeginResize, Recovery)
        start = ok and placement or nil
    end)
    if type(module.FollowResize) == "function" then
        hooksecurefunc(module, "FollowResize", function()
            if start and start.pin then pcall(Recovery.FollowResize, Recovery, start) end
        end)
    end
    hooksecurefunc(module, "EndResize", function()
        local before = start
        gripResizing, start = false, nil
        if before then pcall(Recovery.FinishResize, Recovery, before) end
    end)
    gripResizing = false
end

function Provider:IsResizing()
    ObserveResizeGrip() -- OpenMap's module can initialize after the map observer.
    return gripResizing == true
end

function Provider:IsDragging(map)
    return Recovery:IsDragging(map)
end

function Provider:ObserveUserDrag(map)
    ObserveResizeGrip()
    Recovery:ObserveUserDrag(map)
end

-- In standard UI OpenMap takes over the maximized map while OpenMapAPI exists.
function Provider:HandlesFullscreen()
    return type(_G.OpenMapAPI) == "table"
end

-- A breaking OpenMap update: Offhand stands down its drag sync and recovery
-- helpers and says so once (Forever only).
function Provider:GetContractConflict()
    local contract = Contract.InspectOpenMapContract()
    if contract ~= "ok" and contract ~= "absent" and contract ~= "disabled" then
        return {
            id = "openmap-contract:" .. contract,
            kind = "openmap-contract",
            reason = contract,
        }
    end
end

function Provider:FormatConflict(conflict)
    if conflict.kind ~= "openmap-contract" then return end
    local fmt = API.GetText("COMPAT_CONFLICT_OPENMAP_CONTRACT")
        or "Notice: OpenMap updated to an unsupported contract (%s). Offhand stood down its OpenMap drag sync and recovery helpers."
    return string.format(fmt, conflict.reason)
end

-- With a supported contract OpenMap keeps the World Map in sync with a window
-- mover's writes, so that is no conflict.
function Provider:SyncsWorldMapMover()
    return Contract.InspectOpenMapContract() == "ok"
end

-- The detailed compatibility line's OpenMap part (Forever only).
function Provider:GetOwnerDiagnostics()
    local namespaceTable, data = _G.OpenMap, _G.OpenMapDB
    local version = type(namespaceTable) == "table" and namespaceTable.version
    local db = type(data) == "table" and data.worldmap
    if type(version) ~= "string" or type(db) ~= "table" then return end
    local getCVar = C_CVar and C_CVar.GetCVar or _G.GetCVar
    local cap = tonumber(db.mapFpsCap)
    local current = type(getCVar) == "function" and tonumber(getCVar("maxFPS"))
    local contract = Contract.InspectOpenMapContract()
    return string.format("OpenMap=%s | MapFPSCap=%s | maxFPS=%s | OpenMapWindow=%s | OpenMapContract=%s",
        version, cap or "unavailable", current or "unavailable",
        type(db.window) == "table" and "saved" or "none", contract)
        .. (contract == "ok" and (" | width=" .. Contract.GetSizingStatus(db)
            .. " | API=1." .. tostring(_G.OpenMapAPI.version)) or "")
end
