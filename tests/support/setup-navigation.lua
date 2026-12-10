-- Use the same frame and popup harness as wizard-autoconfig. Recreate the
-- modules that normally load with a new UI session, retaining SavedVariables.
local addon = ...
local slash = SlashCmdList.OFFHAND
local function reloadModules()
    if addon.Wizard then addon.Wizard:Close() end
    if addon.Onboarding then addon.Onboarding:Close() end
    for _, file in ipairs({"Core/ManualCanvas.lua", "Core/ManualWindowLayout.lua", "Core/SetupPlacement.lua",
        "UI/Onboarding.lua", "UI/Wizard.lua"}) do
        assert(loadfile(file))("Offhand", addon)
    end
end
local function click(button)
    assert(button and button:IsShown() and button:IsEnabled(), "expected a visible, enabled setup action")
    button.scripts.OnClick(button)
end

OffhandDB, OffhandCharDB = {onboarding = {}}, {}
addon.db = {enabled = false, hudScale = 0.83, deckWidthRatio = 0.43}
OffhandDB.profiles = {Default = addon.db, Other = {hudScale = 0.75}}
OffhandCharDB.mainhandLayout = {generatedName = "Offhand - Test", movedSystems = 7}
addon.isLegacyWrath, addon.clientBuild, addon.isForever, C_Realm = true, "12340", false, nil
addon.HUDTransfer = nil
OffhandCompanionTopology = nil
UIParent:SetSize(3840, 1080)
UIParent:SetScale(1)
GetPhysicalScreenSize = function() return 3840, 1080 end
local reloads = 0
C_UI = {Reload = function() reloads = reloads + 1 end}
addon.IsGamepadUIEnabled = function() return false end
reloadModules()
slash("guide")
local guide = OffhandFirstLaunchFrame
click(guide.nextButton)
click(guide.tertiaryActionButton) -- Configure manually.
assert(guide.page == 3 and addon:GetOnboardingSetupMethod() == "MANUAL")
click(guide.nextButton)
click(guide.actionButton) -- Acknowledge the span.
click(guide.actionButton) -- Request a UI reload.
assert(reloads == 1 and guide.page == 4)
reloadModules()
addon.Onboarding:Open()
guide = OffhandFirstLaunchFrame
assert(guide.page == 4 and guide.nextButton:IsEnabled(), "reload should open manual placement review")
click(guide.nextButton)
local function popup(key)
    local frame = addon._gamepadSafePopup
    assert(frame and frame:IsShown() and frame.popupKey == key, "expected " .. key)
    return frame
end
click(popup("OFFHAND_CONFIRM_MANUAL_LAYOUT").accept)
assert(guide.page == 6 and addon.SetupPlacement:GetStage() == "READY",
    "manual confirmation must lead to the calibration handoff")
click(guide.nextButton)
local wizard = OffhandSetupWizardFrame
assert(wizard:IsShown() and wizard.step == 1 and not guide:IsShown())
click(wizard.finishBtn)
assert(wizard.step == 2 and OffhandCharDB.wizardProgressStep == 2
    and addon:GetOnboardingResumeStep() == 6 and not addon:IsSetupComplete())
local checkpoint = addon:GetPlacementCheckpoint()
local canvasID = assert(next(OffhandDB.manualCanvases), "manual confirmation must save a canvas")
local function checkCalibration()
    assert(OffhandDB.manualCanvases[canvasID].confirmed
        and OffhandDB.manualCanvases[canvasID].referenceWidth == 3840
        and OffhandDB.profiles.Default == addon.db and addon.db.enabled
        and addon.db.hudScale == 0.83 and addon.db.deckWidthRatio == 0.43
        and OffhandDB.profiles.Other.hudScale == 0.75
        and OffhandCharDB.mainhandLayout.generatedName == "Offhand - Test"
        and OffhandCharDB.mainhandLayout.movedSystems == 7,
        "returning or restarting must preserve the committed manual canvas, profiles and character HUD")
end
checkCalibration()
slash("guide")
assert(guide:IsShown() and guide.page == 1 and not wizard:IsShown(),
    "/offhand guide looped back to the unfinished manual calibration")
assert(guide.nextButton:GetText() == addon.L.ONBOARD_RESUME_CALIBRATION
    and guide.actionButton:GetText() == addon.L.ONBOARD_RESTART_GUIDE)
addon.Onboarding:Open() -- A delayed login handoff can arrive after the slash command.
assert(guide:IsShown() and not wizard:IsShown() and OffhandCharDB.wizardProgressStep == 2,
    "a late automatic open must leave the player's explicit choice available")
click(guide.actionButton)
click(popup("OFFHAND_RESTART_GUIDE").cancel)
assert(guide:IsShown() and guide.page == 1 and OffhandCharDB.wizardProgressStep == 2
    and addon:GetPlacementCheckpoint() == checkpoint and addon:GetOnboardingResumeStep() == 6
    and addon:GetOnboardingSetupMethod() == "MANUAL" and not addon:IsSetupComplete())
checkCalibration()

-- Cancelling on the explicit guide must still allow the automatic login path
-- to use the existing cursor. A reload-recovery cursor has priority on Continue.
reloadModules()
addon.Onboarding:Open()
wizard = OffhandSetupWizardFrame
assert(wizard:IsShown() and wizard.step == 2 and not OffhandFirstLaunchFrame:IsShown())
OffhandCharDB.wizardRecoveryStep = 3
slash("setup")
guide = OffhandFirstLaunchFrame
assert(guide:IsShown() and not wizard:IsShown() and OffhandCharDB.wizardRecoveryStep == 3)
click(guide.nextButton)
assert(wizard:IsShown() and wizard.step == 3 and not guide:IsShown()
    and not OffhandCharDB.wizardRecoveryStep and OffhandCharDB.wizardProgressStep == 3)
click(wizard.restartGuideButton)
click(popup("OFFHAND_RESTART_GUIDE").cancel)
assert(wizard:IsShown() and wizard.step == 3 and addon:GetPlacementCheckpoint() == checkpoint)

local inCombat = false
InCombatLockdown = function() return inCombat end
slash("guide restart")
local confirm = popup("OFFHAND_RESTART_GUIDE")
inCombat = true
click(confirm.accept)
assert(OffhandCharDB.wizardProgressStep == 3 and addon:GetPlacementCheckpoint() == checkpoint
    and wizard:IsShown() and not guide:IsShown(), "combat starting after the prompt must prevent a restart")
inCombat = false
OffhandCharDB.manualWindowLayoutDraft = {checkpoint = checkpoint, mainWidth = 1920, mainHeight = 1080}
slash("guide restart")
click(popup("OFFHAND_RESTART_GUIDE").accept)
assert(guide:IsShown() and not wizard:IsShown() and guide.page == 1
    and guide.nextButton:GetText() == addon.L.ONBOARD_BEGIN, "restart should show the fresh Welcome page")
assert(not addon:GetOnboardingSetupMethod() and not OffhandCharDB.wizardProgressStep
    and not OffhandCharDB.wizardRecoveryStep, "restart must clear the previous method and calibration cursors")
assert(not OffhandCharDB.manualWindowLayoutDraft and (addon:GetPlacementCheckpoint() or "") == "",
    "restart must remove the old layout draft and checkpoint")
assert(not addon:IsSetupComplete() and addon:IsWelcomeDismissed(), "restart should preserve onboarding flags")
checkCalibration()
assert(addon.ManualCanvas:GetGeometryPreference() == "MANUAL", "the previous live layout must still work")

reloadModules()
addon.Onboarding:Open()
guide = OffhandFirstLaunchFrame
assert(guide:IsShown() and guide.page == 1 and not addon:GetOnboardingSetupMethod())
click(guide.nextButton)
assert(guide.page == 2 and not guide.methodDetails and guide.actionButton:IsShown()
    and guide.secondaryActionButton:IsShown() and guide.tertiaryActionButton:IsShown())
reloadModules()
addon.Onboarding:Open()
guide = OffhandFirstLaunchFrame
assert(guide:IsShown() and guide.page == 2 and guide.tertiaryActionButton:IsShown()
    and not addon:GetOnboardingSetupMethod(), "an unchosen method must survive a reload on the chooser")
click(guide.actionButton) -- Choose Companion instead of the original manual route.
assert(addon:GetOnboardingSetupMethod() == "COMPANION" and guide.methodDetails == "COMPANION"
    and addon.ManualCanvas:GetGeometryPreference() == "AUTO")
click(guide.actionButton) -- Already installed.
assert(guide.page == 3)
reloadModules()
addon.Onboarding:Open()
guide = OffhandFirstLaunchFrame
assert(guide:IsShown() and guide.page == 3 and addon:GetOnboardingSetupMethod() == "COMPANION"
    and not OffhandCharDB.wizardProgressStep, "reload must resume the newly selected Companion workflow")
slash("calibrate")
wizard = OffhandSetupWizardFrame
assert(wizard:IsShown() and wizard.recoveryReason == "span")
click(wizard.restartGuideButton)
click(popup("OFFHAND_RESTART_GUIDE").cancel)
assert(wizard:IsShown() and wizard.recoveryReason == "span" and addon:GetOnboardingSetupMethod() == "COMPANION",
    "cancelling on span recovery must leave its placement gate intact")
checkCalibration()

-- Completed users can revisit method selection even with a valid bridge
-- already loaded, and that visit must not rearm first-run setup.
addon:MarkSetupComplete()
OffhandCompanionTopology = {schema = 1, mode = "DUAL_DISPLAY", physicalWidth = 3840, physicalHeight = 1080,
    game = {x = 0, y = 0, width = 1920, height = 1080},
    workspace = {x = 1920, y = 0, width = 1920, height = 1080}}
assert(addon.Viewport:GetMetrics().companionTopology)
slash("calibrate")
wizard = OffhandSetupWizardFrame
assert(wizard:IsShown() and wizard.step == 1)
click(wizard.restartGuideButton)
click(popup("OFFHAND_RESTART_GUIDE").accept)
assert(guide:IsShown() and guide.page == 1 and not addon:GetOnboardingSetupMethod() and addon:IsSetupComplete())
click(guide.nextButton)
assert(guide.page == 2 and guide.tertiaryActionButton:IsShown() and not addon:GetOnboardingResumeStep()
    and addon:IsSetupComplete(), "an available bridge must not skip method selection or reopen completed setup on login")
checkCalibration()
print("PASS: manual setup, explicit guide, calibration resume and confirmed method restart across reloads")

-- Exercise the shared entry points with the runtime flags used by each UI family.
-- A missing span and an unfinished calibration should still leave the header usable.
OffhandCompanionTopology = nil
UIParent:SetSize(1920, 1080)
GetPhysicalScreenSize = function() return 1920, 1080 end
for _, client in ipairs({
    {name = "Retail", interface = 120200, retail = true},
    {name = "Classic progression", interface = 50504},
    {name = "Classic Era", interface = 11509, era = true},
    {name = "Forever", interface = 16001, forever = true},
    {name = "Wrath", interface = 30300, wrath = true},
    {name = "CoA", interface = 30300, wrath = true, realm = {}},
    {name = "Retail on macOS", interface = 120200, retail = true, mac = true},
}) do
    OffhandDB = {onboarding = {setupMethod = "MANUAL", resumeStep = 6}}
    OffhandCharDB = {wizardProgressStep = 2}
    addon.db = {enabled = true}
    addon.tocVersion, addon.clientBuild = client.interface, client.wrath and "12340" or nil
    addon.isRetail, addon.isClassicEra = client.retail, client.era
    addon.isLegacyWrath, addon.isForever, C_Realm = client.wrath, client.forever, client.realm
    IsMacClient = function() return client.mac == true end
    reloadModules()
    slash("guide")
    guide = OffhandFirstLaunchFrame
    assert(guide:IsShown() and guide.page == 1
        and guide.nextButton:GetText() == addon.L.ONBOARD_RESUME_CALIBRATION, client.name)
    assert(guide.smallerButton and guide.largerButton, client.name .. " guide resize controls missing")
    guide.GetTop = function() return 900 end
    local initial = guide:GetScale()
    click(guide.smallerButton)
    assert(guide:GetScale() < initial and OffhandCharDB.wizardProgressStep == 2, client.name)
    click(guide.largerButton)
    assert(math.abs(guide:GetScale() - initial) < 0.001 and UIParent:GetScale() == 1, client.name)
    slash("guide restart")
    click(popup("OFFHAND_RESTART_GUIDE").cancel)
    assert(OffhandCharDB.wizardProgressStep == 2 and guide:IsShown(), client.name)
    slash("guide restart")
    click(popup("OFFHAND_RESTART_GUIDE").accept)
    assert(guide:IsShown() and guide.page == 1 and not OffhandCharDB.wizardProgressStep
        and not addon:GetOnboardingSetupMethod(), client.name)
end
print("PASS: guide resize, resume and restart across supported client families")
