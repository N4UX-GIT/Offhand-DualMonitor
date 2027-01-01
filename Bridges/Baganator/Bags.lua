-- Baganator bag provider (built into Offhand): the former Baganator branches of
-- Core/BagPersistence.lua and Core/CanvasPersistence.lua, moved with unchanged behaviour.
-- Persistent roots: its backpack roots (the backpackRoots name patterns Data.lua beside this
-- file shares, as direct UIParent children) are the third roots the bag persistence engine
-- tries (provider order 90). Persisted root names resolve directly, which is enough for reload
-- restoration before Baganator announces a frame replacement; the one global-table scan runs
-- only in a deep discovery pass (deepDiscovery, after Baganator's own load and after login),
-- and its BackpackFrameChanged and BagShow callbacks carry the ongoing changes. Its roots keep
-- their own native Escape registration and anchor (first in escape order, source label
-- baganator_toggle_observer, selfAnchored), get a drag-stop capture on Forever, are preserved
-- through the Options panel, open through the shared bag toggle it claims, and while Offhand
-- protects one the native bags it parks are closed.
-- Beta 43 (the former Baganator parts of Core/BagPersistence.lua, Core/Init.lua and
-- Core/WorkspaceToggleKeys.lua): a protected root stays protected while a rebuild clears its
-- anchors (rebuildsAnchors), on Forever its own reported hide stands for a native CloseAllBags
-- or an unpaired Escape (reportsRootHide), its visible backpack is the window the stock
-- inventory keys follow while the Baganator global exists (RoutesInventoryBindings), and the
-- Forever panels report prints its "Baganator diagnostics" line (GetPanelDiagnostics).
-- Registered on every client before Baganator exists; the addon's global is read when asked.
-- See README.md.

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.RegisterBridge) ~= "function"
    or type(API.GetBridgeNamespace) ~= "function" then return end
local namespace = API.GetBridgeNamespace("Baganator")
local BACKPACK_ROOTS, IsVendorGlobal = namespace.backpackRoots, namespace.IsVendorGlobal
if type(BACKPACK_ROOTS) ~= "table" or type(IsVendorGlobal) ~= "function" then return end

-- Baganator derives the names of every child region from the backpack root,
-- so this name test alone also catches title text, textures and buttons.
local function IsBaganatorRootName(name)
    if type(name) ~= "string" then return false end
    for _, pattern in ipairs(BACKPACK_ROOTS) do
        if name:match(pattern) then return true end
    end
    return false
end

-- Its actual backpack roots are direct UIParent children.
local function IsBaganatorBackpackRoot(name, frame)
    return IsBaganatorRootName(name) and frame and frame.GetParent
        and frame:GetParent() == UIParent and true or false
end

local function IsBaganatorLoaded()
    local checker = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if not checker then return IsVendorGlobal() end
    local ok, loaded = pcall(checker, "Baganator")
    return ok and loaded == true
end

local function DiscoverBaganatorRoots(register, deep, services)
    local discovered = false
    -- Persisted Baganator root names can also be resolved directly. This is
    -- enough for reload restoration even before Baganator announces a frame
    -- replacement through its callback registry.
    for _, record in ipairs(services.GetSavedRecords()) do
        if type(record) == "table" then
            for name in pairs(record) do
                if IsBaganatorRootName(name) and _G[name] then
                    discovered = register(name, _G[name]) or discovered
                end
            end
        end
    end
    if not deep or not IsBaganatorLoaded() then
        return discovered
    end

    -- Baganator derives root names from its active skin/frame group. A single
    -- lifecycle scan finds roots that predate Offhand's callback subscription;
    -- ongoing changes arrive through BackpackFrameChanged below.
    for name, frame in pairs(_G) do
        if type(name) == "string" and IsBaganatorRootName(name) then
            discovered = register(name, frame) or discovered
        end
    end
    return discovered
end

local callbackServices
local combatCloseTime
local FitOpenedBackpack

local function InstallBaganatorCallbacks(services)
    if callbackServices or not IsBaganatorLoaded() then return callbackServices ~= nil end
    local vendor = _G.Baganator
    local registry = type(vendor) == "table" and vendor.CallbackRegistry
    if API.HasBridgeMethods then
        if not API.HasBridgeMethods("Baganator", "backpack-events", registry, "RegisterCallback") then return nil end
    elseif not registry or type(registry.RegisterCallback) ~= "function" then return nil end
    callbackServices = services
    registry:RegisterCallback("BackpackFrameChanged", function(_, frame)
        combatCloseTime = nil
        if not services.DiscoverEnabled() or not frame or not frame.GetName then return end
        services.RegisterRoot(frame:GetName(), frame)
    end)
    registry:RegisterCallback("BagShow", function()
        if not services.DiscoverEnabled() then return end
        local known
        for name in pairs(services.GetRoots()) do
            if IsBaganatorRootName(name) then known = true; break end
        end
        if not known then
            -- Baganator can create its first frame after PLAYER_LOGIN.
            -- Only request deep discovery until the first root is known.
            C_Timer.After(0, function() services.Discover(true) end)
        end
        if API.IsForeverClient() then
            -- The vendor may show and size the view before or after our listener.
            local function Fit()
                API.CallBridgeFeature("Baganator", "workspaceSeam", FitOpenedBackpack, services)
            end
            if known then Fit() end
            C_Timer.After(0, Fit)
        end
    end)
    if API.IsForeverClient() then
        registry:RegisterCallback("CloseAll", function()
            -- The vendor hides its open root synchronously in this dispatch.
            -- GetTime is shared by both callbacks regardless of listener order.
            combatCloseTime = GetTime()
        end)
    end
    return true
end

local function GetVisibleBaganatorBackpack(roots)
    for name, frame in pairs(roots) do
        if _G[name] == frame and not (frame.IsForbidden and frame:IsForbidden())
            and IsBaganatorBackpackRoot(name, frame) and frame:IsVisible() then return frame end
    end
end

-- Export the current verified root from the same discovery used by Bag Persistence.
-- With several visible vendor roots there is no unique backpack to assign.
local lastZoneRoot
-- Zone placement can be persisted. Review the backpack and inventory
-- provider together. The 879 diff only touched sorting and junk tags.
local zoneVersions = {["878"]="296", ["879"]="296"}
local function GetWorkspaceZoneBackpack()
    if not callbackServices or not IsBaganatorLoaded() or not IsVendorGlobal()
        or not (C_AddOns and C_AddOns.GetAddOnMetadata) then return end
    local dependency = zoneVersions[C_AddOns.GetAddOnMetadata("Baganator", "Version")]
    if not dependency or C_AddOns.GetAddOnMetadata("Syndicator", "Version") ~= dependency then return end
    local roots = callbackServices.GetRoots()
    local visible, only, multiple, cached
    for name, frame in pairs(roots) do
        if _G[name] == frame and type(frame.IsForbidden) == "function" and not frame:IsForbidden()
            and IsBaganatorBackpackRoot(name, frame) and type(frame.IsVisible) == "function" then
            if frame == lastZoneRoot then cached = frame end
            if only then multiple = true else only = frame end
            if frame:IsVisible() then
                if visible then return end
                visible = frame
            end
        end
    end
    lastZoneRoot = visible or cached
    if lastZoneRoot then return lastZoneRoot end
    if not multiple then return only end
end

-- Baganator 876 reopens closed backpacks at its own UIParent corner.
-- Keep that corner and its saved offsets. Only move a workspace backpack
-- that overlaps Mainhand, and relinquish the adjustment after a title drag.
local fitted = {}
local function CanFit()
    return not InCombatLockdown() and not API.IsLoggingOut() and not API.IsInputReserved()
        and not API.IsGeometryTransitionActive() and not (IsMouseButtonDown and IsMouseButtonDown("LeftButton"))
end

FitOpenedBackpack = function(services, opened)
    if not CanFit() or not IsVendorGlobal() or not services.TrackEnabled() then return end
    local frame = GetVisibleBaganatorBackpack(services.GetRoots())
    if opened and opened ~= frame then return end
    local helpers = frame and API.GetOptionsWindowHelpers()
    if not helpers or not helpers.CanLayoutAddonOptions(frame) then return end
    local zones = Offhand.WorkspaceZones
    if zones and zones:IsExternalBackpackZoned(frame) then
        zones:RestoreExternalBackpack(frame)
        return
    end
    local state = fitted[frame]
    if state and helpers.OwnsOptionsPoint(frame, state) then return end
    fitted[frame] = nil
    local m = API.GetOptionsMetrics()
    if not m or m.topologyMode ~= "DUAL_DISPLAY" or m.paddedDualDisplay or m.workspaceRegions then return end
    local p = helpers.ReadWindowPoint(frame)
    if not p or p[2] ~= UIParent or p[1] ~= p[3] then return end
    local l, r, t, b, us, fs = helpers.FrameBounds(frame)
    if not l or l >= r or b >= t or r <= m.gameLeft or l >= m.gameRight
        or t <= m.gameBottom or b >= m.gameTop then return end
    -- Leave an exactly divided window to its owner as well.
    local cx, cy = (l + r) / 2, (t + b) / 2
    if cx <= m.workspaceLeft or cx >= m.workspaceRight or cy <= m.workspaceBottom or cy >= m.workspaceTop then return end
    local dx, dy = m.workspaceRight - r, m.workspaceTop - t
    local left, bottom = m.workspaceLeft - l, m.workspaceBottom - b
    if left > dx or bottom > dy then return end
    dx, dy = math.max(left, math.min(0, dx)), math.max(bottom, math.min(0, dy))
    local applied = {p[1], UIParent, p[3], p[4] + dx * us / fs, p[5] + dy * us / fs}
    if API.UpdateBridgePoint("Baganator", "workspaceSeam", frame, applied) then
        fitted[frame] = {original = p, applied = applied, left = m.workspaceLeft, bottom = m.workspaceBottom,
            right = m.workspaceRight, top = m.workspaceTop}
    end
end

-- Baganator 876's B binding uses SetShown directly, without BagShow.
-- The vendor sizes the bag after OnShow. Queue before core's capture,
-- without replacing its scripts or touching points inside the show stack.
local function ObserveBackpack(name, frame)
    if not API.IsForeverClient() or not frame.HookScript or not frame.IsProtected
        or frame:IsProtected() or (frame.IsForbidden and frame:IsForbidden()) then return end
    frame:HookScript("OnShow", function()
        if not callbackServices or InCombatLockdown() or API.IsLoggingOut() then return end
        C_Timer.After(0, function()
            if _G[name] == frame then
                API.CallBridgeFeature("Baganator", "workspaceSeam", FitOpenedBackpack, callbackServices, frame)
            end
        end)
    end)
end

local function ReleaseWorkspaceFit()
    if not next(fitted) or not CanFit() then return end
    local helpers, m = API.GetOptionsWindowHelpers(), API.GetOptionsMetrics()
    if not helpers then return end
    for frame, state in pairs(fitted) do
        if not m or m.workspaceLeft ~= state.left or m.workspaceBottom ~= state.bottom
            or m.workspaceRight ~= state.right or m.workspaceTop ~= state.top then
            if helpers.CanLayoutAddonOptions(frame) and helpers.OwnsOptionsPoint(frame, state) then
                API.UpdateBridgePoint("Baganator", "workspaceSeam", frame, state.original)
            end
            fitted[frame] = nil
        end
    end
end

local function OpenNativeHandoff(services)
    if not IsBaganatorLoaded() or not IsVendorGlobal() then return end
    local roots = services.GetRoots()
    local visible = GetVisibleBaganatorBackpack(roots)
    if visible then return visible end
    local registry = type(_G.Baganator) == "table" and _G.Baganator.CallbackRegistry
    local api = _G.Syndicator and _G.Syndicator.API
    if not registry or not registry.TriggerEvent or not api or not api.GetCurrentCharacter
        or not api.GetCurrentCharacter() then return "wait" end
    for name, frame in pairs(roots) do
        if _G[name] == frame and not (frame.IsForbidden and frame:IsForbidden())
            and IsBaganatorBackpackRoot(name, frame) then
            -- The vendor selects the active view and refreshes its inventory.
            -- Sending BagShow cannot close a backpack the player already opened.
            registry:TriggerEvent("BagShow")
            return GetVisibleBaganatorBackpack(roots)
        end
    end
    return "wait"
end

local function OpenPassive(services, expected)
    -- Leave other UI interactions alone. Only restore the known backpack when
    -- Forever can announce it without switching from character to UI controls.
    local manager = GamepadMode and GamepadMode.FrameControlsManager
    if not manager or manager.isUIFocused == nil then return "wait" end
    if manager.isUIFocused ~= false or not manager.FrameShown
        or not manager.SkipGamepadAutoFocus or not manager.ReenableGamepadAutoFocus
        or InCombatLockdown() or GetVisibleBaganatorBackpack(services.GetRoots()) then return end
    -- BagShow picks the current view, which can change across a reload.
    for name, root in pairs(services.GetRoots()) do
        if _G[name] == root and IsBaganatorRootName(name) and (not expected or expected == root)
            and ((root.IsForbidden and root:IsForbidden()) or root.skipGamepadAutoFocus ~= nil
                or (root.IsProtected and root:IsProtected())) then return end
    end
    local frame = OpenNativeHandoff(services)
    if not frame or frame == "wait" then return frame end
    if expected and frame ~= expected then return end

    -- Baganator 872 queues its ordinary FrameShown for the next frame. On
    -- Forever 71346 even a non-activating ordinary panel enters UI mode.
    -- Announce this automatic open as a passive popup first. The manager
    -- ignores the duplicate and Baganator's own OnHide unregisters the root.
    manager:SkipGamepadAutoFocus(frame)
    local ok, err = pcall(manager.FrameShown, manager, frame, true, false)
    manager:ReenableGamepadAutoFocus(frame)
    if not ok then error(err) end
    return frame
end

local function OpenAfterCombatClose(frame, hiddenAt, services)
    if hiddenAt ~= combatCloseTime or _G[frame:GetName()] ~= frame then return end
    combatCloseTime = nil
    return OpenPassive(services, frame)
end

-- The Forever panels diagnostics line, printed as "Baganator diagnostics: <text>.".
local function GetBaganatorDiagnostics(services)
    if not IsBaganatorLoaded() or InCombatLockdown() then return end
    local frame = GetVisibleBaganatorBackpack(services.GetRoots())
    local name = frame and frame:GetName()
    local action = GetBindingAction or function() end
    local snapshot = services.GetSavedPosition()
    return string.format("backpack=%s | workspace=%s | escapeExcluded=%s | savedOpen=%s | keepBagKey=%s | B=%s/%s | Escape=%s",
        name or "hidden", tostring(frame and services.IsFrameOnWorkspace(frame) == true or false),
        tostring(frame ~= nil and services.IsEscapeRegistered(frame)), snapshot or "none",
        tostring(services.KeepsBagToggleOpen()), action("B") or "none", action("B", true) or "none",
        action("ESCAPE", true) or "none")
end

local function CloseBaganatorParkedBags(services)
    if not IsBaganatorLoaded() then return end
    local combined = _G.ContainerFrameCombinedBags
    if combined and not (combined.IsForbidden and combined:IsForbidden()) then
        services.CloseParkedNativeBags(combined:GetParent(), 6)
    end
end

-- Baganator 871+ exposes its skinned roots, including inactive views. Keep
-- their anchors independent across view changes. Only a displayed backpack
-- wholly outside both monitors needs a temporary placement.
local paddedRoots, paddedMetrics
local function ObserveSkinFrame(info)
    if info.regionType ~= "ButtonFrame" then return end
    local frame = info.region
    if frame and not frame:IsForbidden() and IsBaganatorBackpackRoot(frame:GetName(), frame) then
        paddedRoots[frame] = paddedRoots[frame] or {}
    end
end

local function RefreshPaddedBackpacks(_, reason)
    if reason == "map" or not API.IsForeverClient() then return end
    if reason ~= "tick" then paddedMetrics = API.GetOptionsMetrics() end
    if InCombatLockdown() then return end
    if not paddedRoots then
        if not (paddedMetrics and paddedMetrics.paddedDualDisplay and IsVendorGlobal()) then return end
        local skins = Baganator and Baganator.API and Baganator.API.Skins
        if API.HasBridgeMethods then
            if not API.HasBridgeMethods("Baganator", "skins", skins, "GetAllFrames", "RegisterListener") then return end
        elseif not skins or type(skins.GetAllFrames) ~= "function" or type(skins.RegisterListener) ~= "function" then return end
        paddedRoots = {}
        for _, info in ipairs(skins.GetAllFrames()) do ObserveSkinFrame(info) end
        skins.RegisterListener(ObserveSkinFrame)
    end
    local helpers = API.GetOptionsWindowHelpers()
    if helpers then
        for frame, state in pairs(paddedRoots) do
            if state.applied or (paddedMetrics and paddedMetrics.paddedDualDisplay) then
                helpers.FitPaddedWindow(frame, state, paddedMetrics, "Baganator")
            end
        end
    end
end

API.RegisterBridge("Baganator", {
    CollectSupport = function(_,probe)
        if not callbackServices then return end
        probe:Frame("bags",GetVisibleBaganatorBackpack(callbackServices.GetRoots()))
        probe:Value("keepOpen",callbackServices.KeepsBagToggleOpen())
    end,
    Refresh = RefreshPaddedBackpacks,
    DisplaySettled = ReleaseWorkspaceFit,
    contract = API.BRIDGE_CONTRACT,
    bagProvider = {
        order = 90,
        IsRoot = IsBaganatorBackpackRoot,
        IsRootName = IsBaganatorRootName,
        Discover = DiscoverBaganatorRoots,
        loadAddon = "Baganator",
        deepDiscovery = true,
        InstallCallbacks = InstallBaganatorCallbacks,
        hookScripts = function(name, frame)
            API.CallBridgeFeature("Baganator", "observeBackpack", ObserveBackpack, name, frame)
            return true
        end,
        -- Baganator owns its native Escape registration and its anchor.
        IsDirectEscapeRoot = IsBaganatorRootName,
        escapeOrder = 10,
        escapeSource = "baganator_toggle_observer",
        selfAnchored = true,
        dragStopCapture = true,
        CloseParkedBags = CloseBaganatorParkedBags,
        panelTransitions = "options",
        -- Baganator replaces the shared bag toggle global.
        ClaimsSharedToggle = IsBaganatorLoaded,
        OpenNativeHandoff = OpenNativeHandoff,
        OpenAfterGamepadReload = OpenPassive,
        OpenAfterCombatClose = OpenAfterCombatClose,
        -- The vendor can briefly clear its anchors during a bag rebuild.
        rebuildsAnchors = true,
        -- Forever Baganator reports its root's actual hide.
        reportsRootHide = true,
        -- Building the item grid alongside the map extends the first HUD redraw.
        deferWithReloadMap = true,
        -- Baganator routes the stock inventory bindings through its backpack,
        -- including the numbered keys. Its hidden Blizzard roots are not targets.
        RoutesInventoryBindings = IsVendorGlobal,
        GetWorkspaceZoneBackpack = GetWorkspaceZoneBackpack,
        PlaceWorkspaceZoneBackpack = function(frame, point)
            return API.UpdateBridgePoint("Baganator", "workspaceZones", frame, point)
        end,
        GetPanelDiagnostics = GetBaganatorDiagnostics,
    },
})
