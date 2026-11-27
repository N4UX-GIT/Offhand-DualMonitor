-- Shared World Map presentation, scaling, refocusing, and compatibility recovery.
local _, Offhand = ...
local Map = {}
Offhand.CanvasMapPresentation = Map
local Compatibility = Offhand.CanvasCompatibility
local HasLeatrixMaps = Compatibility.HasLeatrixMaps
local ShouldYieldFrameToClassicUIForever = Compatibility.ShouldYieldFrameToClassicUIForever
local GetWorldMapExternalOwner = Compatibility.GetWorldMapExternalOwner
local IsExternallyPositionedWorldMap = Compatibility.IsExternallyPositionedWorldMap
local ShouldYieldWorldMapToMoveAny = Compatibility.ShouldYieldWorldMap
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
        or HasLeatrixMaps() or ShouldYieldWorldMapToMoveAny(map)
        or (InCombatLockdown and InCombatLockdown()) then return false end
    local scroll = map.ScrollContainer
    local native = MapCanvasScrollControllerMixin and MapCanvasScrollControllerMixin.GetCursorPosition
    if type(native) ~= "function" or scroll.GetCursorPosition ~= native
        or type(scroll.GetEffectiveScale) ~= "function" or tbcCursorAdapters[scroll] then return false end
    local function GetScaledCursor(self)
        local x, y = native(self)
        if not Offhand.db or not Offhand.db.enabled or HasLeatrixMaps()
            or ShouldYieldWorldMapToMoveAny(map) then return x, y end
        local scale = self:GetEffectiveScale()
        if type(scale) ~= "number" or scale ~= scale or scale <= 0 or scale >= math.huge then return x, y end
        return x / scale, y / scale
    end
    tbcCursorAdapters[scroll] = GetScaledCursor
    scroll.GetCursorPosition = GetScaledCursor
    return true
end

function Map.InstallFonts(Canvas, services)

    local function IsCoordinateLabelText(text)
        if type(text) ~= "string" or not text:find(":", 1, true) then return false end
        local values = 0
        for _ in text:gmatch("%d+[%.,]?%d*") do
            values = values + 1
            if values >= 2 then return true end
        end
        return false
    end

    function Canvas:RefreshLeatrixMapCoordinateFonts()
        if InCombatLockdown() or not HasLeatrixMaps() then return 0 end
        local map = _G.WorldMapFrame
        if not map then return 0 end

        local refreshed = 0
        local seen = {}
        local function RefreshLabel(region, requireCoordinateText)
            if not region or seen[region] then return false end
            seen[region] = true
            local okType, objectType = pcall(region.GetObjectType, region)
            local okText, label = pcall(region.GetText, region)
            if not okType or objectType ~= "FontString"
                or (requireCoordinateText and (not okText or not IsCoordinateLabelText(label)))
                or not region.GetFont or not region.SetFont then return false end
            local okFont, file, height, flags = pcall(region.GetFont, region)
            local okObject, fontObject = false, nil
            if region.GetFontObject then
                okObject, fontObject = pcall(region.GetFontObject, region)
            end
            fontObject = okObject and fontObject or nil
            if not okFont or not file or not height then return false end
            local ok = pcall(region.SetFont, region, file, height, flags or "")
            if ok and fontObject and region.SetFontObject then
                pcall(region.SetFontObject, region, fontObject)
            end
            if ok then refreshed = refreshed + 1 end
            return ok
        end

        -- Forever Leatrix Maps 1.60.20 enables Blizzard's coordinate overlay and
        -- reparents these three frames into the map canvas. Refer only to Blizzard's
        -- feature-detected overlay fields; no Leatrix namespace or method is used.
        if type(map.overlayFrames) == "table" then
            for _, overlay in ipairs(map.overlayFrames) do
                for _, key in ipairs({"PlayerCoords", "CursorCoords", "CrosshairCoords"}) do
                    local coordinateFrame = type(overlay) == "table" and overlay[key]
                    if coordinateFrame then RefreshLabel(coordinateFrame.Label, false) end
                end
            end
        end

        -- Older Leatrix branches used direct, anonymous WorldMapFrame children.
        if refreshed == 0 and map.GetChildren then
            local children = { pcall(map.GetChildren, map) }
            if table.remove(children, 1) then
                for _, child in ipairs(children) do
                    local bottomAnchored = false
                    local okPoints, points = false, 0
                    if child and child.GetNumPoints then
                        okPoints, points = pcall(child.GetNumPoints, child)
                    end
                    points = okPoints and tonumber(points) or 0
                    for index = 1, points do
                        local ok, point = pcall(child.GetPoint, child, index)
                        if ok and type(point) == "string" and point:find("BOTTOM", 1, true) then
                            bottomAnchored = true
                            break
                        end
                    end

                    if bottomAnchored and child.GetRegions then
                        local regions = { pcall(child.GetRegions, child) }
                        if table.remove(regions, 1) then
                            for _, region in ipairs(regions) do
                                RefreshLabel(region, true)
                            end
                        end
                    end
                end
            end
        end
        self._lastLeatrixCoordinateFontRefreshCount = refreshed
        return refreshed
    end
end

function Map.InstallBehavior(Canvas, services)
    local IsFrameOnWorkspace = services.IsFrameOnWorkspace
    local RegisterSpecialFrame = services.RegisterSpecialFrame
    local UnregisterSpecialFrame = services.UnregisterSpecialFrame
    local EvictWorkspacePanelSlot = services.EvictWorkspacePanelSlot
    function Canvas:PreserveExternalWorldMapOpenState(map)
        if not Compatibility.SupportsExternalWorldMapEscapeProtection(map)
            or not map.IsShown or not map:IsShown() then return false end
        if Offhand.isForever and (Map.IsNativeGamepadOwned(self) or InCombatLockdown()
            or (map.IsMaximized and map:IsMaximized())) then return false end
        local ok, workspace = pcall(IsFrameOnWorkspace, map)
        if not ok then return false end
        if not workspace then
            self:SetWorkspacePanelOpen(map, false)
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

    Canvas.PreserveLeatrixWorldMapOpenState = Canvas.PreserveExternalWorldMapOpenState

    function Canvas:UpdateMapMovementBehavior()
        local map = WorldMapFrame
        if not map then return end
        if ShouldYieldWorldMapToMoveAny(map) then return end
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
        -- MoveAny owns geometry, not content. Other clients retain refocusing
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

    local previousZone, zoneGeneration = nil, 0
    local function ReadMapID(id)
        if issecretvalue and issecretvalue(id) then return end
        if type(id) == "number" and id > 0 then return id end
    end

    function Canvas:ResetForeverMapZone(inWorld)
        zoneGeneration = zoneGeneration + 1
        previousZone = nil
        if inWorld and not InCombatLockdown() and C_Map and C_Map.GetBestMapForUnit then
            previousZone = ReadMapID(C_Map.GetBestMapForUnit("player"))
        end
    end

    local function RequestForeverZone()
        if not (C_Timer and C_Timer.After and C_Map and C_Map.GetBestMapForUnit and C_Map.OpenWorldMap)
            or InCombatLockdown() then return end
        zoneGeneration = zoneGeneration + 1
        local ticket = zoneGeneration
        local function Sample(retried)
            if ticket ~= zoneGeneration or InCombatLockdown() then return end
            local current = ReadMapID(C_Map.GetBestMapForUnit("player"))
            if not current or current == previousZone then
                if not retried then C_Timer.After(1, function() Sample(true) end) end
                return
            end
            local old = previousZone
            previousZone = current
            if not old or not Offhand.db or not Offhand.db.enabled or Offhand.db.persistentWorkspacePanels == false
                or GetWorldMapExternalOwner() or OpenMapAPI
                or (Compatibility.GetWorldMapFadeAddon and Compatibility.GetWorldMapFadeAddon())
                or IsInInstance() or Map.IsNativeGamepadOwned(Canvas) then return end
            local metrics = Offhand.Viewport and Offhand.Viewport:GetMetrics()
            local map = WorldMapFrame
            if metrics and metrics.isSpanned and map and not map:IsForbidden() and map:IsVisible()
                and not map:IsMaximized() and IsFrameOnWorkspace(map) and ReadMapID(map:GetMapID()) == old then
                -- Blizzard handles WORLD_MAP_OPEN and owns the quest pin refresh.
                C_Map.OpenWorldMap(current)
            end
        end
        C_Timer.After(0.5, Sample)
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
    local desiredScale = tonumber(preference)
    if not desiredScale or not (desiredScale > 0 and desiredScale < math.huge) then
        if isWorkspaceMap or preference == "AUTO" then
            local baseWidth = width and width > 0 and width or 610
            desiredScale = math.max(.50, math.min(3.00, availableWidth / baseWidth))
            if isWorkspaceMap and Offhand.WorkspaceScale then
                nativeWorkspaceScale = desiredScale
                desiredScale = desiredScale * Offhand.WorkspaceScale:GetMultiplier(m)
            end
        else
            desiredScale = 1
        end
    end
    if width and height and width > 0 and height > 0 and availableWidth > 0 and availableHeight > 0
        and currentScale > 0 and effectiveScale > 0 and parentScale > 0 then
        local inherited = effectiveScale / currentScale / parentScale
        local fit = math.min(availableWidth / width / inherited, availableHeight / height / inherited)
        if fit > 0 then
            desiredScale = math.min(desiredScale, fit)
            if nativeWorkspaceScale then nativeWorkspaceScale = math.min(nativeWorkspaceScale, fit) end
        end
    end
    -- Apply the final scale before the native panel transaction can observe
    -- the map. A wide, short workspace can need a much smaller height fit.
    if math.abs(desiredScale - currentScale) > .00001 then map:SetScale(desiredScale) end
    if Offhand.WorkspaceScale then
        Offhand.WorkspaceScale:RememberMap(map, nativeWorkspaceScale or desiredScale, desiredScale)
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
    local observedDragonTitle
    local function ObserveDragonUIMapDrag(map)
        local title = _G.DragonUIWorldMapTitleBar
        if not title or title == observedDragonTitle then return end
        observedDragonTitle = title
        local startLeft, startTop
        local function CanSaveDrop()
            if InCombatLockdown() or not Offhand.db or not Offhand.db.enabled
                or IsWorldMapMaximized(map) or ShouldYieldWorldMapToMoveAny(map) then return false end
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
            -- DragonUI has stopped its drag and saved its own map preference.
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
                or HasLeatrixMaps() or ShouldYieldWorldMapToMoveAny(map) then return end
            WorldMapBlobFrame_CalculateHitTranslations()
            local state = _G.WORLDMAP_SETTINGS
            if state and state.selectedQuestId and state.selectedQuest and not state.selectedQuest.completed then
                blob:DrawQuestBlob(state.selectedQuestId, false)
                blob:DrawQuestBlob(state.selectedQuestId, true)
            end
        end)
    end
    local function AdjustWorldMapScale(map, delta)
        if ShouldYieldWorldMapToMoveAny(map) then return false end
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

    function Canvas:ConfigureWorldMap(destination)
        if Offhand.Bridges then Offhand.Bridges:Refresh("map") end
        -- Canvas scale/fader/settlement belongs to keyboard workspace mode.
        -- The Gamepad adapter is the sole root-position writer in native UI.
        if Map.IsNativeGamepadOwned(self) then return end
        local map = WorldMapFrame
        if Offhand.CanvasPanelLifecycle and Offhand.CanvasPanelLifecycle.UpdateTBCWorkspacePanelSlots then
            Offhand.CanvasPanelLifecycle.UpdateTBCWorkspacePanelSlots()
        end
        if InCombatLockdown() or not map or HasLeatrixMaps() or not Offhand.db or not Offhand.db.enabled then return end
        -- The fullscreen layout has its own fit on Forever. Keep windowed
        -- scale, UIPanel registration and saved geometry out of it.
        if IsWorldMapMaximized(map) then return end
        if ShouldYieldWorldMapToMoveAny(map) then
            self:RepairYieldedWorldMapAnchor(map)
            return
        end

        local m = Offhand.Viewport and WithWorkspace(Offhand.Viewport:GetMetrics())
        if Offhand.WorkspaceRegions then
            local saved=Offhand.db.savedWorkspacePositions and Offhand.db.savedWorkspacePositions.WorldMapFrame
            m=Offhand.WorkspaceRegions:ForFrame(m,map,saved)
        end
        if not m or not m.isSpanned then return end

        Map.InstallTBCCursorAdapter(map)
        if Offhand.isLegacyWrath then ObserveDragonUIMapDrag(map) end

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
                        if not Offhand.db or not Offhand.db.enabled or HasLeatrixMaps() then return end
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
                    or ShouldYieldFrameToClassicUIForever(map) then return end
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
        local isWorkspaceMap = destination ~= "MAINHAND" and (pos or
            (not (Offhand.db.savedMainPositions and Offhand.db.savedMainPositions.WorldMapFrame) and IsFrameOnWorkspace(map)))
        Map.FitWindow(map, m, isWorkspaceMap)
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
    function Canvas:RepairYieldedWorldMapAnchor(frame, metrics)
        if not frame or GetWorldMapExternalOwner() ~= "MoveAny"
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


