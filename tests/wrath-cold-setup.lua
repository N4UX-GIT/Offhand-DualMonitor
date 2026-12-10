-- Each boot has new addon modules, globals and timers. Only the two tables
-- declared by the Wrath manifest pass through simulated native SV files.
local source = arg[1] or "."
local manifest = assert(io.open(source .. (arg[1] and "/Offhand.toc" or "/Offhand_Wrath335a.toc")))
local metadata = manifest:read("*a")
manifest:close()
assert(metadata:find("## Interface: 30300", 1, true)
    and metadata:find("## SavedVariables: OffhandDB", 1, true)
    and metadata:find("## SavedVariablesPerCharacter: OffhandCharDB", 1, true))
local function noop() end
local function serialize(value)
    if type(value) == "string" then return string.format("%q", value) end
    if type(value) ~= "table" then return tostring(value) end
    local fields = {}
    for key, child in pairs(value) do
        fields[#fields + 1] = "[" .. serialize(key) .. "]=" .. serialize(child)
    end
    return "{" .. table.concat(fields, ",") .. "}"
end

local function saveFile(name, value)
    local file = assert(io.tmpfile())
    file:write(name, " = ", serialize(value), "\n")
    file:seek("set", 0)
    return file
end

local function boot(width, height, plan, saved)
    local addon, env, timers, events = {}, {}, {}, {}
    setmetatable(env, {__index = _G})
    env._G = env
    env.StaticPopupDialogs, env.SlashCmdList = {}, {}
    env.GetBuildInfo = function() return "3.3.5", "12340", "Jun 24 2010", 30300 end
    env.GetScreenWidth = function() return width end
    env.GetScreenHeight = function() return height end
    env.UIParent = {GetWidth = env.GetScreenWidth, GetHeight = env.GetScreenHeight,
        GetEffectiveScale = function() return 1 end}
    env.WorldFrame = {ClearAllPoints = noop, SetAllPoints = noop}
    env.GetCVar = function(key)
        return ({gxWindow = "1", gxMaximize = "0", gxWindowedResolution = width .. "x" .. height})[key]
    end
    env.InCombatLockdown = function() return false end
    env.UnitName = function() return "Tester" end
    env.UnitGUID = function() return "0x0000000000000123" end
    env.C_Timer = {After = function(_, callback) timers[#timers + 1] = callback end}
    env.CreateFrame = function(_, name)
        local registered = {}
        return {RegisterEvent = function(_, event) registered[event] = true end, SetScript = function(_, event, callback)
            if name == "OffhandEventFrame" and event == "OnEvent" then events.main = callback end
            if not name and event == "OnEvent" and registered.PLAYER_LOGOUT then events.logout = callback end
        end}
    end
    local function loadModule(path)
        setfenv(assert(loadfile(source .. "/" .. path)), env)("Offhand", addon)
    end
    for _, path in ipairs({"Core/LegacyWrathCompat.lua", "Core/Init.lua", "Core/ClientRuntime.lua", "Core/Config.lua",
        "Core/ManualCanvas.lua", "Core/SetupPlacement.lua", "Core/Viewport.lua"}) do loadModule(path) end
    -- Original clients provide their persisted account/character globals
    -- by ADDON_LOADED. No new Companion observation is present on relaunch.
    for _, file in ipairs(saved or {}) do
        setfenv(assert(loadstring(file:read("*a"))), env)()
        file:close()
    end
    env.OffhandCompanionTopology = plan
    addon.InitializePopups, addon.InitializeViewport = noop, noop
    addon.ApplyFullLayout, addon.Print, addon.RefreshMainhandLayoutAttention = noop, noop, noop
    addon.IsBlizzardInputReserved = function() return false end
    addon.IsGamepadUIEnabled = function() return false end
    addon.HideCompanionNotices, addon.HideResolvedSpanPrompts = noop, noop
    local showNotice = addon.ShowCompanionNotice
    addon.ShowCompanionNotice = function(self, kind, metrics)
        events.notice = kind
        return showNotice(self, kind, metrics)
    end
    addon.ShowPopup = function(_, key) events.message = env.StaticPopupDialogs[key].text end
    addon.Onboarding = {Open = function() events.guide = true end}
    addon.CanvasFrameState = {ReadForTransition = noop}
    addon.Canvas = {}
    events.main(nil, "ADDON_LOADED", "Offhand")
    function events.loadFrench()
        env.GetLocale = function() return "frFR" end
        loadModule("Locales/enUS.lua")
        loadModule("Locales/frFR.lua")
    end
    function events.enter()
        events.main(nil, "PLAYER_LOGIN")
        events.main(nil, "PLAYER_ENTERING_WORLD")
        while #timers > 0 do table.remove(timers, 1)() end
    end
    function events.exit()
        events.main(nil, "PLAYER_LEAVING_WORLD")
        events.main(nil, "PLAYER_LOGOUT")
        events.logout(nil, "PLAYER_LOGOUT")
        assert(addon._loggingOut)
        return {saveFile("OffhandDB", env.OffhandDB), saveFile("OffhandCharDB", env.OffhandCharDB)}
    end
    return addon, env, events
end

local plan = {schema = 1, mode = "DUAL_DISPLAY", physicalWidth = 3840, physicalHeight = 1080,
    game = {x = 0, y = 0, width = 1920, height = 1080},
    workspace = {x = 1920, y = 0, width = 1920, height = 1080}}
local function relaunch(method, finished, retainedPlan)
    local addon, env, events = boot(3840, 1080, method == "COMPANION" and plan or nil)
    events.enter()
    assert(events.guide and addon.isLegacyWrath and not addon.isForever)
    addon:SetProfile("Raid")
    addon:SetOnboardingSetupMethod(method)
    addon:SetEnabled(true)
    addon.db.hudScale = 0.83
    addon.db.savedWorkspacePositions.CharacterFrame = {x = 77, y = 44}
    if method == "MANUAL" then
        addon.ManualCanvas:SetGeometryPreference("MANUAL")
        assert(addon.ManualCanvas:RememberFromMetrics(addon.Viewport:GetManualPreviewMetrics(), "Two displays", method))
    end
    assert(addon.Viewport:GetMetrics().isSpanned)
    addon:MarkWelcomeDismissed()
    if finished then
        addon:MarkSetupComplete() -- The write performed by Finish Setup.
    else
        addon:SetOnboardingResumeStep(6)
        env.OffhandCharDB.wizardProgressStep = 2
    end
    local second, fresh, entry = boot(1920, 1080, retainedPlan, events.exit())
    entry.enter()
    assert(fresh.OffhandDB ~= env.OffhandDB and fresh.OffhandCharDB ~= env.OffhandCharDB)
    assert(fresh.OffhandCharDB.activeProfile == "Raid" and second.db == fresh.OffhandDB.profiles.Raid
        and second.db.hudScale == 0.83 and second.db.enabled
        and second.db.savedWorkspacePositions.CharacterFrame.x == 77)
    assert(second:GetOnboardingSetupMethod() == method and second:IsSetupComplete() == finished)
    assert(not second.Viewport:GetMetrics().isSpanned and entry.guide ~= finished)
    if finished then
        assert(not second:GetOnboardingResumeStep() and not fresh.OffhandCharDB.wizardProgressStep and not entry.guide)
    else
        assert(entry.guide and second:GetOnboardingResumeStep() == 6 and fresh.OffhandCharDB.wizardProgressStep == 2)
    end
    if method == "MANUAL" then assert(second.ManualCanvas:GetDiagnostics().count == 1) end
    return entry.notice, second.wrathSetupAtLoad
end

assert(relaunch("COMPANION", true, plan) == "TOPOLOGY")
assert(relaunch("COMPANION", true, nil) == "HANDOFF")
local _, unfinished = relaunch("MANUAL", false, nil)
assert(relaunch("MANUAL", true, nil) == nil)
local notice, finished = relaunch("MANUAL", true, plan)
print("PASS: completed Companion and Manual setups retain the chosen profile, panel position and completion after Exit Game; unfinished calibration retains step 2")
assert(not notice,
    "a saved manual layout on one monitor must not send the player to Companion setup because of an old bridge")
assert(finished:find("Selected profile=present | Setup=complete | Guide=none | Calibration=none", 1, true)
    and unfinished:find("Setup=incomplete | Guide=6 | Calibration=2", 1, true))
local absent, _, entry = boot(1920, 1080, nil)
entry.enter()
assert(entry.guide and absent.wrathSetupAtLoad:find("Account=absent | Character=absent", 1, true))
local partial, _, accountOnly = boot(1920, 1080, nil, {saveFile("OffhandDB", {
    profiles = {Raid = {hudScale = 0.83}}, onboarding = {setupComplete = true, welcomeDismissed = true}})})
accountOnly.enter()
assert(partial:IsSetupComplete() and not accountOnly.guide and partial.db.hudScale ~= 0.83
    and partial.wrathSetupAtLoad:find("Character=absent | Selected profile=absent | Setup=complete", 1, true))
local legacy, _, migrated = boot(1920, 1080, nil, {saveFile("OffhandDB", {firstRunComplete = true, hudScale = 0.73})})
migrated.enter()
assert(not migrated.guide and legacy:IsSetupComplete() and legacy.db.hudScale == 0.73
    and legacy.wrathSetupAtLoad:find("Selected profile=legacy flat | Setup=legacy complete", 1, true))
legacy:ShowCompanionNotice("TOPOLOGY", {isSpanned = false})
assert(migrated.message:find("Setup is marked complete for this account.", 1, true), "missing English fallback")
entry.loadFrench()
absent:ShowCompanionNotice("TOPOLOGY", {isSpanned = false})
local savedText = absent.L.POPUP_COMPANION_SETUP_SAVED
assert(savedText:find("La configuration de ce compte est terminée.", 1, true) and not entry.message:find(savedText, 1, true))
absent:MarkSetupComplete()
absent:ShowCompanionNotice("HANDOFF", {isSpanned = false})
assert(entry.message:find(savedText, 1, true) and entry.message:find(absent.L.POPUP_COMPANION_HANDOFF_TEXT, 1, true))
print("PASS: Wrath 12340 serialized clean-exit state survives cold relaunch without a span for both setup methods")
