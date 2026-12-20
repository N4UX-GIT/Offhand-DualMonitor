-- Real config, character identity, read-only layout reuse and entry dispatch.
-- Native layouts, timers and popup presentation are mocked, not live evidence.
local player, guid, geometry = "First", "Player-first", "span-A"
local combat, reserved, gamepad = false, false, false
local spanned = false
local data = {activeLayout = 1, layouts = {{layoutName = "Offhand", systems = {{anchorInfo = {offsetX = 123}}}}}}
local cvars, timers, entryEvent = {}, {}, nil
local selections, saves, reloads, guides, hudSteps, popupCount = 0, 0, 0, 0, 0, 0
local currentPopup, currentStatus
local notices = {}
StaticPopupDialogs, SlashCmdList = {}, {}
strtrim = function(value) return value:match("^%s*(.-)%s*$") end
GetBuildInfo = function() return "1.60.1", "70790", "synthetic", 16001 end
GetLocale = function() return "enUS" end
UnitName = function() return player end
UnitGUID = function() return guid end
UnitFullName = function() return player, "Realm" end
GetNormalizedRealmName = function() return "Realm" end
InCombatLockdown = function() return combat end
RegisterCVar = function(name, default) if cvars[name] == nil then cvars[name] = default or "" end end
GetCVar = function(name) return cvars[name] end
SetCVar = function(name, value) cvars[name] = tostring(value) end
local function QueueTimer(_, callback) timers[#timers + 1] = callback end
C_Timer = {After = QueueTimer, NewTimer = function(delay, callback) QueueTimer(delay, callback); return {} end}
UIParent = {GetEffectiveScale = function() return 1 end}
GetScreenWidth = function() return 1920 end
CreateFrame = function(_, name) return {
    RegisterEvent = function() end,
    SetScript = function(_, event, callback)
        if name == "OffhandEventFrame" and event == "OnEvent" then entryEvent = callback end
    end,
} end
local presets = {{layoutName = "Modern"}, {layoutName = "Classic"}, {layoutName = "Gamepad"}}
EditModePresetLayoutManager = {GetCopyOfPresetLayouts = function() return presets end}
C_EditMode = {
    GetLayouts = function() return data end,
    SaveLayouts = function() saves = saves + 1; error("character reuse must never rewrite layouts") end,
    SetActiveLayout = function(id) selections = selections + 1; data.activeLayout = id end,
}
local addon = {}
local diskLayouts = {guid = guid, entries = {}, slots = {}, version = 1}
OffhandLayoutDB = diskLayouts
assert(loadfile("Core/Init.lua"))("Offhand", addon)
assert(addon.foreverDiskSavedVariables.layouts == diskLayouts)
OffhandLayoutDB = nil
assert(loadfile("Core/ClientRuntime.lua"))("Offhand", addon)
assert(loadfile("Locales/enUS.lua"))("Offhand", addon)
assert(loadfile("Core/Config.lua"))("Offhand", addon)
OffhandDB = {
    onboarding = {setupComplete = true, welcomeDismissed = true},
    profiles = {Default = {enabled = true, deckWidthRatio = 0.4}},
    sharedMainhandLayouts = {Offhand = {version = 1, client = "forever", ownershipSignature = "",
        geometrySignature = "span-A", sourceName = "Modern", sourceID = 1, sourcePreset = true}},
}
OffhandCharDB = {}
addon:InitializeConfig()
addon.Mainhand = {GetRect = function() return {isSpanned = true} end,
    GetGeometrySignature = function() return geometry end}
assert(loadfile("Core/MainhandCompatibility.lua"))("Offhand", addon)
addon.MainhandCompatibility = {IsNativeGamepadInterface = function() return gamepad end,
    IsControllerMode = function() return gamepad end}
addon.MainhandGeometry = {}
assert(loadfile("Core/MainhandEditMode.lua"))("Offhand", addon)
addon.Mainhand.PromptReload = function() reloads = reloads + 1 end
addon.HasBlizzardEditMode = function() return true end
addon.IsGamepadUIEnabled = function() return gamepad end
addon.IsBlizzardInputReserved = function() return reserved end
addon.Viewport = {GetMetrics = function() return {isSpanned = spanned} end}
addon.ApplyFullLayout = function() end
addon.Print = function(_, message) notices[#notices + 1] = message end
addon.Onboarding = {Open = function() guides = guides + 1 end}
addon.Wizard = {OpenHUDSetup = function() hudSteps = hudSteps + 1 end}
addon.ShowPopup = function(_, key, status)
    currentPopup, currentStatus = key, status
    popupCount = popupCount + 1
    return {}
end
addon.HidePopup = function(_, key)
    if currentPopup == key then
        currentPopup = nil
        local definition = StaticPopupDialogs[key]
        if definition and definition.OnHide then definition.OnHide() end
    end
end
local function LoadCheck()
    assert(loadfile("Core/CharacterSetup.lua"))("Offhand", addon)
    return addon.CharacterSetup
end
local function Click(handler)
    local definition = assert(StaticPopupDialogs[currentPopup])
    addon:HidePopup(currentPopup)
    definition[handler](nil, nil, "clicked")
end
local function NewCharacter(name, identity)
    player, guid, OffhandCharDB = name, identity, {}
    addon:InitializeConfig()
    return LoadCheck()
end

local check = LoadCheck()
assert(OffhandCharDB.hudSetupReminder, "new character must be marked independently of account completion")
local beforePopups = popupCount
reserved = true
entryEvent(nil, "PLAYER_ENTERING_WORLD")
table.remove(timers, 1)()
table.remove(timers, 1)()
assert(#notices == 0 and popupCount == beforePopups, "first login must defer guidance during the intro")
reserved = false
table.remove(timers, 1)()
assert(currentPopup == "OFFHAND_CHARACTER_SETUP" and currentStatus == addon.L.CHARACTER_SETUP_WAITING_FOR_SPAN
        and popupCount == beforePopups + 1 and #notices == 0 and guides == 0,
    "one-monitor entry must show the span instruction after the intro without relying on chat")
addon:RefreshMainhandLayoutAttention()
assert(popupCount == beforePopups + 1, "an open span notice must not be reopened on repeated refresh")
Click("OnAccept")
addon:RefreshMainhandLayoutAttention()
assert(popupCount == beforePopups + 1 and not currentPopup
        and OffhandCharDB.hudSetupReminder and not OffhandCharDB.hudSpanNoticeDismissed
        and not OffhandCharDB.characterSetup,
    "acknowledging the notice must keep HUD setup pending and avoid reopening the notice")
addon:InitializeConfig(); check = LoadCheck()
addon:RefreshMainhandLayoutAttention()
assert(currentStatus == addon.L.CHARACTER_SETUP_WAITING_FOR_SPAN and popupCount == beforePopups + 2,
    "Got it must dismiss the notice only until reload")
Click("OnCancel")
assert(OffhandCharDB.hudSpanNoticeDismissed and OffhandCharDB.hudSetupReminder
        and not OffhandCharDB.characterSetup and not OffhandCharDB.hudSetupReminderDeclined,
    "Don't show again must persist without deferring the HUD check")
addon:InitializeConfig(); check = LoadCheck()
addon:RefreshMainhandLayoutAttention()
assert(not currentPopup and popupCount == beforePopups + 2,
    "the dismissed span notice must stay hidden after reload")
OffhandDB, OffhandCharDB = {}, {}
addon:InitializeConfig(); check = LoadCheck()
addon:RefreshMainhandLayoutAttention()
assert(addon.foreverPersistenceDiagnostics.source == "session-fallback"
        and OffhandCharDB.hudSpanNoticeDismissed and not currentPopup and popupCount == beforePopups + 2,
    "the Forever fallback must retain the dismissal for this character")
spanned = true
entryEvent(nil, "DISPLAY_SIZE_CHANGED")
table.remove(timers, 1)()
assert(currentPopup == "OFFHAND_CHARACTER_SETUP", "a settled span must resume the deferred HUD check")
assert(StaticPopupDialogs[currentPopup].text:find("Default", 1, true)
    and StaticPopupDialogs[currentPopup].text:find("Offhand", 1, true),
    "character setup popup must display the active Offhand profile and available HUD layout")
assert(currentStatus == addon.L.CHARACTER_SETUP_READY and saves == 0 and selections == 0,
    "automatic discovery must not activate or rewrite any layout")
assert(StaticPopupDialogs[currentPopup].button3 == addon.L.CHARACTER_SETUP_CUSTOMIZE)
addon:RefreshMainhandLayoutAttention()
assert(popupCount == beforePopups + 3, "character check must appear once per entry context")
EditModeManagerFrame = {IsShown = function() return true end}
Click("OnAccept")
assert(currentStatus == addon.L.CHARACTER_SETUP_RETRY and not OffhandCharDB.mainhandLayout
        and selections == 0 and saves == 0,
    "open Edit Mode must produce an actionable retry without claiming a missing layout")
EditModeManagerFrame = nil
Click("OnAccept")
assert(OffhandCharDB.characterSetup.choice == "existing" and OffhandCharDB.characterSetup.complete)
assert(OffhandCharDB.mainhandLayout.ownerGUID == guid and data.activeLayout == 4
        and saves == 0 and selections == 1 and reloads == 1,
    "Use existing must only activate the verified shared layout and associate this character")
assert(OffhandCharDB.mainhandLayout.sourceName == "Modern"
        and data.layouts[1].systems[1].anchorInfo.offsetX == 123,
    "selection must preserve rollback provenance and exact saved anchors")
assert(addon.db.deckWidthRatio == 0.4 and addon:IsSetupComplete() and guides == 0 and hudSteps == 0,
    "character reuse must leave monitor calibration, account guide and profile intact")
addon:InitializeConfig(); check = LoadCheck()
beforePopups = popupCount
addon:RefreshMainhandLayoutAttention()
assert(popupCount == beforePopups, "returning configured character must stay quiet after reload")

check = NewCharacter("Second", "Player-second")
addon.Wizard.IsOpen = function() return true end
assert(check:Refresh() and not currentPopup and popupCount == beforePopups,
    "the automatic HUD reminder must yield while the player is already in setup")
addon.Wizard.IsOpen = nil
addon.Onboarding.IsOpen = function() return true end
assert(check:Refresh() and not currentPopup and popupCount == beforePopups,
    "character HUD setup must wait while the window placement guide is open")
addon.Onboarding.IsOpen = nil
addon.HUD = {foreverRecoveryPromptShown = "restore"}
assert(check:Refresh() and not currentPopup and popupCount == beforePopups,
    "automatic setup must not replace the recovery card on re-spanning")
addon.HUD = nil
addon:RefreshMainhandLayoutAttention()
assert(currentPopup == "OFFHAND_CHARACTER_SETUP" and not OffhandCharDB.mainhandLayout,
    "new character must receive its own check without inheriting character HUD ownership")
Click("OnCancel")
assert(OffhandCharDB.characterSetup.choice == "later" and OffhandCharDB.hudSetupReminderDeclined)
addon:InitializeConfig(); check = LoadCheck()
beforePopups = popupCount
addon:RefreshMainhandLayoutAttention()
assert(popupCount == beforePopups, "Later must remain quiet across reload without a legacy reminder")
assert(addon:CreateProfile("Second profile"))
addon:RefreshMainhandLayoutAttention()
assert(popupCount == beforePopups and OffhandCharDB.characterSetup.choice == "later"
        and not addon.db.characterSetup and addon.db.deckWidthRatio == 0.4,
    "profile creation must not duplicate or reset the character's choice")

-- Recover the per-character decision through the existing Forever full snapshot.
assert(addon.ForeverPersistence:SaveProfileSnapshot(true))
OffhandDB, OffhandCharDB = {}, {}
addon:InitializeConfig(); check = LoadCheck()
assert(addon.foreverPersistenceDiagnostics.source == "session-fallback"
        and OffhandCharDB.characterSetup.choice == "later")
beforePopups = popupCount
addon:RefreshMainhandLayoutAttention()
assert(popupCount == beforePopups, "Forever fallback must retain Later for this exact character")

geometry = "span-B"
addon:RefreshMainhandLayoutAttention()
assert(currentPopup == "OFFHAND_CHARACTER_SETUP" and currentStatus == addon.L.CHARACTER_SETUP_NO_LAYOUT,
    "changed display geometry must offer a check without adopting a mismatched layout")
local unavailable = StaticPopupDialogs[currentPopup]
assert(unavailable.button1 == addon.L.CHARACTER_SETUP_CUSTOMIZE
        and unavailable.button2 == addon.L.CHARACTER_SETUP_LATER
        and unavailable.button3 == nil and unavailable.OnAlt == nil,
    "the card must omit Use existing setup when no compatible HUD is available")
assert(not check:UseExisting())
assert(currentPopup == "OFFHAND_CHARACTER_SETUP" and OffhandCharDB.characterSetup.geometrySignature == "span-A"
        and saves == 0 and selections == 1, "failed reuse must not mark setup complete or create a layout")
Click("OnAccept")
assert(hudSteps == 1 and OffhandCharDB.characterSetup.choice == "customize"
        and not OffhandCharDB.characterSetup.complete and guides == 0,
    "Customize must open only HUD setup, preserving its incomplete status")

-- Recreated same-name characters cannot inherit acknowledgement or HUD state.
OffhandCharDB.hudSpanNoticeDismissed = true
guid = "Player-second-recreated"
assert(addon:EnsureCharacterIdentity() and not OffhandCharDB.characterSetup
        and OffhandCharDB.hudSetupReminder and not OffhandCharDB.hudSetupReminderDeclined
        and not OffhandCharDB.hudSpanNoticeDismissed)
check = LoadCheck()
combat = true
beforePopups = popupCount
addon:RefreshMainhandLayoutAttention()
assert(check.pendingCombat and popupCount == beforePopups)
combat = false
entryEvent(nil, "PLAYER_REGEN_ENABLED")
assert(currentPopup == "OFFHAND_CHARACTER_SETUP" and popupCount == beforePopups + 1,
    "deferred first-character check must open after combat")
Click("OnCancel")
gamepad = true
addon:RefreshMainhandLayoutAttention()
assert(currentPopup == "OFFHAND_CHARACTER_SETUP",
    "a changed input mode must recheck a previously deferred HUD")
check:Hide()
check.offeredContext = nil
reserved = true
beforePopups = popupCount
addon:RefreshMainhandLayoutAttention()
assert(popupCount == beforePopups and addon._automaticUIPendingAfterCinematic,
    "character check must defer to cinematic input")
reserved = false
addon:RefreshMainhandLayoutAttention()
assert(popupCount == beforePopups + 1)
entryEvent(nil, "CINEMATIC_START")
assert(not currentPopup and not check.shown and not check.offeredContext
        and addon._automaticUIPendingAfterCinematic,
    "a cinematic starting while the character check is visible must hide and defer it")
entryEvent(nil, "CINEMATIC_STOP")
addon:RefreshMainhandLayoutAttention()
assert(currentPopup == "OFFHAND_CHARACTER_SETUP", "the hidden check must be eligible again after playback")
addon.db.enabled = false
beforePopups = popupCount
check:Refresh()
assert(popupCount == beforePopups, "disabled profiles must not trigger character setup")
addon.db.enabled = true
cvars = {}
OffhandDB = {profiles = {Default = {enabled = true}}}
check = NewCharacter("Third", "Player-third")
beforePopups = popupCount
check:Refresh()
assert(popupCount == beforePopups and not OffhandCharDB.characterSetup,
    "unfinished account installation must take priority over character HUD choices")

OffhandDB.onboarding.setupComplete = true
OffhandCharDB.hudSetupReminder = nil
OffhandCharDB.mainhandLayoutDeferred = nil
local transferText = {}
dofile("tests/support/core-bridges.lua").Load(transferText, { "Bridges/EllesmereUI/Bridge.lua" })
addon.HUDTransfer = {id = "EllesmereUI", IsAvailable = function() return true end, ShowPreview = function() end,
    text = transferText.API.GetBridgeNamespace("EllesmereUI").transferText}
local getSetupLayoutStatus = addon.Mainhand.GetCharacterSetupLayoutStatus
addon.Mainhand.GetCharacterSetupLayoutStatus = function()
    return {available = true, transferReview = true}
end
local reviewRequested
addon.Wizard.OpenHUDSetup = function(_, review) reviewRequested = review end
assert(check:Refresh() and currentStatus == addon.L.CHARACTER_SETUP_ELLESMERE
    and StaticPopupDialogs[currentPopup].button1 == "Review EllesmereUI HUD",
    "enabling EllesmereUI on a configured span should offer its own review even without a generic HUD reminder")
Click("OnAccept")
assert(reviewRequested and saves == 0 and selections == 1 and reloads == 1,
    "review must open the EllesmereUI wizard step without changing the native layout")
local originalTransfer = addon.HUDTransfer
for _, case in ipairs({
    {"DefaultUI++", "Review DefaultUI++ HUD"},
    {"ElvUI", "Review ElvUI HUD"},
    {nil, addon.L.HUD_PROFILE_TITLE},
}) do
    addon.HUDTransfer = {id = "HUD", providers = {}, name = case[1], text = {characterReview = "HUD_PROFILE_TITLE"}}
    check:InitializePopups("HUD_PROFILE_TITLE")
    local dialog = StaticPopupDialogs.OFFHAND_CHARACTER_SETUP
    assert(dialog.button1 == case[2] and not dialog.text:find("EllesmereUI", 1, true))
end
addon.HUDTransfer = originalTransfer
addon.Mainhand.GetCharacterSetupLayoutStatus = getSetupLayoutStatus
gamepad, combat, reserved, spanned, geometry = false, false, false, true, "span-A"
OffhandDB.sharedMainhandLayouts = {Offhand = {version=1, client="forever", geometrySignature=geometry,
    ownershipSignature="", sourceName="Modern", sourceID=1, sourcePreset=true}}
data.activeLayout, data.layouts = 1, {{layoutName="Offhand", systems={}}}
local accept, reviewText, refreshes = nil, nil, 0
addon.Options = {
    Confirm=function(_, message, callback) reviewText, accept = message, callback end,
    UpdateProfileList=function() refreshes = refreshes + 1 end,
}
local profile = OffhandCharDB.activeProfile
check:ReviewExisting()
assert(reviewText == string.format(addon.L.PROFILE_REUSE_HUD_CONFIRM, "Offhand")
    and selections == 1 and saves == 0, "review must name the layout without activating it")
data.layouts[1].layoutName = "Offhand (2)"
OffhandDB.sharedMainhandLayouts["Offhand (2)"] = OffhandDB.sharedMainhandLayouts.Offhand
accept()
assert(selections == 1 and refreshes == 0 and currentStatus == addon.L.CHARACTER_SETUP_NO_LAYOUT,
    "a replacement candidate cannot be activated by an old confirmation")
check:ReviewExisting()
assert(reviewText == string.format(addon.L.PROFILE_REUSE_HUD_CONFIRM, "Offhand (2)"))
accept()
assert(selections == 2 and saves == 0 and refreshes == 1 and OffhandCharDB.activeProfile == profile
    and OffhandCharDB.mainhandLayout.generatedName == "Offhand (2)", "reuse preserves the settings profile and native layouts")
-- A legacy personal record can lack a per-mode copy. Choosing account must
-- keep that personal HUD available even after the native row order changes.
Enum = {EditModeLayoutType = {Account = 1, Character = 2}}
local personal = "Offhand Main - Third"
OffhandCharDB.mainhandLayout = {generatedName = personal, geometrySignature = geometry}
OffhandCharDB.mainhandLayoutsByMode = nil
data.layouts[1].layoutType = 1
data.layouts[2] = {layoutName = personal, layoutType = 2}
data.layouts[3] = {layoutName = "Offhand", layoutType = 2}
data.activeLayout = 5
local items = {}
MenuUtil = {CreateContextMenu = function(_, build)
    items = {}
    build(nil, {CreateRadio = function(_, label, checked, select, item)
        items[label] = {active = checked(item), select = function() select(item) end}
    end})
end}
local personalLabel = string.format(addon.L.PROFILE_HUD_PERSONAL, personal)
local sharedLabel = string.format(addon.L.PROFILE_HUD_SHARED, "Offhand (2)")
check:ReviewExisting()
assert(items[personalLabel].active and not items[sharedLabel].active)
assert(not items[string.format(addon.L.PROFILE_HUD_SHARED, "Offhand")], "a character row cannot masquerade as account")
items[sharedLabel].select()
assert(data.activeLayout == 5)
accept()
assert(data.activeLayout == 4 and OffhandCharDB.mainhandLayoutsByMode.standard.generatedName == personal)
check = LoadCheck()
assert(addon.Mainhand:GetCharacterSetupLayoutStatus().ready)
check:ReviewExisting()
assert(items[sharedLabel].active and not items[personalLabel].active)
items[personalLabel].select()
data.layouts[2], data.layouts[3] = data.layouts[3], data.layouts[2]
accept()
assert(data.activeLayout == 6 and OffhandCharDB.mainhandLayout.generatedName == personal)
check:ReviewExisting()
items[sharedLabel].select()
OffhandDB.sharedMainhandLayouts["Offhand (2)"].ownershipSignature = "changed"
accept()
assert(data.activeLayout == 6 and OffhandCharDB.activeProfile == profile and saves == 0)
do
    local gAddon = {}
    assert(loadfile("Core/MainhandGeometry.lua"))("Offhand", gAddon)
    assert(gAddon.MainhandGeometry.SignaturesMatch(
        "1438.2:0.0:3995.0:1390.0:3995.0:2480.0:1",
        "1439.6:0.0:3999.0:1390.0:3999.0:2480.0:1"),
        "minor manual-drag pixel jitter must still match the saved HUD geometry signature")
    assert(not gAddon.MainhandGeometry.SignaturesMatch(
        "1438.2:0.0:3995.0:1390.0:3995.0:2480.0:1",
        "0.0:0.0:2560.0:1440.0:2560.0:1440.0:0"),
        "single-screen or different-monitor geometry must not match saved spanned signature")
end
-- Companion and Manual HUD layouts can coexist in mainhandLayoutsByMode and
-- reuse must discover whichever saved layout matches the active span.
do
    local companionGeo, manualGeo = "span-companion", "span-manual"
    local companionName, manualName = "Offhand Main - Third", "Offhand Manual - Third"
    OffhandCharDB.mainhandLayoutsByMode = {
        standard = {generatedName = companionName, geometrySignature = companionGeo, ownerName = "Third"},
        standard_manual = {generatedName = manualName, geometrySignature = manualGeo, ownerName = "Third"},
    }
    OffhandCharDB.mainhandLayout = OffhandCharDB.mainhandLayoutsByMode.standard
    data.layouts[2] = {layoutName = companionName, layoutType = 2}
    data.layouts[3] = {layoutName = manualName, layoutType = 2}
    data.activeLayout = 5
    geometry = manualGeo
    addon.Viewport = {GetMetrics = function() return {isSpanned = true, companionTopology = false, manualCanvas = true} end}
    local manualStatus = addon.Mainhand:GetCharacterSetupLayoutStatus()
    assert(manualStatus.available and manualStatus.name == manualName and not manualStatus.ready,
        "switching to a Manual span must discover Offhand Manual - <Player>")
    assert(addon.Mainhand:UseExistingEditModeLayout(manualName)
        and OffhandCharDB.mainhandLayoutsByMode.standard.generatedName == companionName
        and OffhandCharDB.mainhandLayoutsByMode.standard_manual.generatedName == manualName,
        "selecting the Manual HUD layout must keep the Companion HUD layout intact")
    geometry = companionGeo
    addon.Viewport = {GetMetrics = function() return {isSpanned = true, companionTopology = true, manualCanvas = false} end}
    local compStatus = addon.Mainhand:GetCharacterSetupLayoutStatus()
    assert(compStatus.available and compStatus.name == companionName and not compStatus.ready,
        "switching back to a Companion span must discover Offhand Main - <Player>")
    addon.Viewport = nil
end
print("PASS: character choices, named personal/account selection, profile isolation, persistence and input deferral")
