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
    assert(CharacterFrame.opens == (characterOpen and 1 or 0), "Character must follow the state saved at quit")
    assert(SocialUIFrame.opens == 0, "having a saved position must not reopen a closed panel")
end

for _, spanned in ipairs({ false, true }) do
    restartWith(spanned, true, true, true)
    restartWith(spanned, false, false, false)
    restartWith(spanned, true, false, true)
    restartWith(spanned, false, true, false)
end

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
    local expected = nativeState == "open" and newOwner == "Baganator"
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

reloadWithBaganator("open", "Baganator")
reloadWithBaganator("closedWhileWaiting", "Baganator")
reloadWithBaganator("closed", "Baganator")
reloadWithBaganator("mainhand", "Baganator")
reloadWithBaganator("stale", "Baganator", "Baganator")
reloadWithBaganator("open", "shim")
reloadWithBaganator("open", "conflict")
print("PASS: Forever workspace visibility across logout, fresh login and span")
