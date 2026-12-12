-- Canvas panel close policy and reversible Blizzard panel registration.
local _, Offhand = ...
local Lifecycle = {}
Offhand.CanvasPanelLifecycle = Lifecycle

function Lifecycle.OccupiesPanelSlot(frame)
    if not frame or not GetUIPanel then return false end
    return GetUIPanel("left") == frame or GetUIPanel("center") == frame
        or GetUIPanel("right") == frame or GetUIPanel("doublewide") == frame
        -- Forever's CloseWindows also dismisses this slot. A map returning
        -- to windowed mode can still be registered there.
        or (Offhand.isForever == true and frame == _G.WorldMapFrame and GetUIPanel("fullscreen") == frame
            and type(frame.IsMaximized) == "function" and not frame:IsMaximized())
end

function Lifecycle.ObserveTBCPanelHide(Canvas, frame)
    local registry = Offhand.CanvasPanelRegistry
    if not registry.IsTBCPanelRuntime() or not frame or not Offhand.db or not Offhand.db.enabled then return end
    local state = Offhand.CanvasFrameState
    if state and state.IsEvicting and state.IsEvicting(frame) then return end
    pcall(function()
        if frame.IsForbidden and frame:IsForbidden() then return end
        local name = frame.GetName and frame:GetName()
        if not name or registry.GetPositionRoot(frame) ~= frame
            or not (Offhand.db.savedWorkspacePositions and Offhand.db.savedWorkspacePositions[name]) then return end
        if frame.IsShown and not frame:IsShown() then Canvas:SetWorkspacePanelOpen(frame, false) end
    end)
end

function Lifecycle.InstallTBCOpenStateTracking(Canvas)
    if not Offhand.CanvasPanelRegistry.IsTBCPanelRuntime()
        or Canvas.tbcPanelHideObserverHooked or not hooksecurefunc or not HideUIPanel then return end
    Canvas.tbcPanelHideObserverHooked = true
    hooksecurefunc("HideUIPanel", function(frame) Lifecycle.ObserveTBCPanelHide(Canvas, frame) end)
end

function Lifecycle.CaptureTBCPanelOpenState(Canvas)
    local registry = Offhand.CanvasPanelRegistry
    local db = Offhand.db
    if not registry.IsTBCPanelRuntime() or not db or not db.enabled then return end
    local viewport = Offhand.Viewport
    local ok, metrics = false, nil
    if viewport and viewport.GetMetrics then ok, metrics = pcall(viewport.GetMetrics, viewport) end
    if not ok or not metrics or not metrics.isSpanned then return end
    -- Sample once from Init's first transition event, before viewport cleanup.
    -- Logical IsShown survives a hidden UIParent; explicitly closed frames do not.
    for name in pairs(db.savedWorkspacePositions or {}) do
        local frame = _G[name]
        if registry.IsContextBoundPanel(name) then
            Canvas:SetWorkspacePanelOpen(name, false)
        elseif frame then
            pcall(function()
                if frame.IsForbidden and frame:IsForbidden() then return end
                if registry.GetPositionRoot(frame) ~= frame or not frame.IsShown then return end
                Canvas:SetWorkspacePanelOpen(name, frame:IsShown() and true or false)
            end)
        end
    end
    if Offhand.CanvasBackpackState and Offhand.CanvasBackpackState.CaptureTBCBagIDs then
        Offhand.CanvasBackpackState.CaptureTBCBagIDs(Canvas)
    end
end

local tbcSlotState = setmetatable({}, { __mode = "k" })
function Lifecycle.UpdateTBCWorkspacePanelSlots(nativeFrame)
    local toc = tonumber(Offhand.tocVersion) or 0
    if Offhand.isForever or toc < 20500 or toc >= 20600
        or (InCombatLockdown and InCombatLockdown())
        or type(SetUIPanelAttribute) ~= "function" then return end
    local db = Offhand.db or {}
    local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
    local enabled = db.enabled and db.independentWorkspacePanels ~= false
        and db.persistentWorkspacePanels ~= false and metrics and metrics.isSpanned
    for _, name in ipairs({"WorldMapFrame", "SpellBookFrame"}) do
        local frame = _G[name]
        local registration = UIPanelWindows and UIPanelWindows[name]
        if frame and registration and frame.GetAttribute then
            pcall(function()
                if frame.IsForbidden and frame:IsForbidden() then return end
                local compatibility = Offhand.CanvasCompatibility
                local external = name == "WorldMapFrame" and compatibility
                    and compatibility.ShouldYieldWorldMap and compatibility.ShouldYieldWorldMap(frame)
                local workspace = enabled and frame ~= nativeFrame and not external
                    and db.savedWorkspacePositions and db.savedWorkspacePositions[name]
                    and not (name == "WorldMapFrame" and frame.IsMaximized and frame:IsMaximized())
                local state = tbcSlotState[frame]
                local function Read(key)
                    if frame:GetAttribute("UIPanelLayout-defined") then
                        return frame:GetAttribute("UIPanelLayout-" .. key)
                    end
                    return registration[key]
                end
                local function RestoreOwned()
                    for _, key in ipairs({"pushable", "allowOtherPanels"}) do
                        if state.applied[key] and Read(key) == 1 and state[key] ~= 1 then
                            SetUIPanelAttribute(frame, key, state[key])
                        end
                        state.applied[key] = nil
                    end
                end
                if workspace then
                    if not state then
                        state = {pushable=Read("pushable"), allowOtherPanels=Read("allowOtherPanels"), applied={}}
                        tbcSlotState[frame] = state
                    end
                    if state.yielded then return end
                    for _, key in ipairs({"pushable", "allowOtherPanels"}) do
                        if state.applied[key] and Read(key) ~= 1 then
                            state.yielded = true
                            RestoreOwned()
                            return
                        end
                    end
                    -- Native left/center slots can coexist when neither window
                    -- is exclusive and at least one is pushable. Keep area and
                    -- secure registration intact so native layout still runs.
                    for _, key in ipairs({"pushable", "allowOtherPanels"}) do
                        if Read(key) ~= 1 then SetUIPanelAttribute(frame, key, 1) end
                        state.applied[key] = true
                    end
                elseif state then
                    RestoreOwned()
                    tbcSlotState[frame] = nil
                end
            end)
        end
    end
end

local function ReadRetailBagID(frame)
    local ok, id = pcall(frame.GetBagID or frame.GetID, frame)
    if ok and not (issecretvalue and issecretvalue(id)) and type(id) == "number" then return id end
end

function Lifecycle.InstallClosePolicy(Canvas, services)
    local IsFrameOnWorkspace = services.IsFrameOnWorkspace
    local ShouldYieldFrameToExternalOwner = Offhand.CanvasCompatibility.ShouldYieldFrameToExternalOwner
    local IsForeverNativeContainerName = Offhand.CanvasBackpackState.IsForeverContainerName
    local explicitCombinedBagClose = false
    local toc = tonumber(Offhand.tocVersion) or 0
    local tbcPanelRuntime = not Offhand.isForever and toc >= 20500 and toc < 20600

    -- Do not register in the shared Escape dispatcher, even via securecallfunction:
    -- live Retail tests produced SpellStopCasting taint with both registrations.
    -- The captured native CloseAllWindows still looks up CloseWindows dynamically.
    -- Filter only that later cleanup boundary, without ending/reopening sessions.
    if (Offhand.isRetail or tbcPanelRuntime) and not Offhand.isForever and type(CloseWindows) == "function"
        and type(GetUIPanel) == "function" and type(HideUIPanel) == "function"
        and not Canvas.workspaceCloseWindowsInstalled then
        local nativeCloseWindows = CloseWindows
        Canvas.workspaceCloseWindowsInstalled = true
        CloseWindows = function(ignoreCenter, frameToIgnore, context)
            if context ~= nil or InCombatLockdown() or not Offhand.db or not Offhand.db.enabled
                or Offhand.db.persistentWorkspacePanels == false
                or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved())
                or (Offhand.Mainhand and Offhand.Mainhand.IsControllerLayout and Offhand.Mainhand:IsControllerLayout()) then
                return nativeCloseWindows(ignoreCenter, frameToIgnore, context)
            end
            -- Preserve native transactions with an explicit ignored frame.
            if tbcPanelRuntime and frameToIgnore ~= nil then
                return nativeCloseWindows(ignoreCenter, frameToIgnore, context)
            end
            local metrics = Offhand.Viewport and Offhand.Viewport:GetMetrics()
            if not metrics or not metrics.isSpanned then
                return nativeCloseWindows(ignoreCenter, frameToIgnore, context)
            end
            local registry = Offhand.CanvasPanelRegistry
            local function Keep(frame)
                if not frame then return false end
                local ok, keep = pcall(function()
                    frame = registry.GetPositionRoot(frame)
                    if frame.IsForbidden and frame:IsForbidden() then return false end
                    if tbcPanelRuntime then
                        local name = frame.GetName and frame:GetName()
                        if registry.IsContextBoundPanel(name)
                            or (frame == _G.WorldMapFrame and frame.IsMaximized and frame:IsMaximized())
                            or (Offhand.CanvasCompatibility.ShouldYieldWorldMap
                                and Offhand.CanvasCompatibility.ShouldYieldWorldMap(frame)) then return false end
                    end
                    return frame.IsShown and frame:IsShown()
                        and (not frame.IsVisible or frame:IsVisible())
                        and not ShouldYieldFrameToExternalOwner(frame) and IsFrameOnWorkspace(frame)
                end)
                return ok and keep
            end
            local slots, hasWorkspace = {}, false
            for _, slot in ipairs({"left", "center", "right", "doublewide", "fullscreen"}) do
                local frame = GetUIPanel(slot)
                slots[#slots + 1] = {slot=slot, frame=frame}
                if Keep(frame) then hasWorkspace = true end
            end
            if not hasWorkspace then return nativeCloseWindows(ignoreCenter, frameToIgnore, context) end
            local closed, visited = false, {}
            for _, entry in ipairs(slots) do
                local frame = entry.frame
                local nativeIgnore = frame == frameToIgnore and entry.slot ~= "doublewide" and entry.slot ~= "fullscreen"
                if frame and not visited[frame] and not nativeIgnore and not Keep(frame) then
                    visited[frame] = true
                    local area
                    if tbcPanelRuntime then
                        area = frame.GetAttribute and frame:GetAttribute("UIPanelLayout-area")
                        local name = frame.GetName and frame:GetName()
                        if area == nil and UIPanelWindows and UIPanelWindows[name] then area = UIPanelWindows[name].area end
                    elseif GetUIPanelAttribute then area = GetUIPanelAttribute(frame, "area") end
                    local ignore = entry.slot == "center" and ignoreCenter and area == "center"
                    if not ignore and frame.IsShown and frame:IsShown() then
                        HideUIPanel(frame, UIPANEL_SKIP_SET_POINT, UIPANEL_SKIP_SHOWN_CHECK)
                        closed = true
                    end
                end
            end
            -- Preserve special workspace roots too, without editing the native list.
            for _, name in ipairs(UISpecialFrames or {}) do
                local frame = _G[name]
                if frame and not visited[frame] and not Keep(frame)
                    and not (frame.IsForbidden and frame:IsForbidden()) and frame.IsShown and frame:IsShown() then
                    visited[frame] = true
                    frame:Hide()
                    closed = true
                end
            end
            if closed and UpdateUIPanelPositions then UpdateUIPanelPositions() end
            return closed
        end
    end

    function Canvas:GetRecoveryPolicyDiagnostics()
        if InCombatLockdown() then return "deferred:combat" end
        local registry = Offhand.CanvasPanelRegistry
        local entries = {"EscapeRoute=" .. (self.workspaceCloseWindowsInstalled and "panel-cleanup-filter"
            or ((Offhand.isRetail or tbcPanelRuntime) and "native-unavailable" or "legacy"))}
        for _, name in ipairs({"PVEFrame", "GroupFinderFrame", "LFDParentFrame", "PlayerSpellsFrame",
            "ProfessionsBookFrame", "ProfessionsFrame"}) do
            local ok, status = pcall(function()
                local frame = _G[name]
                if not frame then return "absent" end
                if frame.IsForbidden and frame:IsForbidden() then return "forbidden" end
                local root = registry.GetPositionRoot(frame)
                if root ~= frame then return "child-of:" .. tostring(root:GetName()) end
                local visible = frame.IsShown and frame:IsShown() and (not frame.IsVisible or frame:IsVisible())
                local where = visible and (IsFrameOnWorkspace(frame) and "workspace" or "mainhand-or-outside") or "hidden"
                local registered = UIPanelWindows and UIPanelWindows[name] ~= nil
                return where .. ",registered:" .. tostring(registered)
                    .. ",reload:" .. (registry.IsContextBoundPanel(name) and "native-interaction" or "eligible")
                    .. ",escape:" .. (registry.RequiresNativePanelRegistration(name) and (Offhand.isRetail or tbcPanelRuntime)
                        and not self.workspaceCloseWindowsInstalled and "native-lifecycle"
                        or (Offhand.db and Offhand.db.persistentWorkspacePanels ~= false and "independent-panels" or "disabled"))
            end)
            entries[#entries + 1] = name .. "=" .. (ok and status or "unavailable")
        end
        if self.lastGatherReport then entries[#entries + 1] = "LastGather=" .. table.concat(self.lastGatherReport, ",") end
        return table.concat(entries, " | ")
    end

    local function HandleCustomCloseAllBags(originalFunc, ...)
        if explicitCombinedBagClose then return originalFunc(...) end
        if InCombatLockdown() then return originalFunc(...) end
        if not Offhand.db or not Offhand.db.enabled or Offhand.db.persistentWorkspacePanels == false then
            return originalFunc(...)
        end
        
        local closedAny = false
        local framesToCheck = {}
        local hasCustomBags = Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon()
        if not hasCustomBags then
            for i = 1, NUM_CONTAINER_FRAMES or 13 do
                table.insert(framesToCheck, _G["ContainerFrame"..i])
            end
            if _G.ContainerFrameCombinedBags then
                table.insert(framesToCheck, _G.ContainerFrameCombinedBags)
            end
        end
        
        for _, f in ipairs(framesToCheck) do
            if f and f.IsShown and f:IsShown() then
                local name = f.GetName and f:GetName()
                if name then
                    local isWs = (Offhand.db.savedWorkspacePositions and Offhand.db.savedWorkspacePositions[name]) or IsFrameOnWorkspace(f)
                    if not isWs then
                        if f.Hide then f:Hide() end
                        closedAny = true
                    end
                end
            end
        end
        
        if closedAny then return true else return false end
    end

    -- Retail's combined-bag setting change calls the native close functions inside
    -- a transactional rebuild and asserts that every previous bag really closed.
    -- Its higher-level CloseAllWindows guard already preserves workspace bags on
    -- Escape, so never replace either low-level close entry point on Retail.
    if not Offhand.isForever and not Offhand.isRetail
        and C_Container and C_Container.CloseAllBags
        and not _G.Offhand_Original_C_Container_CloseAllBags then
        _G.Offhand_Original_C_Container_CloseAllBags = C_Container.CloseAllBags
        C_Container.CloseAllBags = function(...)
            return HandleCustomCloseAllBags(_G.Offhand_Original_C_Container_CloseAllBags, ...)
        end
    end


    if not Offhand.isForever and not tbcPanelRuntime and CloseAllWindows and not _G.Offhand_OriginalCloseAllWindows then
        _G.Offhand_OriginalCloseAllWindows = CloseAllWindows
        CloseAllWindows = function(ignoreCenter, context)
            if context ~= nil then return _G.Offhand_OriginalCloseAllWindows(ignoreCenter, context) end
            local activeWorkspaceFrames = {}
            local retailBagIDs = {}
            local closedBags = false
            local hasCustomBags = Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon()
            
            local function TrackFrame(f)
                if not f or not f.IsShown or not f:IsShown() then return end
                if ShouldYieldFrameToExternalOwner(f) then return end
                local name = f.GetName and f:GetName()
                if name and Offhand.CanvasPanelRegistry.IsContextBoundPanel(name) then return end
                for _, existing in ipairs(activeWorkspaceFrames) do
                    if existing == f then return end
                end
                if IsFrameOnWorkspace(f) then
                    table.insert(activeWorkspaceFrames, f)
                    if Offhand.isRetail and name and _G[name] == f
                        and (name == "ContainerFrameCombinedBags" or name:match("^ContainerFrame%d+$")) then
                        -- Capture the equipped bag, not the reusable frame number. A native
                        -- close can return the same frame to the pool before this call returns.
                        retailBagIDs[f] = not hasCustomBags and not Offhand.CanvasCompatibility.ShouldYieldNativeContainer(f, name)
                            and ReadRetailBagID(f) or false
                    end
                end
            end

            local restoredSpecialFrames = {}
            local restoredUIPanels = {}
            
            if not ignoreCenter and not InCombatLockdown() and Offhand.db and Offhand.db.enabled and Offhand.db.persistentWorkspacePanels ~= false then
                -- 1. Track standard bags ONLY if no custom bag addon is controlling them
                if not hasCustomBags then
                    local standardBags = {}
                    for i = 1, NUM_CONTAINER_FRAMES or 13 do table.insert(standardBags, _G["ContainerFrame"..i]) end
                    if _G.ContainerFrameCombinedBags then table.insert(standardBags, _G.ContainerFrameCombinedBags) end
                    
                    for _, f in ipairs(standardBags) do
                        if f and f.IsShown and f:IsShown() then
                            if IsFrameOnWorkspace(f) or (Offhand.db.savedWorkspacePositions and Offhand.db.savedWorkspacePositions[f:GetName() or ""]) then
                                TrackFrame(f)
                            else
                                if f.Hide then f:Hide() end
                                closedBags = true
                            end
                        end
                    end
                end
                
                -- 2. Track known saved workspace panels
                if Offhand.db.savedWorkspacePositions then
                    for name, _ in pairs(Offhand.db.savedWorkspacePositions) do
                        TrackFrame(_G[name])
                    end
                end
                
                -- 3. Track ALL UISpecialFrames
                if UISpecialFrames then
                    for _, name in ipairs(UISpecialFrames) do
                        TrackFrame(_G[name])
                    end
                end
                
                -- 4. Track ALL UIPanelWindows
                if UIPanelWindows then
                    for name, _ in pairs(UIPanelWindows) do
                        TrackFrame(_G[name])
                    end
                end
                
                -- 5. Strip them out of the Blizzard engine so Hide() is never called!
                for _, f in ipairs(activeWorkspaceFrames) do
                    local name = f.GetName and f:GetName()
                    if name then
                        -- Temporarily remove from UISpecialFrames
                        if UISpecialFrames then
                            for i = #UISpecialFrames, 1, -1 do
                                if UISpecialFrames[i] == name then
                                    table.insert(restoredSpecialFrames, name)
                                    table.remove(UISpecialFrames, i)
                                end
                            end
                        end
                        -- Temporarily remove from UIPanelWindows
                        if UIPanelWindows and UIPanelWindows[name] and UIPanelWindows[name].area then
                            restoredUIPanels[name] = UIPanelWindows[name].area
                            UIPanelWindows[name].area = nil
                        end
                    end
                end
                
                if #activeWorkspaceFrames > 0 then
                    ignoreCenter = true -- Bypass native C_Container.CloseAllBags()
                end
            end
            
            -- Pre-scan ALL UI panels to see their EXACT state before CloseAllWindows runs
            local statesBefore = {}
            if not InCombatLockdown() then
                if UISpecialFrames then
                    for _, name in ipairs(UISpecialFrames) do
                        local f = _G[name]
                        if f and f.IsShown and f:IsShown() then statesBefore[name] = true end
                    end
                end
                if UIPanelWindows then
                    for name, _ in pairs(UIPanelWindows) do
                        local f = _G[name]
                        if f and f.IsShown and f:IsShown() then statesBefore[name] = true end
                    end
                end
                if not hasCustomBags then
                    for i = 1, NUM_CONTAINER_FRAMES or 13 do
                        local f = _G["ContainerFrame"..i]
                        if f and f.IsShown and f:IsShown() then statesBefore[f:GetName()] = true end
                    end
                end
            end
            
            local closedAny = _G.Offhand_OriginalCloseAllWindows(ignoreCenter)
            
            -- Post-scan: Did anything on the main screen actually close?
            if not InCombatLockdown() and closedAny then
                local legitimateClose = false
                local function CheckLegitimateClose(name)
                    local f = _G[name]
                    if f and statesBefore[name] and not f:IsShown() then
                        local isWs = false
                        for _, w in ipairs(activeWorkspaceFrames) do
                            if w == f then isWs = true; break end
                        end
                        -- A legitimate close is a frame not on the workspace that was physically visible to the user
                        if not isWs and f.GetEffectiveAlpha and f:GetEffectiveAlpha() > 0.05 then
                            local left, bottom, width, height = f:GetRect()
                            if left and bottom and width and height and width > 1 and height > 1 then
                                local scale = f:GetEffectiveScale() or 1
                                local fLeft, fBottom = left * scale, bottom * scale
                                local fRight, fTop = fLeft + (width * scale), fBottom + (height * scale)
                                
                                local pWidth = (UIParent:GetWidth() or 0) * (UIParent:GetEffectiveScale() or 1)
                                local pHeight = (UIParent:GetHeight() or 0) * (UIParent:GetEffectiveScale() or 1)
                                
                                -- Simple bounding box collision with the total UIParent bounds
                                if fLeft < pWidth and fRight > 0 and fBottom < pHeight and fTop > 0 then
                                    legitimateClose = true
                                end
                            end
                        end
                    end
                end
                
                if UISpecialFrames then
                    for _, name in ipairs(UISpecialFrames) do CheckLegitimateClose(name) end
                end
                if UIPanelWindows and not legitimateClose then
                    for name, _ in pairs(UIPanelWindows) do CheckLegitimateClose(name) end
                end
                if not legitimateClose and not hasCustomBags then
                    for i = 1, NUM_CONTAINER_FRAMES or 13 do CheckLegitimateClose("ContainerFrame"..i) end
                end
                
                -- If the ONLY things that closed were our activeWorkspaceFrames, then we SPOOF the return value to false!
                -- This perfectly guarantees ToggleGameMenu will open the Game Menu on the first Escape.
                if not legitimateClose and #activeWorkspaceFrames > 0 then
                    closedAny = false
                end
            end
            
            if not InCombatLockdown() then
                -- Put everything back!
                if UISpecialFrames then
                    for _, name in ipairs(restoredSpecialFrames) do
                        table.insert(UISpecialFrames, name)
                    end
                end
                if UIPanelWindows then
                    for name, area in pairs(restoredUIPanels) do
                        UIPanelWindows[name].area = area
                    end
                end
                
                -- Failsafe (in case something bypassed the tables and closed anyway)
                for _, f in ipairs(activeWorkspaceFrames) do
                    local bagID = retailBagIDs[f]
                    if bagID ~= nil then
                        -- OpenBag validates the bag, chooses its current presentation and
                        -- initializes the item buttons before showing it. A plain Show
                        -- could leave stale slot IDs or expose an empty bag shell.
                        if bagID and OpenBag then
                            local shown = f:IsShown()
                            if not (issecretvalue and issecretvalue(shown)) then
                                local currentID = shown and ReadRetailBagID(f)
                                if (not shown or (currentID and currentID ~= bagID))
                                    and (not IsBagOpen or not IsBagOpen(bagID)) then
                                    OpenBag(bagID)
                                end
                            end
                        end
                    elseif f.Show and not f:IsShown() then
                        f:Show()
                    end
                end
            end
            
            return closedAny or closedBags
        end
    end

    if not Offhand.isForever and not Offhand.isRetail
        and CloseAllBags and not _G.Offhand_OriginalCloseAllBags then
        _G.Offhand_OriginalCloseAllBags = CloseAllBags
        CloseAllBags = function(...)
            return HandleCustomCloseAllBags(_G.Offhand_OriginalCloseAllBags, ...)
        end
    end

    local function HookCombinedBagCloseButton(frame, name)
        if not frame or name ~= "ContainerFrameCombinedBags" then return end
        if IsForeverNativeContainerName(name) then return end
        local closeButton = frame.CloseButton or _G[name .. "CloseButton"]
        if not closeButton or not closeButton.HookScript or closeButton._OffhandExplicitCloseHooked then return end

        closeButton._OffhandExplicitCloseHooked = true
        closeButton:HookScript("PreClick", function()
            explicitCombinedBagClose = true
            Canvas:SetWorkspacePanelOpen(frame, false)
            -- Do not leave the bypass armed if Blizzard aborts the click before
            -- PostClick. The native close runs synchronously between these scripts.
            if C_Timer and C_Timer.After then
                C_Timer.After(0, function()
                    explicitCombinedBagClose = false
                end)
            end
        end)
        closeButton:HookScript("PostClick", function()
            explicitCombinedBagClose = false
        end)
    end
    return HookCombinedBagCloseButton
end

function Lifecycle.InstallModality(Canvas, services)
    local IsFrameOnWorkspace = services.IsFrameOnWorkspace
    local CanManagePanelsFromAddon = services.CanManagePanelsFromAddon
    local RegisterSpecialFrame = services.RegisterSpecialFrame
    local UnregisterSpecialFrame = services.UnregisterSpecialFrame
    local IsBackpackRoot = Offhand.CanvasBackpackState.IsRoot
    local IsContextBoundPanel = Offhand.CanvasPanelRegistry.IsContextBoundPanel
    local RequiresNativePanelRegistration = Offhand.CanvasPanelRegistry.RequiresNativePanelRegistration
    local GetExternalOwnerFrames = Offhand.CanvasCompatibility.GetExternalOwnerFrames
    local State = Offhand.CanvasFrameState
    local IsPanelEvicting = State.IsEvicting
    local SetPanelEvicting = State.SetEvicting
    local SetPanelDragging = State.SetDragging
    local EvictWorkspacePanelSlot, DemodalizePanel, RemodalizePanel
    local originalAreas = {}
    function Canvas:HasDetachedPanelRegistration(name)
        return not Offhand.isForever and not IsContextBoundPanel(name) and originalAreas[name] ~= nil
    end

    -- A workspace panel can still occupy one of Blizzard's active UIPanel slots
    -- even after it has been removed from UISpecialFrames. Escape closes that slot
    -- independently. Detach only the already-saved workspace panel; do not alter
    -- UIPanelWindows or any secure layout attributes (especially on Forever).
    EvictWorkspacePanelSlot = function(frame)
        if Offhand._loggingOut or Offhand._openPanelsCapturedForTransition
            or not frame or not GetUIPanel or not HideUIPanel or IsPanelEvicting(frame)
            or (InCombatLockdown and InCombatLockdown()) then return false end
        if not CanManagePanelsFromAddon() then return false end
        local name = frame.GetName and frame:GetName()
        -- NPC and world-interaction panels must remain in Blizzard's active
        -- UIPanel slot. Evicting one uses a native HideUIPanel followed by a direct
        -- frame:Show(), which is safe for ordinary menus but severs the interaction
        -- lifecycle of panels such as AuctionHouseFrame. The frame can look open
        -- after the drag while Blizzard considers the interaction closed; after
        -- its X button is used, the next NPC click then plays the native sound but
        -- has no valid panel transaction to display. These panels still keep their
        -- saved Offhand anchor and restore it from OnShow, while Escape and native
        -- close behavior remain Blizzard-owned.
        if name and RequiresNativePanelRegistration(name) then
            Lifecycle.UpdateTBCWorkspacePanelSlots()
            return false
        end
        -- Native bag frames own pooled item buttons whose lifecycle is driven by
        -- Blizzard's bag APIs. A HideUIPanel + direct Show cycle can reveal only the
        -- shell and leave UpdateNewItemList with missing item buttons.
        if IsBackpackRoot(name) then return false end
        if not Lifecycle.OccupiesPanelSlot(frame) then return false end

        -- Keep Blizzard's scripts installed. Replacing even an unchanged protected
        -- World Map handler taints later quest-pin acquisition on Forever. The
        -- re-entrancy flag makes Offhand's secure post-hooks ignore this deliberate
        -- hide/show cycle while Blizzard vacates the UIPanel slot normally.
        SetPanelEvicting(frame, true)
        pcall(function() HideUIPanel(frame, 1) end)
        if frame.Show then frame:Show() end
        SetPanelEvicting(frame, false)
        return true
    end


    DemodalizePanel = function(frame)
          if not frame then return end
          local name = frame:GetName()
          if not name then return end
          -- Positioning an interaction panel must preserve its native registry
          -- and layout attributes as well as avoiding the hide/show eviction.
          if RequiresNativePanelRegistration(name) then
              Lifecycle.UpdateTBCWorkspacePanelSlots()
              return
          end

          -- Forever's panel registry, layout attributes and shared movement fader
          -- feed protected map and Gamepad UI execution paths.
          if Offhand.isForever then return end

          if frame == WorldMapFrame and PlayerMovementFrameFader
              and PlayerMovementFrameFader.RemoveFrame then
              pcall(function() PlayerMovementFrameFader.RemoveFrame(WorldMapFrame) end)
          end

          if UIPanelWindows and UIPanelWindows[name] then
              if name == "CharacterFrame" or name == "WorldMapFrame" then
                  if not originalAreas[name] then
                      originalAreas[name] = { isAreaNil = true, val = UIPanelWindows[name].area }
                  end
                  -- Retail lazily copies UIPanelWindows metadata onto the frame.
                  -- Materialize it before clearing area so WorldMapFrame retains
                  -- maximizePoint; deleting the whole registry entry first makes
                  -- MaximizeUIPanel call SetPoint(nil).
                  if name == "WorldMapFrame" and SetUIPanelAttribute then
                      pcall(function() SetUIPanelAttribute(frame, "area", nil) end)
                  end
                  UIPanelWindows[name].area = nil
              else
                  if not originalAreas[name] then
                      originalAreas[name] = { isAreaNil = false, val = UIPanelWindows[name] }
                  end
                  UIPanelWindows[name] = nil
              end
          end
        if SetUIPanelAttribute then
            pcall(function() SetUIPanelAttribute(frame, "area", nil) end)
        end
        local isWs = (Offhand.db and Offhand.db.savedWorkspacePositions and Offhand.db.savedWorkspacePositions[name]) or IsFrameOnWorkspace(frame)
        if isWs and (Offhand.db and Offhand.db.persistentWorkspacePanels ~= false) then
            UnregisterSpecialFrame(name)
        else
            RegisterSpecialFrame(name)
        end
    end

    RemodalizePanel = function(frame)
          if not frame then return end
          Lifecycle.UpdateTBCWorkspacePanelSlots(frame)
          local name = frame:GetName()
          if not name then return end
          if IsContextBoundPanel(name) or Offhand.isForever then return end

          if frame == WorldMapFrame and PlayerMovementFrameFader and PlayerMovementFrameFader.AddDeferredFrame then
              pcall(function()
                  PlayerMovementFrameFader.AddDeferredFrame(
                      WorldMapFrame, .5, 1.0, 0.5,
                      function() return not WorldMapFrame:IsMaximized() end)
              end)
          end

          UnregisterSpecialFrame(name)
          if originalAreas[name] then
              if UIPanelWindows then
                  if originalAreas[name].isAreaNil then
                      if UIPanelWindows[name] then UIPanelWindows[name].area = originalAreas[name].val end
                  else
                      UIPanelWindows[name] = originalAreas[name].val
                  end
              end
              if SetUIPanelAttribute then
                  local area = originalAreas[name].isAreaNil and originalAreas[name].val or (originalAreas[name].val and originalAreas[name].val.area)
                  pcall(function() SetUIPanelAttribute(frame, "area", area) end)
              end
          end
      end

    -- Hand the frames an external owner keeps (panels.externalOwner) back to it.
    function Canvas:RelinquishExternalOwnerFrames()
        local names = GetExternalOwnerFrames()
        if not names then return false end
        for _, name in ipairs(names) do
            local frame = _G[name]
            if frame then
                SetPanelDragging(frame, false)
                local handle = frame._OffhandHandle
                if handle and handle._OffhandSyntheticPanelDragHandle and handle.Hide then
                    handle:Hide()
                end
                if originalAreas[name] then RemodalizePanel(frame) end
            end
        end
        return true
    end
    return EvictWorkspacePanelSlot, DemodalizePanel, RemodalizePanel
end

