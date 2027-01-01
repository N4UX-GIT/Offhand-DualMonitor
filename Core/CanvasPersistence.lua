--[[
    Offhand: Multi-Monitor Workspace Addon
    Core/CanvasPersistence.lua: Saved Canvas position normalization
--]]

local _, Offhand = ...

local Persistence = {}
Offhand.CanvasPersistence = Persistence

-- A self-anchored bag root (Offhand.BagPersistence.IsSelfAnchoredRoot) owns
-- its native Escape registration on Forever.
local function HasNativeBagEscape(frame, name)
    local bags = Offhand.BagPersistence
    return Offhand.isForever and bags and bags.IsSelfAnchoredRoot
        and bags.IsSelfAnchoredRoot(frame, name)
end

local function IsVendorGameplayFrame(frame, name)
    local addonEscape = Offhand.CanvasAddonEscape
    return addonEscape and addonEscape.IsVendorGameplayFrame
        and addonEscape:IsVendorGameplayFrame(frame, name)
end

-- Observe outside the protected frame tree: native toggles and skinned close
-- buttons do not all pass through our close-button observer. A deferred check
-- ignores transient minimize hide/show and preserves world-transition snapshots.
function Persistence.InstallPlayerSpellsCloseObserver(Canvas)
    if not Offhand.isRetail or Offhand.isForever or Canvas._playerSpellsCloseObserver
        or not EventRegistry or not EventRegistry.RegisterCallback
        or not C_Timer or not C_Timer.After then return false end
    EventRegistry:RegisterCallback("PlayerSpellsFrame.CloseFrame", function()
        if Canvas._playerSpellsCloseCheckPending then return end
        Canvas._playerSpellsCloseCheckPending = true
        C_Timer.After(0, function()
            Canvas._playerSpellsCloseCheckPending = nil
            if Offhand._openPanelsCapturedForTransition or not Offhand.db
                or not Offhand.db.enabled then return end
            local frame = _G.PlayerSpellsFrame
            if not frame or (frame.IsForbidden and frame:IsForbidden())
                or not frame.IsShown or frame:IsShown() then return end
            Canvas:SetWorkspacePanelOpen("PlayerSpellsFrame", false)
        end)
    end, Canvas)
    Canvas._playerSpellsCloseObserver = true
    return true
end

-- PlayerSpells defaults to Talents when shown without a selected tab. Keep the
-- semantic choice outside Blizzard's frame tree and resolve its IDs per load.
local playerSpellsScales = setmetatable({}, { __mode = "k" })
local playerSpellsTabs = { spellbook = "spellBookTabID", talents = "talentTabID", specialization = "specTabID" }
local function IsRetailPlayerSpells(frame)
    return Offhand.isRetail and not Offhand.isForever and frame and frame == _G.PlayerSpellsFrame
        and not (frame.IsForbidden and frame:IsForbidden())
end

function Persistence.CapturePlayerSpellsTab(frame)
    local db = Offhand.db
    if not IsRetailPlayerSpells(frame) or not db or not db.enabled
        or not db.savedWorkspacePositions or not db.savedWorkspacePositions.PlayerSpellsFrame
        or not frame.GetTab or not frame.IsShown or not frame:IsShown()
        or (frame.IsInspecting and frame:IsInspecting()) then return end
    local tab = frame:GetTab()
    for key, field in pairs(playerSpellsTabs) do
        if tab and tab == frame[field] then db.workspacePlayerSpellsTab = key; return end
    end
end

function Persistence.RestorePlayerSpellsTab(frame)
    local db = Offhand.db
    if not IsRetailPlayerSpells(frame) or InCombatLockdown() or not db or not db.enabled
        or not db.savedWorkspacePositions or not db.savedWorkspacePositions.PlayerSpellsFrame
        or not frame.SetTab or not frame.IsTabAvailable
        or (frame.IsInspecting and frame:IsInspecting()) then return false end
    local field = playerSpellsTabs[db.workspacePlayerSpellsTab]
    local tab = field and frame[field]
    if not tab or not frame:IsTabAvailable(tab) then return false end
    -- Run before Show: UpdateTabs will retain this available tab instead of
    -- choosing Talents. Do not replay it over an already-open user selection.
    if frame.IsShown and frame:IsShown() then return false end
    frame:SetTab(tab)
    return true
end

function Persistence.FitPlayerSpellsToWorkspace(frame, metrics, ownsWorkspace)
    if not IsRetailPlayerSpells(frame) or InCombatLockdown()
        or not frame.GetScale or not frame.SetScale or not frame.GetEffectiveScale then return end
    local state = playerSpellsScales[frame]
    local scale = frame:GetScale()
    if not scale or scale <= 0 then return end
    if state and math.abs(scale - state.applied) > 0.0001 then
        -- Another owner changed scale. Never restore our old value over it.
        playerSpellsScales[frame] = nil
        return
    end
    if not ownsWorkspace or not metrics or not metrics.isSpanned then
        if state then
            frame:SetScale(state.original)
            playerSpellsScales[frame] = nil
        end
        return
    end
    local parentScale = UIParent:GetEffectiveScale()
    local effective = frame:GetEffectiveScale()
    local width, height = frame:GetWidth(), frame:GetHeight()
    if parentScale <= 0 or effective <= 0 or width <= 0 or height <= 0 then return end
    local original = state and state.original or scale
    local factor = effective / parentScale / scale
    local availableWidth = metrics.workspaceRight - metrics.workspaceLeft - 24
    local availableHeight = metrics.workspaceTop - metrics.workspaceBottom - 24
    if availableWidth <= 0 or availableHeight <= 0 then return end
    local desired = math.min(original, availableWidth / (width * factor), availableHeight / (height * factor))
    -- Custom regions have no live-accepted readability floor. Retain the native
    -- size and use Mainhand recovery instead of making talents arbitrarily tiny.
    -- Legacy schema 1 fitting retains its established contract.
    if metrics.workspaceRegions and desired < original - 0.0001 then
        if state then frame:SetScale(state.original);playerSpellsScales[frame]=nil end
        return false
    end
    if math.abs(scale - desired) > 0.0001 then frame:SetScale(desired) end
    if desired < original then
        playerSpellsScales[frame] = { original = original, applied = desired }
    else
        playerSpellsScales[frame] = nil
    end
end

local workspaceFitFallbacks=setmetatable({}, {__mode='k'})
function Persistence.FitsWorkspace(metrics,width,height)
    if not metrics or not metrics.workspaceRegions then return true end
    local function valid(v)return type(v)=='number' and v==v and v>0 and v<math.huge end
    local availableWidth=(metrics.workspaceRight or 0)-(metrics.workspaceLeft or 0)-24
    local availableHeight=(metrics.workspaceTop or 0)-(metrics.workspaceBottom or 0)-24
    return valid(width) and valid(height) and width<=availableWidth+0.01 and height<=availableHeight+0.01
end

-- A custom region never shrinks Character automatically. Test the slider's
-- 5% steps against the measured footprint (including tabs) before Mainhand
-- recovery releases the workspace scale. Never resize the frame to probe it.
local function CharacterFitPercent(frame, destination, width, height)
    if not Offhand.isForever or frame ~= _G.CharacterFrame then return end
    local behavior = Offhand.WorkspaceBehavior
    local state = behavior and behavior.characterState and behavior.characterState[frame]
    if not state or not state.appliedScale or not state.nativeScale or state.nativeScale <= 0 then return end
    local scale = frame:GetScale()
    if not scale or scale <= 0 or math.abs(scale - state.appliedScale) > 0.001 then return end
    for percent = behavior.MAX_CHARACTER_SCALE * 100, behavior.MIN_CHARACTER_SCALE * 100, -5 do
        local ratio = state.nativeScale * percent / 100 / scale
        if ratio < 1 and Persistence.FitsWorkspace(destination, width * ratio, height * ratio) then
            return percent
        end
    end
end

function Persistence.RememberFitFallback(frame,position)
    workspaceFitFallbacks[frame]=nil
    if not frame or not position or not Offhand.WorkspaceRegions then return end
    local x,y=Offhand.WorkspaceRegions:FrameRect(frame)
    if x and y then workspaceFitFallbacks[frame]={position=position,x=x,y=y} end
end
function Persistence.PreservedFitFallback(frame,metrics,position)
    local state=workspaceFitFallbacks[frame]
    if not state then return nil end
    if state.position~=position or not metrics or not metrics.workspaceRegions then
        workspaceFitFallbacks[frame]=nil;return nil
    end
    local x,y=Offhand.WorkspaceRegions:FrameRect(frame)
    local tolerance=1.5*(metrics.screenWidth or 1)/math.max(1,metrics.physicalWidth or 1)
    if x and y and math.abs(x-state.x)<=tolerance and math.abs(y-state.y)<=tolerance then return position end
    workspaceFitFallbacks[frame]=nil
end

function Persistence.CharacterOpenSize(frame, width, height)
    -- Forever's hidden XML template is smaller than the paper doll. The
    -- native first open calls CharacterFrameMixin:UpdateSize even in combat.
    if Offhand.isForever and frame == _G.CharacterFrame and frame.IsShown and not frame:IsShown() then
        local collapsed = frame.IsRightPaneCollapsed and frame:IsRightPaneCollapsed()
        local openWidth = collapsed and CHARACTER_FRAME_COLLAPSED_WIDTH or CHARACTER_FRAME_WIDTH
        width = math.max(width, tonumber(openWidth) or width)
        height = math.max(height, tonumber(CHARACTER_FRAME_HEIGHT) or height)
    end
    return width, height
end

function Persistence.SideTabWidth(frame)
    if not Offhand.isForever then return 0 end
    local width
    if frame == _G.CharacterFrame then
        local tabs = _G.CharacterFrameModeTabs
        if tabs and tabs:IsShown() then width = tabs:GetWidth() end
    elseif frame == _G.SocialUIFrame then
        -- Forever's four Social buttons are anonymous, 55 units wide and
        -- anchored just outside the right edge of the native root.
        width = 55
    end
    return width or 0
end

-- Only these two native Forever panels share the workspace spacing rule.
local function OverlappingWorkspacePeer(frame, m, x, y, width, height)
    if not Offhand.isForever or not Offhand.WorkspaceRegions then return end
    local peer
    if frame == _G.CharacterFrame then peer = _G.SocialUIFrame
    elseif frame == _G.SocialUIFrame then peer = _G.CharacterFrame end
    if not peer or (peer.IsForbidden and peer:IsForbidden()) or not peer:IsShown()
        or peer._OffhandDragging or not Offhand.db.savedWorkspacePositions[peer:GetName()] then return end
    local px, py, pw, ph = Offhand.WorkspaceRegions:FrameRect(peer)
    if not px then return end
    pw = pw + Persistence.SideTabWidth(peer) * peer:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if px >= m.workspaceRight or px + pw <= m.workspaceLeft
        or py <= m.workspaceBottom or py - ph >= m.workspaceTop
        or x >= px + pw or x + width <= px or y <= py - ph or y - height >= py then return end
    return peer, px, py, pw, ph
end

function Persistence.InstallDrag(Canvas, services)
    local ShouldYieldFrameToExternalOwner = services.ShouldYieldFrameToExternalOwner
    local ShouldYieldWorldMap = services.ShouldYieldWorldMap
    local IsForeverProfessionsPanel = services.IsForeverProfessionsPanel
    local IsExperimentalForeverProfessionsMovementEnabled = services.IsExperimentalForeverProfessionsMovementEnabled
    local IsPersistentForeverProfessionsPanelName = services.IsPersistentForeverProfessionsPanelName
    local IsForeverEditModeFrame = services.IsForeverEditModeFrame
    local SetPanelDragging = services.SetPanelDragging
    local IsWorldMapMaximized = services.IsWorldMapMaximized
    local WithWorkspace = services.WithWorkspace
    local DemodalizePanel = services.DemodalizePanel
    local EvictWorkspacePanelSlot = services.EvictWorkspacePanelSlot
    local IsUnsafeForPanelMutation = services.IsUnsafeForPanelMutation
    local RegisterSpecialFrame = services.RegisterSpecialFrame
    local UnregisterSpecialFrame = services.UnregisterSpecialFrame
    local HasCustomChatAddon = services.HasCustomChatAddon
    local ClearTrackedChatState = services.ClearTrackedChatState
    local RelinquishDockedChatPosition = services.RelinquishDockedChatPosition
    local ShouldManageBlizzardChatEditBox = services.ShouldManageBlizzardChatEditBox
    local IsRetailEditModePrimaryChat = services.IsRetailEditModePrimaryChat
    local SaveForeverPanelOwnership = services.SaveForeverPanelOwnership
    local IsBackpackRoot = services.IsBackpackRoot
    local ClearOtherBackpackRootState = services.ClearOtherBackpackRootState
    local RemodalizePanel = services.RemodalizePanel
    local IsFrameOnWorkspace = services.IsFrameOnWorkspace
    local OnPanelDragStop
    OnPanelDragStop = function(frame, alreadyStopped)
        if not frame then return end
        if Offhand.CanvasPanelRegistry.GetPositionRoot(frame) ~= frame then return end
        if IsVendorGameplayFrame(frame) then return end
        -- End a gesture we started before any policy early return. A native
        -- panel can change protection/ownership during the gesture; skipping
        -- StopMoving in that case leaves it following the cursor indefinitely.
        if not alreadyStopped and frame._OffhandDragging and not InCombatLockdown() and frame.StopMovingOrSizing then
            alreadyStopped = pcall(frame.StopMovingOrSizing, frame)
        end
        if IsWorldMapMaximized(frame) then
            SetPanelDragging(frame, false)
            return
        end
        if ShouldYieldFrameToExternalOwner(frame) then
            SetPanelDragging(frame, false)
            return
        end
        if ShouldYieldWorldMap(frame) then
            SetPanelDragging(frame, false)
            return
        end
        if InCombatLockdown() then SetPanelDragging(frame, false); return end
        local dragName = frame.GetName and frame:GetName()
        if Offhand.CanvasCompatibility and Offhand.CanvasCompatibility.ShouldYieldNativeContainer
            and Offhand.CanvasCompatibility.ShouldYieldNativeContainer(frame, dragName) then
            SetPanelDragging(frame, false)
            return
        end
        if dragName and dragName:match("^ChatFrame%d+$") and HasCustomChatAddon() then
            ClearTrackedChatState(dragName)
            SetPanelDragging(frame, false)
            return
        end
        if RelinquishDockedChatPosition(frame, dragName) then
            SetPanelDragging(frame, false)
            return
        end
        local nativeContainerDrag = dragName and dragName:match("^ContainerFrame")
            and frame._OffhandDragging == true
        if IsForeverEditModeFrame(frame, dragName)
            or (IsUnsafeForPanelMutation(frame, dragName) and not nativeContainerDrag) then
            SetPanelDragging(frame, false)
            return
        end
        if dragName and dragName:match("^ChatFrame%d+$") then SetPanelDragging(frame, true) end
        if alreadyStopped ~= true and frame.StopMovingOrSizing then
            pcall(function() frame:StopMovingOrSizing() end)
        end
        local name = frame.GetName and frame:GetName()
        local zones = Offhand.WorkspaceZones
        if zones and zones:HasPanel(name) then
            SetPanelDragging(frame, false)
            if zones:Restore(frame, name) then
                if Offhand.WorkspaceVisuals then Offhand.WorkspaceVisuals:PanelSnap(frame) end
                return
            end
        end
        local wasShown = not frame.IsShown or frame:IsShown()

        -- Capture the hardware drag result before changing Blizzard's user-placed
        -- state. Some clients immediately restore the native anchor when
        -- SetUserPlaced(false) runs, which previously made a valid workspace drop
        -- look like a Mainhand-centered drop on every monitor orientation.
        local dragFrameScale = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or 1
        local dragParentScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
        local dragScaleFactor = dragFrameScale / dragParentScale
        local dragLeftRaw = frame.GetLeft and frame:GetLeft() or 0
        local dragTopRaw = frame.GetTop and frame:GetTop() or 0
        local dragLeftInParent = dragLeftRaw * dragScaleFactor
        local dragTopInParent = dragTopRaw * dragScaleFactor
        local droppedOnWorkspace = IsFrameOnWorkspace(frame)

        if name and string.match(name, "^ChatFrame") then
            
        elseif not Offhand.isForever and not IsBackpackRoot(name) then
            -- Forever should retain Blizzard's user-placed state. Clearing it can
            -- synchronously return the frame to its native center anchor.
            pcall(function() frame:SetUserPlaced(false) end)
        end

        if not Offhand.db or not Offhand.db.enabled then
            SetPanelDragging(frame, false)
            return
        end
        local name = frame:GetName()
        if not name then
            SetPanelDragging(frame, false)
            return
        end
        local restrictedProfessionsMovement = IsForeverProfessionsPanel(frame, name)
            and IsExperimentalForeverProfessionsMovementEnabled()

        Persistence.EnsurePositionTables(Offhand.db)

        local m = Offhand.Viewport and WithWorkspace(Offhand.Viewport:GetMetrics())
        if not m then
            SetPanelDragging(frame, false)
            return
        end

        local onDeck = droppedOnWorkspace

        local library = Offhand.EditModeLibrary
        if m.isSpanned == false and library and library:SingleLink() then
            if wasShown and not name:match("^ChatFrame%d+$")
                and not IsForeverProfessionsPanel(frame, name) and not nativeContainerDrag
                and frame.GetWidth and Offhand:IsWindowReachable(dragLeftInParent, dragTopInParent,
                    frame:GetWidth() * dragScaleFactor, m) then
                local positions = library:SinglePanelPositions(true)
                if positions then positions[name] = {x = dragLeftInParent, y = dragTopInParent} end
            end
            SetPanelDragging(frame, false)
            return
        end

        -- Recovery positions are temporary. Until the span is known, a
        -- drop cannot tell us that the player moved a panel to Mainhand.
        -- Linked one-screen layouts have their own storage above.
        if m.isSpanned == false and (m.topologyStatus == "MISMATCH"
            or (Offhand.Viewport.IsSingleScreenRecovery and Offhand.Viewport:IsSingleScreenRecovery(m))) then
            SetPanelDragging(frame, false)
            return
        end

        if IsRetailEditModePrimaryChat(frame) and not onDeck then
            -- Mainhand ChatFrame1 belongs to Retail Edit Mode. Remove legacy
            -- Offhand coordinates without writing another anchor over Blizzard's.
            Offhand.db.savedWorkspacePositions[name] = nil
            Offhand.db.savedMainPositions[name] = nil
            Canvas:SetWorkspacePanelOpen(name, false)
            if Offhand.ForeverPersistence then Offhand.ForeverPersistence:ClearPosition(name) end
            SaveForeverPanelOwnership()
            SetPanelDragging(frame, false)
            return
        end

        if onDeck then
            local previousMainPosition=Offhand.db.savedMainPositions[name]
            local mapDestination
            if frame == WorldMapFrame then
                Offhand.db.savedMainPositions.WorldMapFrame = nil
                -- Preserve the region under the released map before its scale
                -- changes. The saved position can belong to another monitor.
                mapDestination = m
                if m.workspaceRegions and Offhand.WorkspaceRegions then
                    local id = Offhand.WorkspaceRegions:Destination(m, dragLeftInParent, dragTopInParent,
                        frame:GetWidth() * dragScaleFactor, frame:GetHeight() * dragScaleFactor)
                    mapDestination = Offhand.WorkspaceRegions:ForRegion(m, id)
                end
                Canvas:ConfigureWorldMap("WORKSPACE", mapDestination)
            end
            if m.workspaceRegions then Persistence.FitPlayerSpellsToWorkspace(frame,m,false) end

            local frameScale = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or 1
            local parentScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
            local scaleFactor = frameScale / parentScale
            local xInParent = dragLeftInParent
            local yInParent = dragTopInParent
            local frameWidth = (frame:GetWidth() or 0) * (frame.GetScale and frame:GetScale() or 1)
            local frameHeight = (frame:GetHeight() or 0) * (frame.GetScale and frame:GetScale() or 1)
            if m.workspaceRegions then
                frameWidth=(frame:GetWidth() or 0)*scaleFactor
                frameHeight=(frame:GetHeight() or 0)*scaleFactor
            end
            local fallbackHeight = (UIParent.GetHeight and UIParent:GetHeight()) or 1080
            local destination=mapDestination or m
            if not mapDestination and m.workspaceRegions and Offhand.WorkspaceRegions then
                local id=Offhand.WorkspaceRegions:Destination(m,xInParent,yInParent,frameWidth,frameHeight)
                destination=Offhand.WorkspaceRegions:ForRegion(m,id~='MAINHAND' and id or nil)
            end
            if Offhand.WorkspaceScale then
                if not Offhand.WorkspaceScale:Apply(frame,true,destination) then
                    SetPanelDragging(frame,false);return
                end
                frameScale=(frame.GetEffectiveScale and frame:GetEffectiveScale()) or 1
                scaleFactor=frameScale/parentScale
                frameWidth=(frame:GetWidth() or 0)*scaleFactor
                frameHeight=(frame:GetHeight() or 0)*scaleFactor
            end
            frameWidth = frameWidth + Persistence.SideTabWidth(frame) * scaleFactor
            if not Persistence.FitsWorkspace(destination,frameWidth,frameHeight) then
                local percent = CharacterFitPercent(frame, destination, frameWidth, frameHeight)
                local previous=Offhand.db.savedWorkspacePositions[name]
                Offhand.db.savedMainPositions[name]=previousMainPosition
                Persistence.FitPlayerSpellsToWorkspace(frame,m,false)
                if Canvas.PlacePanelOnMainhand and Canvas:PlacePanelOnMainhand(frame,m) then
                    Persistence.RememberFitFallback(frame,previous)
                end
                if Offhand.Print and Offhand.L then
                    local L = Offhand.L
                    if percent then
                        Offhand:Print(L["WORKSPACE_CHARACTER_TOO_LARGE"], L["TAB_MAP_WINDOWS"],
                            L["CHARACTER_WORKSPACE_SCALE_TIP_TITLE"], percent)
                    else
                        Offhand:Print(L["WORKSPACE_PANEL_TOO_LARGE"])
                    end
                end
                SetPanelDragging(frame,false)
                return
            end
            local position = Persistence.CreateWorkspacePosition(
                destination, xInParent, yInParent, frameWidth, frameHeight,
                string.match(name, "^ChatFrame") ~= nil, fallbackHeight
            )
            local clampedX, clampedY = position.x, position.y
            local peer = OverlappingWorkspacePeer(frame, destination, clampedX, clampedY, frameWidth, frameHeight)
            if peer then
                local anchor = Offhand.db.savedWorkspacePositions[peer:GetName()]
                if Persistence.IsPosition(anchor) and not anchor.autoRoute then
                    position.overlapPeerAnchor = {x=anchor.x, y=anchor.y, regionId=anchor.regionId}
                end
            end
            Offhand.db.savedWorkspacePositions[name] = position
            if IsBackpackRoot(name) then
                Offhand.db.nativeBackpackWorkspacePosition = Offhand.db.savedWorkspacePositions[name]
                ClearOtherBackpackRootState(name)
            end
            if Offhand.db.savedMainPositions then
                Offhand.db.savedMainPositions[name] = nil
            end

            local rawW, rawH = frame:GetWidth(), frame:GetHeight()
            if Offhand.ForeverPersistence then
                Offhand.ForeverPersistence:SaveWorkspacePosition(
                    name, Offhand.db.savedWorkspacePositions[name], rawW, rawH
                )
            end
            frame:ClearAllPoints()
            local factor = parentScale / frameScale
            frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", clampedX * factor, clampedY * factor)
            
            if wasShown and not restrictedProfessionsMovement
                and (Offhand.db.independentWorkspacePanels or frame == WorldMapFrame) then
                -- Escape closes active UIPanel slots even when UISpecialFrames no
                -- longer contains this workspace panel.
                EvictWorkspacePanelSlot(frame)
                frame:ClearAllPoints()
                frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", clampedX * factor, clampedY * factor)
                if frame.IsShown and not frame:IsShown() and frame.Show then frame:Show() end
                if not restrictedProfessionsMovement then DemodalizePanel(frame) end
            end

            if wasShown and string.match(name, "^ContainerFrame") then
                if name == "ContainerFrame1" or name == "ContainerFrameCombinedBags" then
                    if Offhand.db.savedWorkspacePositions then
                        for i = 2, 13 do
                            Offhand.db.savedWorkspacePositions["ContainerFrame" .. i] = nil
                            local bf = _G["ContainerFrame" .. i]
                            if bf then pcall(function() bf:SetUserPlaced(false) end) end
                        end
                    end
                end
                if not (Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon()) then
                    if Offhand.HUD and Offhand.HUD.LayoutBags then
                        Offhand.HUD:LayoutBags()
                    end
                end
            elseif string.match(name, "^ChatFrame") then
                if ChatFrame1EditBox and ShouldManageBlizzardChatEditBox(frame) then
                    if ChatFrame1EditBox.ClearAllPoints and ChatFrame1EditBox.SetPoint then
                        ChatFrame1EditBox:ClearAllPoints()
                        ChatFrame1EditBox:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, 0)
                        ChatFrame1EditBox:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", 0, 0)
                    end
                end
                if FCF_SavePositionAndDimensions then
                    pcall(function() FCF_SavePositionAndDimensions(frame) end)
                end
                if frame == ChatFrame1 and Offhand.HUD and Offhand.HUD.RepairChatButtons then
                    Offhand.HUD:RepairChatButtons(frame)
                end
            end

            -- A self-anchored bag root owns its native Escape registration. Its
            -- workspace visibility is handled by the bag observer after Escape.
            if Offhand.db.persistentWorkspacePanels ~= false and not HasNativeBagEscape(frame, name) then
                UnregisterSpecialFrame(name)
            end
            if restrictedProfessionsMovement then
                Canvas:SetWorkspacePanelOpen(name,
                    IsPersistentForeverProfessionsPanelName(name) and wasShown)
            elseif wasShown then
                Canvas:SetWorkspacePanelOpen(name, true)
            end
        else
            Offhand.db.savedWorkspacePositions[name] = nil
            if Offhand.WorkspaceScale then Offhand.WorkspaceScale:Apply(frame,false,m) end
            Persistence.FitPlayerSpellsToWorkspace(frame, m, false)
            Canvas:SetWorkspacePanelOpen(name, false)
            if Offhand.ForeverPersistence then
                Offhand.ForeverPersistence:ClearPosition(name)
            end
            if IsBackpackRoot(name) then
                -- Moving either bag presentation to Mainhand transfers the complete
                -- backpack family. Clear an inactive root left by the other mode.
                ClearOtherBackpackRootState(nil)
                Offhand.db.nativeBackpackWorkspacePosition = nil
                Offhand.db.nativeBackpackWorkspaceOpen = nil
            end
            if frame == WorldMapFrame then
                Canvas:ConfigureWorldMap("MAINHAND", m)
                DemodalizePanel(frame)
            end

            local frameScale = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or 1
            local parentScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
            local scaleFactor = frameScale / parentScale
            local xInParent, yInParent = dragLeftInParent, dragTopInParent
            -- The older native title-button route restores its unscaled
            -- Mainhand offsets. Forever uses our independently scaled handle.
            if frame == WorldMapFrame and not Offhand.isForever and scaleFactor == 1 then
                xInParent, yInParent = dragLeftRaw, dragTopRaw
            end
            local sizeFactor = frame == WorldMapFrame and scaleFactor or (frame.GetScale and frame:GetScale() or 1)
            local frameWidth = (frame:GetWidth() or 0) * sizeFactor
            local frameHeight = (frame:GetHeight() or 0) * sizeFactor
            if frameWidth <= 0 then frameWidth = 192 end
            if frameHeight <= 0 then frameHeight = 192 end

            -- Clamp strictly inside the Game Viewport so panels never enter the black space above m.gameTop
            local minX = m.gameLeft + 12
            local maxX = math.max(minX, m.gameRight - frameWidth - 12)
            local clampedX = math.max(minX, math.min(xInParent, maxX))

            local minY = m.gameBottom + frameHeight + 12
            local maxY = math.max(minY, m.gameTop - 12)
            local clampedY = math.max(minY, math.min(yInParent, maxY))
            local factor = parentScale / frameScale

            if frame == WorldMapFrame then
                Offhand.db.savedMainPositions[name] = { x = clampedX, y = clampedY }
                RegisterSpecialFrame(name)
                local w, h = frame:GetWidth(), frame:GetHeight()
                frame:ClearAllPoints()
                frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", clampedX * factor, clampedY * factor)
                if Offhand.isLegacyWrath then Canvas:RefreshWrathQuestArea(frame) end
                        elseif string.match(name, "^PartyMemberFrame") or string.match(name, "^CompactPartyFrame") or name == "CompactRaidFrameContainer" then
                if EditModeManagerFrame then
                    -- Retail Edit Mode manages these. Do not taint!
                    Offhand.db.savedWorkspacePositions[name] = nil
                    Offhand.db.savedMainPositions[name] = nil
                else
                    Offhand.db.savedMainPositions[name] = { x = clampedX, y = clampedY }
                    local w, h = frame:GetWidth(), frame:GetHeight()
                    frame:ClearAllPoints()
                    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", clampedX * factor, clampedY * factor)
                                end
            
            elseif string.match(name, "^ContainerFrame") then
                if IsBackpackRoot(name) then
                    -- A hardware drag into Mainhand is an explicit placement, not a
                    -- request to return the backpack to Blizzard's default bottom-
                    -- right stack. Retain that exact clamped position and user-
                    -- placed state so the seam edge is a usable destination.
                    Offhand.db.savedMainPositions[name] = {
                        point = "TOPLEFT", x = clampedX, y = clampedY,
                    }
                    pcall(function() frame:SetUserPlaced(true) end)
                    if frame.SetClampedToScreen then
                        pcall(function() frame:SetClampedToScreen(false) end)
                    end
                    frame:ClearAllPoints()
                    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT",
                        clampedX * factor, clampedY * factor)
                else
                    pcall(function() frame:SetUserPlaced(false) end)
                end
                if name == "ContainerFrame1" or name == "ContainerFrameCombinedBags" then
                    if Offhand.db.savedWorkspacePositions then
                        for i = 2, 13 do
                            Offhand.db.savedWorkspacePositions["ContainerFrame" .. i] = nil
                            local bf = _G["ContainerFrame" .. i]
                            if bf then pcall(function() bf:SetUserPlaced(false) end) end
                        end
                    end
                end
                if not IsBackpackRoot(name)
                    and not (Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon()) then
                    if Offhand.HUD and Offhand.HUD.LayoutBags then
                        Offhand.HUD:LayoutBags()
                    end
                end
            elseif name == "MinimapCluster" then
                pcall(function() frame:SetUserPlaced(false) end)
                if Offhand.HUD and Offhand.HUD.AlignHUDFrames then
                    Offhand.HUD:AlignHUDFrames()
                end
            elseif string.match(name, "^ChatFrame") then
                
                Offhand.db.savedMainPositions[name] = { point = "TOPLEFT", x = clampedX, y = clampedY }
                local w, h = frame:GetWidth(), frame:GetHeight()
                frame:ClearAllPoints()
                frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", clampedX * factor, clampedY * factor)
                            if FCF_SavePositionAndDimensions then
                    pcall(function() FCF_SavePositionAndDimensions(frame) end)
                end
                
                if frame == ChatFrame1 and Offhand.HUD and Offhand.HUD.RepairChatButtons then
                    Offhand.HUD:RepairChatButtons(frame)
                end
            else
                Offhand.db.savedMainPositions[name] = {
                    point = "TOPLEFT", x = clampedX, y = clampedY,
                }
                if not restrictedProfessionsMovement then
                    RemodalizePanel(frame)
                    RegisterSpecialFrame(name)
                else
                    RegisterSpecialFrame(name)
                end
                if UpdateUIPanelPositions and not Offhand.isForever then
                    pcall(UpdateUIPanelPositions, frame)
                end
                local w, h = frame:GetWidth(), frame:GetHeight()
                frame:ClearAllPoints()
                frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", clampedX * factor, clampedY * factor)
                        end
        end

        SaveForeverPanelOwnership()
        SetPanelDragging(frame, false)
        if frame == WorldMapFrame and Offhand.MapScale and Offhand.MapScale.OnMapDrop then
            Offhand.MapScale:OnMapDrop()
        end
    end
    return OnPanelDragStop
end

-- Character and Social can each have a valid solo position on the same
-- workspace. Use the peer's rendered rectangle while both are open, keeping
-- their saved solo positions intact.
local function ChoseOverlap(position, peerPosition)
    local anchor = type(position) == "table" and position.overlapPeerAnchor
    return Persistence.IsPosition(anchor) and Persistence.IsPosition(peerPosition)
        and not peerPosition.autoRoute and anchor.regionId == peerPosition.regionId
        and math.abs(anchor.x - peerPosition.x) < 0.01 and math.abs(anchor.y - peerPosition.y) < 0.01
end

function Persistence.AvoidWorkspacePeer(frame, m, x, y, width, height)
    local peer, px, py, pw, ph = OverlappingWorkspacePeer(frame, m, x, y, width, height)
    if not peer then return x, y end
    local saved = Offhand.db.savedWorkspacePositions
    local position, peerPosition = saved[frame:GetName()], saved[peer:GetName()]
    if not InCombatLockdown() and (ChoseOverlap(position, peerPosition) or ChoseOverlap(peerPosition, position)) then
        return x, y
    end

    local left, right = m.workspaceLeft + 12, m.workspaceRight - 12
    local before, after = px - width - 8, px + pw + 8
    if before >= left and (after + width > right or x < px) then return before, y end
    if after + width <= right then return after, y end
    if py - ph - 8 - height >= m.workspaceBottom + 12 then return x, py - ph - 8 end
    if py + 8 + height <= m.workspaceTop - 12 then return x, py + 8 + height end
    -- Neither side of the current peer is wide enough. If a row fits, place
    -- this panel at its edge and let the peer resolve against it once.
    if width + pw + 8 <= right - left then
        return x < px and left or right - width, y, peer
    end
    return x, y
end

local function HasReachableNativeBagAnchor(frame, name, metrics)
    local bags = Offhand.BagPersistence
    if not bags or not bags.IsSelfAnchoredRoot
        or not bags.IsSelfAnchoredRoot(frame, name) or not frame.GetPoint then return false end
    local point, relative, relativePoint = frame:GetPoint(1)
    -- A self-anchored bag saves its title drag against a matching UIParent
    -- point. An Offhand recovery instead uses TOPLEFT relative to BOTTOMLEFT.
    if not point or point ~= relativePoint or (relative and relative ~= UIParent) then return false end
    local left, top = frame:GetLeft(), frame:GetTop()
    if not left or not top then return false end
    local factor = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local x = (left + frame:GetWidth() / 2) * factor
    local y = (top - frame:GetHeight() / 2) * factor
    return x >= metrics.gameLeft and x <= metrics.gameRight
        and y >= metrics.gameBottom and y <= metrics.gameTop
end

function Persistence.InstallRestore(Canvas, services)
    local ShouldYieldFrameToExternalOwner = services.ShouldYieldFrameToExternalOwner
    local ShouldYieldWorldMap = services.ShouldYieldWorldMap
    local IsForeverProfessionsPanel = services.IsForeverProfessionsPanel
    local IsExperimentalForeverProfessionsMovementEnabled = services.IsExperimentalForeverProfessionsMovementEnabled
    local IsForeverEditModeFrame = services.IsForeverEditModeFrame
    local IsWorldMapMaximized = services.IsWorldMapMaximized
    local WithWorkspace = services.WithWorkspace
    local DemodalizePanel = services.DemodalizePanel
    local EvictWorkspacePanelSlot = services.EvictWorkspacePanelSlot
    local IsForeverSocialPositionRoot = services.IsForeverSocialPositionRoot
    local IsUnsafeForPanelMutation = services.IsUnsafeForPanelMutation
    local RegisterSpecialFrame = services.RegisterSpecialFrame
    local UnregisterSpecialFrame = services.UnregisterSpecialFrame
    local HasCustomChatAddon = services.HasCustomChatAddon
    local ClearTrackedChatState = services.ClearTrackedChatState
    local ShouldManageBlizzardChatEditBox = services.ShouldManageBlizzardChatEditBox
    local IsRetailChatEditModeActive = services.IsRetailChatEditModeActive
    local RemodalizePanel = services.RemodalizePanel
    local RestoreWorkspacePosition
    local arrangingPeer
    RestoreWorkspacePosition = function(selfOrFrame, maybeFrame)
        local frame = (selfOrFrame == Canvas and maybeFrame) or maybeFrame or selfOrFrame
        if frame and Offhand.CanvasPanelRegistry.GetPositionRoot(frame) ~= frame then return end
        if InCombatLockdown() or not frame or type(frame) ~= "table" or not frame.GetName then return end
        if IsWorldMapMaximized(frame) then return end
        if not Offhand.db or not Offhand.db.enabled then return end
        local name = frame:GetName()
        if not name or IsVendorGameplayFrame(frame, name) then return end
        if frame._OffhandDragging then return end
        if ShouldYieldFrameToExternalOwner(frame, name) then return end
        if Offhand.CanvasCompatibility and Offhand.CanvasCompatibility.ShouldYieldNativeContainer
            and Offhand.CanvasCompatibility.ShouldYieldNativeContainer(frame, name) then return end
        if ShouldYieldWorldMap(name) then return end
        if name:match("^ChatFrame%d+$") and HasCustomChatAddon() then
            ClearTrackedChatState(name)
            return
        end
        if Canvas:ShouldDeferSecondaryChatRestore(frame, name) then return end
        if IsForeverEditModeFrame(frame, name)
            or (IsUnsafeForPanelMutation(frame, name)
                and not IsForeverSocialPositionRoot(frame, name)) then return end
        local registry = Offhand.CanvasPanelRegistry
        if registry and registry.IsInputWidget(frame, name) then return end
        local restrictedProfessionsMovement = IsForeverProfessionsPanel(frame, name)
            and IsExperimentalForeverProfessionsMovementEnabled()
        if IsRetailChatEditModeActive(frame) then return end

        local m = Offhand.Viewport and WithWorkspace(Offhand.Viewport:GetMetrics())
        if not m then return end
        if not m.isSpanned then
            Persistence.FitPlayerSpellsToWorkspace(frame, m, false)
            Canvas:PlaceForSingleScreenRecovery(frame, m)
            return
        end

        local zones = Offhand.WorkspaceZones
        if zones and name ~= "ContainerFrameCombinedBags" then
            -- Bag persistence also restores ordinary workspace positions on
            -- reload and panel transitions. A fitting zone takes precedence.
            if zones:RestoreExternalBackpack(frame) then return true end
            local placed, reason = zones:Restore(frame, name, m)
            if placed then
                if Offhand.db.independentWorkspacePanels or frame == WorldMapFrame then
                    DemodalizePanel(frame)
                    EvictWorkspacePanelSlot(frame)
                    zones:Restore(frame, name, m)
                end
                return true
            elseif reason == "WORKSPACE_ZONES_TOO_SMALL" then
                RemodalizePanel(frame)
                if frame == WorldMapFrame then Canvas:ConfigureWorldMap("MAINHAND") end
                return Canvas:PlacePanelOnMainhand(frame, m)
            end
        end
        local route = Offhand.WorkspaceRouting and Offhand.WorkspaceRouting:Resolve(frame,m)
        if route=="MAINHAND" then
            Persistence.FitPlayerSpellsToWorkspace(frame,m,false)
            RemodalizePanel(frame)
            Canvas:PlacePanelOnMainhand(frame,m)
            return
        end
        local wPos = Offhand.db.savedWorkspacePositions and Offhand.db.savedWorkspacePositions[name]
        if type(wPos)=="table" and wPos.autoRoute and not m.workspaceRegions then wPos=nil end
        if Offhand.WorkspaceRegions then m=Offhand.WorkspaceRegions:ForFrame(m,frame,wPos) end
        Persistence.FitPlayerSpellsToWorkspace(frame, m, Persistence.IsPosition(wPos))
        if Persistence.IsPosition(wPos) then
            if Offhand.WorkspaceScale and not Offhand.WorkspaceScale:Apply(frame,true,m) then return end
            if not restrictedProfessionsMovement
                and (Offhand.db.independentWorkspacePanels or frame == WorldMapFrame) then
                DemodalizePanel(frame)
                EvictWorkspacePanelSlot(frame)
            end
            if frame == WorldMapFrame then
                Canvas:ConfigureWorldMap()
                EvictWorkspacePanelSlot(frame)
            end
            if string.match(name, "^ChatFrame") and wPos.width and wPos.height and frame.SetSize then
                pcall(function() frame:SetSize(wPos.width, wPos.height) end)
            end

            local frameScale = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or 1
            local parentScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
            local frameWidth = ((frame:GetWidth() or 0) + Persistence.SideTabWidth(frame)) * frameScale / parentScale
            local frameHeight = (frame:GetHeight() or 0) * frameScale / parentScale
            if not Persistence.FitsWorkspace(m,frameWidth,frameHeight) then
                Persistence.FitPlayerSpellsToWorkspace(frame,m,false)
                if Canvas.PlacePanelOnMainhand and Canvas:PlacePanelOnMainhand(frame,m) then
                    Persistence.RememberFitFallback(frame,wPos)
                end
                return
            end
            Persistence.RememberFitFallback(frame,nil)
            local clampedX, clampedY, peer = Persistence.ResolvePanelWorkspaceTarget(
                frame, name, m, wPos, frameWidth, frameHeight)

            local factor = parentScale / frameScale
            local frameState = Offhand.CanvasFrameState
            if frameState and frameState.SetRestoring then frameState.SetRestoring(frame, true) end
            local restoreOK, restoreErr = pcall(function()
                if frame.SetClampedToScreen then
                    pcall(function() frame:SetClampedToScreen(false) end)
                end
                frame:ClearAllPoints()
                frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", clampedX * factor, clampedY * factor)
            end)
            if frameState and frameState.SetRestoring then frameState.SetRestoring(frame, false) end
            if not restoreOK then error(restoreErr) end
            if peer and not arrangingPeer then
                arrangingPeer = true
                RestoreWorkspacePosition(peer)
                arrangingPeer = nil
            end
            if Offhand.WorkspaceRegions then
                Offhand.WorkspaceRegions:RememberRestoredPosition(frame,m,wPos)
            end
            if m.workspaceRegions and not wPos.regionId then
                -- Activation is explicit. Preserve the legacy record until its
                -- new anchor succeeds, then publish an independent region record.
                local backups=Offhand.db.savedWorkspaceRegionLegacyPositions or {}
                Offhand.db.savedWorkspaceRegionLegacyPositions=backups
                if not backups[name] then
                    local old={};for key,value in pairs(wPos) do old[key]=value end
                    backups[name]=old
                end
                local migrated={};for key,value in pairs(wPos) do migrated[key]=value end
                migrated.x,migrated.y=clampedX,clampedY
                migrated.canvasLeft,migrated.canvasBottom=m.workspaceLeft,m.workspaceBottom
                migrated.canvasWidth,migrated.canvasHeight=m.workspaceWidth,m.workspaceHeight
                Offhand.WorkspaceRegions:SavePosition(migrated,m)
                Offhand.db.savedWorkspacePositions[name]=migrated
            end
            if string.match(name, "^ChatFrame") and ChatFrame1EditBox
                and ShouldManageBlizzardChatEditBox(frame) then
                if ChatFrame1EditBox.ClearAllPoints and ChatFrame1EditBox.SetPoint then
                    ChatFrame1EditBox:ClearAllPoints()
                    ChatFrame1EditBox:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, 0)
                    ChatFrame1EditBox:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", 0, 0)
                end
                
                if Offhand.HUD and Offhand.HUD.RepairChatButtons then
                    Offhand.HUD:RepairChatButtons(frame)
                end
            end
            if Offhand.db.persistentWorkspacePanels ~= false and not HasNativeBagEscape(frame, name) then
                UnregisterSpecialFrame(name)
            end
            return
        end

        local mPos = Offhand.db.savedMainPositions and Offhand.db.savedMainPositions[name]
        if type(mPos)=="table" and mPos.autoRoute and not m.workspaceRegions then mPos=nil end
        if type(mPos) == "table" and (mPos.autoRoute or mPos.x and mPos.y) then
            -- A native title drag on Mainhand supersedes an earlier Gather.
            if HasReachableNativeBagAnchor(frame, name, m) then
                Offhand.db.savedMainPositions[name] = nil
                return
            end
            if frame == WorldMapFrame then Canvas:ConfigureWorldMap() end
            RemodalizePanel(frame)
            Canvas:PlacePanelOnMainhand(frame, m, mPos, false)
            if restrictedProfessionsMovement then RegisterSpecialFrame(name) end
            return
        end

        -- An unpinned map restores to Mainhand. Resizing it can leave its
        -- previous anchor offsets on the other display until SetPoint below.
        if frame == WorldMapFrame then
            Canvas:ConfigureWorldMap("MAINHAND")
            RemodalizePanel(frame)
            RegisterSpecialFrame("WorldMapFrame")

            local frameScale = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or 1
            local parentScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
            local factor = parentScale / frameScale

            local width = frame:GetWidth() / factor
            local height = frame:GetHeight() / factor
            local minX, maxX = m.gameLeft+12, math.max(m.gameLeft+12, m.gameRight-width-12)
            local minY, maxY = m.gameBottom+height+12, m.gameTop-12
            local x = math.max(minX, math.min((mPos and mPos.x) or minX, maxX))
            local y = math.min(maxY, math.max(minY, (mPos and mPos.y) or maxY))
            local frameState = Offhand.CanvasFrameState
            if frameState and frameState.SetRestoring then frameState.SetRestoring(frame, true) end
            local restoreOK, restoreErr = pcall(function()
                frame:ClearAllPoints()
                frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x*factor, y*factor)
            end)
            if frameState and frameState.SetRestoring then frameState.SetRestoring(frame, false) end
            if not restoreOK then error(restoreErr) end
        end
    end
    return RestoreWorkspacePosition
end



local function PositiveDimension(value, fallback)
    value = tonumber(value)
    if value and value > 0 then return value end
    return fallback
end

function Persistence.EnsurePositionTables(db)
    if type(db) ~= "table" then return false end
    db.savedWorkspacePositions = db.savedWorkspacePositions or {}
    db.savedMainPositions = db.savedMainPositions or {}
    return true
end

function Persistence.IsPosition(position)
    return type(position) == "table"
        and tonumber(position.x) ~= nil
        and tonumber(position.y) ~= nil
end

function Persistence.ClampWorkspacePoint(metrics, x, y, frameWidth, frameHeight, isChat)
    if type(metrics) ~= "table" then return nil end
    x, y = tonumber(x), tonumber(y)
    if not x or not y then return nil end

    frameWidth = PositiveDimension(frameWidth, 192)
    frameHeight = PositiveDimension(frameHeight, 192)
    local inset = isChat and 48 or 12
    local minX = metrics.workspaceLeft + inset
    local maxX = math.max(minX, metrics.workspaceRight - frameWidth - 12)
    local maxY = metrics.workspaceTop - 12
    -- After the owning adapter has chosen its size, a tall window on a
    -- standard span can still overflow. Keep its title on the display.
    local minY = math.min(maxY, metrics.workspaceBottom + frameHeight + 12)
    return math.max(minX, math.min(x, maxX)),
        math.max(minY, math.min(y, maxY))
end

function Persistence.CreateWorkspacePosition(metrics, x, y, frameWidth, frameHeight, isChat,
        fallbackHeight)
    -- A drag already chose the workspace using the original frame. Scaling
    -- or including Character's side tabs can move its centre across a seam.
    if metrics and metrics.workspaceRegions and not metrics.workspaceRegionID and Offhand.WorkspaceRegions then
        local id=Offhand.WorkspaceRegions:Destination(metrics,x,y,frameWidth or 192,frameHeight or 192)
        metrics=Offhand.WorkspaceRegions:ForRegion(metrics,id ~= "MAINHAND" and id or nil)
    end
    local clampedX, clampedY = Persistence.ClampWorkspacePoint(
        metrics, x, y, frameWidth, frameHeight, isChat
    )
    if not clampedX then return nil end
    local canvasHeight = PositiveDimension(metrics.workspaceHeight,
        PositiveDimension(metrics.screenHeight, fallbackHeight or 1080))
    local position = {
        x = clampedX,
        y = clampedY,
        canvasWidth = metrics.workspaceWidth,
        canvasHeight = canvasHeight,
        canvasLeft = metrics.workspaceLeft,
        canvasBottom = metrics.workspaceBottom,
    }
    return Offhand.WorkspaceRegions and Offhand.WorkspaceRegions:SavePosition(position,metrics) or position
end

function Persistence.ResolvePanelWorkspaceTarget(frame, name, metrics, position, width, height)
    local fallbackHeight = (UIParent.GetHeight and UIParent:GetHeight()) or 1080
    local x, y = Persistence.ResolveWorkspacePosition(metrics, position, width, height,
        string.match(name, "^ChatFrame") ~= nil, fallbackHeight)
    return Persistence.AvoidWorkspacePeer(frame, metrics, x, y, width, height)
end

function Persistence.ResolveWorkspacePosition(metrics, position, frameWidth, frameHeight, isChat,
        fallbackHeight)
    if type(metrics) ~= "table" or not Persistence.IsPosition(position) then return nil end
    if metrics.workspaceRegions and Offhand.WorkspaceRegions then
        metrics=Offhand.WorkspaceRegions:ForPosition(metrics,position,frameWidth,frameHeight)
    end

    local targetX = tonumber(position.x)
    local savedCanvasWidth = tonumber(position.canvasWidth)
    local savedCanvasLeft = tonumber(position.canvasLeft) or 0
    if savedCanvasWidth and savedCanvasWidth > 0 and metrics.workspaceWidth > 0 then
        targetX = metrics.workspaceLeft
            + (targetX - savedCanvasLeft) * metrics.workspaceWidth / savedCanvasWidth
    end

    local canvasHeight = PositiveDimension(metrics.workspaceHeight,
        PositiveDimension(metrics.screenHeight, fallbackHeight or 1080))
    local targetY = tonumber(position.y)
    local savedCanvasHeight = tonumber(position.canvasHeight)
    local savedCanvasBottom = tonumber(position.canvasBottom) or 0
    if savedCanvasHeight and savedCanvasHeight > 0 and canvasHeight > 0 then
        targetY = metrics.workspaceBottom
            + (targetY - savedCanvasBottom) * canvasHeight / savedCanvasHeight
    end
    if metrics.workspaceRegions and type(position.regionX)=="number" and type(position.regionY)=="number"
        and position.regionX==position.regionX and position.regionY==position.regionY
        and math.abs(position.regionX)<math.huge and math.abs(position.regionY)<math.huge then
        targetX=metrics.workspaceLeft+position.regionX*metrics.workspaceWidth
        targetY=metrics.workspaceBottom+position.regionY*metrics.workspaceHeight
    end

    return Persistence.ClampWorkspacePoint(
        metrics, targetX, targetY, frameWidth, frameHeight, isChat
    )
end

