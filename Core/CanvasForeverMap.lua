-- Forever World Map observation, deferred restoration, and external drag controls.
local _, Offhand = ...
local Adapter = {}
Offhand.CanvasForeverMap = Adapter

local fadeChecked, releaseFade, loggingOut
local releasedFadeRefresh

-- A camera-driving map owner's provider keeps a centered camera following the
-- player (UpdateFollow). state.u is the follow anchor; nil pauses follow, and
-- any other owner pauses it.
function Adapter.UpdateExternalMapFollow(map, state)
    local bridges = Offhand.Bridges
    local owner = Offhand.CanvasCompatibility.GetWorldMapExternalOwner()
    if not (bridges and bridges:CallMap(owner, "UpdateFollow", map, state)) then state.u = nil end
end

-- These reviewed implementations read their own fade preference at runtime.
-- Let their existing update paths apply the change to the map: the bridges'
-- map.fade entries with a read function, in role order. read(map) returns
-- the addon's settings table and, while the addon holds mapFade itself, a
-- holder; key is the preference and opaque its no-fade value; refresh(holder)
-- re-enables the addon's fader after a release.
local addonFades, fadeSource, fadeRevision

-- Keep active overrides when a late provider joins the registry.
local function AddonFades()
    local bridges = Offhand.Bridges
    local revision = bridges and bridges.fadeRevision
    if addonFades and fadeSource == bridges and fadeRevision == revision then return addonFades end
    local previous = {}
    for _, fade in ipairs(addonFades or {}) do previous[fade.entry] = fade end
    addonFades, fadeSource, fadeRevision = {}, bridges, revision
    for _, entry in ipairs(bridges and bridges:GetRoleEntries("map.fade") or {}) do
        if type(entry.read) == "function" then
            addonFades[#addonFades + 1] = previous[entry] or {entry = entry, name = entry.name, read = entry.read, key = entry.key,
                opaque = entry.opaque, refresh = entry.refresh}
        end
    end
    return addonFades
end

function Adapter.SupportsAddonMovementFade(name, map)
    if not map then return false end
    for _, fade in ipairs(AddonFades()) do
        if fade.name == name then
            local ok, db = pcall(fade.read, map)
            return ok and db ~= nil
        end
    end
    return false
end

local function RestoreAddonFade(fade)
    local db = fade.db
    if not db then return end
    if db[fade.key] == fade.opaque then db[fade.key] = fade.previous end
    fade.db, fade.previous = nil, nil
end

local function UpdateAddonFades(map)
    local holdsNativeFade
    for _, fade in ipairs(AddonFades()) do
        local ok, db, holder = pcall(fade.read, map)
        if not ok then db = nil end
        if fade.db ~= db then RestoreAddonFade(fade) end
        if db and db[fade.key] ~= fade.opaque then
            fade.db, fade.previous = db, db[fade.key]
            db[fade.key] = fade.opaque
            if holder then releasedFadeRefresh = {fade = fade, holder = holder} end
        end
        if holder then holdsNativeFade = true end
    end
    return holdsNativeFade
end

local function RefreshReleasedFade(map)
    local pending = releasedFadeRefresh
    if not pending then return end
    if not map then releasedFadeRefresh = nil; return end
    if InCombatLockdown and InCombatLockdown() then return end
    releasedFadeRefresh = nil
    local fade = pending.fade
    local ok, db, activeHolder = pcall(fade.read)
    -- Its own refresh may have hidden the fader while the override was active.
    -- Re-enable it through the vendor for a map that is still open.
    if ok and db and db[fade.key] ~= fade.opaque and activeHolder == pending.holder then
        pcall(fade.refresh, pending.holder)
    end
end

local function ReadMapFade()
    local read = C_CVar and C_CVar.GetCVarBool or GetCVarBool
    if not read then return nil end
    local ok, value = pcall(read, "mapFade")
    if ok and type(value) == "boolean" and not (issecretvalue and issecretvalue(value)) then return value end
end

local function ReleaseNativeFade()
    fadeChecked = false
    if releaseFade and releaseFade() then releaseFade = nil end
end

function Adapter.ReleaseMovementFade(leaving, map)
    if leaving then loggingOut = true end
    ReleaseNativeFade()
    for _, fade in ipairs(AddonFades()) do RestoreAddonFade(fade) end
    RefreshReleasedFade(not leaving and map)
end

function Adapter.UpdateMovementFade(map, spanned)
    if loggingOut then return end
    local canvas = Offhand.Canvas
    local eligible = Offhand.isForever and spanned and map and map.IsShown and map:IsShown()
        and (not map.IsVisible or map:IsVisible())
        and not (map.IsMaximized and map:IsMaximized())
        and not (map.IsForbidden and map:IsForbidden())
        and canvas and canvas.IsFrameOnWorkspace
    local ok, workspace
    if eligible then ok, workspace = pcall(canvas.IsFrameOnWorkspace, map) end
    if not ok or not workspace then
        Adapter.ReleaseMovementFade(false, map)
        return
    end
    -- An addon can hold mapFade itself while its world map is active.
    if UpdateAddonFades(map) then
        ReleaseNativeFade()
        return
    end
    if releaseFade or fadeChecked then return end
    local original = ReadMapFade()
    if original == nil then return end
    fadeChecked = true
    if not original then return end

    -- Blizzard's predicate reads mapFade while moving. Override the CVar only
    -- for the visible workspace map so the protected shared fader stays native.
    local temporary, remove = C_CVar and C_CVar.SetTempCVar, C_CVar and C_CVar.RemoveTempCVar
    if temporary and remove then
        local function RemoveOverride()
            local ok, result = pcall(remove, "mapFade")
            return ok and result ~= false
        end
        local set = pcall(temporary, "mapFade", "0")
        if set and ReadMapFade() == false then
            releaseFade = RemoveOverride
            return
        end
        if set then RemoveOverride() end
    end
    local write = C_CVar and C_CVar.SetCVar or SetCVar
    if not write then return end
    local written, result = pcall(write, "mapFade", "0")
    if written and result ~= false and ReadMapFade() == false then
        releaseFade = function()
            local current = ReadMapFade()
            if current == nil then return false end
            if current then return true end
            local restored, success = pcall(write, "mapFade", "1")
            return restored and success ~= false and ReadMapFade() == true
        end
    end
end

-- Spoken Places attaches its panel and reopen tab to the map's right edge.
-- Constrain the visible attachment without replacing those anchors or saving
-- a different collapsed state in the provider's profile.
local placesClamps = {}

local function PlacesOverlay(frame, active, state, key)
    if not frame then return end
    local strata = frame:GetFrameStrata()
    if active then
        if strata == "LOW" or strata == "MEDIUM" or strata == "HIGH" or strata == "BACKGROUND" then
            state[key] = strata
            frame:SetFrameStrata("DIALOG")
        end
    elseif state[key] then
        if key == "stageStrata" and state.stageLevel then
            if frame:GetFrameLevel() == state.appliedStageLevel then frame:SetFrameLevel(state.stageLevel) end
            state.stageLevel, state.appliedStageLevel = nil, nil
        end
        if strata == "DIALOG" then frame:SetFrameStrata(state[key]) end
        state[key] = nil
    end
end

-- The provider stretches the panel between two points on the same map edge.
-- A map can be taller than its monitor before the player pins or fits it.
local function FitPlacesHeight(frame, metrics, state, factor)
    if frame ~= _G.SpokenPlacesPanel then return end
    local point, edge, relative, x, y = frame:GetPoint(2)
    if point ~= "BOTTOMLEFT" or relative ~= "BOTTOMRIGHT" or not edge then
        state.heightAnchor = nil
        return
    end
    local bottom = state.heightAnchor
    if bottom and (edge ~= bottom.edge or x ~= bottom.x or math.abs(y-bottom.applied) > .01) then
        state.heightAnchor, bottom = nil, nil
    end
    local originalY = bottom and bottom.y or y
    local desired = originalY
    if metrics then
        local topPoint, topEdge, topRelative, _, topY = frame:GetPoint(1)
        if topPoint == "TOPLEFT" and topEdge == edge and topRelative == "TOPRIGHT" then
            local height = edge:GetHeight() * edge:GetEffectiveScale() / frame:GetEffectiveScale()
            desired = math.max(originalY, height + topY - metrics.workspaceHeight * factor)
        end
    end
    if math.abs(y-desired) > .01 then frame:SetPoint(point, edge, relative, x, desired) end
    if desired > originalY + .01 then
        if not bottom or bottom.applied ~= desired then
            state.heightAnchor = {edge=edge, x=x, y=originalY, applied=desired}
        end
    else
        state.heightAnchor = nil
    end
end
local function UpdatePlacesClamp(frame, map, metrics)
    if not frame or frame:IsForbidden() or frame:IsProtected() then return end
    local state = placesClamps[frame]
    local active = metrics and frame:IsVisible() and frame:GetParent() == map
    if not active and not state then return end

    local left, right, top, bottom = frame:GetClampRectInsets()
    if state and (left ~= state.left or right ~= state.right
        or top ~= state.top or bottom ~= state.bottom or not frame:IsClampedToScreen()) then
        -- Another owner changed the clamp. Yield until the map leaves Offhand.
        state.superseded = true
    end
    if not active then
        placesClamps[frame] = nil
        PlacesOverlay(frame, false, state, "strata")
        PlacesOverlay(frame.stage, false, state, "stageStrata")
        FitPlacesHeight(frame, nil, state)
        if state and not state.superseded then
            frame:SetClampRectInsets(unpack(state.original))
            frame:SetClampedToScreen(state.wasClamped)
        end
        return
    end
    if state and state.superseded then return end
    state = state or {original = {left, right, top, bottom}, wasClamped = frame:IsClampedToScreen()}
    local factor = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
    FitPlacesHeight(frame, metrics, state, factor)
    local l = math.min(state.original[1], -metrics.workspaceLeft * factor)
    local r = math.max(state.original[2], (UIParent:GetWidth() - metrics.workspaceRight) * factor)
    local t = math.max(state.original[3], (UIParent:GetHeight() - metrics.workspaceTop) * factor)
    local b = math.min(state.original[4], -metrics.workspaceBottom * factor)
    if math.abs(l-left) > .01 or math.abs(r-right) > .01
        or math.abs(t-top) > .01 or math.abs(b-bottom) > .01 then
        frame:SetClampRectInsets(l, r, t, b)
    end
    if not frame:IsClampedToScreen() then frame:SetClampedToScreen(true) end
    local mapRight, panelLeft = map:GetRight(), frame:GetLeft()
    local overlap = mapRight and panelLeft and mapRight * map:GetEffectiveScale()
        > panelLeft * frame:GetEffectiveScale() + .5
    PlacesOverlay(frame, overlap, state, "strata")
    PlacesOverlay(frame.stage, overlap, state, "stageStrata")
    -- Keep the provider's separately drawn model above its parchment.
    if overlap and frame.stage and state.stageStrata and frame.stage:GetFrameLevel() <= frame:GetFrameLevel() then
        state.stageLevel = state.stageLevel or frame.stage:GetFrameLevel()
        state.appliedStageLevel = frame:GetFrameLevel() + 1
        frame.stage:SetFrameLevel(state.appliedStageLevel)
    end
    -- Read back the client's native floating-point values for ownership checks.
    state.left, state.right, state.top, state.bottom = frame:GetClampRectInsets()
    placesClamps[frame] = state
end

-- The windowed quest list stretches between the map's two right corners.
-- Raise only its lower attachment when the scroll area runs below Offhand.
-- Leave the map provider's chosen scale, window size and position alone.
local questFoot
local function FitQuestList(map, metrics)
    local list = map.QuestLog
    if not list or list ~= _G.QuestMapFrame or list:IsForbidden() or list:IsProtected()
        or list:GetNumPoints() ~= 2 then questFoot = nil; return end
    local topPoint, topFrame, topRelative = list:GetPoint(1)
    local point, relative, corner, x, y = list:GetPoint(2)
    if topPoint ~= "TOPRIGHT" or topFrame ~= map or topRelative ~= "TOPRIGHT"
        or point ~= "BOTTOMRIGHT" or relative ~= map or corner ~= "BOTTOMRIGHT" then
        questFoot = nil
        return
    end
    if questFoot and (questFoot.frame ~= list or math.abs(y - questFoot.applied) > .01) then questFoot = nil end
    local original = questFoot and questFoot.original or y
    local desired = original
    if metrics and list:IsVisible() then
        local factor = list:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local bottom, top = map:GetBottom(), list:GetTop()
        if factor > 0 and bottom and top and top * factor > metrics.workspaceBottom + 24 then
            local mapBottom = bottom * map:GetEffectiveScale() / UIParent:GetEffectiveScale()
            desired = math.max(original, (metrics.workspaceBottom + 3 - mapBottom) / factor)
        end
    end
    if math.abs(y - desired) > .01 then list:SetPoint(point, relative, corner, x, desired) end
    if desired > original + .01 then
        if not questFoot or math.abs(questFoot.applied - desired) > .01 then
            questFoot = {frame = list, original = original, applied = desired}
        end
    else
        questFoot = nil
    end
end

function Adapter.GetDragHandleBounds(map, factor)
    local left, top = map:GetLeft(), map:GetTop()
    if not left or not top then return end
    return left * factor + 8, top * factor,
        math.max(48, ((map.GetWidth and map:GetWidth()) or 610) * factor - 64),
        math.max(18, 28 * factor)
end

function Adapter.Install(Canvas, services)
    local Compatibility = Offhand.CanvasCompatibility
    local FrameState = Offhand.CanvasFrameState
    local SupportsExternalWorldMapEscapeProtection = Compatibility.SupportsExternalWorldMapEscapeProtection
    local ShouldYieldWorldMap = Compatibility.ShouldYieldWorldMap
    local IsForeverWorldMap = FrameState.IsForeverWorldMap
    local GetForeverWorldMapState = FrameState.GetForeverWorldMapState
    local SetPanelDragging = FrameState.SetDragging
    local RegisterSpecialFrame = assert(services.RegisterSpecialFrame, "Missing Forever map service: RegisterSpecialFrame")
    local GetPanelPhysicalPlacement = assert(services.GetPanelPhysicalPlacement, "Missing Forever map service: GetPanelPhysicalPlacement")
    local PlacementMatchesPosition = assert(services.PlacementMatchesPosition, "Missing Forever map service: PlacementMatchesPosition")
    local NotePanelControllerActivity = assert(services.NotePanelControllerActivity, "Missing Forever map service: NotePanelControllerActivity")
    local RestoreSavedPositionAfterShow = assert(services.RestoreSavedPositionAfterShow, "Missing Forever map service: RestoreSavedPositionAfterShow")
    local UnregisterSpecialFrame = assert(services.UnregisterSpecialFrame, "Missing Forever map service: UnregisterSpecialFrame")
    local EvictWorkspacePanelSlot = assert(services.EvictWorkspacePanelSlot, "Missing Forever map service: EvictWorkspacePanelSlot")
    local RestoreWorkspacePosition = assert(services.RestoreWorkspacePosition, "Missing Forever map service: RestoreWorkspacePosition")
    local WithWorkspace = assert(services.WithWorkspace, "Missing Forever map service: WithWorkspace")
    local OnPanelDragStop = assert(services.OnPanelDragStop, "Missing Forever map service: OnPanelDragStop")
    local function NativeGamepadOwnsMap()
        local presentation = Offhand.CanvasMapPresentation
        return presentation and presentation.IsNativeGamepadOwned(Canvas) or false
    end

    local function ReadNativeClosePaths(map)
        local inPanelSlot = Offhand.CanvasPanelLifecycle.OccupiesPanelSlot(map)
        if UISpecialFrames then
            for _, name in pairs(UISpecialFrames) do
                if name == "WorldMapFrame" then return inPanelSlot, true end
            end
        end
        return inPanelSlot, false
    end

    -- A layout-guarding map addon (role map.layoutGuard) replays its own
    -- compact anchor after its layout passes. Its provider guards that replay
    -- (InstallPositionGuard) and fits the map on this observer instead
    -- (UpdateLayout), sharing these map state fields with core: layoutGuard
    -- (set once installed), layoutOpened, layoutPending (a fit waiting for the
    -- next observer pass) and layoutPlacement.
    local layoutServices = {
        NativeGamepadOwnsMap = NativeGamepadOwnsMap,
        ShouldYieldWorldMap = ShouldYieldWorldMap,
        IsDragging = function(map) return FrameState.IsDragging(map) end,
        GetWorkspaceMetrics = function() return Offhand.Viewport and WithWorkspace(Offhand.Viewport:GetMetrics()) end,
        GetSavedMapPositions = function()
            local profile = Offhand.db
            return profile.savedWorkspacePositions and profile.savedWorkspacePositions.WorldMapFrame,
                profile.savedMainPositions and profile.savedMainPositions.WorldMapFrame
        end,
        IsPosition = function(position) return Offhand.CanvasPersistence.IsPosition(position) end,
        ForFrame = function(metrics, map, position)
            if Offhand.WorkspaceRegions then return Offhand.WorkspaceRegions:ForFrame(metrics, map, position) end
            return metrics
        end,
        FitWindow = function(map, metrics, onWorkspace)
            return Offhand.CanvasMapPresentation.FitWindow(map, metrics, onWorkspace)
        end,
        GetPanelPhysicalPlacement = GetPanelPhysicalPlacement,
        ResolveWorkspacePosition = function(...) return Offhand.CanvasPersistence.ResolveWorkspacePosition(...) end,
        ClampWorkspacePoint = function(...) return Offhand.CanvasPersistence.ClampWorkspacePoint(...) end,
    }
    local function LayoutGuard()
        local bridges = Offhand.Bridges
        return bridges and bridges:FirstRoleOwner("map.layoutGuard") or nil
    end

    -- Forever's map-pin sharing path is protected. A drag handler parented to the
    -- World Map, or attached to its native title/close controls, taints the same
    -- widget tree used by Blizzard's Shift-click link insertion. Provide the map's
    -- drag affordance from an independent UIParent child and follow the map by
    -- reading geometry only. The handle never becomes a child or anchor dependent
    -- of WorldMapFrame and no script is installed on any native map object.
    local function QueueForeverWorldMapSettlement(map, state, shown, forcePanelTransaction)
        if not Offhand.isForever or not map or not state then return end
        if NativeGamepadOwnsMap() then
            if not state.nativeGamepad then
                state.nativeGamepad = true
                state.settlementGeneration = (state.settlementGeneration or 0) + 1
                state.resumeSettlement = nil
                state.observedShown = nil
                state.observedMaximized = nil
            end
            return
        end
        state.nativeGamepad = nil
        if shown and map.IsMaximized and map:IsMaximized() then
            if not state.observedMaximized then
                state.settlementGeneration = (state.settlementGeneration or 0) + 1
            end
            state.observedShown, state.observedMaximized = true, true
            return
        elseif state.observedMaximized then
            state.observedMaximized = nil
            if shown then state.observedShown = nil end
        end
        local persistent = Offhand.db and Offhand.db.persistentWorkspacePanels ~= false
        local persistenceChanged = shown and state.observedPersistence ~= persistent
        state.observedPersistence = shown and persistent
        if forcePanelTransaction then
            if not shown then return end
            state.observedShown = true
        elseif state.observedShown == nil then
            state.observedShown = shown
            -- The map begins hidden during login even when the previous session
            -- persisted it as open. Do not reinterpret that construction state as
            -- an explicit close before RestorePersistentFrames gets its turn.
            if not shown then return end
        elseif state.observedShown == shown and not persistenceChanged then
            return
        else
            state.observedShown = shown
        end

        if not shown then
            state.settlementGeneration = (state.settlementGeneration or 0) + 1
            state.resumeSettlement = nil
            Canvas:SetWorkspacePanelOpen(map, false)
            if SupportsExternalWorldMapEscapeProtection(map) and (not Offhand.db or not Offhand.db.enabled
                or Offhand.db.persistentWorkspacePanels == false) then
                RegisterSpecialFrame("WorldMapFrame")
            end
            return
        end

        if SupportsExternalWorldMapEscapeProtection(map) then
            Canvas:PreserveExternalWorldMapOpenState(map)
            return
        end

        state.settlementGeneration = (state.settlementGeneration or 0) + 1
        local generation = state.settlementGeneration
        local function ResumeAfterCombat()
            if generation == state.settlementGeneration and map:IsShown() and not FrameState.IsDragging(map) then
                QueueForeverWorldMapSettlement(map, state, true, true)
            end
        end
        local function Settle()
            if generation ~= state.settlementGeneration
                or NativeGamepadOwnsMap()
                or ShouldYieldWorldMap(map)
                or not Offhand.db or not Offhand.db.enabled
                or not map.IsShown or not map:IsShown()
                or (map.IsMaximized and map:IsMaximized()) then return end
            if InCombatLockdown() then
                if Offhand.RunOrQueueCombat then
                    state.resumeSettlement = ResumeAfterCombat
                    if not state.combatSettlementQueued then
                        state.combatSettlementQueued = true
                        Offhand:RunOrQueueCombat(function()
                            state.combatSettlementQueued = nil
                            local resume = state.resumeSettlement
                            state.resumeSettlement = nil
                            -- Blizzard can run a second native layout after regeneration.
                            -- Start the usual bounded retries on the following frame.
                            if resume then
                                if C_Timer and C_Timer.After then C_Timer.After(0, resume) else resume() end
                            end
                        end)
                    end
                end
                return
            end

            local workspacePosition = Offhand.db.savedWorkspacePositions
                and Offhand.db.savedWorkspacePositions.WorldMapFrame
            local mainPosition = Offhand.db.savedMainPositions
                and Offhand.db.savedMainPositions.WorldMapFrame
            if workspacePosition then Canvas:SetWorkspacePanelOpen(map, true) end
            local savedPosition = workspacePosition or mainPosition
            local zones = Offhand.WorkspaceZones
            local zoned, zoneError
            if zones then zoned, zoneError = zones:Restore(map, "WorldMapFrame") end
            local zoneOverflow = zoneError == "WORKSPACE_ZONES_TOO_SMALL"
            if zoneOverflow then
                RestoreWorkspacePosition(map)
            elseif not zoned then
                if savedPosition then
                    local placement = GetPanelPhysicalPlacement(map)
                    if not PlacementMatchesPosition(placement, savedPosition) then
                        NotePanelControllerActivity("WorldMapFrame", "forever-world-map", "settlement")
                        RestoreSavedPositionAfterShow(map)
                    end
                else
                    Canvas:RescuePanelFromVoid(map)
                end
            end
            Canvas:RepairShownWorkspacePanels(map)
            if Offhand.SpanFonts then Offhand.SpanFonts:RefreshMap(map) end
            local onWorkspace = not zoneOverflow and (zoned or workspacePosition
                or (not mainPosition and Canvas.IsFrameOnWorkspace and Canvas.IsFrameOnWorkspace(map)))
            if onWorkspace and Offhand.db.persistentWorkspacePanels ~= false then
                -- The native window can already open on Offhand before the
                -- user saves a placement. Protect that view without saving it.
                -- ShowUIPanel can reclaim the center slot after the first geometry
                -- restore. Reassert Escape ownership on every delayed settlement.
                UnregisterSpecialFrame("WorldMapFrame")
                EvictWorkspacePanelSlot(map)
            elseif onWorkspace then
                -- A detached map has no UIPanel slot for Blizzard to close.
                local inPanelSlot, specialFrame = ReadNativeClosePaths(map)
                if not inPanelSlot and not specialFrame then RegisterSpecialFrame("WorldMapFrame") end
            end
        end

        -- Never alter WorldMapFrame from ToggleWorldMap/ToggleQuestLog's protected
        -- hardware-action stack. The independent observer notices the visibility
        -- edge on a later frame and settles geometry only after Blizzard returns.
        Settle()
        if C_Timer and C_Timer.After then
            -- UIPanel transactions on Forever can enqueue another layout from a
            -- timer which itself was created by the first layout pass. Scheduling
            -- every repair from this stack only covers the first timer generation
            -- and lets that nested write move the map afterwards. Chain a bounded
            -- series instead, so each pass is able to observe work queued by the
            -- preceding pass without installing a permanent poller.
            local delays = forcePanelTransaction and { 0, 0.10, 0.20, 0.30 }
                or { 0, 0.10 }
            local function Schedule(index)
                local delay = delays[index]
                if delay == nil then return end
                C_Timer.After(delay, function()
                    if generation ~= state.settlementGeneration then return end
                    Settle()
                    Schedule(index + 1)
                end)
            end
            Schedule(1)
        end
    end

    -- Route every completed Blizzard UIPanel transaction through one dispatcher.
    -- Each panel family still has exactly one position writer: the World Map and
    -- Social adapters run their dedicated repair, while the generic pass can only
    -- touch panels assigned to the generic controller.
    local function RepairUIPanelTransaction(exceptFrame, skipBagCapture, includeOpenedFrame)
        if Offhand.isForever and Offhand.db and Offhand.db.enabled
            and not (InCombatLockdown and InCombatLockdown())
            and not NativeGamepadOwnsMap() and exceptFrame
            and (exceptFrame == _G.FlightMapFrame or exceptFrame == _G.TaxiFrame)
            and exceptFrame.IsShown and exceptFrame:IsShown() then
            -- Flight placement must survive a failed/unavailable drag grip.
            -- The native transaction already opened the interaction: recover
            -- its root only, without showing a shell or adding native scripts.
            local name = exceptFrame.GetName and exceptFrame:GetName()
            local db = Offhand.db
            local saved = db and ((db.savedWorkspacePositions and db.savedWorkspacePositions[name])
                or (db.savedMainPositions and db.savedMainPositions[name]))
            if saved then
                RestoreWorkspacePosition(exceptFrame)
            elseif Canvas.PlacePanelOnMainhand then
                -- The shared transaction already has bounded settlement passes.
                -- Do not add per-frame generation markers to this MapCanvas root.
                Canvas:PlacePanelOnMainhand(exceptFrame, nil, nil, true)
            end
        end
        local map = _G.WorldMapFrame
        if IsForeverWorldMap(map) and map.IsShown and map:IsShown() then
            QueueForeverWorldMapSettlement(
                map, GetForeverWorldMapState(map), true, true)
        end
        local peerExcept = exceptFrame
        if includeOpenedFrame and exceptFrame
            and exceptFrame ~= _G.FlightMapFrame and exceptFrame ~= _G.TaxiFrame then
            peerExcept = nil
        end
        Canvas:RepairShownWorkspacePanels(peerExcept, skipBagCapture)
        Canvas:RepairShownSocialCommunityPanels()
    end

    local function RepairAfterPanelHide(closedFrame)
        local function Repair()
            if Offhand._loggingOut or Offhand._openPanelsCapturedForTransition then return end
            RepairUIPanelTransaction(closedFrame, true)
            Canvas:RepairDefaultForeverSlots()
        end
        -- Forever also dispatches TAXIMAP_CLOSED at exit. Let the transition
        -- start before repairing peers or re-showing a native Character panel.
        if not (Offhand.isForever and closedFrame and closedFrame == _G.TaxiFrame) then
            Repair()
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0, Repair)
            C_Timer.After(0.10, Repair)
        end
    end

    local function AttachForeverWorldMapDragHandle(map)
        if not IsForeverWorldMap(map) or not CreateFrame or not UIParent then return false end
        if ShouldYieldWorldMap(map) and not SupportsExternalWorldMapEscapeProtection(map) then return false end
        local state = GetForeverWorldMapState(map)
        if Offhand.Bridges then
            Offhand.Bridges:CallMap(Compatibility.GetWorldMapExternalOwner(), "ObserveUserDrag", map)
        end
        if state.handle then return true end

        local handle = CreateFrame("Frame", nil, UIParent)
        if not handle then return false end
        state.handle = handle

        -- An external mover can still own the mouse as the map crosses the seam.
        -- Observe its physical release on our parked handle, independently of
        -- which native widget receives the matching OnMouseUp.
        if handle.RegisterEvent and handle.SetScript then
            handle:RegisterEvent("GLOBAL_MOUSE_DOWN")
            handle:RegisterEvent("GLOBAL_MOUSE_UP")
            handle:SetScript("OnEvent", function(_, event, button)
                local held = event == "GLOBAL_MOUSE_DOWN"
                if button == "LeftButton" then
                    state.externalLeftHeld = held
                elseif button == "RightButton" then
                    local ok, ctrl = false, false
                    if held and IsControlKeyDown then ok, ctrl = pcall(IsControlKeyDown) end
                    state.externalResizeHeld = held and ok and ctrl or false
                end
            end)
        end

        if handle.SetFrameStrata then handle:SetFrameStrata("TOOLTIP") end
        if handle.SetFrameLevel then handle:SetFrameLevel(10000) end
        if handle.EnableMouse then handle:EnableMouse(false) end
        if handle.RegisterForDrag then handle:RegisterForDrag("LeftButton") end
        -- The overlay moves with the left button. Let the owner's right-click
        -- reach the real title bar, including modifier-based resizing.
        if handle.SetPassThroughButtons then
            local function PassRightButton() handle:SetPassThroughButtons("RightButton") end
            if InCombatLockdown() then Offhand:RunOrQueueCombat(PassRightButton) else PassRightButton() end
        end

        -- Keep the recovery control wholly outside the protected MapCanvas tree.
        -- Its click is a hardware event, so Blizzard's user-action minimize route is
        -- invoked directly from the click rather than from an OnUpdate/timer repair.
        -- The polling code below only reads native map state and positions this
        -- addon-owned button; it never writes to WorldMapFrame.
        local returnButton = CreateFrame("Button", nil, UIParent, "UIPanelButtonTemplate")
        if returnButton then
            state.returnButton = returnButton
            if returnButton.SetFrameStrata then returnButton:SetFrameStrata("TOOLTIP") end
            if returnButton.SetFrameLevel then returnButton:SetFrameLevel(10001) end
            if returnButton.SetSize then returnButton:SetSize(210, 28) end
            if returnButton.SetText then
                local label = Offhand.L and Offhand.L["MAP_RETURN_WINDOWED"]
                returnButton:SetText(label or "Return to Windowed Map")
            end
            if returnButton.SetScript then
                returnButton:SetScript("OnClick", function()
                    if NativeGamepadOwnsMap() or InCombatLockdown()
                        or not map.IsShown or not map:IsShown() then return end
                    if map.IsMaximized and map:IsMaximized() then
                        if map.HandleUserActionMinimizeSelf then
                            map:HandleUserActionMinimizeSelf()
                        elseif map.MaximizeMinimizeFrame and map.MaximizeMinimizeFrame.Minimize then
                            map.MaximizeMinimizeFrame:Minimize()
                        elseif map.Minimize then
                            map:Minimize()
                        end
                    end
                    if not map.IsMaximized or not map:IsMaximized() then
                        Canvas:ConfigureWorldMap()
                        RestoreWorkspacePosition(map)
                    end
                end)
                returnButton:SetScript("OnEnter", function(self)
                    if not GameTooltip then return end
                    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                    GameTooltip:SetText(Offhand.L and Offhand.L["MAP_RETURN_WINDOWED"])
                    if GameTooltip.AddLine then
                        GameTooltip:AddLine(Offhand.L and Offhand.L["MAP_RETURN_WINDOWED_DESC"], 1, 1, 1, true)
                    end
                    GameTooltip:Show()
                end)
                returnButton:SetScript("OnLeave", function()
                    if GameTooltip then GameTooltip:Hide() end
                end)
            end
            if returnButton.Hide then returnButton:Hide() end
        end

        local elapsedSinceUpdate = 1
        local handlePoint, handleX, handleY, handleWidth, handleHeight
        local handleMouseEnabled = false
        local returnVisible, returnX, returnY = false

        -- Keep observing while parked so the next map show is still detected.
        -- The handle is ours, so unchanged geometry needs no frame writes.
        local function PlaceDragHandle(left, top, width, height)
            local enabled = left ~= nil
            local point = enabled and "TOPLEFT" or "BOTTOMLEFT"
            if not enabled then left, top, width, height = -100, -100, 1, 1 end
            if point ~= handlePoint or left ~= handleX or top ~= handleY then
                if handle.ClearAllPoints and handle.SetPoint then
                    handle:ClearAllPoints()
                    handle:SetPoint(point, UIParent, "BOTTOMLEFT", left, top)
                end
                handlePoint, handleX, handleY = point, left, top
            end
            if width ~= handleWidth or height ~= handleHeight then
                if handle.SetSize then handle:SetSize(width, height) end
                handleWidth, handleHeight = width, height
            end
            if enabled ~= handleMouseEnabled then
                if handle.EnableMouse then handle:EnableMouse(enabled) end
                handleMouseEnabled = enabled
            end
        end

        local function SetReturnVisible(visible)
            if not returnButton or returnVisible == visible then return end
            if visible and returnButton.Show then returnButton:Show() end
            if not visible and returnButton.Hide then returnButton:Hide() end
            returnVisible = visible
        end

        local pendingWorkspaceDrop
        local combatPlacementRemaining
        local zoneWidth, zoneHeight, zoneQuestList
        local follow = {}
        local followElapsed = 0
        local function UpdateHandle(_, elapsed)
            local mapShown = Offhand.db and Offhand.db.enabled
                and map.IsShown and map:IsShown()
            local maximized = mapShown and map.IsMaximized and map:IsMaximized()
            if mapShown and not maximized and Offhand.Bridges and Offhand.Bridges:HasRole("map.cameraOwner") then
                followElapsed = followElapsed + elapsed
                if followElapsed >= 0.5 then
                    followElapsed = 0
                    if NativeGamepadOwnsMap() or map:IsForbidden() or not map:IsVisible() then
                        follow.u = nil
                    else
                        Adapter.UpdateExternalMapFollow(map, follow)
                    end
                end
            else
                follow.u, followElapsed = nil, 0
            end
            local layoutGuard = not state.layoutGuard and LayoutGuard()
            if layoutGuard then Offhand.Bridges:CallMap(layoutGuard, "InstallPositionGuard", map, state, layoutServices) end
            if not mapShown then state.layoutOpened, state.layoutPending, state.layoutPlacement = nil, nil, nil end
            QueueForeverWorldMapSettlement(map, state, mapShown and true or false)
            elapsedSinceUpdate = elapsedSinceUpdate + (tonumber(elapsed) or 0)
            if pendingWorkspaceDrop then
                -- A native panel layout can land after the first frame following
                -- mouse-up. Watch only through the next normal handle update.
                local positions = mapShown and Offhand.db.savedWorkspacePositions
                if not positions or positions.WorldMapFrame ~= pendingWorkspaceDrop or maximized
                    or NativeGamepadOwnsMap() or Compatibility.GetWorldMapExternalOwner()
                    or state.layoutGuard then
                    pendingWorkspaceDrop = nil
                elseif not InCombatLockdown() then
                    local placement = GetPanelPhysicalPlacement(map)
                    if placement and not PlacementMatchesPosition(placement, pendingWorkspaceDrop) then
                        RestoreWorkspacePosition(map)
                    end
                    if elapsedSinceUpdate >= 0.10 then pendingWorkspaceDrop = nil end
                end
            end
            local combatCompact = mapShown and not maximized and Offhand.db.keepMapToggleOpen and InCombatLockdown()
            if combatCompact then
                -- Observe the first rendered frame and the short native reflow
                -- that follows. The slower drag-handle poll is visible on open.
                if not state.observedCombatCompact then
                    combatPlacementRemaining = 0.6
                elseif combatPlacementRemaining then
                    combatPlacementRemaining = combatPlacementRemaining - elapsed
                end
                if combatPlacementRemaining and combatPlacementRemaining > 0 then
                    if not NativeGamepadOwnsMap() then Canvas:RepairCombatWorldMapAnchor(map) end
                else
                    combatPlacementRemaining = nil
                end
            else
                combatPlacementRemaining = nil
            end
            state.observedCombatCompact = combatCompact
            if elapsedSinceUpdate < 0.10 and not state.layoutPending then return end
            elapsedSinceUpdate = 0
            layoutGuard = state.layoutGuard and LayoutGuard()
            if layoutGuard then
                Offhand.Bridges:CallMap(layoutGuard, "UpdateLayout", map, state, mapShown, maximized, layoutServices)
            end
            local gamepadOwned = NativeGamepadOwnsMap()
            local zones = Offhand.WorkspaceZones
            if zones then zones:ObserveExternalMap(map, mapShown, maximized) end
            if zones and mapShown and not maximized and not gamepadOwned and not layoutGuard
                and not InCombatLockdown() and not map:IsForbidden() and not ShouldYieldWorldMap(map)
                and zones:HasPanel("WorldMapFrame") then
                local width, height = map:GetWidth(), map:GetHeight()
                local questList = map.ShouldShowQuestLogPanel and map:ShouldShowQuestLogPanel()
                if not (issecretvalue and (issecretvalue(width) or issecretvalue(height) or issecretvalue(questList))) then
                    local changed = zoneWidth and (width ~= zoneWidth or height ~= zoneHeight or questList ~= zoneQuestList)
                    zoneWidth, zoneHeight, zoneQuestList = width, height, questList
                    if changed then QueueForeverWorldMapSettlement(map, state, true, true) end
                end
            else
                zoneWidth, zoneHeight, zoneQuestList = nil, nil, nil
            end
            if (_G.SpokenPlacesPanel or map.QuestLog) and not InCombatLockdown() then
                local metrics
                if mapShown and not maximized and not gamepadOwned and not map:IsForbidden()
                    and Canvas.IsFrameOnWorkspace(map) then
                    metrics = WithWorkspace(Offhand.Viewport:GetMetrics())
                    if metrics and metrics.isSpanned and Offhand.WorkspaceRegions then
                        metrics = Offhand.WorkspaceRegions:ForFrame(metrics, map)
                    end
                end
                local workspace = metrics and metrics.isSpanned and metrics
                FitQuestList(map, workspace)
                UpdatePlacesClamp(_G.SpokenPlacesPanel, map, workspace)
                UpdatePlacesClamp(_G.SpokenPlacesPanelToggle, map, workspace)
            end
            if gamepadOwned then
                SetPanelDragging(map, false)
                -- Keep the invisible observer running so keyboard mode can
                -- resume without a reload. Its hit area remains off screen.
                PlaceDragHandle()
                SetReturnVisible(false)
                return
            end
            if ShouldYieldWorldMap(map) then
                SetPanelDragging(map, false)
                if SupportsExternalWorldMapEscapeProtection(map) then
                    -- Keep the noninteractive observer active to detect later
                    -- show edges while the external addon positions the map.
                    PlaceDragHandle()
                    if not mapShown or maximized then
                        state.externalWorkspace, state.externalPersistence = nil, nil
                        state.externalPanelSlot, state.externalSpecialFrame = nil, nil
                    elseif not InCombatLockdown() and Canvas.IsFrameOnWorkspace then
                        local ok, workspace = pcall(Canvas.IsFrameOnWorkspace, map)
                        local persistent = Offhand.db.persistentWorkspacePanels ~= false
                        if ok then
                            local inPanelSlot, specialFrame
                            if workspace and persistent then inPanelSlot, specialFrame = ReadNativeClosePaths(map) end
                            -- An external owner can retain the same geometry while Blizzard
                            -- puts the map back into a native close path.
                            if state.externalWorkspace ~= workspace or state.externalPersistence ~= persistent
                                or (inPanelSlot and not state.externalPanelSlot)
                                or (specialFrame and not state.externalSpecialFrame) then
                                local _, deferred = Canvas:PreserveExternalWorldMapOpenState(map)
                                if deferred then return end -- retry the transition after physical release
                                state.externalWorkspace, state.externalPersistence = workspace, persistent
                                if workspace and persistent then inPanelSlot, specialFrame = ReadNativeClosePaths(map) end
                            end
                            -- Record the resulting state so a refused detach is
                            -- retried only after a new layout or ownership change.
                            state.externalPanelSlot, state.externalSpecialFrame = inPanelSlot, specialFrame
                        end
                    end
                elseif handle.Hide then
                    if handle.EnableMouse then handle:EnableMouse(false) end
                    handleMouseEnabled = false
                    handle:Hide()
                end
                SetReturnVisible(false)
                return
            end
            state.externalWorkspace, state.externalPersistence = nil, nil
            state.externalPanelSlot, state.externalSpecialFrame = nil, nil

            if returnButton then
                if maximized and not InCombatLockdown() then
                    local metrics = Offhand.Viewport and WithWorkspace(Offhand.Viewport:GetMetrics())
                    if metrics and metrics.isSpanned and returnButton.ClearAllPoints and returnButton.SetPoint then
                        local centerX = (metrics.gameLeft + metrics.gameRight) / 2
                        local topY = metrics.gameTop - 20
                        if centerX ~= returnX or topY ~= returnY then
                            returnButton:ClearAllPoints()
                            returnButton:SetPoint("TOP", UIParent, "BOTTOMLEFT", centerX, topY)
                            returnX, returnY = centerX, topY
                        end
                    end
                    SetReturnVisible(true)
                else
                    SetReturnVisible(false)
                end
            end

            if not mapShown or maximized or not map.GetLeft or not map.GetTop then
                PlaceDragHandle()
                return
            end

            local parentScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
            local mapScale = (map.GetEffectiveScale and map:GetEffectiveScale()) or parentScale
            local factor = parentScale > 0 and mapScale / parentScale or 1
            PlaceDragHandle(Adapter.GetDragHandleBounds(map, factor))
        end

        if handle.SetScript then
            handle:SetScript("OnUpdate", UpdateHandle)
            -- A fast title drag can cross the threshold and end in the same
            -- frame. StartMoving then sees the release point as its origin.
            -- Keep the initial grip on our own handle, never on MapCanvas.
            local press, grip
            local function CanDrag()
                return Offhand.db and Offhand.db.enabled and not InCombatLockdown()
                    and not NativeGamepadOwnsMap() and not ShouldYieldWorldMap(map)
                    and map:IsShown() and not (map.IsMaximized and map:IsMaximized())
            end
            local function ReadGrip()
                local x, y = GetCursorPosition()
                local scale = map:GetEffectiveScale()
                if scale > 0 then
                    return {x=x, y=y, left=map:GetLeft(), top=map:GetTop(), scale=scale}
                end
            end
            handle:SetScript("OnMouseDown", function(_, button)
                press = nil
                if button == "LeftButton" and GetCursorPosition and CanDrag() then
                    local ok, point = pcall(ReadGrip)
                    if ok then press = point end
                end
            end)
            local function CompleteShortDrag(origin)
                local last = ReadGrip()
                if not last or last.scale ~= origin.scale
                    or math.abs(last.left-origin.left)*last.scale > 1
                    or math.abs(last.top-origin.top)*last.scale > 1 then return end
                local dx, dy = last.x-origin.x, last.y-origin.y
                if math.max(math.abs(dx), math.abs(dy)) < 5 then return end
                local x, y = origin.left + dx/last.scale, origin.top + dy/last.scale
                map:ClearAllPoints()
                map:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
            end
            handle:SetScript("OnDragStart", function()
                if FrameState.IsDragging(map) then return end
                grip = nil
                pendingWorkspaceDrop = nil
                if not CanDrag() then press = nil; return end
                state.layoutPending, state.layoutPlacement = nil, nil
                local started = pcall(function()
                    map:SetMovable(true)
                    map:SetClampedToScreen(false)
                    map:StartMoving()
                end)
                grip, press = started and press or nil, nil
                SetPanelDragging(map, started)
            end)
            local stoppedInCombat
            local function FinishDrag()
                if not FrameState.IsDragging(map) then return end
                local stopped = stoppedInCombat or pcall(map.StopMovingOrSizing, map)
                stoppedInCombat = nil
                if not stopped then
                    grip = nil
                    SetPanelDragging(map, false)
                    return
                end
                local origin = grip
                grip = nil
                if not CanDrag() or Offhand._loggingOut then
                    SetPanelDragging(map, false)
                    return
                end
                if origin then pcall(CompleteShortDrag, origin) end
                OnPanelDragStop(map, true)
                UpdateHandle(nil, 1)
                if Offhand.db and Offhand.db.savedWorkspacePositions then
                    pendingWorkspaceDrop = Offhand.db.savedWorkspacePositions.WorldMapFrame
                end
            end
            handle:SetScript("OnDragStop", function()
                if FrameState.IsDragging(map) then
                    if InCombatLockdown() then
                        grip = nil -- never replay a cursor delta after lockdown
                        -- A native gesture can finish immediately when the frame explicitly
                        -- permits movement. Commit its placement after lockdown in either case.
                        if map.CanChangeProtectedState and map.IsAnchoringRestricted then
                            local ok, allowed = pcall(function()
                                return map.IsProtected and map:IsProtected() == false and map:CanChangeProtectedState() == true
                                    and map:IsAnchoringRestricted() == false
                                    and not (map.IsForbidden and map:IsForbidden())
                            end)
                            if ok and allowed then stoppedInCombat = pcall(map.StopMovingOrSizing, map) end
                        end
                        Offhand:RunOrQueueCombat(FinishDrag)
                    else
                        FinishDrag()
                    end
                end
            end)
        end
        if handle.Show then handle:Show() end
        UpdateHandle(nil, 1)
        return true
    end

    return {
        RepairUIPanelTransaction = RepairUIPanelTransaction,
        RepairAfterPanelHide = RepairAfterPanelHide,
        AttachDragHandle = AttachForeverWorldMapDragHandle,
    }
end

