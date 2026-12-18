-- Exercise quit, process restart, and a later Companion span as one sequence.
-- Only the saved account and character tables cross the simulated process boundary.
local noop = function() end
StaticPopupDialogs, SlashCmdList = {}, {}
GetBuildInfo = function() return "1.60.1", "71037", "", 16001 end
GetScreenWidth = function() return 1920 end
InCombatLockdown = function() return false end
UIParent = { GetEffectiveScale = function() return 1 end }
UIPanelWindows = { WorldMapFrame = {}, CharacterFrame = {}, SocialUIFrame = {} }

local function panel(name)
    local frame = { shown = false, opens = 0 }
    function frame:GetName() return name end
    function frame:IsShown() return self.shown end
    frame.IsVisible = frame.IsShown
    function frame:GetWidth() return 160 end
    function frame:GetHeight() return 180 end
    frame.ClearAllPoints = noop
    function frame:SetPoint(_, _, _, x, y) self.x, self.y = x, y end
    function frame:Show()
        self.shown = true; self.opens = self.opens + 1
        if self.OnShow then self:OnShow() end
    end
    function frame:Hide()
        self.shown = false
        if self.OnHide then self:OnHide() end
    end
    return frame
end

local function startSession(spanned)
    local addon, timers, dispatch = {}, {}, nil
    local metrics = { isSpanned = spanned, workspaceLeft = 0, workspaceRight = 1440,
        workspaceBottom = 0, workspaceTop = 600, workspaceWidth = 1440, workspaceHeight = 600,
        gameLeft = 1440, gameRight = 3360, gameBottom = 0, gameTop = 1080 }
    local time = 0
    GetTime = function() return time end
    local function later(delay, callback)
        local timer = { due = time + delay, run = callback }
        function timer:Cancel() self.cancelled = true end
        timers[#timers + 1] = timer
        return timer
    end
    local function settle()
        local count = 0
        while #timers > 0 do
            count = count + 1
            assert(count < 100, "workspace restore must settle")
            local first = 1
            for i = 2, #timers do
                if timers[i].due < timers[first].due then first = i end
            end
            local timer = table.remove(timers, first)
            time = timer.due
            if not timer.cancelled then timer.run() end
        end
    end
    C_Timer = { After = later, NewTimer = later }
    CreateFrame = function(_, name)
        return { RegisterEvent = noop, SetScript = function(_, script, fn)
            if name == "OffhandEventFrame" and script == "OnEvent" then dispatch = fn end
        end }
    end
    WorldMapFrame = panel("WorldMapFrame")
    ContainerFrameCombinedBags = panel("ContainerFrameCombinedBags")
    CharacterFrame, SocialUIFrame = panel("CharacterFrame"), panel("SocialUIFrame")
    C_Map = { OpenWorldMap = function() WorldMapFrame:Show() end }
    OpenAllBags = function() ContainerFrameCombinedBags:Show() end
    for line in io.lines("Offhand_Forever.toc") do
        local path = line:gsub("\\", "/"):gsub("%s+$", "")
        if path == "Core/Init.lua" or path == "Core/ClientRuntime.lua" or path:match("^Core/Canvas.*%.lua$") then
            assert(loadfile(path))("Offhand", addon)
        end
    end
    addon.db = OffhandDB
    addon.Viewport = { GetMetrics = function() return metrics end }
    -- Geometry and notice rendering have their own suites. The real Init event
    -- handler, visibility decisions, bag opener and panel queue run here.
    addon.ApplyFullLayout = noop
    addon.RefreshCompanionNoticeState = noop
    addon.RefreshMainhandLayoutAttention = noop
    return function(event, ...) dispatch(nil, event, ...) end, settle, metrics, addon
end

local function restartWith(spanAtLogin, mapOpen, bagOpen, characterOpen)
    OffhandDB = {
        enabled = true, firstRunComplete = true, savedMainPositions = {},
        savedWorkspacePositions = { WorldMapFrame = {x=20, y=500}, ContainerFrameCombinedBags = {x=300, y=500},
            CharacterFrame = {x=10, y=300}, SocialUIFrame = {x=400, y=300} },
        openWorkspacePanels = {},
    }
    OffhandCharDB = {}
    local beforeQuit = startSession(true)
    if mapOpen then WorldMapFrame:Show() end
    if characterOpen then CharacterFrame:Show() end
    if bagOpen then
        ContainerFrameCombinedBags:Show()
        Offhand.Canvas:SetWorkspacePanelOpen(ContainerFrameCombinedBags, true)
    end
    beforeQuit("PLAYER_LOGOUT")
    local event, settle, metrics = startSession(spanAtLogin)
    event("PLAYER_ENTERING_WORLD", true, false)
    settle()
    if not spanAtLogin then
        assert(not WorldMapFrame:IsShown() and not ContainerFrameCombinedBags:IsShown()
            and not CharacterFrame:IsShown(), "saved windows must wait for the workspace")
        metrics.isSpanned = true
        event("DISPLAY_SIZE_CHANGED")
        event("UI_SCALE_CHANGED")
        settle()
    end
    assert(WorldMapFrame.opens == (mapOpen and 1 or 0), "map must follow the state saved at quit")
    assert(ContainerFrameCombinedBags.opens == (bagOpen and 1 or 0), "bag must follow the state saved at quit")
    assert((Offhand.Canvas.nativeBagRestoreRequests or 0) == (bagOpen and 1 or 0),
        "only automatic native open requests count")
    assert(CharacterFrame.opens == (characterOpen and 1 or 0), "Character must follow the state saved at quit")
    assert(SocialUIFrame.opens == 0, "having a saved position must not reopen a closed panel")
end

for _, spanned in ipairs({ false, true }) do
    restartWith(spanned, true, true, true)
    restartWith(spanned, false, false, false)
    restartWith(spanned, true, false, true)
    restartWith(spanned, false, true, false)
end

-- A saved backpack can become stale between scheduling and the bag timer.
local function delayedBagRestore(change, mode)
    OffhandDB = {enabled=true, firstRunComplete=true, savedMainPositions={},
        savedWorkspacePositions={ContainerFrameCombinedBags={x=300, y=500}},
        openWorkspacePanels={ContainerFrameCombinedBags=true}}
    OffhandCharDB = {}
    local dispatch, settle, metrics, addon = startSession(true)
    local restricted, lockdown = false, false
    local oldLockdown = InCombatLockdown
    InCombatLockdown = function() return lockdown end
    addon.MainhandGeometry = {IsPlayerCombatRestricted=function() return restricted or lockdown end}
    addon.Canvas:RestorePersistentFrames(mode)
    local function close()
        addon.Canvas:SetWorkspacePanelOpen(ContainerFrameCombinedBags, false)
    end
    if change == "close" then close()
    elseif change == "unspan" then metrics.isSpanned = false
    elseif change == "profile" then
        addon.db = {enabled=true, nativeBackpackWorkspaceOpen=true, savedWorkspacePositions={}}
    elseif change == "off" then addon.db.restoreWorkspaceOnReload = false
    elseif change == "input" then addon.IsBlizzardInputReserved = function() return true end
    elseif change == "provider" then addon.HasCustomBagAddon = function() return true end
    elseif change == "logout" then addon._loggingOut = true
    elseif change == "unit" then restricted = true
    else lockdown = true end
    settle()
    local function check(n)
        assert(ContainerFrameCombinedBags.opens == n and (addon.Canvas.nativeBagRestoreRequests or 0) == n,
            change .. " should leave " .. n .. " automatic bag opens")
    end
    check(0)
    if change == "combat-close" then close() end
    if change == "combat-provider" then addon.HasCustomBagAddon = function() return true end end
    if change == "logout" then InCombatLockdown = oldLockdown return end
    restricted, lockdown = false, false
    dispatch("PLAYER_REGEN_ENABLED")
    if change == "combat-reenter" then lockdown = true end
    settle()
    if change == "combat-reenter" then check(0) lockdown = false end
    dispatch("PLAYER_REGEN_ENABLED")
    settle()
    check((change == "combat" or change == "unit" or change == "combat-reenter") and 1 or 0)
    InCombatLockdown = oldLockdown
end

for _, change in ipairs({"close", "combat", "combat-close", "combat-provider", "combat-reenter",
    "unit", "profile", "unspan", "off", "input", "provider", "logout"}) do
    delayedBagRestore(change, "reload")
    delayedBagRestore(change, "lock")
end

-- On restored-window login, OpenMap 0.8.15 can reset an unreachable saved
-- title. Exercise the actual login, display debounce, reopen and vendor apply.
local function restartWithOpenMap(alreadyShown, savedOpen, vendorPoint, lastPosition, docked)
    local saved = lastPosition and {x=122, y=396, canvasWidth=1440, canvasHeight=600}
    OffhandDB = {enabled=true, firstRunComplete=true, savedMainPositions={},
        savedWorkspacePositions={WorldMapFrame=saved}, openWorkspacePanels={WorldMapFrame=savedOpen},
        externalMapAutoFitOwner=false}
    OffhandCharDB = {}
    local event, settle, metrics, addon = startSession(false)
    local expectedX, expectedY = 122, 396
    if lastPosition == "secondary" then
        assert(loadfile("Core/WorkspaceRegions.lua"))("Offhand", addon)
        saved.regionId, saved.regionX, saved.regionY = "upper", .25, .75
        metrics.primaryWorkspaceRegion = "lower"
        metrics.workspaceRegions = {{id="lower",x=0,y=0,width=1440,height=600},
            {id="upper",x=200,y=600,width=1200,height=800}}
        expectedX, expectedY = 500, 1200
    end
    C_AddOns = {IsAddOnLoaded=function(name) return name=="OpenMap" end}
    dofile("tests/support/core-bridges.lua").Load(addon, {"Bridges/OpenMap/Data.lua", "Bridges/OpenMap/Contract.lua",
        "Bridges/OpenMap/Recovery.lua", "Bridges/OpenMap/Map.lua", "Bridges/OpenMap/Init.lua"})
    local map = WorldMapFrame
    local db = {enabled=true, window=vendorPoint or false, windowSize=false, windowScale=.8}
    local applies = 0
    local function Apply()
        applies = applies + 1
        map.x = db.window and db.window[3] * db.windowScale or 1600
        map.y = db.window and db.window[4] * db.windowScale or 500
    end
    local module = {enabled=true, db=db}
    function module:WindowOptions(opts, get, set, off)
        opts.windowScale = {min=.5,max=1.6,step=.05,disabled=off,
            set=function(info, v) set(info, v); Apply() end}
    end
    OpenMapDB, OpenMapAPI = {worldmap=db}, {major=1,version=4}
    if docked then OpenMapAPI.IsWindowHeld=function() return docked end end
    OpenMap = {version="v0.8.15", GetModule=function() return module end}
    map.IsForbidden, map.IsMaximized = function() return false end, function() return false end
    map.GetScale, map.GetEffectiveScale = function() return .8 end, function() return .8 end
    map.OnShow = Apply
    addon.Canvas.IsFrameOnWorkspace = function(frame) return frame.x and frame.x < metrics.gameLeft end
    if alreadyShown then map:Show() end
    event("PLAYER_ENTERING_WORLD", true, false)
    settle()
    assert(db.window==(vendorPoint or false) and map.opens==(alreadyShown and 1 or 0))
    metrics.isSpanned = true
    event("DISPLAY_SIZE_CHANGED")
    event("UI_SCALE_CHANGED")
    settle()
    assert(not next(addon.Bridges.errors), next(addon.Bridges.errors))
    if docked then
        assert(map.opens==0 and db.window==false, "late span opened the map while an external dock held it closed")
        docked=false
        addon.Canvas:RestorePersistentFrames("reload")
    end
    assert(map.opens==((alreadyShown or savedOpen) and 1 or 0))
    if vendorPoint then
        assert(db.window==vendorPoint and map.x==1600, "a valid OpenMap Mainhand save wins")
    elseif savedOpen and saved then
        assert(map.x==expectedX and map.y==expectedY and db.windowScale==.8 and db.windowSize==false,
            "restore the saved Offhand point at the owner's scale on the first span")
        db.window={"TOPLEFT","BOTTOMLEFT",2000,625}
        Apply()
        local count=applies
        addon.Canvas:RestorePersistentFrames()
        assert(applies==count and map.x==1600, "a later repair must respect a new vendor move")
    else
        assert(db.window==false, "a missing position or closed workspace map cannot seed vendor geometry")
    end
end
restartWithOpenMap(false,true,nil,true)
restartWithOpenMap(true,true,nil,true)
restartWithOpenMap(false,true,nil,"secondary")
restartWithOpenMap(false,true,{"TOPLEFT","BOTTOMLEFT",2000,625},true)
restartWithOpenMap(false,true,nil,false)
restartWithOpenMap(false,false,nil,true)
restartWithOpenMap(false,true,nil,true,true)
C_AddOns, OpenMap, OpenMapAPI, OpenMapDB = nil, nil, nil, nil

-- A reload after changing the enabled addons creates fresh vendor frames.
-- Use the actual native logout capture and the bag provider's login events.
local vendorRoot = "Baganator_CategoryViewBackpackViewFrameTest"
local function startBagSession(owner, spanned)
    local realBaganator = owner == "Baganator" or owner == "conflict"
    C_AddOns = {IsAddOnLoaded = function(name)
        return (realBaganator and name == "Baganator") or (owner == "conflict" and name == "BetterBags")
    end}
    local callbacks = {}
    Baganator = owner == "shim" and {DaylightUI = true} or nil
    _G[vendorRoot] = nil
    local vendorShows = 0
    if realBaganator then
        local bag = panel(vendorRoot)
        bag.x, bag.y = 1860, 600
        function bag:GetParent() return UIParent end
        function bag:GetLeft() return self.x end
        function bag:GetTop() return self.y end
        function bag:HookScript(script, fn) self[script] = fn end
        bag.GetEffectiveScale = UIParent.GetEffectiveScale
        _G[vendorRoot] = bag
        Baganator = {CallbackRegistry = {
            RegisterCallback = function(_, event, fn) callbacks[event] = fn end,
            TriggerEvent = function(_, event)
                if event == "BagShow" then
                    vendorShows = vendorShows + 1
                    bag:Show()
                    if callbacks.BagShow then callbacks.BagShow() end
                end
            end,
        }}
    end
    Syndicator = realBaganator and {API = {GetCurrentCharacter = function() return "TestCharacter" end}} or nil
    local initEvent, settle, metrics, addon = startSession(spanned)
    local bagEvent
    local originalCreateFrame = CreateFrame
    CreateFrame = function()
        return {RegisterEvent = noop, SetScript = function(_, _, fn) bagEvent = fn end}
    end
    assert(loadfile("Core/BagPersistence.lua"))("Offhand", addon)
    CreateFrame = originalCreateFrame
    assert(loadfile("Core/HUDCompatibility.lua"))("Offhand", addon)
    dofile("tests/support/core-bridges.lua").Load(addon, {
        "Bridges/Baganator/Data.lua", "Bridges/Baganator/Bags.lua", "Bridges/BetterBags/Data.lua"})
    -- Position calculations and frame hooks have dedicated bag persistence tests.
    addon.Canvas.IsFrameOnWorkspace = function(frame) return frame.x and frame.x < metrics.gameLeft end
    function addon.Canvas:RestoreWorkspacePosition(frame)
        local pos = addon.db.savedWorkspacePositions[frame:GetName()]
        if pos then frame.x, frame.y = pos.x, pos.y end
    end
    C_Timer.NewTicker = noop
    bagEvent(nil, "PLAYER_LOGIN")
    local function event(name, ...)
        initEvent(name, ...)
        bagEvent(nil, name, ...)
    end
    return event, settle, metrics, function() return vendorShows end
end

local function reloadWithBaganator(nativeState, newOwner, previousOwner)
    OffhandDB = {enabled = true, firstRunComplete = true, savedMainPositions = {}, savedWorkspacePositions = {},
        openWorkspacePanels = {}}
    OffhandCharDB = {}
    local logout = startBagSession(previousOwner or "stock", true)
    local native = ContainerFrameCombinedBags
    local position = {x = 300, y = 500}
    native.x, native.y = position.x, position.y
    if nativeState == "stale" then
        -- A closed Baganator must stay closed even if the old stock bag
        -- still has an open marker from an earlier session.
        OffhandDB.nativeBackpackWorkspaceOpen = true
        OffhandDB.nativeBackpackWorkspacePosition = position
        OffhandDB.savedWorkspacePositions[native:GetName()] = position
        OffhandDB.openWorkspacePanels[native:GetName()] = true
    elseif nativeState == "default" or nativeState == "defaultClosed" then
        function native:GetLeft() return self.x end
        function native:GetTop() return self.y end
        native.GetEffectiveScale = UIParent.GetEffectiveScale
        native:Show()
        if nativeState == "defaultClosed" then native:Hide() end
    elseif nativeState == "mainhand" then
        native.x = 1740
        OffhandDB.savedMainPositions[native:GetName()] = {x = native.x, y = native.y}
        native:Show()
    else
        OffhandDB.savedWorkspacePositions[native:GetName()] = position
        native:Show()
        Offhand.Canvas:SetWorkspacePanelOpen(native, true)
        if nativeState == "closed" then
            native:Hide()
            Offhand.Canvas:SetWorkspacePanelOpen(native, false)
        end
    end
    logout("PLAYER_LOGOUT")
    if nativeState == "default" then
        assert(not OffhandDB.nativeBackpackWorkspacePosition and not OffhandDB.savedWorkspacePositions[native:GetName()],
            "a one-time handoff must not save a default placement")
    end
    local event, settle, metrics, shows = startBagSession(newOwner, false)
    event("PLAYER_ENTERING_WORLD", false, true)
    settle()
    assert(shows() == 0, "bag handoff must wait until the Offhand display is available")
    if nativeState == "closedWhileWaiting" then
        local bag = _G[vendorRoot]
        bag:Show()
        bag:Hide()
        settle()
    end
    local expected = (nativeState == "open" or nativeState == "default") and newOwner == "Baganator"
    local waitedForCharacter = false
    if expected then
        Syndicator.API.GetCurrentCharacter = function() waitedForCharacter = true end
        C_Timer.After(2, function()
            assert(shows() == 0, "wait for Syndicator's character before opening Baganator")
            Syndicator.API.GetCurrentCharacter = function() return "TestCharacter" end
        end)
    end
    metrics.isSpanned = true
    event("DISPLAY_SIZE_CHANGED")
    event("UI_SCALE_CHANGED")
    settle()
    assert(shows() == (expected and 1 or 0), "native " .. nativeState .. " to " .. newOwner .. " reopened incorrectly")
    if expected then
        local bag = _G[vendorRoot]
        assert(waitedForCharacter, "exercise restoration while Syndicator is still initializing")
        assert(bag:IsShown() and bag.x == position.x and bag.y == position.y,
            "the first Baganator bag must open at the native workspace position")
        bag:Hide()
        Offhand.BagPersistence:Capture()
        event("PLAYER_ENTERING_WORLD", false, false)
        settle()
        assert(shows() == 1 and not bag:IsShown(), "a later world entry must not replay the consumed native handoff")
    elseif newOwner == "shim" then
        assert(ContainerFrameCombinedBags:IsShown(), "the DaylightUI plugin shim must leave native reopen intact")
    end
end

reloadWithBaganator("default", "Baganator")
reloadWithBaganator("defaultClosed", "Baganator")
reloadWithBaganator("open", "Baganator")
reloadWithBaganator("closedWhileWaiting", "Baganator")
reloadWithBaganator("closed", "Baganator")
reloadWithBaganator("mainhand", "Baganator")
reloadWithBaganator("stale", "Baganator", "Baganator")
reloadWithBaganator("open", "shim")
reloadWithBaganator("open", "conflict")

do
    OffhandDB = {enabled=true, firstRunComplete=true, savedMainPositions={}, savedWorkspacePositions={}, openWorkspacePanels={}}
    OffhandCharDB = {}
    startBagSession("stock", true)
    local native, canvas = ContainerFrameCombinedBags, Offhand.Canvas
    canvas.CanManagePanelsFromAddon = function() return false end
    Offhand.IsGamepadUIEnabled = function() return true end
    local workspace = true
    canvas.IsFrameOnWorkspace = function(f) return f == native and workspace end
    function native:GetLeft() return 120 end
    function native:GetTop() return 360 end
    function native:GetEffectiveScale() return 0.75 end
    local function handoff()
        Offhand.CanvasBackpackState.CaptureNativeBagHandoff(canvas, {isSpanned=true})
        return OffhandCharDB.nativeBagHandoff
    end
    native:Show()
    local p = handoff()
    assert(p and p.x == 90 and p.y == 270 and p.coordinateVersion == 2)
    workspace = false
    assert(not handoff(), "Mainhand does not hand off")
    workspace = true
    native:Hide()
    assert(not handoff(), "closing the Gamepad bag cancels handoff")
end
print("PASS: Forever workspace visibility across logout, fresh login and span")
