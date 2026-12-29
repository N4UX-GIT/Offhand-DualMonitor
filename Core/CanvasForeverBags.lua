-- Forever native backpack proxy, isolated from the item-button ancestry.
local _, Offhand = ...
local Adapter = {}
Offhand.CanvasForeverBags = Adapter

local function IsCombatRestricted()
    local geometry = Offhand.MainhandGeometry
    if geometry and geometry.IsPlayerCombatRestricted then
        return geometry.IsPlayerCombatRestricted()
    end
    return InCombatLockdown and InCombatLockdown() or false
end

Adapter.IsCombatRestricted = IsCombatRestricted

local function Near(a, b)
    return type(a) == "number" and math.abs(a - b) < 0.001
end

local function IsPlainValue(value)
    if type(issecretvalue) ~= "function" then return true end
    local ok, secret = pcall(issecretvalue, value)
    return ok and secret == false
end

function Adapter.CanPreserveBagThroughEscape()
    -- Keeping an open bag in Escape's native close stack can prevent the next
    -- hardware Escape from reaching target dismissal. Unknown state yields too.
    if type(UnitExists) ~= "function" then return false end
    local ok, exists = pcall(UnitExists, "target")
    return ok and IsPlainValue(exists) and exists == false
end

local function HasFlag(frame, method, expected)
    if type(frame[method]) ~= "function" then return false end
    local ok, value = pcall(frame[method], frame)
    return ok and IsPlainValue(value) and value == expected
end

local combatGeometryMethods = {"GetLeft", "GetTop", "GetWidth", "GetHeight", "GetEffectiveScale"}

local function CanMoveNativeRoot(frame)
    return HasFlag(frame, "IsForbidden", false)
        and HasFlag(frame, "IsProtected", false)
        and HasFlag(frame, "CanChangeProtectedState", true)
        and HasFlag(frame, "IsAnchoringRestricted", false)
        and HasFlag(frame, "IsAnchoringSecret", false)
end

local function CanRepairCombatAnchor(frame, state, allowFirstBackpackOpen)
    -- This is permission to attempt one root-only correction, not proof of
    -- native item-action/taint safety. Unknown or secret security state yields.
    if not state or state.combatPlacementFailed or not CanMoveNativeRoot(frame) then return false end
    local ok, parent = pcall(frame.GetParent, frame)
    if not ok or not IsPlainValue(parent) then return false end
    if parent == UIParent then return state.nativeInitialized == true end
    -- Separate native bags retain Blizzard's container parent. Do not reparent
    -- them or mistake this known native ancestry for replacement-addon ownership.
    if not ContainerFrameContainer or parent ~= ContainerFrameContainer
        or not CanMoveNativeRoot(parent) then return false end
    local parentOK, ancestor = pcall(parent.GetParent, parent)
    if not parentOK or not IsPlainValue(ancestor) or ancestor ~= UIParent then return false end
    if state.nativeInitialized then return true end
    -- On its first hardware open after reload, Blizzard assigns the backpack
    -- ID, fills its slots and anchors the finished root to its native parent.
    if not allowFirstBackpackOpen or frame ~= _G.ContainerFrame1 then return false end
    local ready, initialized = pcall(function()
        local id, size = frame:GetID(), frame.size
        local point, relative = frame:GetPoint(1)
        return IsPlainValue(id) and id == 0 and IsPlainValue(size) and type(size) == "number"
            and size > 0 and IsPlainValue(point) and point == "BOTTOMRIGHT"
            and IsPlainValue(relative) and relative == parent
    end)
    return ready and initialized
end

-- The Gamepad adapter has its own position store and observer. Share only the
-- permission boundary, so it cannot bypass the keyboard path's native checks.
Adapter.CanRepairCombatAnchor = CanRepairCombatAnchor
Adapter.IsPlainValue = IsPlainValue

function Adapter.Install(Canvas, services)
    local WithWorkspace = assert(services.WithWorkspace, "Missing Forever bag service: WithWorkspace")
    local IsBackpackRoot = assert(services.IsBackpackRoot, "Missing Forever bag service: IsBackpackRoot")
    local GetNativeBackpackWorkspacePosition = assert(services.GetNativeBackpackWorkspacePosition, "Missing Forever bag service: GetNativeBackpackWorkspacePosition")
    local IsNativeBackpackTrackedOpen = assert(services.IsNativeBackpackTrackedOpen, "Missing Forever bag service: IsNativeBackpackTrackedOpen")
    local ClearNativeBackpackOpenState = assert(services.ClearNativeBackpackOpenState, "Missing Forever bag service: ClearNativeBackpackOpenState")
    local ClearOtherBackpackRootState = assert(services.ClearOtherBackpackRootState, "Missing Forever bag service: ClearOtherBackpackRootState")
    local SaveOpenWorkspacePanels = assert(services.SaveOpenWorkspacePanels, "Missing Forever bag service: SaveOpenWorkspacePanels")
    local SaveForeverPanelOwnership = assert(services.SaveForeverPanelOwnership, "Missing Forever bag service: SaveForeverPanelOwnership")
    local GetShownNativeBackpackRoot = assert(services.GetShownNativeBackpackRoot, "Missing Forever bag service: GetShownNativeBackpackRoot")
    local IsSpannedLayoutActive = assert(services.IsSpannedLayoutActive, "Missing Forever bag service: IsSpannedLayoutActive")
    local CanManagePanelsFromAddon = assert(services.CanManagePanelsFromAddon, "Missing Forever bag service: CanManagePanelsFromAddon")
    local IsForeverProfessionsPanel = assert(services.IsForeverProfessionsPanel, "Missing Forever bag service: IsForeverProfessionsPanel")
    local IsFrameOnWorkspace = assert(services.IsFrameOnWorkspace, "Missing Forever bag service: IsFrameOnWorkspace")
    local backpackRootNames = Offhand.CanvasBackpackState.RootNames

    -- Forever's native bag item buttons enter protected UseContainerItem paths.
    -- Keep all Offhand state and input handlers outside the ContainerFrame tree so
    -- moving the bag root does not also install addon code on an item-action
    -- ancestor. Native writes are root movement/placement and explicitly chosen
    -- region scaling out of combat. Combat
    -- placement additionally requires explicit native geometry permissions.
    local foreverNativeBagState = setmetatable({}, { __mode = "k" })
    local scaleFitFallbacks = setmetatable({}, { __mode = "k" })
    local foreverNativeBagController
    local targetEscapeButton
    local windowEscapeButton
    local windowEscapeKind
    local bagEscapeOwner

    local function GetNativeBagEscapeAction()
        local db = Offhand.db
        if not db or not db.enabled or db.persistentWorkspacePanels == false
            or IsCombatRestricted() or not IsSpannedLayoutActive() or not CanManagePanelsFromAddon()
            or (Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon())
            or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved())
            or not UnitExists or not GetUIPanel then return nil end
        local found = false
        for index = 0, NUM_CONTAINER_FRAMES or 13 do
            local name = index == 0 and "ContainerFrameCombinedBags" or "ContainerFrame" .. index
            local frame = _G[name]
            if frame and frame:IsShown() then
                if not HasFlag(frame, "IsForbidden", false) or not frame:IsVisible()
                    or not IsFrameOnWorkspace(frame) then return false end
                found = true
            end
        end
        if not found then return false end
        if (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus())
            or (SpellIsTargeting and SpellIsTargeting()) or (CursorHasItem and CursorHasItem())
            or (UnitCastingInfo and UnitCastingInfo("player"))
            or (UnitChannelInfo and UnitChannelInfo("player"))
            or (MenuUtil and MenuUtil.IsAnyMenuOpen and MenuUtil.IsAnyMenuOpen()) then return false end
        for index = 1, STATICPOPUP_NUMDIALOGS or 4 do
            local popup = _G["StaticPopup" .. index]
            if popup and popup:IsShown() then return false end
        end
        -- Let the dedicated crafting handler protect an anchored recipe
        -- session. CloseWindows would bypass it and end the tradeskill.
        if db.savedWorkspacePositions and db.savedWorkspacePositions.ProfessionsFrame
            and ProfessionsFrame and ProfessionsFrame:IsShown() and IsFrameOnWorkspace(ProfessionsFrame) then
            return false
        end
        for _, name in ipairs({"GameMenuFrame", "LootFrame", "SpellFlyout", "DropDownList1", "DropDownList2"}) do
            local panel = _G[name]
            if panel and panel:IsShown() then return false end
        end
        local windows = false
        for _, area in ipairs({"left", "center", "right", "doublewide", "fullscreen"}) do
            local panel = GetUIPanel(area)
            if panel and panel:IsShown() then windows = true end
        end
        for _, name in pairs(UISpecialFrames or {}) do
            local panel = _G[name]
            if panel and panel:IsShown() then
                -- CloseWindows also processes this registry. A bag registered
                -- here cannot be preserved by skipping CloseAllBags alone.
                if IsBackpackRoot(name) or name:match("^ContainerFrame%d+$") then return nil end
                windows = true
            end
        end
        if windows then return type(CloseWindows) == "function" and "windows" or nil end
        -- ShowUIPanel skips an already visible frame. Inspect can therefore
        -- display a real unit without occupying a slot that CloseWindows sees.
        if InspectFrame and not InspectFrame:IsForbidden() and InspectFrame:IsVisible() then
            return type(HideUIPanel) == "function" and "inspect" or nil
        end
        local target = UnitExists("target")
        if IsPlainValue(target) and target then return "target" end
        if IsPlainValue(target) and target == false and GameMenuFrame and GameMenuFrame.Show then
            return "menu"
        end
    end

    function Canvas:RefreshForeverNativeBagTargetEscape()
        if IsCombatRestricted() or not SetOverrideBindingClick or not ClearOverrideBindings
            or not GetBindingAction or not RegisterStateDriver then return false end
        local targetAction = "CLICK OffhandForeverBagTargetEscape:LeftButton"
        local windowAction = "CLICK OffhandForeverBagWindowEscape:LeftButton"
        local current = GetBindingAction("ESCAPE", true)
        local kind = (current == "TOGGLEGAMEMENU" or current == targetAction or current == windowAction)
            and GetNativeBagEscapeAction()
        local owner
        if kind == "target" then
            if not targetEscapeButton then
                -- Blizzard's secure target action handles the hardware key.
                -- The independent button owns this temporary override.
                targetEscapeButton = CreateFrame("Button", "OffhandForeverBagTargetEscape", UIParent,
                    "SecureActionButtonTemplate,SecureHandlerStateTemplate")
                targetEscapeButton:RegisterForClicks("AnyUp")
                targetEscapeButton:SetAttribute("type", "target")
                targetEscapeButton:SetAttribute("unit", "none")
                targetEscapeButton:SetAttribute("useOnKeyDown", false)
                targetEscapeButton:SetAttribute("_onstate-combat", [[
                    if newstate == "combat" then self:ClearBindings() end
                ]])
                RegisterStateDriver(targetEscapeButton, "combat", "[combat] combat; nocombat")
            end
            owner = targetEscapeButton
        elseif kind == "windows" or kind == "inspect" or kind == "menu" then
            if not windowEscapeButton then
                -- Keep the dismissal input outside native bag ancestry and the
                -- shared Escape handler list. CloseWindows retains native panel
                -- cleanup without CloseAllWindows' preceding CloseAllBags.
                windowEscapeButton = CreateFrame("Button", "OffhandForeverBagWindowEscape", UIParent,
                    "SecureHandlerStateTemplate")
                windowEscapeButton:RegisterForClicks("AnyUp")
                windowEscapeButton:SetScript("OnClick", function()
                    local action = GetNativeBagEscapeAction()
                    if action ~= windowEscapeKind then return end
                    if action == "windows" then
                        CloseWindows()
                    elseif action == "inspect" then
                        HideUIPanel(InspectFrame)
                    elseif action == "menu" then
                        -- ToggleGameMenu and ShowUIPanel both dismiss native bags on Forever.
                        GameMenuFrame:Show()
                    end
                end)
                windowEscapeButton:SetAttribute("_onstate-combat", [[
                    if newstate == "combat" then self:ClearBindings() end
                ]])
                RegisterStateDriver(windowEscapeButton, "combat", "[combat] combat; nocombat")
            end
            owner = windowEscapeButton
        end
        windowEscapeKind = kind
        if bagEscapeOwner and bagEscapeOwner ~= owner then
            ClearOverrideBindings(bagEscapeOwner)
            bagEscapeOwner = nil
        end
        if owner and (bagEscapeOwner ~= owner
            or current ~= (kind == "target" and targetAction or windowAction)) then
            SetOverrideBindingClick(owner, true, "ESCAPE", owner:GetName(), "LeftButton")
            bagEscapeOwner = owner
        end
        return owner ~= nil
    end

    local function GetForeverNativeBagSavedPosition(frame)
        if not Offhand.isForever or not Offhand.db or not frame or not frame.GetName then
            return nil, nil
        end
        local name = frame:GetName()
        if not IsBackpackRoot(name) then return nil, nil end
        local workspace = Offhand.db.savedWorkspacePositions
            and Offhand.db.savedWorkspacePositions[name]
        if type(workspace) ~= "table" then
            workspace = GetNativeBackpackWorkspacePosition()
        end
        if type(workspace) == "table" and workspace.x and workspace.y then
            return workspace, true
        end
        local mainhand = Offhand.db.savedMainPositions
            and Offhand.db.savedMainPositions[name]
        if type(mainhand) == "table" and mainhand.x and mainhand.y then
            return mainhand, false
        end
        return nil, nil
    end

    local function GetForeverNativeBagTarget(frame, position, onWorkspace, allowScale, anchorOnly)
        local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
            and WithWorkspace(Offhand.Viewport:GetMetrics())
        if not metrics or not metrics.isSpanned or not frame then return nil end
        if onWorkspace and Offhand.WorkspaceRegions then metrics=Offhand.WorkspaceRegions:ForFrame(metrics,frame,position) end

        local sizing=Offhand.WorkspaceScale
        if anchorOnly and sizing and sizing:GetSetting(metrics) ~= 1 then return nil end
        local previousFit=scaleFitFallbacks[frame]
        -- At native size, recompute fit when the bag changes dimensions. The
        -- scaled fallback cache is only needed to avoid scale writes each poll.
        local sameFit=previousFit and sizing and sizing:GetSetting(metrics)~=1
            and previousFit.generation==sizing.generation
            and previousFit.layout==sizing:Keys(metrics) and previousFit.region==metrics.workspaceRegionID
        local preservedFit=sameFit and Offhand.CanvasPersistence
            and Offhand.CanvasPersistence.PreservedFitFallback(frame,metrics,position)
        if sameFit and not position and previousFit.defaultPosition and previousFit.x and previousFit.y then
            local factor=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
            local left,top=frame:GetLeft(),frame:GetTop()
            if left and top and math.abs(left*factor-previousFit.x)<.75 and math.abs(top*factor-previousFit.y)<.75 then
                preservedFit=true;position={x=previousFit.x,y=previousFit.y}
            end
        end
        if preservedFit then onWorkspace=false end
        if allowScale and sizing and not sizing:Apply(frame,onWorkspace~=false,metrics) then return nil end

        local frameScale = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or 1
        local parentScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
        if frameScale <= 0 or parentScale <= 0 then return nil end
        local physicalScale = frameScale / parentScale
        local frameWidth = ((frame.GetWidth and frame:GetWidth()) or 0) * physicalScale
        local frameHeight = ((frame.GetHeight and frame:GetHeight()) or 0) * physicalScale
        if frameWidth <= 0 then frameWidth = 192 end
        if frameHeight <= 0 then frameHeight = 192 end

        -- A fresh span has no drag history. Native anchors use the full canvas,
        -- including monitor voids, so provide a default inside the workspace
        -- without persisting it as a player placement or reopening a hidden bag.
        if not position then
            position = {
                x = metrics.workspaceRight - frameWidth - 12,
                y = metrics.workspaceBottom + frameHeight + 12,
            }
            onWorkspace = true
        end
        -- Use the same custom-region fit rule as other panels, even at native
        -- size. Keep saved workspace intent while the bag is on Mainhand.
        local fitFallback=preservedFit and true or false
        if onWorkspace and sizing and Offhand.CanvasPersistence
            and not Offhand.CanvasPersistence.FitsWorkspace(metrics,frameWidth,frameHeight) then
            if not allowScale then return nil end
            if not sizing:Apply(frame,false,metrics) then return nil end
            frameScale=frame:GetEffectiveScale()
            frameWidth=frame:GetWidth()*frameScale/parentScale
            frameHeight=frame:GetHeight()*frameScale/parentScale
            onWorkspace=false;fitFallback=true
        end
        if fitFallback and sizing then
            scaleFitFallbacks[frame]={generation=sizing.generation,layout=sizing:Keys(metrics),region=metrics.workspaceRegionID}
        else scaleFitFallbacks[frame]=nil end
        local targetX, targetY = position.x, position.y
        local minX, maxX, minY, maxY
        if onWorkspace then
            local savedWidth = tonumber(position.canvasWidth)
            local savedLeft = tonumber(position.canvasLeft) or 0
            if savedWidth and savedWidth > 0 and metrics.workspaceWidth > 0 then
                targetX = metrics.workspaceLeft
                    + (targetX - savedLeft) * metrics.workspaceWidth / savedWidth
            end
            local workspaceHeight = metrics.workspaceHeight or metrics.screenHeight
                or (UIParent.GetHeight and UIParent:GetHeight()) or 1080
            local savedHeight = tonumber(position.canvasHeight)
            local savedBottom = tonumber(position.canvasBottom) or 0
            if savedHeight and savedHeight > 0 and workspaceHeight > 0 then
                targetY = metrics.workspaceBottom
                    + (targetY - savedBottom) * workspaceHeight / savedHeight
            end
            minX = metrics.workspaceLeft + 12
            maxX = math.max(minX, metrics.workspaceRight - frameWidth - 12)
            maxY = metrics.workspaceTop - 12
            minY = math.min(maxY, metrics.workspaceBottom + frameHeight + 12)
        else
            minX = metrics.gameLeft + 12
            maxX = math.max(minX, metrics.gameRight - frameWidth - 12)
            maxY = metrics.gameTop - 12
            minY = math.min(maxY, metrics.gameBottom + frameHeight + 12)
        end

        return math.max(minX, math.min(targetX, maxX)),
            math.max(minY, math.min(targetY, maxY)), frameScale, parentScale, fitFallback
    end

    -- Blizzard's flat background belongs below the slots. Its cached level can
    -- instead reach 10000 while the native backpack itself sits at level 1.
    local function RepairBagBackground(frame)
        if not HasFlag(frame, "IsForbidden", false) or not HasFlag(frame, "IsProtected", false) then return end
        local bg = frame.Bg
        if bg and HasFlag(bg, "IsForbidden", false) and HasFlag(bg, "IsProtected", false)
            and bg.GetParent and bg:GetParent() == frame
            and type(frame.GetFrameLevel) == "function"
            and type(bg.GetFrameLevel) == "function" and type(bg.SetFrameLevel) == "function" then
            local okF, frameLevel = pcall(frame.GetFrameLevel, frame)
            local okB, bgLevel = pcall(bg.GetFrameLevel, bg)
            if okF and okB and IsPlainValue(frameLevel) and IsPlainValue(bgLevel)
                and type(frameLevel) == "number" and type(bgLevel) == "number"
                and bgLevel > frameLevel then
                pcall(bg.SetFrameLevel, bg, frameLevel)
            end
        end
    end

    -- A background left above the item slots survives restoring a single window.
    -- Observe Blizzard's opens independently of the workspace and Gamepad movers.
    -- Single-screen recovery changes artwork only, preserving the player's bag position.
    local layerCheckPending = false
    local function RepairVisibleBackpack()
        layerCheckPending = false
        if Offhand._loggingOut or IsCombatRestricted() or not Offhand.db or not Offhand.db.enabled
            or (Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon()) then return end
        local frame = _G.ContainerFrame1
        if not frame or not HasFlag(frame, "IsForbidden", false) or not frame:IsShown() then return end
        local parent = frame:GetParent()
        if parent and (parent == UIParent or parent == _G.ContainerFrameContainer) then
            RepairBagBackground(frame)
        end
    end

    function Canvas:QueueBackpackLayerCheck()
        if not Offhand.isForever or layerCheckPending or IsCombatRestricted() then return end
        local frame = _G.ContainerFrame1
        if not frame or not HasFlag(frame, "IsForbidden", false) or not frame:IsShown() then return end
        layerCheckPending = true
        C_Timer.After(0, RepairVisibleBackpack)
    end

    if Offhand.isForever and EventRegistry and EventRegistry.RegisterCallback then
        -- Session totals distinguish new shows from restore requests. A
        -- request can fail, open several roots or require a fallback toggle.
        Canvas.nativeBagShows = 0
        -- Blizzard emits this from ContainerFrame_OnShow, including direct OpenBackpack calls.
        EventRegistry:RegisterCallback("ContainerFrame.OpenBag", function(_, frame)
            Canvas.nativeBagShows = Canvas.nativeBagShows + 1
            if frame == _G.ContainerFrame1 then Canvas:QueueBackpackLayerCheck() end
        end, Canvas)
    end

    -- A native bag dresser may reclaim a bag anchored to its own parent
    -- on the next frame. Give direct UIParent children a distinct origin
    -- in the same coordinate space, keeping the item tree and parent intact.
    local bagOrigin
    local function NativeBagOrigin(frame)
        if not Offhand.Bridges or not HasFlag(frame, "GetParent", UIParent)
            or not Offhand.Bridges:HasRole("bags.nativeWindowAnchor") then return UIParent end
        if not bagOrigin then
            bagOrigin = CreateFrame("Frame", nil, UIParent)
            bagOrigin:SetSize(1, 1)
            bagOrigin:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
        end
        return bagOrigin
    end

    -- This restore deliberately bypasses the generic panel lifecycle. It does not
    -- demodalize the bag, change UIPanel metadata, or run any Blizzard bag
    -- function. Keeping mutations to the root anchor (plus clearing the stale
    -- user-placed layout cache flag and Bg layer out of combat) preserves the
    -- isolation boundary for protected item-button clicks on Forever.
    Canvas.GetWorkspaceZoneBagOrigin = NativeBagOrigin

    local function RestoreForeverNativeBagRoot(frame, state, anchorOnly)
        if not Offhand.isForever
            or not Offhand.db or not Offhand.db.enabled or not frame
            or not frame.IsShown or not frame:IsShown() then return false end
        local inCombat = IsCombatRestricted()
        if inCombat and (anchorOnly or not CanRepairCombatAnchor(frame, state, Offhand.db.keepBagToggleOpen)) then return false end
        local zones = Offhand.WorkspaceZones
        if inCombat and zones and zones:HasPanel(frame:GetName()) then return false end
        local zoneError
        if not inCombat and zones then
            local placed
            placed, zoneError = zones:Restore(frame, frame:GetName())
            if placed then return true end
        end
        local fullRestore = not inCombat and not anchorOnly
        if fullRestore then
            if HasFlag(frame, "IsForbidden", false) and frame.SetUserPlaced
                and (not frame.IsUserPlaced or HasFlag(frame, "IsUserPlaced", true)) then
                pcall(frame.SetUserPlaced, frame, false)
            end
            RepairBagBackground(frame)
        end
        local position, onWorkspace = GetForeverNativeBagSavedPosition(frame)
        if zoneError == "WORKSPACE_ZONES_TOO_SMALL" then
            local metrics = Offhand.Viewport:GetMetrics()
            position, onWorkspace = {x = metrics.gameRight, y = metrics.gameTop}, false
        end
        if inCombat then
            -- Never invent or capture placement during combat. Read geometry
            -- only when every input is ordinary, finite numeric data.
            if not position or not IsPlainValue(position.x) or not IsPlainValue(position.y)
                or type(position.x) ~= "number" or type(position.y) ~= "number"
                or position.x ~= position.x or position.y ~= position.y
                or math.abs(position.x) == math.huge or math.abs(position.y) == math.huge then return false end
            for _, method in ipairs(combatGeometryMethods) do
                if type(frame[method]) ~= "function" then return false end
                local ok, value = pcall(frame[method], frame)
                if not ok or not IsPlainValue(value) or type(value) ~= "number"
                    or value ~= value or math.abs(value) == math.huge then return false end
            end
        end
        local x, y, frameScale, parentScale, fitFallback =
            GetForeverNativeBagTarget(frame, position, onWorkspace, fullRestore, anchorOnly)
        if not x then return false end
        if fitFallback and not position and scaleFitFallbacks[frame] then
            local fallback=scaleFitFallbacks[frame]
            fallback.defaultPosition,fallback.x,fallback.y=true,x,y
        end

        local actualLeft = frame.GetLeft and frame:GetLeft()
        local actualTop = frame.GetTop and frame:GetTop()
        if actualLeft and actualTop then
            actualLeft = actualLeft * frameScale / parentScale
            actualTop = actualTop * frameScale / parentScale
            if math.abs(actualLeft - x) < 0.75 and math.abs(actualTop - y) < 0.75 then
                if fullRestore and Offhand.CanvasPersistence then
                    Offhand.CanvasPersistence.RememberFitFallback(frame,fitFallback and position or nil)
                end
                return true
            end
        end

        local pointFactor = parentScale / frameScale
        local origin = inCombat and UIParent or NativeBagOrigin(frame)
        local ok = pcall(function()
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", origin, "BOTTOMLEFT", x * pointFactor, y * pointFactor)
            if inCombat then
                -- Some native restrictions reject a call without throwing. A
                -- successful pcall alone must not trigger an every-frame retry.
                local left, top = frame:GetLeft(), frame:GetTop()
                if not IsPlainValue(left) or not IsPlainValue(top)
                    or type(left) ~= "number" or type(top) ~= "number"
                    or not Near(left, x * pointFactor) or not Near(top, y * pointFactor) then
                    state.combatPlacementFailed = true
                end
            end
        end)
        if ok and fullRestore and Offhand.CanvasPersistence then
            Offhand.CanvasPersistence.RememberFitFallback(frame,fitFallback and position or nil)
        end
        if not ok and inCombat and state then state.combatPlacementFailed = true end
        return ok
    end

    -- When the backpack (separate or combined) closes, Blizzard moves the first
    -- surviving separate bag (such as equipped bags 1-4 or the Reagent/Herb bag)
    -- to its default ContainerFrameContainer corner and chains any remaining bags
    -- to it. Move only that stack root onto the saved workspace.
    function Canvas:PlaceRemainingSeparateBags(onlyDefaultCorner)
        if not ContainerFrameContainer or not Offhand.isForever
            or (Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon()) then return end
        local position = GetNativeBackpackWorkspacePosition()
        local mainhandBackpack = not position and Offhand.db and Offhand.db.savedMainPositions
            and (Offhand.db.savedMainPositions.ContainerFrameCombinedBags
                or Offhand.db.savedMainPositions.ContainerFrame1)
        if mainhandBackpack then return end
        local combined = _G.ContainerFrameCombinedBags
        for i = 1, NUM_CONTAINER_FRAMES or 13 do
            local bag = _G["ContainerFrame" .. i]
            if bag and bag ~= combined and HasFlag(bag, "IsForbidden", false) and bag:IsShown()
                and HasFlag(bag, "IsProtected", false) and HasFlag(bag, "IsAnchoringRestricted", false)
                and bag:GetParent() == ContainerFrameContainer then
                local id = bag:GetID()
                local _, relative = bag:GetPoint(1)
                local atNativeRoot = relative == ContainerFrameContainer
                    or (not onlyDefaultCorner and relative == UIParent)
                if IsPlainValue(id) and type(id) == "number" and id > 0
                    and id <= (NUM_TOTAL_EQUIPPED_BAG_SLOTS or 5)
                    and atNativeRoot then
                    local x, y, scale, parentScale = GetForeverNativeBagTarget(bag, position, true, false)
                    if x then
                        bag:ClearAllPoints()
                        bag:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x * parentScale / scale, y * parentScale / scale)
                    end
                    return
                end
            end
        end
    end

    function Canvas:RefreshForeverNativeBagPlacement(frame)
        if IsCombatRestricted() or not CanManagePanelsFromAddon() or not frame or not frame.GetName
            or not IsBackpackRoot(frame:GetName()) or _G[frame:GetName()]~=frame
            or (Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon()) then return false end
        return RestoreForeverNativeBagRoot(frame,foreverNativeBagState[frame])
    end

    local function SaveForeverNativeBagRoot(frame)
        if not Offhand.isForever or IsCombatRestricted()
            or not Offhand.db or not Offhand.db.enabled or not frame
            or not frame.GetName then return false end
        local name = frame:GetName()
        if not IsBackpackRoot(name) then return false end
        if Offhand.WorkspaceZones and Offhand.WorkspaceZones:Restore(frame, name) then return true end
        local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
            and WithWorkspace(Offhand.Viewport:GetMetrics())
        if not metrics or not metrics.isSpanned then return false end
        if Offhand.WorkspaceRegions then metrics=Offhand.WorkspaceRegions:ForFrame(metrics,frame) end

        local frameScale = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or 1
        local parentScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
        if frameScale <= 0 or parentScale <= 0 then return false end
        local physicalScale = frameScale / parentScale
        local left = ((frame.GetLeft and frame:GetLeft()) or 0) * physicalScale
        local top = ((frame.GetTop and frame:GetTop()) or 0) * physicalScale
        local width = ((frame.GetWidth and frame:GetWidth()) or 192) * physicalScale
        local height = ((frame.GetHeight and frame:GetHeight()) or 192) * physicalScale
        local onWorkspace=IsFrameOnWorkspace(frame)
        if frame.SetUserPlaced and HasFlag(frame, "IsForbidden", false) then
            pcall(frame.SetUserPlaced, frame, false)
        end
        local sizing=Offhand.WorkspaceScale
        if sizing then
            if not sizing:Apply(frame,onWorkspace,metrics) then return false end
            local effective=frame:GetEffectiveScale()/parentScale
            width=frame:GetWidth()*effective;height=frame:GetHeight()*effective
            if onWorkspace and Offhand.CanvasPersistence
                and not Offhand.CanvasPersistence.FitsWorkspace(metrics,width,height) then
                return RestoreForeverNativeBagRoot(frame)
            end
        end
        Offhand.db.savedWorkspacePositions = Offhand.db.savedWorkspacePositions or {}
        Offhand.db.savedMainPositions = Offhand.db.savedMainPositions or {}

        if onWorkspace then
            local x = math.max(metrics.workspaceLeft + 12,
                math.min(left, math.max(metrics.workspaceLeft + 12,
                    metrics.workspaceRight - width - 12)))
            local y = math.max(math.min(metrics.workspaceBottom + height + 12, metrics.workspaceTop - 12),
                math.min(top, metrics.workspaceTop - 12))
            local position = {
                x = x, y = y,
                canvasWidth = metrics.workspaceWidth,
                canvasHeight = metrics.workspaceHeight or metrics.screenHeight,
                canvasLeft = metrics.workspaceLeft,
                canvasBottom = metrics.workspaceBottom,
            }
            if Offhand.WorkspaceRegions then Offhand.WorkspaceRegions:SavePosition(position,metrics) end
            ClearOtherBackpackRootState(name)
            Offhand.db.savedWorkspacePositions[name] = position
            Offhand.db.savedMainPositions[name] = nil
            Offhand.db.nativeBackpackWorkspacePosition = position
            Offhand.db.nativeBackpackWorkspaceOpen = frame.IsShown and frame:IsShown() and true or nil
            Offhand.db.openWorkspacePanels = Offhand.db.openWorkspacePanels or {}
            Offhand.db.openWorkspacePanels[name] = Offhand.db.nativeBackpackWorkspaceOpen
            if Offhand.ForeverPersistence and Offhand.ForeverPersistence.SaveWorkspacePosition then
                Offhand.ForeverPersistence:SaveWorkspacePosition(
                    name, position, frame.GetWidth and frame:GetWidth(), frame.GetHeight and frame:GetHeight())
            end
            SaveOpenWorkspacePanels()
        else
            ClearOtherBackpackRootState(nil)
            -- Clear the mode-independent family snapshot as well as the per-frame
            -- records. Leaving this populated makes the observer interpret the
            -- Mainhand drop as a combined/individual mode switch and immediately
            -- restore the previous workspace anchor.
            Offhand.db.nativeBackpackWorkspacePosition = nil
            Offhand.db.nativeBackpackWorkspaceOpen = nil
            local x = math.max(metrics.gameLeft + 12,
                math.min(left, math.max(metrics.gameLeft + 12, metrics.gameRight - width - 12)))
            local y = math.max(math.min(metrics.gameBottom + height + 12, metrics.gameTop - 12),
                math.min(top, metrics.gameTop - 12))
            Offhand.db.savedMainPositions[name] = { x = x, y = y }
        end
        SaveForeverPanelOwnership()
        return RestoreForeverNativeBagRoot(frame)
    end

    local function PositionForeverNativeBagHandle(frame, state)
        local handle = state and state.handle
        if not handle or not frame or not frame.GetLeft or not frame.GetTop then return false end
        local left, top = frame:GetLeft(), frame:GetTop()
        if not left or not top then return false end
        local frameScale = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or 1
        local parentScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
        if frameScale <= 0 or parentScale <= 0 then return false end
        local factor = frameScale / parentScale
        local width = math.max(40, (((frame.GetWidth and frame:GetWidth()) or 180) - 96) * factor)
        local x, y, height = (left + 44) * factor, (top - 2) * factor, 24 * factor
        -- This is our UIParent-owned grip, not the protected bag root. Compare
        -- actual geometry so a displaced grip still repairs in the first frame,
        -- without reapplying identical anchors and size every rendered frame.
        local samePoint = false
        if handle.GetNumPoints and handle.GetPoint and handle:GetNumPoints() == 1 then
            local point, relative, relativePoint, currentX, currentY = handle:GetPoint(1)
            samePoint = point == "TOPLEFT" and relative == UIParent and relativePoint == "BOTTOMLEFT"
                and Near(currentX, x) and Near(currentY, y)
        end
        if not samePoint then
            if handle.ClearAllPoints then handle:ClearAllPoints() end
            if handle.SetPoint then handle:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y) end
        end
        if handle.SetSize and (not handle.GetWidth or not handle.GetHeight
            or not Near(handle:GetWidth(), width) or not Near(handle:GetHeight(), height)) then
            handle:SetSize(width, height)
        end
        return true
    end

    local function EnsureForeverNativeBagHandle(frame)
        if not frame or not CreateFrame or not UIParent then return nil end
        local state = foreverNativeBagState[frame]
        if not state then
            state = {}
            foreverNativeBagState[frame] = state
        end
        if state.handle then return state.handle, state end

        -- UIParent, not the bag, owns this frame. No anchor on either side refers
        -- to a ContainerFrame, so the native item-button ancestry stays untouched.
        local handle = CreateFrame("Frame", nil, UIParent)
        if not handle then return nil end
        state.handle = handle
        if handle.SetFrameStrata then handle:SetFrameStrata("TOOLTIP") end
        if handle.SetFrameLevel then handle:SetFrameLevel(10000) end
        if handle.Hide then handle:Hide() end
        if handle.EnableMouse then handle:EnableMouse(true) end
        if handle.RegisterForDrag then handle:RegisterForDrag("LeftButton") end
        if handle.SetScript then
            handle:SetScript("OnDragStart", function()
                if IsCombatRestricted() or not Offhand.db
                    or not Offhand.db.enabled or not frame.IsShown or not frame:IsShown() then return end
                local started = pcall(function()
                    frame:SetMovable(true)
                    frame:StartMoving()
                end)
                state.dragging = started and true or false
            end)
            handle:SetScript("OnDragStop", function()
                if not state.dragging then return end
                pcall(function() frame:StopMovingOrSizing() end)
                state.dragging = false
                SaveForeverNativeBagRoot(frame)
            end)
        end
        return handle, state
    end

    local function IsForeverNativeBagCloseButtonFocused()
        local focusList
        if GetMouseFoci then
            local ok, result = pcall(GetMouseFoci)
            if ok and type(result) == "table" then focusList = result end
        elseif GetMouseFocus then
            local ok, result = pcall(GetMouseFocus)
            if ok and result then focusList = { result } end
        end
        for _, frameName in ipairs(backpackRootNames) do
            local bag = _G[frameName]
            local closeButton = bag and (bag.CloseButton or _G[frameName .. "CloseButton"])
            if closeButton then
                for _, focus in ipairs(focusList or {}) do
                    if focus == closeButton then return true end
                end
                -- The native X callback hides its parent before CloseAllBags'
                -- post-hook runs, so GetMouseFoci can already be empty. Query
                -- the button's hit rectangle without borrowing its scripts or
                -- storing a stale focus sample. Secret/restricted queries yield.
                if not IsCombatRestricted()
                    and HasFlag(closeButton, "IsForbidden", false)
                    and HasFlag(closeButton, "IsMouseOver", true) then return true end
            end
        end
        return false
    end

    -- Forever assigns the native corner during the open. After the binding
    -- returns, move only the new combined root before the first controller
    -- update. Leave fitting, artwork, handle and ownership to the controller.
    local function PlaceJustOpenedCombinedBag()
        local frame = _G.ContainerFrameCombinedBags
        local state = frame and foreverNativeBagState[frame]
        if not state or state.wasShown or state.dragging or state.pendingOpenProfile
            or Offhand._loggingOut or Offhand._displayGeometryTransitionActive
            or not Offhand.db or not Offhand.db.enabled or IsCombatRestricted()
            or not CanManagePanelsFromAddon() or not IsSpannedLayoutActive()
            or (Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon())
            or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved())
            or not CanMoveNativeRoot(frame) or not HasFlag(frame, "IsShown", true)
            or not HasFlag(frame, "GetParent", UIParent) or not HasFlag(frame, "GetNumPoints", 1) then return end
        local ok, point, relative, target, x, y = pcall(frame.GetPoint, frame, 1)
        if not ok or not IsPlainValue(point) or not IsPlainValue(relative) or not IsPlainValue(target)
            or point ~= "BOTTOMRIGHT" or target ~= point or not relative then return end
        -- DefaultUI++ 0.8.5 Dress.arrange uses an anonymous UIParent child
        -- with zero inset. Other non-native points must wait for the poll.
        if relative ~= UIParent and not (IsPlainValue(x) and IsPlainValue(y) and x == 0 and y == 0
            and Offhand.Bridges and Offhand.Bridges:HasRole("bags.nativeWindowAnchor")
            and HasFlag(relative, "IsForbidden", false) and HasFlag(relative, "GetParent", UIParent)
            and HasFlag(relative, "GetName", nil)) then return end
        RestoreForeverNativeBagRoot(frame, state, true)
    end

    -- Secure post-hooks observe only the global close/toggle transaction. They do
    -- not replace a Blizzard function, call a bag API from its native stack, or
    -- attach anything to ContainerFrame. Deferring the close decision until OnUpdate
    -- allows ToggleAllBags/ToggleBag to label B-key closes as explicit after their
    -- nested CloseAllBags call has returned. Forever's Escape binding enters
    -- ToggleGameMenu, whose first CloseAllBags currently consumes the toggle; its
    -- post-hook labels that distinct transaction for a deferred menu repair.
    local function InstallForeverNativeBagCloseObservers()
        if not Offhand.isForever or not hooksecurefunc then return end
        local function ObserveClose()
            if Canvas._foreverNativeBagRestoreInProgress then return end
            Canvas._foreverNativeBagCloseObserved = true
            if IsForeverNativeBagCloseButtonFocused() then
                Canvas._foreverNativeBagExplicitCloseObserved = true
            end
        end
        local function ObserveExplicitToggle()
            if Canvas._foreverNativeBagRestoreInProgress then return end
            -- Forever can hide the native root directly from ToggleAllBags without
            -- routing through either CloseAllBags observer. The hardware bag toggle
            -- is therefore authoritative on its own. The controller receives the
            -- higher-level Game Menu/Settings markers in the same event turn and
            -- excludes those native navigation transactions before clearing state.
            Canvas._foreverNativeBagExplicitCloseObserved = true
            PlaceJustOpenedCombinedBag()
        end
        if CloseAllBags and not Canvas._foreverNativeCloseAllBagsObserved then
            Canvas._foreverNativeCloseAllBagsObserved = true
            hooksecurefunc("CloseAllBags", ObserveClose)
        end
        if C_Container and C_Container.CloseAllBags
            and not Canvas._foreverNativeContainerCloseAllBagsObserved then
            Canvas._foreverNativeContainerCloseAllBagsObserved = true
            hooksecurefunc(C_Container, "CloseAllBags", ObserveClose)
        end
        if ToggleAllBags and not Canvas._foreverNativeToggleAllBagsObserved then
            Canvas._foreverNativeToggleAllBagsObserved = true
            hooksecurefunc("ToggleAllBags", ObserveExplicitToggle)
        end
        if ToggleBackpack and not Canvas._foreverNativeToggleBackpackObserved then
            Canvas._foreverNativeToggleBackpackObserved = true
            hooksecurefunc("ToggleBackpack", ObserveExplicitToggle)
        end
        if ToggleBag and not Canvas._foreverNativeToggleBagObserved then
            Canvas._foreverNativeToggleBagObserved = true
            hooksecurefunc("ToggleBag", ObserveExplicitToggle)
        end
        if C_Container and type(C_Container.ToggleBackpack) == "function"
            and not Canvas._foreverNativeContainerToggleBackpackObserved then
            Canvas._foreverNativeContainerToggleBackpackObserved = true
            hooksecurefunc(C_Container, "ToggleBackpack", ObserveExplicitToggle)
        end
        if ToggleGameMenu and not Canvas._foreverNativeToggleGameMenuHooked then
            Canvas._foreverNativeToggleGameMenuHooked = true
            hooksecurefunc("ToggleGameMenu", function()
                Canvas._foreverNativeGameMenuToggleObserved = true
            end)
        end
    end

    -- On Forever, Options can close the bags and refuse both open and
    -- toggle requests until the Game Menu closes. Check the same predicate
    -- as Blizzard's openers, including after callbacks from a failed open.
    local function CanRequestNativeBags()
        if Offhand._loggingOut or IsCombatRestricted() or not CanManagePanelsFromAddon()
            or (Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon()) then return false end
        if type(ContainerFrame_AllowedToOpenBags) ~= "function" then return true end
        local ok, allowed = pcall(ContainerFrame_AllowedToOpenBags)
        return ok and IsPlainValue(allowed) and allowed == true
    end

    -- Forever can hide a ContainerFrame while retaining Blizzard's logical-open
    -- bag state. OpenAllBags then declines to recreate the root. Normalize that
    -- mismatch only through Blizzard's public bag APIs: the toggle either opens
    -- the missing root or clears the stale logical state, after which OpenAllBags
    -- can initialize the pooled item buttons normally. Never call frame:Show().
    local function OpenForeverNativeBackpackThroughBlizzard()
        -- A replacement can own the shared bag functions even when a previous
        -- native workspace snapshot is still pending after a panel transition.
        if not CanRequestNativeBags() then return nil end
        local shownBag = GetShownNativeBackpackRoot()
        if shownBag then return shownBag end

        if OpenAllBags or ToggleAllBags then
            Canvas.nativeBagRestoreRequests = (Canvas.nativeBagRestoreRequests or 0) + 1
        end
        Canvas._foreverNativeBagRestoreInProgress = true
        if OpenAllBags then
            pcall(OpenAllBags)
        elseif ToggleAllBags then
            pcall(ToggleAllBags)
        end
        shownBag = GetShownNativeBackpackRoot()
        if not shownBag and ToggleAllBags and CanRequestNativeBags() then
            pcall(ToggleAllBags)
            shownBag = GetShownNativeBackpackRoot()
            if not shownBag and OpenAllBags and CanRequestNativeBags() then
                pcall(OpenAllBags)
                shownBag = GetShownNativeBackpackRoot()
            end
        end
        Canvas._foreverNativeBagRestoreInProgress = nil
        return shownBag
    end

    -- These panels can directly hide native bags after leaving the Game Menu.
    -- Polling visibility from the addon-owned controller avoids attaching scripts
    -- or state to Forever's protected Edit Mode and system-panel trees.
    local foreverNativeBagPreservingPanelNames = {
        "ChatConfigFrame",
        "SettingsPanel",
        "InterfaceOptionsFrame",
        "VideoOptionsFrame",
        "AudioOptionsFrame",
        "AddonList",
        "EditModeManagerFrame",
    }

    local foreverSystemPanelNames = {
        "SettingsPanel",
        "InterfaceOptionsFrame",
        "VideoOptionsFrame",
        "AudioOptionsFrame",
    }

    local function IsForeverNativeBagPreservingPanelShown()
        for _, name in ipairs(foreverNativeBagPreservingPanelNames) do
            local panel = _G[name]
            if panel and panel.IsShown and panel:IsShown() then return true, panel end
        end
        if IsOptionFrameOpen then
            local ok, shown = pcall(IsOptionFrameOpen)
            if ok and shown then return true end
        end
        -- Professions temporarily hides Blizzard's native backpack while it takes
        -- the UIPanel slot. That is a panel transition, not an explicit bag close.
        -- Discover the load-on-demand frame from the native panel registry instead
        -- of depending on one client-build-specific Professions root name.
        if UIPanelWindows then
            for name in pairs(UIPanelWindows) do
                local panel = _G[name]
                if panel and IsForeverProfessionsPanel(panel, name)
                    and panel.IsShown and panel:IsShown() then
                    return true, panel
                end
            end
        end
        return false
    end

    -- Third-party backpack adapters need the same transition classification as
    -- the native backpack controller, but must remain outside Blizzard and addon
    -- frame trees. Expose read-only predicates so BagPersistence can defer its own
    -- visibility sample and use the replacement addon's public root manager.
    function Canvas:IsForeverBagPreservingPanel(frame)
        if not Offhand.isForever or not frame then return false end
        local name = frame.GetName and frame:GetName()
        if not name then return false end
        for _, panelName in ipairs(foreverNativeBagPreservingPanelNames) do
            if name == panelName then return true end
        end
        return IsForeverProfessionsPanel(frame, name)
    end

    function Canvas:IsForeverBagPreservingPanelShown()
        return IsForeverNativeBagPreservingPanelShown()
    end

    -- Forever's Options button can close the backpack through ToggleAllBags before
    -- the Settings panel becomes visible. That native toggle is indistinguishable
    -- from the B binding at the bag-function boundary, so observe the higher-level
    -- Settings request instead. Secure post-hooks leave Blizzard's functions and
    -- panel tree unmodified while giving the external controller one frame to
    -- classify the close as a system-panel transition.
    local function InstallForeverOptionsOpeningObservers()
        if not hooksecurefunc then return end
        local function ObserveOptionsOpening()
            Canvas._foreverOptionsOpeningObserved = true
            local function SettleSystemPanel()
                if Canvas.PlaceShownSystemPanelsOnMainhand then
                    Canvas:PlaceShownSystemPanelsOnMainhand()
                end
            end
            -- Run outside Blizzard's gamepad-navigation call chain. This moves only
            -- the unprotected settings root and never annotates or hooks that frame.
            if C_Timer and C_Timer.After then
                C_Timer.After(0, SettleSystemPanel)
                C_Timer.After(0.10, SettleSystemPanel)
            else
                SettleSystemPanel()
            end
        end
        if Settings and type(Settings.OpenToCategory) == "function"
            and not Canvas._foreverSettingsOpenToCategoryObserved then
            Canvas._foreverSettingsOpenToCategoryObserved = true
            hooksecurefunc(Settings, "OpenToCategory", ObserveOptionsOpening)
        end
        if C_SettingsUtil and type(C_SettingsUtil.OpenSettingsPanel) == "function"
            and not Canvas._foreverOpenSettingsPanelObserved then
            Canvas._foreverOpenSettingsPanelObserved = true
            hooksecurefunc(C_SettingsUtil, "OpenSettingsPanel", ObserveOptionsOpening)
        end
        if type(InterfaceOptionsFrame_OpenToCategory) == "function"
            and not Canvas._foreverLegacyOptionsOpeningObserved then
            Canvas._foreverLegacyOptionsOpeningObserved = true
            hooksecurefunc("InterfaceOptionsFrame_OpenToCategory", ObserveOptionsOpening)
        end
    end

    function Canvas:GetForeverNativeBagDiagnostics()
        if not Offhand.isForever then return nil end
        local roots = {}
        for _, frameName in ipairs(backpackRootNames) do
            local frame = _G[frameName]
            if frame then
                local ok, report = pcall(function()
                    if frame.IsForbidden and frame:IsForbidden() then return "forbidden" end
                    local function Read(method)
                        return type(frame[method]) == "function" and tostring(frame[method](frame)) or "unknown"
                    end
                    local parent = frame.GetParent and frame:GetParent()
                    local frameScale = frame.GetEffectiveScale and frame:GetEffectiveScale()
                    local parentScale = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
                    local left = frame.GetLeft and frame:GetLeft()
                    local bottom = frame.GetBottom and frame:GetBottom()
                    local width = frame.GetWidth and frame:GetWidth()
                    local height = frame.GetHeight and frame:GetHeight()
                    local rect = "unresolved"
                    if left and bottom and width and height and frameScale and parentScale and parentScale > 0 then
                        local factor = frameScale / parentScale
                        rect = string.format("%.0f/%.0f/%.0f/%.0f",
                            left * factor, bottom * factor, width * factor, height * factor)
                    end
                    local db = Offhand.db or {}
                    local owner = db.savedWorkspacePositions and db.savedWorkspacePositions[frameName] and "workspace"
                        or (db.savedMainPositions and db.savedMainPositions[frameName] and "mainhand" or "none")
                    return string.format("shown=%s,visible=%s,alpha=%s,parent=%s,scale=%s,rect=%s,saved=%s",
                        Read("IsShown"), Read("IsVisible"), Read("GetEffectiveAlpha"),
                        parent and parent.GetName and tostring(parent:GetName()) or "unknown",
                        tostring(frameScale or "unknown"), rect, owner)
                end)
                roots[#roots + 1] = frameName .. "={" .. (ok and report or "unresolved") .. "}"
            else
                roots[#roots + 1] = frameName .. "=absent"
            end
        end
        local optionOpen = false
        if IsOptionFrameOpen then
            local ok, value = pcall(IsOptionFrameOpen)
            optionOpen = ok and value and true or false
        end
        local status = string.format(
            "tracked=%s saved=%s menu=%s option=%s panel=%s combat=%s input=%s custom=%s proxy=%s roots=%s",
            IsNativeBackpackTrackedOpen() and "1" or "0",
            GetNativeBackpackWorkspacePosition() and "1" or "0",
            GameMenuFrame and GameMenuFrame.IsShown and GameMenuFrame:IsShown() and "1" or "0",
            optionOpen and "1" or "0",
            IsForeverNativeBagPreservingPanelShown() and "1" or "0",
            IsCombatRestricted() and "1" or "0",
            Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved() and "1" or "0",
            Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon() and "1" or "0",
            foreverNativeBagController and "1" or "0",
            #roots > 0 and table.concat(roots, ",") or "none")
        return status
    end

    local function ClearPendingBagRestore(state)
        state.pendingOpenProfile = nil
        state.pendingOpenAttempts = nil
        state.pendingGameMenuToggle = nil
    end

    -- A B/X close can be followed immediately by /reload, before the proxy's next
    -- OnUpdate has converted the observed native close into persisted state. Honor
    -- that already-completed hardware close at the teardown boundary. We cannot use
    -- raw visibility alone here because Forever may hide open panels before addons
    -- receive PLAYER_LEAVING_WORLD/PLAYER_LOGOUT.
    function Canvas:FinalizeForeverNativeBagStateForTransition()
        if not Offhand.isForever or not Offhand.db then return false end
        local shownName, unreadable
        -- Both forms can exist during a mode change. Prefer the combined
        -- window when both are shown, as in the native backpack root lookup.
        for i = #backpackRootNames, 1, -1 do
            local name = backpackRootNames[i]
            local frame = _G[name]
            if frame then
                local shown = Offhand.CanvasFrameState.ReadForTransition(frame, "IsShown")
                if shown then shownName = name; break end
                if shown == nil then unreadable = true end
            end
        end
        local explicitClose = Canvas._foreverNativeBagExplicitCloseObserved == true
        for frame, state in pairs(foreverNativeBagState) do
            ClearPendingBagRestore(state)
            state.wasShown = false
        end
        -- The lifecycle handler persists the complete panel snapshot immediately
        -- after this reconciliation. Do not write a partial snapshot here, because
        -- single-screen recovery deliberately preserves the last spanned state.
        if not shownName and unreadable and not explicitClose then return true end
        Offhand.db.openWorkspacePanels = Offhand.db.openWorkspacePanels or {}
        for _, rootName in ipairs(backpackRootNames) do
            Offhand.db.openWorkspacePanels[rootName] = nil
        end
        if shownName and GetNativeBackpackWorkspacePosition() then
            Offhand.db.nativeBackpackWorkspaceOpen = true
            Offhand.db.openWorkspacePanels[shownName] = true
        elseif explicitClose then
            Offhand.db.nativeBackpackWorkspaceOpen = nil
        end
        return true
    end

    function Canvas:EnableForeverNativeBagProxy()
        if not Offhand.isForever or not CreateFrame or not UIParent then return false end
        InstallForeverNativeBagCloseObservers()
        InstallForeverOptionsOpeningObservers()
        if foreverNativeBagController then return true end
        foreverNativeBagController = CreateFrame("Frame", "OffhandForeverNativeBagController", UIParent)
        if not foreverNativeBagController or not foreverNativeBagController.SetScript then return false end
        local lastGameMenuShown = GameMenuFrame and GameMenuFrame.IsShown
            and GameMenuFrame:IsShown() or false
        local lastPreservingPanelShown, lastPreservingPanel = IsForeverNativeBagPreservingPanelShown()
        foreverNativeBagController:SetScript("OnUpdate", function(_, elapsed)
            Canvas:RefreshForeverNativeBagTargetEscape()
            local enabled = Offhand.db and Offhand.db.enabled
                and IsSpannedLayoutActive()
                and not (Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon())
            local nativeGamepad = Offhand.Mainhand
                and type(Offhand.Mainhand.IsNativeGamepadInterface) == "function"
                and Offhand.Mainhand:IsNativeGamepadInterface()
            if nativeGamepad then
                -- Mainhand's Gamepad adapter owns the root-only placement and its
                -- independent drag grips in this mode. Retire the older backpack
                -- proxy without interpreting Blizzard's visibility as a close.
                for _, state in pairs(foreverNativeBagState) do
                    if state.handle and state.handle.Hide then state.handle:Hide() end
                    state.dragging = false
                    if state.pendingOpenProfile then
                        ClearPendingBagRestore(state)
                        state.wasShown = false
                    end
                end
                Canvas._foreverNativeBagCloseObserved = nil
                Canvas._foreverNativeBagExplicitCloseObserved = nil
                Canvas._foreverNativeGameMenuToggleObserved = nil
                Canvas._foreverOptionsOpeningObserved = nil
                return
            end
            local inCombat = IsCombatRestricted()
            local gameMenuShown = GameMenuFrame and GameMenuFrame.IsShown
                and GameMenuFrame:IsShown() or false
            local gameMenuChanged = gameMenuShown ~= lastGameMenuShown
            local closeObserved = Canvas._foreverNativeBagCloseObserved == true
            local explicitCloseObserved = Canvas._foreverNativeBagExplicitCloseObserved == true
            local gameMenuToggleObserved = Canvas._foreverNativeGameMenuToggleObserved == true
            local optionsOpeningObserved = Canvas._foreverOptionsOpeningObserved == true
            local inputReserved = Offhand.IsBlizzardInputReserved
                and Offhand:IsBlizzardInputReserved() or false
            local preservingPanelShown, preservingPanel = IsForeverNativeBagPreservingPanelShown()
            local preservingPanelChanged = preservingPanelShown ~= lastPreservingPanelShown
                or preservingPanel ~= lastPreservingPanel
            if preservingPanelShown and preservingPanelChanged
                and Canvas.PlaceShownSystemPanelsOnMainhand then
                Canvas:PlaceShownSystemPanelsOnMainhand()
            end
            local leavingGameMenu = lastGameMenuShown and not gameMenuShown
            -- A direct ToggleGameMenu observation means Escape dismissed the menu;
            -- no delayed system-panel cleanup is coming, so do not hold the bag in
            -- the navigation grace window. A menu button that routes into Settings,
            -- AddOns, or Edit Mode closes the menu without that marker and retains
            -- the short grace until the destination panel becomes observable.
            local leavingGameMenuForPanel = leavingGameMenu and not gameMenuToggleObserved
            local panelTransitionActive = preservingPanelShown
                or preservingPanelChanged or optionsOpeningObserved
                or leavingGameMenuForPanel
            local anyBackpackRootShown, attemptedRestore = false, false
            for _, frameName in ipairs(backpackRootNames) do
                local frame = _G[frameName]
                if frame then
                    local handle, state = EnsureForeverNativeBagHandle(frame)
                    if not inCombat then state.combatPlacementFailed = nil end
                    local shown = enabled and frame.IsShown and frame:IsShown()
                    if shown then anyBackpackRootShown = true end
                    local trackedWorkspaceBag = enabled
                        and GetNativeBackpackWorkspacePosition()
                        and IsNativeBackpackTrackedOpen()

                    -- A pending hide belongs to the profile that saw it. Do
                    -- not apply its close or menu observation to another.
                    if state.pendingOpenProfile and state.pendingOpenProfile ~= Offhand.db then
                        ClearPendingBagRestore(state)
                        state.wasShown = false
                        trackedWorkspaceBag = false
                    end
                    if not shown and state.wasShown and gameMenuToggleObserved
                        and not optionsOpeningObserved and not leavingGameMenuForPanel
                        and not Adapter.CanPreserveBagThroughEscape() then
                        ClearPendingBagRestore(state)
                        ClearNativeBackpackOpenState()
                        trackedWorkspaceBag = false
                    end

                    if not shown and (state.wasShown or state.pendingOpenProfile) and explicitCloseObserved
                        and not optionsOpeningObserved and not gameMenuToggleObserved
                        and not leavingGameMenuForPanel then
                        ClearPendingBagRestore(state)
                        ClearNativeBackpackOpenState()
                        trackedWorkspaceBag = false
                    end

                    if not shown and not state.pendingOpenProfile and trackedWorkspaceBag
                        and Offhand.db.persistentWorkspacePanels ~= false
                        and ((state.wasShown and closeObserved and not explicitCloseObserved)
                            or (state.wasShown and gameMenuChanged)
                            or preservingPanelChanged or optionsOpeningObserved or leavingGameMenuForPanel
                            or (preservingPanelShown and state.wasShown)) then
                        state.pendingOpenProfile = Offhand.db
                        state.pendingOpenAttempts = 0
                        if gameMenuToggleObserved and not gameMenuChanged then
                            state.pendingGameMenuToggle = true
                        end
                    end
                    -- Modal panels can reject bag opens for several frames.
                    -- An intervening manual open also completes the request.
                    if state.pendingOpenProfile and (shown or not trackedWorkspaceBag or Offhand._loggingOut
                        or Offhand.db.persistentWorkspacePanels == false or not CanManagePanelsFromAddon()) then
                        ClearPendingBagRestore(state)
                        state.wasShown = false
                    end
                    if not shown and state.pendingOpenProfile and not inCombat
                        and not inputReserved then
                        state.pendingOpenAttempts = (state.pendingOpenAttempts or 0) + 1
                        local toggleMenu = state.pendingGameMenuToggle
                        state.pendingGameMenuToggle = nil
                        if toggleMenu and not attemptedRestore then
                            if gameMenuShown then
                                if GameMenuFrame and GameMenuFrame.Hide then GameMenuFrame:Hide() end
                            elseif GameMenuFrame and GameMenuFrame.Show then
                                GameMenuFrame:Show()
                            end
                            gameMenuShown = GameMenuFrame and GameMenuFrame.IsShown
                                and GameMenuFrame:IsShown() or false
                        end
                        -- Both pooled roots can observe one transition. They share
                        -- a single opener and one retry opportunity per update.
                        if not attemptedRestore then
                            attemptedRestore = true
                            OpenForeverNativeBackpackThroughBlizzard()
                        end
                        shown = enabled and frame.IsShown and frame:IsShown()
                        local restoredRoot = GetShownNativeBackpackRoot()
                        if restoredRoot then
                            ClearPendingBagRestore(state)
                            if restoredRoot ~= frame then state.wasShown = false end
                        elseif (state.pendingOpenAttempts or 0) >= 5 then
                            ClearPendingBagRestore(state)
                        end
                    end
                    if shown and not inCombat then
                        state.nativeInitialized = true
                        local exactPosition = Offhand.db.savedWorkspacePositions
                            and Offhand.db.savedWorkspacePositions[frameName]
                        if GetNativeBackpackWorkspacePosition()
                            and (not state.wasShown or not exactPosition) then
                            Canvas:PrepareNativeBackpackFrame(frame)
                        end
                        if not state.dragging then RestoreForeverNativeBagRoot(frame) end
                        PositionForeverNativeBagHandle(frame, state)
                        if handle and handle.Show then handle:Show() end
                        if not state.wasShown or (GetNativeBackpackWorkspacePosition()
                            and not IsNativeBackpackTrackedOpen()) then
                            Canvas:SetWorkspacePanelOpen(frame, true)
                        end
                        local okWorkspace, onWorkspace = pcall(IsFrameOnWorkspace, frame)
                        state.wasWorkspaceBackpack = okWorkspace and onWorkspace == true
                        state.wasShown = true
                    else
                        if handle and handle.Hide then handle:Hide() end
                        if shown and inCombat and not inputReserved
                            and CanManagePanelsFromAddon() and not state.dragging then
                            -- Blizzard has finished opening its bag. Correct only
                            -- an allowed root anchor from our independent poll;
                            -- no content, visibility, chrome or saved-state writes.
                            RestoreForeverNativeBagRoot(frame, state)
                        end
                        local systemPanelTransition = Canvas._systemPanelOpeningToken ~= nil
                            or panelTransitionActive
                        if state.wasShown and not shown and state.wasWorkspaceBackpack and enabled
                            and not inCombat and not inputReserved and CanManagePanelsFromAddon() then
                            Canvas:PlaceRemainingSeparateBags()
                        end
                        if state.wasShown and not shown and not state.dragging
                            and not inCombat and not state.pendingOpenProfile
                            and not systemPanelTransition then
                            ClearNativeBackpackOpenState()
                        end
                        if not state.pendingOpenProfile then
                            state.wasShown = shown and true or false
                        end
                    end
                end
            end
            local mainhandBackpack = not GetNativeBackpackWorkspacePosition()
                and Offhand.db and Offhand.db.savedMainPositions
                and (Offhand.db.savedMainPositions.ContainerFrameCombinedBags
                    or Offhand.db.savedMainPositions.ContainerFrame1)
            if enabled and not anyBackpackRootShown and not inCombat and not inputReserved
                and CanManagePanelsFromAddon() and not mainhandBackpack then
                Canvas:PlaceRemainingSeparateBags(true)
            end
            Canvas._foreverNativeBagCloseObserved = nil
            Canvas._foreverNativeBagExplicitCloseObserved = nil
            Canvas._foreverNativeGameMenuToggleObserved = nil
            Canvas._foreverOptionsOpeningObserved = nil
            lastGameMenuShown = gameMenuShown
            lastPreservingPanelShown, lastPreservingPanel = preservingPanelShown, preservingPanel
        end)
        return true
    end

    return {
        IsCombatRestricted = IsCombatRestricted,
        OpenNativeBackpack = OpenForeverNativeBackpackThroughBlizzard,
        IsPreservingPanelShown = IsForeverNativeBagPreservingPanelShown,
        SystemPanelNames = foreverSystemPanelNames,
        InstallOptionsOpeningObservers = InstallForeverOptionsOpeningObservers,
    }
end

