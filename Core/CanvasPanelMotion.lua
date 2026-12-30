-- Guarded Canvas title motion and native panel anchor-reset observation.
local _, Offhand = ...
local Motion = {}
Offhand.CanvasPanelMotion = Motion

function Motion.InstallGenericDragging(Canvas, services)
    local ShouldYieldFrameToExternalOwner = services.ShouldYieldFrameToExternalOwner
    local ShouldYieldWorldMap = services.ShouldYieldWorldMap
    local IsForeverEditModeFrame = services.IsForeverEditModeFrame
    local IsForeverWorldMap = services.IsForeverWorldMap
    local SetPanelDragging = services.SetPanelDragging
    local IsUnsafeForPanelMutation = services.IsUnsafeForPanelMutation
    local IsForeverNativeContainerName = services.IsForeverNativeContainerName
    local HookCombinedBagCloseButton = services.HookCombinedBagCloseButton
    local RestoreSavedPositionAfterShow = services.RestoreSavedPositionAfterShow
    local HookContainerTitlePersistence = services.HookContainerTitlePersistence
    local HookPanelCloseButton = services.HookPanelCloseButton
    local AttachForeverWorldMapDragHandle = services.AttachForeverWorldMapDragHandle
    local HookKnownPanelAnchorResets = services.HookKnownPanelAnchorResets
    local AttachGuardedForeverPanelMotion = services.AttachGuardedForeverPanelMotion
    local OnPanelDragStop = services.OnPanelDragStop
    local activeInteractionDrags = setmetatable({}, { __mode = "k" })
    local releaseWatcher
    local function WatchInteractionRelease(frame, name)
        if not Offhand.isRetail or not Offhand.CanvasPanelRegistry
            or not Offhand.CanvasPanelRegistry.RequiresNativePanelRegistration(name)
            or not CreateFrame or not IsMouseButtonDown then return end
        activeInteractionDrags[frame] = true
        if not releaseWatcher then releaseWatcher = CreateFrame("Frame", nil, UIParent) end
        releaseWatcher:SetScript("OnUpdate", function()
            if InCombatLockdown() then return end
            if IsMouseButtonDown("LeftButton") then return end
            for target in pairs(activeInteractionDrags) do
                activeInteractionDrags[target] = nil
                if target._OffhandDragging then OnPanelDragStop(target) end
            end
            releaseWatcher:SetScript("OnUpdate", nil)
        end)
    end
    local function MakePanelDraggable(frame)
        if not frame then return end
        if Offhand.CanvasPanelRegistry.GetPositionRoot(frame) ~= frame then return end
        if ShouldYieldFrameToExternalOwner(frame) then return end
        if ShouldYieldWorldMap(frame) then return end
        if IsForeverWorldMap(frame) then
            AttachForeverWorldMapDragHandle(frame)
            return
        end
        if frame._OffhandMovable then
            local existingHandle = frame._OffhandHandle
            if existingHandle and existingHandle._OffhandSyntheticPanelDragHandle
                and existingHandle.Show then
                existingHandle:Show()
            end
            return
        end
        local name = frame.GetName and frame:GetName()
        if IsForeverNativeContainerName(name) then return end
        if IsForeverEditModeFrame(frame, name) or IsUnsafeForPanelMutation(frame, name) then return end

        if name == "MinimapCluster" and Offhand.HasCustomMinimapAddon and Offhand.HasCustomMinimapAddon() then
            return
        end

        if name and string.match(name, "^ContainerFrame") and Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon() then
            return
        end

        -- Registered Forever UIPanels fail closed through the guarded title adapter.
        -- Do not fall back to the legacy whole-panel mouse/drag hooks if the secure
        -- grip cannot be established.
        if AttachGuardedForeverPanelMotion(frame, name) then return end

        local movableOK = pcall(function()
            frame:SetMovable(true)
            frame:SetClampedToScreen(false)
        end)
        if not movableOK or (frame.IsMovable and not frame:IsMovable()) then return end

        local function HookPanelDragSurface(surface)
            if not surface or surface._OffhandPanelDragTarget == frame
                or (surface.IsForbidden and surface:IsForbidden()) then return false end

            local hooked = pcall(function()
                surface:EnableMouse(true)
                surface:RegisterForDrag("LeftButton")
                surface:HookScript("OnDragStart", function()
                    if InCombatLockdown() or not Offhand.db.enabled
                        or ShouldYieldFrameToExternalOwner(frame, name) then return end
                    local started = pcall(function() frame:StartMoving() end)
                    frame._OffhandDragging = started and true or false
                    if started then WatchInteractionRelease(frame, name) end
                end)
                surface:HookScript("OnDragStop", function()
                    if ShouldYieldFrameToExternalOwner(frame, name) then
                        SetPanelDragging(frame, false)
                        return
                    end
                    OnPanelDragStop(frame)
                end)
            end)
            if not hooked then return false end
            surface._OffhandPanelDragTarget = frame
            return true
        end

        -- Modern Blizzard panel templates place TitleContainer at frame level 510.
        -- Use that native title region directly: a child overlay at the parent's
        -- ordinary frame level sits underneath it and never receives drag input.
        -- Fall back to an elevated overlay only for older panels without a title
        -- container.
        -- MinimapCluster uses MinimapZoneTextButton as its natural drag handle and must not have an overlaid handle
        -- Unit frames (PartyMemberFrame, CompactPartyFrame) and FocusedRosterFrame must NOT have an overlaid handle
        -- to prevent blocking unit targeting, healing, right-click context menus, and roster row selection
        local isUnitFrame = name and (string.match(name, "^PartyMemberFrame") or string.match(name, "^CompactPartyFrame") or name == "PlayerFrame" or name == "TargetFrame")
        if frame ~= MinimapCluster and not isUnitFrame  then
            local titleContainer = frame.TitleContainer or (name and _G[name .. "TitleContainer"])
            if titleContainer and HookPanelDragSurface(titleContainer) then
                frame._OffhandHandle = titleContainer
            elseif not frame._OffhandHandle and CreateFrame then
                local handle
                handle = CreateFrame("Frame", nil, frame)
                handle._OffhandSyntheticPanelDragHandle = true
                handle:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, 0)
                handle:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -36, 0)
                handle:SetHeight(32)
                local lvl = (frame.GetFrameLevel and frame:GetFrameLevel()) or 1
                if handle.SetFrameLevel then handle:SetFrameLevel(math.max(lvl + 25, 520)) end
                HookPanelDragSurface(handle)
                frame._OffhandHandle = handle
            end
        end

        local frameIsProtected = frame.IsProtected and frame:IsProtected()
        if not frameIsProtected then
            frame:EnableMouse(true)
            frame:RegisterForDrag("LeftButton")

            frame:HookScript("OnDragStart", function(self)
                if InCombatLockdown() or not Offhand.db.enabled
                    or ShouldYieldFrameToExternalOwner(frame, name) then return end
                local started = pcall(frame.StartMoving, frame)
                frame._OffhandDragging = started and true or false
                if started and Offhand.WorkspaceVisuals then Offhand.WorkspaceVisuals:PanelDrag(name) end
                if started then WatchInteractionRelease(frame, name) end
            end)

            frame:HookScript("OnDragStop", function(self)
                if ShouldYieldFrameToExternalOwner(frame, name) then
                    SetPanelDragging(frame, false)
                    return
                end
                OnPanelDragStop(frame)
            end)
        end

        -- Modern/Forever combined bags are dragged by their native TitleContainer,
        -- which may not exist yet when the parent frame is first discovered.
        HookContainerTitlePersistence(frame, name)
        HookCombinedBagCloseButton(frame, name)
        HookPanelCloseButton(frame, name)
        HookKnownPanelAnchorResets(frame, name)

        pcall(function()
            frame:HookScript("OnShow", function(self)
                HookContainerTitlePersistence(frame, name)
                HookCombinedBagCloseButton(frame, name)
                HookPanelCloseButton(frame, name)
                RestoreSavedPositionAfterShow(frame)
                if Offhand.db and Offhand.db.savedWorkspacePositions
                    and Offhand.db.savedWorkspacePositions[name] then
                    Canvas:SetWorkspacePanelOpen(frame, true)
                end
            end)
        end)

        if frame == MinimapCluster then
            local function HookMinimapDragHandle(handleFrame)
                -- Wrath's MinimapBorderTop is artwork. Only frames that can
                -- receive drag events can serve as handles.
                if handleFrame and not handleFrame._OffhandHooked
                    and type(handleFrame.EnableMouse) == "function"
                    and type(handleFrame.RegisterForDrag) == "function"
                    and type(handleFrame.HookScript) == "function" then
                    handleFrame:EnableMouse(true)
                    handleFrame:RegisterForDrag("LeftButton")
                    handleFrame:HookScript("OnDragStart", function(self)
                        if InCombatLockdown() or not Offhand.db.enabled then return end
                        frame:SetMovable(true)
                        frame._OffhandDragging = true
                        frame:StartMoving()
                    end)
                    handleFrame:HookScript("OnDragStop", function(self)
                        OnPanelDragStop(frame)
                    end)
                    handleFrame._OffhandHooked = true
                end
            end

            HookMinimapDragHandle(MinimapZoneTextButton)
            HookMinimapDragHandle(_G["MinimapBorderTop"])
            HookMinimapDragHandle(MinimapCluster)
        end

        if frame == WorldMapFrame and not Offhand.isForever then
            if WorldMapTitleButton and not WorldMapTitleButton._OffhandHooked then
                WorldMapTitleButton._OffhandHooked = true
                WorldMapTitleButton:RegisterForDrag("LeftButton")
                WorldMapTitleButton:HookScript("OnDragStart", function(self)
                    if InCombatLockdown() or not Offhand.db.enabled
                        or ShouldYieldFrameToExternalOwner(frame) then return end
                    frame._OffhandDragging = true
                end)
                WorldMapTitleButton:HookScript("OnDragStop", function(self)
                    OnPanelDragStop(frame)
                end)
            end
            if WorldMapTitleButton_OnDragStop and not Canvas._titleButtonHooked then
                Canvas._titleButtonHooked = true
                hooksecurefunc("WorldMapTitleButton_OnDragStop", function()
                    OnPanelDragStop(frame)
                end)
            end
        end

        frame._OffhandMovable = true
    end
    return MakePanelDraggable
end


function Motion.Install(Canvas, services)
    local Compatibility = Offhand.CanvasCompatibility
    local IsForeverProfessionsPanel = Compatibility.IsForeverProfessionsPanel
    local IsExperimentalForeverProfessionsMovementEnabled = Compatibility.IsExperimentalForeverProfessionsMovementEnabled
    local IsForeverEditModeFrame = Compatibility.IsForeverEditModeFrame
    local FrameState = Offhand.CanvasFrameState
    local IsForeverWorldMap = FrameState.IsForeverWorldMap
    local SetPanelDragging = FrameState.SetDragging
    local IsPanelDragging = FrameState.IsDragging
    local foreverPanelMotionStatus = setmetatable({}, { __mode = "k" })
    local RestoreSavedPositionAfterShow = assert(services.RestoreSavedPositionAfterShow, "Missing panel motion service: RestoreSavedPositionAfterShow")
    local RestoreWorkspacePosition = assert(services.RestoreWorkspacePosition, "Missing panel motion service: RestoreWorkspacePosition")
    local IsUnsafeForPanelMutation = assert(services.IsUnsafeForPanelMutation, "Missing panel motion service: IsUnsafeForPanelMutation")
    local CanManagePanelsFromAddon = assert(services.CanManagePanelsFromAddon, "Missing panel motion service: CanManagePanelsFromAddon")
    local OnPanelDragStop = assert(services.OnPanelDragStop, "Missing panel motion service: OnPanelDragStop")
    local HookPanelCloseButton = assert(services.HookPanelCloseButton, "Missing panel motion service: HookPanelCloseButton")
    local interactionAnchorState = setmetatable({}, { __mode = "k" })
    -- Marks an external window mover sets on frames (the bridges' moverFields).
    local function NoMover() return false end
    local IsExternallyMovable = Offhand.Bridges and Offhand.Bridges.IsExternallyMovable or NoMover
    local IsExternallyMoving = Offhand.Bridges and Offhand.Bridges.IsExternallyMoving or NoMover

    -- Communities, Retail native-registration panels, and guarded Forever
    -- UIPanels can have their anchors overwritten after OnShow by Blizzard's
    -- layout passes or external window movers (see moverFields). Repair
    -- synchronously inside the SetPoint post-hook so no intermediate anchor
    -- flashes before render, while yielding to active drags and combat.
    local function HookKnownPanelAnchorResets(frame, name)
        local panelName = name or (frame and frame.GetName and frame:GetName())
        local isCommunities = (panelName == "CommunitiesFrame")
        local isProfessions = IsForeverProfessionsPanel(frame, panelName) and IsExperimentalForeverProfessionsMovementEnabled()
        local isInteraction = Offhand.isRetail and Offhand.CanvasPanelRegistry
            and Offhand.CanvasPanelRegistry.RequiresNativePanelRegistration(panelName)
        local isForeverSpellbook = Offhand.isForever and panelName == "PlayerSpellsFrame"
        local isForeverSocial = Offhand.isForever and (panelName == "FriendsFrame"
            or panelName == "FriendsListFrame" or panelName == "SocialFrame" or panelName == "SocialUIFrame")
        local isForeverGuardedPanel = not isInteraction and not isForeverSpellbook
            and Offhand.isForever and panelName and not isForeverSocial
            and not isCommunities and not isProfessions
            and UIPanelWindows and UIPanelWindows[panelName] ~= nil
            and not IsForeverEditModeFrame(frame, panelName)
            and not IsForeverWorldMap(frame)
            and not IsUnsafeForPanelMutation(frame, panelName)
        if isInteraction or isForeverSpellbook or isForeverGuardedPanel then
            if interactionAnchorState[frame] or not hooksecurefunc or not C_Timer or not C_Timer.After then return end
            local state = {}
            interactionAnchorState[frame] = state
            local function HasSavedPosition()
                local db = Offhand.db
                if not db or not db.enabled then return false end
                return (db.savedWorkspacePositions and db.savedWorkspacePositions[panelName] ~= nil)
                    or (db.savedMainPositions and db.savedMainPositions[panelName] ~= nil)
                    or (Offhand.WorkspaceZones and Offhand.WorkspaceZones:HasPanel(panelName))
            end
            local function IsSuppressed()
                return state.repairing or state.moveStartX or IsPanelDragging(frame)
                    or frame._OffhandDragging or IsExternallyMoving(frame)
                    or (FrameState.IsEvicting and FrameState.IsEvicting(frame))
                    or (FrameState.IsRestoring and FrameState.IsRestoring(frame))
                    or InCombatLockdown() or not CanManagePanelsFromAddon()
            end
            local function RepairAnchor()
                if IsSuppressed() or (frame.IsShown and not frame:IsShown()) then return end
                if not HasSavedPosition() then return end
                state.repairing = true
                pcall(RestoreWorkspacePosition, frame)
                state.repairing = nil
            end
            local function QueueRepair()
                if state.pending or IsSuppressed() then return end
                if not HasSavedPosition() then return end
                local pending = {}
                state.pending = pending
                C_Timer.After(0, function()
                    if state.pending ~= pending then return end
                    state.pending = nil
                    RepairAnchor()
                end)
            end
            local function ShouldRepairSynchronously(point, relativeTo, relativePoint)
                -- Blizzard panel layout anchors to TOPLEFT/TOPLEFT, TOP/TOP,
                -- CENTER/CENTER, or sibling panels (never TOPLEFT/BOTTOMLEFT).
                -- An external window mover writes TOPLEFT/UIParent/BOTTOMLEFT
                -- while the frame is marked movable and not moving. Repair
                -- both synchronously before render, while letting other
                -- TOPLEFT/BOTTOMLEFT updates (such as drag fixtures) settle via
                -- the bounded next-frame pass.
                local isBottomLeftAnchor = (point == "TOPLEFT"
                    and (relativeTo == UIParent or relativeTo == "UIParent")
                    and relativePoint == "BOTTOMLEFT")
                return not isBottomLeftAnchor or IsExternallyMovable(frame)
            end
            hooksecurefunc(frame, "SetPoint", function(_, point, relativeTo, relativePoint)
                if IsSuppressed() or (frame.IsShown and not frame:IsShown()) then return end
                if not HasSavedPosition() then return end
                if ShouldRepairSynchronously(point, relativeTo, relativePoint) then
                    RepairAnchor()
                end
                QueueRepair()
            end)
            if (isForeverSpellbook or isForeverGuardedPanel) and frame.StartMoving and frame.StopMovingOrSizing then
                -- An external window mover can drag the
                -- panel by its body, bypassing our guarded title grip. Observe
                -- the completed drop so Offhand adopts the user's new placement
                -- instead of snapping back on reopen or resize.
                hooksecurefunc(frame, "StartMoving", function()
                    local db = Offhand.db
                    if InCombatLockdown() or not db or not db.enabled or not CanManagePanelsFromAddon()
                        or IsPanelDragging(frame) or frame._OffhandDragging
                        or not frame:IsShown() then return end
                    if not IsExternallyMoving(frame) and not HasSavedPosition() then return end
                    local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
                    if not metrics or not metrics.isSpanned then return end
                    state.moveStartX, state.moveStartY = frame:GetLeft(), frame:GetTop()
                end)
                hooksecurefunc(frame, "StopMovingOrSizing", function()
                    local startX, startY = state.moveStartX, state.moveStartY
                    state.moveStartX, state.moveStartY = nil, nil
                    if not startX or not startY or IsPanelDragging(frame) or frame._OffhandDragging
                        or InCombatLockdown() or not Offhand.db
                        or not Offhand.db.enabled or not CanManagePanelsFromAddon() or not frame:IsShown() then return end
                    local x, y = frame:GetLeft(), frame:GetTop()
                    if x and y and (math.abs(x - startX) > 1 or math.abs(y - startY) > 1) then
                        OnPanelDragStop(frame, true)
                    end
                end)
                if frame.HookScript then
                    frame:HookScript("OnHide", function()
                        state.moveStartX, state.moveStartY = nil, nil
                    end)
                end
            end
            if panelName == "PlayerSpellsFrame" then
                -- Tab and minimize changes resize the native root without always
                -- changing its anchor. Fit after that transaction has settled.
                if frame.SetTab then
                    hooksecurefunc(frame, "SetTab", function()
                        Offhand.CanvasPersistence.CapturePlayerSpellsTab(frame)
                        QueueRepair()
                    end)
                end
                if frame.HookScript then frame:HookScript("OnSizeChanged", QueueRepair) end
            end
            if panelName == "PVEFrame" then
                -- Group Finder reflows when another native panel opens. Repair
                -- after the entire transaction, before the next render, instead
                -- of letting its parent/child chain fight a next-frame restore.
                if type(UpdateUIPanelPositions) == "function" then hooksecurefunc("UpdateUIPanelPositions", RepairAnchor) end
                if type(ShowUIPanel) == "function" then hooksecurefunc("ShowUIPanel", RepairAnchor) end
            end
            return
        end
        if (not isCommunities and not isProfessions) or frame._OffhandAnchorResetHooked
            or not hooksecurefunc or not C_Timer or not C_Timer.After then return end
        frame._OffhandAnchorResetHooked = true
        hooksecurefunc(frame, "SetPoint", function(_, point, relativeTo, relativePoint)
            if frame._OffhandAnchorRepairing or IsPanelDragging(frame) or frame._OffhandDragging
                or IsExternallyMoving(frame) or (FrameState.IsEvicting and FrameState.IsEvicting(frame))
                or (FrameState.IsRestoring and FrameState.IsRestoring(frame))
                or InCombatLockdown() or not Offhand.db or not Offhand.db.enabled then return end
            local workspace = Offhand.db.savedWorkspacePositions
                and Offhand.db.savedWorkspacePositions[panelName]
            local mainhand = Offhand.db.savedMainPositions
                and Offhand.db.savedMainPositions[panelName]
            if not workspace and not mainhand then return end
            if isProfessions then
                if not frame._OffhandExperimentalProfessionsAttached
                    or not IsExperimentalForeverProfessionsMovementEnabled() then return end
                frame._OffhandAnchorRepairing = true
                frame._OffhandExperimentalProfessionsRestoreAllowed = true
                pcall(RestoreSavedPositionAfterShow, frame)
                frame._OffhandExperimentalProfessionsRestoreAllowed = nil
                frame._OffhandAnchorRepairing = nil
                return
            end
            local isBottomLeftAnchor = (point == "TOPLEFT"
                and (relativeTo == UIParent or relativeTo == "UIParent")
                and relativePoint == "BOTTOMLEFT")
            if (not isBottomLeftAnchor or IsExternallyMovable(frame))
                and (not frame.IsShown or frame:IsShown()) then
                frame._OffhandAnchorRepairing = true
                pcall(RestoreWorkspacePosition, frame)
                frame._OffhandAnchorRepairing = nil
            end
            if frame._OffhandAnchorRepairPending then return end
            frame._OffhandAnchorRepairPending = true
            C_Timer.After(0, function()
                frame._OffhandAnchorRepairPending = nil
                if IsPanelDragging(frame) or frame._OffhandDragging or IsExternallyMoving(frame)
                    or InCombatLockdown() or not Offhand.db or not Offhand.db.enabled
                    or (frame.IsShown and not frame:IsShown()) then return end
                frame._OffhandAnchorRepairing = true
                pcall(RestoreWorkspacePosition, frame)
                frame._OffhandAnchorRepairing = nil
            end)
        end)
    end

    -- Forever's ordinary registered UIPanels use the same original Offhand motion
    -- adapter that was validated with Professions. The Blizzard title template owns
    -- StartMoving/StopMovingOrSizing; Offhand only observes the completed gesture
    -- and persists the resulting monitor placement. No panel-body mouse ownership,
    -- script replacement, or protected Edit Mode frame is involved.
    local function AttachGuardedForeverPanelMotion(frame, name)
        if not Offhand.isForever or not frame or not name
            or not UIPanelWindows or not UIPanelWindows[name] then return false end
        if IsForeverEditModeFrame(frame, name) or IsForeverProfessionsPanel(frame, name)
            or IsForeverWorldMap(frame) or IsUnsafeForPanelMutation(frame, name) then
            return false
        end
        if not CanManagePanelsFromAddon() then
            foreverPanelMotionStatus[frame] = "native_gamepad"
            return true
        end

        local motion = Offhand.PanelMotion
        if not motion or not motion.AttachGuardedTitleGrip then
            foreverPanelMotionStatus[frame] = "module_unavailable"
            return true
        end

        local title = frame.TitleContainer or _G[name .. "TitleContainer"] or frame
        local grip, status = motion:AttachGuardedTitleGrip(frame, {
            anchorFrame = title,
            leftInset = 10,
            rightInset = 36,
            height = 32,
            onBegin = function()
                if not Offhand.db or not Offhand.db.enabled then return end
                SetPanelDragging(frame, true)
                if Offhand.WorkspaceVisuals then Offhand.WorkspaceVisuals:PanelDrag(name) end
            end,
            onFinish = function()
                if IsPanelDragging(frame) and Offhand.db and Offhand.db.enabled then
                    OnPanelDragStop(frame)
                else
                    SetPanelDragging(frame, false)
                end
            end,
        })
        foreverPanelMotionStatus[frame] = status
        if not grip then
            if status == "combat_deferred" and Offhand.RunOrQueueCombat then
                Offhand:RunOrQueueCombat(function()
                    if Offhand.db and Offhand.db.enabled then
                        AttachGuardedForeverPanelMotion(frame, name)
                    end
                end)
            end
            return true
        end

        frame._OffhandPanelMotionGrip = grip
        frame._OffhandHandle = grip
        HookPanelCloseButton(frame, name)
        HookKnownPanelAnchorResets(frame, name)

        if frame.HookScript and not frame._OffhandGuardedPanelShowHooked then
            frame._OffhandGuardedPanelShowHooked = true
            frame:HookScript("OnShow", function(self)
                if not Offhand.db or not Offhand.db.enabled then return end
                local workspacePosition = Offhand.db.savedWorkspacePositions
                    and Offhand.db.savedWorkspacePositions[name]
                local mainPosition = Offhand.db.savedMainPositions
                    and Offhand.db.savedMainPositions[name]
                if name == "FlightMapFrame" and not workspacePosition and not mainPosition then
                    Canvas:PlacePanelOnMainhand(self, nil, nil, false)
                else
                    RestoreSavedPositionAfterShow(self)
                end
                if workspacePosition then
                    Canvas:SetWorkspacePanelOpen(self, true)
                end
                if name == "FlightMapFrame" and C_Timer and C_Timer.After then
                    local function SettleFlightMap()
                        if not self.IsShown or not self:IsShown() or not Offhand.db
                            or not Offhand.db.enabled then return end
                        local savedWorkspace = Offhand.db.savedWorkspacePositions
                            and Offhand.db.savedWorkspacePositions[name]
                        local savedMain = Offhand.db.savedMainPositions
                            and Offhand.db.savedMainPositions[name]
                        if savedWorkspace or savedMain then
                            RestoreSavedPositionAfterShow(self)
                        else
                            Canvas:PlacePanelOnMainhand(self, nil, nil, false)
                        end
                    end
                    C_Timer.After(0, SettleFlightMap)
                    C_Timer.After(0.10, SettleFlightMap)
                end
            end)
        end

        frame._OffhandMovable = true
        return true
    end

    function Canvas:GetPanelMotionStatus(frame)
        return frame and foreverPanelMotionStatus[frame] or nil
    end

    return {
        HookKnownPanelAnchorResets = HookKnownPanelAnchorResets,
        AttachGuardedForeverPanelMotion = AttachGuardedForeverPanelMotion,
    }
end

