local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local ns = shared
if type(shared) == "table" and shared.API and shared.API.GetBridgeNamespace then
    ns = shared.API.GetBridgeNamespace("DaylightUI")
end
if type(ns) ~= "table" or ns.contract == false then return end

-- DaylightUI_Bags' backpack and Escape. Offhand keeps a visible backpack on
-- its workspace out of UISpecialFrames (services: the bag Escape helpers of
-- the bridge contract); DaylightUI's window registers an Escape proxy frame
-- instead of itself, and parks the game's bags under a hidden holder.
local Bags = {}
ns.Bags = Bags

local escapeProxy, held, hookedOpenClose
local latest              -- the services table of the latest Refresh
local hookedBagFrames = setmetatable({}, { __mode = "k" })
local transitioning, singleScreenPaused, restoring, sessionReady = false, false, false, false
local optionsPaused, optionsOpeningAt, lastWorkspaceHideAt, wasVisibleOnWorkspace = false, nil, nil, false
local wasOptionsOpen, optionsHooksInstalled = false, false
local toggleHooksInstalled = {}
local pendingToggleClose, pendingToggleFn, pendingToggleSeq = nil, nil, 0
local openerHooksInstalled = {}
local openAllMark, keepThroughOpener, keepNextDrop = nil, nil, nil
local visitOpener, openerOpening = nil, nil
local OPTIONS_PANEL_NAMES = {
    SettingsPanel = true,
    InterfaceOptionsFrame = true,
    VideoOptionsFrame = true,
    AudioOptionsFrame = true,
}

local function Now()
    return type(GetTime) == "function" and GetTime() or 0
end

local function IsAddOnLoaded(name)
    local checker = C_AddOns and C_AddOns.IsAddOnLoaded or _G.IsAddOnLoaded
    if not checker then return _G[name] ~= nil end
    local ok, loaded = pcall(checker, name)
    return ok and loaded == true
end

local function IsSpanned()
    local api = Offhand and Offhand.API
    local rect = api and type(api.GetGameRect) == "function" and api.GetGameRect()
    return type(rect) == "table" and rect.isSpanned == true
end

local function IsOnWorkspace(frame)
    local api = Offhand and Offhand.API
    if not frame or not api or type(api.IsFrameOnWorkspace) ~= "function" then return false end
    return api.IsFrameOnWorkspace(frame) == true
end

local function PersistenceEnabled()
    local api = Offhand and Offhand.API
    if not api or type(api.IsWorkspacePersistenceEnabled) ~= "function" then return true end
    return api.IsWorkspacePersistenceEnabled() == true
end

local function EscapeProtectionEnabled()
    local api = Offhand and Offhand.API
    if api and type(api.IsEscapeProtectionEnabled) == "function" then
        return api.IsEscapeProtectionEnabled() == true
    end
    return PersistenceEnabled()
end

local function IsOptionsPanel(panel)
    if type(panel) ~= "table" or type(panel.GetName) ~= "function" then return false end
    local ok, name = pcall(panel.GetName, panel)
    return ok and type(name) == "string" and OPTIONS_PANEL_NAMES[name] == true
end

local function IsOptionsOpen()
    for name in pairs(OPTIONS_PANEL_NAMES) do
        local panel = _G[name]
        if panel and panel.IsShown and panel:IsShown() then return true end
    end
    if type(IsOptionFrameOpen) == "function" then
        local ok, open = pcall(IsOptionFrameOpen)
        if ok and open then return true end
    end
    return false
end

local function GetBagContext()
    local vendor = IsAddOnLoaded("DaylightUI_Bags") and _G.DaylightUI
    local module = vendor and vendor.GetModule and vendor:GetModule("Bags")
    local namespace = module and module.enabled and module.ns
    local frame = namespace and namespace.window
    local openClose = namespace and namespace.OpenClose
    if frame and frame == _G.DaylightUIBag and type(openClose) == "table" then
        return frame, openClose
    end
    return nil, nil
end

local function IsBagVisiblyOpen(frame)
    return frame ~= nil and frame.IsShown and frame:IsShown() == true and not frame.__duiVanishing
end

local function SyncOpenState(frame)
    if transitioning or singleScreenPaused or restoring or not IsSpanned() then return end
    local db = ns.DB and ns.DB()
    if type(db) ~= "table" then return end
    if IsBagVisiblyOpen(frame) and IsOnWorkspace(frame) then
        wasVisibleOnWorkspace = true
        optionsPaused = false
        db.openBags = true
    elseif sessionReady and not optionsPaused then
        wasVisibleOnWorkspace = false
        db.openBags = nil
    end
end

local function RestoreBagAfterOptions()
    if not optionsPaused or IsOptionsOpen() or InCombatLockdown() then return end
    optionsPaused = false
    optionsOpeningAt = nil
    if not EscapeProtectionEnabled() or not IsSpanned() then return end
    local frame, openClose = GetBagContext()
    if not frame or not openClose or IsBagVisiblyOpen(frame) then return end
    if type(openClose.Hold) ~= "function" then return end
    held = openClose
    pcall(openClose.Hold)
    if latest then Bags.Refresh(latest) end
    SyncOpenState(frame)
end

local function ObserveOptionsOpening()
    if not EscapeProtectionEnabled() or not IsSpanned() or InCombatLockdown() then return end
    if transitioning or singleScreenPaused or restoring then return end
    local frame = GetBagContext()
    if not frame then return end
    local now = Now()
    if IsBagVisiblyOpen(frame) and IsOnWorkspace(frame) then
        optionsOpeningAt = now
        wasVisibleOnWorkspace = true
    elseif lastWorkspaceHideAt and (now - lastWorkspaceHideAt) <= 0.5 then
        optionsPaused = true
        optionsOpeningAt = now
        local db = ns.DB and ns.DB()
        if type(db) == "table" then db.openBags = true end
    end
end

local function FindFunctionPos(stack, name)
    return stack:find("in function '" .. name .. "'", 1, true)
        or stack:find("in function `" .. name .. "'", 1, true)
end

-- Blizzard's ToggleAllBags / ToggleBackpack / ToggleBag call OpenBackpack /
-- OpenBag internally when the parked bags are hidden in held mode. DaylightUI's
-- post-hook on OpenBag clears openClose.held before its Toggle* post-hook runs,
-- turning a close keypress into a no-op. Identify the outermost user toggle so
-- our matching Toggle* post-hook can close the bag cleanly, while leaving
-- OpenAllBags (vendor/bank/mailbox) and direct OpenBackpack calls open.
local function FindOuterToggleFunction(stack)
    if type(stack) ~= "string" then return nil end
    if FindFunctionPos(stack, "OpenAllBags") then return nil end
    if FindFunctionPos(stack, "ToggleAllBags") then return "ToggleAllBags" end
    local openBackpackPos = FindFunctionPos(stack, "OpenBackpack")
    local toggleBackpackPos = FindFunctionPos(stack, "ToggleBackpack")
    if toggleBackpackPos and (not openBackpackPos or toggleBackpackPos > openBackpackPos) then
        return "ToggleBackpack"
    end
    local toggleBagPos = FindFunctionPos(stack, "ToggleBag")
    if toggleBagPos and (not openBackpackPos or toggleBagPos > openBackpackPos) then
        return "ToggleBag"
    end
    return nil
end

local function FinishPendingToggleClose(fnName)
    if not pendingToggleClose or pendingToggleFn ~= fnName then return end
    local openClose = pendingToggleClose
    pendingToggleClose, pendingToggleFn = nil, nil
    if InCombatLockdown() or type(openClose.CloseAll) ~= "function" then return end
    pcall(openClose.CloseAll)
end

local function InstallToggleObservers()
    if type(hooksecurefunc) ~= "function" then return end
    for _, name in ipairs({ "ToggleAllBags", "ToggleBackpack", "ToggleBag" }) do
        if not toggleHooksInstalled[name] and type(_G[name]) == "function" then
            toggleHooksInstalled[name] = true
            hooksecurefunc(name, function()
                FinishPendingToggleClose(name)
            end)
        end
    end
end

local function OpenerName(opener)
    if type(opener) ~= "table" or type(opener.GetName) ~= "function" then return nil end
    local ok, name = pcall(opener.GetName, opener)
    if not ok or type(name) ~= "string" or name == "" then return nil end
    return name
end

-- The game remembers which window opened the bags (OpenAllBags(frame) while
-- none is open) and closes them again with CloseAllBags(frame) from that
-- window. In held mode its parked bags are closed, so an auction house,
-- mailbox or merchant records itself as the opener of a bag the player had
-- already open on the workspace, and closing it would close that bag. Note
-- such an opener while the bridge holds the bag, and hold the bag again in
-- the same frame as that window's close, before DaylightUI's deferred Follow
-- checks whether it is still wanted. The note lasts until that window closes,
-- so the player can close and reopen the bag meanwhile; a bag that is closed
-- when the window closes stays closed.
local function InstallOpenerObservers()
    if type(hooksecurefunc) ~= "function" then return end
    if not openerHooksInstalled.OpenAllBags and type(_G.OpenAllBags) == "function" then
        openerHooksInstalled.OpenAllBags = true
        hooksecurefunc("OpenAllBags", function(opener)
            local mark = openAllMark
            openAllMark = nil
            local name = OpenerName(opener)
            if not name then return end
            local frame, openClose = GetBagContext()
            -- The same window opening a closed bag owns that bag: an older
            -- record of it (from a visit where the bag was open first) ends.
            if name == keepThroughOpener and not IsBagVisiblyOpen(frame) then
                keepThroughOpener = nil
            end
            -- The visit, for a bag the player opens during it (the bag's
            -- OnShow below). A bag this call opens shows on the next frame
            -- and is the window's own, not the player's.
            visitOpener = name
            if frame and not IsBagVisiblyOpen(frame) then
                local token = {}
                openerOpening = token
                if C_Timer and C_Timer.After then
                    C_Timer.After(0.5, function()
                        if openerOpening == token then openerOpening = nil end
                    end)
                end
            end
            if transitioning or singleScreenPaused or restoring then return end
            if not IsSpanned() or not EscapeProtectionEnabled() then return end
            if not frame or not openClose then return end
            if not (held == openClose or mark == openClose) then return end
            if not IsBagVisiblyOpen(frame) or not IsOnWorkspace(frame) then return end
            keepThroughOpener = name
            -- The open handed the bag to the game. Take it back now, as
            -- Bags.Refresh would at its next run, so Escape protection holds
            -- while that window is open.
            if mark ~= openClose or openClose.held or InCombatLockdown() then return end
            if type(openClose.AnyOpen) ~= "function" or type(openClose.GameWindows) ~= "function"
                or type(openClose.CloseGame) ~= "function" or not openClose.AnyOpen() then return end
            local parked = openClose.hidden
            for _, container in ipairs(openClose.GameWindows()) do
                if container:IsShown() and container:GetParent() ~= parked then return end
            end
            held = openClose
            openClose.held = true
            openClose.CloseGame()
        end)
    end
    if not openerHooksInstalled.CloseAllBags and type(_G.CloseAllBags) == "function" then
        openerHooksInstalled.CloseAllBags = true
        hooksecurefunc("CloseAllBags", function(opener)
            local name = OpenerName(opener)
            if visitOpener and not keepThroughOpener then
                -- A visit with nothing to keep ends with its window.
                if name == visitOpener then
                    visitOpener = nil
                elseif not name then
                    local window = _G[visitOpener]
                    local ok, shown = pcall(function() return window:IsShown() end)
                    if not ok or not shown then visitOpener = nil end
                end
            end
            if not keepThroughOpener then return end
            local visitOver = true
            if name then
                if name ~= keepThroughOpener then return end
            else
                -- A close that names no window. The bag key's is the
                -- player's. Once the opener no longer shows it is that
                -- window's own (the mailbox closes the bags this way, a
                -- frame or more after Escape). While it still shows it is
                -- Escape or the game menu closing everything: the bag is
                -- kept, and the visit goes on until the window is gone.
                local stack = type(debugstack) == "function" and debugstack(2, 24, 0) or ""
                if FindOuterToggleFunction(stack) then return end
                local window = _G[keepThroughOpener]
                if type(window) ~= "table" or type(window.IsShown) ~= "function" then return end
                local ok, shown = pcall(window.IsShown, window)
                if not ok then return end
                visitOver = not shown
            end
            if visitOver then keepThroughOpener, visitOpener = nil, nil end
            if InCombatLockdown() or transitioning or singleScreenPaused or restoring then return end
            if not IsSpanned() or not EscapeProtectionEnabled() then return end
            local frame, openClose = GetBagContext()
            if not frame or not openClose then return end
            if not IsBagVisiblyOpen(frame) or not IsOnWorkspace(frame) then return end
            if type(openClose.AnyOpen) ~= "function" or type(openClose.Follow) ~= "function" then return end
            if openClose.AnyOpen() then return end
            if openClose.held and held ~= openClose then return end
            -- DaylightUI's own hook on this call may run after this one and
            -- release the hold then (it does for a close that names no
            -- window). Keep the hold through that release, for this frame.
            keepNextDrop = openClose
            if C_Timer and C_Timer.After then
                C_Timer.After(0, function()
                    if keepNextDrop == openClose then keepNextDrop = nil end
                end)
            end
            if openClose.held then return end
            held = openClose
            openClose.held = true
            pcall(openClose.Follow)
        end)
    end
end

local function WrapOpenCloseFollow(frame, openClose, proxy)
    if not openClose or type(openClose.Follow) ~= "function" or hookedOpenClose == openClose then return end
    hookedOpenClose = openClose
    local follow = openClose.Follow
    openClose.Follow = function(...)
        if held == openClose and not openClose.held then
            local curFrame = _G.DaylightUIBag or frame
            local curProxy = (curFrame and curFrame.__duiEsc) or proxy
            local stack = type(debugstack) == "function" and debugstack(2, 24, 0) or ""
            local outerToggle = FindOuterToggleFunction(stack)
            if not outerToggle and FindFunctionPos(stack, "OpenAllBags") then
                openAllMark = openClose
            end
            -- In individual-bags mode, OpenAllBags() / OpenBackpack() call
            -- ToggleBackpack() -> ToggleBag(0), whose DaylightUI toggle hook
            -- clears openClose.held and hides bag 0. Keep the bag held open so
            -- opening a vendor/bank/mailbox never closes an already-open bag.
            local nestedOpenCall = not outerToggle and not openClose.AnyOpen()
                and (FindFunctionPos(stack, "OpenAllBags") or FindFunctionPos(stack, "OpenBackpack"))
            local keepDrop = keepNextDrop == openClose and not outerToggle
            keepNextDrop = nil
            local suppress = nestedOpenCall or keepDrop
                or (latest and latest.CanSuppressVendorClose(curFrame, curProxy)
                    and (latest.IsGameMenuBagClose(stack)
                        or (type(latest.IsSettingsBagClose) == "function" and latest.IsSettingsBagClose(stack))
                        or (not outerToggle and optionsOpeningAt ~= nil and (Now() - optionsOpeningAt) <= 0.5)))
            if suppress then
                openClose.held = true
            else
                held = nil
                if outerToggle then
                    pendingToggleSeq = pendingToggleSeq + 1
                    local seq = pendingToggleSeq
                    pendingToggleClose = openClose
                    pendingToggleFn = outerToggle
                    if C_Timer and C_Timer.After then
                        C_Timer.After(0, function()
                            if pendingToggleSeq == seq then
                                pendingToggleClose, pendingToggleFn = nil, nil
                            end
                        end)
                    end
                end
            end
        end
        return follow(...)
    end
end

local function InstallOptionsObservers()
    if optionsHooksInstalled or type(hooksecurefunc) ~= "function" then return end
    optionsHooksInstalled = true
    if type(Settings) == "table" and type(Settings.OpenToCategory) == "function" then
        hooksecurefunc(Settings, "OpenToCategory", ObserveOptionsOpening)
    end
    if type(C_SettingsUtil) == "table" and type(C_SettingsUtil.OpenSettingsPanel) == "function" then
        hooksecurefunc(C_SettingsUtil, "OpenSettingsPanel", ObserveOptionsOpening)
    end
    if type(InterfaceOptionsFrame_OpenToCategory) == "function" then
        hooksecurefunc("InterfaceOptionsFrame_OpenToCategory", ObserveOptionsOpening)
    end
    if type(ShowUIPanel) == "function" then
        hooksecurefunc("ShowUIPanel", function(panel)
            if IsOptionsPanel(panel) then ObserveOptionsOpening() end
        end)
    end
    if type(HideUIPanel) == "function" then
        hooksecurefunc("HideUIPanel", function(panel)
            if not IsOptionsPanel(panel) then return end
            optionsOpeningAt = nil
            if not optionsPaused then return end
            if C_Timer and C_Timer.After then
                C_Timer.After(0, RestoreBagAfterOptions)
            else
                RestoreBagAfterOptions()
            end
        end)
    end
end

local function HookBagVisibility(frame)
    if not frame or hookedBagFrames[frame] or type(frame.HookScript) ~= "function" then return end
    hookedBagFrames[frame] = true
    frame:HookScript("OnShow", function(self)
        lastWorkspaceHideAt = nil
        -- A bag the player opens on the workspace while a window that opens
        -- the bags is showing is the player's: it outlasts that window.
        local byOpener = openerOpening ~= nil
        openerOpening = nil
        if visitOpener and not byOpener and not keepThroughOpener
            and not transitioning and not singleScreenPaused and not restoring
            and IsSpanned() and EscapeProtectionEnabled() and IsOnWorkspace(self) then
            local window = _G[visitOpener]
            local ok, shown = pcall(function() return window:IsShown() end)
            if ok and shown then keepThroughOpener = visitOpener else visitOpener = nil end
        end
        SyncOpenState(self)
    end)
    frame:HookScript("OnHide", function(self)
        -- keepThroughOpener stays: a bag the player closes and reopens while
        -- that window is open is still the player's bag when it closes.
        openAllMark, keepNextDrop = nil, nil
        local wasWorkspace = wasVisibleOnWorkspace or IsOnWorkspace(self)
        wasVisibleOnWorkspace = false
        if wasWorkspace then
            local now = Now()
            lastWorkspaceHideAt = now
            if EscapeProtectionEnabled() and IsSpanned() and not InCombatLockdown()
                and not transitioning and not singleScreenPaused and not restoring then
                local recentOptions = optionsOpeningAt ~= nil and (now - optionsOpeningAt) <= 0.5
                local stack = type(debugstack) == "function" and debugstack(2, 24, 0) or ""
                local settingsStack = latest and type(latest.IsSettingsBagClose) == "function"
                    and latest.IsSettingsBagClose(stack)
                if recentOptions or settingsStack then
                    optionsPaused = true
                    local db = ns.DB and ns.DB()
                    if type(db) == "table" then db.openBags = true end
                    return
                end
            end
        end
        if not sessionReady or transitioning or singleScreenPaused or restoring or optionsPaused or not IsSpanned() then return end
        local db = ns.DB and ns.DB()
        if type(db) == "table" then db.openBags = nil end
    end)
end

function Bags.Tick()
    InstallOptionsObservers()
    InstallToggleObservers()
    InstallOpenerObservers()
    local optionsOpen = IsOptionsOpen()
    if optionsOpen and not wasOptionsOpen then
        ObserveOptionsOpening()
    elseif not optionsOpen then
        if wasOptionsOpen then optionsOpeningAt = nil end
        if optionsPaused then RestoreBagAfterOptions() end
    end
    wasOptionsOpen = optionsOpen
    local frame, openClose = GetBagContext()
    if not frame then return end
    WrapOpenCloseFollow(frame, openClose, frame.__duiEsc)
    HookBagVisibility(frame)
    SyncOpenState(frame)
end

function Bags.CaptureWorkspaceState()
    transitioning = true
    local frame = GetBagContext()
    if not frame or not IsSpanned() then return end
    local db = ns.DB and ns.DB()
    if type(db) ~= "table" then return end
    if IsBagVisiblyOpen(frame) and IsOnWorkspace(frame) then
        db.openBags = true
    end
end

function Bags.PrepareSingleScreenRecovery()
    optionsPaused, optionsOpeningAt, wasOptionsOpen = false, nil, false
    pendingToggleClose, pendingToggleFn = nil, nil
    keepThroughOpener, openAllMark, keepNextDrop = nil, nil, nil
    visitOpener, openerOpening = nil, nil
    local frame, openClose = GetBagContext()
    if not frame or not openClose then return end
    local db = ns.DB and ns.DB()
    if IsBagVisiblyOpen(frame) and IsOnWorkspace(frame) then
        if type(db) == "table" then db.openBags = true end
        singleScreenPaused = true
        sessionReady = false
        if not InCombatLockdown() and type(openClose.CloseAll) == "function" then
            held = nil
            pcall(openClose.CloseAll)
        end
    end
end

function Bags.RestoreWorkspaceState()
    transitioning = false
    singleScreenPaused = false
    optionsPaused, optionsOpeningAt, wasOptionsOpen = false, nil, false
    pendingToggleClose, pendingToggleFn = nil, nil
    InstallToggleObservers()
    InstallOpenerObservers()
    if restoring then return end
    if InCombatLockdown() or not IsSpanned() then return end
    if not PersistenceEnabled() then
        sessionReady = true
        return
    end
    local db = ns.DB and ns.DB()
    if type(db) ~= "table" or not db.openBags then
        sessionReady = true
        return
    end
    restoring = true
    local function reopen()
        if InCombatLockdown() or not IsSpanned() then
            restoring = false
            return
        end
        if not PersistenceEnabled() then
            restoring = false
            sessionReady = true
            return
        end
        local currentDB = ns.DB and ns.DB()
        if type(currentDB) ~= "table" or not currentDB.openBags then
            restoring = false
            sessionReady = true
            return
        end
        local frame, openClose = GetBagContext()
        if not frame or not openClose or type(openClose.Hold) ~= "function" then
            restoring = false
            sessionReady = true
            return
        end
        InstallToggleObservers()
        InstallOpenerObservers()
        WrapOpenCloseFollow(frame, openClose, frame.__duiEsc)
        HookBagVisibility(frame)
        if not IsBagVisiblyOpen(frame) then
            held = openClose
            pcall(openClose.Hold)
        end
        local function verify()
            restoring = false
            sessionReady = true
            if latest then Bags.Refresh(latest) end
            if IsBagVisiblyOpen(frame) and not IsOnWorkspace(frame) then
                if type(openClose.CloseAll) == "function" and not InCombatLockdown() then
                    held = nil
                    pcall(openClose.CloseAll)
                end
                if type(currentDB) == "table" then currentDB.openBags = nil end
            else
                SyncOpenState(frame)
            end
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(0.25, verify)
        else
            verify()
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.30, reopen)
    else
        reopen()
    end
end

function Bags.Refresh(services)
    if InCombatLockdown() or type(debugstack) ~= "function" then return end
    if type(services) ~= "table" then return end
    latest = services
    InstallOptionsObservers()
    InstallToggleObservers()
    InstallOpenerObservers()
    if not IsOptionsOpen() and optionsPaused then
        RestoreBagAfterOptions()
    end
    local frame, openClose = GetBagContext()
    if frame then
        WrapOpenCloseFollow(frame, openClose, frame.__duiEsc)
        HookBagVisibility(frame)
        SyncOpenState(frame)
    end
    local proxy = frame and frame.__duiEsc
    local name = proxy and proxy:GetName()
    local previous = escapeProxy
    if previous and previous ~= proxy then
        services.UpdateEscapeRegistration(previous, previous:GetName(), false)
    end
    escapeProxy = proxy
    if not name or not name:match("^DaylightUIEscape%d+$") or not openClose
        or type(openClose.Follow) ~= "function" or type(openClose.AnyOpen) ~= "function"
        or type(openClose.GameWindows) ~= "function" or type(openClose.CloseGame) ~= "function" then return end

    local parked = openClose.hidden
    local supported = parked and not parked:IsShown() and not frame.__duiVanishing
        and (not openClose.held or held == openClose)
    services.UpdateEscapeRegistration(frame, name, supported, nil, proxy)
    if not services.IsEscapeRegistered(proxy) then return end
    WrapOpenCloseFollow(frame, openClose, proxy)
    if openClose.held or not openClose.AnyOpen() then return end
    for _, container in ipairs(openClose.GameWindows()) do
        if container:IsShown() and container:GetParent() ~= parked then
            services.UpdateEscapeRegistration(frame, name, false, nil, proxy)
            return
        end
    end
    -- Use DaylightUI's held-bag mode so Blizzard sees the parked bags closed.
    -- Its normal toggle calls OpenBackpack/OpenBag internally before Toggle*,
    -- so WrapOpenCloseFollow + InstallToggleObservers close the held bag on B.
    held = openClose
    openClose.held = true
    openClose.CloseGame()
end

function Bags.GetFrames()
    return { _G.DaylightUIBag }
end
