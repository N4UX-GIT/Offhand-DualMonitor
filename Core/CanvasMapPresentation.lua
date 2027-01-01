-- Shared World Map presentation, scaling, refocusing, and compatibility recovery.
local _, Offhand = ...
local Map = {}
Offhand.CanvasMapPresentation = Map
local Compatibility = Offhand.CanvasCompatibility
local HasWorldMapConfigurationOwner = Compatibility.HasWorldMapConfigurationOwner
local ShouldYieldFrameToExternalOwner = Compatibility.ShouldYieldFrameToExternalOwner
local GetWorldMapExternalOwner = Compatibility.GetWorldMapExternalOwner
local IsExternallyPositionedWorldMap = Compatibility.IsExternallyPositionedWorldMap
local ShouldYieldWorldMap = Compatibility.ShouldYieldWorldMap
local IsPanelEvicting = Offhand.CanvasFrameState.IsEvicting

function Map.IsNativeGamepadOwned(Canvas)
    return Offhand.isForever and Canvas.CanManagePanelsFromAddon
        and not Canvas.CanManagePanelsFromAddon() or false
end

-- Forever can switch to native Gamepad UI in the same session. Leave the
-- shared fader under Blizzard ownership even while keyboard UI is active.
local function RemoveMovementFade(map)
    if not Offhand.isForever and PlayerMovementFrameFader and PlayerMovementFrameFader.RemoveFrame then
        pcall(PlayerMovementFrameFader.RemoveFrame, map)
    end
end

local function RestoreMovementFade(map)
    if not Offhand.isForever and PlayerMovementFrameFader and PlayerMovementFrameFader.AddDeferredFrame then
        pcall(PlayerMovementFrameFader.AddDeferredFrame, map, .5, 1.0, .5,
            function() return not map:IsMaximized() end)
    end
end

-- TBC's native scroll controller returns physical cursor pixels, then compares
-- them with canvas-local bounds. Offhand's window scaling requires conversion
-- at that boundary. Keep this isolated from Retail/Forever and custom handlers.
local tbcCursorAdapters = setmetatable({}, { __mode = "k" })
function Map.InstallTBCCursorAdapter(map)
    local toc = tonumber(Offhand.tocVersion) or 0
    if Offhand.isForever or toc < 20500 or toc >= 20600
        or not map or not map.ScrollContainer
        or not Offhand.db or not Offhand.db.enabled
        or HasWorldMapConfigurationOwner() or ShouldYieldWorldMap(map)
        or (InCombatLockdown and InCombatLockdown()) then return false end
    local scroll = map.ScrollContainer
    local native = MapCanvasScrollControllerMixin and MapCanvasScrollControllerMixin.GetCursorPosition
    if type(native) ~= "function" or scroll.GetCursorPosition ~= native
        or type(scroll.GetEffectiveScale) ~= "function" or tbcCursorAdapters[scroll] then return false end
    local function GetScaledCursor(self)
        local x, y = native(self)
        if not Offhand.db or not Offhand.db.enabled or HasWorldMapConfigurationOwner()
            or ShouldYieldWorldMap(map) then return x, y end
        local scale = self:GetEffectiveScale()
        if type(scale) ~= "number" or scale ~= scale or scale <= 0 or scale >= math.huge then return x, y end
        return x / scale, y / scale
    end
    tbcCursorAdapters[scroll] = GetScaledCursor
    scroll.GetCursorPosition = GetScaledCursor
    return true
end

-- A live span changes UIParent's effective scale. Give the configuration
-- owner its existing font callback, then try an independent label provider
-- if that owner did not handle the refresh.
function Map.InstallFonts(Canvas, services)
    function Canvas:RefreshExternalMapCoordinateFonts()
        local bridges, map = Offhand.Bridges, _G.WorldMapFrame
        if InCombatLockdown() or not bridges or not map then return 0 end
        local owner = bridges:FirstRoleOwner("map.configurationOwner")
        local refreshed = owner and bridges:CallMap(owner, "RefreshCoordinateFonts", map)
        if type(refreshed) ~= "number" then
            local fonts = bridges:FirstRoleOwner("map.coordinateFonts")
            if not fonts or fonts == owner then return 0 end
            refreshed = bridges:CallMap(fonts, "RefreshCoordinateFonts", map)
            if type(refreshed) ~= "number" then return 0 end
        end
        self._lastExternalCoordinateFontRefreshCount = refreshed
        return refreshed
    end
end

function Map.InstallBehavior(Canvas, services)
    local IsFrameOnWorkspace = services.IsFrameOnWorkspace
    local RegisterSpecialFrame = services.RegisterSpecialFrame
    local UnregisterSpecialFrame = services.UnregisterSpecialFrame
    local EvictWorkspacePanelSlot = services.EvictWorkspacePanelSlot
    local function CanProtect(self, map)
        if not Compatibility.SupportsExternalWorldMapEscapeProtection(map)
            or not map.IsShown or not map:IsShown() then return false end
        if Offhand.isForever and (Map.IsNativeGamepadOwned(self) or InCombatLockdown()
            or (map.IsMaximized and map:IsMaximized())) then return false end
        local state = Offhand.CanvasFrameState.GetForeverWorldMapState(map)
        local bridges = Offhand.Bridges
        if Offhand.isForever and bridges and bridges:CallMap(GetWorldMapExternalOwner(), "IsWindowHeld") then
            return false, true -- a native hide/show to release the slot would interrupt the dock
        end
        if Offhand._openPanelsCapturedForTransition or Offhand._displayGeometryTransitionActive then
            return false, true
        end
        if state and bridges and ((state.externalLeftHeld and bridges.IsExternallyMoving(map))
            or (state.externalResizeHeld and bridges.HasExternalMoverMark(map) and bridges:HasRole("map.scaleOwner"))
            or (Offhand.isForever and (bridges:CallMap(GetWorldMapExternalOwner(), "IsResizing")
                or bridges:CallMap(GetWorldMapExternalOwner(), "IsDragging", map)))) then
            -- Eviction hides the map. The owner would lose the mouse and
            -- could commit an intermediate size in its grip's OnHide.
            return false, true
        end
        return true
    end

    -- The free window may still be on Mainhand. Release only its Blizzard
    -- slot before the workspace hold, without saving the free geometry.
    function Canvas:PrepareExternalMapDock(map)
        if not CanProtect(self, map) or IsPanelEvicting(map) then return false end
        local lifecycle = Offhand.CanvasPanelLifecycle
        if lifecycle.OccupiesPanelSlot(map) then
            if not EvictWorkspacePanelSlot(map) or lifecycle.OccupiesPanelSlot(map) then return false end
            if not CanProtect(self, map) then return false end
        end
        return true
    end

    -- A docked map cannot safely be hidden and shown to release a slot.
    -- Commit only the Escape policy and the verified open workspace state.
    function Canvas:ConfirmExternalMapDock(map)
        if map:IsShown() and not InCombatLockdown() and IsFrameOnWorkspace(map) then
            self:SetWorkspacePanelOpen(map, true)
            UnregisterSpecialFrame("WorldMapFrame")
        end
    end

    function Canvas:PreserveExternalWorldMapOpenState(map)
        local allowed, deferred = CanProtect(self, map)
        if not allowed then return false, deferred end
        local ok, workspace = pcall(IsFrameOnWorkspace, map)
        if not ok then return false end
        if not workspace then
            local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
            if metrics and metrics.isSpanned then
                self:SetWorkspacePanelOpen(map, false)
            end
            RegisterSpecialFrame("WorldMapFrame")
            return false
        end
        self:SetWorkspacePanelOpen(map, true)
        if Offhand.db and Offhand.db.persistentWorkspacePanels ~= false then
            RemoveMovementFade(map)
            -- Keep Offhand's Escape and simultaneous-panel behavior, but let
            -- the external addon's OnShow/layout hooks remain the geometry writer.
            UnregisterSpecialFrame("WorldMapFrame")
            EvictWorkspacePanelSlot(map)
        else
            RegisterSpecialFrame("WorldMapFrame")
        end
        return true
    end

    function Canvas:UpdateMapMovementBehavior()
        local map = WorldMapFrame
        if not map then return end
        if ShouldYieldWorldMap(map) then return end
        -- Forever routes map-pin mouse actions through restricted Blizzard code.
        -- Do not change the native map event registration on that client; even an
        -- unrelated movement-event mutation can taint the shared map frame before
        -- a player shift-clicks a pin.
        if Offhand.isForever then return end

        if Offhand.db and Offhand.db.enabled and Offhand.db.preventMapCloseOnMove then
            pcall(function() map:UnregisterEvent("PLAYER_STARTED_MOVING") end)
        else
            pcall(function() map:RegisterEvent("PLAYER_STARTED_MOVING") end)
        end
    end

    local function GetDisplayablePlayerMapID()
        if MapUtil and type(MapUtil.GetDisplayableMapForPlayer) == "function" then
            local mapID = MapUtil.GetDisplayableMapForPlayer()
            if mapID then return mapID end
        end
        if C_Map and type(C_Map.GetBestMapForUnit) == "function" then
            return C_Map.GetBestMapForUnit("player")
        end
    end

    function Canvas:RefocusPersistentWorldMap()
        -- SetMapID/ResetZoom can rebuild native pin pools and enter protected
        -- mouse-input setup. Forever content refresh must stay Blizzard-owned,
        -- including keyboard mode; deferring addon calls does not untaint them.
        if Offhand.isForever then return false end
        local map = _G.WorldMapFrame
        -- A yielding map owner owns geometry, not content. Other clients retain refocusing
        -- while the persistent frame stays open, without applying geometry here.
        if InCombatLockdown() or not map or not map.IsShown or not map:IsShown()
            or IsExternallyPositionedWorldMap(map) or not Offhand.db or not Offhand.db.enabled
            or Offhand.db.persistentWorkspacePanels == false then
            return false
        end

        local workspacePosition = Offhand.db.savedWorkspacePositions
            and Offhand.db.savedWorkspacePositions.WorldMapFrame
        if not workspacePosition and not IsFrameOnWorkspace(map) then return false end

        local mapID = GetDisplayablePlayerMapID()
        if mapID and type(map.SetMapID) == "function" then
            local currentMapID = type(map.GetMapID) == "function" and map:GetMapID() or nil
            if currentMapID ~= mapID then
                -- Blizzard performs this same SetMapID/ResetZoom sequence from the
                -- native OnShow path. A persistent workspace map never receives a
                -- new OnShow when zoning, so reproduce only that missing refresh.
                map:SetMapID(mapID)
                if type(map.ResetZoom) == "function" then map:ResetZoom() end
                return true
            end
            return false
        end

        -- Original clients pre-dating MapCanvas expose only the legacy global.
        if type(SetMapToCurrentZone) == "function" then
            SetMapToCurrentZone()
            return true
        end
        return false
    end

    -- The player zone and the map being browsed are independent. Carry the
    -- former through a port, even when the loading events are not paired.
    local previousZone, previousArea, loading
    local pending, lastFollow
    local function ReadMapID(id)
        if issecretvalue and issecretvalue(id) then return end
        if type(id) == "number" and id > 0 and id < math.huge then return id end
    end

    local function PlayerArea()
        if not IsInInstance then return end
        local inside, kind = IsInInstance()
        if issecretvalue and (issecretvalue(inside) or issecretvalue(kind)) then return end
        if inside == false then return "world" end
        if inside and kind == "pvp" then return "pvp" end
    end

    local function MapBlocker(map)
        if not Offhand.db or not Offhand.db.enabled then return "disabled" end
        if Offhand.db.persistentWorkspacePanels == false then return "nonpersistent" end
        if GetWorldMapExternalOwner() then return "owner" end
        if Offhand.Bridges and Offhand.Bridges:HasRole("map.cameraOwner") then return "camera" end
        if Compatibility.GetWorldMapFadeAddon and Compatibility.GetWorldMapFadeAddon() then return "fade" end
        if Map.IsNativeGamepadOwned(Canvas) then return "gamepad" end
        if not map or map:IsForbidden() then return "unavailable" end
        if not map:IsShown() then return "closed" end
        if map:IsMaximized() then return "maximized" end
    end

    local function SampleZone(job)
        local current = ReadMapID(C_Map.GetBestMapForUnit("player"))
        local area = PlayerArea()
        job.current, job.area = current, area
        local crossing = area and job.from and area ~= job.from
        if not job.old or not job.from then return "baseline", not current or not area end
        if not job.port and not crossing and current == job.old then return "same-zone", job.samples < 2 end

        -- Only the same open, windowed workspace map may follow. An explicit
        -- close, manual selection or another owner cancels the whole request.
        local map = WorldMapFrame
        local blocker = MapBlocker(map)
        if blocker then return blocker end
        job.displayed = ReadMapID(map:GetMapID())
        if job.displayed and job.displayed ~= job.old then
            if job.displayed ~= current then return "browsing" end
            return job.requests > 0 and "confirmed" or "already-current"
        end
        if not current or not area or current == job.old or (job.port and not crossing) then
            return "waiting-zone", true
        end
        if not crossing and area ~= "world" then return "same-instance" end
        if job.target and current ~= job.target then return "destination-changed" end
        job.target = current
        local metrics = Offhand.Viewport and Offhand.Viewport:GetMetrics()
        if not metrics then return "waiting-viewport", crossing end
        if not metrics.isSpanned then return "unspanned" end
        if not job.displayed or not map:IsVisible() or not IsFrameOnWorkspace(map) then
            return "waiting-layout", crossing
        end
        if job.requests >= 2 then return "unchanged" end
        -- Let Blizzard process WORLD_MAP_OPEN and rebuild its own quest pins.
        -- Read back on a later tick before considering one retry on a port.
        job.requests = job.requests + 1
        if not pcall(C_Map.OpenWorldMap, current) then return "request-error" end
        if ReadMapID(map:GetMapID()) == current then
            job.displayed = current
            return "confirmed"
        end
        return "unchanged", crossing
    end

    -- Init restores layout and persistent windows at 0.5s. Check after
    -- that pass, then allow late instance, map and visibility data to settle.
    local delays = {0.75, 0.75, 1.5, 2, 3}
    local function QueueSample(job)
        if job.timer or InCombatLockdown() then return end
        local function Sample()
            if pending ~= job or job.timer ~= Sample or Offhand._loggingOut then return end
            job.timer = nil
            if InCombatLockdown() then return end
            job.samples = job.samples + 1
            local result, retry = SampleZone(job)
            job.result = result
            if retry and job.samples < #delays then
                QueueSample(job)
                return
            end
            pending = nil
            -- A new instance type with the original zone ID is a mixed
            -- reading. Keep the known pair for a later real zone event.
            if result == "waiting-zone" then job.result = "zone-timeout" end
            if job.current and job.area and (job.current ~= job.old or not job.from) then
                previousZone, previousArea = job.current, job.area
            elseif job.port and not job.area then
                previousZone, previousArea = nil, nil
            end
            if job.port or job.area ~= job.from or job.requests > 0 then lastFollow = job end
        end
        job.timer = Sample
        C_Timer.After(delays[job.samples + 1], Sample)
    end

    local function RequestForeverZone(port)
        if not (C_Timer and C_Timer.After and C_Map and C_Map.GetBestMapForUnit and C_Map.OpenWorldMap)
            or loading or Offhand._loggingOut then return end
        if not pending then
            pending = {old = previousZone, from = previousArea, samples = 0, requests = 0}
        end
        if port then pending.port = true end
        QueueSample(pending)
    end

    function Canvas:DescribeForeverMapFollow()
        local job = pending
        if not job or (not job.port and job.requests == 0 and job.from == job.area) then job = lastFollow end
        if not job then return "baseline=" .. (previousArea or "?") .. "/" .. (previousZone or "?") end
        return string.format("%s %s/%s -> %s/%s | displayed=%s | samples=%d | requests=%d | result=%s",
            job.port and "entry" or "zone", job.from or "?", job.old or "?", job.area or "?",
            job.current or "?", job.displayed or "?", job.samples, job.requests, job.result or "pending")
    end

    function Canvas:ResetForeverMapZone(inWorld, event)
        if event == "PLAYER_LOGOUT" then
            previousZone, previousArea, pending, lastFollow, loading = nil, nil, nil, nil, true
            return
        elseif event == "PLAYER_LEAVING_WORLD" then
            -- Never carry an unfinished transfer across a second departure.
            if pending and pending.port then
                previousZone, previousArea = pending.current, pending.area
            end
            pending, loading = nil, true
            return
        elseif event == "PLAYER_ENTERING_WORLD" then
            loading = false
        end
        if not inWorld then
            if pending then pending.timer = nil end -- resume after combat
            return
        end
        if loading or not (C_Map and C_Map.GetBestMapForUnit) then return end
        if not previousZone and not InCombatLockdown() and not pending then
            previousZone, previousArea = ReadMapID(C_Map.GetBestMapForUnit("player")), PlayerArea()
            if previousZone and previousArea then return end
        end
        if pending or not previousZone or not previousArea or event == "PLAYER_ENTERING_WORLD" then
            RequestForeverZone(event == "PLAYER_ENTERING_WORLD" and previousZone ~= nil)
        end
    end

    function Canvas:RequestPersistentWorldMapRefocus(zoneChanged)
        if Offhand.isForever then
            if zoneChanged then RequestForeverZone() end
            return
        end
        if not C_Timer or not C_Timer.After then return end
        self._mapZoneRefocusGeneration = (self._mapZoneRefocusGeneration or 0) + 1
        local generation = self._mapZoneRefocusGeneration
        C_Timer.After(0.5, function()
            if generation ~= Canvas._mapZoneRefocusGeneration then return end
            local function Apply()
                if InCombatLockdown() then return end
                Canvas:RefocusPersistentWorldMap()
            end
            if InCombatLockdown() and Offhand.RunOrQueueCombat then
                Offhand:RunOrQueueCombat(Apply)
            else
                Apply()
            end
        end)
    end
end

function Map.FitWindow(map, m, isWorkspaceMap)
    if Offhand.Bridges and Offhand.Bridges:HasRole("map.scaleOwner") then return end
    local preference = Offhand.db[isWorkspaceMap and "workspaceMapScale" or "mainMapScale"]
    local availableWidth = (isWorkspaceMap and m.workspaceWidth or m.gameWidth) - 24
    local availableHeight = (isWorkspaceMap and m.workspaceHeight or m.gameHeight) - 24
    local width, height = map:GetWidth(), map:GetHeight()
    -- On Forever the hidden XML frame can still have its startup dimensions.
    -- Fit the size Blizzard will use on first open while scale is writable.
    if Offhand.isForever and isWorkspaceMap and Offhand.db.keepMapToggleOpen
        and map == _G.WorldMapFrame and map.IsShown and not map:IsShown()
        and map.ShouldBeMinimized and map:ShouldBeMinimized()
        and map.ShouldShowQuestLogPanel and type(map.minimizedWidth) == "number"
        and type(map.minimizedHeight) == "number" and type(map.questLogWidth) == "number" then
        width = map.minimizedWidth + (map:ShouldShowQuestLogPanel() and map.questLogWidth or 0)
        height = map.minimizedHeight
    end
    local currentScale = map:GetScale()
    local effectiveScale, parentScale = map:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if issecretvalue and (issecretvalue(width) or issecretvalue(height)
        or issecretvalue(currentScale) or issecretvalue(effectiveScale) or issecretvalue(parentScale)) then return end

    local nativeWorkspaceScale
    local inherited = currentScale > 0 and effectiveScale > 0 and parentScale > 0
        and effectiveScale / currentScale / parentScale
    local fit
    if inherited and width and height and width > 0 and height > 0 and availableWidth > 0 and availableHeight > 0 then
        fit = math.min(availableWidth / width / inherited, availableHeight / height / inherited)
    end
    local desiredScale = tonumber(preference)
    if not desiredScale or not (desiredScale > 0 and desiredScale < math.huge) then
        if isWorkspaceMap or preference == "AUTO" then
            local baseWidth = width and width > 0 and width or 610
            desiredScale = math.min(3.00, fit or math.max(.50, availableWidth / baseWidth))
            if isWorkspaceMap and Offhand.WorkspaceScale then
                nativeWorkspaceScale = desiredScale
                desiredScale = desiredScale * Offhand.WorkspaceScale:GetMultiplier(m)
            end
        else
            desiredScale = 1
        end
    end
    if fit then desiredScale = math.min(desiredScale, fit) end
    -- Apply the final scale before the native panel transaction can observe
    -- the map. A wide, short workspace can need a much smaller height fit.
    if math.abs(desiredScale - currentScale) > .00001 then map:SetScale(desiredScale) end
    if Offhand.WorkspaceScale then
        Offhand.WorkspaceScale:RememberMap(map, nativeWorkspaceScale or desiredScale, desiredScale, currentScale)
    end
end

function Map.InstallConfiguration(Canvas, services)
    local IsWorldMapMaximized = services.IsWorldMapMaximized
    local IsFrameOnWorkspace = services.IsFrameOnWorkspace
    local WithWorkspace = services.WithWorkspace
    local OnPanelDragStop = services.OnPanelDragStop
    local RestoreWorkspacePosition = services.RestoreWorkspacePosition
    local RegisterSpecialFrame = services.RegisterSpecialFrame
    local UnregisterSpecialFrame = services.UnregisterSpecialFrame
    local EvictWorkspacePanelSlot = services.EvictWorkspacePanelSlot
    local questAreaRefreshPending = false
    local observedMapHandle
    local function ObserveExternalMapDrag(map)
        local name = Offhand.Bridges and Offhand.Bridges:FirstRoleOwner("map.dragHandle")
        local title = name and _G[name]
        if not title or title == observedMapHandle then return end
        observedMapHandle = title
        local startLeft, startTop
        local function CanSaveDrop()
            if InCombatLockdown() or not Offhand.db or not Offhand.db.enabled
                or IsWorldMapMaximized(map) or ShouldYieldWorldMap(map) then return false end
            local metrics = Offhand.Viewport:GetMetrics()
            return metrics and metrics.isSpanned
        end
        title:HookScript("OnDragStart", function()
            startLeft, startTop = nil, nil
            if CanSaveDrop() then startLeft, startTop = map:GetLeft(), map:GetTop() end
        end)
        title:HookScript("OnDragStop", function()
            local left, top = startLeft, startTop
            startLeft, startTop = nil, nil
            if not left or not top or not CanSaveDrop() then return end
            if left == map:GetLeft() and top == map:GetTop() then return end
            if Offhand.WorkspaceBehavior and Offhand.WorkspaceBehavior:IsFrameLocked(map) then
                RestoreWorkspacePosition(map)
                return
            end
            -- The map owner has stopped its drag and saved its own preference.
            OnPanelDragStop(map, true)
        end)
    end
    function Canvas:RefreshWrathQuestArea(map)
        local blob = _G.WorldMapBlobFrame
        if not Offhand.isLegacyWrath or questAreaRefreshPending or not blob or not blob:IsVisible()
            or not blob.DrawQuestBlob or not _G.WorldMapBlobFrame_CalculateHitTranslations then return end
        questAreaRefreshPending = true
        -- Wrath caches the polygon at draw time. Panel placement can change
        -- both the anchor and scale after the client's map-show or drop handler.
        C_Timer.After(0, function()
            questAreaRefreshPending = false
            if not Offhand.db or not Offhand.db.enabled or not blob:IsVisible() or InCombatLockdown()
                or HasWorldMapConfigurationOwner() or ShouldYieldWorldMap(map) then return end
            WorldMapBlobFrame_CalculateHitTranslations()
            local state = _G.WORLDMAP_SETTINGS
            if state and state.selectedQuestId and state.selectedQuest and not state.selectedQuest.completed then
                blob:DrawQuestBlob(state.selectedQuestId, false)
                blob:DrawQuestBlob(state.selectedQuestId, true)
            end
        end)
    end
    local function AdjustWorldMapScale(map, delta)
        if ShouldYieldWorldMap(map) then return false end
        if IsWorldMapMaximized(map) then return false end
        if InCombatLockdown() or not IsControlKeyDown() then return false end
        if not Offhand.db or not Offhand.db.enabled or not map then return false end
        local current = map:GetScale() or 1.0
        local newScale
        if delta > 0 then
            newScale = math.min(3.00, current + 0.05)
        else
            newScale = math.max(0.40, current - 0.05)
        end
        newScale = math.floor(newScale * 100 + 0.5) / 100

        if IsFrameOnWorkspace(map) then
            Offhand.db.workspaceMapScale = newScale
            Canvas:ConfigureWorldMap()
            OnPanelDragStop(map)
        else
            Offhand.db.mainMapScale = newScale
            map:SetScale(newScale)
            OnPanelDragStop(map)
        end

        if UIErrorsFrame and UIErrorsFrame.AddMessage then
            UIErrorsFrame:AddMessage(string.format("World Map Scale: %d%%", math.floor(newScale * 100 + 0.5)), 1.0, 0.82, 0.0, 1.0, 1.2)
        end
        return true
    end

    function Canvas:ConfigureWorldMap(destination, dropMetrics)
        if Offhand.Bridges then Offhand.Bridges:Refresh("map") end
        -- Canvas scale/fader/settlement belongs to keyboard workspace mode.
        -- The Gamepad adapter is the sole root-position writer in native UI.
        if Map.IsNativeGamepadOwned(self) then return end
        local map = WorldMapFrame
        if Offhand.CanvasPanelLifecycle and Offhand.CanvasPanelLifecycle.UpdateTBCWorkspacePanelSlots then
            Offhand.CanvasPanelLifecycle.UpdateTBCWorkspacePanelSlots()
        end
        if InCombatLockdown() or not map or HasWorldMapConfigurationOwner() or not Offhand.db or not Offhand.db.enabled then return end
        -- The fullscreen layout has its own fit on Forever. Keep windowed
        -- scale, UIPanel registration and saved geometry out of it.
        if IsWorldMapMaximized(map) then return end
        if ShouldYieldWorldMap(map) then
            self:RepairYieldedWorldMapAnchor(map)
            return
        end

        local m = dropMetrics or (Offhand.Viewport and WithWorkspace(Offhand.Viewport:GetMetrics()))
        if not dropMetrics and Offhand.WorkspaceRegions then
            local saved=Offhand.db.savedWorkspacePositions and Offhand.db.savedWorkspacePositions.WorldMapFrame
            m=Offhand.WorkspaceRegions:ForFrame(m,map,saved)
        end
        if not m or not m.isSpanned then return end

        Map.InstallTBCCursorAdapter(map)
        if Offhand.isLegacyWrath then ObserveExternalMapDrag(map) end

        -- Enable proper parent scaling so the map scales consistently with UIParent
        if not Offhand.isForever and map.SetIgnoreParentScale then
            pcall(function() map:SetIgnoreParentScale(false) end)
        end

        -- Keep the user's normal map in the movable windowed presentation. The
        -- maximized state returned above remains fully native until the player
        -- explicitly minimizes it again.
        if not Offhand.isForever then
            pcall(function()
                if type(GetCVar("miniWorldMap")) == "string" and GetCVar("miniWorldMap") ~= "1" then
                    SetCVar("miniWorldMap", "1")
                end
            end)
        end

        if not Offhand.isForever and not map._OffhandWindowedHook and hooksecurefunc then
            map._OffhandWindowedHook = true
            local function ScheduleWindowed()
                if map._OffhandWindowedPending or not C_Timer then return end
                map._OffhandWindowedPending = true
                C_Timer.After(0, function()
                    map._OffhandWindowedPending = nil
                    local function ApplyWindowed()
                        if not Offhand.db or not Offhand.db.enabled or HasWorldMapConfigurationOwner() then return end
                        if map.IsShown and map:IsShown() then
                            Canvas:ConfigureWorldMap()
                            RestoreWorkspacePosition(map)
                        end
                    end
                    if InCombatLockdown() then
                        if Offhand.RunOrQueueCombat then Offhand:RunOrQueueCombat(ApplyWindowed) end
                    else ApplyWindowed() end
                end)
            end
            if map.Maximize then hooksecurefunc(map, "Maximize", ScheduleWindowed) end
            if map.Minimize then hooksecurefunc(map, "Minimize", ScheduleWindowed) end
            if map.HookScript then map:HookScript("OnShow", ScheduleWindowed) end
        end

        -- Hook Blizzard's built-in title button drag handlers
        if not Offhand.isForever and WorldMapTitleButton and not WorldMapTitleButton._OffhandHooked then
            WorldMapTitleButton._OffhandHooked = true
            WorldMapTitleButton:RegisterForDrag("LeftButton")
            WorldMapTitleButton:HookScript("OnDragStart", function(self)
                if InCombatLockdown() or not Offhand.db.enabled
                    or ShouldYieldFrameToExternalOwner(map) then return end
                map._OffhandDragging = true
            end)
            WorldMapTitleButton:HookScript("OnDragStop", function(self)
                OnPanelDragStop(map)
            end)
        end
        if not Offhand.isForever and WorldMapTitleButton_OnDragStop and not Canvas._titleButtonHooked then
            Canvas._titleButtonHooked = true
            hooksecurefunc("WorldMapTitleButton_OnDragStop", function()
                OnPanelDragStop(map)
            end)
        end

        -- Interactive Ctrl + MouseWheel scaling is deliberately unavailable on
        -- Forever. Even an addon-owned control that writes the native map can
        -- contaminate MapCanvas's later protected pin-acquisition path.
        local function OnMapMouseWheel(self, delta)
            AdjustWorldMapScale(map, delta)
        end

        if not Offhand.isForever and not map._OffhandWheelHooked then
            map._OffhandWheelHooked = true
            if map.EnableMouseWheel then map:EnableMouseWheel(true) end
            if map.HookScript then map:HookScript("OnMouseWheel", OnMapMouseWheel) end
        end
        if not Offhand.isForever and WorldMapTitleButton and not WorldMapTitleButton._OffhandWheelHooked then
            WorldMapTitleButton._OffhandWheelHooked = true
            if WorldMapTitleButton.EnableMouseWheel then WorldMapTitleButton:EnableMouseWheel(true) end
            if WorldMapTitleButton.HookScript then WorldMapTitleButton:HookScript("OnMouseWheel", OnMapMouseWheel) end
        end

        -- If map is on the workspace, apply preferred or auto-fit scale
        local pos = Offhand.db.savedWorkspacePositions and Offhand.db.savedWorkspacePositions["WorldMapFrame"]
        local isWorkspaceMap = destination == "WORKSPACE" or (destination ~= "MAINHAND" and (pos or
            (not (Offhand.db.savedMainPositions and Offhand.db.savedMainPositions.WorldMapFrame) and IsFrameOnWorkspace(map))))
        local zones = Offhand.WorkspaceZones
        local zoned = destination ~= "MAINHAND" and zones and zones:Restore(map, "WorldMapFrame", m)
        isWorkspaceMap = zoned or isWorkspaceMap
        if not zoned then Map.FitWindow(map, m, isWorkspaceMap) end
        self:RefreshWrathQuestArea(map)

        if isWorkspaceMap then
            RemoveMovementFade(map)
            if Offhand.db.persistentWorkspacePanels ~= false then
                UnregisterSpecialFrame("WorldMapFrame")
                EvictWorkspacePanelSlot(map)
            end
        else
            RestoreMovementFade(map)
            RegisterSpecialFrame("WorldMapFrame")
        end

        if not Offhand.isForever and not map._OffhandPersistenceHooked and map.HookScript then
            map._OffhandPersistenceHooked = true
            map:HookScript("OnShow", function(self)
                local isWs = (Offhand.db and Offhand.db.savedWorkspacePositions and Offhand.db.savedWorkspacePositions["WorldMapFrame"]) or IsFrameOnWorkspace(self)
                if isWs and (Offhand.db and Offhand.db.persistentWorkspacePanels ~= false) then
                    UnregisterSpecialFrame("WorldMapFrame")
                    if not IsPanelEvicting(self) and C_Timer and C_Timer.After then
                        C_Timer.After(0, function()
                            local saved = Offhand.db and Offhand.db.savedWorkspacePositions
                                and Offhand.db.savedWorkspacePositions["WorldMapFrame"]
                            if saved and self.IsShown and self:IsShown() then
                                RestoreWorkspacePosition(self)
                                Canvas:RepairShownWorkspacePanels(self)
                            end
                        end)
                    end
                else
                    RegisterSpecialFrame("WorldMapFrame")
                end
            end)
            map:HookScript("OnHide", function(self)
                if IsPanelEvicting(self) or not C_Timer or not C_Timer.After then return end
                C_Timer.After(0, function()
                    Canvas:RepairShownWorkspacePanels(self)
                end)
            end)
        end
    end
end

function Map.InstallBootstrap(Canvas, services)
    local IsWorldMapMaximized = services.IsWorldMapMaximized
    local WithWorkspace = services.WithWorkspace
    -- Only for an owner whose map.owner entry sets bootstrapsAnchor.
    local function OwnerBootstrapsAnchor()
        local facts = Compatibility.GetWorldMapOwnerFacts(GetWorldMapExternalOwner())
        return facts ~= nil and facts.bootstrapsAnchor == true
    end
    function Canvas:RepairYieldedWorldMapAnchor(frame, metrics)
        if not frame or not OwnerBootstrapsAnchor()
            or IsWorldMapMaximized(frame)
            or (InCombatLockdown and InCombatLockdown())
            or not Offhand.db or not Offhand.db.enabled
            or not frame.IsShown or not frame:IsShown() then return false end
        if frame.IsForbidden then
            local inspected, forbidden = pcall(frame.IsForbidden, frame)
            if not inspected or forbidden then return false end
        end

        local workspacePosition = Offhand.db.savedWorkspacePositions
            and Offhand.db.savedWorkspacePositions.WorldMapFrame
        if workspacePosition and Offhand.db.persistentWorkspacePanels ~= false then
            RemoveMovementFade(frame)
        end

        local inspected, left, top = pcall(function()
            return frame:GetLeft(), frame:GetTop()
        end)
        if not inspected or left or top then return false end

        metrics = metrics or (Offhand.Viewport and Offhand.Viewport.GetMetrics
            and WithWorkspace(Offhand.Viewport:GetMetrics()))
        if not metrics or not metrics.isSpanned or not UIParent then return false end
        if Offhand.WorkspaceRegions then metrics=Offhand.WorkspaceRegions:ForFrame(metrics,frame,workspacePosition) end

        local mainPosition = Offhand.db.savedMainPositions
            and Offhand.db.savedMainPositions.WorldMapFrame
        local target = workspacePosition and {
            left = metrics.workspaceLeft, right = metrics.workspaceRight,
            bottom = metrics.workspaceBottom, top = metrics.workspaceTop,
        } or {
            left = metrics.gameLeft, right = metrics.gameRight,
            bottom = metrics.gameBottom, top = metrics.gameTop,
        }
        local position = workspacePosition or mainPosition
        local parentScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
        local frameScale = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or parentScale
        if parentScale <= 0 or frameScale <= 0 then return false end
        local scaleFactor = frameScale / parentScale
        local width = ((frame.GetWidth and frame:GetWidth()) or 702) * scaleFactor
        local height = ((frame.GetHeight and frame:GetHeight()) or 534) * scaleFactor
        if width <= 0 then width = 702 * scaleFactor end
        if height <= 0 then height = 534 * scaleFactor end

        local inset = 12
        local minX = target.left + inset
        local maxX = math.max(minX, target.right - width - inset)
        local minY = target.bottom + height + inset
        local maxY = math.max(minY, target.top - inset)
        local targetX = position and tonumber(position.x)
            or target.left + (target.right - target.left - width) / 2
        local targetY = position and tonumber(position.y)
            or target.bottom + (target.top - target.bottom + height) / 2

        if workspacePosition then
            local savedWidth = tonumber(workspacePosition.canvasWidth)
            local savedLeft = tonumber(workspacePosition.canvasLeft) or 0
            if savedWidth and savedWidth > 0 and metrics.workspaceWidth > 0 then
                targetX = metrics.workspaceLeft
                    + (targetX - savedLeft) * metrics.workspaceWidth / savedWidth
            end
            local savedHeight = tonumber(workspacePosition.canvasHeight)
            local savedBottom = tonumber(workspacePosition.canvasBottom) or 0
            if savedHeight and savedHeight > 0 and metrics.workspaceHeight > 0 then
                targetY = metrics.workspaceBottom
                    + (targetY - savedBottom) * metrics.workspaceHeight / savedHeight
            end
        end

        targetX = math.max(minX, math.min(targetX, maxX))
        targetY = math.max(minY, math.min(targetY, maxY))
        local pointFactor = parentScale / frameScale
        local anchored = pcall(function()
            if frame.SetClampedToScreen then frame:SetClampedToScreen(false) end
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT",
                targetX * pointFactor, targetY * pointFactor)
        end)
        if not anchored then return false end

        -- The first MapCanvas layout can finish before the bootstrap anchor exists,
        -- leaving its scroll child sized for a zero/old rectangle. Re-run only the
        -- public mixin refresh methods after the new anchor has settled; later opens
        -- already have geometry and never enter this path. Forever keeps content
        -- rebuilds entirely native, even when the geometry bootstrap is needed.
        if not Offhand.isForever and C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if Offhand.isForever or (InCombatLockdown and InCombatLockdown())
                    or not Offhand.db or not Offhand.db.enabled
                    or not frame.IsShown or not frame:IsShown() then return end
                if type(frame.OnCanvasSizeChanged) == "function" then
                    pcall(frame.OnCanvasSizeChanged, frame)
                end
                if type(frame.ResetZoom) == "function" then
                    pcall(frame.ResetZoom, frame)
                end
                if type(frame.RefreshAllDataProviders) == "function" then
                    pcall(frame.RefreshAllDataProviders, frame)
                end
            end)
        end
        return true
    end
end


