--[[
    Offhand: Tests for Party Frames, Edit Mode, and Void Rescue
--]]

local addon = {
    modules = {},
    db = {
        enabled = true,
        seamRedirect = true,
        independentWorkspacePanels = true,
        savedWorkspacePositions = {},
        savedMainPositions = {},
        groupLootPosition = {},
        groupLootStackDirection = "UP",
    }
}
local nativeGamepad = false
addon.Mainhand = {
    IsNativeGamepadInterface = function() return nativeGamepad end,
    IsControllerLayout = function() return nativeGamepad end,
}

UIParent = {
    GetEffectiveScale = function() return 1 end,
    GetWidth = function() return 4000 end,
    GetHeight = function() return 2560 end,
    GetLeft = function() return 0 end,
    GetRight = function() return 4000 end,
    GetTop = function() return 2560 end,
    GetBottom = function() return 0 end,
    GetAttribute = function(self, key) return self[key] or 0 end,
    SetAttribute = function(self, key, val)
        self.attributeWrites = (self.attributeWrites or 0) + 1
        self[key] = val
    end,
    children = {},
    GetChildren = function(self) return unpack(self.children) end,
}

local metrics = {
    screenWidth = 4000, screenHeight = 2560,
    physicalWidth = 4000, physicalHeight = 2560,
    deckWidth = 1440, gameWidth = 2560, gameHeight = 1440,
    gameLeft = 1440, gameBottom = 6, gameRight = 4000, gameTop = 1446,
    gamePixelLeft = 1440, gamePixelBottom = 6, gamePixelWidth = 2560, gamePixelHeight = 1440,
    workspaceLeft = 0, workspaceBottom = 0, workspaceRight = 1440, workspaceTop = 2560,
    workspaceWidth = 1440, workspaceHeight = 2560,
    hudScale = 1, bezel = 0, preset = "PORTRAIT_LEFT_LANDSCAPE_RIGHT",
    actualAR = 2560 / 1440, arMode = "16_9", isSpanned = true,
}

addon.Viewport = { GetMetrics = function() return metrics end }
addon.Print = function() end
local combatLocked = false
local combatQueue = {}
addon.RunOrQueueCombat = function(self, fn)
    if combatLocked then
        combatQueue[#combatQueue + 1] = fn
    else
        fn()
    end
end
local experimentalProfessionsMovement = false
addon.IsExperimentalForeverProfessionsMovementEnabled = function()
    return experimentalProfessionsMovement
end
InCombatLockdown = function() return combatLocked end
local function LeaveCombat()
    combatLocked = false
    local queued = combatQueue
    combatQueue = {}
    for _, fn in ipairs(queued) do fn() end
end

local timers = {}
local tickers = {}
local lastTimerDelay
C_Timer = {
    After = function(delay, fn) lastTimerDelay = delay; table.insert(timers, fn) end,
    NewTicker = function(interval, fn)
        local ticker = { interval = interval, callback = fn, cancelled = false }
        function ticker:Cancel() self.cancelled = true end
        table.insert(tickers, ticker)
        return ticker
    end,
}
local function flushTimers()
    local t = timers
    timers = {}
    for _, fn in ipairs(t) do fn() end
    for _, ticker in ipairs(tickers) do
        if not ticker.cancelled then ticker.callback() end
    end
end

local frames = {}
local function makeMockFrame(name, w, h)
    local f = {
        name = name, w = w or 200, h = h or 100,
        shown = true, alpha = 1, points = {}, scripts = {}, scale = 1,
        userPlaced = false, movable = false, clamped = false, mouse = false,
        attributes = {}, registeredEvents = {},
    }
    function f:SetSize(w,h) self.w=w; self.h=h end
    function f:GetName() return self.name end
    function f:GetWidth() return self.w end
    function f:GetHeight() return self.h end
    function f:SetHeight(h) self.h = h end
    function f:SetWidth(w) self.w = w end
    function f:GetEffectiveScale() return self.scale end
    function f:GetScale() return self.scale end
    function f:SetScale(s) self.scale = s end
    function f:IsIgnoringParentScale() return self.ignoreParentScale == true end
    function f:SetIgnoreParentScale(value) self.ignoreParentScale = value == true end
    function f:GetNumPoints() return #self.points end
    function f:GetPoint(i)
        i = i or 1
        local p = self.points[i]
        if p then return p[1], p[2], p[3], p[4], p[5] end
        return nil
    end
    function f:SetPoint(pt, rel, relPt, x, y)
        self.setPointCalls = (self.setPointCalls or 0) + 1
        table.insert(self.points, { pt, rel or UIParent, relPt or pt, x or 0, y or 0 })
    end
    function f:ClearAllPoints() self.points = {} end
    function f:GetLeft()
        local p = self.points[#self.points]
        if not p then return 0 end
        if p[3] == "CENTER" then return UIParent:GetWidth()/2 + (p[4] or 0) - self.w/2 end
        if p[1] == "BOTTOMLEFT" or p[1] == "TOPLEFT" or p[1] == "LEFT" then return p[4] or 0 end
        if p[1] == "CENTER" or p[1] == "TOP" or p[1] == "BOTTOM" then return (p[4] or 0) - (self.w / 2) end
        if p[1] == "RIGHT" or p[1] == "TOPRIGHT" or p[1] == "BOTTOMRIGHT" then return (p[4] or 0) - self.w end
        return p[4] or 0
    end
    function f:GetRight() return (self:GetLeft() or 0) + self.w end
    function f:GetTop()
        local p = self.points[#self.points]
        if not p then return self.h end
        local relTop = (p[2] and p[2].GetTop and p[2]:GetTop()) or 2560
        if p[1] == "TOP" or p[1] == "TOPLEFT" or p[1] == "TOPRIGHT" then
            if p[3] == "CENTER" then return relTop/2 + (p[5] or 0) end
            if p[3] == "BOTTOMLEFT" or p[3] == "BOTTOM" or p[3] == "BOTTOMRIGHT" then
                return (p[5] or 0)
            end
            return relTop + (p[5] or 0)
        end
        if p[1] == "BOTTOMLEFT" or p[1] == "BOTTOM" or p[1] == "BOTTOMRIGHT" then
            return (p[5] or 0) + self.h
        end
        if p[1] == "CENTER" then
            if p[3] == "BOTTOMLEFT" then
                return (p[5] or 0) + (self.h / 2)
            end
            local relCenterY = relTop / 2
            return relCenterY + (p[5] or 0) + (self.h / 2)
        end
        return self.h
    end
    function f:GetBottom() return self:GetTop() - self.h end
    function f:GetCenter()
        return self:GetLeft() + self.w / 2, self:GetBottom() + self.h / 2
    end
    function f:IsShown() return self.shown end
    function f:Show()
        self.shown = true
        if self.scripts["OnShow"] then self.scripts["OnShow"](self) end
    end
    function f:Hide()
        self.shown = false
        if self.scripts["OnHide"] then self.scripts["OnHide"](self) end
    end
    function f:SetAlpha(a) self.alpha = a end
    function f:SetUserPlaced(up) self.userPlaced = up end
    function f:IsUserPlaced() return self.userPlaced end
    function f:SetMovable(m) self.movable = m end
    function f:SetFrameStrata(strata) self.strata = strata end
    function f:SetFrameLevel(level) self.frameLevel = level end
    function f:GetFrameLevel() return self.frameLevel or 0 end
    function f:SetClampedToScreen(c) self.clamped = c end
    function f:EnableMouse(m) self.mouse = m end
    function f:RegisterForDrag() end
    function f:StartMoving() self.startMovingCalls = (self.startMovingCalls or 0) + 1 end
    function f:StopMovingOrSizing() self.stopMovingCalls = (self.stopMovingCalls or 0) + 1 end
    function f:HookScript(event, fn)
        local orig = self.scripts[event]
        self.scripts[event] = function(...)
            if orig then orig(...) end
            fn(...)
        end
    end
    function f:GetScript(event) return self.scripts[event] end
    function f:SetScript(event, fn) self.scripts[event] = fn end
    function f:RegisterEvent(event) self.registeredEvents[event] = true end
    function f:CreateFontString()
        local fontString = { points = {} }
        function fontString:SetPoint(...) self.points[#self.points + 1] = { ... } end
        function fontString:SetText(text) self.text = text end
        return fontString
    end
    function f:GetAttribute(key) return self.attributes[key] end
    function f:SetAttributeNoHandler(key, value) self.attributes[key] = value end
    function f:IsForbidden() return false end
    function f:IsProtected() return false end
    frames[name] = f
    _G[name] = f
    return f
end

CreateFrame = function(frameType, name, parent, template)
    local f = makeMockFrame(name or ("AnonFrame_" .. tostring(#UIParent.children + 1)), 200, 100)
    f.parent = parent
    f.template = template
    function f:GetParent() return self.parent end
    if template == "SecureHandlerBaseTemplate" then
        f.frameRefs = {}
        function f:SetFrameRef(key, value) self.frameRefs[key] = value end
        function f:GetFrameRef(key) return self.frameRefs[key] end
        function f:SetAttribute(key, value) self.attributes[key] = value end
        function f:Execute(script)
            -- Execute only the local addon's snippet against synthetic frames.
            -- This models its writes, not WoW's restricted environment or taint.
            local run = assert(loadstring(script))
            setfenv(run, setmetatable({ self = self }, { __index = _G }))
            run()
        end
        function f:WrapScript(trigger, script)
            trigger:HookScript(script, function()
                local target = self:GetFrameRef("offhandTransientTarget")
                if target then
                    target:ClearAllPoints()
                    target:SetPoint(self:GetAttribute("offhandPoint"), self:GetParent(), "BOTTOMLEFT",
                        self:GetAttribute("offhandX"), self:GetAttribute("offhandY"))
                end
            end)
        end
    end
    if template == "PanelDragBarTemplate" then
        f:SetScript("OnDragStart", function(self)
            if self.parent then self.parent:StartMoving() end
        end)
        f:SetScript("OnDragStop", function(self)
            if self.parent then self.parent:StopMovingOrSizing() end
        end)
    end
    table.insert(UIParent.children, f)
    return f
end

RegisterStateDriver = function(frame, state, condition)
    frame.stateDrivers = frame.stateDrivers or {}
    frame.stateDrivers[state] = condition
end
UnregisterStateDriver = function(frame, state)
    if frame.stateDrivers then frame.stateDrivers[state] = nil end
end

hooksecurefunc = function(arg1, arg2, arg3)
    if type(arg1) == "string" then
        local fnName = arg1
        local hookFn = arg2
        local orig = _G[fnName]
        _G[fnName] = function(...)
            local ret = orig and orig(...)
            hookFn(...)
            return ret
        end
    elseif type(arg1) == "table" then
        local tbl = arg1
        local method = arg2
        local hookFn = arg3
        local orig = tbl[method]
        tbl[method] = function(s, ...)
            local ret = orig and orig(s, ...)
            hookFn(s, ...)
            return ret
        end
    end
end

-- Initialize mock frames
PlayerFrame = makeMockFrame("PlayerFrame", 232, 100)
TargetFrame = makeMockFrame("TargetFrame", 232, 100)
PartyMemberFrame1 = makeMockFrame("PartyMemberFrame1", 180, 80)
PartyMemberFrame2 = makeMockFrame("PartyMemberFrame2", 180, 80)
GameMenuFrame = makeMockFrame("GameMenuFrame", 200, 400)
GameMenuFrame:Hide()
StaticPopup1 = makeMockFrame("StaticPopup1", 420, 180)
StaticPopup1.ignoreParentScale = true
ExampleAddonWindow = makeMockFrame("ExampleAddonWindow", 220, 300)
table.insert(UIParent.children, ExampleAddonWindow)

-- Blizzard transient UI that defaults to the complete spanned UIParent. These
-- frames must be redirected to Mainhand without becoming persistent/draggable
-- workspace panels or having their native visibility changed.
ZoneTextFrame = makeMockFrame("ZoneTextFrame", 600, 100)
SubZoneTextFrame = makeMockFrame("SubZoneTextFrame", 600, 100)
BossBanner = makeMockFrame("BossBanner", 500, 180)
BossBanner:Hide()
EventToastManagerFrame = makeMockFrame("EventToastManagerFrame", 700, 160)
AlertFrame = makeMockFrame("AlertFrame", 500, 180)
RolePollPopup = makeMockFrame("RolePollPopup", 420, 180)
ReadyCheckFrame = makeMockFrame("ReadyCheckFrame", 320, 140)
ReadyCheckFrame.TitleContainer = {}
LFGDungeonReadyPopup = makeMockFrame("LFGDungeonReadyPopup", 520, 300)
GroupLootContainer = nil
GroupLootFrame1 = nil
GroupLootFrame2 = nil
GroupLootFrame3 = nil
GroupLootFrame4 = nil
PetBattleFrame = nil
local groupLootPreloadCount = 0
local petBattlePreloadCount = 0
C_AddOns = {
    LoadAddOn = function(name)
        if name == "Blizzard_GroupLoot" then
            groupLootPreloadCount = groupLootPreloadCount + 1
            GroupLootContainer = makeMockFrame("GroupLootContainer", 420, 180)
            -- Blizzard declares this hidden with no XML anchor. The managed
            -- frame system assigns its first point only when the first roll
            -- makes the container visible.
            GroupLootContainer:ClearAllPoints()
            GroupLootContainer:Hide()
            GroupLootContainer.rollFrames = {}
            GroupLootContainer.maxIndex = 0
            GroupLootContainer.reservedSize = 100
            for i = 1, 4 do
                local roll = makeMockFrame("GroupLootFrame" .. i, 420, 90)
                roll:Hide()
            end
            GroupLootContainer_Update = function(container)
                for i = 1, container.maxIndex do
                    local roll = container.rollFrames[i]
                    if roll then
                        roll:ClearAllPoints()
                        roll:SetPoint("CENTER", container, "BOTTOM", 0,
                            container.reservedSize * (i - 0.5))
                    end
                end
            end
            return true
        elseif name == "Blizzard_PetBattleUI" then
            petBattlePreloadCount = petBattlePreloadCount + 1
            PetBattleFrame = makeMockFrame("PetBattleFrame", 4000, 2560)
            PetBattleFrame:ClearAllPoints()
            PetBattleFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
            PetBattleFrame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, 0)
            -- Blizzard declares an ordinary full-screen root, not a secure
            -- template. Do not hide generic-scanner bugs behind IsProtected.
            PetBattleFrame:Hide()
            return true
        end
    end,
}
CombatText = makeMockFrame("CombatText", 600, 600)
CombatText.ignoreParentScale = true
TimerTracker = makeMockFrame("TimerTracker", 4000, 2560)
TimerTracker.GetParent = function() return UIParent end
TimerTracker.ignoreParentScale = true
local countdownTimer = makeMockFrame("TimerTrackerTimer1", 206, 26)
countdownTimer.GoTexture = makeMockFrame("TimerTrackerTimer1GoTexture", 256, 256)
TimerTracker.timerList = { countdownTimer }
HousingControlsFrame = makeMockFrame("HousingControlsFrame", 150, 50)
OverrideActionBar = makeMockFrame("OverrideActionBar", 900, 120)
OverrideActionBar.IsProtected = function() return true end
DamageMeter = makeMockFrame("DamageMeter", 500, 300)
DamageMeter.isManagedFrame = true
DamageMeter:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
table.insert(UIParent.children, DamageMeter)

UIWidgetTopCenterContainerFrame = makeMockFrame("UIWidgetTopCenterContainerFrame", 400, 60)
UIWidgetTopCenterContainerFrame.isManagedFrame = true
UIWidgetTopCenterContainerFrame:SetPoint("TOP", UIParent, "TOP", 0, -15)
PVPMatchScoreboard = makeMockFrame("PVPMatchScoreboard", 1024, 420)
PVPMatchScoreboard:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
PVPMatchResults = makeMockFrame("PVPMatchResults", 1024, 620)
PVPMatchResults:SetPoint("CENTER", UIParent, "CENTER", 140, 80)

ToggleGameMenu = function()
    if GameMenuFrame:IsShown() then
        GameMenuFrame:Hide()
    else
        GameMenuFrame:Show()
    end
end
local nativeUIPanelLayout
UpdateUIPanelPositions = function(...)
    if nativeUIPanelLayout then return nativeUIPanelLayout(...) end
end
ShowUIPanel = function(frame)
    if frame.nativeShow then frame.nativeShow(frame) end
    frame:Show()
end
HideUIPanel = function(frame)
    frame:Hide()
    UpdateUIPanelPositions()
end
UIPanelWindows = {
    EditModeManagerFrame = { area = "center", pushable = 0, whileDead = 1, neverAllowOtherPanels = 1 },
    HouseEditorFrame = { area = "full", pushable = 0, whileDead = 1, neverAllowOtherPanels = 1 },
}
OffhandCharDB = {}
RegisterUIPanel = function(frame)
    local name = frame and frame.GetName and frame:GetName()
    if name then UIPanelWindows[name] = UIPanelWindows[name] or { area = "left", pushable = 0 } end
end
SetUIPanelAttribute = function(frame, name, value)
    frame:SetAttributeNoHandler("UIPanelLayout-" .. name, value)
end

-- Load Offhand core scripts
assert(loadfile("Core/MainhandCompatibility.lua"))("Offhand", addon)
assert(loadfile("Core/HUDCompatibility.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientPolicy.lua"))("Offhand", addon)
assert(loadfile("Core/HUDRecovery.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientFrames.lua"))("Offhand", addon)
assert(loadfile("Core/MenuPlacement.lua"))("Offhand", addon)
local seamChunk = loadfile("Core/SeamRedirect.lua")
assert(seamChunk, "Core/SeamRedirect.lua must compile cleanly")
seamChunk("Offhand", addon)

do
    local target = makeMockFrame("IntegrationAnchor", 10, 10)
    target.scale = 2
    assert(addon.API.SecureAnchorToMainhand(target, "BOTTOMRIGHT", -10, 8))
    local point, parent, origin, x, y = target:GetPoint(1)
    assert(point == "BOTTOMRIGHT" and parent == UIParent and origin == "BOTTOMLEFT"
        and x == (metrics.gameRight - 10) / 2 and y == (metrics.gameBottom + 8) / 2)
    assert(not addon.API.SecureAnchorToMainhand(target, "INVALID"))
    combatLocked = true
    assert(not addon.API.SecureAnchorToMainhand(target))
    combatLocked = false
    assert(target:GetPoint(1) == point)
end

local panelMotionChunk = loadfile("Core/PanelMotion.lua")
assert(panelMotionChunk, "Core/PanelMotion.lua must compile cleanly")
panelMotionChunk("Offhand", addon)

local compatibilityChunk = assert(loadfile("Core/CanvasCompatibility.lua"))
compatibilityChunk("Offhand", addon)

local frameStateChunk = assert(loadfile("Core/CanvasFrameState.lua"))
frameStateChunk("Offhand", addon)

assert(loadfile("Core/CanvasPanelRegistry.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPersistence.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasBackpackState.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasForeverBags.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasForeverMap.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasChat.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasProfessions.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPanelMotion.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasMapPresentation.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPanelLifecycle.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasPanelPlacement.lua"))("Offhand", addon)

local canvasChunk = loadfile("Core/Canvas.lua")
assert(canvasChunk, "Core/Canvas.lua must compile cleanly")
canvasChunk("Offhand", addon)
dofile("tests/support/core-bridges.lua").Load(addon, { "Bridges/Baganator/Data.lua", "Bridges/BetterBags/Data.lua", "Bridges/ConsolePort/Bridge.lua", "Bridges/DaylightUI/Init.lua", "Bridges/Details/Bridge.lua", "Bridges/DonCore/Bridge.lua", "Bridges/EllesmereUI/Bridge.lua", "Bridges/ForeverXPBar/Bridge.lua", "Bridges/OneForAll/Data.lua", "Bridges/ProcDoc/Data.lua", "Bridges/Questie/Rules.lua", "Bridges/RestedXP/Bridge.lua", "Bridges/Titan/Bridge.lua" })

addon.HUD:HookFrames()

-- ============================================================================
-- TEST 1: Party Frame Default Positioning inside the 3D Game Viewport
-- ============================================================================
addon.HUD:AlignHUDFrames(metrics)

do
    local oldForever, oldSeam = addon.isForever, addon.db.seamRedirect
    local oldApi, oldMainhand, oldErrors = addon.API, addon.mainhandFrame, UIErrorsFrame
    local mainhand = makeMockFrame("TestErrorMainhand", metrics.gameWidth, metrics.gameHeight)
    local errors = makeMockFrame("UIErrorsFrame", 512, 60)
    addon.API = { GetMainhandFrame = function() return mainhand end }
    addon.mainhandFrame = mainhand
    addon.isForever, addon.db.seamRedirect = true, true
    local layout = {}
    for key, value in pairs(metrics) do layout[key] = value end
    local function check(relative, y)
        addon.HUD:AlignHUDFrames(layout)
        local point, parent, origin, dx, dy = errors:GetPoint(1)
        assert(point == "TOP" and parent == relative and origin == "TOP" and dx == 0 and dy == y,
            "Forever error text must retain the native inset and follow the correct monitor")
    end
    errors:SetPoint("TOP", UIParent, "TOP", 0, -122)
    check(mainhand, -122)
    local writes = errors.setPointCalls
    check(mainhand, -122)
    assert(errors.setPointCalls == writes)
    layout.isSpanned = false
    check(UIParent, -122)
    layout.isSpanned = true
    layout.gameLeft, layout.gameRight, layout.gameTop = 0, 2084.5, 1097
    errors:ClearAllPoints()
    errors:SetScale(0.8)
    errors:SetPoint("TOP", UIParent, "TOP", 0, -144)
    check(mainhand, -144)
    assert(errors:GetScale() == 0.8)
    addon.db.seamRedirect = false
    check(UIParent, -144)
    addon.db.seamRedirect = true
    errors:SetUserPlaced(true)
    check(UIParent, -144)
    errors:SetUserPlaced(false)
    errors:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 0)
    check(UIParent, -144)
    assert(errors:GetNumPoints() == 2)
    errors:ClearAllPoints()
    errors:SetPoint("TOP", PlayerFrame, "TOP", 0, -82)
    check(PlayerFrame, -82)
    addon.isForever, addon.db.seamRedirect = oldForever, oldSeam
    addon.API, addon.mainhandFrame, UIErrorsFrame = oldApi, oldMainhand, oldErrors
    addon.HUD:AlignHUDFrames(metrics)
end

local function assertMainhandAnchor(frame, point, x, y, message)
    local anchor = frame.points[#frame.points]
    assert(anchor and anchor[1] == point and anchor[2] == UIParent and anchor[3] == "BOTTOMLEFT",
        message .. " must use a physical Mainhand anchor")
    assert(math.abs(anchor[4] - x) < 1 and math.abs(anchor[5] - y) < 1,
        string.format("%s expected (%s,%s), got (%s,%s)", message, x, y,
            tostring(anchor[4]), tostring(anchor[5])))
end

assertMainhandAnchor(ZoneTextFrame, "TOP", 2720, 1318, "Zone text")
assertMainhandAnchor(SubZoneTextFrame, "BOTTOM", 2720, 518, "Sub-zone text")
assertMainhandAnchor(BossBanner, "TOP", 2720, 1326, "Boss banner")
assertMainhandAnchor(EventToastManagerFrame, "TOP", 2720, 1256, "Event toast")
assertMainhandAnchor(AlertFrame, "BOTTOM", 2720, 134, "Alert frame")
assertMainhandAnchor(RolePollPopup, "TOP", 2720, 1431, "Role poll")
assertMainhandAnchor(ReadyCheckFrame, "CENTER", 2720, 716, "Ready check")
assertMainhandAnchor(LFGDungeonReadyPopup, "CENTER", 2720, 716, "Dungeon queue popup")
assertMainhandAnchor(GroupLootContainer, "BOTTOM", 2720, 196, "Group loot rolls")
local groupLootDiagnostics = addon.HUD:GetGroupLootDiagnostics()
assert(groupLootDiagnostics.loaded and groupLootDiagnostics.preloadAttempted
        and groupLootDiagnostics.anchorPrepared
        and groupLootDiagnostics.rowMoverPrepared
        and groupLootDiagnostics.rowMoverActive
        and groupLootDiagnostics.triggerCount == 4,
    "group-loot diagnostics must report the preload, fallback anchor, and row mover")
assert(PetBattleFrame:GetNumPoints() == 2,
    "pet-battle root must retain a bounded two-point rectangle")
local petBattleBottomLeft = { PetBattleFrame:GetPoint(1) }
local petBattleTopRight = { PetBattleFrame:GetPoint(2) }
assert(petBattleBottomLeft[1] == "BOTTOMLEFT" and petBattleBottomLeft[2] == UIParent
        and petBattleBottomLeft[3] == "BOTTOMLEFT" and petBattleBottomLeft[4] == 1440
        and petBattleBottomLeft[5] == 6,
    "pet-battle root must begin at the physical Mainhand bottom-left")
assert(petBattleTopRight[1] == "TOPRIGHT" and petBattleTopRight[2] == UIParent
        and petBattleTopRight[3] == "BOTTOMLEFT" and petBattleTopRight[4] == 4000
        and petBattleTopRight[5] == 1446,
    "pet-battle root must end at the physical Mainhand top-right")
local petBattleDiagnostics = addon.HUD:GetPetBattleDiagnostics()
assert(petBattleDiagnostics.loaded and petBattleDiagnostics.preloadAttempted
        and petBattleDiagnostics.boundsPrepared and not petBattleDiagnostics.conflict
        and petBattlePreloadCount == 1,
    "pet-battle diagnostics must report preloaded Mainhand bounds")
assert(not PetBattleFrame:IsShown(),
    "preparing pet-battle bounds must not change Blizzard visibility")
do
    local petBoundsWrites = PetBattleFrame.setPointCalls
    addon.HUD:PositionMainhandTransientFrames(metrics)
    assert(PetBattleFrame.setPointCalls == petBoundsWrites,
        "unchanged pet-battle bounds must not be cleared and rebuilt on maintenance")
end
assertMainhandAnchor(CombatText, "CENTER", 2720, 726, "Floating combat text")
assert(CombatText:IsIgnoringParentScale() == false,
    "floating combat text must inherit Offhand's UIParent scale")
assertMainhandAnchor(StaticPopup1, "CENTER", 2720, 726, "Static popup")
assert(StaticPopup1:IsIgnoringParentScale() == false,
    "static popup text must inherit Offhand's UIParent scale")
assert(TimerTracker:GetNumPoints() == 2, "TimerTracker must be bounded to the Mainhand rectangle")
assert(TimerTracker:IsIgnoringParentScale() == false,
    "countdown overlays must inherit Offhand's UIParent scale")
local timerBottomLeft = { TimerTracker:GetPoint(1) }
local timerTopRight = { TimerTracker:GetPoint(2) }
assert(timerBottomLeft[1] == "BOTTOMLEFT" and timerBottomLeft[2] == UIParent
        and timerBottomLeft[3] == "BOTTOMLEFT" and timerBottomLeft[4] == 1440
        and timerBottomLeft[5] == 6,
    "TimerTracker must begin at the physical Mainhand bottom-left")
assert(timerTopRight[1] == "TOPRIGHT" and timerTopRight[2] == UIParent
        and timerTopRight[3] == "BOTTOMLEFT" and timerTopRight[4] == 4000
        and timerTopRight[5] == 1446,
    "TimerTracker must end at the physical Mainhand top-right")
local goPoint = { countdownTimer.GoTexture:GetPoint(1) }
assert(goPoint[1] == "CENTER" and goPoint[2] == TimerTracker
        and goPoint[3] == "CENTER" and goPoint[4] == 0 and goPoint[5] == 0,
    "countdown completion texture must follow the Mainhand TimerTracker")
assertMainhandAnchor(HousingControlsFrame, "TOP", 2720, 1416, "Housing controls")
assertMainhandAnchor(UIWidgetTopCenterContainerFrame, "TOP", 2720, 1431,
    "Battleground objective widgets")
assertMainhandAnchor(PVPMatchScoreboard, "CENTER", 2720, 726,
    "PvP scoreboard")
local customResultsPoint = { PVPMatchResults:GetPoint(1) }
assert(customResultsPoint[1] == "CENTER" and customResultsPoint[3] == "CENTER"
        and customResultsPoint[4] == 140 and customResultsPoint[5] == 80,
    "an existing custom PvP results placement must remain untouched")

-- A frame that later returns to Blizzard's stock anchor becomes eligible for
-- secure Mainhand adoption. Once adopted, native stock resets are repaired.
PVPMatchResults:ClearAllPoints()
PVPMatchResults:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
addon.HUD:PositionMainhandTransientFrames(metrics)
assertMainhandAnchor(PVPMatchResults, "CENTER", 2720, 726,
    "PvP match results")

-- Returning from a span must release even an empty top-center container.
-- Its 1x1 root can be off-screen while an addon's handle appears clamped
-- inside the single window. Later status widgets inherit the real root.
do
    local top = UIWidgetTopCenterContainerFrame
    local function stock(frame, point, dy)
        local p, parent, relative, x, y = frame:GetPoint(1)
        assert(frame:GetNumPoints() == 1 and p == point and parent == UIParent
            and relative == point and x == 0 and y == dy, "missing native " .. point .. " anchor")
    end
    local single = {isSpanned = false}
    addon.HUD:PositionMainhandTransientFrames(single)
    stock(top, "TOP", -15)
    stock(PVPMatchScoreboard, "CENTER", 0)
    stock(PVPMatchResults, "CENTER", 0)
    assert(GroupLootContainer:GetNumPoints() == 0 and not GroupLootContainer:IsShown(),
        "the unused hidden loot container must return to its native unanchored state")
    local writes = top.setPointCalls
    addon.HUD:PositionMainhandTransientFrames(single)
    assert(top.setPointCalls == writes, "repeated single-window checks rewrote a released anchor")
    addon.HUD:PositionMainhandTransientFrames(metrics)
    assertMainhandAnchor(top, "TOP", 2720, 1431, "Status widgets on a second span")
    top:ClearAllPoints()
    top:SetPoint("TOP", UIParent, "TOP", 12, -40)
    PVPMatchScoreboard:SetUserPlaced(true)
    GroupLootContainer:Show()
    addon.HUD:PositionMainhandTransientFrames(single)
    assert(select(4,top:GetPoint(1)) == 12, "external status placement overwritten on restore")
    assertMainhandAnchor(PVPMatchScoreboard, "CENTER", 2720, 726, "User-placed scoreboard")
    assert(GroupLootContainer:GetNumPoints() == 1, "restore detached a visible loot container")
    GroupLootContainer:Hide()
    addon.HUD:PositionMainhandTransientFrames(single)
    assert(GroupLootContainer:GetNumPoints() == 0)
    PVPMatchScoreboard:SetUserPlaced(false)
    PVPMatchScoreboard:ClearAllPoints()
    PVPMatchScoreboard:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    top:ClearAllPoints()
    top:SetPoint("TOP", UIParent, "TOP", 0, -15)
    addon.HUD:PositionMainhandTransientFrames(metrics)
end

-- Forever's hidden AlertFrame from the DaylightUI pass retained the span's
-- absolute BOTTOMLEFT offset. Check the other native point roots and the
-- countdown rectangle across a full span, restore, and external takeover.
do
    local oldForever, oldTimer = addon.isForever, TimerTracker
    addon.isForever = true
    local native = {
        ZoneTextFrame={"TOP",-128}, SubZoneTextFrame={"BOTTOM",512}, BossBanner={"TOP",-120},
        EventToastManagerFrame={"TOP",-190}, AlertFrame={"BOTTOM",127.999992},
        ReadyCheckFrame={"CENTER",-10}, RolePollPopup={"TOP",-135}, LFGDungeonReadyPopup={"TOP",-135},
        CombatText={"CENTER",0}, HousingControlsFrame={"TOP",-30},
    }
    for name,point in pairs(native) do
        point.old = _G[name]
        _G[name] = makeMockFrame(name,10,10)
        _G[name]:SetPoint(point[1], UIParent, point[1], 0, point[2])
    end
    AlertFrame:Hide()
    TimerTracker = makeMockFrame("TimerTracker",4000,2560)
    function TimerTracker:GetParent() return UIParent end
    -- Forever can enumerate the applied TOPRIGHT first even though it
    -- was written after BOTTOMLEFT.
    local getPoint = TimerTracker.GetPoint
    function TimerTracker:GetPoint(i)
        if #self.points==2 and self.points[2][1]=="TOPRIGHT" then i=3-(i or 1) end
        return getPoint(self,i)
    end
    function TimerTracker:SetAllPoints(parent)
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT",parent,"TOPLEFT",0,0)
        self:SetPoint("BOTTOMRIGHT",parent,"BOTTOMRIGHT",0,0)
    end
    TimerTracker:SetAllPoints(UIParent)
    local function span() addon.HUD:PositionMainhandTransientFrames(metrics) end
    local function restore() addon.HUD:PositionMainhandTransientFrames({isSpanned=false}) end
    span()
    assertMainhandAnchor(AlertFrame,"BOTTOM",2720,134,"Hidden alert stack")
    assertMainhandAnchor(TimerTracker,"TOPRIGHT",4000,1446,"Countdown rectangle")
    for name in pairs(native) do
        assert(select(3,_G[name]:GetPoint(1))=="BOTTOMLEFT",name.." missing span anchor")
    end
    local writes, timerWrites = AlertFrame.setPointCalls, TimerTracker.setPointCalls
    assert(TimerTracker:GetPoint(1)=="TOPRIGHT")
    span()
    assert(AlertFrame.setPointCalls==writes and not AlertFrame:IsShown())
    assert(TimerTracker.setPointCalls==timerWrites, "reordered timer corners caused anchor churn")
    local resized = setmetatable({gameRight=3900}, {__index=metrics})
    addon.HUD:PositionMainhandTransientFrames(resized)
    assert(select(4,TimerTracker:GetPoint(1))==3900, "reordered timer lost ownership on resize")
    restore()
    for name,point in pairs(native) do
        local p,parent,r,x,y = _G[name]:GetPoint(1)
        assert(p==point[1] and parent==UIParent and r==p and x==0 and y==point[2],
            name.." retained an absolute span point")
    end
    assert(not AlertFrame:IsShown() and TimerTracker:GetNumPoints()==2
        and select(3,TimerTracker:GetPoint(2))=="BOTTOMRIGHT")
    span()
    AlertFrame:ClearAllPoints()
    AlertFrame:SetPoint("CENTER",UIParent,"CENTER",42,28)
    RolePollPopup:ClearAllPoints()
    RolePollPopup:SetPoint("TOP",StaticPopup1,"BOTTOM",0,0)
    TimerTracker:ClearAllPoints()
    TimerTracker:SetPoint("TOPLEFT",UIParent,"TOPLEFT",18,-22)
    ReadyCheckFrame:SetUserPlaced(true)
    BossBanner.IsProtected=function() return true end
    ZoneTextFrame.IsForbidden=function() return true end
    span()
    restore()
    assert(select(4,AlertFrame:GetPoint(1))==42 and select(2,RolePollPopup:GetPoint(1))==StaticPopup1)
    assert(TimerTracker:GetNumPoints()==1 and select(4,TimerTracker:GetPoint(1))==18)
    for _,f in ipairs({ReadyCheckFrame,BossBanner,ZoneTextFrame}) do
        assert(select(3,f:GetPoint(1))=="BOTTOMLEFT","changed ownership was ignored")
    end
    for name,point in pairs(native) do _G[name]=point.old end
    TimerTracker, addon.isForever = oldTimer, oldForever
    span()
end

-- Combat-time resets are not modified insecurely. One deferred pass repairs
-- the stock anchor as soon as combat ends.
combatLocked = true
PVPMatchScoreboard:ClearAllPoints()
PVPMatchScoreboard:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
addon.HUD:PositionMainhandTransientFrames(metrics)
addon.HUD:PositionMainhandTransientFrames(metrics)
local combatScorePoint = { PVPMatchScoreboard:GetPoint(1) }
assert(combatScorePoint[3] == "CENTER" and combatScorePoint[4] == 0
        and combatScorePoint[5] == 0 and #combatQueue == 1,
    "scoreboard repositioning must defer exactly once during combat")
LeaveCombat()
assertMainhandAnchor(PVPMatchScoreboard, "CENTER", 2720, 726,
    "PvP scoreboard after combat")

-- Wild pet battles hold combat lockdown. A native full-screen reset is left
-- untouched during combat and repaired by the one coalesced post-combat pass.
combatLocked = true
PetBattleFrame:ClearAllPoints()
PetBattleFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
PetBattleFrame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, 0)
addon.HUD:PositionMainhandTransientFrames(metrics)
addon.HUD:PositionMainhandTransientFrames(metrics)
local combatPetPoint = { PetBattleFrame:GetPoint(1) }
assert(combatPetPoint[1] == "TOPLEFT" and combatPetPoint[3] == "TOPLEFT"
        and combatPetPoint[4] == 0 and combatPetPoint[5] == 0 and #combatQueue == 1,
    "pet-battle repositioning must defer exactly once during combat")
LeaveCombat()
petBattleBottomLeft = { PetBattleFrame:GetPoint(1) }
petBattleTopRight = { PetBattleFrame:GetPoint(2) }
assert(petBattleBottomLeft[1] == "BOTTOMLEFT" and petBattleBottomLeft[4] == 1440
        and petBattleBottomLeft[5] == 6 and petBattleTopRight[1] == "TOPRIGHT"
        and petBattleTopRight[4] == 4000 and petBattleTopRight[5] == 1446,
    "pet-battle root must recover its Mainhand bounds after combat")

-- If another addon subsequently takes ownership with a custom anchor, yield
-- instead of creating an anchor tug-of-war.
PetBattleFrame:ClearAllPoints()
PetBattleFrame:SetPoint("CENTER", UIParent, "CENTER", 75, 25)
addon.HUD:PositionMainhandTransientFrames(metrics)
local customPetPoint = { PetBattleFrame:GetPoint(1) }
assert(customPetPoint[1] == "CENTER" and customPetPoint[3] == "CENTER"
        and customPetPoint[4] == 75 and customPetPoint[5] == 25,
    "custom pet-battle placement must remain untouched")
petBattleDiagnostics = addon.HUD:GetPetBattleDiagnostics()
assert(petBattleDiagnostics.conflict == "custom-anchor"
        and not petBattleDiagnostics.boundsPrepared,
    "pet-battle diagnostics must report and yield custom-anchor ownership")
PetBattleFrame:ClearAllPoints()
PetBattleFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
PetBattleFrame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, 0)
addon.HUD:PositionMainhandTransientFrames(metrics)
assert(addon.HUD:GetPetBattleDiagnostics().conflict == nil,
    "restoring Blizzard pet-battle bounds must permit Offhand adoption again")

-- The House Editor is load-on-demand. Its ModeBar is already shown beneath a
-- hidden full-screen parent when Blizzard_HouseEditor finishes loading, so it
-- will not necessarily receive a child OnShow when the parent later appears.
-- The ADDON_LOADED handoff must discover and position it immediately.
HouseEditorFrame = makeMockFrame("HouseEditorFrame", 4000, 2560)
HouseEditorFrame.TitleContainer = {}
HouseEditorFrame.ModeBar = makeMockFrame("HouseEditorModeBar", 700, 100)
HouseEditorFrame.StorageButton = makeMockFrame("HouseEditorStorageButton", 64, 64)
HouseEditorFrame.StoragePanel = makeMockFrame("HouseEditorStoragePanel", 520, 700)
HouseEditorFrame.MarketShoppingCartFrame = makeMockFrame("HousingMarketShoppingCart", 360, 180)
for _, frame in ipairs(UIParent.children) do
    local onEvent = frame.GetScript and frame:GetScript("OnEvent")
    if onEvent and frame.registeredEvents and frame.registeredEvents.ADDON_LOADED then
        onEvent(frame, "ADDON_LOADED", "Blizzard_HouseEditor")
    end
end
assertMainhandAnchor(HouseEditorFrame.ModeBar, "BOTTOM", 2720, 6, "House editor mode bar")
assertMainhandAnchor(HouseEditorFrame.StorageButton, "LEFT", 1464, 876, "House editor storage button")
assertMainhandAnchor(HouseEditorFrame.StoragePanel, "LEFT", 1464, 876, "House editor storage panel")
assertMainhandAnchor(HouseEditorFrame.MarketShoppingCartFrame, "BOTTOMRIGHT", 3970, 26,
    "House editor market cart")

-- Blizzard_CombatText is load-on-demand on current clients. If it did not
-- exist during Offhand initialization, its first combat/XP message must still
-- inherit Mainhand scale and positioning as soon as Blizzard loads the module.
CombatText = makeMockFrame("CombatText", 600, 600)
CombatText.ignoreParentScale = true
for _, frame in ipairs(UIParent.children) do
    local onEvent = frame.GetScript and frame:GetScript("OnEvent")
    if onEvent and frame.registeredEvents and frame.registeredEvents.ADDON_LOADED then
        onEvent(frame, "ADDON_LOADED", "Blizzard_CombatText")
    end
end
assertMainhandAnchor(CombatText, "CENTER", 2720, 726, "late-loaded floating combat text")
assert(CombatText:IsIgnoringParentScale() == false,
    "late-loaded floating combat text must inherit Offhand's UIParent scale")

assert(not BossBanner:IsShown(), "positioning transient UI must not change native visibility")

-- Blizzard can restore a stock full-span anchor during OnShow. The secure
-- post-hook must put it back on Mainhand without opening/closing anything.
BossBanner:ClearAllPoints()
BossBanner:SetPoint("TOP", UIParent, "TOP", 0, -120)
BossBanner:Show()
assertMainhandAnchor(BossBanner, "TOP", 2720, 1326, "Boss banner after native reset")
BossBanner:Hide()

LFGDungeonReadyPopup:ClearAllPoints()
LFGDungeonReadyPopup:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
LFGDungeonReadyPopup:GetScript("OnEvent")(LFGDungeonReadyPopup, "LFG_PROPOSAL_SHOW")
assertMainhandAnchor(LFGDungeonReadyPopup, "CENTER", 2720, 716,
    "Dungeon queue popup after native reset")
GroupLootContainer:ClearAllPoints()
GroupLootContainer:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 0)
assert(GroupLootContainer:GetScript("OnEvent") == nil,
    "Group loot must not receive an insecure event hook")
addon.HUD:PositionMainhandTransientFrames()
assertMainhandAnchor(GroupLootContainer, "BOTTOM", 2720, 196,
    "Group loot rolls after secure layout repair")

-- Blizzard can move its managed container on a combat-state layout pass. The
-- individual roll rows must remain attached directly to Mainhand, and every
-- native GroupLootContainer_Update must restore that independent row layout.
GroupLootContainer.rollFrames[1] = GroupLootFrame1

GroupLootContainer.maxIndex = 1
GroupLootContainer_Update(GroupLootContainer)
GroupLootFrame1:Show()
assertMainhandAnchor(GroupLootFrame1, "CENTER", 2720, 246,
    "first group-loot row after native update")
-- Modern Blizzard layout reparents the container into the bottom managed
-- column. Its TOP anchor and changing column offsets are native ownership,
-- not evidence of a third-party loot mover.
do
    local nativeParent = GroupLootContainer.GetParent
    BottomManagedFrameContainer = makeMockFrame("BottomManagedFrameContainer", 420, 4000)
    GroupLootContainer.GetParent = function() return BottomManagedFrameContainer end
    GroupLootContainer.layoutParent = BottomManagedFrameContainer
    for _, offset in ipairs({-4000, -4100}) do
        GroupLootContainer:ClearAllPoints()
        GroupLootContainer:SetPoint("TOP", BottomManagedFrameContainer, "TOP", 0, offset)
        addon.HUD:PositionMainhandTransientFrames()
        GroupLootContainer_Update(GroupLootContainer)
        assert(addon.HUD:GetGroupLootDiagnostics().rowMoverActive,
            "native bottom-managed reflow must not disable the row correction")
        assertMainhandAnchor(GroupLootFrame1, "CENTER", 2720, 246,
            "group-loot row after native managed-column reflow")
    end
    GroupLootContainer.rollFrames[2], GroupLootContainer.maxIndex = GroupLootFrame2, 2
    GroupLootFrame2:Show()
    GroupLootContainer_Update(GroupLootContainer)
    GroupLootContainer.rollFrames[1] = nil
    GroupLootFrame1:Hide()
    GroupLootContainer:ClearAllPoints()
    GroupLootContainer:SetPoint("TOP", BottomManagedFrameContainer, "TOP", 0, -4200)
    addon.HUD:PositionMainhandTransientFrames()
    GroupLootContainer_Update(GroupLootContainer)
    assert(GroupLootFrame2:IsShown(), "finishing one roll must not hide another pending roll")
    assertMainhandAnchor(GroupLootFrame2, "CENTER", 2720, 246,
        "remaining roll after managed-column reflow and first-roll removal")
    -- A later custom placement still wins, even under this native parent.
    GroupLootContainer:ClearAllPoints()
    GroupLootContainer:SetPoint("TOP", BottomManagedFrameContainer, "TOP", 80, -4200)
    addon.HUD:PositionMainhandTransientFrames()
    assert(not addon.HUD:GetGroupLootDiagnostics().rowMoverActive,
        "a non-native column offset must retain external ownership")
    GroupLootContainer:ClearAllPoints()
    GroupLootContainer:SetPoint("TOP", BottomManagedFrameContainer, "TOP", 0, -4200)
    addon.HUD:PositionMainhandTransientFrames()
    assert(addon.HUD:GetGroupLootDiagnostics().rowMoverActive,
        "returning to native column placement must resume correction")
    GroupLootContainer.rollFrames[1], GroupLootContainer.rollFrames[2], GroupLootContainer.maxIndex = GroupLootFrame1, nil, 1
    GroupLootFrame1:Show()
    GroupLootFrame2:Hide()
    GroupLootContainer_Update(GroupLootContainer)
    GroupLootContainer.GetParent = nativeParent
    GroupLootContainer.layoutParent = nil
    GroupLootContainer:ClearAllPoints()
    GroupLootContainer:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 0)
    addon.HUD:PositionMainhandTransientFrames()
end
combatLocked = true
GroupLootContainer:ClearAllPoints()
GroupLootContainer:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 0)
assertMainhandAnchor(GroupLootFrame1, "CENTER", 2720, 246,
    "group-loot row after in-combat container relocation")
GroupLootContainer_Update(GroupLootContainer)
assertMainhandAnchor(GroupLootFrame1, "CENTER", 2720, 246,
    "group-loot row after in-combat native update")
GroupLootContainer.rollFrames[2] = GroupLootFrame2
GroupLootContainer.maxIndex = 2
GroupLootContainer_Update(GroupLootContainer)
assertMainhandAnchor(GroupLootFrame2, "CENTER", 2720, 346,
    "second group-loot row after in-combat native update")
combatLocked = false

-- Offhand exposes its own non-secure preview outside combat instead of making
-- Blizzard's managed container or roll rows draggable. Saving the preview
-- records a proportional Mainhand position and the native update hook applies
-- it to every roll while preserving Blizzard's upward stack.
local moverOpened, moverReason = addon.HUD:SetGroupLootMoverShown(true)
assert(moverOpened and moverReason == "shown", "group-loot mover preview must open outside combat")
local groupLootMover = _G.OffhandGroupLootMover
assert(groupLootMover and groupLootMover:IsShown(), "group-loot mover preview must be visible")
groupLootMover:GetScript("OnDragStart")(groupLootMover)
groupLootMover:ClearAllPoints()
groupLootMover:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 3300, 700)
addon.HUD:PositionMainhandTransientFrames()
assertMainhandAnchor(groupLootMover, "CENTER", 3300, 700,
    "group-loot preview during an active drag and layout refresh")
local draggingDiagnostics = addon.HUD:GetGroupLootDiagnostics()
assert(draggingDiagnostics.moverDragging,
    "group-loot diagnostics must report an active preview drag")
groupLootMover:GetScript("OnDragStop")(groupLootMover)
assert(math.abs(addon.db.groupLootPosition.x - ((3300 - 1440) / 2560)) < 0.0001,
    "group-loot mover must save a normalized Mainhand X position")
assert(math.abs(addon.db.groupLootPosition.y - ((700 - 6) / 1440)) < 0.0001,
    "group-loot mover must save a normalized Mainhand Y position")
GroupLootContainer_Update(GroupLootContainer)
assertMainhandAnchor(GroupLootFrame1, "CENTER", 3300, 700,
    "first group-loot row at the user position")
assertMainhandAnchor(GroupLootFrame2, "CENTER", 3300, 800,
    "second group-loot row above the user position")
assert(addon.HUD:SetGroupLootStackDirection("DOWN"),
    "group-loot stack direction must accept the downward option")
assertMainhandAnchor(GroupLootFrame1, "CENTER", 3300, 700,
    "first group-loot row remains at the user anchor when stacking downward")
assertMainhandAnchor(GroupLootFrame2, "CENTER", 3300, 600,
    "second group-loot row below the user position")
GroupLootContainer_Update(GroupLootContainer)
assertMainhandAnchor(GroupLootFrame2, "CENTER", 3300, 600,
    "downward group-loot stack after native update")
local movedDiagnostics = addon.HUD:GetGroupLootDiagnostics()
assert(movedDiagnostics.customPosition and movedDiagnostics.moverShown
        and movedDiagnostics.stackDirection == "DOWN",
    "group-loot diagnostics must report the saved position, direction and visible preview")
assert(addon.HUD:SetGroupLootStackDirection("invalid")
        and addon.db.groupLootStackDirection == "UP",
    "unknown group-loot directions must safely fall back to Blizzard's upward direction")
assertMainhandAnchor(GroupLootFrame2, "CENTER", 3300, 800,
    "second group-loot row after restoring upward stacking")

addon.HUD:SetGroupLootMoverShown(false)
assert(not groupLootMover:IsShown(), "group-loot mover preview must hide on request")
combatLocked = true
local openedInCombat, combatReason = addon.HUD:SetGroupLootMoverShown(true)
assert(not openedInCombat and combatReason == "combat" and not groupLootMover:IsShown(),
    "group-loot movement must remain unavailable in combat")
combatLocked = false
assert(addon.HUD:ResetGroupLootPosition(), "group-loot position reset must succeed outside combat")
assert(addon.db.groupLootPosition.x == nil and addon.db.groupLootPosition.y == nil,
    "group-loot position reset must remove the saved custom coordinates")
assertMainhandAnchor(GroupLootFrame1, "CENTER", 2720, 246,
    "first group-loot row after position reset")
assertMainhandAnchor(GroupLootFrame2, "CENTER", 2720, 346,
    "second group-loot row after position reset")

GroupLootFrame1:Hide()
GroupLootFrame2:Hide()

-- Removing the first native roll leaves a sparse array. The remaining row's
-- scale must supply the baseline, and it becomes the first displayed slot.
do
GroupLootContainer.rollFrames[1] = nil
GroupLootContainer.rollFrames[2] = GroupLootFrame2
GroupLootFrame2.scale = 0.5
GroupLootFrame2:Show()
GroupLootContainer_Update(GroupLootContainer)
assertMainhandAnchor(GroupLootFrame2, "CENTER", 5440, 442,
    "remaining scaled roll after the first roll is removed")
assert(GroupLootFrame2:IsShown() and not GroupLootFrame1:IsShown(),
    "roll layout changed Blizzard's chosen visibility")
GroupLootFrame2.scale = 1
GroupLootFrame2:Hide()
GroupLootContainer.rollFrames[1] = GroupLootFrame1

-- A saved first-roll anchor at an edge must accommodate the complete stack.
GroupLootContainer.rollFrames[3] = GroupLootFrame3
GroupLootContainer.maxIndex = 3
-- Unequal row scales must not reverse the stack or let a smaller later row
-- overlap an earlier row. Measure in UIParent units, not row-local units.
do
    GroupLootFrame2.scale, GroupLootFrame3.scale = 1.5, .5
    addon.db.groupLootPosition = {x=.5, y=.5}
    for _, direction in ipairs({"UP", "DOWN"}) do
        assert(addon.HUD:SetGroupLootStackDirection(direction))
        GroupLootContainer_Update(GroupLootContainer)
        local first, second, third = GroupLootFrame1, GroupLootFrame2, GroupLootFrame3
        local function Top(row) return row:GetTop() * row:GetEffectiveScale() end
        local function Bottom(row) return row:GetBottom() * row:GetEffectiveScale() end
        if direction == "UP" then
            assert(Top(first) <= Bottom(second) and Top(second) <= Bottom(third),
                "mixed-scale loot rows overlapped or reversed the upward stack")
        else
            assert(Bottom(first) >= Top(second) and Bottom(second) >= Top(third),
                "mixed-scale loot rows overlapped or reversed the downward stack")
        end
    end
    GroupLootFrame2.scale, GroupLootFrame3.scale = 1, 1
    assert(addon.HUD:SetGroupLootStackDirection("UP"))
end
do
    local secret = {}
    local oldRect, oldVisible, oldActive, oldSecret = GroupLootFrame2.GetRect, GroupLootFrame2.IsVisible,
        GetActiveLootRollIDs, issecretvalue
    GroupLootFrame2.GetRect = function() return 20, 50, 200, 60 end
    GroupLootFrame2.IsVisible = function() return true end
    GetActiveLootRollIDs = function() return {101, 102, 103} end
    issecretvalue = function(value) return value == secret end
    local oldShown = GroupLootFrame2:IsShown()
    GroupLootFrame2:Show()
    local writes = GroupLootFrame2.setPointCalls
    local snapshot = addon.HUD:GetGroupLootDiagnostics(metrics)
    assert(snapshot.activeRolls == 3 and snapshot.slots[1] == "1=hidden"
        and snapshot.slots[2]:find("2=visible,rectUI=20.0/50.0/200.0/60.0 outside-mainhand",1,true),
        "loot snapshot failed to distinguish a hidden row from a row outside Mainhand")
    GroupLootFrame2.GetRect = function() return secret, 50, 200, 60 end
    GetActiveLootRollIDs = function() return secret end
    combatLocked = true
    snapshot = addon.HUD:GetGroupLootDiagnostics(metrics)
    assert(snapshot.activeRolls == "unavailable" and snapshot.slots[2] == "2=visible,rectUI=unavailable"
        and GroupLootFrame2.setPointCalls == writes, "loot diagnostics accessed restricted data or moved a row")
    combatLocked = false
    if not oldShown then GroupLootFrame2:Hide() end
    GroupLootFrame2.GetRect, GroupLootFrame2.IsVisible = oldRect, oldVisible
    GetActiveLootRollIDs, issecretvalue = oldActive, oldSecret
end
addon.db.groupLootPosition = {x = 1, y = 1}
GroupLootContainer_Update(GroupLootContainer)
assertMainhandAnchor(GroupLootFrame1, "CENTER", 3778, 1189,
    "complete loot stack fitted inside Mainhand")
assert(GroupLootFrame3:GetTop() <= metrics.gameTop - 12,
    "later roll escaped the physical Mainhand top")
assert(addon.db.groupLootPosition.x == 1 and addon.db.groupLootPosition.y == 1,
    "temporary roll-stack fitting changed the user's saved anchor")
addon.db.groupLootPosition = {x = 0, y = 0}
assert(addon.HUD:SetGroupLootStackDirection("DOWN"))
assertMainhandAnchor(GroupLootFrame1, "CENTER", 1662, 263,
    "downward loot stack fitted above the physical Mainhand bottom")
assert(GroupLootFrame3:GetBottom() >= metrics.gameBottom + 12,
    "later downward roll escaped the physical Mainhand bottom")
GroupLootContainer.rollFrames[3] = nil
GroupLootContainer.maxIndex = 2
addon.db.groupLootPosition = nil
assert(addon.HUD:SetGroupLootStackDirection("UP"))
GroupLootContainer_Update(GroupLootContainer)
addon.HUD:PositionMainhandTransientFrames(metrics)
local idleLootWrites = GroupLootFrame1.setPointCalls
local idleContainerWrites = GroupLootContainer.setPointCalls
addon.HUD:PositionMainhandTransientFrames(metrics)
assert(GroupLootFrame1.setPointCalls == idleLootWrites
    and GroupLootContainer.setPointCalls == idleContainerWrites,
    "unchanged transient maintenance rewrote loot anchors")
local secretDimension, nativeHeight = {}, GroupLootFrame2.GetHeight
issecretvalue = function(value) return value == secretDimension end
GroupLootFrame2.GetHeight = function() return secretDimension end
GroupLootContainer_Update(GroupLootContainer)
assert(select(2, GroupLootFrame1:GetPoint(1)) == GroupLootContainer,
    "unreadable later-row dimensions caused a partial Offhand stack update")
GroupLootFrame2.GetHeight, issecretvalue = nativeHeight, nil
GroupLootContainer_Update(GroupLootContainer)
end

-- START_TIMER dynamically creates/reuses timer children. The post-event hook
-- must catch a newly allocated completion texture immediately.
local secondCountdown = makeMockFrame("TimerTrackerTimer2", 206, 26)
secondCountdown.GoTexture = makeMockFrame("TimerTrackerTimer2GoTexture", 256, 256)
TimerTracker.timerList[2] = secondCountdown
TimerTracker:GetScript("OnEvent")(TimerTracker, "START_PLAYER_COUNTDOWN")
local secondGoPoint = { secondCountdown.GoTexture:GetPoint(1) }
assert(secondGoPoint[1] == "CENTER" and secondGoPoint[2] == TimerTracker
        and secondGoPoint[3] == "CENTER" and secondGoPoint[4] == 0 and secondGoPoint[5] == 0,
    "new countdown completion textures must follow the Mainhand TimerTracker")
print("PASS: transient Blizzard UI anchors to Mainhand without visibility ownership")

local partyPt = PartyMemberFrame1.points[#PartyMemberFrame1.points]
assert(partyPt, "PartyMemberFrame1 must be positioned by AlignHUDFrames")
assert(partyPt[1] == "TOPLEFT", "PartyMemberFrame1 anchor point must be TOPLEFT")
-- Game view metrics: gameLeft = 1440, gameTop = 1446
-- Anchor at TOPLEFT with x=16, y=-160 -> x = 1440 + 16 = 1456, y = 1446 - 160 = 1286
assert(math.abs(partyPt[4] - 1456) < 1, string.format("PartyMemberFrame1 X must be 1456, got %s", tostring(partyPt[4])))
assert(math.abs(partyPt[5] - 1286) < 1, string.format("PartyMemberFrame1 Y must be 1286, got %s", tostring(partyPt[5])))
print("PASS: PartyMemberFrame1 defaults cleanly inside the 3D Game Viewport (x=1456, y=1286)")

-- ============================================================================
-- TEST 2: Party Frame Click-Safety (No Overlaid Blocking Handles)
-- ============================================================================
addon.Canvas:EnableFreeDragging()
addon.Canvas:TryMakeFrameDraggable(ReadyCheckFrame)
addon.Canvas:TryMakeFrameDraggable(LFGDungeonReadyPopup)
addon.Canvas:TryMakeFrameDraggable(GroupLootContainer)
addon.Canvas:TryMakeFrameDraggable(TimerTracker)
addon.Canvas:TryMakeFrameDraggable(HouseEditorFrame)
addon.Canvas:TryMakeFrameDraggable(OverrideActionBar)
assert(PartyMemberFrame1._OffhandHandle == nil, "PartyMemberFrame1 must NOT have an overlaid drag handle so unit targeting/healing is never blocked")
assert(ReadyCheckFrame._OffhandMovable == nil,
    "ReadyCheckFrame must not receive generic panel dragging or persistence")
assert(LFGDungeonReadyPopup._OffhandMovable == nil,
    "LFGDungeonReadyPopup must not receive generic panel dragging or persistence")
assert(GroupLootContainer._OffhandMovable == nil,
    "GroupLootContainer must not receive generic panel dragging or persistence")
assert(TimerTracker._OffhandMovable == nil,
    "TimerTracker must not receive generic panel dragging or persistence")
assert(HouseEditorFrame._OffhandMovable == nil,
    "the full-screen House Editor must remain Blizzard-owned")
assert(OverrideActionBar._OffhandMovable == nil,
    "the protected Override Action Bar must remain Blizzard/Edit Mode-owned")
print("PASS: PartyMemberFrame1 click-safety confirmed (no overlaid handle)")

-- ============================================================================
-- TEST 3: Party Frame Dragging to the Workspace Monitor & Reload Persistence
-- ============================================================================
-- Simulate player dragging PartyMemberFrame1 to the secondary workspace (e.g. x = 200, y = 1500 on portrait monitor)
PartyMemberFrame1:ClearAllPoints()
PartyMemberFrame1:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 200, 1500)
addon.Canvas.OnPanelDragStop(PartyMemberFrame1)

assert(addon.db.savedWorkspacePositions["PartyMemberFrame1"] ~= nil, "PartyMemberFrame1 position must be saved in savedWorkspacePositions")
assert(addon.db.savedWorkspacePositions["PartyMemberFrame1"].x == 200, "PartyMemberFrame1 saved x must match 200")
assert(addon.db.savedWorkspacePositions["PartyMemberFrame1"].y == 1500 + PartyMemberFrame1:GetHeight(), "PartyMemberFrame1 saved y must match 1500")

-- Simulate reload
PartyMemberFrame1:ClearAllPoints()
addon.HUD:AlignHUDFrames(metrics)
local reloadPt = PartyMemberFrame1.points[#PartyMemberFrame1.points]
assert(reloadPt and reloadPt[4] == 200 and reloadPt[5] == 1500 + PartyMemberFrame1:GetHeight(), "PartyMemberFrame1 must restore to workspace on reload")
print("PASS: PartyMemberFrame1 dragging to secondary workspace and reload persistence verified")

-- ============================================================================
-- TEST 4: Dragging Party Frame Back to the Game View Monitor
-- ============================================================================
-- Drag back to game monitor at x = 1600, y = 1000
PartyMemberFrame1:ClearAllPoints()
PartyMemberFrame1:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1600, 1000)
addon.Canvas.OnPanelDragStop(PartyMemberFrame1)

assert(addon.db.savedWorkspacePositions["PartyMemberFrame1"] == nil, "PartyMemberFrame1 must be cleared from savedWorkspacePositions when on Game View")
assert(addon.db.savedMainPositions["PartyMemberFrame1"] ~= nil, "PartyMemberFrame1 must be saved in savedMainPositions")
assert(addon.db.savedMainPositions["PartyMemberFrame1"].x == 1600, "PartyMemberFrame1 main x must be 1600")
assert(addon.db.savedMainPositions["PartyMemberFrame1"].y == 1000 + PartyMemberFrame1:GetHeight(), "PartyMemberFrame1 main y must be 1000")
print("PASS: PartyMemberFrame1 dragged back to Game View updates savedMainPositions")

-- ============================================================================
-- TEST 5: Forever yields protected HUD placement to Blizzard Edit Mode
-- ============================================================================
addon.isForever = true
C_AddOns = { IsAddOnLoaded = function(name) return name == "EllesmereUIRaidFrames" end }
assert(addon.HasCustomPartyFrames and addon.HasCustomPartyFrames(),
    "Offhand must detect EllesmereUI's loaded Party/Raid Frames module")
C_AddOns = nil
MainActionBar = makeMockFrame("MainActionBar", 500, 45)
MainActionBar.IsInDefaultPosition = function() return true end
local originalMainSetPoint = MainActionBar.SetPoint
PlayerFrame = makeMockFrame("PlayerFrame", 232, 100)
local originalPlayerSetPoint = PlayerFrame.SetPoint
local EditModeManagerFrame = makeMockFrame("EditModeManagerFrame", 600, 60)
EditModeManagerFrame:Hide()
local EditModeSystemSettingsDialog = makeMockFrame("EditModeSystemSettingsDialog", 400, 300)
local EditModeLayoutDialog = makeMockFrame("EditModeLayoutDialog", 420, 240)
local EditModeImportLayoutDialog = makeMockFrame("EditModeImportLayoutDialog", 520, 360)
local EditModeImportLayoutLinkDialog = makeMockFrame("EditModeImportLayoutLinkDialog", 520, 360)
local EditModeUnsavedChangesDialog = makeMockFrame("EditModeUnsavedChangesDialog", 350, 150)
EditModeSystemSettingsDialog:Hide()
EditModeLayoutDialog:Hide()
EditModeImportLayoutDialog:Hide()
EditModeImportLayoutLinkDialog:Hide()
EditModeUnsavedChangesDialog:Hide()
Enum = {
    EditModeSystem = { ActionBar = 1 },
    EditModeActionBarSystemIndices = { MainBar = 1 },
}
local layoutData = {
    -- Forever exposes Modern=1 and Classic=2 as global identifiers, reserves
    -- identifier 3, then maps custom layouts from layouts[1] to identifier 4.
    activeLayout = 6,
    layouts = {
        {layoutName = "123", layoutType = 1},
        {layoutName = "432", layoutType = 1},
        {
            layoutName = "Offhand",
            layoutType = 1,
            systems = {
                {system = 1, systemIndex = 1, isInDefaultPosition = true},
            },
        },
        {layoutName = "777", layoutType = 1},
        {layoutName = "666", layoutType = 1},
    },
}
local selectedLayout
C_EditMode = {
    GetLayouts = function() return layoutData end,
    SetActiveLayout = function(index)
        selectedLayout = index
        layoutData.activeLayout = index
    end,
}

-- Simulate on-demand loading of Blizzard_EditMode
addon.HUD.editModeLoadScheduled = nil
local panelAttributeWrites = UIParent.attributeWrites or 0
GameMenuFrame_Show = function()
    GameMenuFrame:Show()
    GameMenuFrame:ClearAllPoints()
    GameMenuFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
end
addon.HUD:HookFrames()
do
    local before = #combatQueue
    combatLocked = true
    addon.HUD.editModeLoadScheduled()
    assert(#combatQueue == before + 1, "login during combat must defer Edit Mode preparation")
    combatLocked = false
    table.remove(combatQueue)()
end
addon.HUD:AlignHUDFrames(metrics)
GameMenuFrame_Show()
do
local nativeMenuPoint = GameMenuFrame.points[1]
assert(nativeMenuPoint[1] == "CENTER" and nativeMenuPoint[3] == "BOTTOMLEFT"
    and nativeMenuPoint[4] == (metrics.gameLeft+metrics.gameRight)/2
    and nativeMenuPoint[5] == (metrics.gameBottom+metrics.gameTop)/2,
    "direct native GameMenuFrame_Show must reach physical Mainhand without ToggleGameMenu")
end
do
    GameMenuFrame.ofaMovable = true
    addon.HUD:HookFrames()
    local function restoreMoverPoint()
        GameMenuFrame:ClearAllPoints()
        GameMenuFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 2229, 1117)
    end
    for i = 1, 2 do
        restoreMoverPoint()
        assert(GameMenuFrame.points[1][1] == "CENTER" and GameMenuFrame.points[1][3] == "BOTTOMLEFT",
            "both OneForAll show passes must finish at Mainhand center")
    end
    metrics.isSpanned = false
    restoreMoverPoint()
    assert(GameMenuFrame.points[1][1] == "CENTER" and GameMenuFrame.points[1][3] == "CENTER",
        "a restored single window must use its own center")
    GameMenuFrame.ofaMoving = true
    restoreMoverPoint()
    assert(GameMenuFrame.points[1][1] == "TOPLEFT", "yield while the player drags the menu")
    GameMenuFrame.ofaMoving, GameMenuFrame.ofaMovable = nil, nil
    metrics.isSpanned = true
end
do
    ConsolePort = {}
    ShowUIPanel(GameMenuFrame)
    GameMenuFrame:ClearAllPoints()
    GameMenuFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    flushTimers()
    local point = GameMenuFrame.points[1]
    assert(point[3] == "BOTTOMLEFT" and point[4] == (metrics.gameLeft+metrics.gameRight)/2,
        "the standard Game Menu also needs Mainhand placement after a ConsolePort panel open")
    function GameMenuFrame:GetParent() return UIParent end
    GameMenuFrame.IsProtected = function() return true end
    GameMenuFrame:ClearAllPoints()
    GameMenuFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    addon.HUD:HookFrames()
    assert(GameMenuFrame.points[1][3] == "BOTTOMLEFT"
        and GameMenuFrame.points[1][4] == (metrics.gameLeft+metrics.gameRight)/2,
        "the protected ConsolePort menu must adopt the native center")
    local originalScale = GameMenuFrame.GetEffectiveScale
    GameMenuFrame.GetEffectiveScale = function() return 2 end
    addon.HUD:HookFrames()
    assert(GameMenuFrame.points[1][4] == (metrics.gameLeft+metrics.gameRight)/4,
        "a later opening must adjust the previously owned anchor for the menu's scale")
    metrics.isSpanned = false
    addon.MenuPlacement:Refresh()
    assert(GameMenuFrame.points[1][3] == "CENTER" and GameMenuFrame.points[1][4] == 0,
        "the protected controller menu must still release its own Mainhand anchor")
    metrics.isSpanned = true
    addon.HUD:HookFrames()
    GameMenuFrame:ClearAllPoints()
    GameMenuFrame:SetPoint("CENTER", UIParent, "CENTER", 30, 25)
    addon.HUD:HookFrames()
    assert(GameMenuFrame.points[1][3] == "CENTER" and GameMenuFrame.points[1][4] == 30,
        "the protected menu must retain an external anchor")
    GameMenuFrame.GetEffectiveScale = originalScale
    GameMenuFrame.IsProtected = function() return false end
    ConsolePort = nil
end
GameMenuFrame:Hide()
assert((UIParent.attributeWrites or 0) == panelAttributeWrites,
    "Forever must not write legacy UIParent panel-layout attributes")

assert(MainActionBar.SetPoint == originalMainSetPoint,
    "Forever must not install a SetPoint repair hook on MainActionBar")
assert(#MainActionBar.points == 0,
    "Forever must not directly anchor MainActionBar")
assert(PlayerFrame.SetPoint == originalPlayerSetPoint,
    "Forever must not install a SetPoint repair hook on PlayerFrame")
assert(#PlayerFrame.points == 0,
    "Forever must not directly anchor PlayerFrame")

-- Forever can load Blizzard_EditMode after Offhand's canvas initialization.
-- Protected unit frames must still be rejected when the manager did not exist
-- at the time draggable-frame discovery first ran.
local party2PointCount = #PartyMemberFrame2.points
addon.db.savedWorkspacePositions.EditModeManagerFrame = { point = "CENTER", x = 200, y = 200 }
addon.db.savedMainPositions.EditModeManagerFrame = { point = "CENTER", x = 200, y = 200 }
addon.db.openWorkspacePanels = { EditModeManagerFrame = true }
RegisterUIPanel(EditModeManagerFrame)
assert(not EditModeManagerFrame:IsShown()
        and addon.db.savedWorkspacePositions.EditModeManagerFrame == nil
        and addon.db.savedMainPositions.EditModeManagerFrame == nil
        and addon.db.openWorkspacePanels.EditModeManagerFrame == nil,
    "a load-on-demand Edit Mode registration must purge stale persistence without opening Edit Mode")
addon.db.savedWorkspacePositions.EditModeManagerFrame = { point = "CENTER", x = 200, y = 200 }
addon.db.savedMainPositions.EditModeManagerFrame = { point = "CENTER", x = 200, y = 200 }
addon.db.openWorkspacePanels.EditModeManagerFrame = true
addon.Canvas.MakePanelDraggable(PartyMemberFrame2)
addon.Canvas:TryMakeFrameDraggable(EditModeManagerFrame)
addon.Canvas:EnableFreeDragging()
addon.Canvas.RestoreWorkspacePosition(PartyMemberFrame2)
addon.Canvas.OnPanelDragStop(PartyMemberFrame2)
assert(not PartyMemberFrame2._OffhandMovable and not PartyMemberFrame2.movable,
    "Forever must not make party frames movable")
assert(not EditModeManagerFrame._OffhandMovable and not EditModeManagerFrame.movable,
    "Forever must not make EditModeManagerFrame movable")
assert(not EditModeManagerFrame._OffhandRetailChatExitHooked
        and next(EditModeManagerFrame.scripts) == nil,
    "Forever must not attach even read-only hooks to EditModeManagerFrame")
assert(not EditModeManagerFrame:IsShown()
        and addon.db.savedWorkspacePositions.EditModeManagerFrame == nil
        and addon.db.savedMainPositions.EditModeManagerFrame == nil
        and addon.db.openWorkspacePanels.EditModeManagerFrame == nil,
    "Forever must purge stale Edit Mode persistence without reopening the manager")
assert(not addon.Canvas:QueuePersistentPanelRestore(EditModeManagerFrame, "EditModeManagerFrame"),
    "generic persistence must reject the Forever Edit Mode manager")
flushTimers()
assert(not EditModeManagerFrame:IsShown(),
    "load-on-demand persistence must never reopen Forever Edit Mode")
assert(#PartyMemberFrame2.points == party2PointCount,
    "Forever must not restore or save party-frame anchors through Canvas")

-- A bottom-aligned 1080p workspace beside a 2160p Mainhand leaves real
-- UIParent coordinates above the workspace with no physical display. Detect a
-- Blizzard Party Frame there and guide the player without touching its anchor.
-- Keep the other visible protected-HUD candidates inside a physical display so
-- this scenario identifies PartyFrame deterministically.
TargetFrame:ClearAllPoints()
TargetFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 2200, 200)
DamageMeter:ClearAllPoints()
DamageMeter:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 2500, 200)
PartyFrame = makeMockFrame("PartyFrame", 300, 220)
PartyFrame.IsProtected = function() return true end
PartyFrame:ClearAllPoints()
PartyFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 200, 1400)
local partyRecoveryPointCount = #PartyFrame.points
local partyRecoveryPromptCount, partyRecoveryPromptHidden = 0, 0
local partyRecoveryPromptNames = {}
addon.ShowForeverPartyFrameRecoveryPrompt = function(_, frameName)
    partyRecoveryPromptCount = partyRecoveryPromptCount + 1
    partyRecoveryPromptNames[#partyRecoveryPromptNames + 1] = frameName
end
addon.HideForeverPartyFrameRecoveryPrompt = function()
    partyRecoveryPromptHidden = partyRecoveryPromptHidden + 1
end
local partyRecoveryMetrics = {
    isSpanned = true, screenWidth = 5760, screenHeight = 2160,
    gameLeft = 1920, gameBottom = 0, gameRight = 5760, gameTop = 2160,
    workspaceLeft = 0, workspaceBottom = 0, workspaceRight = 1920, workspaceTop = 1080,
}
EditModeManagerFrame:Show()
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(partyRecoveryPromptCount == 0
        and addon.HUD.foreverPartyFrameOutsideDisplays == "PartyFrame",
    "Forever must remember a lost Party Frame without interrupting Edit Mode")
local groupDiagnostics = addon.HUD:GetForeverGroupFrameDiagnostics()
assert(groupDiagnostics:find("Group=no", 1, true)
        and groupDiagnostics:find("EditMode=open", 1, true)
        and groupDiagnostics:find("PartyFrame=shown@", 1, true),
    "Forever group-frame diagnostics must distinguish Edit Mode preview visibility")
assert(#PartyFrame.points == partyRecoveryPointCount
        and PartyFrame.points[1][1] == "BOTTOMLEFT",
    "Party Frame recovery detection must remain read-only")
EditModeManagerFrame:Hide()
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(partyRecoveryPromptCount == 1,
    "Forever must offer recovery after Edit Mode closes")
assert(partyRecoveryPromptNames[1] == "PartyFrame",
    "Forever recovery guidance must identify the affected protected HUD frame, got "
        .. tostring(partyRecoveryPromptNames[1]))
local previousMainhand = addon.Mainhand
local repairLayoutCalls, repairReloadCalls = 0, 0
local repairLayoutOptions
addon.Mainhand = {
    CreateOrUpdateEditModeLayout = function(_, options)
        repairLayoutCalls = repairLayoutCalls + 1
        repairLayoutOptions = options
        return true, "Offhand - Mainhand - Test", 7
    end,
    PromptReload = function() repairReloadCalls = repairReloadCalls + 1 end,
}
local repaired, repairedName, repairedFrames = addon.HUD:RepairProtectedHUDLayout()
assert(repaired and repairedName == "Offhand - Mainhand - Test" and repairedFrames == 7
        and repairLayoutCalls == 1 and repairReloadCalls == 1,
    "the recovery hardware click must rebuild the Blizzard layout and request reload")
assert(repairLayoutOptions and repairLayoutOptions.repairFrameName == "PartyFrame",
    "protected-HUD recovery did not target the detected Party frame")
assert(#PartyFrame.points == partyRecoveryPointCount,
    "layout recovery must not directly mutate the protected Party Frame")
addon.Mainhand = previousMainhand
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(partyRecoveryPromptCount == 1,
    "successful protected-HUD recovery must suppress repeats until placement changes")
PartyFrame:ClearAllPoints()
PartyFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 200, 200)
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(partyRecoveryPromptHidden == 1
        and addon.HUD.foreverPartyFrameOutsideDisplays == nil,
    "recovering Party Frames must clear the guidance state")

-- The same bounded, read-only recovery must cover other persistent protected
-- Edit Mode systems. PetFrame represents the conditional unit-frame family;
-- transient popups and nameplates intentionally use separate lifecycles.
PlayerFrame = makeMockFrame("PlayerFrame", 180, 80)
PlayerFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 500, 1500)
EditModeManagerFrame:Show()
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(addon.HUD.foreverPartyFrameOutsideDisplays == "PlayerFrame",
    "record the off-screen PlayerFrame preview before leaving Edit Mode")
EditModeManagerFrame:Hide()
EditModeManagerFrame.editModeActive = true
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(partyRecoveryPromptCount == 1 and addon.HUD.foreverPartyFrameOutsideDisplays == "PlayerFrame",
    "temporarily hiding Edit Mode must not prompt for repair while the native editor is still active")
EditModeManagerFrame.editModeActive = false
PlayerFrame:ClearAllPoints()
PlayerFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 2500, 300)
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(partyRecoveryPromptCount == 1 and addon.HUD.foreverPartyFrameOutsideDisplays == nil,
    "a reachable live PlayerFrame after Edit Mode must clear the stale preview candidate")
PlayerFrame = nil

PetFrame = makeMockFrame("PetFrame", 180, 80)
PetFrame.IsProtected = function() return true end
PetFrame:ClearAllPoints()
PetFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 500, 1500)
local petRecoveryPointCount = #PetFrame.points
EditModeManagerFrame:Show()
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(partyRecoveryPromptCount == 1
        and addon.HUD.foreverPartyFrameOutsideDisplays == "PetFrame",
    "protected HUD detection must remember Edit Mode evidence without prompting")
EditModeManagerFrame:Hide()
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(partyRecoveryPromptCount == 2 and partyRecoveryPromptNames[2] == "PetFrame",
    "Forever must detect non-party protected HUD frames in mixed-height dead space")
local protectedHUDDiagnostics = addon.HUD:GetForeverProtectedHUDDiagnostics(partyRecoveryMetrics)
assert(protectedHUDDiagnostics:find("EditMode=closed", 1, true)
        and protectedHUDDiagnostics:find("Outside=not-scanned", 1, true)
        and protectedHUDDiagnostics:find("Candidate=PetFrame", 1, true),
    "Forever diagnostics must distinguish an Edit Mode candidate from dormant roots")
addon.Canvas:TryMakeFrameDraggable(PetFrame)
assert(not PetFrame._OffhandMovable and not PetFrame.movable
        and #PetFrame.points == petRecoveryPointCount
        and PetFrame.points[1][1] == "BOTTOMLEFT",
    "protected HUD recovery must diagnose PetFrame without mutating its anchor")
PetFrame:ClearAllPoints()
PetFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 500, 300)
EditModeManagerFrame:Show()
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
EditModeManagerFrame:Hide()
assert(partyRecoveryPromptHidden == 3
        and addon.HUD.foreverPartyFrameOutsideDisplays == nil,
    "recovering a non-party protected HUD frame must clear the guidance state")

-- Retail uses the same Blizzard Edit Mode ownership model. It must receive the
-- same read-only dead-space diagnosis without enabling Forever-only recovery.
addon.isForever = false
addon.isRetail = true
PetFrame:ClearAllPoints()
PetFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 500, 1500)
StatusTrackingBarManager = makeMockFrame("StatusTrackingBarManager", 1000, 20)
StatusTrackingBarManager:ClearAllPoints()
StatusTrackingBarManager:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 200, 1500)
local promptsBeforeRetailLoginScan = partyRecoveryPromptCount
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(partyRecoveryPromptCount == promptsBeforeRetailLoginScan
        and addon.HUD.foreverPartyFrameOutsideDisplays == nil,
    "Retail normal login must ignore dormant PetFrame and StatusTrackingBarManager roots")
StatusTrackingBarManager:ClearAllPoints()
StatusTrackingBarManager:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 2500, 100)
EditModeManagerFrame:Show()
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
EditModeManagerFrame:Hide()
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(partyRecoveryPromptCount == 3 and partyRecoveryPromptNames[3] == "PetFrame",
    "Retail must detect protected Edit Mode HUD frames in mixed-height dead space")
assert(addon.HUD:GetForeverProtectedHUDDiagnostics(partyRecoveryMetrics)
        :find("Candidate=PetFrame", 1, true),
    "Retail diagnostics must retain the protected HUD candidate observed in Edit Mode")
PetFrame:ClearAllPoints()
PetFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 500, 300)
EditModeManagerFrame:Show()
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
EditModeManagerFrame:Hide()

-- StatusTrackingBarManager is an Edit Mode ownership proxy whose reported root
-- bounds can remain in mixed-height dead space even while its visible bars are
-- correctly placed. Rebuilding the layout cannot change that proxy, so it must
-- never start the Repair HUD loop when Edit Mode closes.
StatusTrackingBarManager:ClearAllPoints()
StatusTrackingBarManager:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 200, 1500)
local promptsBeforeStatusProxyScan = partyRecoveryPromptCount
EditModeManagerFrame:Show()
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
EditModeManagerFrame:Hide()
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(partyRecoveryPromptCount == promptsBeforeStatusProxyScan
        and addon.HUD.foreverPartyFrameOutsideDisplays == nil,
    "Retail StatusTrackingBarManager ownership proxy must not trigger Repair HUD")
assert(not addon.HUD:GetForeverProtectedHUDDiagnostics(partyRecoveryMetrics)
        :find("StatusTrackingBarManager", 1, true),
    "Retail diagnostics must not report the unreliable status-bar ownership proxy")

-- Retail's MinimapCluster ownership root can remain in the void while the
-- visible Minimap child is correctly placed by the selected layout. Trust the
-- visible child, but retain recovery when both presentation and root are lost.
MinimapCluster = makeMockFrame("MinimapCluster", 260, 260)
MinimapCluster:ClearAllPoints()
MinimapCluster:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 200, 1500)
Minimap = makeMockFrame("Minimap", 220, 220)
Minimap:ClearAllPoints()
Minimap:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 5200, 300)
local promptsBeforeMinimapProxyScan = partyRecoveryPromptCount
EditModeManagerFrame:Show()
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(addon.HUD.foreverPartyFrameOutsideDisplays == nil,
    "Retail must ignore an offscreen MinimapCluster when its visible minimap is reachable")
Minimap:ClearAllPoints()
Minimap:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 200, 1500)
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(addon.HUD.foreverPartyFrameOutsideDisplays == "MinimapCluster",
    "Retail must retain recovery when the MinimapCluster and visible minimap are unreachable")
Minimap:ClearAllPoints()
Minimap:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 5200, 300)
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
EditModeManagerFrame:Hide()
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(partyRecoveryPromptCount == promptsBeforeMinimapProxyScan
        and addon.HUD.foreverPartyFrameOutsideDisplays == nil,
    "a reachable visible minimap must clear its stale ownership-root candidate")

-- Retail can leave its legacy PartyFrame ownership root in dead space while
-- the selected layout's visible member presentation is correctly on Mainhand.
-- The stale proxy must not restart Repair HUD after a successful reload.
PartyFrame:ClearAllPoints()
PartyFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 200, 1400)
local retailVisiblePartyMember = makeMockFrame("RetailVisiblePartyMember", 180, 80)
retailVisiblePartyMember:ClearAllPoints()
retailVisiblePartyMember:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 5000, 300)
PartyFrame.GetChildren = function() return retailVisiblePartyMember end
local promptsBeforeStaleRetailProxy = partyRecoveryPromptCount
EditModeManagerFrame:Show()
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(partyRecoveryPromptCount == promptsBeforeStaleRetailProxy
        and addon.HUD.foreverPartyFrameOutsideDisplays == nil,
    "Retail must ignore an offscreen PartyFrame proxy when its visible member is reachable")
EditModeManagerFrame:Hide()
assert(addon.HUD:GetForeverProtectedHUDDiagnostics(partyRecoveryMetrics)
        :find("Candidate=none", 1, true),
    "Retail diagnostics must not retain a stale PartyFrame proxy as a candidate")
PartyFrame.GetChildren = nil
PartyFrame:ClearAllPoints()
PartyFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 200, 200)
addon.isForever = true
addon.isRetail = nil
EditModeManagerFrame:Hide()

-- Classic and Anniversary expose Blizzard Edit Mode as a load-on-demand
-- capability rather than a Retail project identity. Once that capability is
-- present, their protected frames need the same dead-space recovery path.
addon.isForever = false
PetFrame:ClearAllPoints()
PetFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 500, 1500)
EditModeManagerFrame:Show()
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
EditModeManagerFrame:Hide()
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(partyRecoveryPromptCount == 4 and partyRecoveryPromptNames[4] == "PetFrame",
    "Classic-family Edit Mode clients must detect protected HUD frames in dead space")
PetFrame:ClearAllPoints()
PetFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 500, 300)
EditModeManagerFrame:Show()
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
EditModeManagerFrame:Hide()
addon.isForever = true

local protectedPanel = makeMockFrame("ProtectedPanel", 300, 200)
protectedPanel.TitleText = {}
protectedPanel.IsProtected = function() return true end
local forbiddenPanel = makeMockFrame("ForbiddenPanel", 300, 200)
forbiddenPanel.TitleText = {}
forbiddenPanel.IsForbidden = function() return true end
addon.Canvas:TryMakeFrameDraggable(protectedPanel)
addon.Canvas:TryMakeFrameDraggable(forbiddenPanel)
assert(not protectedPanel._OffhandMovable and not protectedPanel.movable,
    "Generic discovery must not mutate protected panels")
assert(not forbiddenPanel._OffhandMovable and not forbiddenPanel.movable,
    "Generic discovery must not mutate forbidden panels")
local damageMeterPoints = #DamageMeter.points
addon.Canvas:TryMakeFrameDraggable(DamageMeter)
flushTimers()
assert(not DamageMeter._OffhandMovable and not DamageMeter.movable
        and #DamageMeter.points == damageMeterPoints,
    "Edit Mode Damage Meter must remain outside generic drag and popup rescue")

ShowUIPanel(EditModeManagerFrame)
flushTimers()

local editPt = EditModeManagerFrame.points[#EditModeManagerFrame.points]
assert(EditModeManagerFrame:GetAttribute("UIPanelLayout-centerFrameSkipAnchoring") == nil,
    "Forever must not write Edit Mode panel-layout attributes")
assert(UIPanelWindows.EditModeManagerFrame.centerFrameSkipAnchoring == nil,
    "Forever must not mutate Edit Mode panel metadata")
assert(editPt == nil,
    "Forever must leave EditModeManagerFrame anchors entirely Blizzard-owned")
local editPointCount = #EditModeManagerFrame.points
EditModeManagerFrame:Hide()
ShowUIPanel(EditModeManagerFrame)
flushTimers()
assert(#EditModeManagerFrame.points == editPointCount,
    "Forever must not alter the Edit Mode manager when it reopens")

-- Companion geometry changes must not cause addon writes to the manager.
local originalGameTop = metrics.gameTop
metrics.gameTop = originalGameTop - 200
flushTimers()
local resizedEditPt = EditModeManagerFrame.points[#EditModeManagerFrame.points]
assert(resizedEditPt == nil,
    "Forever must not reanchor Edit Mode after a late Companion span")
metrics.gameTop = originalGameTop
flushTimers()
assert(#EditModeManagerFrame.points == 0,
    "Forever must preserve native Edit Mode ownership across geometry changes")
assert(selectedLayout == nil,
    "Forever must not auto-select an Offhand layout whose main action bar is still in its full-canvas default position")
assert(OffhandCharDB.editModeLayoutName == nil,
    "Forever must not create a character layout preference during ordinary login")
assert(addon.HUD.editModeGuidanceShown,
    "Forever must guide the player to configure an unpositioned Offhand Edit Mode layout")
do
    local previous = addon.EditModeLibrary
    addon.EditModeLibrary = {HandlesDisplaySetup = function() return true end}
    addon.HUD.editModeGuidanceShown, addon.HUD.editModeLoadScheduled = nil, nil
    addon.HUD:HookFrames()
    flushTimers()
    assert(not addon.HUD.editModeGuidanceShown and not selectedLayout,
        "a verified display link should not trigger legacy Mainhand guidance")
    addon.EditModeLibrary = previous
    local wasSpanned = metrics.isSpanned
    metrics.isSpanned = false
    addon.HUD.editModeLoadScheduled = nil
    addon.HUD:HookFrames()
    flushTimers()
    assert(not addon.HUD.editModeGuidanceShown, "a restored one-screen HUD needs no span setup warning")
    metrics.isSpanned = wasSpanned
end

-- A mixed-height span can place the Edit Mode manager in the physical void.
-- Keep the opt-out manual path covered before exercising automatic recovery.
addon.db.autoRecoverEditModeControls = false
-- Detection and acknowledgement must not attach handlers or mutate Blizzard
-- state: moving the manager breaks native drag behavior for Party Frames.
WorldFrame = makeMockFrame("WorldFrame", 2560, 1440)
local editModePromptCount, editModePromptHidden = 0, 0
addon.ShowForeverEditModeControlsPrompt = function() editModePromptCount = editModePromptCount + 1 end
addon.HideForeverEditModeControlsPrompt = function() editModePromptHidden = editModePromptHidden + 1 end
EditModeManagerFrame:ClearAllPoints()
EditModeManagerFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1268, 1586)
local voidManagerPointCount = #EditModeManagerFrame.points
EditModeLayoutDialog:ClearAllPoints()
EditModeLayoutDialog:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT",
    metrics.gameLeft + 200, metrics.gameBottom + 200)
EditModeLayoutDialog:Show()
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
assert(editModePromptCount == 0,
    "reachable Edit Mode modal must suppress manager recovery while it has focus")
EditModeLayoutDialog:Hide()
lastTimerDelay = nil
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
assert(editModePromptCount == 0,
    "off-screen Edit Mode controls must wait for native positioning to settle")
assert(lastTimerDelay and lastTimerDelay > 0 and lastTimerDelay <= 0.25,
    "persistent Edit Mode recovery must confirm promptly")
flushTimers()
assert(editModePromptCount == 1, "Forever must offer recovery when Edit Mode controls are in the void")
assert(#EditModeManagerFrame.points == voidManagerPointCount
        and EditModeManagerFrame.points[1][1] == "BOTTOMLEFT",
    "Edit Mode void detection must remain read-only")
assert(next(EditModeManagerFrame.scripts) == nil,
    "Edit Mode recovery must not attach scripts to Blizzard's manager")
assert(addon.HUD:BringForeverEditModeControlsToMainhand(),
    "player-click recovery must bring the unprotected manager to Mainhand")
assert(editModePromptHidden == 0,
    "the Accept callback must let Blizzard close its popup without a re-entrant hide")
local recoveredManagerPoint = EditModeManagerFrame.points[1]
assert(recoveredManagerPoint and recoveredManagerPoint[1] == "CENTER"
        and recoveredManagerPoint[2] == UIParent,
    "Edit Mode recovery must center the manager without changing panel metadata")
assert(UIPanelWindows.EditModeManagerFrame.area == "center"
        and EditModeManagerFrame:GetAttribute("UIPanelLayout-centerFrameSkipAnchoring") == nil,
    "Edit Mode recovery must not mutate Blizzard panel metadata or attributes")
EditModeManagerFrame:Hide()
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
assert(editModePromptHidden >= 1 and addon.HUD.foreverEditModeManagerWasShown == nil,
    "Closing Edit Mode must reset control-window recovery for its next opening")

-- The manager toolbar can fit inside Mainhand while the separate settings
-- dialog is mostly in the void. That state needs the same read-only guidance.
EditModeManagerFrame:ClearAllPoints()
EditModeManagerFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT",
    metrics.gameLeft + 100, metrics.gameBottom + 100)
EditModeManagerFrame:Show()
EditModeSystemSettingsDialog:ClearAllPoints()
EditModeSystemSettingsDialog:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1268, 1586)
EditModeSystemSettingsDialog:Show()
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
flushTimers()
assert(editModePromptCount == 2,
    "Forever must detect an off-screen Edit Mode settings dialog even when its manager fits")
assert(#EditModeSystemSettingsDialog.points == 1
        and EditModeSystemSettingsDialog.points[1][1] == "BOTTOMLEFT",
    "Edit Mode settings-dialog recovery guidance must remain read-only")
assert(addon.HUD:BringForeverEditModeControlsToMainhand(),
    "player-click recovery must bring an off-screen settings dialog to Mainhand")
local recoveredSettingsPoint = EditModeSystemSettingsDialog.points[1]
assert(recoveredSettingsPoint and recoveredSettingsPoint[1] == "CENTER"
        and recoveredSettingsPoint[2] == UIParent,
    "Edit Mode settings-dialog recovery must center the unprotected dialog")
EditModeSystemSettingsDialog:Hide()
EditModeManagerFrame:Hide()
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
EditModeManagerFrame:Show()

-- Current Edit Mode builds reuse one transactional dialog for save, rename,
-- and delete. Even while its native anchor is settling outside a display, it
-- must suppress the manager warning rather than create a competing modal.
EditModeManagerFrame:ClearAllPoints()
EditModeManagerFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT",
    metrics.gameLeft + 100, metrics.gameBottom + 100)
EditModeLayoutDialog:ClearAllPoints()
EditModeLayoutDialog:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1268, 1586)
EditModeLayoutDialog:Show()
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
assert(editModePromptCount == 2,
    "layout dialog must not trigger recovery while Blizzard positions it")
assert(EditModeLayoutDialog.points[1][1] == "CENTER"
        and EditModeLayoutDialog.points[1][2] == UIParent,
    "off-screen layout dialog must be recovered non-modally to Mainhand")
EditModeLayoutDialog:ClearAllPoints()
EditModeLayoutDialog:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT",
    metrics.gameLeft + 200, metrics.gameBottom + 200)
flushTimers()
assert(editModePromptCount == 2,
    "layout dialog that settles on-screen must cancel its pending recovery prompt")
EditModeLayoutDialog:ClearAllPoints()
EditModeLayoutDialog:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1268, 1586)
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
flushTimers()
assert(editModePromptCount == 2,
    "off-screen layout save dialog must not inject a competing recovery modal")
local recoveredLayoutDialogPoint = EditModeLayoutDialog.points[1]
assert(recoveredLayoutDialogPoint and recoveredLayoutDialogPoint[1] == "CENTER"
        and recoveredLayoutDialogPoint[2] == UIParent,
    "Edit Mode layout save dialog must be centered without a recovery popup")
EditModeLayoutDialog:Hide()
-- Once the dialog becomes reachable/hidden, its prompt state must clear so
-- Blizzard can reuse the same frame for a later delete confirmation.
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
assert(addon.HUD.foreverEditModeControlsPromptShown == nil
        and addon.HUD.foreverEditModeControlsPromptDeclined == nil
        and addon.HUD.foreverEditModeOutsideControl == nil,
    "resolved Edit Mode modal must reset recovery state for delete-layout reuse")
EditModeLayoutDialog:ClearAllPoints()
EditModeLayoutDialog:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1268, 1586)
EditModeLayoutDialog:Show()
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
flushTimers()
assert(editModePromptCount == 2,
    "reused delete dialog must not receive an automatic recovery prompt")
assert(EditModeLayoutDialog.points[1][1] == "CENTER"
        and EditModeLayoutDialog.points[1][2] == UIParent,
    "reused delete dialog must be recovered non-modally to Mainhand")
EditModeLayoutDialog:Hide()

local originalLayoutDialogIsProtected = EditModeLayoutDialog.IsProtected
EditModeLayoutDialog.IsProtected = function() return true end
EditModeLayoutDialog:ClearAllPoints()
EditModeLayoutDialog:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1268, 1586)
EditModeLayoutDialog:Show()
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
flushTimers()
assert(EditModeLayoutDialog.points[1][1] == "BOTTOMLEFT" and editModePromptCount == 2,
    "non-modal recovery must never move or prompt for a protected layout dialog")
EditModeLayoutDialog.IsProtected = originalLayoutDialogIsProtected
EditModeLayoutDialog:Hide()
EditModeManagerFrame:Hide()
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
EditModeManagerFrame:Show()

-- Cooldown Manager layout dialogs open independently of Edit Mode.
do
    EditModeManagerFrame:Hide()
    addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
    local promptsBefore = editModePromptCount
    for _, name in ipairs({ "CooldownViewerImportLayoutDialog", "CooldownViewerLayoutDialog" }) do
        local dialog = makeMockFrame(name, 520, 360)
        _G[name] = dialog
        dialog:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1268, 1586)
        combatLocked = true
        addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
        assert(dialog.setPointCalls == 1, name .. " must stay untouched in combat")
        combatLocked = false
        dialog.IsProtected = function() return true end
        addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
        assert(dialog.setPointCalls == 1, name .. " must stay untouched when protected")
        dialog.IsProtected = function() return false end
        dialog.IsForbidden = function() return true end
        addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
        assert(dialog.setPointCalls == 1, name .. " must stay untouched when forbidden")
        dialog.IsForbidden = function() return false end
        addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
        local x, y = dialog:GetCenter()
        assert(dialog.setPointCalls == 2 and editModePromptCount == promptsBefore
            and math.abs(x - (metrics.gameLeft + metrics.gameRight) / 2) < 1
            and math.abs(y - (metrics.gameBottom + metrics.gameTop) / 2) < 1,
            name .. " must recover to Mainhand without Edit Mode or a prompt")

        dialog:ClearAllPoints()
        dialog:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        local oldChildren, oldSpecial = UIParent.children, UISpecialFrames
        UIParent.children, UISpecialFrames = { dialog }, { name }
        dialog.HookScript = function() error(name .. " must not receive generic popup hooks") end
        local gameTop = metrics.gameTop
        metrics.gameTop = 1500
        addon.HUD.popupTicker.callback()
        metrics.gameTop = gameTop
        UIParent.children, UISpecialFrames = oldChildren, oldSpecial
        assert(dialog.setPointCalls == 3 and dialog.points[1][4] == 0 and dialog.points[1][5] == 0,
            name .. " must keep its reachable stock anchor through the full popup ticker")
        _G[name] = nil
    end
    EditModeManagerFrame:Show()
end

-- Restoring the window to one monitor is when a stale spanned Edit Mode
-- control is most likely to be unreachable. Recovery must continue to offer
-- the same player-click action in the explicit topology-mismatch state.
local singleScreenMetrics = {
    gameLeft = 0, gameBottom = 0, gameRight = 2560, gameTop = 1440,
    workspaceLeft = 0, workspaceBottom = 0, workspaceRight = 0, workspaceTop = 0,
    screenWidth = 2560, screenHeight = 1440, isSpanned = false,
    topologyStatus = "MISMATCH",
}
EditModeManagerFrame:ClearAllPoints()
EditModeManagerFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 3100, 1700)
addon.HUD:UpdateForeverEditModeControlsRecovery(singleScreenMetrics)
flushTimers()
assert(editModePromptCount == 3,
    "single-screen recovery must offer the off-screen Edit Mode controls action")
assert(addon.HUD:BringForeverEditModeControlsToMainhand(),
    "single-screen player click must recover stale spanned Edit Mode controls")
local singleScreenManagerPoint = EditModeManagerFrame.points[1]
assert(singleScreenManagerPoint and singleScreenManagerPoint[1] == "CENTER"
        and singleScreenManagerPoint[2] == UIParent,
    "single-screen recovery must center the manager in the current game display")

-- Retail uses the same off-screen manager and system-settings controls. Its
-- project identity must not suppress the recovery popup or hardware-click fix.
addon.isForever = false
addon.isRetail = true
EditModeManagerFrame:ClearAllPoints()
EditModeManagerFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1268, 1586)
addon.HUD:UpdateForeverEditModeControlsRecovery(partyRecoveryMetrics)
flushTimers()
assert(editModePromptCount == 4,
    "Retail must offer recovery when its Edit Mode controls are in the void")
assert(addon.HUD:BringForeverEditModeControlsToMainhand(),
    "Retail's player-click recovery must bring Edit Mode controls to Mainhand")
local retailManagerPoint = EditModeManagerFrame.points[1]
assert(retailManagerPoint and retailManagerPoint[1] == "CENTER"
        and retailManagerPoint[2] == UIParent,
    "Retail Edit Mode recovery must center only its unprotected control window")
addon.isForever = true
addon.isRetail = nil

-- A disconnected saved display must temporarily use a built-in single-screen
-- layout rather than letting Blizzard clamp the spanned Offhand HUD into a
-- malformed arrangement. Reconnecting restores Offhand, unless the player
-- manually chose a different layout during recovery.
local recoveryPrompt
addon.ShowForeverLayoutRecoveryPrompt = function(_, kind) recoveryPrompt = kind end
local originalTopologyStatus, originalCompanionTopology, originalSpanned =
    metrics.topologyStatus, metrics.companionTopology, metrics.isSpanned
metrics.topologyStatus = "READY"
metrics.companionTopology = true
metrics.isSpanned = true
addon.HUD:UpdateForeverRecoveryLayout(metrics)
assert(OffhandCharDB.foreverEditModeLayoutName == "Offhand"
        and OffhandCharDB.foreverEditModeLayoutID == 6,
    "a healthy exact Forever span must adopt the active custom layout per character")
metrics.topologyStatus = "MISMATCH"
metrics.companionTopology = true
metrics.isSpanned = false
layoutData.activeLayout = 6
selectedLayout = nil
addon.HUD:UpdateForeverRecoveryLayout(metrics)
assert(recoveryPrompt == nil and OffhandCharDB.foreverEditModeRecovery == nil,
    "Forever must allow a normal launch grace period before declaring a display missing")
metrics.topologyStatus = "READY"
metrics.isSpanned = true
addon.HUD:UpdateForeverRecoveryLayout(metrics)
flushTimers()
assert(recoveryPrompt == nil and OffhandCharDB.foreverEditModeRecovery == nil,
    "A normal Companion span during the grace period must cancel missing-display recovery")
metrics.topologyStatus = "MISMATCH"
metrics.isSpanned = false
addon.HUD:UpdateForeverRecoveryLayout(metrics)
flushTimers()
assert(selectedLayout == nil and layoutData.activeLayout == 6 and recoveryPrompt == "fallback",
    "Forever must request a player click before selecting a protected single-screen layout")
assert(OffhandCharDB.foreverEditModeRecovery
        and OffhandCharDB.foreverEditModeRecovery.restoreLayoutID == 6
        and OffhandCharDB.foreverEditModeRecovery.restoreLayoutName == "Offhand"
        and OffhandCharDB.foreverEditModeRecovery.fallbackLayoutID == 1
        and OffhandCharDB.foreverEditModeRecovery.fallbackLayoutName == "Modern",
    "Forever must remember the protected layout handoff")
do
    local previous, checks = MainActionBar, 0
    local right = { DoesFitOnScreen = function() return true end }
    function right:UpdateVisibility()
        assert(layoutData.activeLayout == 1 and not metrics.isSpanned)
        checks = checks + 1
    end
    MainActionBar = { EndCaps = { RightEndCap = right } }
    addon.HUD:ApplyForeverRecoveryChoice("fallback")
    assert(checks == 0, "wait until the bags have moved back before checking the right end cap")
    flushTimers()
    assert(checks == 1, "Use Modern should let Blizzard recalculate the right end cap without opening Edit Mode")
    MainActionBar = previous
end
assert(selectedLayout == 1 and layoutData.activeLayout == 1
        and OffhandCharDB.foreverEditModeRecovery,
    "The single-screen recovery button must select Modern and retain the return handoff")

selectedLayout = nil
recoveryPrompt = nil
metrics.topologyStatus = "READY"
metrics.isSpanned = true
addon._displayGeometryTransitionActive = true
addon.HUD:UpdateForeverRecoveryLayout(metrics)
assert(not recoveryPrompt and not addon.HUD.foreverRecoveryPromptShown
    and OffhandCharDB.foreverEditModeRecovery.restoreLayoutID == 6,
    "A pending resize must not consume the restore prompt before ownership can be checked")
addon._displayGeometryTransitionActive = nil
addon.HUD:UpdateForeverRecoveryLayout(metrics)
assert(selectedLayout == nil and layoutData.activeLayout == 1 and recoveryPrompt == "restore",
    "Forever must request a player click before restoring its protected layout")
do
    local originalMainhand, originalShow, refreshName = addon.Mainhand, addon.ShowPopup
    addon.Mainhand = { CanRefreshRestoredLayout = function(_, name)
        return name == "Offhand" and layoutData.activeLayout == 6
    end }
    addon.ShowPopup = function(_, key, _, _, name)
        if key == "OFFHAND_MAINHAND_LAYOUT_ATTENTION" then refreshName = name end
    end
    addon.HUD:ApplyForeverRecoveryChoice("restore")
    flushTimers()
    assert(refreshName == "Offhand", "a confirmed restore must offer a separately approved refresh when needed")
    local oldRefresh, refreshed = addon.RefreshRestoredHUDLayout
    layoutData.activeLayout = 1
    OffhandCharDB.foreverEditModeRecovery = {restoreLayoutName="Offhand",restoreLayoutID=6,fallbackLayoutID=1}
    function addon.Mainhand:CanRefreshRestoredLayout(name, preflight)
        return name == "Offhand" and layoutData.activeLayout == (preflight and 1 or 6)
    end
    function addon:RefreshRestoredHUDLayout(name)
        refreshed = self.Mainhand:CanRefreshRestoredLayout(name)
        return refreshed
    end
    addon.HUD:ApplyForeverRecoveryChoice("restore", {id=5, name="Offhand"})
    assert(not refreshed and layoutData.activeLayout == 1, "stale approval cannot select a different layout")
    addon.HUD:ApplyForeverRecoveryChoice("restore", {id=6, name="Offhand"})
    assert(refreshed and layoutData.activeLayout == 6 and not OffhandCharDB.foreverEditModeRecovery)
    addon.RefreshRestoredHUDLayout = oldRefresh
    addon.Mainhand, addon.ShowPopup = originalMainhand, originalShow
end
assert(selectedLayout == 6 and layoutData.activeLayout == 6,
    "The restore button must select the remembered Offhand Edit Mode layout")
assert(OffhandCharDB.foreverEditModeRecovery == nil,
    "Forever must clear the completed protected layout handoff")

-- ABSENT is the normal packaged state for a deliberately manual span. It must
-- not trigger Companion recovery or replace the player's Edit Mode layout.
layoutData.activeLayout = 6
selectedLayout = nil
recoveryPrompt = nil
metrics.topologyStatus = "ABSENT"
metrics.companionTopology = false
metrics.isSpanned = false
addon.HUD:UpdateForeverRecoveryLayout(metrics)
flushTimers()
assert(selectedLayout == nil and layoutData.activeLayout == 6 and recoveryPrompt == nil,
    "Forever manual topology must not request Companion recovery")
assert(OffhandCharDB.foreverEditModeRecovery == nil,
    "Forever manual topology must not create a protected layout handoff")
metrics.topologyStatus = "READY"
metrics.companionTopology = true
metrics.isSpanned = true
recoveryPrompt = nil
addon.HUD:UpdateForeverRecoveryLayout(metrics)
assert(recoveryPrompt == nil and layoutData.activeLayout == 6,
    "Exact topology must preserve the manual setup's active Offhand layout")

-- Modern was selected with addons disabled. There is no recovery ticket.
-- The existing personal row can be offered on an exact Companion span, but
-- only an approved, still-current click may activate or update it.
do
    local main, prompt, refresh, library = addon.Mainhand, addon.ShowForeverLayoutRecoveryPrompt,
        addon.RefreshRestoredHUDLayout, addon.EditModeLibrary
    local candidate, offers, updates, eligible, action = nil, 0, 0, true
    addon.Mainhand = {CanRefreshRestoredLayout = function(_, name, preflight, offer)
        if not preflight then return false end
        assert(offer and offer.fallbackLayoutID == 1 and offer.restoreLayoutID == 6
            and name == offer.restoreLayoutName and name == "Offhand")
        return eligible, action
    end}
    function addon:ShowForeverLayoutRecoveryPrompt(kind, name, fallback, _, offer)
        assert(kind == "restore" and name == "Offhand" and fallback == "Modern")
        offers, candidate = offers+1, offer
    end
    function addon:RefreshRestoredHUDLayout(name)
        assert(name == "Offhand" and layoutData.activeLayout == 6)
        updates = updates + 1
        return true
    end
    local function observe() addon.HUD:UpdateForeverRecoveryLayout(metrics) end
    local function click(only)
        addon.HUD:ApplyForeverRecoveryChoice("restore", {session=candidate, name="Offhand", id=6, restoreOnly=only})
        assert(not OffhandCharDB.foreverEditModeRecovery)
    end
    layoutData.activeLayout, selectedLayout = 2, nil
    observe()
    layoutData.activeLayout, metrics.companionTopology = 1, false
    observe()
    metrics.companionTopology = true
    addon.EditModeLibrary = {DisplayRequest=function() return {} end}
    observe()
    addon.EditModeLibrary, eligible = library, false
    observe()
    assert(offers == 0 and not selectedLayout)
    eligible = true
    observe()
    observe()
    assert(offers == 1 and candidate and not candidate.restoreOnly and not selectedLayout
        and not OffhandCharDB.foreverEditModeRecovery)
    addon.HUD:CancelForeverRecoveryChoice("restore")
    observe()
    assert(offers == 1 and not selectedLayout, "Keep Modern survives repeated checks on this span")
    metrics.isSpanned = false
    observe()
    metrics.isSpanned = true
    observe()
    eligible = false
    click()
    assert(offers == 2 and not selectedLayout and updates == 0, "recheck ownership before selection")
    eligible = true
    observe()
    layoutData.activeLayout = 2
    click()
    assert(not selectedLayout and updates == 0, "new manual choice wins")
    layoutData.activeLayout = 1
    observe()
    click()
    assert(selectedLayout == 6 and updates == 1, "restore before refresh on the same click")
    layoutData.activeLayout, selectedLayout, action = 1, nil, "restore"
    observe()
    assert(candidate.restoreOnly)
    click()
    assert(selectedLayout == 6 and updates == 1, "current Modern projection needs no write")
    layoutData.activeLayout, selectedLayout, action = 1, nil, nil
    observe()
    assert(not candidate.restoreOnly)
    click(true)
    assert(selectedLayout == 6 and updates == 1, "Restore Saved Layout never approves a refresh")
    addon.Mainhand, addon.ShowForeverLayoutRecoveryPrompt, addon.RefreshRestoredHUDLayout, addon.EditModeLibrary =
        main, prompt, refresh, library
    addon._mainhandLayoutAttentionDismissed = nil
end

-- Manual re-span (companionTopology = false, isSpanned = true) while a single-screen
-- recovery handoff is open must clear the recovery prompt when the saved layout is active.
layoutData.activeLayout = 6
selectedLayout = nil
recoveryPrompt = nil
metrics.topologyStatus = "MISMATCH"
metrics.companionTopology = false
metrics.isSpanned = false
OffhandCharDB.foreverEditModeRecovery = {
    restoreLayoutID = 6,
    restoreLayoutName = "Offhand",
    fallbackLayoutID = 1,
    fallbackLayoutName = "Modern",
}
addon.HUD.foreverRecoveryPromptShown = "fallback"
metrics.topologyStatus = "ABSENT"
metrics.isSpanned = true
addon.HUD:UpdateForeverRecoveryLayout(metrics)
assert(OffhandCharDB.foreverEditModeRecovery == nil and addon.HUD.foreverRecoveryPromptShown == nil
    and recoveryPrompt == nil,
    "Manual re-spanning back to the Offhand HUD layout must dismiss the single-screen warning")

-- Layout names are case-insensitive, and a recovery snapshot must follow the
-- named layout if its custom slot differs from the ID remembered at disconnect.
layoutData.layouts[3].layoutName = "OFFHAND"
layoutData.activeLayout = 6
selectedLayout = nil
recoveryPrompt = nil
metrics.topologyStatus = "MISMATCH"
metrics.isSpanned = false
addon.HUD:UpdateForeverRecoveryLayout(metrics)
flushTimers()
assert(recoveryPrompt == "fallback" and OffhandCharDB.foreverEditModeRecovery
        and OffhandCharDB.foreverEditModeRecovery.restoreLayoutName == "OFFHAND",
    "Forever recovery must recognize Offhand layout names without case sensitivity")
addon.HUD:ApplyForeverRecoveryChoice("fallback")
local movedOffhand = layoutData.layouts[3]
layoutData.layouts[3] = layoutData.layouts[2]
layoutData.layouts[2] = movedOffhand
selectedLayout = nil
recoveryPrompt = nil
metrics.topologyStatus = "READY"
metrics.isSpanned = true
do
    local main = addon.Mainhand
    addon.Mainhand = { MatchRecoverySuite=function() return false end }
    addon.HUD:UpdateForeverRecoveryLayout(metrics)
    assert(not recoveryPrompt and layoutData.activeLayout == 1, "other suite restore card appeared")
    addon.HUD:ApplyForeverRecoveryChoice("restore")
    assert(layoutData.activeLayout == 1 and OffhandCharDB.foreverEditModeRecovery, "stale restore click crossed suites")
    addon.Mainhand = main
end
addon.HUD:UpdateForeverRecoveryLayout(metrics)
assert(recoveryPrompt == "restore" and OffhandCharDB.foreverEditModeRecovery.restoreLayoutID == 5,
    "Forever recovery must re-resolve a named Offhand layout after its custom slot changes")
addon.HUD:ApplyForeverRecoveryChoice("restore")
assert(selectedLayout == 5 and layoutData.activeLayout == 5
        and OffhandCharDB.foreverEditModeRecovery == nil,
    "Forever restore must select the current slot for the remembered Offhand layout name")

-- Never trust a stale numeric slot when the remembered named layout no longer
-- exists; the slot may now belong to an unrelated custom profile.
OffhandCharDB.foreverEditModeRecovery = {
    restoreLayoutID = 6,
    restoreLayoutName = "Missing Offhand",
    fallbackLayoutID = 1,
}
layoutData.activeLayout = 1
selectedLayout = nil
recoveryPrompt = nil
addon.HUD:UpdateForeverRecoveryLayout(metrics)
assert(OffhandCharDB.foreverEditModeRecovery == nil and selectedLayout == nil
        and layoutData.activeLayout == 1,
    "Forever must not select an unrelated stale slot when the named layout is missing")

layoutData.layouts[2] = layoutData.layouts[3]
layoutData.layouts[3] = movedOffhand
layoutData.layouts[3].layoutName = "Offhand"
layoutData.activeLayout = 6

-- If Forever ignores a non-hardware or otherwise blocked selection, retain the
-- marker and clear it only after a later read-back confirms Offhand.
layoutData.activeLayout = 6
metrics.topologyStatus = "MISMATCH"
metrics.isSpanned = false
addon.HUD:UpdateForeverRecoveryLayout(metrics)
flushTimers()
addon.HUD:ApplyForeverRecoveryChoice("fallback")
recoveryPrompt = nil
metrics.topologyStatus = "READY"
metrics.isSpanned = true
addon.HUD:UpdateForeverRecoveryLayout(metrics)
local blockedRestoreID
C_EditMode.SetActiveLayout = function(index)
    selectedLayout = index
    blockedRestoreID = index
end
addon.HUD:ApplyForeverRecoveryChoice("restore")
assert(blockedRestoreID == 6 and layoutData.activeLayout == 1
        and OffhandCharDB.foreverEditModeRecovery,
    "Forever must retain the protected layout handoff until selection is confirmed")
layoutData.activeLayout = blockedRestoreID
addon.HUD:UpdateForeverRecoveryLayout(metrics)
assert(OffhandCharDB.foreverEditModeRecovery == nil and layoutData.activeLayout == 6,
    "Forever must clear the handoff after delayed Edit Mode read-back confirms Offhand")
C_EditMode.SetActiveLayout = function(index)
    selectedLayout = index
    layoutData.activeLayout = index
end

layoutData.activeLayout = 6
metrics.topologyStatus = "MISMATCH"
metrics.isSpanned = false
addon.HUD:UpdateForeverRecoveryLayout(metrics)
flushTimers()
addon.HUD:ApplyForeverRecoveryChoice("fallback")
layoutData.activeLayout = 2
selectedLayout = nil
metrics.topologyStatus = "READY"
metrics.isSpanned = true
addon.HUD:UpdateForeverRecoveryLayout(metrics)
assert(selectedLayout == nil and layoutData.activeLayout == 2,
    "Forever must preserve a layout manually selected during single-screen recovery")
assert(OffhandCharDB.foreverEditModeRecovery == nil,
    "Forever must clear stale recovery state after manual layout selection")

do
    local originalStyles, originalPresets = Enum.InputDeviceInterfaceType, Enum.EditModePresetLayouts
    Enum.InputDeviceInterfaceType = { Keyboard = 0, Gamepad = 1 }
    Enum.EditModePresetLayouts = { Modern = 0, Classic = 1, Gamepad = 2 }
    local gamepadLayout = layoutData.layouts[3]
    gamepadLayout.interfaceStyle = Enum.InputDeviceInterfaceType.Gamepad
    layoutData.activeLayout = 6
    selectedLayout = nil
    recoveryPrompt = nil
    nativeGamepad = true
    metrics.topologyStatus = "MISMATCH"
    metrics.isSpanned = false
    addon.HUD:UpdateForeverRecoveryLayout(metrics)
    flushTimers()
    local pending = OffhandCharDB.foreverEditModeRecovery
    assert(OffhandCharDB.foreverEditModeLayoutNameGamepad == gamepadLayout.layoutName
        and OffhandCharDB.foreverEditModeLayoutIDGamepad == 6
        and OffhandCharDB.foreverEditModeLayoutName == nil,
        "legacy Gamepad selection must migrate out of the keyboard preference")
    assert(recoveryPrompt == "fallback" and pending and pending.fallbackLayoutID == 3
        and pending.fallbackLayoutName == "Gamepad" and selectedLayout == nil,
        "missing-display recovery must offer Gamepad and wait for the player")
    addon.HUD:ApplyForeverRecoveryChoice("fallback")
    assert(selectedLayout == 3 and layoutData.activeLayout == 3,
        "the recovery click must select the Gamepad preset")

    recoveryPrompt = nil
    metrics.topologyStatus = "READY"
    metrics.isSpanned = true
    addon.HUD:UpdateForeverRecoveryLayout(metrics)
    assert(recoveryPrompt == "restore", "Gamepad fallback must retain the named custom layout")
    nativeGamepad = false
    selectedLayout = nil
    addon.HUD:ApplyForeverRecoveryChoice("restore")
    assert(selectedLayout == nil, "a stale prompt must not select a layout after changing input style")
    addon.HUD:UpdateForeverRecoveryLayout(metrics)
    assert(not OffhandCharDB.foreverEditModeRecovery,
        "changing input style must clear the stale recovery transaction")

    nativeGamepad = true
    layoutData.activeLayout = 6
    metrics.topologyStatus = "MISMATCH"
    metrics.isSpanned = false
    addon.HUD:UpdateForeverRecoveryLayout(metrics)
    flushTimers()
    addon.HUD:ApplyForeverRecoveryChoice("fallback")
    metrics.topologyStatus = "READY"
    metrics.isSpanned = true
    addon.HUD:UpdateForeverRecoveryLayout(metrics)
    addon.HUD:ApplyForeverRecoveryChoice("restore")
    assert(selectedLayout == 6 and not OffhandCharDB.foreverEditModeRecovery,
        "the restore click must return to the matching custom Gamepad layout")
    nativeGamepad = false
    gamepadLayout.interfaceStyle = nil
    Enum.InputDeviceInterfaceType, Enum.EditModePresetLayouts = originalStyles, originalPresets
end

-- The explicit player button can designate any active custom layout without
-- changing it. Built-in Modern/Classic layouts are rejected.
layoutData.layouts[3].layoutName = "Druid Forever"
layoutData.activeLayout = 6
selectedLayout = nil
OffhandCharDB.mainhandLayout = {
    generatedName = "Druid Forever", generatedID = 5, activationPending = true,
}
local designated, designatedName = addon.HUD:UseCurrentForeverEditModeLayout()
local designatedStatus = addon.HUD:GetForeverEditModeLayoutStatus()
assert(designated and designatedName == "Druid Forever"
        and designatedStatus.preferredName == "Druid Forever"
        and designatedStatus.preferredID == 6
        and designatedStatus.activeMatches
        and OffhandCharDB.mainhandLayout.generatedID == 6
        and OffhandCharDB.mainhandLayout.activationPending == nil
        and selectedLayout == nil,
    "Forever must designate the active custom layout per character without selecting it")
layoutData.activeLayout = 1
local builtInDesignated, builtInReason = addon.HUD:UseCurrentForeverEditModeLayout()
assert(not builtInDesignated and builtInReason == "builtin"
        and OffhandCharDB.foreverEditModeLayoutName == "Druid Forever",
    "Forever must reject built-in fallback layouts without replacing the saved custom layout")

-- A staged legacy profile transaction is accepted only when its named layout
-- resolves and the character is still on either side of that transaction.
OffhandCharDB.foreverEditModeLayoutName = nil
OffhandCharDB.foreverEditModeLayoutID = nil
OffhandCharDB.foreverEditModeRecovery = nil
OffhandCharDB.foreverEditModeLegacyRecovery = {
    restoreLayoutID = 6, restoreLayoutName = "Druid Forever",
    fallbackLayoutID = 1, fallbackLayoutName = "Modern",
}
layoutData.activeLayout = 6
metrics.topologyStatus = "READY"
metrics.companionTopology = true
metrics.isSpanned = true
addon.HUD:UpdateForeverRecoveryLayout(metrics)
assert(OffhandCharDB.foreverEditModeLegacyRecovery == nil
        and OffhandCharDB.foreverEditModeLayoutName == "Druid Forever"
        and OffhandCharDB.foreverEditModeRecovery == nil,
    "Forever must validate and finish a staged legacy recovery on the owning character")

layoutData.layouts[3].layoutName = "Offhand"
layoutData.activeLayout = 6
addon.HUD:UseCurrentForeverEditModeLayout()
selectedLayout = nil
metrics.topologyStatus = originalTopologyStatus
metrics.companionTopology = originalCompanionTopology
metrics.isSpanned = originalSpanned

-- A designated custom layout that is already active is healthy even if
-- Forever retains the source layout's default-position marker. Do not repeat
-- setup guidance after every cold login when no player action is required.
addon.HUD.editModeGuidanceShown = nil
addon.HUD.editModeLoadScheduled = nil
addon.HUD:HookFrames()
flushTimers()
assert(not addon.HUD.editModeGuidanceShown,
    "Forever must keep a matching designated Edit Mode layout quiet on login")

-- A HUD suite can leave the remembered copy inactive and preserve the
-- Blizzard bar's default marker because the suite positions the bar.
do
    local previous = addon.Bridges
    layoutData.activeLayout = 4
    local function loginWithRole(role)
        addon.HUD.editModeGuidanceShown, addon.HUD.editModeLoadScheduled = nil, nil
        addon.HUD:HookFrames()
        addon.Bridges = {HasRole = function(_, requested) return requested == role end}
        flushTimers()
        addon.Bridges = previous
        return addon.HUD.editModeGuidanceShown
    end
    assert(not loginWithRole("hud.actionBars"),
        "a provider-owned bar must not trigger advice to reposition the stock main bar")
    assert(loginWithRole("hud.chat"), "unrelated ownership must preserve native setup guidance")
    assert(not selectedLayout and layoutData.activeLayout == 4 and OffhandCharDB.foreverEditModeLayoutName == "Offhand")
    layoutData.activeLayout = 6
    addon.HUD.editModeGuidanceShown = nil
end

-- An actionable restore prompt or a verified alternate character layout
-- takes precedence over the three-second generic setup message.
do
    local main, prompt = addon.Mainhand, addon.HUD.foreverRecoveryPromptShown
    local function check(offer, active)
        addon.HUD.editModeGuidanceShown, addon.HUD.editModeLoadScheduled = nil, nil
        addon.HUD:HookFrames()
        addon.HUD.foreverRecoveryPromptShown = offer
        addon.Mainhand = {HasActiveMainhandHUD=function(_,data)
            return active and data.activeLayout == 4
        end}
        flushTimers()
        addon.Mainhand = main
        return addon.HUD.editModeGuidanceShown
    end
    layoutData.activeLayout = 4
    assert(not check("restore", false), "do not contradict the restore offer")
    assert(not check(nil, true), "an active alternate HUD needs no setup")
    assert(check(nil, false), "unrelated HUDs must still get setup guidance")
    addon.HUD.foreverRecoveryPromptShown = prompt
    addon.HUD.editModeGuidanceShown = nil
    layoutData.activeLayout = 6
end

-- Even after the player has configured the layout, Forever must leave profile
-- selection to Blizzard Edit Mode. A delayed switch can move or hide bars.
layoutData.layouts[3].systems[1].isInDefaultPosition = false
addon.HUD.editModeLoadScheduled = nil
addon.HUD:HookFrames()
flushTimers()
assert(selectedLayout == nil and layoutData.activeLayout == 6,
    "Forever must not change the active Edit Mode layout after reload")

-- Retail/Anniversary must adopt each character's current Blizzard layout on
-- upgrade instead of imposing the account's layout named Offhand. Later
-- mismatches restore that remembered name through C_EditMode's global layout
-- identifier; the custom-array index is a different namespace.
addon.isForever = false
EditModePresetLayoutManager = {
    GetCopyOfPresetLayouts = function()
        return {{ layoutName = "Modern" }, { layoutName = "Classic" },
            { layoutName = "Internal" }}
    end,
}
OffhandCharDB.editModeLayoutName = nil
layoutData.layouts[4].layoutName = "Druid Offhand"
local anniversaryActiveName = "Druid Offhand"
local managerSelection
EditModeManagerFrame.GetActiveLayoutInfo = function()
    return { layoutName = anniversaryActiveName }
end
EditModeManagerFrame.SelectLayout = function(_, index)
    managerSelection = index
end
layoutData.activeLayout = 5
selectedLayout = nil
addon.HUD.editModeLoadScheduled = nil
addon.HUD:HookFrames()
assert(groupLootPreloadCount == 1 and GroupLootContainer,
    "secure GroupLootContainer must be loaded before its first in-combat roll")
flushTimers()
assert(selectedLayout == nil and managerSelection == nil,
    "Retail upgrade must preserve the character's already-active Blizzard layout")
assert(OffhandCharDB.editModeLayoutName == "Druid Offhand",
    "Retail upgrade must remember the active Blizzard layout per character")
assert(type(EditModeManagerFrame.scripts.OnShow) == "function"
        and type(EditModeManagerFrame.scripts.OnHide) == "function",
    "Non-Forever Edit Mode manager must use read-only visibility observers")

anniversaryActiveName = "Modern"
selectedLayout = nil
managerSelection = nil
addon.HUD.editModeLoadScheduled = nil
addon.HUD:HookFrames()
flushTimers()
assert(selectedLayout == 7 and managerSelection == nil,
    "Anniversary must restore the remembered character layout through its global Edit Mode ID")

-- A later explicit selection becomes this character's new preference without
-- intercepting or replacing Blizzard's layout-selection API.
anniversaryActiveName = "Offhand"
EditModeManagerFrame:Show()
EditModeManagerFrame:Hide()
flushTimers()
assert(OffhandCharDB.editModeLayoutName == "Offhand",
    "Retail must remember a later explicit Edit Mode selection")
anniversaryActiveName = "Modern"
selectedLayout = nil
addon.HUD.editModeLoadScheduled = nil
addon.HUD:HookFrames()
flushTimers()
assert(selectedLayout == 6 and managerSelection == nil,
    "Retail must restore the character's newly selected layout by global ID")
-- A stale remembered preference must not override the shared layout with a
-- generated row belonging to another character.
do
local previousMainhand = addon.Mainhand
local foreignName = "Offhand - Mainhand - OtherCharacter"
local previousRowName = layoutData.layouts[4].layoutName
layoutData.layouts[4].layoutName = foreignName
OffhandCharDB.editModeLayoutName = foreignName
local previousLayoutRecord = OffhandCharDB.mainhandLayout
OffhandCharDB.mainhandLayout = {generatedName="Offhand"}
addon.Mainhand = {
    IsCharacterEditModeLayoutAllowed=function(_, name) return name ~= foreignName end,
    GetLayoutStatus=function() return {configured=true} end,
}
selectedLayout = nil
addon.HUD.editModeLoadScheduled = nil
addon.HUD:HookFrames()
flushTimers()
assert(selectedLayout == 6 and OffhandCharDB.editModeLayoutName == "Offhand",
    "login must replace a foreign-character preference with the configured shared target")
addon.Mainhand = previousMainhand
OffhandCharDB.mainhandLayout = previousLayoutRecord
layoutData.layouts[4].layoutName = previousRowName
end
addon.isForever = true
EditModePresetLayoutManager = nil
layoutData.activeLayout = 6
selectedLayout = nil

local recoveryPanel = makeMockFrame("RecoveryWorkspacePanel", 500, 400)
local recoveryChat = makeMockFrame("ChatFrame9", 500, 300)
local recoveryCharacter = makeMockFrame("CharacterFrame", 500, 700)
local recoveryBag = makeMockFrame("ContainerFrameCombinedBags", 500, 300)
addon.db.savedWorkspacePositions.RecoveryWorkspacePanel = { x = 100, y = 900 }
addon.db.savedWorkspacePositions.ChatFrame9 = { x = 100, y = 400 }
addon.db.savedWorkspacePositions.CharacterFrame = { x = 100, y = 800 }
addon.db.savedWorkspacePositions.ContainerFrameCombinedBags = { x = 100, y = 300 }
do
    local metrics = { topologyStatus = "MISMATCH", isSpanned = false }
    for _, name in ipairs({ "QuestFrame", "GossipFrame" }) do
        local previousFrame, previousPosition = _G[name], addon.db.savedWorkspacePositions[name]
        local frame = makeMockFrame(name, 450, 600)
        local position = { x = 100, y = 800 }
        addon.db.savedWorkspacePositions[name] = position
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -104)
        local nativePoint = frame.points[1]
        local ended = 0
        frame:HookScript("OnHide", function() ended = ended + 1 end)

        addon.Canvas:PrepareSingleScreenRecovery(metrics)
        addon.Canvas:PrepareSingleScreenRecovery(metrics)
        assert(frame:IsShown() and ended == 0,
            "single-screen recovery ended the native " .. name .. " interaction")
        assert(not addon.Canvas:PlaceForSingleScreenRecovery(frame, metrics)
                and #frame.points == 1 and frame.points[1] == nativePoint,
            "single-screen recovery replaced " .. name .. "'s native anchor")
        assert(addon.db.savedWorkspacePositions[name] == position,
            "single-screen recovery deleted " .. name .. "'s saved workspace position")
        frame:Hide()
        addon.Canvas:PrepareSingleScreenRecovery(metrics)
        assert(not frame:IsShown() and ended == 1, "single-screen recovery reopened a closed interaction")
        _G[name], addon.db.savedWorkspacePositions[name] = previousFrame, previousPosition
    end
end
addon.Canvas:PrepareSingleScreenRecovery({ topologyStatus = "MISMATCH", isSpanned = false })
assert(not recoveryPanel:IsShown(),
    "single-screen recovery must temporarily close visible workspace panels")
assert(recoveryChat:IsShown(),
    "single-screen recovery must keep chat available")
assert(addon.db.savedWorkspacePositions.RecoveryWorkspacePanel,
    "single-screen recovery must preserve saved workspace geometry")
recoveryPanel:Show()
assert(addon.Canvas:PlaceForSingleScreenRecovery(recoveryPanel,
        { topologyStatus = "MISMATCH", isSpanned = false }),
    "a workspace panel opened during recovery must receive a temporary visible anchor")
local recoveryPoint = recoveryPanel.points[#recoveryPanel.points]
assert(recoveryPoint and recoveryPoint[1] == "CENTER" and recoveryPoint[2] == UIParent
        and recoveryPoint[3] == "CENTER" and recoveryPoint[4] == 0 and recoveryPoint[5] == 0,
    "single-screen recovery must center reopened workspace panels")
assert(addon.db.savedWorkspacePositions.RecoveryWorkspacePanel.x == 100,
    "temporary recovery anchors must not overwrite saved Offhand coordinates")
do
    local positions = {}
    local previous, oldReachable, oldMetrics = addon.EditModeLibrary, addon.IsWindowReachable, addon.Viewport.GetMetrics
    local single = {isSpanned=false, topologyStatus="MISMATCH", gameLeft=0, gameBottom=0,
        gameRight=1920, gameTop=1080, screenWidth=1920, screenHeight=1080, deckWidth=0}
    addon.Viewport.GetMetrics=function() return single end
    addon.EditModeLibrary={SingleLink=function() return true end, SinglePanelPositions=function() return positions end}
    addon.IsWindowReachable=function(_,x,y) return x>0 and x<1900 and y>16 and y<1080 end
    local left, top = recoveryPanel.GetLeft, recoveryPanel.GetTop
    recoveryPanel.GetLeft=function() return 176 end
    recoveryPanel.GetTop=function() return 805 end
    addon.Canvas.OnPanelDragStop(recoveryPanel,true)
    -- A new monitor pair can be visible before the matching Companion
    -- geometry is loaded. A drag here must not migrate saved panels.
    local linked=addon.EditModeLibrary
    addon.EditModeLibrary=nil
    single.physicalWidth,single.physicalHeight=4000,2560
    local workspace=addon.db.savedWorkspacePositions.RecoveryWorkspacePanel
    local main=addon.db.savedMainPositions.RecoveryWorkspacePanel
    addon.Canvas.OnPanelDragStop(recoveryPanel,true)
    assert(addon.db.savedWorkspacePositions.RecoveryWorkspacePanel==workspace,
        "dragging during a layout mismatch erased the workspace position")
    assert(addon.db.savedMainPositions.RecoveryWorkspacePanel==main,
        "dragging during a layout mismatch stored a temporary Mainhand position")
    addon.EditModeLibrary=linked
    recoveryPanel.GetLeft,recoveryPanel.GetTop=left,top
    local saved=assert(positions.RecoveryWorkspacePanel)
    assert(saved.x==176 and saved.y==805)
    assert(addon.db.savedWorkspacePositions.RecoveryWorkspacePanel.x==100)
    assert(addon.Canvas:PlaceForSingleScreenRecovery(recoveryPanel,single))
    local point=recoveryPanel.points[#recoveryPanel.points]
    assert(point[1]=="TOPLEFT" and point[4]==176 and point[5]==805)
    single.topologyStatus="ABSENT"
    assert(addon.Canvas:PlaceForSingleScreenRecovery(recoveryPanel,single))
    saved.x=5000
    assert(not addon.Canvas:PlaceForSingleScreenRecovery(recoveryPanel,single))
    single.topologyStatus="MISMATCH"
    assert(addon.Canvas:PlaceForSingleScreenRecovery(recoveryPanel,single))
    assert(recoveryPanel.points[#recoveryPanel.points][1]=="CENTER")
    addon.EditModeLibrary,addon.IsWindowReachable,addon.Viewport.GetMetrics=previous,oldReachable,oldMetrics
end
local chatPointCount = #recoveryChat.points
do
    -- A fresh character can inherit workspace records from another profile.
    -- Blizzard's equipped-bag HUD is separate from open inventory windows.
    local oldBar, oldPosition = BagsBar, addon.db.savedWorkspacePositions.BagsBar
    BagsBar = makeMockFrame("BagsBar", 220, 45)
    BagsBar.system = 14
    BagsBar:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -6, 6)
    local anchor = BagsBar.points[1]
    addon.db.savedWorkspacePositions.BagsBar = {x = 140, y = 1800}
    addon.Canvas:PrepareSingleScreenRecovery({topologyStatus = "MISMATCH", isSpanned = false})
    assert(BagsBar:IsShown(), "single-window recovery must not hide the equipped-bag bar")
    addon.Canvas:RestoreWorkspacePosition(BagsBar)
    assert(BagsBar.points[1] == anchor, "respan must retain the native bag bar anchor")
    assert(addon.HUDCompatibility.IsForeverEditModeFrame(BagsBar),
        "popup and HUD recovery must recognize the same Edit Mode bag bar as Canvas")
    BagsBar:Hide()
    assert(not addon.Canvas:QueuePersistentPanelRestore(BagsBar, "BagsBar") and not BagsBar:IsShown(),
        "an intentionally hidden native bag bar must not be opened by a stale workspace profile")
    BagsBar.GetParent = function() return UIParent end
    BagsBar.GetRect = function() return 1600, 20, 220, 45 end
    BagsBar.IsVisible = function() return false end
    BagsBar.GetEffectiveAlpha = function() return 0 end
    local reports = table.concat(addon.Canvas:GetPanelPlacementDiagnostics(), "\n")
    assert(reports:find("BagsBar | parent=UIParent", 1, true)
        and reports:find("shown=false | visible=false | effAlpha=0.00", 1, true)
        and not BagsBar:IsShown() and BagsBar.points[1] == anchor,
        "panel diagnostics must distinguish a hidden or faded bar without revealing or moving it")
    local oldSecret, hidden = issecretvalue, {}
    issecretvalue = function(value) return value == hidden end
    BagsBar.IsVisible = function() return hidden end
    BagsBar.GetRect = function() error("rect unavailable") end
    reports = table.concat(addon.Canvas:GetPanelPlacementDiagnostics(), "\n")
    assert(reports:find("BagsBar | parent=UIParent | rectUI=unavailable", 1, true)
        and reports:find("shown=false | visible=unavailable | effAlpha=0.00", 1, true),
        "unavailable rect and restricted visibility must preserve the other observable fields")
    issecretvalue = oldSecret
    BagsBar, addon.db.savedWorkspacePositions.BagsBar = oldBar, oldPosition
end
assert(not addon.Canvas:PlaceForSingleScreenRecovery(recoveryChat,
        { topologyStatus = "MISMATCH", isSpanned = false })
        and #recoveryChat.points == chatPointCount,
    "Modern must retain ownership of the single-screen chat anchor")
assert(addon.Canvas:PlaceForSingleScreenRecovery(recoveryCharacter,
        { topologyStatus = "MISMATCH", isSpanned = false }),
    "the character sheet must receive a single-screen recovery anchor")
local characterPoint = recoveryCharacter.points[#recoveryCharacter.points]
assert(characterPoint and characterPoint[1] == "TOPLEFT" and characterPoint[3] == "TOPLEFT",
    "the character sheet must recover near the upper-left")
assert(addon.Canvas:PlaceForSingleScreenRecovery(recoveryBag,
        { topologyStatus = "MISMATCH", isSpanned = false }),
    "the backpack must receive a single-screen recovery anchor")
local bagPoint = recoveryBag.points[#recoveryBag.points]
assert(bagPoint and bagPoint[1] == "BOTTOMRIGHT" and bagPoint[3] == "BOTTOMRIGHT",
    "the backpack must recover above the lower-right action UI")
do
    local oldRetail, oldForever = addon.isRetail, addon.isForever
    addon.isRetail, addon.isForever = true, false
    local single = { topologyStatus = "MISMATCH", isSpanned = false }
    assert(addon.CanvasPanelRegistry.RequiresNativePanelRegistration("CharacterFrame"))
    local sheet = makeMockFrame("CharacterFrame", 400, 424)
    sheet:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 508, -116)
    local native = sheet.points[1]
    assert(not addon.Canvas:PlaceForSingleScreenRecovery(sheet, single)
        and sheet.points[1] == native and #sheet.points == 1,
        "Retail currency transfer must retain the native adjacent character slot")
    local oldLibrary, oldReachable = addon.EditModeLibrary, addon.IsWindowReachable
    local positions = {CharacterFrame = {x=176, y=805}}
    addon.EditModeLibrary = {SinglePanelPositions=function() return positions end}
    addon.IsWindowReachable = function() return true end
    assert(addon.Canvas:PlaceForSingleScreenRecovery(sheet, single))
    local custom = sheet.points[#sheet.points]
    assert(custom[4] == 176 and custom[5] == 805,
        "Retail must still honor an explicit single-screen Character placement")
    addon.EditModeLibrary, addon.IsWindowReachable = oldLibrary, oldReachable
    for _, name in ipairs({"ContainerFrameCombinedBags", "ContainerFrame6", "ContainerFrame1"}) do
        local saved = addon.db.savedWorkspacePositions[name]
        local position = {x = 12, y = 900}
        addon.db.savedWorkspacePositions[name] = position
        local bag = makeMockFrame(name, 178, 346)
        bag:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -450, 80)
        local anchor = bag.points[1]
        for attempt = 1, 2 do
            assert(not addon.Canvas:PlaceForSingleScreenRecovery(bag, single)
                and bag.points[1] == anchor and #bag.points == 1
                and addon.db.savedWorkspacePositions[name] == position,
                "Retail must retain native bag anchors on single-screen recovery and retry: " .. name)
        end
        addon.db.savedWorkspacePositions[name] = saved
    end
    addon.isRetail, addon.isForever = oldRetail, oldForever
end
do
    local previous = addon.Bridges
    local map = makeMockFrame("WorldMapFrame", 600, 400)
    local saved = addon.db.savedWorkspacePositions.WorldMapFrame
    addon.db.savedWorkspacePositions.WorldMapFrame = {x=100,y=900}
    map:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",19,1141)
    local points = #map.points
    addon.Bridges = {ShouldPreserveSingleScreenPosition=function(_,frame,metrics)
        return frame == map and not metrics.isSpanned
    end, HasRole=function() return false end, MatchFrame=function() return false end,
        MatchName=function() return false end, FirstRoleOwner=function() return nil end}
    assert(not addon.Canvas:PlaceForSingleScreenRecovery(map,
        {topologyStatus="MISMATCH",isSpanned=false}) and #map.points == points,
        "single-screen recovery must not replace a bridged addon's restored anchor")
    addon.Bridges.ShouldPreserveSingleScreenPosition=function()return false end
    assert(addon.Canvas:PlaceForSingleScreenRecovery(map,
        {topologyStatus="MISMATCH",isSpanned=false}),
        "a map without verified vendor placement must retain native recovery")
    addon.Bridges = previous
    addon.db.savedWorkspacePositions.WorldMapFrame = saved
end
recoveryPanel:Show()
addon.Canvas:PrepareSingleScreenRecovery({ topologyStatus = "ABSENT", isSpanned = false })
assert(recoveryPanel:IsShown(),
    "Forever manual topology must not close visible workspace panels")
assert(not addon.Canvas:PlaceForSingleScreenRecovery(recoveryPanel,
        { topologyStatus = "ABSENT", isSpanned = false }),
    "Forever manual topology must not apply Companion recovery anchors")

-- Edit Mode dialogs also remain entirely Blizzard-owned.
EditModeUnsavedChangesDialog:Show()
flushTimers()
local dialogPt = EditModeUnsavedChangesDialog.points[#EditModeUnsavedChangesDialog.points]
assert(dialogPt == nil, "Forever must not reanchor Edit Mode dialogs")
print("PASS: Forever preserves Blizzard ownership of Edit Mode and its manager")

-- ============================================================================
-- TEST 6: GameMenuFrame Centering & Escape Dismissal
-- ============================================================================
ToggleGameMenu()
flushTimers()
local menuPt = GameMenuFrame.points[#GameMenuFrame.points]
assert(menuPt and menuPt[1] == "CENTER" and menuPt[2] == UIParent
        and menuPt[3] == "BOTTOMLEFT"
        and math.abs(menuPt[4] - ((metrics.gameLeft + metrics.gameRight) / 2)) < 0.01
        and math.abs(menuPt[5] - ((metrics.gameBottom + metrics.gameTop) / 2)) < 0.01,
    "Forever must center GameMenuFrame on Mainhand during the native toggle")
ToggleGameMenu() -- Dismiss cleanly
assert(not GameMenuFrame:IsShown(), "GameMenuFrame must dismiss cleanly on toggle")
print("PASS: Forever centers GameMenuFrame before render and it dismisses cleanly")

-- VSync can shrink a 4000x2560 span to 2114x1353 without a reload.
-- Native GameMenuFrame_Show uses ShowUIPanel and need not reset its anchor.
do
    local span = metrics
    local small = {isSpanned=false, topologyStatus="MISMATCH", gameLeft=0, gameBottom=0,
        gameRight=1874.9444580078, gameTop=1200}
    local function centered()
        local p, r, q, x, y = GameMenuFrame:GetPoint()
        return p=="CENTER" and r==UIParent and q=="CENTER" and x==0 and y==0
    end
    metrics = small
    addon.MenuPlacement:Refresh()
    assert(centered() and not GameMenuFrame:IsShown(), "release the hidden Forever menu on shrink")
    local writes = GameMenuFrame.setPointCalls
    ToggleGameMenu()
    addon.MenuPlacement:Refresh()
    assert(centered() and GameMenuFrame:IsShown() and GameMenuFrame.setPointCalls==writes,
        "Escape should open at native center without extra writes")
    metrics = span
    addon.HUD:HookFrames()
    assert(select(3,GameMenuFrame:GetPoint())=="BOTTOMLEFT", "re-span must restore Mainhand")
    metrics = small
    combatLocked = true
    addon.MenuPlacement:Refresh()
    assert(not centered(), "no menu writes in lockdown")
    combatLocked = false
    addon.MenuPlacement:Refresh()
    assert(centered() and GameMenuFrame:IsShown(), "release a visible menu without dismissal")
    metrics = span
    addon.HUD:HookFrames()
    metrics = small
    GameMenuFrame:ClearAllPoints()
    GameMenuFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 25, -42)
    addon.MenuPlacement:Refresh()
    ToggleGameMenu()
    assert(select(4,GameMenuFrame:GetPoint())==25, "do not take a changed anchor on release")
    metrics = span
    addon.HUD:HookFrames()
    metrics = small
    ToggleGameMenu()
    assert(centered(), "Escape before the display debounce must release stale coordinates")
    ToggleGameMenu()
    metrics = span
    addon.HUD:HookFrames()
end

-- ============================================================================
-- TEST 7: Universal Void Rescue Engine (Focused Roster Frame & Rogue Frames)
-- ============================================================================
-- A native full-screen reset can precede the maintenance pass. On this
-- mixed-height canvas its top is above Mainhand. The generic popup scanner runs
-- first and must leave both bounds intact for the dedicated battle mover.
do
local wasRetailForPetBattle = addon.isRetail
addon.isRetail = true
local petGetLeft = PetBattleFrame.GetLeft
PetBattleFrame.GetLeft = function(self)
    -- The generic mock only resolves single-point widths. SetAllPoints has
    -- left=0, not -width from its BOTTOMRIGHT point.
    if self.points[1] and self.points[1][1] == "TOPLEFT" then return 0 end
    return petGetLeft(self)
end
PetBattleFrame:ClearAllPoints()
PetBattleFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
PetBattleFrame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, 0)
PetBattleFrame:Show()
local petRootListed = false
for _, child in ipairs(UIParent.children) do
    if child == PetBattleFrame then petRootListed = true end
end
if not petRootListed then table.insert(UIParent.children, PetBattleFrame) end
assert(not PetBattleFrame:IsProtected() and PetBattleFrame:GetTop() > metrics.gameTop,
    "pet-battle regression must exercise an unprotected root above Mainhand")
addon.HUD.popupTicker.callback()
assert(PetBattleFrame:GetNumPoints() == 2
        and select(1, PetBattleFrame:GetPoint(1)) == "BOTTOMLEFT"
        and select(1, PetBattleFrame:GetPoint(2)) == "TOPRIGHT"
        and not addon.HUD:GetPetBattleDiagnostics().conflict,
    "popup rescue must preserve pet-battle bounds for dedicated Mainhand placement")
assert(PetBattleFrame:IsShown(), "maintenance must leave native battle visibility alone")
local previousPetPanel = UIPanelWindows.PetBattleFrame
UIPanelWindows.PetBattleFrame = { area = "center" }
addon.Canvas:TryMakeFrameDraggable(PetBattleFrame)
assert(not PetBattleFrame._OffhandMovable, "pet battles must never become workspace panels")
assert(not addon.Canvas:RescuePanelFromVoid(PetBattleFrame, metrics),
    "generic panel rescue must also yield the full-screen battle root")
UIPanelWindows.PetBattleFrame = previousPetPanel
PetBattleFrame:Hide()
PetBattleFrame.GetLeft = petGetLeft
addon.isRetail = wasRetailForPetBattle
end

do
    -- Curator 1.15.0 derives overlay size from UIParent's two corners.
    local overlay = makeMockFrame("CuratorOverlay")
    overlay:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    overlay:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, 0)
    function overlay:GetLeft() return 0 end
    function overlay:GetTop() return UIParent:GetHeight() end
    function overlay:GetWidth() return self:GetNumPoints() == 2 and UIParent:GetWidth() or 0 end
    function overlay:GetHeight() return self:GetNumPoints() == 2 and UIParent:GetHeight() or 0 end
    table.insert(UIParent.children, overlay)
    addon.HUD.popupTicker.callback()
    table.remove(UIParent.children)
    UIPanelWindows.CuratorOverlay = { area = "center" }
    assert(not addon.Canvas:RescuePanelFromVoid(overlay, metrics),
        "registered panel recovery must also preserve stretch anchors")
    UIPanelWindows.CuratorOverlay = nil
    assert(overlay:GetWidth() == UIParent:GetWidth() and overlay:GetHeight() == UIParent:GetHeight()
        and overlay.setPointCalls == 2, "popup rescue collapsed a root sized by its anchors")
end

-- Place ExampleAddonWindow high up in the black void (e.g. x = 2000, top = 2500, where gameTop is 1446)
ExampleAddonWindow:ClearAllPoints()
ExampleAddonWindow:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 2000, -50) -- y = 2510 in the void!
assert(ExampleAddonWindow:GetTop() > metrics.gameTop, "ExampleAddonWindow must initially be in the void")

-- Trigger HUD popup/void scanner
addon.HUD:HookFrames()
-- Manually invoke OnShow hook or ticker that runs RedirectExternalPopups
for _, child in ipairs(UIParent.children) do
    if child == ExampleAddonWindow then
        child:Show()
    end
end
flushTimers()

-- The Void Rescue Engine must detect GetTop() > m.gameTop and clamp it down
local rescuedPt = ExampleAddonWindow.points[#ExampleAddonWindow.points]
assert(rescuedPt, "ExampleAddonWindow must be repositioned by Void Rescue Engine")
local rescuedTop = ExampleAddonWindow:GetTop()
assert(rescuedTop <= metrics.gameTop, string.format("Rescued frame top (%s) must be <= gameTop (%s)", tostring(rescuedTop), tostring(metrics.gameTop)))
print(string.format("PASS: Void Rescue Engine successfully rescued ExampleAddonWindow from void (top=%s <= gameTop=%s)", tostring(rescuedTop), tostring(metrics.gameTop)))

-- Bag addons own their bag/anchor positions. RestedXP owns both its named
-- legacy guide and its anonymous V2 AceGUI root. A new native panel must not
-- make the automatic scanner treat them as fresh popups.
do
local originalSpecialFrames,originalV2=UISpecialFrames,RXPV2GuideWindow
local originalBagPersistence=addon.BagPersistence
assert(loadfile('Core/BagPersistence.lua'))('Offhand',addon)
local originalPanels={}
UISpecialFrames={}
local owned={}
for _,name in ipairs({'BetterBagsBagBackpack','BetterBagsBagBackpackAnchor',
    'BetterBagsBagBank','BetterBagsBagBankAnchor','BetterBagsNextBackpack',
    'BetterBagsNextBank','BetterBagsNextVendor','BetterBagsNextGuildBank',
    'DetailsBaseFrame1','DetailsBaseFrame12','RXPFrame','RXPItemFrame',
    'Questie_BaseFrame','ChatAlertFrame','TextToSpeechButtonFrame','QuickJoinToastButton'}) do
    local f=makeMockFrame(name,300,180)
    _G[name]=f;f:SetPoint('CENTER',UIParent,'CENTER',0,0)
    table.insert(UIParent.children,f);table.insert(UISpecialFrames,name)
    originalPanels[name]=UIPanelWindows[name]
    UIPanelWindows[name]={area='center'}
    owned[#owned+1]=f
end
-- Baganator intentionally clears IsUserPlaced after dragging, and registers
-- both backpack views in UISpecialFrames. Exercise each vendor-owned root.
local baganatorRoots={}
for _,view in ipairs({'SingleView','CategoryView'}) do
    local name='Baganator_'..view..'BackpackViewFrameblizzard'
    local f=CreateFrame('Frame',name,UIParent)
    f:SetPoint('CENTER',UIParent,'CENTER',0,0)
    table.insert(UISpecialFrames,name)
    owned[#owned+1]=f
    baganatorRoots[#baganatorRoots+1]=f
end
-- Reproduce the linked native alert chain above the shorter Mainhand display.
-- The roots are UIParent children, but their anchors belong to chat layout.
local chatStrip=makeMockFrame('NativeChatStripOwnershipFixture',32,200)
chatStrip:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',2000,metrics.gameTop+300)
ChatAlertFrame:ClearAllPoints()
ChatAlertFrame:SetPoint('BOTTOMLEFT',chatStrip,'TOPLEFT',0,27)
TextToSpeechButtonFrame:ClearAllPoints()
TextToSpeechButtonFrame:SetPoint('BOTTOMLEFT',chatStrip,'TOPLEFT',0,0)
QuickJoinToastButton:ClearAllPoints()
QuickJoinToastButton:SetPoint('BOTTOMLEFT',TextToSpeechButtonFrame,'TOPLEFT',0,0)
Questie_BaseFrame:ClearAllPoints()
Questie_BaseFrame:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',2100,metrics.gameTop+150)
-- ProcDoc's actual root is a one-unit, non-panel presentation anchor. Popup
-- recovery must preserve it even when Mainhand centering is disabled.
local procRoot=makeMockFrame('ProcDocAlertFrame',1,1)
procRoot:SetPoint('CENTER',UIParent,'CENTER',0,0)
table.insert(UIParent.children,procRoot);owned[#owned+1]=procRoot
-- ProcDoc's actual root is a one-unit, non-panel presentation anchor. Popup
-- recovery must preserve it even when Mainhand centering is disabled.
local procRoot=makeMockFrame('ProcDocAlertFrame',1,1)
procRoot:SetPoint('CENTER',UIParent,'CENTER',0,0)
table.insert(UIParent.children,procRoot);owned[#owned+1]=procRoot
local v2=makeMockFrame('AnonymousGuideFixture',300,180)
v2.name=nil
v2:SetPoint('CENTER',UIParent,'CENTER',0,0)
table.insert(UIParent.children,v2);RXPV2GuideWindow={frame=v2};owned[#owned+1]=v2
local placed=makeMockFrame('UserPlacedAddonWidget',300,180)
placed:SetUserPlaced(true);placed:SetPoint('TOPLEFT',UIParent,'TOPLEFT',2000,-50)
table.insert(UIParent.children,placed);owned[#owned+1]=placed
local originalTitanBarData, originalTitanBar = TitanBarData, Titan_Bar__Display_Bar
local titanBar = makeMockFrame('Titan_Bar__Display_Bar', 4000, 24)
Titan_Bar__Display_Bar = titanBar
TitanBarData = { Titan_Bar__Display_Bar = { frame_name = 'Titan_Bar__Display_Bar' } }
-- The mock resolves its rectangle from the last point. Titan's live frame
-- derives its width and height from both points.
titanBar:SetPoint('BOTTOMRIGHT', UIParent, 'TOPRIGHT', 0, -24)
titanBar:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', 0, 0)
assert(titanBar:GetTop() > metrics.gameTop + 2, 'Titan bar must cross the Mainhand top edge')
table.insert(UIParent.children, titanBar)
owned[#owned+1] = titanBar
-- The native bag parent spans UIParent. Its children need both corners even
-- when the top of the virtual desktop is in the gap above Mainhand.
local oldBagParent = ContainerFrameContainer
ContainerFrameContainer = makeMockFrame('ContainerFrameContainer',4000,2560)
ContainerFrameContainer:SetPoint('BOTTOMRIGHT',UIParent,'BOTTOMRIGHT',0,0)
ContainerFrameContainer:SetPoint('TOPLEFT',UIParent,'TOPLEFT',0,0)
table.insert(UIParent.children,ContainerFrameContainer)
owned[#owned+1] = ContainerFrameContainer
local counts={};for _,f in ipairs(owned) do counts[f]=f.setPointCalls end
addon.HUD:HookFrames()
for _,f in ipairs(owned) do ShowUIPanel(f) end
local trigger=makeMockFrame('ReportPanelTrigger',250,200)
UIPanelWindows.ReportPanelTrigger={area='left'}
for _=1,3 do ShowUIPanel(trigger);UpdateUIPanelPositions();flushTimers();HideUIPanel(trigger) end
for _,f in ipairs(owned) do
    assert(f.setPointCalls==counts[f] and not f.scripts.OnShow,
        'automatic popup rescue must preserve addon/user position ownership: '..tostring(f:GetName()))
end
-- A guide's owner can move it later; yielding must not depend on the old anchor.
v2:ClearAllPoints();v2:SetPoint('TOPLEFT',UIParent,'TOPLEFT',2000,-50)
local writes=v2.setPointCalls
flushTimers()
assert(v2.setPointCalls==writes,'automatic void rescue must preserve the V2 guide owner too')
for _,f in ipairs(baganatorRoots) do
    f:ClearAllPoints()
    f:SetPoint('TOPLEFT',UIParent,'TOPLEFT',2000,-50)
    counts[f]=f.setPointCalls
end
flushTimers()
for _,f in ipairs(baganatorRoots) do
    assert(f.setPointCalls==counts[f],'automatic void rescue moved a Baganator backpack')
end
ContainerFrameContainer = oldBagParent
-- A user can move an ordinary center-area panel between immediate placement
-- and the deferred settle pass. The timer must not erase that newer intent.
local settling=makeMockFrame('UserPositionDuringPopupSettle',250,200)
UIPanelWindows.UserPositionDuringPopupSettle={area='center'}
ShowUIPanel(settling)
settling:SetUserPlaced(true)
settling:ClearAllPoints();settling:SetPoint('TOPLEFT',UIParent,'TOPLEFT',2100,-250)
writes=settling.setPointCalls
flushTimers()
assert(settling.setPointCalls==writes,'deferred popup centering must yield newly acquired user ownership')
settling:Hide();UIPanelWindows.UserPositionDuringPopupSettle=nil
for _,f in ipairs(owned) do
    f:Hide()
    local name=f:GetName()
    if name then UIPanelWindows[name]=originalPanels[name] end
end
UISpecialFrames,RXPV2GuideWindow=originalSpecialFrames,originalV2
TitanBarData, Titan_Bar__Display_Bar = originalTitanBarData, originalTitanBar
addon.BagPersistence=originalBagPersistence
UIPanelWindows.ReportPanelTrigger=nil
print('PASS: automatic popup rescue preserves bag addons, RestedXP V1/V2 and user-owned placement')
end

-- ForeverXPbar owns its saved position, including centered and void anchors.
do
    local bar = makeMockFrame('ForeverXPBarMainFrame', 380, 26)
    bar:SetPoint('CENTER', UIParent, 'CENTER', 0, 0)
    table.insert(UIParent.children, bar)
    local writes = bar.setPointCalls
    addon.HUD:HookFrames()
    flushTimers()
    assert(bar.setPointCalls == writes and not bar.scripts.OnShow,
        'popup recovery overwrote ForeverXPbar\'s own login anchor')
    bar:ClearAllPoints()
    bar:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', 2000, metrics.gameTop + 150)
    writes = bar.setPointCalls
    flushTimers()
    assert(bar.setPointCalls == writes, 'popup recovery overwrote a later vendor position')
    local previousSave = ForeverXPBarDB
    ForeverXPBarDB = { point = "CENTER", relPoint = "CENTER", x = 40, y = 50 }
    function bar:GetRect() return 100, 200, 380, 26 end
    local placement = table.concat(addon.Canvas:GetPanelPlacementDiagnostics(), "\n")
    assert(placement:find("ForeverXPBarMainFrame", 1, true)
        and placement:find("ForeverXPBarSave=CENTER/CENTER/40.0/50.0", 1, true),
        "panel diagnostics must report the XP bar's live and saved placements")
    assert(bar.setPointCalls == writes and ForeverXPBarDB.x == 40,
        "panel diagnostics must be read-only")
    ForeverXPBarDB = previousSave
    bar:Hide()
end

-- Detached vendor minimaps are HUD, not rogue popups. Exercise the production
-- scanner with a partially overhanging minimap and an anonymous crop parent.
do
local previousMap, previousEUI = Minimap, EllesmereUIMinimap
EllesmereUIMinimap = {}
local map = makeMockFrame("Minimap", 200, 200)
Minimap = map
map:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", metrics.gameRight - 110, metrics.gameTop + 40)
map.GetParent = function() return UIParent end
table.insert(UIParent.children, map)
local writes = map.setPointCalls
addon.HUD:HookFrames(); flushTimers()
addon.Canvas.MakePanelDraggable(map)
assert(map.setPointCalls == writes and not map.scripts.OnShow and not map.scripts.OnDragStart,
    "popup rescue and Canvas movement must preserve the detached visible minimap")
local previousQueueButton = QueueStatusButton
QueueStatusButton = makeMockFrame("QueueStatusButton", 45, 45)
QueueStatusButton:SetPoint("TOPLEFT", map, "TOPLEFT", metrics.gameRight - 90, 0)
table.insert(UIParent.children, QueueStatusButton)
local queueWrites = QueueStatusButton.setPointCalls
assert(QueueStatusButton:GetTop() > metrics.gameTop + 2, "queue button fixture must trigger the generic void scan")
flushTimers()
assert(QueueStatusButton.setPointCalls == queueWrites and select(2, QueueStatusButton:GetPoint()) == map,
    "generic popup rescue must preserve Blizzard's Queue Status button anchor")
QueueStatusButton:Hide()
QueueStatusButton = previousQueueButton
local crop = makeMockFrame("AnonymousMinimapCropTest", 200, 160)
_G.AnonymousMinimapCropTest = nil
crop.name = nil
crop:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", metrics.gameRight - 110, metrics.gameTop + 60)
crop.GetParent = function() return UIParent end
map.GetParent = function() return crop end
map:Hide() -- hidden canvas does not relinquish the vendor's parent frame
table.insert(UIParent.children, crop)
writes = crop.setPointCalls
flushTimers(); addon.Canvas.MakePanelDraggable(crop)
assert(crop.setPointCalls == writes and not crop.scripts.OnShow and not crop.scripts.OnDragStart,
    "anonymous minimap crop parent must not be rescued or made draggable")
map:Hide(); crop:Hide()
Minimap, EllesmereUIMinimap = previousMap, previousEUI
print("PASS: detached minimap and vendor crop ancestry retain exclusive HUD ownership")
end

-- Detached vendor minimaps are HUD, not rogue popups. Exercise the production
-- scanner with a partially overhanging minimap and an anonymous crop parent.
do
local previousMap, previousEUI = Minimap, EllesmereUIMinimap
EllesmereUIMinimap = {}
local map = makeMockFrame("Minimap", 200, 200)
Minimap = map
map:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", metrics.gameRight - 110, metrics.gameTop + 40)
map.GetParent = function() return UIParent end
table.insert(UIParent.children, map)
local writes = map.setPointCalls
addon.HUD:HookFrames(); flushTimers()
addon.Canvas.MakePanelDraggable(map)
assert(map.setPointCalls == writes and not map.scripts.OnShow and not map.scripts.OnDragStart,
    "popup rescue and Canvas movement must preserve the detached visible minimap")
local crop = makeMockFrame("AnonymousMinimapCropTest", 200, 160)
_G.AnonymousMinimapCropTest = nil
crop.name = nil
crop:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", metrics.gameRight - 110, metrics.gameTop + 60)
crop.GetParent = function() return UIParent end
map.GetParent = function() return crop end
map:Hide() -- hidden canvas does not relinquish the vendor's parent frame
table.insert(UIParent.children, crop)
writes = crop.setPointCalls
flushTimers(); addon.Canvas.MakePanelDraggable(crop)
assert(crop.setPointCalls == writes and not crop.scripts.OnShow and not crop.scripts.OnDragStart,
    "anonymous minimap crop parent must not be rescued or made draggable")
map:Hide(); crop:Hide()
Minimap, EllesmereUIMinimap = previousMap, previousEUI
print("PASS: detached minimap and vendor crop ancestry retain exclusive HUD ownership")
end

-- Ellesmere owns its player-aura roots even at a full-parent stock anchor.
-- The same generic scanner must still rescue ordinary addon popups above.
do
local originalSpecialFrames = UISpecialFrames
UISpecialFrames = {}
for _, name in ipairs({"EllesmereUIPlayerAuraBars_Buffs", "EllesmereUIPlayerAuraBars_Debuffs"}) do
    local aura = makeMockFrame(name, 400, 150)
    _G[name] = aura
    aura:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    table.insert(UIParent.children, aura)
    UISpecialFrames[#UISpecialFrames + 1] = name
    local writes = aura.setPointCalls
    addon.HUD:HookFrames()
    flushTimers()
    addon.Canvas.MakePanelDraggable(aura)
    assert(aura.setPointCalls == writes and not aura.scripts.OnShow and not aura.scripts.OnDragStart,
        "generic popup and workspace controllers must yield Ellesmere aura roots")
    aura:ClearAllPoints()
    aura:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 2000, -50)
    writes = aura.setPointCalls
    flushTimers()
    assert(aura.setPointCalls == writes, "the owning HUD addon must control offscreen aura recovery")
end
UISpecialFrames = originalSpecialFrames
print("PASS: generic popup rescue preserves Ellesmere player aura ownership")
end

-- A workspace stacked directly above Mainhand shares the same horizontal
-- range. The void scanner must use the complete workspace rectangle instead
-- of treating every frame above gameTop as lost.
local originalMetrics = {}
for key, value in pairs(metrics) do originalMetrics[key] = value end
metrics.screenWidth, metrics.screenHeight = 2560, 2880
metrics.physicalWidth, metrics.physicalHeight = 2560, 2880
metrics.gameLeft, metrics.gameBottom, metrics.gameRight, metrics.gameTop = 0, 0, 2560, 1440
metrics.workspaceLeft, metrics.workspaceBottom = 0, 1440
metrics.workspaceRight, metrics.workspaceTop = 2560, 2880
metrics.workspaceWidth, metrics.workspaceHeight = 2560, 1440

local stackedWorkspaceFrame = makeMockFrame("StackedWorkspaceFrame", 500, 400)
stackedWorkspaceFrame:ClearAllPoints()
stackedWorkspaceFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 700, 2500)
table.insert(UIParent.children, stackedWorkspaceFrame)

-- Exercise the complete Forever drag/save/reload path, not only the popup
-- scanner. A saved frame on an upper monitor shares Mainhand's X range and
-- must retain its absolute workspace Y coordinate.
addon.Canvas.OnPanelDragStop(stackedWorkspaceFrame)
local stackedSaved = addon.db.savedWorkspacePositions.StackedWorkspaceFrame
assert(stackedSaved and stackedSaved.canvasBottom == 1440
        and stackedSaved.y > metrics.gameTop,
    "Forever must save upper-workspace drag coordinates against the workspace rectangle")
stackedWorkspaceFrame:ClearAllPoints()
stackedWorkspaceFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
addon.Canvas.RestoreWorkspacePosition(stackedWorkspaceFrame)
assert(addon.Canvas.IsFrameOnWorkspace(stackedWorkspaceFrame),
    "Forever reload restoration must return a saved frame to the upper workspace")

local stackedPointCount = #stackedWorkspaceFrame.points
flushTimers()
assert(#stackedWorkspaceFrame.points == stackedPointCount
        and stackedWorkspaceFrame.points[#stackedWorkspaceFrame.points][1] == "TOPLEFT",
    "void rescue must not return a valid upper-workspace frame to Mainhand")
assert(addon.Canvas.IsFrameOnWorkspace(stackedWorkspaceFrame),
    "upper stacked workspace must be recognized by its full rectangle")
for key in pairs(metrics) do metrics[key] = nil end
for key, value in pairs(originalMetrics) do metrics[key] = value end
print("PASS: upper stacked workspace frames are not mistaken for Mainhand void")

-- Load-on-demand panels are not a stable name list. A newly registered spell
-- book with no explicit Offhand placement must be discovered, made draggable,
-- and moved from Blizzard's UIParent-relative workspace anchor to Mainhand.
do
    local priorForever, priorRetail = addon.isForever, addon.isRetail
    local previousUpdate = UpdateUIPanelPositions
    addon.isForever, addon.isRetail = false, true
    local root = makeMockFrame("PVEFrame", 563, 428)
    root.TitleContainer = makeMockFrame("PVEFrameTitleContainer", 500, 24)
    root.IsProtected = function() return true end
    local child = makeMockFrame("GroupFinderFrame", 563, 428)
    child.GetParent = function() return root end
    local nested = makeMockFrame("LFDParentFrame", 338, 428)
    nested.GetParent = function() return child end
    UIPanelWindows.PVEFrame = {area="left",pushable=0}
    UpdateUIPanelPositions = function()
        root:ClearAllPoints()
        root:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",metrics.gameLeft,metrics.gameTop)
    end
    addon.Canvas:TryMakeFrameDraggable(root)
    addon.Canvas:TryMakeFrameDraggable(child)
    addon.Canvas:TryMakeFrameDraggable(nested)
    assert(not child._OffhandMovable and not nested._OffhandMovable,
        "Group Finder content must not acquire a competing position writer")
    root._OffhandDragging = true
    root:ClearAllPoints()
    root:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",200,1800)
    addon.Canvas.OnPanelDragStop(root)
    assert(UIPanelWindows.PVEFrame, "Group Finder must retain native root registration")
    UpdateUIPanelPositions()
    assert(root:GetLeft()==200 and root:GetTop()==1800,
        "native panel reflow must settle Group Finder before the next render")
    flushTimers();flushTimers()
    assert(root:GetLeft()==200 and root:GetTop()==1800, "Group Finder repair oscillated after settlement")
    addon.db.savedWorkspacePositions.PVEFrame=nil
    addon.db.savedMainPositions.PVEFrame=nil
    addon.db.openWorkspacePanels.PVEFrame=nil
    PVEFrame,GroupFinderFrame,LFDParentFrame=nil,nil,nil
    UIPanelWindows.PVEFrame=nil
    UpdateUIPanelPositions=previousUpdate
    addon.isForever,addon.isRetail=priorForever,priorRetail
    print("PASS: Group Finder owns one native root and settles panel reflows without cross-monitor oscillation")
end
do
    local priorForever, priorRetail = addon.isForever, addon.isRetail
    local priorRoot, priorRegistry = PlayerSpellsFrame, UIPanelWindows.PlayerSpellsFrame
    addon.isForever, addon.isRetail = false, true
    local root = makeMockFrame("PlayerSpellsFrame", 600, 700)
    root.TitleContainer = makeMockFrame("RetailPlayerSpellsTitle", 560, 24)
    root.IsProtected = function() return true end
    local registration = {area="left",pushable=0}
    UIPanelWindows.PlayerSpellsFrame = registration
    addon.Canvas:TryMakeFrameDraggable(root)
    root._OffhandDragging = true
    root:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 240, 1800)
    addon.Canvas.OnPanelDragStop(root)
    assert(UIPanelWindows.PlayerSpellsFrame == registration,
        "Retail spellbook drag must preserve native registration for its protected controls")
    assert(addon.db.savedWorkspacePositions.PlayerSpellsFrame,
        "Retail spellbook workspace drop was not saved")
    root:Hide()
    root:ClearAllPoints()
    root:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    root:Show()
    flushTimers(); flushTimers()
    -- Reproduce a later native tab/layout anchor pass after OnShow settled.
    root:ClearAllPoints()
    root:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", metrics.gameLeft, metrics.gameTop)
    flushTimers()
    assert(root:GetLeft() == 240 and root:GetTop() == 1800,
        "native Retail spellbook reset overwrote the saved Offhand position")
    root._OffhandDragging = true
    root:ClearAllPoints()
    root:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 1900, 1100)
    addon.Canvas.OnPanelDragStop(root)
    flushTimers()
    root:ClearAllPoints()
    root:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    flushTimers()
    assert(root:GetLeft() == 1900 and root:GetTop() == 1100,
        "native Retail spellbook reset overwrote the saved Mainhand position")
    addon.db.savedWorkspacePositions.PlayerSpellsFrame = nil
    addon.db.savedMainPositions.PlayerSpellsFrame = nil
    addon.db.openWorkspacePanels.PlayerSpellsFrame = nil
    PlayerSpellsFrame, UIPanelWindows.PlayerSpellsFrame = priorRoot, priorRegistry
    addon.isForever, addon.isRetail = priorForever, priorRetail
    print("PASS: Retail spellbook retains registration and exact saved placement after native anchor resets")
end
local playerSpellsFrame = makeMockFrame("PlayerSpellsFrame", 600, 700)
local playerSpellsTitle = makeMockFrame("PlayerSpellsFrameTitleContainer", 500, 20)
playerSpellsFrame.TitleContainer = playerSpellsTitle
playerSpellsFrame.IsProtected = function() return true end
playerSpellsTitle.IsProtected = function() return true end
playerSpellsFrame.StartMoving = function(self) self.startMovingCalls = (self.startMovingCalls or 0) + 1 end
playerSpellsFrame.SetUserPlaced = function(self, value)
    self.setUserPlacedFalseCalls = (self.setUserPlacedFalseCalls or 0) + (value == false and 1 or 0)
    if value == false then
        self:ClearAllPoints()
        self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 2720, 720)
    end
end
playerSpellsFrame:ClearAllPoints()
playerSpellsFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 1000, 2500)
UIPanelWindows.PlayerSpellsFrame = { area = "left", pushable = 0 }
addon.Canvas:DiscoverUIPanels()
flushTimers()
assert(playerSpellsFrame._OffhandMovable and playerSpellsFrame.movable,
    "dynamic UIPanel discovery must make registered out-of-combat protected panels draggable")
assert(playerSpellsFrame._OffhandPanelMotionGrip
        and playerSpellsFrame._OffhandHandle == playerSpellsFrame._OffhandPanelMotionGrip
        and playerSpellsFrame._OffhandPanelMotionGrip.template == "PanelDragBarTemplate"
        and addon.Canvas:GetPanelMotionStatus(playerSpellsFrame) == "active",
    "Forever Blizzard panels must use Offhand's guarded Blizzard-template title grip")
assert(not playerSpellsFrame.mouse and not playerSpellsTitle.mouse,
    "guarded panel movement must not claim mouse input on the panel body or native title")
playerSpellsFrame._OffhandPanelMotionGrip.scripts.OnDragStart(
    playerSpellsFrame._OffhandPanelMotionGrip)
assert(playerSpellsFrame.startMovingCalls == 1,
    "dragging the guarded title grip must start moving its owning panel")
assert(playerSpellsFrame:GetLeft() >= metrics.gameLeft + 12
        and playerSpellsFrame:GetRight() <= metrics.gameRight - 12,
    "an unsaved Blizzard panel must default inside the Mainhand viewport")
assert(playerSpellsFrame:GetTop() <= metrics.gameTop - 12
        and playerSpellsFrame:GetBottom() >= metrics.gameBottom + 12,
    "default Blizzard panels must remain vertically contained in Mainhand")

playerSpellsFrame:ClearAllPoints()
playerSpellsFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 260, 1900)
playerSpellsFrame._OffhandPanelMotionGrip.scripts.OnDragStop(
    playerSpellsFrame._OffhandPanelMotionGrip)
assert(addon.db.savedWorkspacePositions.PlayerSpellsFrame,
    "a dynamically discovered panel drag must persist its workspace position")
assert((playerSpellsFrame.setUserPlacedFalseCalls or 0) == 0,
    "Forever drag stop must not clear user-placed state and trigger a native center reset")
assert(addon.Canvas.IsFrameOnWorkspace(playerSpellsFrame),
    "a Forever panel dropped on the left workspace must not snap back to Mainhand")

local gamepadPanel = makeMockFrame("GamepadManagedPanel", 600, 700)
gamepadPanel.TitleContainer = makeMockFrame("GamepadManagedPanelTitleContainer", 500, 20)
gamepadPanel.IsProtected = function() return true end
UIPanelWindows.GamepadManagedPanel = { area = "left", pushable = 0 }
nativeGamepad = true
addon.Canvas:TryMakeFrameDraggable(gamepadPanel)
assert(not gamepadPanel._OffhandPanelMotionGrip and not gamepadPanel.movable
        and gamepadPanel._OffhandPanelMotionStatus == nil
        and addon.Canvas:GetPanelMotionStatus(gamepadPanel) == nil,
    "Forever native gamepad panels must not receive child grips, markers or movable ownership")

PartyFrame:ClearAllPoints()
PartyFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 200, 1400)
addon.HUD.foreverPartyFrameOutsideDisplays = "PartyFrame"
addon.HUD.foreverProtectedHUDDetectedInEditMode = true
addon.HUD.foreverPartyFrameRecoveryPromptShown = true
local hiddenBeforeGamepadRecovery = partyRecoveryPromptHidden
local promptsBeforeGamepadRecovery = partyRecoveryPromptCount
addon.HUD:UpdateForeverPartyFrameRecovery(partyRecoveryMetrics)
assert(partyRecoveryPromptCount == promptsBeforeGamepadRecovery
        and partyRecoveryPromptHidden == hiddenBeforeGamepadRecovery + 1
        and addon.HUD.foreverPartyFrameOutsideDisplays == nil
        and addon.HUD.foreverPartyFrameRecoveryPromptShown == nil,
    "native gamepad Edit Mode must clear stale HUD recovery without scanning or prompting")
local gamepadRepairCalls = 0
addon.Mainhand = {
    IsControllerLayout = function() return true end,
    CreateOrUpdateEditModeLayout = function()
        gamepadRepairCalls = gamepadRepairCalls + 1
        return true
    end,
}
local gamepadRepaired, gamepadRepairReason = addon.HUD:RepairProtectedHUDLayout()
assert(not gamepadRepaired and gamepadRepairReason == "gamepad" and gamepadRepairCalls == 0,
    "native gamepad HUD recovery must never write or activate an Offhand layout")
addon.Mainhand = previousMainhand

EditModeManagerFrame:Hide()
EditModeUnsavedChangesDialog:Hide()
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
EditModeManagerFrame:ClearAllPoints()
EditModeManagerFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1268, 1586)
EditModeManagerFrame:Show()
local promptsBeforeGamepadControls = editModePromptCount
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
flushTimers()
assert(editModePromptCount == promptsBeforeGamepadControls + 1,
    "native gamepad mode must still offer player-click recovery for unprotected Edit Mode controls: before="
        .. tostring(promptsBeforeGamepadControls) .. " after=" .. tostring(editModePromptCount))
assert(addon.HUD:BringForeverEditModeControlsToMainhand()
        and EditModeManagerFrame.points[1][1] == "CENTER"
        and EditModeManagerFrame.points[1][2] == UIParent,
    "native gamepad recovery must center only the unprotected Edit Mode manager")

EditModeLayoutDialog:ClearAllPoints()
EditModeLayoutDialog:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 2000, 1900)
EditModeLayoutDialog:Show()
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
local gamepadDialogPoint = EditModeLayoutDialog.points[#EditModeLayoutDialog.points]
assert(gamepadDialogPoint and gamepadDialogPoint[1] == "CENTER"
        and gamepadDialogPoint[2] == UIParent,
    "native gamepad Edit Mode save/delete dialog was not recovered from the void")
EditModeLayoutDialog:Hide()

local gamepadOverlay = makeMockFrame("GamepadNavigationOverlay", 300, 180)
-- Automatic control rescue uses the same bounded settlement and narrowly
-- allowed unprotected roots as manual recovery. It must not repeat prompts,
-- disturb reachable user placement, or move protected HUD previews.
addon.db.autoRecoverEditModeControls = true
local autoRecoveryPromptCount = editModePromptCount
local partyPointsBeforeAuto = #PartyFrame.points
EditModeManagerFrame:ClearAllPoints()
EditModeManagerFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1268, 1586)
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
assert(EditModeManagerFrame.points[1][1] == "BOTTOMLEFT",
    "automatic control rescue must wait for native anchor settlement")
flushTimers()
assert(EditModeManagerFrame.points[1][1] == "CENTER"
        and editModePromptCount == autoRecoveryPromptCount
        and #PartyFrame.points == partyPointsBeforeAuto,
    "automatic recovery must center only the unreachable control without a prompt")
local autoRecoveredManagerPoint = EditModeManagerFrame.points[1]
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
flushTimers()
assert(EditModeManagerFrame.points[1] == autoRecoveredManagerPoint,
    "reachable Edit Mode controls must not receive repeated anchor writes")
EditModeSystemSettingsDialog:ClearAllPoints()
EditModeSystemSettingsDialog:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1268, 1586)
EditModeSystemSettingsDialog:Show()
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
flushTimers()
assert(EditModeSystemSettingsDialog.points[1][1] == "CENTER"
        and editModePromptCount == autoRecoveryPromptCount,
    "the element-settings window must receive the same automatic recovery")
EditModeSystemSettingsDialog:Hide()
EditModeManagerFrame:ClearAllPoints()
EditModeManagerFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1268, 1586)
combatLocked = true
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
assert(EditModeManagerFrame.points[1][1] == "BOTTOMLEFT",
    "automatic control rescue must not run in combat")
combatLocked = false
local nativeManagerProtected = EditModeManagerFrame.IsProtected
EditModeManagerFrame.IsProtected = function() return true end
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
flushTimers()
assert(EditModeManagerFrame.points[1][1] == "BOTTOMLEFT",
    "automatic control rescue must refuse a protected manager root")
EditModeManagerFrame.IsProtected = nativeManagerProtected
addon.HUD:BringForeverEditModeControlsToMainhand()
addon.db.autoRecoverEditModeControls = false
EditModeManagerFrame:ClearAllPoints()
EditModeManagerFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 1268, 1586)
addon.HUD:UpdateForeverEditModeControlsRecovery(metrics)
flushTimers()
assert(EditModeManagerFrame.points[1][1] == "BOTTOMLEFT",
    "disabling automatic rescue must retain the manual recovery workflow")
addon.HUD:BringForeverEditModeControlsToMainhand()
gamepadOverlay:ClearAllPoints()
gamepadOverlay:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
table.insert(UIParent.children, gamepadOverlay)
local gamepadOverlayPoints = #gamepadOverlay.points
flushTimers()
assert(#gamepadOverlay.points == gamepadOverlayPoints
        and gamepadOverlay.points[1][4] == 0 and gamepadOverlay.points[1][5] == 0,
    "the broad popup scanner must not re-anchor native gamepad navigation frames")
nativeGamepad = false

-- Moving the same panel back to Mainhand is also an explicit placement. It
-- must survive a native close/reopen instead of falling back to the workspace
-- anchor, and it must rejoin normal Escape ownership there.
playerSpellsFrame:ClearAllPoints()
playerSpellsFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 1900, 1100)
playerSpellsFrame._OffhandPanelMotionGrip.scripts.OnDragStart(
    playerSpellsFrame._OffhandPanelMotionGrip)
playerSpellsFrame._OffhandPanelMotionGrip.scripts.OnDragStop(
    playerSpellsFrame._OffhandPanelMotionGrip)
local spellMain = addon.db.savedMainPositions.PlayerSpellsFrame
assert(not addon.db.savedWorkspacePositions.PlayerSpellsFrame and spellMain
        and spellMain.x == 1900 and spellMain.y == 1100,
    "a Blizzard panel dragged back to Mainhand must save its Mainhand position")
assert(not addon.Canvas.IsFrameOnWorkspace(playerSpellsFrame),
    "a Blizzard panel dragged to Mainhand must remain there immediately")

playerSpellsFrame:Hide()
playerSpellsFrame:ClearAllPoints()
playerSpellsFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 160, 2300)
playerSpellsFrame:Show()
flushTimers()
assert(not addon.Canvas.IsFrameOnWorkspace(playerSpellsFrame)
        and playerSpellsFrame:GetLeft() == 1900 and playerSpellsFrame:GetTop() == 1100,
    "closing and reopening a Mainhand panel must restore its saved Mainhand anchor")

-- Communities reanchors its root when switching internal tabs. An explicit
-- Mainhand placement must survive that same-show native reset.
CommunitiesFrame = makeMockFrame("CommunitiesFrame", 900, 760)
CommunitiesFrame.TitleContainer = makeMockFrame("CommunitiesFrameTitleContainer", 800, 24)
UIPanelWindows.CommunitiesFrame = { area = "left", pushable = 0 }
addon.Canvas:DiscoverUIPanels()
addon.db.savedMainPositions.CommunitiesFrame = { point="TOPLEFT", x=1880, y=1180 }
CommunitiesFrame:ClearAllPoints()
CommunitiesFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 80, 2400)
flushTimers()
assert(CommunitiesFrame:GetLeft() == 1880 and CommunitiesFrame:GetTop() == 1180,
    "Communities internal tab resets must preserve its explicit Mainhand placement")

-- Forever routes Social and Communities through the same native left-panel
-- stack. Opening Communities can reanchor an already shown Social panel before
-- the next frame, so the explicit toggle observer must repair both saved peers
-- synchronously rather than waiting for a later polling pass.
FriendsFrame = makeMockFrame("FriendsFrame", 430, 700)
FriendsFrame.TitleContainer = makeMockFrame("FriendsFrameTitleContainer", 360, 24)
FriendsFrame:ClearAllPoints()
FriendsFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 1860, 1160)
UIPanelWindows.FriendsFrame = { area = "left", pushable = 1 }
addon.db.savedMainPositions.FriendsFrame = { point="TOPLEFT", x=1860, y=1160 }
ToggleCommunitiesFrame = function()
    FriendsFrame:ClearAllPoints()
    FriendsFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 20, 2480)
    CommunitiesFrame:ClearAllPoints()
    CommunitiesFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 40, 2460)
    CommunitiesFrame:Show()
end
addon.Canvas:EnableFreeDragging()
ToggleCommunitiesFrame()
assert(FriendsFrame:GetLeft() == 1860 and FriendsFrame:GetTop() == 1160
        and CommunitiesFrame:GetLeft() == 1880 and CommunitiesFrame:GetTop() == 1180,
    "opening Communities did not preserve the shown Social and Communities Mainhand anchors")

-- Social can also be displaced by an unrelated native panel using the same
-- left slot. The common ShowUIPanel observer must repair that transaction, not
-- just the Social and Communities toggle functions.
local unrelatedPanel = makeMockFrame("UnrelatedLeftPanel", 600, 700)
UIPanelWindows.UnrelatedLeftPanel = { area = "left", pushable = 0 }
WorldMapFrame = makeMockFrame("WorldMapFrame", 900, 760)
UIPanelWindows.WorldMapFrame = { area = "left", pushable = 0 }
addon.db.savedWorkspacePositions.WorldMapFrame = {
    x = 120, y = 2380, canvasLeft = 0, canvasBottom = 0,
    canvasWidth = metrics.workspaceWidth, canvasHeight = metrics.workspaceHeight,
}
addon.Canvas:RestoreWorkspacePosition(WorldMapFrame)
local savedMapLeft, savedMapTop = WorldMapFrame:GetLeft(), WorldMapFrame:GetTop()
assert(addon.Canvas:GetPanelController("WorldMapFrame") == "forever-world-map"
        and addon.Canvas:GetPanelController("FriendsFrame") == "forever-social-community"
        and addon.Canvas:GetPanelController("CommunitiesFrame") == "forever-social-community"
        and addon.Canvas:GetPanelController("UnrelatedLeftPanel") == "generic",
    "Forever high-risk panels must have one explicit position controller")
FriendsFrame:ClearAllPoints()
FriendsFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 20, 2480)
WorldMapFrame:ClearAllPoints()
WorldMapFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 12, 2050)
addon.Canvas:RepairShownWorkspacePanels(nil, true)
assert(WorldMapFrame:GetLeft() == 12 and WorldMapFrame:GetTop() == 2050,
    "the generic peer repair must not write the dedicated World Map anchor")
ShowUIPanel(unrelatedPanel)
assert(FriendsFrame:GetLeft() == 1860 and FriendsFrame:GetTop() == 1160,
    "opening an unrelated UIPanel did not restore the displaced Social frame")
assert(WorldMapFrame:GetLeft() == savedMapLeft and WorldMapFrame:GetTop() == savedMapTop,
    "opening another UIPanel did not restore the displaced Offhand World Map")
local controllerDiagnostics = addon.Canvas:GetPanelControllerDiagnostics()
assert(controllerDiagnostics:find("WorldMapFrame=forever-world-map/settlement#", 1, true)
        and controllerDiagnostics:find("FriendsFrame=forever-social-community/", 1, true),
    "panel diagnostics must expose the dedicated controller and its last activity")
addon.db.savedWorkspacePositions.WorldMapFrame = nil

do
    local oldAdapter, oldAddOns, oldSpecial = addon.CanvasAddonEscape, C_AddOns, UISpecialFrames
    local oldRecovery = addon.Recovery
    local oldGuide, oldArrow, oldMerchant = LeveldonPanel, DonMapArrow, MerchantFrame
    local oldRXP, oldItem = RXPFrame, RXPItemFrame
    assert(loadfile("Core/CanvasAddonEscape.lua"))("Offhand", addon)
    assert(loadfile("Core/Recovery.lua"))("Offhand", addon)
    C_AddOns = {IsAddOnLoaded = function(name) return name == "Leveldon" or name == "DonMap" end}
    UISpecialFrames = {}
    LeveldonPanel = makeMockFrame("LeveldonPanel", 350, 430)
    LeveldonPanel.GetParent = function() return UIParent end
    LeveldonPanel._isStylePanel = true
    LeveldonPanel.ApplySettings = function() end
    LeveldonPanel._header = {GetParent = function() return LeveldonPanel end}
    DonMapArrow = makeMockFrame("DonMapArrow", 52, 52)
    DonMapArrow.GetParent = LeveldonPanel.GetParent
    DonMapArrow.GetObjectType = function() return "Button" end
    DonMapArrow.icon, DonMapArrow.shadow, DonMapArrow.glow = {}, {}, {}
    MerchantFrame = makeMockFrame("MerchantFrame", 600, 700)
    RXPFrame = makeMockFrame("RXPFrame", 350, 430)
    RXPItemFrame = makeMockFrame("RXPItemFrame", 80, 80)
    local function Place(frame, x, y)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    end
    local function Escape()
        for _, name in ipairs(UISpecialFrames) do
            local frame = _G[name]
            if frame and frame:IsShown() then frame:Hide() end
        end
    end

    -- Questie 12.15 creates a UIParent root and anchors its header to it. A
    -- Ctrl-drag updates Questie's own TrackerLocation, independently of an
    -- older Gather or Offhand workspace profile.
    do
        local name = "Questie_BaseFrame"
        local oldTracker, oldPanel = _G[name], UIPanelWindows[name]
        local tracker = makeMockFrame(name, 300, 180)
        _G[name], UIPanelWindows[name] = tracker, nil
        tracker.GetParent = function() return UIParent end
        tracker:SetMovable(true)
        Place(tracker, 280, 1700)
        local ok, _, moved = addon.Canvas:GatherSafeUIToMainhand(false, tracker)
        assert(ok and moved == 1 and tracker:GetLeft() >= metrics.gameLeft,
            "explicit Gather must still bring the tracker to Mainhand")
        assert(not addon.db.savedMainPositions[name] and #UISpecialFrames == 0,
            "Gather must not record a second owner or give Escape the tracker")
        Place(tracker, 280, 1700)
        local legacyMain = {x = 1820, y = 1150}
        addon.db.savedMainPositions[name] = legacyMain
        for _, panel in ipairs({"CharacterFrame", "SpellBookFrame"}) do
            ShowUIPanel(_G[panel] or makeMockFrame(panel, 400, 500))
            assert(tracker:GetLeft() == 280 and tracker:GetTop() == 1700,
                panel .. " must leave Questie's new workspace location intact")
        end
        Escape()
        assert(tracker:IsShown(), "native Escape must not close the Questie tracker after a peer panel opens")
        assert(addon.db.savedMainPositions[name] == legacyMain, "leave the older Offhand profile intact")
        addon.db.savedMainPositions[name] = nil

        local legacyWorkspace = {x = 100, y = 1900}
        addon.db.savedWorkspacePositions[name], addon.db.openWorkspacePanels[name] = legacyWorkspace, true
        Place(tracker, 1930, 1040)
        addon.Canvas:RestoreWorkspacePosition(tracker)
        assert(tracker:GetLeft() == 1930 and tracker:GetTop() == 1040,
            "a saved Offhand workspace must not replace the tracker location restored by Questie")
        local positions, pending, hadSpan = addon.db.savedWorkspacePositions,
            addon.Canvas.workspaceRestorePending, addon.Canvas.hadSpannedWorkspace
        addon.db.savedWorkspacePositions = {[name] = legacyWorkspace}
        addon.Canvas.workspaceRestorePending = true
        addon.Canvas:PrepareSingleScreenRecovery({isSpanned = false, topologyStatus = "MISMATCH"})
        addon.db.savedWorkspacePositions = positions
        addon.Canvas.workspaceRestorePending, addon.Canvas.hadSpannedWorkspace = pending, hadSpan
        assert(tracker:IsShown(), "workspace recovery must preserve vendor visibility")
        tracker:Hide()
        assert(not addon.Canvas:QueuePersistentPanelRestore(tracker, name) and not tracker:IsShown(),
            "Questie's hidden tracker must stay hidden when an older Offhand profile listed it as open")
        assert(addon.db.savedWorkspacePositions[name] == legacyWorkspace and addon.db.openWorkspacePanels[name],
            "vendor ownership must preserve historical workspace records")
        addon.db.savedWorkspacePositions[name], addon.db.openWorkspacePanels[name] = nil, nil
        _G[name], UIPanelWindows[name] = oldTracker, oldPanel
    end

    -- Recreate old Gather ownership before the adapter's refresh. A vendor
    -- drag has already placed the guide elsewhere using its own saved anchor.
    addon.db.savedMainPositions.LeveldonPanel = {x = 2000, y = 1000}
    addon.db.savedWorkspacePositions.DonMapArrow = {x = 150, y = 1800}
    addon.db.openWorkspacePanels.DonMapArrow = true
    Place(LeveldonPanel, 250, 1700)
    Place(DonMapArrow, 1820, 1150)
    Place(RXPFrame, 200, 1700)
    addon.db.savedMainPositions.RXPFrame = {x = 2320.595, y = 611.072}
    ShowUIPanel(MerchantFrame)
    assert(RXPFrame:GetLeft() == 200 and RXPFrame:GetTop() == 1700,
        "NPC peer repair must ignore even an unmigrated RestedXP position")
    addon.db.savedMainPositions.RXPFrame = nil
    assert(LeveldonPanel:GetLeft() == 250 and DonMapArrow:GetLeft() == 1820,
        "merchant panel repair must yield to both vendor-native anchors before migration")
    assert(#UISpecialFrames == 0, "peer repair must not register either vendor gameplay frame for Escape")

    addon.CanvasAddonEscape:Refresh()
    assert(not addon.db.savedMainPositions.LeveldonPanel and not addon.db.savedWorkspacePositions.DonMapArrow
        and not addon.db.openWorkspacePanels.DonMapArrow, "obsolete Offhand ownership was retained")
    local oldChildren, oldSeamRedirect = UIParent.children, addon.db.seamRedirect
    UIParent.children, addon.db.seamRedirect = {LeveldonPanel, DonMapArrow}, true
    LeveldonPanel:ClearAllPoints()
    LeveldonPanel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    Place(DonMapArrow, 1820, 1970)
    local guideWrites, arrowWrites = LeveldonPanel.setPointCalls, DonMapArrow.setPointCalls
    addon.HUD.popupTicker.callback()
    assert(LeveldonPanel.setPointCalls == guideWrites and DonMapArrow.setPointCalls == arrowWrites,
        "automatic popup rescue must preserve the vendor's centered and void positions")
    UIParent.children, addon.db.seamRedirect = oldChildren, oldSeamRedirect

    for _, frame in ipairs({LeveldonPanel, DonMapArrow, RXPFrame, RXPItemFrame}) do
        Place(frame, 1820, 1970)
        local ok, _, moved = addon.Canvas:GatherSafeUIToMainhand(true, frame)
        assert(ok and moved == 1 and frame:GetTop() <= metrics.gameTop,
            "explicit missing-only recovery must make an off-screen vendor frame reachable")
        Place(frame, 250, 1700)
        ok, _, moved = addon.Canvas:GatherSafeUIToMainhand(false, frame)
        assert(ok and moved == 1 and frame:GetLeft() >= metrics.gameLeft,
            "explicit Gather must still make the vendor frame reachable")
        local name = frame:GetName()
        assert(not addon.db.savedMainPositions[name] and not addon.db.savedWorkspacePositions[name],
            "explicit Gather must not acquire persistent placement for a vendor gameplay frame")
        Escape()
        assert(frame:IsShown(), "Escape must leave the gathered vendor frame shown on Mainhand")
        Place(frame, 220, 1700)
        ShowUIPanel(MerchantFrame)
        Escape()
        assert(frame:IsShown() and frame:GetLeft() == 220,
            "vendor placement on Offhand must survive merchant layout and Escape")
        frame:Hide()
        assert(not frame:IsShown(), "explicit vendor close must remain available")
        ok, _, moved = addon.Canvas:GatherSafeUIToMainhand(true, frame)
        assert(ok and moved == 0 and not frame:IsShown(), "recovery must preserve an explicitly hidden vendor frame")
        frame:Show()
    end
    table.insert(UISpecialFrames, "LeveldonPanel")
    addon.db.savedMainPositions.LeveldonPanel = {x = 1800, y = 1000}
    addon.CanvasAddonEscape:Refresh()
    assert(UISpecialFrames[1] == "LeveldonPanel",
        "migration must leave an Escape registration from another source alone")
    addon.CanvasAddonEscape, C_AddOns, UISpecialFrames = oldAdapter, oldAddOns, oldSpecial
    addon.Recovery = oldRecovery
    LeveldonPanel, DonMapArrow, MerchantFrame = oldGuide, oldArrow, oldMerchant
    RXPFrame, RXPItemFrame = oldRXP, oldItem
    print("PASS: native Don gameplay placement and visibility survive merchant, Escape and Gather")
end

-- Forever currently exposes the visible Friends panel as SocialUIFrame. It is
-- not one of the earlier guessed FriendsFrame/FriendsListFrame aliases and may
-- be absent from UIPanelWindows. Seed its native Mainhand position on the first
-- shown pass, then reproduce the close-time Collections layout which moves it
-- to the Offhand top-left anchor.
FriendsFrame:Hide()
UIPanelWindows.FriendsFrame = nil
addon.db.savedMainPositions.FriendsFrame = nil
SocialUIFrame = makeMockFrame("SocialUIFrame", 430, 700)
SocialUIFrame.IsProtected = function() return true end
SocialUIFrame:ClearAllPoints()
SocialUIFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 1840, 1150)
addon.Canvas:RepairShownSocialCommunityPanels()
local stableSocialWrites = SocialUIFrame.setPointCalls
addon.Canvas:RepairShownSocialCommunityPanels()
assert(SocialUIFrame.setPointCalls == stableSocialWrites,
    "an unchanged SocialUIFrame must not receive a redundant anchor refresh")
nativeUIPanelLayout = function()
    SocialUIFrame:ClearAllPoints()
    SocialUIFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 20, 2480)
end
UpdateUIPanelPositions()
assert(SocialUIFrame:GetLeft() == 1840 and SocialUIFrame:GetTop() == 1150,
    "Collections close layout did not restore the live SocialUIFrame root")
nativeUIPanelLayout = nil
SocialUIFrame:ClearAllPoints()
SocialUIFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 20, 2480)
assert(SocialUIFrame:GetLeft() == 1840 and SocialUIFrame:GetTop() == 1150,
    "SocialUIFrame was not restored synchronously before the next render")
flushTimers()
assert(SocialUIFrame:GetLeft() == 1840 and SocialUIFrame:GetTop() == 1150,
    "a late direct SocialUIFrame anchor reset was not restored on the next frame")

-- Collections closing recalculates the whole panel stack. The same completed
-- layout transaction must preserve Social on Mainhand and a saved World Map on
-- Offhand, without relying solely on the ShowUIPanel path.
local closeCollectionsFrame = makeMockFrame("CollectionsJournal", 700, 800)
local closeMapFrame = makeMockFrame("WorldMapFrame", 900, 760)
WorldMapFrame = closeMapFrame
addon.db.savedWorkspacePositions.WorldMapFrame = {
    x = 120, y = 2380, canvasLeft = 0, canvasBottom = 0,
    canvasWidth = metrics.workspaceWidth, canvasHeight = metrics.workspaceHeight,
}
addon.Canvas:RestoreWorkspacePosition(closeMapFrame)
local closeMapLeft, closeMapTop = closeMapFrame:GetLeft(), closeMapFrame:GetTop()
nativeUIPanelLayout = function()
    SocialUIFrame:ClearAllPoints()
    SocialUIFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 20, 2480)
    closeMapFrame:ClearAllPoints()
    closeMapFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 20, 2050)
end
HideUIPanel(closeCollectionsFrame)
assert(SocialUIFrame:GetLeft() == 1840 and SocialUIFrame:GetTop() == 1150,
    "closing Collections did not preserve SocialUIFrame on Mainhand")
assert(closeMapFrame:GetLeft() == closeMapLeft and closeMapFrame:GetTop() == closeMapTop,
    "closing Collections did not restore the saved Offhand World Map")

-- Forever's panel manager can queue a timer which queues another anchor write
-- after the immediate and first delayed repairs have both completed. Reproduce
-- that second-generation layout and require the bounded map settlement to
-- outlast it without relying on a permanent ticker.
nativeUIPanelLayout = function()
    C_Timer.After(0, function()
        C_Timer.After(0, function()
            closeMapFrame:ClearAllPoints()
            closeMapFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 20, 2050)
        end)
    end)
end
HideUIPanel(closeCollectionsFrame)
flushTimers()
flushTimers()
assert(closeMapFrame:GetLeft() == closeMapLeft and closeMapFrame:GetTop() == closeMapTop,
    "a nested late UIPanel layout escaped the bounded Offhand World Map settlement")
nativeUIPanelLayout = nil
addon.db.savedWorkspacePositions.WorldMapFrame = nil
SocialUIFrame:Hide()
FriendsFrame:Show()
UIPanelWindows.FriendsFrame = { area = "left", pushable = 1 }
addon.db.savedMainPositions.FriendsFrame = { point="TOPLEFT", x=1860, y=1160 }

local collectionsFrame = makeMockFrame("CollectionsFrame", 700, 800)
UIPanelWindows.CollectionsFrame = { area = "left", pushable = 0 }
addon.db.savedMainPositions.CollectionsFrame = { x = 9000, y = -500 }
addon.Canvas.RestoreWorkspacePosition(collectionsFrame)
assert(collectionsFrame:GetLeft() >= metrics.gameLeft + 12
        and collectionsFrame:GetRight() <= metrics.gameRight - 12
        and collectionsFrame:GetTop() <= metrics.gameTop - 12
        and collectionsFrame:GetBottom() >= metrics.gameBottom + 12,
    "stale Mainhand panel coordinates must be clamped back onto the visible game monitor")
print("PASS: dynamic Blizzard panels default to Mainhand and persist explicit monitor placements")

-- A panel whose Blizzard addon loads after login did not exist during the
-- initial persistence pass. RegisterUIPanel must reopen ordinary safe panels
-- when Offhand has an explicit saved/open workspace record.
local lateCollectionsFrame = makeMockFrame("CollectionsJournalFrame", 700, 800)
lateCollectionsFrame:Hide()
addon.db.savedWorkspacePositions.CollectionsJournalFrame = {
    x = 180, y = 1500, canvasLeft = 0, canvasBottom = 0,
    canvasWidth = metrics.workspaceWidth, canvasHeight = metrics.workspaceHeight,
}
addon.db.openWorkspacePanels = addon.db.openWorkspacePanels or {}
addon.db.openWorkspacePanels.CollectionsJournalFrame = true
RegisterUIPanel(lateCollectionsFrame)
flushTimers()
assert(not lateCollectionsFrame:IsShown(),
    "a late panel registration must not re-enter ShowUIPanel in Blizzard's opening turn")
flushTimers()
assert(lateCollectionsFrame:IsShown() and addon.Canvas.IsFrameOnWorkspace(lateCollectionsFrame),
    "a persisted safe panel must reopen after its load-on-demand addon settles")
assert(addon.db.openWorkspacePanels.CollectionsJournalFrame
        and addon.db.savedWorkspacePositions.CollectionsJournalFrame,
    "safe delayed panel restore must preserve open state and workspace position")

-- The crash report path: RegisterUIPanel runs inside the same hardware action
-- that will show the panel natively. If Blizzard shows it before Offhand's
-- settlement timer, the queued restore must not call ShowUIPanel a second time.
local nativeOpenedCollections = makeMockFrame("NativeOpenedCollectionsFrame", 700, 800)
nativeOpenedCollections:Hide()
local nativeShow = nativeOpenedCollections.Show
nativeOpenedCollections.Show = function(self)
    self.showCalls = (self.showCalls or 0) + 1
    nativeShow(self)
end
addon.db.savedWorkspacePositions.NativeOpenedCollectionsFrame = {
    x = 240, y = 1420, canvasLeft = 0, canvasBottom = 0,
    canvasWidth = metrics.workspaceWidth, canvasHeight = metrics.workspaceHeight,
}
addon.db.openWorkspacePanels.NativeOpenedCollectionsFrame = true
RegisterUIPanel(nativeOpenedCollections)
nativeOpenedCollections:Show()
flushTimers()
flushTimers()
assert(nativeOpenedCollections.showCalls == 1,
    "Offhand must not show a panel again when Blizzard's native action already opened it")
assert(addon.Canvas.IsFrameOnWorkspace(nativeOpenedCollections),
    "a natively opened late panel must still restore its workspace position")

local noReloadCollections = makeMockFrame("NoReloadCollectionsFrame", 700, 800)
noReloadCollections:Hide()
addon.db.savedWorkspacePositions.NoReloadCollectionsFrame = {
    x = 220, y = 1450, canvasLeft = 0, canvasBottom = 0,
    canvasWidth = metrics.workspaceWidth, canvasHeight = metrics.workspaceHeight,
}
addon.db.openWorkspacePanels.NoReloadCollectionsFrame = true
addon.db.restoreWorkspaceOnReload = false
RegisterUIPanel(noReloadCollections)
flushTimers()
flushTimers()
assert(not noReloadCollections:IsShown(),
    "late panel restoration must respect the reload-persistence checkbox")
assert(addon.db.savedWorkspacePositions.NoReloadCollectionsFrame,
    "disabling reload restoration must not discard the panel's workspace position")
addon.db.restoreWorkspaceOnReload = true
print("PASS: late safe-panel restore settles without re-entering Blizzard's loader")

-- Rejected legacy snapshots must not consume restore timing slots. A polluted
-- profile previously delayed a valid panel by 0.2 seconds per stale name,
-- producing an approximately eight-second login delay in real profiles.
local promptRestorePanel = makeMockFrame("ZPromptRestorePanel", 700, 800)
promptRestorePanel:Hide()
RegisterUIPanel(promptRestorePanel)
addon.db.savedWorkspacePositions.ZPromptRestorePanel = { x = 190, y = 1500 }
addon.db.openWorkspacePanels.ZPromptRestorePanel = true
for i = 1, 40 do
    local staleName = string.format("AStaleAddonChild%02d", i)
    addon.db.savedWorkspacePositions[staleName] = { x = 10, y = 10 }
    addon.db.openWorkspacePanels[staleName] = true
end
local promptRestoreDelay
local originalQueuePersistentPanelRestore = addon.Canvas.QueuePersistentPanelRestore
addon.Canvas.QueuePersistentPanelRestore = function(self, frame, name, delay)
    if name == "ZPromptRestorePanel" then promptRestoreDelay = delay end
    return originalQueuePersistentPanelRestore(self, frame, name, delay)
end
addon.Canvas:RestorePersistentFrames()
addon.Canvas.QueuePersistentPanelRestore = originalQueuePersistentPanelRestore
assert(promptRestoreDelay and promptRestoreDelay < 3,
    "rejected stale snapshots must not add the former eight-second delay")
addon.db.savedWorkspacePositions.ZPromptRestorePanel = nil
addon.db.openWorkspacePanels.ZPromptRestorePanel = nil
for i = 1, 40 do
    local staleName = string.format("AStaleAddonChild%02d", i)
    addon.db.savedWorkspacePositions[staleName] = nil
    addon.db.openWorkspacePanels[staleName] = nil
end
print("PASS: stale snapshots do not delay valid persistent panels")

-- Historical profiles can contain child/control names, not just panel roots.
-- In particular, the former ^ChatFrame test reopened ChatFrame1EditBox.
do
local inputRestoreNames = { "ChatFrame1EditBox", "StaleKeyboardCapture", "StaleUnknownChild", "GameMenuFrame" }
local oldMenu = GameMenuFrame
local oldChatEditBox = ChatFrame1EditBox
for _, name in ipairs(inputRestoreNames) do
    local frame = makeMockFrame(name, 300, 100)
    frame:Hide()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", -5000, 9000)
    if name == "ChatFrame1EditBox" then
        frame.IsObjectType = function(_, kind) return kind == "EditBox" end
    elseif name == "StaleKeyboardCapture" then
        frame.IsKeyboardEnabled = function() return true end
        UIPanelWindows[name] = {}
    end
    addon.db.savedWorkspacePositions[name] = { x = -5000, y = 9000 }
    addon.db.openWorkspacePanels[name] = true
end
addon.Canvas:RestorePersistentFrames()
flushTimers()
flushTimers()
for _, name in ipairs(inputRestoreNames) do
    assert(not _G[name]:IsShown(), "login must not reopen saved input/system/child frame: " .. name)
    assert(not addon.Canvas:QueuePersistentPanelRestore(_G[name], name),
        "late registration must reject the same unsafe saved frame: " .. name)
    assert(addon.db.savedWorkspacePositions[name], "rejected restore must preserve saved coordinates")
    if name == "ChatFrame1EditBox" then
        local frame = _G[name]
        local writes = frame.setPointCalls
        frame:Show() -- A player's/native owner's open remains untouched.
        addon.Canvas.RestoreWorkspacePosition(frame)
        assert(frame:IsShown() and frame.setPointCalls == writes,
            "saved child coordinates must not relocate or hide a manually shown chat input")
    end
    addon.db.savedWorkspacePositions[name] = nil
    addon.db.openWorkspacePanels[name] = nil
    UIPanelWindows[name] = nil
    _G[name] = nil
end
GameMenuFrame, ChatFrame1EditBox = oldMenu, oldChatEditBox

-- Eligibility must be checked again when a delayed restore actually runs.
local delayedInput = makeMockFrame("DelayedInputRestorePanel", 500, 400)
delayedInput:Hide()
UIPanelWindows.DelayedInputRestorePanel = {}
addon.db.savedWorkspacePositions.DelayedInputRestorePanel = { x = 100, y = 800 }
addon.db.openWorkspacePanels.DelayedInputRestorePanel = true
assert(addon.Canvas:QueuePersistentPanelRestore(delayedInput, delayedInput:GetName()))
delayedInput.IsKeyboardEnabled = function() return true end
flushTimers()
assert(not delayedInput:IsShown(), "a panel that starts capturing keys during the delay must not reopen")
delayedInput.IsKeyboardEnabled = function() return false end
assert(addon.Canvas:QueuePersistentPanelRestore(delayedInput, delayedInput:GetName()))
local oldInputReserved = addon.IsBlizzardInputReserved
local oldPendingInput = addon.Canvas.persistentRestorePendingForInput
addon.IsBlizzardInputReserved = function() return true end
flushTimers()
assert(not delayedInput:IsShown(), "delayed restoration must yield when Blizzard reserves input")
assert(addon.Canvas.persistentRestorePendingForInput,
    "input reservation must leave the normal native input-release retry pending")
addon.IsBlizzardInputReserved = oldInputReserved
addon.Canvas.persistentRestorePendingForInput = oldPendingInput
addon.db.savedWorkspacePositions.DelayedInputRestorePanel = nil
addon.db.openWorkspacePanels.DelayedInputRestorePanel = nil
UIPanelWindows.DelayedInputRestorePanel = nil
print("PASS: login and delayed restoration reject input capture and stale child records")
end

-- Spellbook, Macros, Collections, and similar panels do not exist at the first
-- reload restoration pass. Offhand loads the corresponding Blizzard addon,
-- then uses the normal delayed panel restoration path for explicitly open panels.
-- Closed protected panels need their owner loaded before combat, without reopening.
local loadedBlizzardAddons, requestedBlizzardAddons = {}, {}
C_AddOns = {
    IsAddOnLoaded = function(name) return loadedBlizzardAddons[name] == true end,
    LoadAddOn = function(name)
        requestedBlizzardAddons[name] = (requestedBlizzardAddons[name] or 0) + 1
        loadedBlizzardAddons[name] = true
        if name == "Blizzard_MacroUI" then
            MacroFrame = makeMockFrame("MacroFrame", 700, 800)
            MacroFrame:Hide()
            RegisterUIPanel(MacroFrame)
        elseif name == "Blizzard_PlayerSpells" then
            PlayerSpellsFrame = makeMockFrame("PlayerSpellsFrame", 577, 720)
            PlayerSpellsFrame:Hide()
            RegisterUIPanel(PlayerSpellsFrame)
        elseif name == "Blizzard_Professions" then
            ProfessionsFrame = makeMockFrame("ProfessionsFrame", 700, 800)
            ProfessionsFrame:Hide()
            RegisterUIPanel(ProfessionsFrame)
        end
        return true
    end,
}
addon.db.savedWorkspacePositions.MacroFrame = {
    x = 210, y = 1510, canvasLeft = 0, canvasBottom = 0,
    canvasWidth = metrics.workspaceWidth, canvasHeight = metrics.workspaceHeight,
}
addon.db.openWorkspacePanels.MacroFrame = true
addon.Canvas:RestorePersistentFrames()
flushTimers()
flushTimers()
flushTimers()
assert(requestedBlizzardAddons.Blizzard_MacroUI == 1,
    "reload restoration must request the saved MacroFrame's Blizzard addon exactly once")
assert(MacroFrame and MacroFrame:IsShown() and addon.Canvas.IsFrameOnWorkspace(MacroFrame),
    "a saved/open MacroFrame must reopen on the workspace after its addon loads")

do
    local oldSpellbook, oldRegistration = PlayerSpellsFrame, UIPanelWindows.PlayerSpellsFrame
    local oldPosition = addon.db.savedWorkspacePositions.PlayerSpellsFrame
    local oldOpen = addon.db.openWorkspacePanels.PlayerSpellsFrame
    PlayerSpellsFrame, UIPanelWindows.PlayerSpellsFrame = nil, nil
    addon.db.savedWorkspacePositions.PlayerSpellsFrame = {x=210, y=1510}
    addon.db.openWorkspacePanels.PlayerSpellsFrame = nil
    addon.Canvas:RestorePersistentFrames()
    addon.Canvas:RestorePersistentFrames()
    flushTimers()
    flushTimers()
    assert(requestedBlizzardAddons.Blizzard_PlayerSpells == 1,
        "prepare a deliberately closed protected Spellbook once")
    assert(PlayerSpellsFrame and not PlayerSpellsFrame:IsShown(),
        "prepare the native root without restoring visible state")
    PlayerSpellsFrame, UIPanelWindows.PlayerSpellsFrame = oldSpellbook, oldRegistration
    addon.db.savedWorkspacePositions.PlayerSpellsFrame = oldPosition
    addon.db.openWorkspacePanels.PlayerSpellsFrame = oldOpen
end

-- New Blizzard modules are learned from UIPanels registered during their
-- ADDON_LOADED turn, providing forward compatibility beyond the seed table.
local futurePanel = makeMockFrame("FutureJournalFrame", 700, 800)
RegisterUIPanel(futurePanel)
addon.Canvas:RecordLoadedPanelAddon("Blizzard_FutureJournal")
assert(addon.db.workspacePanelLoadAddons.FutureJournalFrame == "Blizzard_FutureJournal",
    "new load-on-demand Blizzard UIPanels must remember their owning addon")

addon.db.savedWorkspacePositions.ClassTrainerFrame = { x = 200, y = 1500 }
addon.db.openWorkspacePanels.ClassTrainerFrame = true
addon.db.workspacePanelLoadAddons.ClassTrainerFrame = "Blizzard_TrainerUI"
addon.Canvas:RestorePersistentFrames()
flushTimers()
assert(not requestedBlizzardAddons.Blizzard_TrainerUI,
    "NPC/context-bound panels must retain their position without reopening after reload")

-- The standalone Professions book may reload only after an explicit Offhand
-- drag created both a workspace position and an open-state record.
experimentalProfessionsMovement = true
addon.db.savedWorkspacePositions.ProfessionsFrame = { x = 200, y = 1500 }
addon.db.openWorkspacePanels.ProfessionsFrame = true
addon.db.workspacePanelLoadAddons.ProfessionsFrame = "Blizzard_Professions"
addon.Canvas:RestorePersistentFrames()
flushTimers()
flushTimers()
flushTimers()
flushTimers()
flushTimers()
flushTimers()
assert(requestedBlizzardAddons.Blizzard_Professions == 1,
    "reload restoration must load an explicitly saved/open Professions book exactly once")
assert(ProfessionsFrame and ProfessionsFrame:IsShown(),
    "the current ProfessionsFrame root must reopen after reload")
assert(addon.Canvas.IsFrameOnWorkspace(ProfessionsFrame),
    "the reopened ProfessionsFrame root must use its saved Offhand position")
addon.db.savedWorkspacePositions.ProfessionsFrame = nil
addon.db.openWorkspacePanels.ProfessionsFrame = nil
addon.db.savedWorkspacePositions.TradeSkillFrame = { x = 220, y = 1480 }
addon.db.openWorkspacePanels.TradeSkillFrame = true
addon.db.workspacePanelLoadAddons.TradeSkillFrame = "Blizzard_Professions"
addon.Canvas:RestorePersistentFrames()
flushTimers()
assert(requestedBlizzardAddons.Blizzard_Professions == 1,
    "context-bound Professions windows must not be loaded or reopened after reload")
addon.db.savedWorkspacePositions.TradeSkillFrame = nil
addon.db.openWorkspacePanels.TradeSkillFrame = nil
experimentalProfessionsMovement = false
print("PASS: saved load-on-demand panels restore the explicit Professions book only")

-- FlightMapFrame is context-bound and must never auto-open after reload, but
-- each native flight-master interaction must settle it on Mainhand or at the
-- user's explicit saved position instead of Blizzard's full-canvas center.
local flightMap = makeMockFrame("FlightMapFrame", 1004, 689)
flightMap:Hide()
RegisterUIPanel(flightMap)
flushTimers()
flightMap:ClearAllPoints()
flightMap:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
flightMap:Show()
flushTimers()
assert(flightMap:GetLeft() >= metrics.gameLeft
        and flightMap:GetRight() <= metrics.gameRight
        and flightMap:GetTop() <= metrics.gameTop,
    "a first native Flight Map opening must settle fully inside Mainhand")
flightMap:ClearAllPoints()
flightMap:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 180, 1500)
addon.Canvas.OnPanelDragStop(flightMap)
assert(addon.db.savedWorkspacePositions.FlightMapFrame,
    "dragging the Flight Map must save an explicit workspace position")
flightMap:Hide()
flightMap:ClearAllPoints()
flightMap:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
flightMap:Show()
flushTimers()
assert(addon.Canvas.IsFrameOnWorkspace(flightMap),
    "every later Flight Map interaction must restore the saved position")
flightMap:Hide()
print("PASS: context-bound Flight Map settles per interaction without reload opening")

do
for _, flightName in ipairs({"FlightMapFrame", "TaxiFrame"}) do
    local previousForever, previousRoot = addon.isForever, _G[flightName]
    local previousGrip = addon.PanelMotion.AttachGuardedTitleGrip
    local previousWorkspace = addon.db.savedWorkspacePositions[flightName]
    local previousMain = addon.db.savedMainPositions[flightName]
    addon.isForever = true
    addon.db.savedWorkspacePositions[flightName], addon.db.savedMainPositions[flightName] = nil, nil
    addon.PanelMotion.AttachGuardedTitleGrip = function() return nil, "test_grip_unavailable" end
    local flightWithoutGrip = makeMockFrame(flightName, 1004, 689)
    flightWithoutGrip.IsProtected = function() return true end
    flightWithoutGrip:Hide()
    RegisterUIPanel(flightWithoutGrip)
    flushTimers()
    assert(not flightWithoutGrip._OffhandMovable, "fixture unexpectedly obtained a title grip")
    flightWithoutGrip:ClearAllPoints()
    flightWithoutGrip:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -1004, 0)
    ShowUIPanel(flightWithoutGrip)
    flushTimers(); flushTimers()
    assert(flightWithoutGrip:IsShown() and flightWithoutGrip:GetLeft() >= metrics.gameLeft
        and flightWithoutGrip:GetTop() <= metrics.gameTop,
        "flight-master placement must not depend on successfully installing a drag grip")
    assert(UIPanelWindows[flightName] and not flightWithoutGrip.scripts.OnShow,
        "failed-grip recovery must preserve native registration and avoid native script hooks")
    assert(flightWithoutGrip.rescueGeneration == nil and flightWithoutGrip.restoreGeneration == nil,
        "failed-grip flight recovery must not store settlement markers on the native map")
    flightWithoutGrip:Hide()
    addon.PanelMotion.AttachGuardedTitleGrip = previousGrip
    addon.db.savedWorkspacePositions[flightName], addon.db.savedMainPositions[flightName] = previousWorkspace, previousMain
    addon.isForever, _G[flightName] = previousForever, previousRoot
end
end

-- Blizzard closes the active text interaction when its reader hides.
do
    local book = makeMockFrame("ItemTextFrame", 450, 560)
    book:Hide()
    RegisterUIPanel(book)
    flushTimers()
    local oldGet, oldHide = GetUIPanel, HideUIPanel
    local active = book
    GetUIPanel = function(area) if area == "left" then return active end end
    HideUIPanel = function(frame)
        if frame == book then active = nil end
        frame:Hide()
    end
    book:Show()
    book:ClearAllPoints()
    book:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 160, 1500)
    addon.Canvas.OnPanelDragStop(book)
    assert(active == book and book:IsShown(), "dragging the readable must keep the reading interaction open")
    local saved = assert(addon.db.savedWorkspacePositions.ItemTextFrame)
    book:Hide()
    active = nil
    addon.db.openWorkspacePanels.ItemTextFrame = true
    addon.Canvas:RestorePersistentFrames("reload")
    flushTimers(); flushTimers()
    assert(not book:IsShown() and not addon.db.openWorkspacePanels.ItemTextFrame,
        "a stale readable flag must be cleared without showing an empty book")
    book:ClearAllPoints()
    book:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    active = book
    book:Show()
    flushTimers()
    assert(active == book and addon.Canvas.IsFrameOnWorkspace(book)
        and addon.db.savedWorkspacePositions.ItemTextFrame == saved,
        "the next readable must open natively at its saved workspace position")
    book:Hide()
    GetUIPanel, HideUIPanel = oldGet, oldHide
end

-- Moving an NPC-bound panel must not detach it from Blizzard's active UIPanel
-- transaction. AuctionHouseFrame in particular stops reopening after a
-- HideUIPanel + direct Show cycle even though the auctioneer bell still plays.
local auctionHouse = makeMockFrame("AuctionHouseFrame", 1000, 700)
auctionHouse.TitleContainer = makeMockFrame("AuctionHouseFrameTitleContainer", 900, 24)
auctionHouse:Hide()
RegisterUIPanel(auctionHouse)
flushTimers()
local activeContextPanel = auctionHouse
local contextPanelHideCalls = 0
GetUIPanel = function(area)
    if area == "left" then return activeContextPanel end
end
HideUIPanel = function(frame)
    contextPanelHideCalls = contextPanelHideCalls + 1
    if activeContextPanel == frame then activeContextPanel = nil end
    frame:Hide()
end
auctionHouse:Show()
auctionHouse:ClearAllPoints()
auctionHouse:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 160, 1500)
addon.Canvas.OnPanelDragStop(auctionHouse)
assert(contextPanelHideCalls == 0 and activeContextPanel == auctionHouse
        and auctionHouse:IsShown(),
    "moving Auction House to Offhand must preserve Blizzard's active NPC panel transaction")
auctionHouse:Hide()
activeContextPanel = nil
auctionHouse:ClearAllPoints()
auctionHouse:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
activeContextPanel = auctionHouse
auctionHouse:Show()
flushTimers()
assert(addon.Canvas.IsFrameOnWorkspace(auctionHouse),
    "a later native Auction House opening must restore its saved Offhand position")
auctionHouse:Hide()
activeContextPanel = nil
GetUIPanel = nil
HideUIPanel = nil
print("PASS: context-bound Auction House keeps its native reopen lifecycle")

do
-- Retail's standalone profession list may gain protected descendants after
-- moving to the workspace. Gathering must restore its native registration
-- before eligibility checks and later toggles, without hiding/showing it.
local priorForever, priorRetail = addon.isForever, addon.isRetail
local priorBook, priorRegistration = ProfessionsBookFrame, UIPanelWindows.ProfessionsBookFrame
addon.isForever, addon.isRetail = false, true
addon.db.enabled, addon.db.independentWorkspacePanels = true, true
local book = makeMockFrame('ProfessionsBookFrame', 550, 525)
book.TitleContainer = makeMockFrame('ProfessionsBookFrameTitleContainer', 500, 24)
local registration = {area='left',pushable=0}
UIPanelWindows.ProfessionsBookFrame = registration
local hideCount = 0
book:SetScript('OnHide',function() hideCount=hideCount+1 end)
addon.Canvas:TryMakeFrameDraggable(book)
book:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', 200, 1400)
addon.Canvas.OnPanelDragStop(book)
assert(UIPanelWindows.ProfessionsBookFrame == registration,
    'new Retail book workspace drops must retain native panel registration')
-- Recreate the former detached-menu state using the ordinary legacy policy.
addon.isRetail = false
addon.Canvas.OnPanelDragStop(book)
addon.isRetail = true
assert(not UIPanelWindows.ProfessionsBookFrame and addon.db.savedWorkspacePositions.ProfessionsBookFrame,
    'fixture must detach the standalone book on the workspace')
book.IsProtected = function() return true end
local success, reason, count = addon.Canvas:GatherSafeUIToMainhand()
assert(success and count > 0 and hideCount == 0, 'gather must move the book without closing its native UI')
assert(UIPanelWindows.ProfessionsBookFrame == registration and registration.area == 'left',
    'gather did not restore the exact native book registration')
assert(not addon.db.savedWorkspacePositions.ProfessionsBookFrame
    and addon.db.savedMainPositions.ProfessionsBookFrame,
    'gather must transfer book ownership to Mainhand')
book:Hide()
book:ClearAllPoints()
book:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', 0, 0)
book:Show()
flushTimers(); flushTimers()
assert(book:GetLeft() >= metrics.gameLeft and book:GetTop() <= metrics.gameTop,
    'protected book could not restore a visible Mainhand anchor on native reopening')
book:Hide()
assert(not addon.Canvas:QueuePersistentPanelRestore(book, 'ProfessionsFrame'),
    'crafting interaction shell must remain excluded from automatic reopening')
print('PASS: gathered Retail Professions Book restores its native registry and remains reopenable')
addon.isForever, addon.isRetail = priorForever, priorRetail
ProfessionsBookFrame, UIPanelWindows.ProfessionsBookFrame = priorBook, priorRegistration
addon.db.savedMainPositions.ProfessionsBookFrame = nil
end

do
    -- Crafting OnHide closes the underlying interaction. Moving its root must
    -- not use a synthetic HideUIPanel/Show cycle or delete native panel metadata.
    local oldForever, oldRetail = addon.isForever, addon.isRetail
    addon.isForever, addon.isRetail = false, true
    local oldProfessions = ProfessionsFrame
    local root = makeMockFrame("ProfessionsFrame", 1000, 700)
    root.TitleContainer = makeMockFrame("ProfessionsFrameTitleContainer", 900, 24)
    local registration = { area = "left", pushable = 0 }
    UIPanelWindows.ProfessionsFrame = registration
    local closed = 0
    root:SetScript("OnHide", function() closed = closed + 1 end)
    local oldGet, oldHide = GetUIPanel, HideUIPanel
    GetUIPanel = function(area) if area == "left" then return root end end
    HideUIPanel = function(frame) frame:Hide() end
    addon.Canvas:TryMakeFrameDraggable(root)
    local mouseDown = true
    local oldMouseButton = IsMouseButtonDown
    IsMouseButtonDown = function() return mouseDown end
    root.TitleContainer:GetScript("OnDragStart")(root.TitleContainer)
    local watcher
    for _, child in ipairs(UIParent.children) do
        if child ~= root and child:GetScript("OnUpdate") then watcher = child end
    end
    assert(watcher and root._OffhandDragging, "Retail interaction drag must arm a release fallback")
    root:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 160, 1500)
    addon.Canvas.RestoreWorkspacePosition(root)
    mouseDown = false
    watcher:GetScript("OnUpdate")(watcher)
    assert(not root._OffhandDragging and root.stopMovingCalls > 0,
        "mouse release without OnDragStop must end the native move")
    assert(not watcher:GetScript("OnUpdate"), "release fallback must stop polling when idle")
    assert(closed == 0 and root:IsShown(), "workspace crafting movement must not close the native trade-skill session")
    assert(UIPanelWindows.ProfessionsFrame == registration and registration.area == "left",
        "crafting panels must retain Blizzard UIPanel metadata")
    root:Hide()
    root:ClearAllPoints()
    root:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    root:Show()
    flushTimers()
    flushTimers()
    local savedX = addon.db.savedWorkspacePositions.ProfessionsFrame.x
    local savedY = addon.db.savedWorkspacePositions.ProfessionsFrame.y
    root:ClearAllPoints()
    root:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    flushTimers()
    assert(root:GetLeft() == savedX and root:GetTop() == savedY,
        "native crafting anchor resets must restore the precise saved drop")
    assert(closed == 1 and root:IsShown() and addon.Canvas.IsFrameOnWorkspace(root),
        "a later native crafting opening must restore its saved position without closing the session")
    mouseDown = true
    root.TitleContainer:GetScript("OnDragStart")(root.TitleContainer)
    root:ClearAllPoints()
    root:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 1800, 1200)
    flushTimers()
    assert(root:GetLeft() == 1800, "pending position repair interrupted a hardware drag")
    mouseDown = false
    watcher:GetScript("OnUpdate")(watcher)
    assert(not root._OffhandDragging and not addon.db.savedWorkspacePositions.ProfessionsFrame
        and addon.db.savedMainPositions.ProfessionsFrame.x == 1800,
        "return to Mainhand must release and persist the new position")
    root:Hide()
    root:ClearAllPoints()
    root:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    root:Show()
    flushTimers()
    flushTimers()
    assert(root:GetLeft() == 1800, "native reopen lost the saved Mainhand position")
    IsMouseButtonDown = oldMouseButton
    root:Hide()
    assert(not addon.Canvas:QueuePersistentPanelRestore(root, "ProfessionsFrame"),
        "a saved crafting root must not reopen without a live profession interaction")
    assert(addon.db.savedMainPositions.ProfessionsFrame,
        "native crafting lifecycle must preserve explicit Mainhand placement")
    addon.db.savedMainPositions.ProfessionsFrame = nil
    addon.db.savedWorkspacePositions.ProfessionsFrame = nil
    addon.db.openWorkspacePanels.ProfessionsFrame = nil
    UIPanelWindows.ProfessionsFrame = nil
    ProfessionsFrame = oldProfessions
    GetUIPanel, HideUIPanel = oldGet, oldHide
    addon.isForever, addon.isRetail = oldForever, oldRetail
end
print("PASS: crafting workspace placement preserves the native interaction")

-- Forever Professions is fully Blizzard-owned after repeatable client crashes.
-- Registration must not attach drag/show/position behavior, and historical
-- persistence records must be discarded without touching the live frame.
local professionsFrame = makeMockFrame("ProfessionsFrame", 700, 800)
professionsFrame:Hide()
UIPanelWindows.ProfessionsFrame = { area = "left", pushable = 0 }
addon.db.savedWorkspacePositions.ProfessionsFrame = { x = 180, y = 1500 }
addon.db.savedMainPositions.ProfessionsFrame = { x = 1700, y = 1200 }
addon.db.openWorkspacePanels.ProfessionsFrame = true
RegisterUIPanel(professionsFrame)
flushTimers()
flushTimers()
assert(not professionsFrame._OffhandMovable and not professionsFrame:IsShown(),
    "Offhand must not make Forever Professions movable or show it")
assert(not addon.db.savedWorkspacePositions.ProfessionsFrame
        and not addon.db.savedMainPositions.ProfessionsFrame
        and not addon.db.openWorkspacePanels.ProfessionsFrame,
    "historical Forever Professions ownership records must be removed")
assert(addon.Canvas.IsForeverProfessionsPanel(professionsFrame),
    "Forever Professions roots must be recognized as Blizzard-owned")
print("PASS: Forever Professions remains entirely under Blizzard ownership")

;(function()
    -- On Forever, the panel manager assigns the slot and updates the anchors
    -- of both roots against the full UIParent before showing the requested
    -- frame. Model that ordering through the installed Canvas post-hooks.
    local oldGetSlot, oldProfessions, oldSpells = GetUIPanel, ProfessionsFrame, PlayerSpellsFrame
    local oldProfessionsRegistration, oldSpellsRegistration = UIPanelWindows.ProfessionsFrame,
        UIPanelWindows.PlayerSpellsFrame
    local oldProfessionsMain, oldSpellsMain = addon.db.savedMainPositions.ProfessionsFrame,
        addon.db.savedMainPositions.PlayerSpellsFrame
    local oldProfessionsWorkspace, oldSpellsWorkspace = addon.db.savedWorkspacePositions.ProfessionsFrame,
        addon.db.savedWorkspacePositions.PlayerSpellsFrame
    local function AssertMainhand(frame, action)
        assert(frame:IsShown() and frame:GetLeft() >= metrics.gameLeft and frame:GetRight() <= metrics.gameRight
            and frame:GetBottom() >= metrics.gameBottom and frame:GetTop() <= metrics.gameTop,
            frame:GetName() .. " must be visible on Mainhand immediately after " .. action)
    end
    local function CheckOpeningOrder(firstName, secondName)
        local slots = {}
        GetUIPanel = function(slot) return slots[slot] end
        local function ShowNativeRoot(frame)
            slots[frame:GetName() == "ProfessionsFrame" and "left" or "center"] = frame
            UpdateUIPanelPositions(frame)
        end
        nativeUIPanelLayout = function()
            local left = 40
            for _, slot in ipairs({"left", "center"}) do
                local frame = slots[slot]
                if frame then
                    frame:ClearAllPoints()
                    if slot == "center" and not slots.left then
                        -- A minimized centerOrLeft Spellbook uses a negative
                        -- center offset when it is the only native panel.
                        frame:SetPoint("TOP", UIParent, "TOP", -405, -120)
                    else
                        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", left, -120)
                    end
                    left = left + frame:GetWidth() + 10
                end
            end
        end
        local function RegisterColdRoot(name, width, height)
            addon.db.savedMainPositions[name] = nil
            addon.db.savedWorkspacePositions[name] = nil
            local frame = makeMockFrame(name, width, height)
            frame:Hide()
            frame.nativeShow = ShowNativeRoot
            if name == "PlayerSpellsFrame" then
                local originalGetLeft = frame.GetLeft
                function frame:GetLeft()
                    local point, relative, relativePoint, x = self:GetPoint()
                    if point == "TOP" and relative == UIParent and relativePoint == "TOP" then
                        return UIParent:GetWidth() / 2 + x - self:GetWidth() / 2
                    end
                    return originalGetLeft(self)
                end
            end
            UIPanelWindows[name] = {area = name == "ProfessionsFrame" and "left" or "centerOrLeft", pushable = 1}
            RegisterUIPanel(frame)
            return frame
        end

        local first = RegisterColdRoot(firstName, 720, 760)
        ShowUIPanel(first)
        AssertMainhand(first, "its first native ShowUIPanel")

        local second = RegisterColdRoot(secondName, 620, 820)
        ShowUIPanel(second)
        AssertMainhand(first, "opening " .. secondName)
        AssertMainhand(second, "its first native ShowUIPanel while its peer is shown")
        UpdateUIPanelPositions()
        AssertMainhand(first, "the next native layout pass")
        AssertMainhand(second, "the next native layout pass")
        assert(ProfessionsFrame:GetRight() <= PlayerSpellsFrame:GetLeft(),
            "the two books must fit side by side in native slot order")
        flushTimers()
        assert(ProfessionsFrame:GetRight() <= PlayerSpellsFrame:GetLeft(),
            "deferred title-grip attachment must preserve an already fitting book pair")
        assert(GetUIPanel("left") == ProfessionsFrame and GetUIPanel("center") == PlayerSpellsFrame,
            "default placement must keep native slot ownership")
        assert(not addon.db.savedMainPositions[firstName] and not addon.db.savedMainPositions[secondName]
            and not addon.db.savedWorkspacePositions[firstName] and not addon.db.savedWorkspacePositions[secondName],
            "default placement must not create saved ownership")

        slots[secondName == "ProfessionsFrame" and "left" or "center"] = nil
        second:Hide()
        UpdateUIPanelPositions()
        AssertMainhand(first, "closing " .. secondName)
        first:Hide()
        nativeUIPanelLayout = nil
    end
    experimentalProfessionsMovement = true
    CheckOpeningOrder("ProfessionsFrame", "PlayerSpellsFrame")
    CheckOpeningOrder("PlayerSpellsFrame", "ProfessionsFrame")
    experimentalProfessionsMovement = false
    GetUIPanel, ProfessionsFrame, PlayerSpellsFrame = oldGetSlot, oldProfessions, oldSpells
    UIPanelWindows.ProfessionsFrame, UIPanelWindows.PlayerSpellsFrame = oldProfessionsRegistration, oldSpellsRegistration
    addon.db.savedMainPositions.ProfessionsFrame, addon.db.savedMainPositions.PlayerSpellsFrame =
        oldProfessionsMain, oldSpellsMain
    addon.db.savedWorkspacePositions.ProfessionsFrame, addon.db.savedWorkspacePositions.PlayerSpellsFrame =
        oldProfessionsWorkspace, oldSpellsWorkspace
    print("PASS: cold Forever Professions and Spellbook first show and peer reflow")
end)()

;(function()
    -- Forever 70938 Mainline UIPanelWindows registers these roots in the
    -- shared panel manager. Exercise a completed native reflow even when a
    -- character cannot open a particular peer via its normal entry point.
    local tracked = {"PlayerSpellsFrame", "ProfessionsFrame", "CollectionsJournal", "CharacterFrame", "PVEFrame",
        "PVPUIFrame", "RaidParentFrame", "EncounterJournal", "GuildControlUI", "ChatConfigFrame"}
    local prior, db = {}, addon.db
    for _, name in ipairs(tracked) do
        prior[name] = {_G[name], UIPanelWindows[name], db.savedMainPositions[name], db.savedWorkspacePositions[name]}
        db.savedMainPositions[name], db.savedWorkspacePositions[name] = nil, nil
    end
    local oldGetSlot, oldExperiment = GetUIPanel, experimentalProfessionsMovement
    experimentalProfessionsMovement = true

    local function OnMainhand(frame)
        return frame:GetLeft() >= metrics.gameLeft and frame:GetRight() <= metrics.gameRight
            and frame:GetBottom() >= metrics.gameBottom and frame:GetTop() <= metrics.gameTop
    end

    local function VerifyPeerReflow(name, peerName, nativeSlot, expectSideBySide)
        local frame = makeMockFrame(name, 600, 540)
        local peer = makeMockFrame(peerName, 540, 500)
        frame:Hide()
        peer:Hide()
        -- Character pushed to center and Collections remaining left were both
        -- observed live. The other peers model only the shared layout pass.
        local slots = {[nativeSlot] = frame}
        local peerSlot = nativeSlot == "left" and "center" or "left"
        GetUIPanel = function(slot) return slots[slot] end
        nativeUIPanelLayout = function()
            local left = 16
            for _, slot in ipairs({"left", "center"}) do
                local root = slots[slot]
                if root then
                    root:ClearAllPoints()
                    root:SetPoint("TOPLEFT", UIParent, "TOPLEFT", left, -120)
                    left = left + root:GetWidth() + 12
                end
            end
        end
        _G[name], _G[peerName] = frame, peer
        UIPanelWindows[name], UIPanelWindows[peerName] = {area = "left"}, {area = "left"}

        -- Start with a visible root in an already-settled default position.
        -- No Offhand record may mask the missing default peer coverage.
        frame:Show()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", metrics.gameLeft + 140, metrics.gameTop - 40)
        if name == "CharacterFrame" then
            -- This flag remains true on the real native root after slot reflow.
            frame:SetUserPlaced(true)
        end
        peer.nativeShow = function()
            slots[peerSlot] = peer
            UpdateUIPanelPositions(peer)
        end
        ShowUIPanel(peer)
        assert(frame:IsShown() and peer:IsShown() and slots[peerSlot] == peer,
            name .. " and " .. peerName .. " must retain the native open transaction")
        local label = name .. " with " .. peerName
        assert(OnMainhand(frame), label .. " must stay on Mainhand through peer open")
        if expectSideBySide then
            assert(OnMainhand(peer) and slots.left:GetRight() <= slots.center:GetLeft(),
                label .. " must fit on Mainhand in native slot order")
        end
        slots[peerSlot] = nil
        peer:Hide()
        UpdateUIPanelPositions()
        assert(OnMainhand(frame), label .. " must stay on Mainhand through peer close")
        assert(frame:IsShown() and not peer:IsShown() and slots[nativeSlot] == frame,
            name .. " must retain its native visibility and slot while its peer closes")
        assert(not db.savedMainPositions[name] and not db.savedWorkspacePositions[name],
            name .. " default placement must not create saved ownership")
        if name == "CharacterFrame" then
            frame:ClearAllPoints()
            frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 40, 80)
            addon.Canvas:RepairDefaultForeverSlots()
            assert(select(4, frame:GetPoint(1)) == 40,
                "a user-placed Character anchor outside the native slot must be preserved")
        end
        frame:Hide()
        nativeUIPanelLayout = nil
    end

    for _, peer in ipairs({"PVEFrame", "PVPUIFrame", "RaidParentFrame", "EncounterJournal", "GuildControlUI", "ChatConfigFrame"}) do
        VerifyPeerReflow("PlayerSpellsFrame", peer, "center")
    end
    VerifyPeerReflow("CollectionsJournal", "ProfessionsFrame", "left", true)
    VerifyPeerReflow("CharacterFrame", "CollectionsJournal", "center", true)

    GetUIPanel, experimentalProfessionsMovement = oldGetSlot, oldExperiment
    for _, name in ipairs(tracked) do
        local state = prior[name]
        _G[name], UIPanelWindows[name], db.savedMainPositions[name], db.savedWorkspacePositions[name] =
            state[1], state[2], state[3], state[4]
    end
    print("PASS: Collections and Character peer reflow, plus six additional Spellbook peers")
end)()

do
    local priorFrame, priorPanel = TradeFrame, UIPanelWindows.TradeFrame
    local main, workspace = addon.db.savedMainPositions, addon.db.savedWorkspacePositions
    local priorMain, priorWorkspace = main.TradeFrame, workspace.TradeFrame
    main.TradeFrame, workspace.TradeFrame = nil, nil
    TradeFrame = makeMockFrame("TradeFrame", 340, 470)
    UIPanelWindows.TradeFrame = {area = "left"}
    TradeFrame:Hide()
    TradeFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -104)
    addon.Canvas.MakePanelDraggable(TradeFrame)
    assert(TradeFrame.scripts.OnShow, "the trade drag handler must retain its normal OnShow entry point")
    TradeFrame:Show()
    flushTimers()
    assert(select(3, TradeFrame:GetPoint(1)) == "TOPLEFT",
        "generic Canvas placement must leave stock TradeFrame positioning to the native transaction observer")

    TradeFrame:Hide()
    main.TradeFrame = {x = metrics.gameLeft + 30, y = metrics.gameTop - 30}
    TradeFrame:Show()
    flushTimers()
    assert(TradeFrame:GetLeft() == main.TradeFrame.x and TradeFrame:GetTop() == main.TradeFrame.y,
        "a saved trade position must still use ordinary Canvas restore")
    TradeFrame:Hide()
    TradeFrame, UIPanelWindows.TradeFrame = priorFrame, priorPanel
    main.TradeFrame, workspace.TradeFrame = priorMain, priorWorkspace
end

-- Professions remains isolated from automatic first-open behavior, while an
-- explicitly moved Offhand instance gains reload and Escape-slot persistence.
experimentalProfessionsMovement = true
local optedInProfessions = makeMockFrame("ProfessionsBookFrame", 700, 800)
optedInProfessions:Hide()
RegisterUIPanel(optedInProfessions)
optedInProfessions:Show()
flushTimers()
assert(optedInProfessions._OffhandExperimentalProfessionsAttached
        and optedInProfessions._OffhandExperimentalProfessionsGrip,
    "opted-in Professions must receive its isolated Blizzard-template title grip after native opening")
assert(optedInProfessions._OffhandExperimentalProfessionsGrip.template == "PanelDragBarTemplate"
        and optedInProfessions._OffhandExperimentalProfessionsMotionStatus == "active",
    "experimental Professions movement must use the guarded Blizzard title template")
assert(not optedInProfessions.mouse,
    "the title grip must not enable mouse input across the Professions panel body")
local professionsMotionDiag = addon.Canvas:GetExperimentalProfessionsMotionDiagnostics()
assert(professionsMotionDiag:find("Enabled=1", 1, true)
        and professionsMotionDiag:find("ProfessionsBookFrame:active/protected=0", 1, true),
    "panel motion diagnostics must expose the active policy without changing the frame")
assert(not optedInProfessions._OffhandMovable,
    "experimental Professions must not enter the generic panel lifecycle")
assert(not (addon.db.openWorkspacePanels
        and addon.db.openWorkspacePanels.ProfessionsBookFrame),
    "experimental Professions must not acquire automatic-open state")
local initialProfessionsPoint = optedInProfessions.points[#optedInProfessions.points]
assert(initialProfessionsPoint and initialProfessionsPoint[1] == "TOPLEFT"
        and initialProfessionsPoint[4] == 2370
        and initialProfessionsPoint[5] == 1126,
    "first opted-in Professions opening must center the reachable title on Mainhand")
assert(not addon.db.savedWorkspacePositions.ProfessionsBookFrame
        and not addon.db.savedMainPositions.ProfessionsBookFrame,
    "automatic first-open centering must not create persistence ownership")

-- A Professions root can become visible and restore its saved Offhand anchor
-- while native Gamepad still owns its control tree. The guarded attachment is
-- correctly refused then, but returning to keyboard UI must retry the missing
-- grip without requiring the user to close or reopen the panel.
local retryProfessions = makeMockFrame("ProfessionsRetryFrame", 700, 800)
_G.ProfessionsRetryFrame = retryProfessions
retryProfessions:Hide()
UIPanelWindows.ProfessionsRetryFrame = { area = "left", pushable = 0 }
nativeGamepad = true
retryProfessions:Show()
addon.Canvas:QueueExperimentalForeverProfessionsMovement(retryProfessions,
    "ProfessionsRetryFrame")
flushTimers()
assert(not retryProfessions._OffhandExperimentalProfessionsAttached,
    "native Gamepad must defer the Professions title grip")
nativeGamepad = false
addon.Canvas:EnableExperimentalForeverProfessionsMovement()
flushTimers()
assert(retryProfessions._OffhandExperimentalProfessionsAttached
        and retryProfessions._OffhandExperimentalProfessionsMotionStatus == "active",
    "keyboard UI settlement must retry a missing grip on a visible Professions panel")
retryProfessions:Hide()

optedInProfessions:ClearAllPoints()
optedInProfessions:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 180, 1500)
local professionsGrip = optedInProfessions._OffhandExperimentalProfessionsGrip
professionsGrip.scripts.OnDragStart(professionsGrip)
professionsGrip.scripts.OnDragStop(professionsGrip)
assert(optedInProfessions.startMovingCalls == 1 and optedInProfessions.stopMovingCalls >= 1,
    "the Blizzard title template must initiate movement before Offhand persists the completed drag")
assert(addon.db.savedWorkspacePositions.ProfessionsBookFrame,
    "experimental Professions dragging must save an explicit workspace position")
assert(addon.db.openWorkspacePanels.ProfessionsBookFrame,
    "saving an experimental Professions position on Offhand must enable reload persistence")

local activeLeftPanel = optedInProfessions
local professionsPanelEvictions = 0
GetUIPanel = function(area)
    if area == "left" then return activeLeftPanel end
end
HideUIPanel = function(frame)
    professionsPanelEvictions = professionsPanelEvictions + 1
    if activeLeftPanel == frame then activeLeftPanel = nil end
    frame:Hide()
end

-- Timer and watcher settlement must not fight Blizzard's active drag. This
-- reproduces the visible half-second snapback that made Professions jerky.
professionsGrip.scripts.OnDragStart(professionsGrip)
optedInProfessions:ClearAllPoints()
optedInProfessions:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 420, 1420)
flushTimers()
flushTimers()
local activeDragPoint = optedInProfessions.points[#optedInProfessions.points]
assert(activeDragPoint and activeDragPoint[4] == 420 and activeDragPoint[5] == 1420
        and activeLeftPanel == optedInProfessions and professionsPanelEvictions == 0,
    "Professions settlement timers and watcher must not restore or evict during an active drag")
professionsGrip.scripts.OnDragStop(professionsGrip)
flushTimers()
assert(activeLeftPanel == optedInProfessions and professionsPanelEvictions == 0
        and optedInProfessions:IsShown(),
    "a completed Offhand Professions drag must not cycle the native UIPanel slot")
flushTimers()
assert(professionsPanelEvictions == 0 and optedInProfessions:IsShown(),
    "Professions watcher settlement must not attempt native slot eviction")

optedInProfessions:ClearAllPoints()
optedInProfessions:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 2100, 1100)
optedInProfessions:Hide()
activeLeftPanel = optedInProfessions
optedInProfessions:Show()
assert(addon.Canvas.IsFrameOnWorkspace(optedInProfessions),
    "a later manual Professions opening must restore its saved position immediately without waiting for timers")
assert(activeLeftPanel == optedInProfessions and professionsPanelEvictions == 0
        and optedInProfessions:IsShown(),
    "a reopened Offhand Professions panel must leave native slot ownership untouched")
-- Simulate Blizzard's native UpdateUIPanelPositions attempting to re-anchor to spanned TOPLEFT
optedInProfessions:ClearAllPoints()
optedInProfessions:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, -104)
assert(addon.Canvas.IsFrameOnWorkspace(optedInProfessions),
    "Blizzard UIPanel anchor resets on Professions must be caught synchronously without jumping to top-left")
flushTimers()
assert(addon.Canvas.IsFrameOnWorkspace(optedInProfessions)
        and professionsPanelEvictions == 0,
    "a later manual Professions opening must restore its saved position after settling")

-- Forever closes active UIPanels through HideUIPanel immediately before the
-- same Escape transaction toggles its Game Menu. Reopen only that paired hide;
-- an explicit X/close with no ToggleGameMenu must remain closed.
activeLeftPanel = optedInProfessions
HideUIPanel(optedInProfessions)
addon.Canvas:ObserveForeverProfessionsPanelHide(optedInProfessions)
ToggleGameMenu()
flushTimers()
assert(optedInProfessions:IsShown()
        and addon.Canvas.IsFrameOnWorkspace(optedInProfessions)
        and addon.db.openWorkspacePanels.ProfessionsBookFrame,
    "Escape must restore an explicitly open Offhand Professions book and its saved anchor")

HideUIPanel(optedInProfessions)
addon.Canvas:ObserveForeverProfessionsPanelHide(optedInProfessions)
flushTimers()
assert(not optedInProfessions:IsShown()
        and addon.Canvas._foreverProfessionsEscapePending == nil
        and not addon.db.openWorkspacePanels.ProfessionsBookFrame,
    "an unpaired native Professions close must remain closed instead of auto-reopening")

-- The dedicated crafting Escape handler runs before the generic panel-close
-- transaction. Closing and re-showing the frame would end the recipe session.
do
    local previousFrame, previousMixin, previousStack = ProfessionsFrame, ProfessionsMixin, debugstack
    local closed = 0
    local function nativeClose() closed = closed + 1 end
    local source = "Blizzard_Professions/Blizzard_ProfessionsRegistration.lua"
    debugstack = function() return source end
    ProfessionsMixin = { CheckConfirmClose = nativeClose }
    local craft = makeMockFrame("ProfessionsFrame", 700, 800)
    ProfessionsFrame = craft
    craft.CheckConfirmClose = nativeClose
    craft.CraftingPage = makeMockFrame("CraftingPage", 200, 200)
    craft.CraftingPage:Show()
    craft:Show()
    craft:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 180, 1500)
    addon.db.savedWorkspacePositions.ProfessionsFrame = {x=180, y=1500}
    addon.Canvas:QueueExperimentalForeverProfessionsMovement(craft)
    GameMenuFrame:Hide()
    craft:CheckConfirmClose()
    assert(closed == 0 and GameMenuFrame:IsShown(), "crafting Escape must open the menu without closing the session")
    GameMenuFrame:Hide()
    source = "CloseButton"
    craft:CheckConfirmClose()
    assert(closed == 1 and not GameMenuFrame:IsShown(), "explicit crafting close must reach Blizzard")
    source = "Blizzard_Professions/Blizzard_ProfessionsRegistration.lua"
    craft.CraftingPage:Hide()
    craft:CheckConfirmClose()
    assert(closed == 2, "other tabs must retain their native close confirmations")
    craft.CraftingPage:Show()
    craft:ClearAllPoints()
    craft:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 2400, 1000)
    craft:CheckConfirmClose()
    assert(closed == 3 and not GameMenuFrame:IsShown(), "a stale saved anchor must not intercept Mainhand Escape")
    experimentalProfessionsMovement = false
    addon.Canvas:DisableExperimentalForeverProfessionsMovement()
    assert(craft.CheckConfirmClose == nativeClose, "disabling movement must release the native method")
    ProfessionsFrame, ProfessionsMixin, debugstack = previousFrame, previousMixin, previousStack
end
assert(not addon.db.savedWorkspacePositions.ProfessionsBookFrame,
    "disabling experimental Professions movement must clear its saved position")
assert(not optedInProfessions._OffhandExperimentalProfessionsGrip:IsShown()
        and not optedInProfessions._OffhandExperimentalProfessionsGrip.mouse
        and not optedInProfessions._OffhandExperimentalProfessionsGrip.stateDrivers.visibility,
    "disabling experimental Professions movement must deactivate its drag surface")
print("PASS: experimental Forever Professions movement is isolated and reversible")

-- Horizontal layouts also need explicit coverage when the workspace is to the
-- right of Mainhand. Emulate the live client behavior where clearing
-- userPlaced synchronously restores the frame to Mainhand center.
for key in pairs(metrics) do metrics[key] = nil end
metrics.isSpanned = true
metrics.screenWidth, metrics.screenHeight = 4000, 1440
metrics.physicalWidth, metrics.physicalHeight = 4000, 1440
metrics.gameLeft, metrics.gameBottom, metrics.gameRight, metrics.gameTop = 0, 0, 2560, 1440
metrics.gameWidth, metrics.gameHeight = 2560, 1440
metrics.workspaceLeft, metrics.workspaceBottom = 2560, 0
metrics.workspaceRight, metrics.workspaceTop = 4000, 1440
metrics.workspaceWidth, metrics.workspaceHeight = 1440, 1440

local rightWorkspaceFrame = makeMockFrame("RightWorkspaceFrame", 500, 400)
rightWorkspaceFrame.SetUserPlaced = function(self, value)
    self.setUserPlacedFalseCalls = (self.setUserPlacedFalseCalls or 0) + (value == false and 1 or 0)
    if value == false then
        self:ClearAllPoints()
        self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 1280, 720)
    end
end
rightWorkspaceFrame:ClearAllPoints()
rightWorkspaceFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 2850, 1100)
addon.Canvas.OnPanelDragStop(rightWorkspaceFrame)
local rightSaved = addon.db.savedWorkspacePositions.RightWorkspaceFrame
assert(rightSaved and rightSaved.canvasLeft == 2560,
    "Forever must save right-workspace drag coordinates against the workspace rectangle")
assert((rightWorkspaceFrame.setUserPlacedFalseCalls or 0) == 0
        and addon.Canvas.IsFrameOnWorkspace(rightWorkspaceFrame),
    "a Forever panel dropped on the right workspace must not snap back to Mainhand")
rightWorkspaceFrame:ClearAllPoints()
rightWorkspaceFrame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 1280, 720)
addon.Canvas.RestoreWorkspacePosition(rightWorkspaceFrame)
assert(addon.Canvas.IsFrameOnWorkspace(rightWorkspaceFrame),
    "Forever reload restoration must return a saved frame to the right workspace")

for key in pairs(metrics) do metrics[key] = nil end
for key, value in pairs(originalMetrics) do metrics[key] = value end
print("PASS: Forever horizontal left/right workspace drops survive native userPlaced resets")

-- Forever Cooldown Viewer systems are Blizzard Edit Mode-managed even though
-- they are not protected frames. The generic rescue scanner must never move,
-- hook or make them movable; doing so taints aura tables used by Blizzard.
local cooldownViewer = makeMockFrame("EssentialCooldownViewer", 420, 90)
cooldownViewer.isManagedFrame = true
cooldownViewer.Selection = {}
cooldownViewer.system = 20
cooldownViewer:ClearAllPoints()
cooldownViewer:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 2100, -40)
table.insert(UIParent.children, cooldownViewer)
local cooldownPointCount = #cooldownViewer.points
addon.Canvas:TryMakeFrameDraggable(cooldownViewer)
flushTimers()
assert(not cooldownViewer._OffhandMovable and not cooldownViewer.movable,
    "Forever must not make Cooldown Viewer systems movable")
assert(#cooldownViewer.points == cooldownPointCount
        and cooldownViewer.points[#cooldownViewer.points][1] == "TOPLEFT",
    "Forever void rescue must not reanchor Cooldown Viewer systems")
assert(next(cooldownViewer.scripts) == nil,
    "Forever must not attach scripts to Cooldown Viewer systems")
print("PASS: Forever leaves Blizzard Cooldown Viewer systems entirely native")

-- ============================================================================
-- TEST 8: Game View Monitor Drag Clamping
-- ============================================================================
-- If user drags ExampleAddonWindow on the main game monitor, it must never exceed gameTop - height
ExampleAddonWindow:ClearAllPoints()
ExampleAddonWindow:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 2000, 2000) -- Attempt to place in void
addon.Canvas.OnPanelDragStop(ExampleAddonWindow)

local clampedTop = ExampleAddonWindow:GetTop()
assert(clampedTop <= metrics.gameTop, string.format("Clamped frame top (%s) must never exceed gameTop (%s)", tostring(clampedTop), tostring(metrics.gameTop)))
print(string.format("PASS: Game View drag clamping enforces top <= gameTop (%s <= %s)", tostring(clampedTop), tostring(metrics.gameTop)))

-- ============================================================================
-- TEST 9: Blizzard EditModeUtil remains untouched
-- ============================================================================
StanceBar = makeMockFrame("StanceBar", 120, 30)
StanceBar.IsInDefaultPosition = function() return true end
StanceBar.IsInitialized = function() return true end
StanceBar:ClearAllPoints() -- GetPoint(1) returns nil (as occurs during stance transitions)

local nativeBottomHeight = function() return 37 end
EditModeUtil = { GetBottomActionBarHeight = nativeBottomHeight }
addon.HUD:HookFrames()

local ok, height = pcall(function() return EditModeUtil:GetBottomActionBarHeight() end)
assert(ok and height == 37, "Blizzard EditModeUtil behavior must remain intact")
assert(EditModeUtil.GetBottomActionBarHeight == nativeBottomHeight,
    "Offhand must not replace EditModeUtil:GetBottomActionBarHeight")
print("PASS: Blizzard EditModeUtil remains untouched")

-- ============================================================================
-- TEST 10: Bad-self intrinsic widgets in UIParent:GetChildren()
-- ============================================================================
local badSelfWidget = {
    GetName = function(self) error("calling '?' on bad self (Usage: local name = self:GetName())") end,
    IsShown = function(self) return true end,
    IsForbidden = function(self) return false end,
    IsProtected = function(self) return false end,
}
table.insert(UIParent.children, badSelfWidget)

-- Flush timers which invokes RedirectExternalPopups() over UIParent.children
flushTimers()
print("PASS: Bad self intrinsic widgets in UIParent:GetChildren() safely handled without error")

-- ============================================================================
-- TEST 10b: UIParent:GetChildren() failing outright (too many direct children)
-- ============================================================================
do
    local nativeGetChildren = UIParent.GetChildren
    local nativePosition = addon.HUD.PositionMainhandTransientFrames
    local asked, positioned = 0, 0
    UIParent.GetChildren = function()
        asked = asked + 1
        error("stack overflow")
    end
    addon.HUD.PositionMainhandTransientFrames = function(...)
        positioned = positioned + 1
        return nativePosition(...)
    end
    local nativeCount = UIParent.GetNumChildren
    UIParent.GetNumChildren = function() return 8000 end
    addon.HUD.popupTicker.callback()
    assert(asked == 0 and positioned > 0, "high child count must bypass bulk enumeration")
    positioned = 0
    UIParent.GetNumChildren = nativeCount
    local okTick, tickError = pcall(addon.HUD.popupTicker.callback)
    UIParent.GetChildren = nativeGetChildren
    addon.HUD.PositionMainhandTransientFrames = nativePosition
    assert(asked == 1, "the popup rescue pass must have reached the UIParent child scan")
    assert(okTick, "a failing UIParent:GetChildren() must not abort the maintenance ticker: " .. tostring(tickError))
    assert(positioned == 1, "transient placement must still run after a failed child scan")
end
print("PASS: A failing UIParent:GetChildren() skips the child scan without aborting later passes")

-- ============================================================================
-- TEST 11: Retail Edit Mode and Action Bar Isolation
-- ============================================================================
addon.isRetail = true
addon.isForever = false

local retailActionBar = makeMockFrame("MainActionBar", 500, 45)
retailActionBar.IsInDefaultPosition = function() return true end
retailActionBar.isManagedFrame = false
local originalRetailSetPoint = retailActionBar.SetPoint
local retailMenuBar = makeMockFrame("MainMenuBar", 500, 45)
local originalRetailMenuBarSetPoint = retailMenuBar.SetPoint
local retailMultiBarBottomLeft = makeMockFrame("MultiBarBottomLeft", 500, 45)
local originalRetailMultiBarSetPoint = retailMultiBarBottomLeft.SetPoint
local retailStatusTrackingBarManager = makeMockFrame("StatusTrackingBarManager", 500, 20)
local originalRetailStatusBarSetPoint = retailStatusTrackingBarManager.SetPoint

_G.MainActionBar = retailActionBar
_G.MainMenuBar = retailMenuBar
_G.MultiBarBottomLeft = retailMultiBarBottomLeft
_G.StatusTrackingBarManager = retailStatusTrackingBarManager

local retailPanelWrites = UIParent.attributeWrites or 0
addon.HUD:HookFrames()
addon.HUD:AlignHUDFrames(metrics)

assert((UIParent.attributeWrites or 0) == retailPanelWrites,
    "Retail must not write legacy UIParent panel-layout attributes")
assert(retailActionBar.SetPoint == originalRetailSetPoint,
    "Retail must not install a SetPoint repair hook on MainActionBar")
assert(#retailActionBar.points == 0,
    "Retail must not directly anchor MainActionBar")
assert(retailMenuBar.SetPoint == originalRetailMenuBarSetPoint,
    "Retail must not install a SetPoint repair hook on MainMenuBar")
assert(#retailMenuBar.points == 0,
    "Retail must not directly anchor MainMenuBar")
assert(retailMultiBarBottomLeft.SetPoint == originalRetailMultiBarSetPoint,
    "Retail must not install a SetPoint repair hook on MultiBarBottomLeft")
assert(#retailMultiBarBottomLeft.points == 0,
    "Retail must not directly anchor MultiBarBottomLeft")
assert(retailStatusTrackingBarManager.SetPoint == originalRetailStatusBarSetPoint,
    "Retail must not install a SetPoint repair hook on StatusTrackingBarManager")
assert(#retailStatusTrackingBarManager.points == 0,
    "Retail must not directly anchor StatusTrackingBarManager")

-- Canvas draggable verification on Retail
addon.Canvas:TryMakeFrameDraggable(retailActionBar)
assert(not retailActionBar._OffhandMovable and not retailActionBar.movable,
    "Retail Edit Mode MainActionBar must never be made draggable by Offhand Canvas")

local retailEditModeManager = makeMockFrame("EditModeManagerFrame", 600, 60)
addon.Canvas:TryMakeFrameDraggable(retailEditModeManager)
assert(not retailEditModeManager._OffhandMovable and not retailEditModeManager.movable,
    "Retail EditModeManagerFrame must never be made draggable by Offhand Canvas")

print("PASS: Retail Edit Mode action bars and managers remain strictly untouched")

print("\nALL PARTY FRAMES, EDIT MODE, AND VOID RESCUE TESTS PASSED!")

local popupScanners = 0
local editModeRecoveryScanners = 0
for _, ticker in ipairs(tickers) do
    if ticker.interval == 2 and not ticker.cancelled then popupScanners = popupScanners + 1 end
    if ticker.interval == 0.25 and not ticker.cancelled then
        editModeRecoveryScanners = editModeRecoveryScanners + 1
    end
end
assert(popupScanners == 1, "Repeated HUD setup installed duplicate popup scanners")
assert(editModeRecoveryScanners == 1,
    "Repeated HUD setup installed duplicate Edit Mode recovery scanners")

-- A full-height seam guide deliberately extends above the game viewport.
local guide = makeMockFrame("OffhandSeamGuideLine", 4, 2560)
table.insert(UIParent.children, guide)
guide:SetPoint("TOPLEFT", UIParent, "TOPLEFT", metrics.deckWidth - 2, 0)
guide:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", metrics.deckWidth - 2, 0)
local guidePoints = #guide.points
for i = 1, 3 do flushTimers() end
assert(#guide.points == guidePoints and guide.points[1][1] == "TOPLEFT",
    "Popup recovery must preserve the seam guide's full-height anchors")

-- Diagnostic timing must preserve the established maintenance order/cadence.
assert(addon.HUD.PerformanceMaintenanceVersion==1 and addon.HUD.popupTicker.interval==2)
local phaseOrder={}
addon.PerformanceMaintenanceProbe={Run=function(_,name,fn,receiver)
    phaseOrder[#phaseOrder+1]=name
    fn(receiver)
end}
addon.HUD.popupTicker.callback()
addon.PerformanceMaintenanceProbe=nil
assert(table.concat(phaseOrder,',')==
    'popup-rescue,transient-discovery,transient-placement,editmode-hooks,editmode-recovery,party-recovery',
    'phase timing must execute the same six operations once in their original order')

-- A successful wizard/repair transaction needs reload, not another repair
-- based on stale protected preview bounds from the previous native layout.
do
    local hides = 0
    local oldHide = addon.HideForeverPartyFrameRecoveryPrompt
    addon.HideForeverPartyFrameRecoveryPrompt = function() hides = hides + 1 end
    addon.HUD.foreverPartyFrameOutsideDisplays = 'PlayerFrame'
    addon.HUD.foreverProtectedHUDDetectedInEditMode = true
    addon.HUD.foreverPartyFrameRecoveryPromptShown = true
    addon.HUD:CompleteProtectedHUDLayoutRecovery()
    assert(hides == 1 and addon.HUD.protectedHUDReloadPending
        and not addon.HUD.foreverPartyFrameOutsideDisplays
        and not addon.HUD.foreverProtectedHUDDetectedInEditMode
        and not addon.HUD.foreverPartyFrameRecoveryPromptShown,
        'successful layout creation must hide and clear the old repair prompt')
    local oldMetrics = addon.Viewport.GetMetrics
    addon.Viewport.GetMetrics = function() error('must not inspect stale bounds while reload is pending') end
    addon.HUD:UpdateForeverPartyFrameRecovery()
    addon.Viewport.GetMetrics = oldMetrics
    addon.HideForeverPartyFrameRecoveryPrompt = oldHide
    addon.HUD.protectedHUDReloadPending = nil
end


-- Retail Contacts must ignore both immediate and queued social repair while a
-- hardware drag is active, then retain its exact Mainhand drop and native root.
;(function()
    local oldForever,oldRetail=addon.isForever,addon.isRetail
    addon.isForever,addon.isRetail=false,true
    addon.db.enabled,addon.db.independentWorkspacePanels=true,true
    local root=makeMockFrame('FriendsFrame',430,500)
    root.TitleContainer=makeMockFrame('FriendsFrameTitleContainer',360,24)
    local registration={area='left',pushable=1}
    UIPanelWindows.FriendsFrame=registration
    root:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',200,1500)
    addon.Canvas:TryMakeFrameDraggable(root)
    addon.Canvas.OnPanelDragStop(root)
    addon.Canvas:RepairShownSocialCommunityPanels()
    root.TitleContainer:GetScript('OnDragStart')(root.TitleContainer)
    root:ClearAllPoints()
    root:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',1900,1100)
    addon.Canvas:RepairShownSocialCommunityPanels()
    flushTimers()
    assert(root:GetLeft()==1900 and root:GetTop()==1100,
        'social repair must not overwrite an active Contacts drag')
    root.TitleContainer:GetScript('OnDragStop')(root.TitleContainer)
    flushTimers();flushTimers()
    assert(not addon.db.savedWorkspacePositions.FriendsFrame
        and addon.db.savedMainPositions.FriendsFrame.x==1900
        and addon.db.savedMainPositions.FriendsFrame.y==1100,
        'Contacts must persist the requested Mainhand drop')
    assert(UIPanelWindows.FriendsFrame==registration and root:GetLeft()==1900 and root:GetTop()==1100,
        'Contacts movement must preserve native registration and the drop anchor')
    root:Hide()
    addon.isForever,addon.isRetail=oldForever,oldRetail
end)()

-- Cold Retail reload must load both absent standalone owners and restore both
-- menus without making them replace one another in the native left-panel slot.
;(function()
    local oldForever,oldRetail,oldAddons,oldShow=addon.isForever,addon.isRetail,C_AddOns,ShowUIPanel
    addon.isForever,addon.isRetail=false,true
    addon.db.enabled,addon.db.independentWorkspacePanels=true,true
    addon.db.persistentWorkspacePanels,addon.db.restoreWorkspaceOnReload=true,true
    local requested={}
    PlayerSpellsFrame,ProfessionsBookFrame=nil,nil
    addon.db.workspacePanelLoadAddons.PlayerSpellsFrame=nil
    addon.db.workspacePanelLoadAddons.ProfessionsBookFrame=nil
    addon.Canvas.panelLoadRequests.PlayerSpellsFrame=nil
    addon.Canvas.panelLoadRequests.ProfessionsBookFrame=nil
    C_AddOns={IsAddOnLoaded=function(name) return requested[name]~=nil end,
        LoadAddOn=function(owner)
            requested[owner]=(requested[owner] or 0)+1
            local name=owner=='Blizzard_PlayerSpells' and 'PlayerSpellsFrame' or 'ProfessionsBookFrame'
            local root=makeMockFrame(name,550,525)
            root.TitleContainer=makeMockFrame(name..'TitleContainer',500,24)
            root:Hide()
            UIPanelWindows[name]={area='left',pushable=0}
            return true
        end}
    ShowUIPanel=function() error('independent workspace reload must not replace a native slot peer') end
    for _,name in ipairs({'PlayerSpellsFrame','ProfessionsBookFrame'}) do
        addon.db.savedWorkspacePositions[name]={x=200,y=1500}
        addon.db.openWorkspacePanels[name]=true
        assert(addon.Canvas:RequestPersistentPanelLoad(name,.1),'Retail standalone owner load was rejected')
    end
    assert(not addon.Canvas:RequestPersistentPanelLoad('ProfessionsFrame',.1),
        'Retail crafting must never be synthetically reopened')
    for i=1,6 do flushTimers() end
    assert(requested.Blizzard_PlayerSpells==1 and requested.Blizzard_ProfessionsBook==1,
        'Retail must request the correct standalone owners exactly once')
    assert(PlayerSpellsFrame:IsShown() and ProfessionsBookFrame:IsShown()
        and addon.Canvas.IsFrameOnWorkspace(PlayerSpellsFrame)
        and addon.Canvas.IsFrameOnWorkspace(ProfessionsBookFrame),
        'both Retail standalone menus must remain open on their saved workspace')
    PlayerSpellsFrame:Hide();ProfessionsBookFrame:Hide()
    addon.isForever,addon.isRetail,C_AddOns,ShowUIPanel=oldForever,oldRetail,oldAddons,oldShow
end)()
print('PASS: Retail Contacts drag ownership and cold standalone panel restoration')

-- PlayerSpells reload must select the saved semantic tab before native OnShow
-- defaults to Talents. Wide tabs must fit the portrait workspace, and smaller
-- tabs must recover the original scale without overwriting the saved anchor.
;(function()
    local oldRetail, oldForever, oldRoot = addon.isRetail, addon.isForever, PlayerSpellsFrame
    addon.isRetail, addon.isForever = true, false
    local root = makeMockFrame('PlayerSpellsFrame', 1060, 1150)
    PlayerSpellsFrame = root
    root.TitleContainer = makeMockFrame('PlayerSpellsTestTitle', 1000, 24)
    root.spellBookTabID, root.talentTabID, root.specTabID = 31, 12, 48
    function root:GetTab() return self.tab end
    function root:IsTabAvailable(tab) return tab ~= self.unavailable end
    function root:SetTab(tab)
        self.tab = tab
        self:SetWidth(tab == self.spellBookTabID and 1060 or 2120)
        local changed = self:GetScript('OnSizeChanged')
        if changed then changed(self) end
    end
    root:SetScript('OnShow', function(self)
        if not self.tab then self:SetTab(self.talentTabID) end
    end)
    UIPanelWindows.PlayerSpellsFrame = { area = 'left', pushable = 0 }
    local registration = UIPanelWindows.PlayerSpellsFrame
    local position = {x = 190, y = 2450}
    addon.db.savedWorkspacePositions.PlayerSpellsFrame = position
    addon.db.savedMainPositions.PlayerSpellsFrame = nil
    addon.db.openWorkspacePanels.PlayerSpellsFrame = true
    addon.db.workspacePlayerSpellsTab = 'spellbook'
    root:Hide()
    addon.Canvas:TryMakeFrameDraggable(root)
    addon.Canvas:QueuePersistentPanelRestore(root, 'PlayerSpellsFrame', .1)
    for i = 1, 5 do flushTimers() end
    assert(root:IsShown() and root:GetTab() == 31 and root:GetScale() == 1,
        'reload must resolve the saved spellbook to current tab IDs before Show')
    assert(root:GetLeft() == 190 and root:GetTop() == 2450,
        'spellbook reload must preserve its original workspace anchor')
    root:SetTab(root.talentTabID)
    flushTimers(); flushTimers()
    assert(addon.db.workspacePlayerSpellsTab == 'talents', 'native tab choices must be captured')
    assert(math.abs(root:GetWidth() * root:GetScale() - 1416) < .001,
        'Talents must fit inside the portrait workspace including margins')
    assert(root:GetLeft() * root:GetScale() >= 12
        and root:GetRight() * root:GetScale() <= 1428.001,
        'scaled Talents must remain within the workspace edges')
    assert(UIPanelWindows.PlayerSpellsFrame == registration
        and addon.db.savedWorkspacePositions.PlayerSpellsFrame == position,
        'tab fitting must retain native registration and the unmodified saved anchor')
    root:Hide(); root.tab = nil
    addon.Canvas:QueuePersistentPanelRestore(root, 'PlayerSpellsFrame', .1)
    for i = 1, 5 do flushTimers() end
    assert(root:GetTab() == 12 and root:GetScale() < 1,
        'an intentionally selected Talents tab must also survive reload')
    root:SetTab(root.spellBookTabID)
    flushTimers(); flushTimers()
    assert(root:GetScale() == 1 and root:GetLeft() == 190 and root:GetTop() == 2450,
        'returning to Spellbook must restore original scale and anchor')
    combatLocked = true
    root:SetTab(root.talentTabID); flushTimers()
    assert(root:GetScale() == 1, 'workspace fitting must defer all scale writes in combat')
    combatLocked = false
    addon.Canvas:RestoreWorkspacePosition(root)
    assert(root:GetScale() < 1, 'out-of-combat repair must fit the wide tab')
    root:SetScale(.8)
    addon.CanvasPersistence.FitPlayerSpellsToWorkspace(root, metrics, false)
    assert(root:GetScale() == .8, 'scale relinquishment must preserve another owner')
    root:Hide(); root.tab = nil
    addon.db.workspacePlayerSpellsTab = 'spellbook'; root.unavailable = 31
    assert(not addon.CanvasPersistence.RestorePlayerSpellsTab(root) and root.tab == nil,
        'an unavailable saved tab must yield to Blizzard')
    addon.db.workspacePlayerSpellsTab = 'unknown'
    assert(not addon.CanvasPersistence.RestorePlayerSpellsTab(root), 'unknown snapshots must be ignored')
    addon.db.workspacePlayerSpellsTab = nil
    addon.isRetail, addon.isForever, PlayerSpellsFrame = oldRetail, oldForever, oldRoot
end)()
print('PASS: PlayerSpells semantic tab reload and reversible portrait workspace fit')

-- Retail FriendsListFrame is a native all-points content child, not a second
-- Social window. Social maintenance must never split it away from Contacts.
;(function()
    local oldForever,oldRetail,oldFriends,oldList=addon.isForever,addon.isRetail,FriendsFrame,FriendsListFrame
    addon.isForever,addon.isRetail=false,true
    local root=makeMockFrame('FriendsFrame',430,500)
    FriendsFrame=root
    root.TitleContainer=makeMockFrame('FriendsFrameTitleContainer',360,24)
    root:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',1900,1100)
    UIPanelWindows.FriendsFrame={area='left',pushable=1}
    addon.db.savedWorkspacePositions.FriendsFrame=nil
    addon.db.savedMainPositions.FriendsFrame={point='TOPLEFT',x=1900,y=1100}
    local list=makeMockFrame('FriendsListFrame',430,500)
    FriendsListFrame=list
    list.parent=root
    list.GetParent=function() return root end
    list:SetPoint('TOPLEFT',root,'TOPLEFT',0,0)
    list:SetPoint('BOTTOMRIGHT',root,'BOTTOMRIGHT',0,0)
    local points=list.points
    local writes=list.setPointCalls
    -- Recreate a historical child snapshot; it must not become position authority.
    addon.db.savedMainPositions.FriendsListFrame={x=1450,y=520}
    addon.Canvas:TryMakeFrameDraggable(root)
    addon.Canvas:TryMakeFrameDraggable(list)
    addon.Canvas:RepairShownSocialCommunityPanels()
    addon.Canvas.RestoreWorkspacePosition(list)
    addon.Canvas._syncExplicitPanelToggle(list)
    assert(not addon.Canvas:QueuePersistentPanelRestore(list,'FriendsListFrame'),
        'content snapshots must never enqueue an independent restore')
    assert(not addon.Canvas:PlacePanelOnMainhand(list,metrics,nil,false,true),
        'Mainhand recovery must not detach native Contacts content')
    root.TitleContainer:GetScript('OnDragStart')(root.TitleContainer)
    root:ClearAllPoints();root:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',2100,1200)
    addon.Canvas:RepairShownSocialCommunityPanels()
    root.TitleContainer:GetScript('OnDragStop')(root.TitleContainer)
    for i=1,4 do flushTimers() end
    assert(list.points==points and list.setPointCalls==writes and not list._OffhandMovable,
        'Contacts child anchors and drag ownership must remain native')
    assert(root:GetLeft()==2100 and root:GetTop()==1200,
        'only the Contacts root should move to the new drop')
    root:Hide();list:Hide()
    addon.db.savedMainPositions.FriendsListFrame=nil
    addon.isForever,addon.isRetail,FriendsFrame,FriendsListFrame=oldForever,oldRetail,oldFriends,oldList
end)()
print('PASS: Retail Contacts content remains attached to its native outer window')

-- Exercise the initial OnShow path, where no saved position exists yet.
;(function()
    assert(loadfile('Core/WorkspaceRegions.lua'))('Offhand',addon)
    assert(loadfile('Core/WorkspaceRouting.lua'))('Offhand',addon)
    addon.isForever,addon.isRetail=false,true
    metrics.workspaceRegions={{id='left',x=0,y=0,width=1440,height=2560},{id='right',x=4000,y=0,width=1920,height=1440}}
    metrics.primaryWorkspaceRegion='left';metrics.topologySchema=2;metrics.isSpanned=true
    addon.db.enabled=true;addon.db.workspacePanelRoutes={achievements='right'}
    addon.db.savedWorkspacePositions.AchievementFrame=nil;addon.db.savedMainPositions.AchievementFrame=nil
    local root=makeMockFrame('AchievementFrame',400,600);AchievementFrame=root
    UIPanelWindows.AchievementFrame={area='left',pushable=1}
    addon.Canvas:TryMakeFrameDraggable(root)
    root:Hide();root:Show();flushTimers();flushTimers()
    local record=addon.db.savedWorkspacePositions.AchievementFrame
    assert(record and record.autoRoute=='achievements' and record.regionId=='right','Initial native OnShow skipped an unsaved routing rule')
    assert(root:GetLeft()>=4012,'Deferred native show stack lost the routed anchor')
    root:Hide()
end)()
print('PASS: initial native OnShow routes an unsaved panel after the native show stack')

-- Collections must retain its native registration, like the standalone spellbook.
;(function()
    metrics.workspaceRegions={{id='left',x=0,y=644,width=365,height=457}}
    metrics.primaryWorkspaceRegion='left';metrics.topologySchema=2;metrics.isSpanned=true
    addon.db.workspacePanelRoutes={collections='left'}
    addon.db.savedWorkspacePositions.CollectionsJournal={x=12,y=1089,regionId='left',regionX=.02,regionY=.98,autoRoute='collections',routeTarget='left'}
    addon.db.savedMainPositions.CollectionsJournal=nil
    local root=makeMockFrame('CollectionsJournal',703,606);CollectionsJournal=root
    root.IsProtected=function()return true end
    local registration={area='left',pushable=1};UIPanelWindows.CollectionsJournal=registration
    addon.Canvas:TryMakeFrameDraggable(root)
    assert(UIPanelWindows.CollectionsJournal==registration,'Collections lost native registration before its guarded restore')
    root:Hide();root:Show();flushTimers();flushTimers()
    assert(root:GetLeft()>=metrics.gameLeft+12,'Oversized protected Collections failed Mainhand recovery')
    assert(root:GetScale()==1 and addon.db.savedWorkspacePositions.CollectionsJournal.regionId=='left','Collections recovery changed native scale or destination intent')
    root:ClearAllPoints();root:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',16,985)
    flushTimers();flushTimers()
    assert(root:GetLeft()>=metrics.gameLeft+12,'Late native Collections anchor reset defeated recovery')
    assert(UIPanelWindows.CollectionsJournal==registration,'Collections lifecycle registration changed')
    root:Hide()
end)()
print('PASS: protected native Collections registration, oversized routing, original intent and late anchor repair')

-- Modern ordinary confirmations share the native popup stack, including party
-- invitations. The legacy OnShow centering path must never attach to that pool.
;(function()
    local oldForever,oldRetail=addon.isForever,addon.isRetail
    local oldPopups={StaticPopup1,StaticPopup2,StaticPopup3,StaticPopup4}
    for _,client in ipairs({'forever','retail'}) do
        addon.isForever,addon.isRetail=client=='forever',client=='retail'
        local scriptWrites=0
        local nativeRoot
        for index=1,4 do
            local popup=makeMockFrame('InvitePopupProbe'..index,420,180)
            popup.HookScript=function() scriptWrites=scriptWrites+1 end
            _G['StaticPopup'..index]=popup
            if index==1 then nativeRoot=popup end
        end
        addon.HUD:HookFrames()
        addon.HUD:HookFrames()
        assert(scriptWrites==0,client..' pooled confirmations must not receive legacy root scripts')
        nativeRoot:SetPoint('TOP',UIParent,'TOP',0,-135)
        nativeRoot.GetTop=function() return 2450 end
        nativeRoot.GetLeft=function() return 2500 end
        local oldChildren=UIParent.children
        UIParent.children={nativeRoot}
        addon.HUD.popupTicker.callback()
        UIParent.children=oldChildren
        assert(nativeRoot:GetPoint(1)=='TOP',client..' generic rescue must preserve native popup stack ownership')
    end
    addon.isForever,addon.isRetail=false,false
    local scripts={}
    StaticPopup1=makeMockFrame('LegacyPopupProbe',420,180)
    StaticPopup1.HookScript=function(_,key,callback) scripts[key]=callback end
    StaticPopup2,StaticPopup3,StaticPopup4=nil,nil,nil
    addon.HUD:HookFrames()
    assert(type(scripts.OnShow)=='function','legacy client popup centering must remain installed')
    StaticPopup1,StaticPopup2,StaticPopup3,StaticPopup4=unpack(oldPopups)
    addon.isForever,addon.isRetail=oldForever,oldRetail
end)()
print('PASS: modern party-invite popup roots bypass legacy script hooks')

-- Re-run placement on the same native frame before and after DaylightUI
-- lends it back. The parked frame's inherited scale is a thousandth.
;(function()
    addon.isForever = true
    local followers = {aside = {}, hidden = {}, veil = {}}
    DaylightUI = {Win = {Followers = followers}}
    for _, name in ipairs({"PlayerSpellsFrame", "ClassTrainerFrame"}) do
        local frame = makeMockFrame(name, 600, 500)
        _G[name] = frame
        local saved = {x = 1820, y = 1200}
        addon.db.savedMainPositions[name] = saved
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116)
        frame.GetParent = function(self) return self.parent end
        frame.GetEffectiveScale = function(self)
            return self.parent == followers.aside and 0.001 or 1
        end
        for _, parent in pairs(followers) do
            frame.parent = parent
            local anchors = frame.points
            addon.Canvas:RestoreWorkspacePosition(frame)
            assert(not addon.Canvas:PlacePanelOnMainhand(frame, metrics, saved, false, true))
            assert(not addon.CanvasPanelRegistry.CanAutoOpen(frame, name))
            addon.db.savedWorkspacePositions[name] = {x = 40, y = 640}
            addon.Canvas:PrepareSingleScreenRecovery({isSpanned = false, topologyStatus = "MISMATCH"})
            assert(frame:IsShown(), name .. " hidden when restoring a single window")
            addon.db.savedWorkspacePositions[name] = nil
            assert(frame.points == anchors and frame.setPointCalls == 1,
                name .. " parked anchor changed during restore or recovery")
            assert(addon.db.savedMainPositions[name] == saved)
        end
        frame.parent = UIParent
        assert(not addon.IsBridgeParkedPanel(frame))
        assert(addon.Canvas:PlacePanelOnMainhand(frame, metrics, saved))
        assert(frame:GetLeft() == saved.x and frame:GetTop() == saved.y,
            name .. " did not resume saved placement after handback")
    end
end)()
print("PASS: DaylightUI parked Spellbook and Trainer anchors survive restore and recovery until handback")
