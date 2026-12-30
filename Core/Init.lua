--[[
    Offhand: Multi-Monitor Setup Addon
    Core/Init.lua: Addon initialization, namespace, event dispatcher, and combat-safe queue
--]]

local addonName, Offhand = ...
_G.Offhand = Offhand

-- Forever's binding UI resolves a binding header through HEADER_<token>,
-- while other clients use BINDING_HEADER_<token>. Bindings.xml is discovered
-- independently of the TOC, so establish a stable brand label before the
-- localized Options module refreshes both globals later in addon loading.
_G.HEADER_OFFHAND = _G.HEADER_OFFHAND or "Offhand"
_G.BINDING_HEADER_OFFHAND = _G.BINDING_HEADER_OFFHAND or "Offhand"

Offhand.name = addonName
local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
Offhand.version = (getMetadata and getMetadata(addonName, "Version")) or "1.0.0"
-- Public addon release identity and Companion compatibility are independent.
-- Addon-only releases may advance X-Offhand-Release while keeping the same
-- Companion protocol and minimum version.
Offhand.companionVersion = (getMetadata and getMetadata(addonName, "X-Offhand-Companion-Version"))
    or Offhand.version
Offhand.companionProtocol = tonumber(
    (getMetadata and getMetadata(addonName, "X-Offhand-Companion-Protocol")) or "")
Offhand.companionMinVersion =
    (getMetadata and getMetadata(addonName, "X-Offhand-Companion-Min-Version")) or ""
Offhand.companionRelease = (getMetadata and getMetadata(addonName, "X-Offhand-Companion-Release"))
    or ""
Offhand.release = (getMetadata and getMetadata(addonName, "X-Offhand-Release"))
    or (getMetadata and getMetadata(addonName, "X-Offhand-Addon-Release")) or ""
local betaNumber = Offhand.release:match("^beta%.(%d+)$")
Offhand.releaseDisplay = betaNumber and ("Beta " .. betaNumber) or Offhand.release
Offhand.fullVersion = Offhand.version .. (Offhand.release ~= "" and ("-" .. Offhand.release) or "")
Offhand.candidate = getMetadata and (getMetadata(addonName, "X-Offhand-Candidate")
    or getMetadata(addonName, "X-Offhand-Test-Build"))
local companionBetaNumber = Offhand.companionRelease:match("^beta%.(%d+)$")
Offhand.companionReleaseDisplay = companionBetaNumber
    and ("Beta " .. companionBetaNumber) or Offhand.companionRelease
Offhand.companionFullVersion = Offhand.companionVersion
    .. (Offhand.companionRelease ~= "" and ("-" .. Offhand.companionRelease) or "")
Offhand.companionVersionDisplay = "v" .. Offhand.companionVersion
    .. (Offhand.companionReleaseDisplay ~= "" and (" " .. Offhand.companionReleaseDisplay) or "")
local companionArchiveName = Offhand.companionFullVersion == "2.1.2-beta.20"
    and "Offhand-Companion.zip"
    or ("Offhand-Companion-v" .. Offhand.companionFullVersion .. ".zip")
Offhand.companionStoreUrl = "https://apps.microsoft.com/detail/9PL4PW84Q90W"
Offhand.companionPortableDownloadUrl = "https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/download/v"
    .. Offhand.companionFullVersion .. "/" .. companionArchiveName
-- Player-facing setup actions recommend the signed, managed Store package.
-- Keep the versioned GitHub URL above for portable and Linux/Wine guidance.
Offhand.companionDownloadUrl = Offhand.companionStoreUrl
Offhand.companionPlatforms = {
    { label = "Windows · Microsoft Store", url = Offhand.companionStoreUrl },
    { label = "Linux · GitHub", url = "https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/main/Companion/Linux#install" },
}
-- The addon only links to Microsoft's documentation. It does not inspect or
-- depend on PowerToys; FancyZones is one optional way to place the WoW window.
Offhand.powerToysDownloadUrl = "https://aka.ms/getPowerToys"
Offhand.websiteUrl = "https://offhandwow.com/"
Offhand.discordUrl = "https://discord.gg/J2P3SM6pAY"
Offhand.modules = {}
Offhand.callbacks = {}

-- Initialize L table early
Offhand.L = Offhand.L or setmetatable({}, { __index = function(t, key) return key end })

-- Client flavor detection
local clientVersion, clientBuild, clientBuildDate, tocVersion = GetBuildInfo()
Offhand.clientVersion = tostring(clientVersion or "unknown")
Offhand.clientBuild = tostring(clientBuild or "unknown")
Offhand.clientBuildDate = tostring(clientBuildDate or "unknown")
Offhand.tocVersion = tocVersion
Offhand.isLegacyWrath = tocVersion >= 30000 and tocVersion < 30400
local hasProjectIdentity = WOW_PROJECT_ID ~= nil
Offhand.isClassicEra = (hasProjectIdentity and WOW_PROJECT_CLASSIC ~= nil
    and WOW_PROJECT_ID == WOW_PROJECT_CLASSIC) or Offhand.isLegacyWrath
Offhand.isRetail = hasProjectIdentity and WOW_PROJECT_MAINLINE ~= nil
    and WOW_PROJECT_ID == WOW_PROJECT_MAINLINE or false
-- Forever uses a distinct interface branch, but Edit Mode ownership itself is
-- capability-detected below because Retail, Classic and Anniversary expose
-- different subsets and load timing.
Offhand.isForever = tocVersion >= 16000 and tocVersion < 17000

-- SavedVariables are available before addon files execute. Preserve the exact
-- tables the client loaded before ForeverState.lua runs: older Companion
-- snapshots assigned their bridge tables unconditionally, which could replace
-- newer same-session changes on /reload. Config chooses between these captured
-- disk tables and a genuinely new cold-start bridge snapshot.
if Offhand.isForever then
    Offhand.foreverDiskSavedVariables = {
        account = OffhandDB,
        character = OffhandCharDB,
        layouts = OffhandLayoutDB,
    }
end

-- Formatted chat printing
local function FormatChatMessage(msg, ...)
    local count = select("#", ...)
    if count == 0 then return msg end
    local args = {...}
    -- Read-only diagnostics routinely encounter unavailable client CVars. A
    -- missing optional value must not abort the rest of /offhand diag.
    for index = 1, count do
        if args[index] == nil then args[index] = "unavailable" end
    end
    local ok, formatted = pcall(string.format, msg, unpack(args, 1, count))
    return ok and formatted or tostring(msg) .. " [format unavailable]"
end

function Offhand:Print(msg, ...)
    msg = FormatChatMessage(msg, ...)
    local frame = DEFAULT_CHAT_FRAME or (ChatFrame1 and ChatFrame1:IsShown() and ChatFrame1)
    if frame then
        frame:AddMessage("|cff00e5ff[Offhand]|r " .. tostring(msg))
    end
end

function Offhand:Debug(msg, ...)
    local db = (OffhandDB or OffhandDB)
    if db and db.debugMode then
        msg = FormatChatMessage(msg, ...)
        local frame = DEFAULT_CHAT_FRAME or (ChatFrame1 and ChatFrame1:IsShown() and ChatFrame1)
        if frame then
            frame:AddMessage("|cff888888[Offhand Debug]|r " .. tostring(msg))
        end
    end
end

-- Localization table with embedded English baseline
local L = Offhand.L or setmetatable({}, {
    __index = function(t, key)
        return key
    end
})
Offhand.L = L


-- ============================================================================
-- Color Picker Helper
-- ============================================================================
function Offhand:OpenColorPicker(initialR, initialG, initialB, initialA, hasOpacity, onColorChanged)
    if not ColorPickerFrame then return end

    local function ColorCallback(restore)
        local newR, newG, newB, newA
        if restore then
            newR, newG, newB, newA = restore.r, restore.g, restore.b, restore.opacity
        else
            if ColorPickerFrame.GetColorRGB then
                newR, newG, newB = ColorPickerFrame:GetColorRGB()
            else
                newR, newG, newB = initialR, initialG, initialB
            end
            if hasOpacity then
                local opVal = (OpacitySliderFrame and OpacitySliderFrame.GetValue and OpacitySliderFrame:GetValue()) or 0
                newA = 1 - opVal
            else
                newA = initialA or 1.0
            end
        end
        if onColorChanged then
            onColorChanged(newR, newG, newB, newA)
        end
    end

    if ColorPickerFrame.SetupColorPickerAndShow then
        local info = {
            swatchFunc = function() ColorCallback() end,
            opacityFunc = function() ColorCallback() end,
            cancelFunc = function(restore) ColorCallback(restore) end,
            hasOpacity = hasOpacity or false,
            opacity = hasOpacity and (1 - (initialA or 1.0)) or 0,
            r = initialR or 1.0,
            g = initialG or 1.0,
            b = initialB or 1.0,
        }
        ColorPickerFrame:SetupColorPickerAndShow(info)
    else
        ColorPickerFrame.hasOpacity = hasOpacity or false
        ColorPickerFrame.opacity = hasOpacity and (1 - (initialA or 1.0)) or 0
        ColorPickerFrame.previousValues = {
            r = initialR or 1.0,
            g = initialG or 1.0,
            b = initialB or 1.0,
            opacity = initialA or 1.0,
        }
        ColorPickerFrame.func = function() ColorCallback() end
        ColorPickerFrame.opacityFunc = function() ColorCallback() end
        ColorPickerFrame.cancelFunc = function(restore) ColorCallback(restore) end
        if ColorPickerFrame.SetColorRGB then
            ColorPickerFrame:SetColorRGB(initialR or 1.0, initialG or 1.0, initialB or 1.0)
        end
        ColorPickerFrame:Hide()
        ColorPickerFrame:Show()
    end
end

-- ============================================================================
-- Universal Tooltip Helper
-- ============================================================================
function Offhand:SetTooltip(frame, title, text, anchor)
    if not frame then return end
    if not (title or text) then return end
    if frame.EnableMouse then frame:EnableMouse(true) end

    local oldEnter = frame.GetScript and frame:GetScript("OnEnter")
    local oldLeave = frame.GetScript and frame:GetScript("OnLeave")

    frame:SetScript("OnEnter", function(self, ...)
        if oldEnter then pcall(oldEnter, self, ...) end
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, anchor or "ANCHOR_RIGHT")
        if title and title ~= "" then
            GameTooltip:AddLine(title, 1.0, 0.82, 0.0, true)
        end
        if text and text ~= "" then
            GameTooltip:AddLine(text, 1.0, 1.0, 1.0, true)
        end
        GameTooltip:Show()
    end)

    frame:SetScript("OnLeave", function(self, ...)
        if oldLeave then pcall(oldLeave, self, ...) end
        if GameTooltip and GameTooltip:GetOwner() == self then
            GameTooltip:Hide()
        end
    end)
end

-- ============================================================================
-- Combat-Safe Queue System
-- Modifying protected frames or layout during InCombatLockdown causes Lua errors.
-- We safely queue modifications until PLAYER_REGEN_ENABLED.
-- ============================================================================
local combatQueue = {}

function Offhand:RunOrQueueCombat(action, ...)
    if not InCombatLockdown() then
        action(...)
    else
        table.insert(combatQueue, { func = action, args = { ... } })
        Offhand:Debug("Action queued for post-combat execution.")
    end
end

local function RunCombatCleanup(method, ...)
    if not method then return end
    local ok, err = pcall(method, ...)
    if not ok then Offhand:Print("|cffff3333Combat cleanup error:|r %s", tostring(err)) end
end

local function ProcessCombatQueue()
    if #combatQueue == 0 then return end
    Offhand:Debug("Processing %d combat-queued actions...", #combatQueue)
    local queueCopy = combatQueue
    combatQueue = {}
    for _, item in ipairs(queueCopy) do
        local success, err = pcall(item.func, unpack(item.args))
        if not success then
            Offhand:Print("|cffff3333Queue Execution Error:|r %s", tostring(err))
        end
    end
end

-- ============================================================================
-- Core Event Dispatcher
-- ============================================================================

-- Popup definitions are created before locale files run because Init.lua owns
-- the addon namespace. Keep a small English safety net so a partial/manual
-- installation with stale locale files never exposes localization identifiers
-- such as POPUP_COMPANION_VERSION_TEXT to the player.
local companionPopupFallbacks = {
    POPUP_COMPANION_SETUP_SAVED = "Setup is marked complete for this account. You can keep playing on one screen.",
    SPAN_WINDOW_MODE_REMEDY = "In fullscreen modes such as Fullscreen (Windowed), WoW can stretch one monitor’s image across both screens, blurring the world and text. Click Restore Window in Companion. In WoW’s Graphics settings, select Windowed and apply it. Then click Span WoW Now in Companion.",
    POPUP_COMPANION_HANDOFF_TEXT = "Your addon and Companion versions may already be correct. Offhand has not loaded matching display geometry. In Companion, check your displays and Mainhand, then click Span WoW Now.",
    POPUP_COMPANION_TOPOLOGY_TEXT = "The loaded layout does not match this WoW window. Restore the intended span in Companion, or select your new displays and Mainhand and click Span WoW Now.",
    POPUP_COMPANION_VERSION_TEXT = "|cffffd100Companion version mismatch|r\n\nThis display layout was created by Companion %s, but this addon requires %s. Update Companion, span WoW again, and type /reload.\n\nCopy the official download address below:",
    FOREVER_SINGLE_SCREEN_COMPANION_HINT = "If WoW shrank after spanning, type /reload and wait before clicking Span WoW Now again. Reload after spanning only when the layout is new, changed or not loaded in WoW. Restore Window and Span WoW Now can reuse the same loaded layout without another reload or calibration.",
    FOREVER_SINGLE_SCREEN_COMPANION_RELOAD_BUTTON_HINT = "If WoW shrank after spanning, click %s below and wait before clicking Span WoW Now again. Reload after spanning only when the layout is new, changed or not loaded in WoW. Restore Window and Span WoW Now can reuse the same loaded layout without another reload or calibration.",
    POPUP_COMPANION_LAYOUT_RELOAD_HINT = "After spanning, use %s only if the layout is new, changed or not loaded in WoW. Reusing the same loaded layout needs no additional reload or calibration.",
    POPUP_BTN_GOT_IT = "Got it",
}

local function CompanionPopupLocale(key)
    local value = Offhand.L and Offhand.L[key]
    if type(value) ~= "string" or value == "" or value == key then
        return companionPopupFallbacks[key] or key
    end
    return value
end

StaticPopupDialogs["OFFHAND_COMPANION_HANDOFF_NOTICE"] = {
    text = CompanionPopupLocale("POPUP_COMPANION_HANDOFF_TEXT"),
    button1 = CompanionPopupLocale("POPUP_BTN_GOT_IT"),
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["OFFHAND_COMPANION_TOPOLOGY_WARNING"] = {
    text = CompanionPopupLocale("POPUP_COMPANION_TOPOLOGY_TEXT"),
    button1 = CompanionPopupLocale("POPUP_BTN_GOT_IT"),
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

local function DismissWindowModeWarning()
    Offhand._windowModeWarningDismissed = true
end

StaticPopupDialogs["OFFHAND_COMPANION_WINDOW_MODE_WARNING"] = {
    text = CompanionPopupLocale("SPAN_WINDOW_MODE_REMEDY"),
    button1 = CompanionPopupLocale("POPUP_BTN_GOT_IT"),
    OnAccept = DismissWindowModeWarning,
    OnCancel = DismissWindowModeWarning,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["OFFHAND_COMPANION_VERSION_WARNING"] = {
    text = CompanionPopupLocale("POPUP_COMPANION_VERSION_TEXT"),
    button1 = CompanionPopupLocale("POPUP_BTN_GOT_IT"),
    hasEditBox = true,
    editBoxWidth = 260,
    OnShow = function(self)
        local eb = self.EditBox or _G[self:GetName().."EditBox"]
        if eb then
            eb:SetText(Offhand.companionDownloadUrl)
            if eb.SetCursorPosition then eb:SetCursorPosition(0) end
            if eb.ClearFocus then eb:ClearFocus() end
        end
    end,
    gamepadEditBoxText = function() return Offhand.companionDownloadUrl end,
    EditBoxOnEscapePressed = function(self)
        self:GetParent():Hide()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}


StaticPopupDialogs["OFFHAND_WELCOME_SPAN_WARNING"] = {
    text = Offhand.L["POPUP_WELCOME_WARNING_TEXT"],
    button1 = Offhand.L["POPUP_BTN_SETUP_GUIDE"],
    button2 = Offhand.L["POPUP_BTN_IGNORE"],
    OnAccept = function()
        if Offhand.MarkWelcomeDismissed then Offhand:MarkWelcomeDismissed() end
        if Offhand.Onboarding and Offhand.Onboarding.Open then Offhand.Onboarding:Open("GUIDE") end
    end,
    OnCancel = function()
        if Offhand.MarkWelcomeDismissed then Offhand:MarkWelcomeDismissed() end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["OFFHAND_CONFIRM_EXISTING_WINDOW"] = {
    text = Offhand.L["POPUP_CONFIRM_EXISTING_WINDOW_TEXT"],
    button1 = Offhand.L["BTN_REMEMBER_CURRENT_WINDOW"],
    button2 = Offhand.L["FOREVER_EDIT_MODE_NOT_NOW"],
    OnAccept = function()
        local preview = Offhand.Viewport and Offhand.Viewport.GetManualPreviewMetrics
            and Offhand.Viewport:GetManualPreviewMetrics() or nil
        local method = Offhand.GetOnboardingSetupMethod
            and Offhand:GetOnboardingSetupMethod() or "MANUAL"
        local source = method == "FANCYZONES" and "FANCYZONES" or "MANUAL"
        local ok, reason, record
        if Offhand.ManualCanvas then
            ok, reason, record = Offhand.ManualCanvas:RememberFromMetrics(preview, nil, source)
        end
        if ok then
            Offhand:Print(Offhand.L["MSG_MANUAL_CANVAS_REMEMBERED"], record.name,
                record.referenceWidth, record.referenceHeight)
            if Offhand.ApplyFullLayout then Offhand:ApplyFullLayout() end
        else
            Offhand:Print(Offhand.L["MSG_MANUAL_CANVAS_REMEMBER_FAILED"],
                tostring(reason or "unavailable"))
        end
    end,
    OnCancel = function()
        Offhand._independentWindowPromptDismissed = true
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT"] = {
    text = Offhand.L["FOREVER_SINGLE_SCREEN_LAYOUT_TEXT"],
    button1 = Offhand.L["FOREVER_USE_MODERN"],
    button2 = Offhand.L["FOREVER_KEEP_CURRENT_LAYOUT"],
    OnAccept = function(_, approval)
        if Offhand.HUD and Offhand.HUD.ApplyForeverRecoveryChoice then
            Offhand.HUD:ApplyForeverRecoveryChoice("fallback", approval)
        end
    end,
    OnCancel = function(_, approval)
        if not Offhand._suspendingLayoutRecovery and Offhand.HUD and Offhand.HUD.CancelForeverRecoveryChoice then
            Offhand.HUD:CancelForeverRecoveryChoice("fallback", approval)
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["OFFHAND_FOREVER_RESTORE_LAYOUT"] = {
    text = Offhand.L["FOREVER_RESTORE_LAYOUT_TEXT"],
    button1 = Offhand.L["FOREVER_RESTORE_SAVED_LAYOUT"],
    button2 = Offhand.L["FOREVER_KEEP_MODERN"],
    OnAccept = function(_, approval)
        if Offhand.HUD and Offhand.HUD.ApplyForeverRecoveryChoice then
            Offhand.HUD:ApplyForeverRecoveryChoice("restore", approval)
        end
    end,
    OnCancel = function()
        if not Offhand._suspendingLayoutRecovery and Offhand.HUD and Offhand.HUD.CancelForeverRecoveryChoice then
            Offhand.HUD:CancelForeverRecoveryChoice("restore")
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["OFFHAND_FOREVER_EDIT_MODE_CONTROLS"] = {
    text = Offhand.L["FOREVER_EDIT_MODE_CONTROLS_TEXT"],
    button1 = Offhand.L["FOREVER_EDIT_MODE_BRING_TO_MAINHAND"],
    button2 = Offhand.L["FOREVER_EDIT_MODE_NOT_NOW"],
    OnAccept = function()
        Offhand._foreverEditModeControlsStaticPopupShown = nil
        if Offhand.HUD and Offhand.HUD.BringForeverEditModeControlsToMainhand then
            Offhand.HUD:BringForeverEditModeControlsToMainhand()
        end
    end,
    OnCancel = function()
        Offhand._foreverEditModeControlsStaticPopupShown = nil
        if Offhand.HUD and Offhand.HUD.DismissForeverEditModeControlsPrompt then
            Offhand.HUD:DismissForeverEditModeControlsPrompt()
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["OFFHAND_FOREVER_PARTY_FRAME_RECOVERY"] = {
    text = Offhand.L["FOREVER_PROTECTED_HUD_RECOVERY_TEXT"],
    button1 = Offhand.L["PROTECTED_HUD_RECOVERY_REPAIR"],
    button2 = Offhand.L["FOREVER_EDIT_MODE_NOT_NOW"],
    OnAccept = function()
        local ok, value, moved
        if Offhand.HUD and Offhand.HUD.RepairProtectedHUDLayout then
            ok, value, moved = Offhand.HUD:RepairProtectedHUDLayout()
        end
        if ok then
            Offhand:Print(Offhand.L["MAINHAND_LAYOUT_CREATED"], tostring(value), moved or 0)
        elseif value == "repair-system" then
            Offhand:Print(Offhand.L["HUD_FAILURE_REPAIR"])
        elseif value == "maximum" then
            Offhand:Print(Offhand.L["MAINHAND_LAYOUT_MAXIMUM"])
            if Offhand.Wizard and Offhand.Wizard.OpenLayoutCapacityRecovery then
                Offhand.Wizard:OpenLayoutCapacityRecovery()
            end
        else
            Offhand:Print(Offhand.L["MAINHAND_LAYOUT_FAILED"], tostring(value or "unavailable"))
        end
    end,
    OnCancel = function()
        if Offhand.HUD and Offhand.HUD.DismissForeverPartyFrameRecoveryPrompt then
            Offhand.HUD:DismissForeverPartyFrameRecoveryPrompt()
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

function Offhand:RefreshRestoredHUDLayout(restoredName, refresh)
    if Offhand.isForever and not refresh and not (Offhand.Mainhand and Offhand.Mainhand.CanRefreshRestoredLayout
        and Offhand.Mainhand:CanRefreshRestoredLayout(restoredName)) then return end
    local ok, value, moved, activation
    if Offhand.Mainhand and Offhand.Mainhand.CreateOrUpdateEditModeLayout then
        ok, value, moved, activation = Offhand.Mainhand:CreateOrUpdateEditModeLayout(refresh and {refreshModern=refresh})
    end
    -- The final click-time preflight checks that the player has not
    -- dismissed the offer. Mark it handled only after the transaction.
    Offhand._mainhandLayoutAttentionDismissed = true
    if ok then
        if activation == "preset" then
            Offhand:Print(Offhand.L["MAINHAND_GAMEPAD_PRESET_APPLIED"], moved or 0)
        else
            Offhand:Print(Offhand.L["MAINHAND_LAYOUT_CREATED"], tostring(value), moved or 0)
        end
        if activation == "select" and Offhand.Mainhand.PromptManualLayoutSelection then
            Offhand.Mainhand:PromptManualLayoutSelection(value)
        elseif activation ~= "applied" and Offhand.Mainhand.PromptReload then
            Offhand.Mainhand:PromptReload()
        end
    elseif value == "maximum" then
        Offhand:Print(Offhand.L["MAINHAND_LAYOUT_MAXIMUM"])
    else
        Offhand:Print(Offhand.L["MAINHAND_LAYOUT_FAILED"], tostring(value or "unavailable"))
    end
    return true
end

StaticPopupDialogs["OFFHAND_MAINHAND_LAYOUT_ATTENTION"] = {
    text = Offhand.L["WIZARD_STEP_5_BODY"],
    button1 = Offhand.L["MAINHAND_LAYOUT_CREATE"],
    button2 = Offhand.L["FOREVER_EDIT_MODE_NOT_NOW"],
    OnAccept = function(_, restoredName)
        Offhand:RefreshRestoredHUDLayout(restoredName)
    end,
    OnCancel = function()
        Offhand._mainhandLayoutAttentionDismissed = true
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["OFFHAND_HUD_SETUP_REMINDER"] = {
    text = Offhand.L["HUD_SETUP_REMINDER_TEXT"],
    button1 = Offhand.L["HUD_SETUP_RESUME"],
    button2 = Offhand.L["HUD_SETUP_DECLINE"],
    OnAccept = function()
        Offhand._hudSetupReminderShown = true
        if Offhand.Wizard and Offhand.Wizard.OpenHUDSetup then Offhand.Wizard:OpenHUDSetup() end
    end,
    OnCancel = function(_, _, reason)
        Offhand._hudSetupReminderShown = true
        if reason ~= "clicked" then return end
        if type(OffhandCharDB) == "table" then
            OffhandCharDB.hudSetupReminder = nil
            OffhandCharDB.hudSetupReminderDeclined = true
            if Offhand.isForever and Offhand.ForeverPersistence and Offhand.ForeverPersistence.SaveProfileSnapshot then
                Offhand.ForeverPersistence:SaveProfileSnapshot(true)
            end
        end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

local function PositionGamepadSafeFrame(frame, metrics)
    metrics = metrics or (Offhand.Viewport and Offhand.Viewport.GetMetrics
        and Offhand.Viewport:GetMetrics())
    if metrics and metrics.isSpanned and metrics.gameWidth and metrics.gameWidth > 0
        and Offhand.UIControls and Offhand.UIControls.FitDialog then
        local scale = Offhand.UIControls.FitDialog(frame, metrics)
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT",
            (metrics.gameLeft + metrics.gameRight) / (2 * scale),
            (metrics.gameBottom + metrics.gameTop) / (2 * scale))
        return
    end
    local mainhand = Offhand.API and Offhand.API.GetMainhandFrame
        and Offhand.API.GetMainhandFrame() or nil
    frame:ClearAllPoints()
    if mainhand then
        frame:SetPoint("CENTER", mainhand, "CENTER", 0, 0)
        return
    end

    local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
        and Offhand.Viewport:GetMetrics() or nil
    if metrics and metrics.gameLeft and metrics.gameRight
        and metrics.gameBottom and metrics.gameTop then
        local parentScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
        local centerX = (metrics.gameLeft + metrics.gameRight) / 2
        local centerY = (metrics.gameBottom + metrics.gameTop) / 2
        frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT",
            centerX / parentScale, centerY / parentScale)
        return
    end
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
end

local function FormatPopupText(textValue, textArg1, textArg2)
    local text = tostring(textValue or "")
    if textArg1 == nil then return text end
    local ok, formatted
    if textArg2 ~= nil then
        ok, formatted = pcall(string.format, text, textArg1, textArg2)
    else
        ok, formatted = pcall(string.format, text, textArg1)
    end
    return ok and formatted or text
end

-- Native Gamepad UI treats every Blizzard StaticPopup as part of its protected
-- focus and binding stack. An addon-triggered popup can therefore taint
-- FrameControlsManager before it reaches a protected gamepad action. Route all
-- Offhand dialogs through one addon-owned card while that interface is active.
-- Setup confirmations also use this card in keyboard/mouse UI: Blizzard's
-- shared popup stack starts at the whole-canvas seam and then restores its TOP
-- anchor. Position our own card inside Mainhand before Show instead of moving
-- a native pooled dialog after its popup transaction.
local function GetGamepadSafePopup()
    if Offhand._gamepadSafePopup then return Offhand._gamepadSafePopup end

    local template = not Offhand.isLegacyWrath and "BackdropTemplate" or nil
    local frame = CreateFrame("Frame", "OffhandGamepadSafePopup", UIParent, template)
    frame:SetSize(520, 210)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = false, tileSize = 32, edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
    end

    local text = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    if frame.SetBackdropColor then frame:SetBackdropColor(0.035, 0.035, 0.045, 1) end
    text:SetPoint("TOP", frame, "TOP", 0, -18)
    text:SetHeight(112)
    text:SetJustifyH("CENTER")
    text:SetJustifyV("TOP")
    if text.SetWordWrap then text:SetWordWrap(true) end
    if text.SetNonSpaceWrap then text:SetNonSpaceWrap(true) end
    frame.text = text

    local editBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    editBox:SetHeight(24)
    editBox:SetPoint("BOTTOM", frame, "BOTTOM", 0, 48)
    if editBox.SetAutoFocus then editBox:SetAutoFocus(false) end
    editBox:SetScript("OnEscapePressed", function(self)
        if self.ClearFocus then self:ClearFocus() end
    end)
    frame.EditBox = editBox

    local accept = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.accept = accept

    local cancel = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.cancel = cancel
    local alternate = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.alternate = alternate

    local function Finish(handler)
        local definition, data = frame.definition, frame.data
        frame.cancelRestoreOnEscape = nil
        local beforeHide = definition and ((handler == "OnAccept" and definition.offhandAcceptBeforeHide)
            or (handler == "OnAlt" and definition.offhandAltBeforeHide))
        if beforeHide and type(definition[handler]) == "function" then
            -- Forever revokes reload's hardware-click permission when its
            -- clicked parent is hidden first. Keep this ordering opt-in so
            -- ordinary confirmation callbacks retain their existing lifecycle.
            local generation = frame.popupGeneration
            definition[handler](frame, data, "clicked")
            -- A callback may replace/reopen this same pooled card, including
            -- the same definition after an input-style or combat change.
            if frame.popupGeneration == generation and frame.definition == definition then frame:Hide() end
            return
        end
        frame:Hide()
        if definition and type(definition[handler]) == "function" then
            definition[handler](frame, data, "clicked")
        end
    end
    accept:SetScript("OnClick", function()
        if frame.popupKey == "OFFHAND_LAYOUT_BACKUP" then
            -- Refill after an accidental edit. Selection must not dismiss the dialog.
            editBox:SetText(frame.definition.gamepadEditBoxText)
            editBox:SetFocus()
            editBox:HighlightText()
            return
        end
        Finish("OnAccept")
    end)
    cancel:SetScript("OnClick", function() Finish("OnCancel") end)
    alternate:SetScript("OnClick", function() Finish("OnAlt") end)
    frame:SetScript("OnHide", function(self)
        local definition = self.definition
        local layoutReload = self.popupKey == "OFFHAND_MAINHAND_LAYOUT_RELOAD"
        local cancelRestore = self.cancelRestoreOnEscape and not Offhand._loggingOut
            and (not self.IsShown or not self:IsShown())
        self.cancelRestoreOnEscape = nil
        if self.displayEscape then
            self.displayEscape = nil
            for i = #UISpecialFrames, 1, -1 do
                if UISpecialFrames[i] == "OffhandGamepadSafePopup" then
                    table.remove(UISpecialFrames, i)
                    break
                end
            end
        end
        self.popupKey, self.definition, self.data = nil, nil, nil
        if cancelRestore then definition.OnCancel() end
        if definition and type(definition.OnHide) == "function" then
            definition.OnHide(self)
        end
        if layoutReload and Offhand.WhatsNew then Offhand.WhatsNew:RefreshForeverRecovery() end
        if Offhand._layoutRecoveryDeferred then Offhand:RefreshSetupRecoveryPriority() end
    end)
    frame:Hide()
    Offhand._gamepadSafePopup = frame
    return frame
end

function Offhand:ShowPopup(popupKey, textArg1, textArg2, data, placementBounds)
    local recoveryPopup = popupKey == "OFFHAND_CONFIRM_RECOVERY"
    local helpPopup = popupKey == "OFFHAND_SETTINGS_HELP"
    local readyPopup = popupKey == "OFFHAND_WORKSPACE_READY"
    -- Forever reuses a shared popup for CAMP. A pending display offer can
    -- taint its countdown and block CancelLogout when the timer expires.
    local displayOffer = self.isForever and popupKey == "OFFHAND_DISPLAY_SWITCH"
    -- Use the same UIParent-sized card for a plain restore as for a restore
    -- with refresh. Do not change the scale of a shared StaticPopup.
    local restoreLayout = popupKey == "OFFHAND_FOREVER_RESTORE_LAYOUT"
    local definition = StaticPopupDialogs and StaticPopupDialogs[popupKey]
    local setupPopup = popupKey == "OFFHAND_DOWNLOAD_LINK" or popupKey == "OFFHAND_POWERTOYS_LINK"
        or popupKey == "OFFHAND_SETUP_MANUAL_RELOAD"
        or popupKey == "OFFHAND_WEBSITE_LINK" or popupKey == "OFFHAND_DISCORD_LINK"
        or popupKey == "OFFHAND_STUDIO_LINK"
        or popupKey == "OFFHAND_CONFIRM_WINDOWED_MODE"
        or popupKey == "OFFHAND_RESTART_GUIDE"
        or popupKey == "OFFHAND_CONFIRM_PLACEMENT"
        or popupKey == "OFFHAND_CONFIRM_PROFILE"
        or popupKey == "OFFHAND_CONFIRM_MANUAL_LAYOUT"
        or popupKey == "OFFHAND_CONFIRM_MANUAL_LAYOUT_FOREVER"
        or popupKey == "OFFHAND_WIZARD_SKIP_MAINHAND_LAYOUT"
        or popupKey == "OFFHAND_MAINHAND_LAYOUT_RELOAD"
        or (self.isForever and popupKey == "OFFHAND_MAINHAND_LAYOUT_ATTENTION")
        or restoreLayout
        or (popupKey == "OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT" and type(data) == "table" and data.session)
        or popupKey == "OFFHAND_MAINHAND_LAYOUT_SELECT"
        or popupKey == "OFFHAND_HUD_SETUP_REMINDER"
        or popupKey == "OFFHAND_GAMEPAD_AIM"
        or popupKey == "OFFHAND_CHARACTER_SETUP"
        or popupKey == "OFFHAND_LAYOUT_BACKUP"
        or (popupKey ~= nil and Offhand.HUDTransfer and Offhand.HUDTransfer.reloadPopup == popupKey)
        or readyPopup
        or displayOffer
        or (definition and (definition.offhandSetupPopup or definition.offhandAltBeforeHide))
    if not self:IsGamepadUIEnabled() and not setupPopup and not recoveryPopup and not helpPopup then
        if StaticPopup_Show then return StaticPopup_Show(popupKey, textArg1, textArg2, data) end
        return nil
    end

    if not definition then return nil end
    local frame = GetGamepadSafePopup()
    if frame.popupKey then self:HidePopup(frame.popupKey) end
    frame.popupGeneration = (frame.popupGeneration or 0) + 1
    frame.popupKey, frame.definition, frame.data = popupKey, definition, data
    frame.text:SetJustifyH((recoveryPopup or helpPopup or readyPopup) and "LEFT" or "CENTER")
    if frame.text.SetFontObject then
        frame.text:SetFontObject(GameFontHighlight)
    end
    local message = FormatPopupText(definition.text, textArg1, textArg2)
    frame.text:SetText(message)
    frame:SetFrameStrata((setupPopup or recoveryPopup or helpPopup) and "TOOLTIP" or "FULLSCREEN_DIALOG")

    local editValue = definition.gamepadEditBoxText
    if type(editValue) == "function" then editValue = editValue() end
    local width = (editValue ~= nil or definition.button3 or message:find("\n", 1, true)) and 520 or 440
    local textWidth = width - 48
    local controls = self.UIControls
    local textHeight
    if controls and controls.FitCompactParagraph then
        textHeight = controls.FitCompactParagraph(frame.text, message, textWidth)
    else
        textHeight = 112
        frame.text:SetWidth(textWidth)
        frame.text:SetHeight(textHeight)
    end
    frame:SetSize(width, textHeight + (editValue ~= nil and 104 or 70))

    if editValue ~= nil then
        frame.EditBox:SetWidth(width - 90)
        frame.EditBox:SetText(tostring(editValue))
        if frame.EditBox.SetCursorPosition then frame.EditBox:SetCursorPosition(0) end
        if frame.EditBox.ClearFocus then frame.EditBox:ClearFocus() end
        frame.EditBox:Show()
    else
        frame.EditBox:Hide()
    end

    local buttons = {{frame.accept, definition.button1 or OKAY or "OK"}}
    frame.alternate:Hide()
    frame.cancel:Hide()
    if definition.button3 then
        buttons[#buttons + 1] = {frame.alternate, definition.button3}
    end
    if definition.button2 then
        buttons[#buttons + 1] = {frame.cancel, definition.button2}
    end
    local count, gap, total = #buttons, 10, 0
    for _, item in ipairs(buttons) do
        local button, label = item[1], item[2]
        button:SetText(label)
        local fontString = button.GetFontString and button:GetFontString()
        if fontString and fontString.SetTextScale then fontString:SetTextScale(1) end
        local labelWidth = controls and controls.MeasureSingleLine and controls.MeasureSingleLine(fontString, label)
            or #label * 7
        item.width = math.max(count == 1 and 180 or count == 2 and 132 or 112, labelWidth + 20)
        total = total + item.width
    end
    local scale = math.min(1, (textWidth - (count - 1) * gap) / total)
    local left = -(total * scale + (count - 1) * gap) / 2
    for _, item in ipairs(buttons) do
        local button = item[1]
        local buttonWidth = item.width * scale
        button:SetSize(buttonWidth, 24)
        button:ClearAllPoints()
        button:SetPoint("BOTTOM", frame, "BOTTOM", left + buttonWidth / 2, 14)
        local fontString = button.GetFontString and button:GetFontString()
        if fontString and fontString.SetTextScale then fontString:SetTextScale(scale) end
        button:Show()
        left = left + buttonWidth + gap
    end
    PositionGamepadSafeFrame(frame, placementBounds)
    -- Escape dismisses a keyboard restore just like Keep Current Layout.
    -- Button clicks, card replacement and temporary hides are handled separately.
    local backupPopup = popupKey == "OFFHAND_LAYOUT_BACKUP" or popupKey == "OFFHAND_BACKUP_HELP"
        or popupKey == "OFFHAND_CONFIRM_BACKUP"
    if (displayOffer or restoreLayout or backupPopup or recoveryPopup)
        and UISpecialFrames and not self:IsGamepadUIEnabled() then
        table.insert(UISpecialFrames, "OffhandGamepadSafePopup")
        frame.displayEscape = true
        frame.cancelRestoreOnEscape = restoreLayout
    end
    frame:Show()
    if setupPopup and not self:IsGamepadUIEnabled() and editValue ~= nil then
        if frame.EditBox.HighlightText then frame.EditBox:HighlightText() end
        if frame.EditBox.SetFocus then frame.EditBox:SetFocus() end
    end
    return frame
end

function Offhand:ShowManualReloadPrompt()
    StaticPopupDialogs.OFFHAND_SETUP_MANUAL_RELOAD = {
        text = self.L["SETUP_MANUAL_RELOAD"], button1 = self.L["BTN_CLOSE"],
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
    return self:ShowPopup("OFFHAND_SETUP_MANUAL_RELOAD")
end

function Offhand:HidePopup(popupKey)
    local frame = self._gamepadSafePopup
    if frame and frame.popupKey == popupKey then
        frame.cancelRestoreOnEscape = nil
        frame:Hide()
        return true
    end
    if not self:IsGamepadUIEnabled() and StaticPopup_Hide then
        StaticPopup_Hide(popupKey)
        return true
    end
    return false
end


function Offhand:InitializePopups()
    local windowMode = StaticPopupDialogs["OFFHAND_COMPANION_WINDOW_MODE_WARNING"]
    windowMode.text = CompanionPopupLocale("SPAN_WINDOW_MODE_REMEDY")
    windowMode.button1 = CompanionPopupLocale("POPUP_BTN_GOT_IT")
    local handoff = StaticPopupDialogs["OFFHAND_COMPANION_HANDOFF_NOTICE"]
    handoff.text = CompanionPopupLocale("POPUP_COMPANION_HANDOFF_TEXT")
    handoff.button1 = CompanionPopupLocale("POPUP_BTN_GOT_IT")
    local topology = StaticPopupDialogs["OFFHAND_COMPANION_TOPOLOGY_WARNING"]
    topology.text = CompanionPopupLocale("POPUP_COMPANION_TOPOLOGY_TEXT")
    topology.button1 = CompanionPopupLocale("POPUP_BTN_GOT_IT")
    local version = StaticPopupDialogs["OFFHAND_COMPANION_VERSION_WARNING"]
    version.text = CompanionPopupLocale("POPUP_COMPANION_VERSION_TEXT")
    version.button1 = CompanionPopupLocale("POPUP_BTN_GOT_IT")
    for _, notice in ipairs({handoff, topology, version}) do
        notice.button1 = Offhand.L["POPUP_BTN_SETUP_GUIDE"]
        notice.button2 = Offhand.L["FOREVER_EDIT_MODE_NOT_NOW"]
        notice.button3 = Offhand.L["HUD_SETUP_CALIBRATE"]
        notice.OnAccept = function()
            if Offhand.Onboarding then Offhand.Onboarding:Open("GUIDE") end
        end
        notice.OnAlt = function()
            if Offhand.Wizard then Offhand.Wizard:Open() end
        end
    end
    local reminder = StaticPopupDialogs["OFFHAND_HUD_SETUP_REMINDER"]
    reminder.text = Offhand.L["HUD_SETUP_REMINDER_TEXT"]
    reminder.button1 = Offhand.L["HUD_SETUP_RESUME"]
    reminder.button2 = Offhand.L["HUD_SETUP_DECLINE"]
    
    StaticPopupDialogs["OFFHAND_WELCOME_SPAN_WARNING"].text = Offhand.L["POPUP_WELCOME_WARNING_TEXT"]
    StaticPopupDialogs["OFFHAND_WELCOME_SPAN_WARNING"].button1 = Offhand.L["POPUP_BTN_SETUP_GUIDE"]
    StaticPopupDialogs["OFFHAND_WELCOME_SPAN_WARNING"].button2 = Offhand.L["POPUP_BTN_IGNORE"]
    local independent = StaticPopupDialogs["OFFHAND_CONFIRM_EXISTING_WINDOW"]
    independent.text = Offhand.L["POPUP_CONFIRM_EXISTING_WINDOW_TEXT"]
    independent.button1 = Offhand.L["BTN_REMEMBER_CURRENT_WINDOW"]
    independent.button2 = Offhand.L["FOREVER_EDIT_MODE_NOT_NOW"]

    local single = StaticPopupDialogs["OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT"]
    single.text = Offhand.L["FOREVER_SINGLE_SCREEN_LAYOUT_TEXT"]
    single.button1 = Offhand.L["FOREVER_USE_MODERN"]
    single.button2 = Offhand.L["FOREVER_KEEP_CURRENT_LAYOUT"]
    local restore = StaticPopupDialogs["OFFHAND_FOREVER_RESTORE_LAYOUT"]
    restore.text = Offhand.L["FOREVER_RESTORE_LAYOUT_TEXT"]
    restore.button1 = Offhand.L["FOREVER_RESTORE_SAVED_LAYOUT"]
    restore.button2 = Offhand.L["FOREVER_KEEP_MODERN"]
    local editMode = StaticPopupDialogs["OFFHAND_FOREVER_EDIT_MODE_CONTROLS"]
    editMode.text = Offhand.L["FOREVER_EDIT_MODE_CONTROLS_TEXT"]
    editMode.button1 = Offhand.L["FOREVER_EDIT_MODE_BRING_TO_MAINHAND"]
    editMode.button2 = Offhand.L["FOREVER_EDIT_MODE_NOT_NOW"]
    local partyFrame = StaticPopupDialogs["OFFHAND_FOREVER_PARTY_FRAME_RECOVERY"]
    partyFrame.text = Offhand.L["FOREVER_PROTECTED_HUD_RECOVERY_TEXT"]
    partyFrame.button1 = Offhand.L["PROTECTED_HUD_RECOVERY_REPAIR"]
    partyFrame.button2 = Offhand.L["FOREVER_EDIT_MODE_NOT_NOW"]
    local mainhandLayout = StaticPopupDialogs["OFFHAND_MAINHAND_LAYOUT_ATTENTION"]
    mainhandLayout.text = Offhand.L[self.isForever and "MAINHAND_LAYOUT_REFRESH_BODY" or "WIZARD_STEP_5_BODY"]
    mainhandLayout.button1 = Offhand.L[self.isForever and "MAINHAND_LAYOUT_REFRESH" or "MAINHAND_LAYOUT_CREATE"]
    mainhandLayout.button2 = Offhand.L["FOREVER_EDIT_MODE_NOT_NOW"]
    mainhandLayout.offhandAcceptBeforeHide = self.isForever or nil
end

local companionNoticePopups = {
    WINDOW_MODE = "OFFHAND_COMPANION_WINDOW_MODE_WARNING",
    HANDOFF = "OFFHAND_COMPANION_HANDOFF_NOTICE",
    TOPOLOGY = "OFFHAND_COMPANION_TOPOLOGY_WARNING",
    VERSION = "OFFHAND_COMPANION_VERSION_WARNING",
}

local function FrameIsShown(frame)
    if not frame or type(frame.IsShown) ~= "function" then return false end
    local ok, shown = pcall(frame.IsShown, frame)
    return ok and shown == true
end

function Offhand:IsCinematicOrMovieActive()
    if self._cinematicEventActive then return true end
    if type(InCinematic) == "function" then
        local ok, active = pcall(InCinematic)
        if ok and active then return true end
    end
    return FrameIsShown(_G.CinematicFrame) or FrameIsShown(_G.MovieFrame)
end

-- Cinematic APIs do not cover every first-character intro sequence.  Modern
-- clients can reserve keyboard input through PLAYER_CONTROL_LOST before (or
-- without) showing CinematicFrame/MovieFrame.  Keep this broader predicate
-- separate from the visual check so startup restoration and Escape persistence
-- also stay out of Blizzard's input-owned interval.
function Offhand:IsBlizzardInputReserved()
    return self._playerControlLost == true or self:IsCinematicOrMovieActive()
end

-- Retail and Forever anchor their native skip-confirmation dialogs against the
-- full bounding canvas. The dialog can be outside the visible Mainhand area.
-- Observe only the dialog's native OnShow and move that
-- already-open window into Mainhand; never consume a key or invoke Skip/Confirm.
local cinematicSkipDialogsHooked = setmetatable({}, { __mode = "k" })

local function ResolveCinematicSkipDialogs()
    local dialogs, seen = {}, {}
    local function Add(dialog, source)
        if dialog and not seen[dialog] then
            seen[dialog] = true
            dialogs[#dialogs + 1] = { frame = dialog, source = source }
        end
    end
    Add(_G.CinematicFrame and (_G.CinematicFrame.closeDialog
        or _G.CinematicFrame.CloseDialog), "CinematicFrame")
    Add(_G.MovieFrame and (_G.MovieFrame.closeDialog
        or _G.MovieFrame.CloseDialog), "MovieFrame")
    Add(_G.CinematicFrameCloseDialog, "CinematicFrameCloseDialog")
    return dialogs
end

function Offhand:CenterCinematicSkipDialog(dialog, source)
    if not (self.isForever or self.isRetail) or not self.db or not self.db.enabled
        or not dialog or not FrameIsShown(dialog)
        or not self.Viewport or not self.Viewport.GetMetrics then return false end
    if dialog.IsForbidden and dialog:IsForbidden() then return false end
    if dialog.IsProtected and dialog:IsProtected() then return false end
    local metrics = self.Viewport:GetMetrics()
    if not metrics or not metrics.isSpanned then return false end
    if not dialog.GetEffectiveScale or not dialog.ClearAllPoints or not dialog.SetPoint then
        return false
    end
    local dialogScale = dialog:GetEffectiveScale()
    local parentScale = UIParent and UIParent.GetEffectiveScale
        and UIParent:GetEffectiveScale() or nil
    if not dialogScale or dialogScale <= 0 or not parentScale or parentScale <= 0 then
        return false
    end
    local factor = parentScale / dialogScale
    local centerX = ((metrics.gameLeft or 0) + (metrics.gameRight or 0)) / 2
    local centerY = ((metrics.gameBottom or 0) + (metrics.gameTop or 0)) / 2
    dialog:ClearAllPoints()
    dialog:SetPoint("CENTER", UIParent, "BOTTOMLEFT", centerX * factor, centerY * factor)
    self._cinematicSkipDialogStatus = string.format("centered:%s@%.0f,%.0f",
        tostring(source or "unknown"), centerX, centerY)
    return true
end

function Offhand:AttachCinematicSkipDialogRecovery()
    if not (self.isForever or self.isRetail) or not self.db or not self.db.enabled then return false end
    local attached = false
    for _, candidate in ipairs(ResolveCinematicSkipDialogs()) do
        local dialog, source = candidate.frame, candidate.source
        local accessible = not (dialog.IsForbidden and dialog:IsForbidden())
            and not (dialog.IsProtected and dialog:IsProtected())
        if accessible and dialog.HookScript and not cinematicSkipDialogsHooked[dialog] then
            cinematicSkipDialogsHooked[dialog] = true
            dialog:HookScript("OnShow", function(frame)
                Offhand:CenterCinematicSkipDialog(frame, source)
            end)
            attached = true
        end
        if accessible and FrameIsShown(dialog) then
            self:CenterCinematicSkipDialog(dialog, source)
        end
    end
    if attached and not self._cinematicSkipDialogStatus then self._cinematicSkipDialogStatus = "attached" end
    return attached
end

local function ScheduleCinematicSkipDialogRecovery()
    Offhand:AttachCinematicSkipDialogRecovery()
    if C_Timer and C_Timer.After then
        -- Native playback handlers may create/show their UI later in this event.
        -- Every retry checks current enabled, span and visibility state.
        C_Timer.After(0, function() Offhand:AttachCinematicSkipDialogRecovery() end)
        C_Timer.After(0.25, function() Offhand:AttachCinematicSkipDialogRecovery() end)
    end
end

function Offhand:DeferAutomaticUIForCinematic()
    if self.WhatsNew then self.WhatsNew:Interrupt() end
    self._automaticUIPendingAfterCinematic = true
end

function Offhand:HideCompanionNotices(exceptKind)
    for kind, popupKey in pairs(companionNoticePopups) do
        if kind ~= exceptKind then
            Offhand:HidePopup(popupKey)
            if Offhand._companionNoticesShown then
                Offhand._companionNoticesShown[kind] = nil
            end
        end
    end
end

function Offhand:RefreshMainhandLayoutAttention()
    -- Gamepad recovery and automatic setup share one popup card. Let the
    -- player finish the layout recovery choice before offering setup.
    local popup = self._gamepadSafePopup
    local foreverRecoveryActive = (self.HUD and self.HUD.foreverRecoveryPromptShown)
        or (popup and (popup.popupKey == "OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT"
            or popup.popupKey == "OFFHAND_FOREVER_RESTORE_LAYOUT"))
        or (StaticPopup_Visible and (StaticPopup_Visible("OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT")
            or StaticPopup_Visible("OFFHAND_FOREVER_RESTORE_LAYOUT")))
    if foreverRecoveryActive then
        if self.CharacterSetup and self.CharacterSetup.shown then self.CharacterSetup:Hide() end
        return true
    end
    if self.CharacterSetup and self.CharacterSetup:Refresh() then return true end
    if InCombatLockdown and InCombatLockdown() then return false end
    local pendingHUD = type(OffhandCharDB) == "table"
        and (OffhandCharDB.hudSetupReminder or OffhandCharDB.mainhandLayoutDeferred)
        and not OffhandCharDB.hudSetupReminderDeclined
    if pendingHUD
        and not self._hudSetupReminderShown and self.HasBlizzardEditMode and self:HasBlizzardEditMode() then
        local library = self.EditModeLibrary
        if library and library.HandlesDisplaySetup and library:HandlesDisplaySetup() then return false end
        self._hudSetupReminderShown = true
        self:ShowPopup("OFFHAND_HUD_SETUP_REMINDER")
        return true
    end
    if Offhand.isForever or Offhand._mainhandLayoutAttentionDismissed
        or not Offhand.Mainhand or not Offhand.Mainhand.NeedsEditModeLayoutAttention then
        return false
    end
    local needed = Offhand.Mainhand:NeedsEditModeLayoutAttention()
    if needed then
        Offhand:ShowPopup("OFFHAND_MAINHAND_LAYOUT_ATTENTION")
        return true
    end
    Offhand:HidePopup("OFFHAND_MAINHAND_LAYOUT_ATTENTION")
    return false
end

function Offhand:HideResolvedSpanPrompts(metrics)
    local spanReady = metrics and metrics.isSpanned
        and (metrics.topologyStatus == "READY" or metrics.companionTopology == true
            or metrics.manualCanvas == true)
    if not spanReady then return false end
    Offhand:HidePopup("OFFHAND_WELCOME_SPAN_WARNING")
    -- Compatibility with the pre-Beta-19 download-link warning.
    Offhand:HidePopup("OFFHAND_COMPANION_WARNING")
    if metrics.companionFallbackFromManual and not Offhand._manualFallbackNoticed then
        Offhand._manualFallbackNoticed = true
        Offhand:Print("Remembered manual canvas did not match this window size; using the active Companion layout. Run /offhand wizard to switch to Companion permanently.")
    end
    return true
end

function Offhand:HasCompanionWindowModeRisk(metrics, topology, readOnly)
    if not metrics or metrics.manualCanvas or not self.Onboarding or not self.Onboarding.GetWindowedState
        or self.Onboarding:GetWindowedState() ~= "OTHER" then return false end
    if not metrics.companionTopology and metrics.topologyStatus ~= "MISMATCH" then return false end
    local method = self.GetOnboardingSetupMethod and self:GetOnboardingSetupMethod(readOnly)
    if method and method ~= "COMPANION" then return false end
    if self.ManualCanvas and self.ManualCanvas:GetGeometryPreference(readOnly) == "MANUAL" then return false end
    topology = topology or (self.Viewport and self.Viewport.GetTopologyDiagnostics and self.Viewport:GetTopologyDiagnostics())
    return topology and topology.monitorSizeReported == true or false
end

function Offhand:GetCompanionNoticeKind(metrics, recoveryPromptActive)
    if recoveryPromptActive or Offhand._displayGeometryTransitionActive or not metrics then
        return nil
    end

    if metrics.topologyStatus == "READY" then
        if metrics.companionVersionStatus == "MISMATCH" then
            return "VERSION"
        end
        if metrics.isSpanned and self:HasCompanionWindowModeRisk(metrics) then return "WINDOW_MODE" end
        return nil
    end

    if metrics.manualCanvas then return nil end

    if metrics.manualCanvasState == "EXACT_REQUIRED" then
        return self:HasCompanionWindowModeRisk(metrics) and "WINDOW_MODE" or "HANDOFF"
    end

    -- Forever has its own single-screen recovery prompt for a stale snapshot.
    if metrics.topologyStatus == "MISMATCH" then
        if Offhand.isForever then return nil end
        -- An old Companion plan can remain installed after changing to manual
        -- placement. Keep its instructions out of the single-window recovery.
        if not metrics.isSpanned and metrics.manualCanvasState == "MISMATCH"
            and Offhand.ManualCanvas and Offhand.ManualCanvas:GetGeometryPreference(true) == "MANUAL" then return nil end
        if self:HasCompanionWindowModeRisk(metrics) then return "WINDOW_MODE" end
        -- Restore Window can leave the previous span in the Companion file.
        -- A verified single-screen HUD or its Apply prompt already accounts for it.
        local library = self.EditModeLibrary
        if metrics.isSpanned == false and library and library.HandlesDisplaySetup
            and library:HandlesDisplaySetup() then return nil end
        return "TOPOLOGY"
    end

    return nil
end

function Offhand:PrepareCompanionLayoutReload(popupKey, textKey, showSavedSetup)
    local definition = StaticPopupDialogs[popupKey]
    definition.button3, definition.OnAlt, definition.offhandAltBeforeHide = nil, nil, nil
    local action = "/reload"
    if not self:IsGamepadUIEnabled() and self:GetReloadUIFunction()
        and not (InCombatLockdown and InCombatLockdown()) then
        action = self.L["ONBOARD_RELOAD_UI"]
        definition.button3 = action
        definition.offhandAltBeforeHide = true
        definition.OnAlt = function()
            local reload = Offhand:GetReloadUIFunction()
            if reload and not Offhand:IsGamepadUIEnabled()
                and not (InCombatLockdown and InCombatLockdown()) then reload()
            else Offhand:ShowManualReloadPrompt() end
        end
    end
    local guidance = CompanionPopupLocale(textKey)
    if showSavedSetup then guidance = CompanionPopupLocale("POPUP_COMPANION_SETUP_SAVED") .. "\n\n" .. guidance end
    definition.text = guidance .. "\n\n"
        .. string.format(CompanionPopupLocale("POPUP_COMPANION_LAYOUT_RELOAD_HINT"), action)
end

function Offhand:ShowCompanionNotice(kind, metrics)
    if kind and Offhand:IsBlizzardInputReserved() then
        Offhand:DeferAutomaticUIForCinematic()
        return
    end
    if not kind then
        Offhand:HideCompanionNotices()
        Offhand:HideResolvedSpanPrompts(metrics)
        return
    end
    Offhand:HideCompanionNotices(kind)
    Offhand:HideResolvedSpanPrompts(metrics)
    Offhand._companionNoticesShown = Offhand._companionNoticesShown or {}
    if Offhand._companionNoticesShown[kind] then return end
    Offhand._companionNoticesShown[kind] = true

    if kind == "WINDOW_MODE" then
        if not Offhand._windowModeWarningDismissed then Offhand:ShowPopup(companionNoticePopups[kind]) end
    elseif kind == "VERSION" then
        local dialog = StaticPopupDialogs["OFFHAND_COMPANION_VERSION_WARNING"]
        local actual = metrics and metrics.companionVersion or "unknown"
        local expected = metrics and metrics.expectedCompanionVersion
            or Offhand.companionFullVersion
        dialog.text = string.format(CompanionPopupLocale("POPUP_COMPANION_VERSION_TEXT"), actual, expected)
        Offhand:ShowPopup("OFFHAND_COMPANION_VERSION_WARNING")
    elseif kind == "TOPOLOGY" or kind == "HANDOFF" then
        local key = companionNoticePopups[kind]
        local mac = Offhand.IsMacClient and Offhand:IsMacClient() and not (metrics and metrics.companionTopology)
        if mac then
            local dialog = StaticPopupDialogs[key]
            dialog.text = Offhand.L["ONBOARD_MAC_CHOOSE_BRIEF"]
            dialog.button3, dialog.OnAlt, dialog.offhandAltBeforeHide = nil, nil, nil
        else
            local showSavedSetup = metrics and metrics.isSpanned == false and self.IsSetupComplete and self:IsSetupComplete()
            local textKey = kind == "TOPOLOGY" and "POPUP_COMPANION_TOPOLOGY_TEXT" or "POPUP_COMPANION_HANDOFF_TEXT"
            Offhand:PrepareCompanionLayoutReload(key, textKey, showSavedSetup)
        end
        Offhand:ShowPopup(key)
    end
end

function Offhand:RefreshCompanionNoticeState(metrics)
    Offhand:HideResolvedSpanPrompts(metrics)
    local setupComplete = Offhand.IsSetupComplete and Offhand:IsSetupComplete()
        or (Offhand.db and Offhand.db.firstRunComplete)
    if not Offhand.db or not Offhand.db.enabled or not setupComplete then
        Offhand:HideCompanionNotices()
        return nil
    end
    if metrics and metrics.manualCanvasState == "EXACT_REQUIRED" and Offhand.WhatsNew then
        Offhand.WhatsNew:Interrupt()
    end
    local hud = Offhand.HUD
    if hud and hud.IsForeverLayoutRecoveryHandlingSpan and hud:IsForeverLayoutRecoveryHandlingSpan(metrics) then
        Offhand:HideCompanionNotices()
        return "RECOVERY"
    end
    local kind = Offhand:GetCompanionNoticeKind(metrics)
    Offhand:ShowCompanionNotice(kind, metrics)
    local manualState = metrics and metrics.manualCanvasState
    local manual = Offhand.ManualCanvas and Offhand.ManualCanvas.GetDiagnostics
        and Offhand.ManualCanvas:GetDiagnostics() or nil
    if not kind and metrics and not metrics.companionTopology
        and not metrics.isSpanned and metrics.topologyStatus == "ABSENT"
        and manual and manual.count == 0
        and not Offhand._independentWindowPromptDismissed then
        Offhand._independentWindowPromptDismissed = true
        Offhand:ShowPopup("OFFHAND_CONFIRM_EXISTING_WINDOW")
        return "INDEPENDENT"
    end
    if not kind and metrics and not metrics.companionTopology
        and not metrics.isSpanned and manualState
        and manualState ~= "EXACT_REQUIRED" then
        local noticeKey = tostring(manualState) .. ":"
            .. tostring(metrics.physicalWidth or 0) .. "x" .. tostring(metrics.physicalHeight or 0)
        if Offhand._manualCanvasNoticeKey ~= noticeKey then
            Offhand._manualCanvasNoticeKey = noticeKey
            if manual and manual.count == 0 then
                Offhand:Print(Offhand.L["MANUAL_CANVAS_UNREMEMBERED"])
            else
                Offhand:Print(Offhand.L["MANUAL_CANVAS_MISMATCH"],
                    metrics.physicalWidth or 0, metrics.physicalHeight or 0)
            end
        end
    elseif metrics and metrics.isSpanned then
        Offhand._manualCanvasNoticeKey = nil
    end
    -- Once acknowledged, this advisory should leave character setup available.
    if kind == "WINDOW_MODE" and self._windowModeWarningDismissed then return nil end
    return kind
end

local function SetupWindowOpen()
    return (Offhand.Onboarding and Offhand.Onboarding.IsOpen and Offhand.Onboarding:IsOpen())
        or (Offhand.Wizard and Offhand.Wizard.IsOpen and Offhand.Wizard:IsOpen())
end

function Offhand:ShowControllerSpanHint(hint, metrics)
    if self._displayGeometryTransitionActive or self:IsBlizzardInputReserved() or InCombatLockdown()
        or SetupWindowOpen() or (SettingsPanel and SettingsPanel:IsShown())
        or (GameMenuFrame and GameMenuFrame:IsShown())
        or (self._gamepadSafePopup and self._gamepadSafePopup.popupKey
            and self._gamepadSafePopup.popupKey ~= "OFFHAND_GAMEPAD_AIM") then return false end
    StaticPopupDialogs.OFFHAND_GAMEPAD_AIM = {
        text = self.L[hint], button1 = self.L["BTN_CLOSE"], button2 = self.L["CONTROLLER_SPAN_WHY"],
        OnCancel = function(_, _, reason)
            if reason ~= "clicked" then return end
            StaticPopupDialogs.OFFHAND_GAMEPAD_AIM = {
                text = self.L["CONTROLLER_SPAN_EXPLANATION"], button1 = self.L["BTN_CLOSE"],
                timeout = 0, whileDead = true, hideOnEscape = true,
            }
            self:ShowPopup("OFFHAND_GAMEPAD_AIM")
        end,
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
    return self:ShowPopup("OFFHAND_GAMEPAD_AIM", nil, nil, nil, metrics)
end

function Offhand:RefreshSetupRecoveryPriority()
    local hud = self.HUD
    if not hud then return end
    if SetupWindowOpen() then
        local kind = hud.foreverRecoveryPromptShown
        if kind then
            self._layoutRecoveryDeferred = true
            hud.foreverRecoveryPromptShown = nil
            self._suspendingLayoutRecovery = true
            self:HideForeverLayoutRecoveryPrompt(kind)
            self._suspendingLayoutRecovery = nil
        end
    elseif self._layoutRecoveryDeferred and not self._layoutRecoveryRetry then
        self._layoutRecoveryRetry = true
        C_Timer.After(0, function()
            self._layoutRecoveryRetry = nil
            if SetupWindowOpen() or (self._gamepadSafePopup and self._gamepadSafePopup.popupKey)
                or self._loggingOut then return end
            self._layoutRecoveryDeferred = nil
            hud:UpdateForeverRecoveryLayout(self.Viewport:GetMetrics())
        end)
    end
end

function Offhand:ShowForeverLayoutRecoveryPrompt(kind, layoutName, fallbackName, metrics, session)
    if SetupWindowOpen() then self._layoutRecoveryDeferred = true; return false end
    self._layoutRecoveryDeferred = nil
    if Offhand:IsBlizzardInputReserved() then
        Offhand:DeferAutomaticUIForCinematic()
        return false
    end
    Offhand:HideCompanionNotices()
    Offhand:HidePopup("OFFHAND_CONFIRM_EXISTING_WINDOW")
    if Offhand.CharacterSetup then Offhand.CharacterSetup:Hide() end
    local key = kind == "restore" and "OFFHAND_FOREVER_RESTORE_LAYOUT"
        or "OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT"
    local definition = StaticPopupDialogs[key]
    local gamepad = fallbackName == "Gamepad"
    local approval
    -- Preserve StaticPopup's click ordering for a plain keyboard restore too.
    definition.offhandAcceptBeforeHide = kind == "restore" or gamepad or nil
    if session and session.temporary then
        definition.button3, definition.OnAlt, definition.offhandAltBeforeHide = nil, nil, nil
        definition.offhandAcceptBeforeHide = true
        definition.button1 = Offhand.L["BTN_APPLY_LAYOUT"]
        definition.button2 = Offhand.L["FOREVER_KEEP_CURRENT_LAYOUT"]
        definition.text = Offhand.L[kind == "restore" and "FOREVER_RESTORE_LAYOUT_TEXT" or "TEMPORARY_HUD_TEXT"]
        approval = {session=session}
    elseif kind == "fallback" then
        definition.button3, definition.OnAlt, definition.offhandAltBeforeHide = nil, nil, nil
        definition.button1 = gamepad and (_G.LAYOUT_STYLE_GAMEPAD or fallbackName) or Offhand.L["FOREVER_USE_MODERN"]
        local text = Offhand.L[gamepad and "FOREVER_GAMEPAD_SINGLE_SCREEN_LAYOUT_TEXT"
            or "FOREVER_SINGLE_SCREEN_LAYOUT_TEXT"]
        local method = Offhand.GetOnboardingSetupMethod and Offhand:GetOnboardingSetupMethod()
        local preference = Offhand.ManualCanvas and Offhand.ManualCanvas:GetGeometryPreference()
        if session and session.inactive then
            text = Offhand.L["FOREVER_INACTIVE_LAYOUT_TEXT"]
            approval = {session=session}
            definition.offhandAcceptBeforeHide = true
        elseif self:HasCompanionWindowModeRisk(metrics) then
            text = CompanionPopupLocale("SPAN_WINDOW_MODE_REMEDY") .. "\n\n" .. text
        elseif (metrics and metrics.manualCanvasState == "EXACT_REQUIRED")
            or (method == "COMPANION" and preference ~= "MANUAL") then
            local mac = Offhand.IsMacClient and Offhand:IsMacClient() and not (metrics and metrics.companionTopology)
            local hint = mac and Offhand.L["ONBOARD_MAC_CHOOSE_BRIEF"] .. "\n\n|cffffd100/offhand guide|r"
                or CompanionPopupLocale("FOREVER_SINGLE_SCREEN_COMPANION_HINT")
            if not mac and not gamepad and Offhand:GetReloadUIFunction()
                and not (InCombatLockdown and InCombatLockdown()) then
                definition.button3 = Offhand.L["ONBOARD_RELOAD_UI"]
                hint = string.format(CompanionPopupLocale("FOREVER_SINGLE_SCREEN_COMPANION_RELOAD_BUTTON_HINT"),
                    definition.button3)
                definition.offhandAltBeforeHide = true
                definition.OnAlt = function()
                    local reload = Offhand:GetReloadUIFunction()
                    if reload and not (InCombatLockdown and InCombatLockdown()) then
                        reload()
                    else
                        Offhand:ShowManualReloadPrompt()
                    end
                end
            end
            text = text .. "\n\n" .. hint
        end
        definition.text = text
    else
        definition.button3, definition.OnAlt, definition.offhandAltBeforeHide = nil, nil, nil
        definition.button1 = Offhand.L["FOREVER_RESTORE_SAVED_LAYOUT"]
        definition.button2 = Offhand.L[gamepad and "FOREVER_KEEP_CURRENT_LAYOUT" or "FOREVER_KEEP_MODERN"]
        definition.text = Offhand.L["FOREVER_RESTORE_LAYOUT_TEXT"]
        if session then
            approval = {name=layoutName, id=session.restoreLayoutID, session=session}
        end
        if (session and not session.restoreOnly) or (not session and not gamepad
            and self.Mainhand and self.Mainhand.CanRefreshRestoredLayout
            and self.Mainhand:CanRefreshRestoredLayout(layoutName, true)) then
            approval = approval or {name=layoutName, id=tonumber(OffhandCharDB.foreverEditModeRecovery.restoreLayoutID)}
            definition.text = Offhand.L["FOREVER_RESTORE_REFRESH_TEXT"]
            definition.button3 = definition.button1
            definition.button1 = Offhand.L["FOREVER_RESTORE_REFRESH"]
            definition.offhandAltBeforeHide = true
            definition.OnAlt = function()
                Offhand.HUD:ApplyForeverRecoveryChoice("restore", session and {session=session, restoreOnly=true} or false)
            end
        end
    end
    local profile = type(OffhandCharDB) == "table" and type(OffhandCharDB.activeProfile) == "string"
        and OffhandCharDB.activeProfile ~= "" and OffhandCharDB.activeProfile or "Default"
    local profileLabel = Offhand.L["POPUP_ACTIVE_PROFILE"]
    if type(profileLabel) == "string" and profileLabel:find("%s", 1, true) and type(definition.text) == "string" then
        local escaped = string.format(profileLabel, profile):gsub("%%", "%%%%")
        definition.text = definition.text .. "\n\n" .. escaped
    end
    Offhand:ShowPopup(key, layoutName or "Offhand", nil, approval)
end

function Offhand:HideForeverLayoutRecoveryPrompt(kind)
    local key = kind == "restore" and "OFFHAND_FOREVER_RESTORE_LAYOUT"
        or "OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT"
    Offhand:HidePopup(key)
end

-- Blizzard's native Gamepad UI tracks StaticPopup focus. Closing an Offhand
-- StaticPopup while Edit Mode is open can make FrameControlsManager restore
-- focus to a stale LootFrame control and fail inside FocusGamepad. Keep the
-- hardware-click recovery action, but host it in an addon-owned card that is
-- never registered with Blizzard's popup or gamepad focus stacks.
local function GetForeverGamepadEditModeControlsPrompt()
    if Offhand._foreverGamepadEditModeControlsPrompt then
        return Offhand._foreverGamepadEditModeControlsPrompt
    end

    local template = not Offhand.isLegacyWrath and "BackdropTemplate" or nil
    local frame = CreateFrame("Frame", "OffhandGamepadEditModeControlsPrompt", UIParent, template)
    frame:SetSize(440, 150)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetClampedToScreen(true)
    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
    end

    local text = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("TOPLEFT", frame, "TOPLEFT", 24, -24)
    text:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -24, -24)
    text:SetJustifyH("CENTER")
    text:SetJustifyV("TOP")
    text:SetText(Offhand.L["FOREVER_EDIT_MODE_CONTROLS_TEXT"])
    frame.text = text

    local accept = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    accept:SetSize(190, 24)
    accept:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 22, 20)
    accept:SetText(Offhand.L["FOREVER_EDIT_MODE_BRING_TO_MAINHAND"])
    accept:SetScript("OnClick", function()
        frame:Hide()
        if Offhand.HUD and Offhand.HUD.BringForeverEditModeControlsToMainhand then
            Offhand.HUD:BringForeverEditModeControlsToMainhand()
        end
    end)
    frame.accept = accept

    local cancel = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    cancel:SetSize(190, 24)
    cancel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -22, 20)
    cancel:SetText(Offhand.L["FOREVER_EDIT_MODE_NOT_NOW"])
    cancel:SetScript("OnClick", function()
        frame:Hide()
        if Offhand.HUD and Offhand.HUD.DismissForeverEditModeControlsPrompt then
            Offhand.HUD:DismissForeverEditModeControlsPrompt()
        end
    end)
    frame.cancel = cancel

    frame:Hide()
    Offhand._foreverGamepadEditModeControlsPrompt = frame
    return frame
end

function Offhand:ShowForeverEditModeControlsPrompt()
    if Offhand:IsBlizzardInputReserved() then
        Offhand:DeferAutomaticUIForCinematic()
        return
    end
    if Offhand:IsGamepadUIEnabled() then
        local frame = GetForeverGamepadEditModeControlsPrompt()
        frame.text:SetText(Offhand.L["FOREVER_EDIT_MODE_CONTROLS_TEXT"])
        frame.accept:SetText(Offhand.L["FOREVER_EDIT_MODE_BRING_TO_MAINHAND"])
        frame.cancel:SetText(Offhand.L["FOREVER_EDIT_MODE_NOT_NOW"])
        PositionGamepadSafeFrame(frame)
        frame:Show()
        return
    end
    if StaticPopup_Show then
        local popup = StaticPopup_Show("OFFHAND_FOREVER_EDIT_MODE_CONTROLS")
        Offhand._foreverEditModeControlsStaticPopupShown = popup and true or nil
        local mainhand = Offhand.API and Offhand.API.GetMainhandFrame
            and Offhand.API.GetMainhandFrame() or nil
        -- Keep Offhand's recovery choice away from Blizzard's centered modal.
        if popup and mainhand and popup.ClearAllPoints and popup.SetPoint then
            popup:ClearAllPoints()
            popup:SetPoint("TOP", mainhand, "TOP", 0, -36)
        end
    end
end

function Offhand:HideForeverEditModeControlsPrompt()
    local frame = Offhand._foreverGamepadEditModeControlsPrompt
    if frame then frame:Hide() end
    if Offhand._foreverEditModeControlsStaticPopupShown and StaticPopup_Hide then
        Offhand._foreverEditModeControlsStaticPopupShown = nil
        StaticPopup_Hide("OFFHAND_FOREVER_EDIT_MODE_CONTROLS")
    end
end

function Offhand:ShowForeverPartyFrameRecoveryPrompt(frameName)
    if Offhand:IsBlizzardInputReserved() then
        Offhand:DeferAutomaticUIForCinematic()
        return
    end
    Offhand:ShowPopup("OFFHAND_FOREVER_PARTY_FRAME_RECOVERY", frameName or "HUD")
end

function Offhand:HideForeverPartyFrameRecoveryPrompt()
    Offhand:HidePopup("OFFHAND_FOREVER_PARTY_FRAME_RECOVERY")
end

local eventFrame = CreateFrame("Frame", "OffhandEventFrame")

-- Blizzard can restore WorldFrame to the complete spanned window while an
-- in-engine cinematic starts or finishes.  The independently positioned UI
-- remains on Mainhand, but the 3D projection then centres on the monitor seam.
-- Reassert only the viewport here: a full layout pass would needlessly touch
-- panels and saved workspace state during a cinematic transition.
local cinematicViewportGeneration = 0
local cinematicViewportQueuedForCombat = false

local function ApplyCinematicViewportRecovery()
    if not Offhand.db or not Offhand.db.enabled
        or not Offhand.Viewport or not Offhand.Viewport.Apply then
        return
    end

    if InCombatLockdown() then
        if cinematicViewportQueuedForCombat then return end
        cinematicViewportQueuedForCombat = true
        Offhand:RunOrQueueCombat(function()
            cinematicViewportQueuedForCombat = false
            if Offhand.db and Offhand.db.enabled
                and Offhand.Viewport and Offhand.Viewport.Apply then
                Offhand.Viewport:Apply()
            end
        end)
        return
    end

    Offhand.Viewport:Apply()
end

local function ScheduleCinematicViewportRecovery()
    cinematicViewportGeneration = cinematicViewportGeneration + 1
    local generation = cinematicViewportGeneration

    -- The zero-delay pass runs after Blizzard's current event dispatch.  Some
    -- clients finish their cinematic teardown over later frames, so retain two
    -- short idempotent follow-ups. A newer transition supersedes older timers.
    for _, delay in ipairs({0, 0.1, 0.5}) do
        C_Timer.After(delay, function()
            if generation == cinematicViewportGeneration then
                ApplyCinematicViewportRecovery()
            end
        end)
    end
end

local function EvaluateEntryNotices(attempt)
    attempt = attempt or 1
    if Offhand:IsBlizzardInputReserved() then
        Offhand:DeferAutomaticUIForCinematic()
        if not Offhand._automaticUIRetryScheduled and C_Timer and C_Timer.After then
            Offhand._automaticUIRetryScheduled = true
            C_Timer.After(1, function()
                Offhand._automaticUIRetryScheduled = nil
                EvaluateEntryNotices(1)
            end)
        end
        return
    end
    if Offhand._displayGeometryTransitionActive and attempt < 5 then
        C_Timer.After(0.5, function()
            EvaluateEntryNotices(attempt + 1)
        end)
        return
    end
    if not Offhand.db then return end

    local resumeAutomaticUI = Offhand._automaticUIPendingAfterCinematic
    Offhand._automaticUIPendingAfterCinematic = nil
    local viewportMetrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
        and Offhand.Viewport:GetMetrics() or nil
    if resumeAutomaticUI and Offhand.HUD and Offhand.HUD.UpdateForeverRecoveryLayout then
        Offhand.HUD:UpdateForeverRecoveryLayout(viewportMetrics)
    end
    local isSpanned = viewportMetrics and viewportMetrics.isSpanned
    local w = GetScreenWidth() * UIParent:GetEffectiveScale()
    local physW = w
    if GetPhysicalScreenSize then
        pcall(function() physW = select(1, GetPhysicalScreenSize()) end)
    end
    if isSpanned == nil then
        isSpanned = not (w and physW and w <= (physW + 50))
    end

    local welcomeDismissed = Offhand.IsWelcomeDismissed and Offhand:IsWelcomeDismissed()
        or Offhand.db.firstRunComplete
    local setupComplete = Offhand.IsSetupComplete and Offhand:IsSetupComplete()
        or Offhand.db.firstRunComplete
    local onboardingResumeStep = Offhand.GetOnboardingResumeStep
        and Offhand:GetOnboardingResumeStep() or nil
    -- Setup resumes before recovery. Both precede release notes if the
    -- Companion layout still requires a matching display handoff.
    local setupAllowed = Offhand.db.automaticSetupSuppressed ~= true
    local resumingSetup = setupAllowed and onboardingResumeStep
    local showSetup = setupAllowed and (onboardingResumeStep or not welcomeDismissed or not setupComplete)
    local handoffPending = viewportMetrics and viewportMetrics.manualCanvasState == "EXACT_REQUIRED"
        and (showSetup or (Offhand.db.enabled and setupComplete))
    if not showSetup and not handoffPending and Offhand.WhatsNew
        and Offhand.WhatsNew:MaybeShow(viewportMetrics, EvaluateEntryNotices) then return end
    if showSetup then
        if (resumingSetup or handoffPending) and Offhand.WhatsNew then Offhand.WhatsNew:Interrupt() end
        Offhand:HideCompanionNotices()
        Offhand:HideResolvedSpanPrompts(viewportMetrics)
        -- Installation onboarding is deliberately independent from display
        -- calibration. A saved reload handoff takes priority over an older
        -- welcome acknowledgement. Acknowledging the welcome never substitutes
        -- for completing calibration. The disabled default must not hide this
        -- guide; explicit disable records its own suppression flag.
        if Offhand.Onboarding and Offhand.Onboarding.Open then
            Offhand.Onboarding:Open()
        elseif not isSpanned then
            Offhand:ShowPopup("OFFHAND_WELCOME_SPAN_WARNING")
        elseif Offhand.Wizard and Offhand.Wizard.Open then
            Offhand.Wizard:Open()
        else
            Offhand:Print(Offhand.L["MSG_FIRST_RUN"])
        end
    elseif Offhand.db.enabled and setupComplete then
        local companionNotice = Offhand:RefreshCompanionNoticeState(viewportMetrics)
        if not companionNotice and not (Offhand.Wizard and Offhand.Wizard.ShowPendingWorkspaceReady
            and Offhand.Wizard:ShowPendingWorkspaceReady()) then
            Offhand:RefreshMainhandLayoutAttention()
        end
    end
end

local function GetBagWindowParent(frame)
    if type(rawget(frame, 0)) == "userdata" then return frame:GetParent() end
end

local function BeginLogout()
    if Offhand._loggingOut then return end
    -- Stop runtime layout before either logout handler reaches native code.
    -- Leave temporary root scale to the next UI session. Resetting it here
    -- can reenter layout while the old UI is being destroyed.
    Offhand._loggingOut = true
    Offhand._displayGeometryGeneration = (Offhand._displayGeometryGeneration or 0) + 1
    local timer = Offhand._displayDebounceTimer
    Offhand._displayDebounceTimer = nil
    Offhand._displayGeometryTransitionActive = false
    if timer and timer.Cancel then timer:Cancel() end
end

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_LEAVING_WORLD")
if Offhand.isForever then eventFrame:RegisterEvent("WORLD_MAP_OPEN") end
eventFrame:RegisterEvent("PLAYER_LOGOUT")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:RegisterEvent("ZONE_CHANGED")
eventFrame:RegisterEvent("ZONE_CHANGED_INDOORS")
eventFrame:RegisterEvent("UI_SCALE_CHANGED")
eventFrame:RegisterEvent("DISPLAY_SIZE_CHANGED")
eventFrame:RegisterEvent("CINEMATIC_START")
eventFrame:RegisterEvent("CINEMATIC_STOP")
if Offhand.isRetail or Offhand.isForever then eventFrame:RegisterEvent("PLAY_MOVIE") end
if Offhand.isForever then
    eventFrame:RegisterEvent("INPUT_DEVICE_INTERFACE_TRANSITION")
    eventFrame:RegisterEvent("CVAR_UPDATE")
    eventFrame:RegisterEvent("PLAYER_CAMPING")
    eventFrame:RegisterEvent("PLAYER_QUITING")
end
eventFrame:RegisterEvent("PLAYER_CONTROL_LOST")
eventFrame:RegisterEvent("PLAYER_CONTROL_GAINED")

eventFrame:SetScript("OnEvent", function(self, event, arg1, ...)
    if Offhand.isForever and (event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_ENABLED")
        and Offhand.Canvas and Offhand.Canvas.QueueBackpackLayerCheck then
        Offhand.Canvas:QueueBackpackLayerCheck()
    end
    if event == "ADDON_LOADED" and arg1 == addonName then
        Offhand:InitializePopups()
        Offhand:InitializeConfig()
        if Offhand.InitializeUserMedia then Offhand:InitializeUserMedia() end
        if Offhand.InitializeThemes then Offhand:InitializeThemes() end
        if Offhand.InitializeCanvas then Offhand:InitializeCanvas() end
        if Offhand.InitializeWorkspaceBehavior then Offhand:InitializeWorkspaceBehavior() end
        if Offhand.InitializeViewport then Offhand:InitializeViewport() end
        if Offhand.InitializeSeamRedirect then Offhand:InitializeSeamRedirect() end
        if Offhand.InitializeOptions then Offhand:InitializeOptions() end

        -- Initialize child modules
        for name, module in pairs(Offhand.modules) do
            if module.Initialize then
                module:Initialize()
            end
        end

        if Offhand.Viewport and Offhand.Viewport.CheckWrathWindow then Offhand.Viewport:CheckWrathWindow() end

    elseif event == "ADDON_LOADED" and arg1 == "Blizzard_Communities" then
        if Offhand.Viewport and Offhand.Viewport.RememberForeverFonts then
            Offhand.Viewport:RememberForeverFonts(true)
        end
    elseif event == "ADDON_LOADED" and arg1 == "Offhand_UserMedia" then
        if Offhand.UserMedia and Offhand.UserMedia.Refresh then
            Offhand.UserMedia:Refresh(false)
            if Offhand.UpdateTheme then Offhand:UpdateTheme() end
            if Offhand.Options and Offhand.Options.RefreshPanel then Offhand.Options:RefreshPanel() end
        end

    elseif event == "PLAYER_LOGIN" then
        if Offhand.EnsureCharacterIdentity then Offhand:EnsureCharacterIdentity() end
        if Offhand.Mainhand and Offhand.Mainhand.InitializeLayoutBackup then Offhand.Mainhand:InitializeLayoutBackup() end
        if Offhand.WhatsNew and Offhand.WhatsNew.RememberSpanWriter then
            Offhand.WhatsNew:RememberSpanWriter()
        end
        if Offhand.Canvas and Offhand.Canvas.ResetSeparateBagVisibilityAtLogin then
            Offhand.Canvas:ResetSeparateBagVisibilityAtLogin()
        end
        if Offhand.db and Offhand.db.antiShimmer and Offhand.SetAntiShimmer then
            Offhand:SetAntiShimmer(true)
        end
        local loginMetrics = Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
        if Offhand.db and Offhand.db.enabled and (not loginMetrics or loginMetrics.isSpanned) then
            -- Unclamp chat while Offhand is active so native tab dragging can
            -- cross monitor boundaries. Disabled profiles retain Blizzard state.
            if ChatFrame1 and ChatFrame1.SetClampedToScreen
                and not (Offhand.CanvasChat and Offhand.CanvasChat.IsForeverPrimary(ChatFrame1)) then
                ChatFrame1:SetClampedToScreen(false)
                hooksecurefunc(ChatFrame1, "SetClampedToScreen", function(self, clamped)
                    if Offhand.db and Offhand.db.enabled and clamped then
                        self:SetClampedToScreen(false)
                    end
                end)
            end
            pcall(function()
                if not (Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon()) then
                    for i=1, 13 do
                        local f = _G["ContainerFrame"..i]
                        if f then f:SetUserPlaced(false) end
                    end
                    if ContainerFrameCombinedBags then
                        ContainerFrameCombinedBags:SetUserPlaced(false)
                    end
                end
                -- Forever's Blizzard Edit Mode owns these frames. Even seemingly
                -- harmless SetUserPlaced calls can taint its party-frame refresh
                -- when Edit Mode closes.
                if not Offhand.isForever then
                    if PlayerFrame then PlayerFrame:SetUserPlaced(false) end
                    if TargetFrame then TargetFrame:SetUserPlaced(false) end
                    if MinimapCluster and not (Offhand.db.savedWorkspacePositions and Offhand.db.savedWorkspacePositions["MinimapCluster"]) then
                        MinimapCluster:SetUserPlaced(false)
                    end
                end
            end)
        end
        Offhand:ApplyFullLayout()
        if Offhand.Recovery and Offhand.Recovery.RepairSettingsPanelSize then
            Offhand.Recovery:RepairSettingsPanelSize(true)
        end
        if Offhand.RawMouse and Offhand.RawMouse.Refresh then
            Offhand.RawMouse:Refresh(loginMetrics)
        end
        if Offhand.IsSetupComplete and not Offhand:IsSetupComplete() then
            Offhand:Print(L["MSG_LOADED_FIRST_RUN"], Offhand.fullVersion or Offhand.version)
        else
            Offhand:Print(L["MSG_LOADED"], Offhand.fullVersion or Offhand.version)
        end

    elseif event == "PLAYER_CAMPING" or event == "PLAYER_QUITING" then
        -- Leave only Blizzard's Cancel button during the countdown. The
        -- player can still cancel logout, so don't begin teardown here.
        local card = Offhand._gamepadSafePopup
        if card and card.popupKey == "OFFHAND_DISPLAY_SWITCH" then
            if Offhand.WhatsNew then Offhand.WhatsNew.afterRecovery = nil end
            card:Hide()
        end
    elseif event == "WORLD_MAP_OPEN" then
        -- Any earlier open takes precedence, even if closed before zone data arrives.
        if Offhand.Canvas then
            Offhand.Canvas.loginMapProfile = nil
            local pending = Offhand.Canvas.pendingZoneMap
            if pending then pending.finish() end
        end
    elseif event == "PLAYER_LEAVING_WORLD" or event == "PLAYER_LOGOUT" then
        if Offhand.isForever and Offhand.Canvas and Offhand.Canvas.ResetForeverMapZone then
            Offhand.Canvas:ResetForeverMapZone(false, event)
        end
        -- Some Forever builds dispatch PLAYER_LOGOUT, but not
        -- PLAYER_LEAVING_WORLD, during /reload. Capture once per transition so
        -- a later teardown event cannot replace the visible snapshot with an
        -- empty one after Blizzard has already hidden its panels.
        -- A second reload can interrupt the first display pass. The workspace
        -- map is still hidden until that pass consumes this profile's request.
        local pendingReloadMap = Offhand.isForever and Offhand._displayGeometryTransitionActive
            and Offhand.Canvas and Offhand.Canvas.workspaceRestorePending
            and Offhand.Canvas.reloadMapProfile == Offhand.db
        if event == "PLAYER_LOGOUT" then BeginLogout() end
        if Offhand.Canvas then
            local pending = Offhand.Canvas.pendingZoneMap
            if pending and pending.db == Offhand.db then pendingReloadMap = true end
            if pending then pending.finish(true) end
            Offhand.Canvas.loginMapProfile, Offhand.Canvas.reloadMapProfile = nil, nil
        end
        if Offhand._openPanelsCapturedForTransition then return end
        Offhand._openPanelsCapturedForTransition = true
        if Offhand.Bridges then Offhand.Bridges:PrepareTransition() end
        local transitionMetrics = Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
        local preserveWorkspaceSnapshot = Offhand.Viewport and Offhand.Viewport.IsSingleScreenRecovery
            and Offhand.Viewport:IsSingleScreenRecovery(transitionMetrics)
            or (transitionMetrics and not transitionMetrics.isSpanned
                and transitionMetrics.topologyStatus == "MISMATCH")
        if not preserveWorkspaceSnapshot and Offhand.Canvas and Offhand.Canvas.FinalizeForeverNativeBagStateForTransition then
            Offhand.Canvas:FinalizeForeverNativeBagStateForTransition()
        end
        if Offhand.CanvasBackpackState and Offhand.CanvasBackpackState.CaptureNativeBagHandoff and Offhand.Canvas then
            Offhand.CanvasBackpackState.CaptureNativeBagHandoff(Offhand.Canvas, transitionMetrics)
        end
        if not preserveWorkspaceSnapshot and Offhand.db and Offhand.db.enabled and Offhand.db.restoreWorkspaceOnReload ~= false then
            if Offhand.Bridges and Offhand.Bridges.CaptureWorkspaceState then
                Offhand.Bridges:CaptureWorkspaceState()
            end
        end
        if not preserveWorkspaceSnapshot and Offhand.db and Offhand.db.enabled and Offhand.db.savedWorkspacePositions and Offhand.db.restoreWorkspaceOnReload ~= false then
            if Offhand.CanvasBackpackState and Offhand.Canvas then
                Offhand.CanvasBackpackState.CaptureSeparateBagsForReload(Offhand.Canvas)
            end
            -- Explicit panel toggles and close buttons maintain this table while
            -- the player is active. Preserve that last known state here: on
            -- Forever, Blizzard can hide CharacterFrame and the Combined
            -- Backpack before the first teardown event reaches addons.
            Offhand.db.openWorkspacePanels = Offhand.db.openWorkspacePanels or {}
            local read = Offhand.CanvasFrameState.ReadForTransition
            for name, _ in pairs(Offhand.db.savedWorkspacePositions) do
                local frame = _G[name]
                local foreverNativeBackpack = Offhand.isForever
                    and (name == "ContainerFrame1"
                        or name == "ContainerFrameCombinedBags")
                if Offhand.CanvasPanelRegistry and Offhand.CanvasPanelRegistry.IsContextBoundPanel(name) then
                    Offhand.db.openWorkspacePanels[name] = nil
                elseif Offhand.isForever and (name == "PlayerSpellsFrame" or name == "WorldMapFrame") then
                    -- These native panels can close without going through a
                    -- tracked toggle. Sample the root's own shown flag, even
                    -- when its parent is hidden during the transition.
                    local shown = read(frame, "IsShown")
                    local waiting = name == "WorldMapFrame" and pendingReloadMap
                        and Offhand.db.openWorkspacePanels[name]
                    if shown ~= nil and not waiting then Offhand.db.openWorkspacePanels[name] = shown or nil end
                elseif not foreverNativeBackpack and read(frame, "IsVisible") then
                    Offhand.db.openWorkspacePanels[name] = true
                end
            end
            
            if Offhand.CanvasPanelLifecycle and Offhand.CanvasPanelLifecycle.CaptureTBCPanelOpenState then
                Offhand.CanvasPanelLifecycle.CaptureTBCPanelOpenState(Offhand.Canvas)
            end
            if UIParent and Offhand.Bridges and Offhand.Canvas and Offhand.Canvas.IsFrameOnWorkspace then
                for name, frame in pairs(_G) do
                    -- Match the vendor name and top-level parent before sampling
                    -- visibility. Child controls can share the window's prefix.
                    if type(name) == "string" and type(frame) == "table"
                        and Offhand.Bridges:MatchName("bagNamespace.logoutScan", name)
                        and read(frame, GetBagWindowParent) == UIParent
                        and read(frame, "IsShown") and read(frame, Offhand.Canvas.IsFrameOnWorkspace) then
                        Offhand.db.openWorkspacePanels[name] = true
                        Offhand.db.savedWorkspacePositions[name] = Offhand.db.savedWorkspacePositions[name] or {}
                    end
                end
            end
            if Offhand.ForeverPersistence then
                Offhand.ForeverPersistence:SaveOpenPanels(Offhand.db.openWorkspacePanels)
            end
        elseif not preserveWorkspaceSnapshot then
            if Offhand.db then
                Offhand.db.openWorkspacePanels = {}
                if Offhand.ForeverPersistence then
                    Offhand.ForeverPersistence:SaveOpenPanels(Offhand.db.openWorkspacePanels)
                end
            end
        end
        -- The complete Forever snapshot must be written after open-panel
        -- capture. Otherwise its older embedded visibility table wins over the
        -- newer field-specific CVar on the next /reload.
        if Offhand.ForeverPersistence and Offhand.ForeverPersistence.SaveProfileSnapshot then
            Offhand.ForeverPersistence:SaveProfileSnapshot(true)
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        if Offhand.isForever and Offhand.Canvas and Offhand.Canvas.ResetForeverMapZone then
            Offhand.Canvas:ResetForeverMapZone(true, event)
        end
        Offhand._openPanelsCapturedForTransition = false
        if Offhand.Bridges then Offhand.Bridges:BeginSession() end
        local shouldEvaluateNotices = not Offhand._hasEnteredWorld
        -- Both a fresh login and a UI reload start a workspace session. The
        -- first usable span consumes the request, even if it arrives later.
        if shouldEvaluateNotices and Offhand.isForever and Offhand.Canvas and Offhand.db
            and Offhand.db.enabled and Offhand.db.persistentWorkspacePanels ~= false
            and Offhand.db.restoreWorkspaceOnReload ~= false then
            Offhand.Canvas.workspaceRestorePending = true
            local isReloadingUI = ...
            Offhand.Canvas.loginMapProfile = arg1 == true and not isReloadingUI and Offhand.db or nil
            if isReloadingUI == true and not InCombatLockdown() then
                Offhand.Canvas.reloadMapProfile = Offhand.db
            end
        end
        Offhand._hasEnteredWorld = true
        -- Refresh viewport and layout after zone transition or loading screen
        C_Timer.After(0.5, function()
            if Offhand._loggingOut then return end
            -- The pending display pass owns layout and saved panel restoration.
            if not (Offhand.isForever and Offhand._displayGeometryTransitionActive) then
                Offhand:ApplyFullLayout()
            end
            local displayPending = Offhand.isForever and Offhand._displayGeometryTransitionActive
            if Offhand.Viewport and Offhand.Viewport.RememberForeverFonts then
                Offhand.Viewport:RememberForeverFonts()
            end
            if not displayPending and Offhand.Viewport and Offhand.Viewport.ScheduleSettledCompanionRefresh then
                Offhand.Viewport:ScheduleSettledCompanionRefresh(not shouldEvaluateNotices)
            end
            local entryMetrics = Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
            if shouldEvaluateNotices and Offhand.isForever and Offhand.ScheduleControllerSpanCheck then
                Offhand:ScheduleControllerSpanCheck()
            end
            if not displayPending and Offhand.RawMouse and Offhand.RawMouse.Refresh then
                Offhand.RawMouse:Refresh(entryMetrics)
            end
            if not displayPending and (not entryMetrics or entryMetrics.isSpanned)
                and Offhand.Canvas and Offhand.Canvas.RestorePersistentFrames then
                Offhand.Canvas:RestorePersistentFrames()
            end
            if Offhand.Canvas and Offhand.Canvas.RequestPersistentWorldMapRefocus then
                Offhand.Canvas:RequestPersistentWorldMapRefocus()
            end

            -- PLAYER_ENTERING_WORLD also fires after zone transitions. Setup
            -- guidance is a once-per-UI-session check, delayed until Companion
            -- and display-size handoffs have had time to settle.
            if shouldEvaluateNotices then
                C_Timer.After(1.0, function()
                    EvaluateEntryNotices(1)
                end)
            end
        end)

    elseif event == "INPUT_DEVICE_INTERFACE_TRANSITION" or (event == "CVAR_UPDATE"
        and type(arg1) == "string" and arg1:lower() == "inputdeviceinterfacestyle") then
        -- A fast off/on or a UI reload can precede the deferred check. Re-arm
        -- the notice when the event reports leaving the previously hinted mode.
        local style = event == "INPUT_DEVICE_INTERFACE_TRANSITION" and arg1 or tonumber((...))
        if type(style) == "number" and OffhandCharDB and Enum and Enum.InputDeviceInterfaceType then
            local hint = style == Enum.InputDeviceInterfaceType.Gamepad and "CONTROLLER_SPAN_ON_HINT" or "CONTROLLER_SPAN_OFF_HINT"
            if OffhandCharDB.controllerSpanHint ~= hint then OffhandCharDB.controllerSpanHint = nil end
        end
        Offhand:ScheduleControllerSpanCheck()
    elseif event == "PLAYER_CONTROL_LOST" then
        Offhand._playerControlLost = true
        -- PLAYER_CONTROL_LOST also fires on flight paths, fears, and charms.
        -- Defer automatic UI only when a prompt/window is actually open; any
        -- notice attempted during control loss defers itself via IsBlizzardInputReserved().
        local hasShownAutomaticUI = (Offhand.WhatsNew and Offhand.WhatsNew:IsShown())
            or (Offhand._companionNoticesShown and next(Offhand._companionNoticesShown) ~= nil)
            or (Offhand.HUD and Offhand.HUD.foreverRecoveryPromptShown)
            or (Offhand.CharacterSetup and Offhand.CharacterSetup.shown)
            or (Offhand.Onboarding and Offhand.Onboarding.IsOpen and Offhand.Onboarding:IsOpen())
            or (Offhand.Wizard and Offhand.Wizard.IsOpen and Offhand.Wizard:IsOpen())
        if hasShownAutomaticUI then
            Offhand:DeferAutomaticUIForCinematic()
        end
        Offhand:HideCompanionNotices()
        if Offhand.CharacterSetup then Offhand.CharacterSetup:Hide() end
        if Offhand.Onboarding and Offhand.Onboarding.Close then Offhand.Onboarding:Close() end
        if Offhand.Wizard and Offhand.Wizard.Close then Offhand.Wizard:Close() end

    elseif event == "PLAYER_CONTROL_GAINED" then
        Offhand._playerControlLost = nil
        if Offhand.Canvas and Offhand.Canvas.persistentRestorePendingForInput
            and Offhand.Canvas.RestorePersistentFrames then
            Offhand.Canvas:RestorePersistentFrames()
        end
        if Offhand._automaticUIPendingAfterCinematic and C_Timer and C_Timer.After then
            C_Timer.After(0.5, function() EvaluateEntryNotices(1) end)
        end

    elseif event == "PLAY_MOVIE" then
        ScheduleCinematicSkipDialogRecovery()

    elseif event == "CINEMATIC_START" or event == "CINEMATIC_STOP" then
        if event == "CINEMATIC_START" then
            Offhand._cinematicEventActive = true
            ScheduleCinematicSkipDialogRecovery()
            local welcomePending = not (Offhand.IsWelcomeDismissed and Offhand:IsWelcomeDismissed())
                or (Offhand.GetOnboardingResumeStep and Offhand:GetOnboardingResumeStep() ~= nil)
            if welcomePending or (Offhand.WhatsNew and Offhand.WhatsNew:IsShown())
                or (Offhand._companionNoticesShown and next(Offhand._companionNoticesShown))
                or (Offhand.HUD and Offhand.HUD.foreverRecoveryPromptShown)
                or (Offhand.CharacterSetup and Offhand.CharacterSetup.shown) then
                Offhand:DeferAutomaticUIForCinematic()
            end
            Offhand:HideCompanionNotices()
            if Offhand.CharacterSetup then Offhand.CharacterSetup:Hide() end
            Offhand:HideForeverEditModeControlsPrompt()
            Offhand:HidePopup("OFFHAND_WELCOME_SPAN_WARNING")
            Offhand:HidePopup("OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT")
            Offhand:HidePopup("OFFHAND_FOREVER_RESTORE_LAYOUT")
            Offhand:HidePopup("OFFHAND_FOREVER_PARTY_FRAME_RECOVERY")
            if Offhand.HUD then Offhand.HUD.foreverRecoveryPromptShown = nil end
            if Offhand.Onboarding and Offhand.Onboarding.Close then Offhand.Onboarding:Close() end
            if Offhand.Wizard and Offhand.Wizard.Close then Offhand.Wizard:Close() end
        else
            Offhand._cinematicEventActive = nil
        end
        ScheduleCinematicViewportRecovery()
        if event == "CINEMATIC_STOP" then
            C_Timer.After(0.5, function()
                if Offhand._loggingOut then return end
                local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
                    and Offhand.Viewport:GetMetrics() or nil
                if Offhand.RawMouse and Offhand.RawMouse.Refresh then
                    Offhand.RawMouse:Refresh(metrics)
                end
            end)
            if Offhand._automaticUIPendingAfterCinematic then
                C_Timer.After(0.75, function() EvaluateEntryNotices(1) end)
            end
        end

    elseif event == "ZONE_CHANGED_NEW_AREA" or event == "ZONE_CHANGED"
        or event == "ZONE_CHANGED_INDOORS" then
        local pending = Offhand.Canvas and Offhand.Canvas.pendingZoneMap
        if pending then pending.resume() end
        if Offhand.Canvas and Offhand.Canvas.RequestPersistentWorldMapRefocus then
            Offhand.Canvas:RequestPersistentWorldMapRefocus(true)
        end

    elseif event == "PLAYER_REGEN_DISABLED" then
        if Offhand.isForever and Offhand.Canvas and Offhand.Canvas.ResetForeverMapZone then
            Offhand.Canvas:ResetForeverMapZone(false)
        end
        if not Offhand._loggingOut and Offhand.Canvas and Offhand.Canvas.PrepareCombatPanelClamps then
            Offhand.Canvas:PrepareCombatPanelClamps()
        end

    elseif event == "PLAYER_REGEN_ENABLED" then
        if Offhand._loggingOut then return end
        if Offhand.Canvas then
            if Offhand.isForever then
                RunCombatCleanup(Offhand.Canvas.ResetForeverMapZone, Offhand.Canvas, true)
                local restoreBags = Offhand.Canvas.pendingNativeBagRestore
                Offhand.Canvas.pendingNativeBagRestore = nil
                if restoreBags then C_Timer.After(0.10, restoreBags) end
            end
            RunCombatCleanup(Offhand.Canvas.ReleaseCombatPanelClamps, Offhand.Canvas)
        end
        ProcessCombatQueue()
        if Offhand.WorkspaceZones and Offhand.WorkspaceZones:Layout() then
            C_Timer.After(0, function() Offhand.WorkspaceZones:Refresh() end)
        end
        if Offhand.Wizard and Offhand.Wizard.ShowPendingWorkspaceReady
            and Offhand.Wizard:ShowPendingWorkspaceReady() then return end
        if Offhand.CharacterSetup and Offhand.CharacterSetup.pendingCombat then
            Offhand:RefreshMainhandLayoutAttention()
        end

    elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
        if Offhand._loggingOut then return end
        if Offhand.Viewport and Offhand.Viewport.PrepareForeverTrackerFonts then
            Offhand.Viewport:PrepareForeverTrackerFonts()
        end
        -- A Companion span can dispatch several size/scale notifications while
        -- Blizzard is still rebuilding UIParent and Edit Mode geometry. Treat
        -- the whole burst as one transition and restore saved panels only after
        -- the final canvas dimensions have settled.
        Offhand._displayGeometryGeneration = (Offhand._displayGeometryGeneration or 0) + 1
        local generation = Offhand._displayGeometryGeneration
        Offhand._displayGeometryTransitionActive = true
        if Offhand.SpanFonts then Offhand.SpanFonts:OnDisplayChanged(false) end
        local library = Offhand.EditModeLibrary
        if library and library.DismissDisplayOffer then library:DismissDisplayOffer() end
        if Offhand._displayDebounceTimer and Offhand._displayDebounceTimer.Cancel then
            Offhand._displayDebounceTimer:Cancel()
        end
        local function FinishDisplay()
            if Offhand._loggingOut or generation ~= Offhand._displayGeometryGeneration then return end
            Offhand._displayDebounceTimer = nil
            Offhand:RunOrQueueCombat(function()
                -- Combat may delay this callback beyond another display reset.
                -- Only the newest settled generation may restore geometry.
                if generation ~= Offhand._displayGeometryGeneration then return end
                Offhand:ApplyFullLayout()
                -- Applying a scale can synchronously start another display
                -- generation. Never repair or restore against its interim size.
                if generation ~= Offhand._displayGeometryGeneration then return end
                if Offhand.Recovery and Offhand.Recovery.RepairSettingsPanelSize then
                    Offhand.Recovery:RepairSettingsPanelSize(true)
                end
                if Offhand._loggingOut or generation ~= Offhand._displayGeometryGeneration then return end
                local displayMetrics = Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
                if Offhand.RawMouse and Offhand.RawMouse.Refresh then
                    Offhand.RawMouse:Refresh(displayMetrics)
                end
                if (not displayMetrics or displayMetrics.isSpanned) and Offhand.Canvas and Offhand.Canvas.RestorePersistentFrames then
                    Offhand.Canvas:RestorePersistentFrames()
                end
                if Offhand.Canvas and Offhand.Canvas.RefreshExternalMapCoordinateFonts then
                    Offhand.Canvas:RefreshExternalMapCoordinateFonts()
                end
                if generation == Offhand._displayGeometryGeneration then
                    if displayMetrics then Offhand._settledDisplaySpanned = displayMetrics.isSpanned end
                    Offhand._displayGeometryTransitionActive = false
                    local fontRatio
                    if Offhand.Viewport and Offhand.Viewport.RefreshForeverTextSize then
                        fontRatio = Offhand.Viewport:RefreshForeverTextSize()
                        if Offhand._loggingOut or generation ~= Offhand._displayGeometryGeneration then return end
                    end
                    if Offhand.isForever and Offhand.Bridges and Offhand.Bridges.DisplaySettled then
                        Offhand.Bridges:DisplaySettled(fontRatio)
                        if Offhand._loggingOut or generation ~= Offhand._displayGeometryGeneration then return end
                    end
                    if Offhand.Viewport and Offhand.Viewport.RememberForeverFonts then
                        Offhand.Viewport:RememberForeverFonts()
                    end
                    if Offhand.SpanFonts then Offhand.SpanFonts:OnDisplayChanged(true, displayMetrics) end
                    if Offhand.isForever or (library and library.ObserveDisplay and library:HasLinks()) then
                        if Offhand.isRetail and not Offhand.isForever then
                            Offhand.Mainhand:UpdateWindowModeLayout(displayMetrics)
                        elseif Offhand.HUD and Offhand.HUD.UpdateForeverRecoveryLayout then
                            Offhand.HUD:UpdateForeverRecoveryLayout(displayMetrics)
                        end
                    end
                    if Offhand.isForever and Offhand.ScheduleControllerSpanCheck then Offhand:ScheduleControllerSpanCheck() end
                    if Offhand.ScaleRecovery then Offhand.ScaleRecovery:Refresh(displayMetrics) end
                    if Offhand.Viewport and Offhand.Viewport.ScheduleSettledCompanionRefresh then
                        Offhand.Viewport:ScheduleSettledCompanionRefresh()
                    end
                    -- The resize event reached the guide while the transition
                    -- was active. Refresh readiness only after this generation
                    -- finishes, including layout work deferred by combat.
                    if Offhand.Onboarding and Offhand.Onboarding.RefreshDisplayState then
                        Offhand.Onboarding:RefreshDisplayState()
                    end
                    local companionNotice = Offhand:RefreshCompanionNoticeState(displayMetrics)
                    if not companionNotice and Offhand.CharacterSetup then Offhand.CharacterSetup:Refresh() end
                end
            end)
        end
        local viewport = Offhand.Viewport
        local candidate = viewport and viewport.ReadSpanCandidate and viewport:ReadSpanCandidate()
        if candidate then
            local plan = _G.OffhandCompanionTopology
            Offhand._displayDebounceTimer = C_Timer.NewTimer(0.05, function()
                if Offhand._loggingOut or generation ~= Offhand._displayGeometryGeneration then return end
                if plan == _G.OffhandCompanionTopology and candidate == viewport:ReadSpanCandidate() then
                    FinishDisplay()
                else
                    Offhand._displayDebounceTimer = C_Timer.NewTimer(0.70, FinishDisplay)
                end
            end)
        else
            Offhand._displayDebounceTimer = C_Timer.NewTimer(0.75, FinishDisplay)
        end
    end
end)

-- Convenience master layout apply with reentrancy protection
local isApplyingLayout = false
local layoutPending = false

function Offhand:ApplyFullLayout(preserveGlobalScale)
    if Offhand._loggingOut or not Offhand.db then return end
    if InCombatLockdown() then
        if not layoutPending then
            layoutPending = true
            self:RunOrQueueCombat(function()
                layoutPending = false
                Offhand:ApplyFullLayout(preserveGlobalScale)
            end)
        end
        return
    end
    if isApplyingLayout then return end
    isApplyingLayout = true
    local displayPass = Offhand._displayGeometryTransitionActive and Offhand._displayGeometryGeneration

    local success, err = pcall(function()
        if Offhand.WorkspaceProfiles and Offhand.Viewport then
            Offhand.WorkspaceProfiles:SyncCompanion(Offhand.Viewport:GetMetrics())
        end
        if preserveGlobalScale ~= true and Offhand.Viewport and Offhand.Viewport.ApplyGlobalScale then
            Offhand.Viewport:ApplyGlobalScale()
        end
        if displayPass and displayPass ~= Offhand._displayGeometryGeneration then return end
        if Offhand.Bridges then Offhand.Bridges:RefreshScale() end
        if displayPass and displayPass ~= Offhand._displayGeometryGeneration then return end
        if Offhand.WorkspaceToggleKeys then Offhand.WorkspaceToggleKeys:Refresh() end
        if Offhand.UpdateViewport then
            Offhand:UpdateViewport()
        end
        if Offhand.Mainhand and Offhand.Mainhand.Update then
            Offhand.Mainhand:Update("layout")
            if Offhand.Mainhand.RefreshLeaderTools then Offhand.Mainhand:RefreshLeaderTools() end
        end
        if Offhand.RetailFullscreen and Offhand.RetailFullscreen.Apply then
            Offhand.RetailFullscreen:Apply()
        end
        if Offhand.UpdateCanvas then
            Offhand:UpdateCanvas()
        end
        if Offhand.WorkspaceScale then Offhand.WorkspaceScale:Refresh() end
        if Offhand.ZoneMap then Offhand.ZoneMap:Refresh() end
        local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
        if metrics and not displayPass and not Offhand._displayGeometryTransitionActive then
            Offhand._settledDisplaySpanned = metrics.isSpanned
        end
        if Offhand.CanvasChat and Offhand.CanvasChat.UpdateMainhandBounds then
            Offhand.CanvasChat.UpdateMainhandBounds(metrics)
        end
        if Offhand.SpanFonts then Offhand.SpanFonts:Update(metrics) end
        if Offhand.Mainhand and Offhand.Mainhand.UpdateWindowModeLayout then
            Offhand.Mainhand:UpdateWindowModeLayout(metrics)
        end
        if Offhand.MainhandCompatibility and Offhand.MainhandCompatibility.UpdateClassicNativeBar then
            Offhand.MainhandCompatibility.UpdateClassicNativeBar(metrics)
        end
        if Offhand.MainhandCompatibility and Offhand.MainhandCompatibility.UpdateClassicRightContainer then
            Offhand.MainhandCompatibility.UpdateClassicRightContainer(metrics)
        end
        if Offhand.RawMouse and Offhand.RawMouse.Update then
            Offhand.RawMouse:Update(metrics)
        end
        if Offhand.HUD and Offhand.HUD.UpdateForeverRecoveryLayout then
            Offhand.HUD:UpdateForeverRecoveryLayout(metrics)
        end
        if Offhand.Canvas and Offhand.Canvas.PrepareSingleScreenRecovery then
            Offhand.Canvas:PrepareSingleScreenRecovery(metrics)
        end
        -- An open Options/Game Menu can still carry our old spanned offset.
        -- Refresh owned menu anchors even when the current canvas is unspanned.
        if Offhand.MenuPlacement then Offhand.MenuPlacement:Refresh() end
        if not metrics or metrics.isSpanned then
            if Offhand.UpdateSeamRedirect then
                Offhand:UpdateSeamRedirect()
            end
            for _, module in pairs(Offhand.modules) do
                if module.ApplyLayout then
                    module:ApplyLayout()
                end
            end
        elseif Offhand.PopupBounds and Offhand.PopupBounds.ApplyLayout then
            -- Release tooltip clamp insets when the canvas returns to one screen.
            Offhand.PopupBounds:ApplyLayout()
        end
    end)

    if success and Offhand.WorkspaceProfiles and (not displayPass or displayPass == Offhand._displayGeometryGeneration) then
        success,err=pcall(Offhand.WorkspaceProfiles.Refresh,Offhand.WorkspaceProfiles)
    end
    if success and Offhand.WorkspaceZones and (not displayPass or displayPass == Offhand._displayGeometryGeneration) then
        success,err=pcall(Offhand.WorkspaceZones.Refresh,Offhand.WorkspaceZones)
    end
    isApplyingLayout = false
    if success and Offhand.ScaleRecovery and not displayPass then
        Offhand.ScaleRecovery:Refresh()
    end
    if not success then
        Offhand:Print(L["MSG_LAYOUT_ERROR"], tostring(err))
    end
end

-- ============================================================================
-- Primary Slash Command Registration (Registered immediately on load)
-- ============================================================================
function Offhand:ShowHUDBackupHelp(failed, active)
    local prefix = failed and L.HUD_BACKUP_FAILED or active and L.HUD_BACKUP_ACTIVE or L.HUD_BACKUP_HOW
    StaticPopupDialogs["OFFHAND_BACKUP_HELP"] = {
        text=prefix .. "\n\n" .. L.HUD_BACKUP_EXPORT .. "   /oh backup\n" .. L.HUD_BACKUP_COPY
            .. "\n\n" .. L.HUD_BACKUP_IMPORT .. "\n\n" .. L.HUD_BACKUP_SCOPE,
        button1=L.BTN_CLOSE, offhandSetupPopup=true, hideOnEscape=true, timeout=0,
    }
    self:ShowPopup("OFFHAND_BACKUP_HELP")
end

function Offhand:ShowHUDBackup()
    local text, name
    if self.Mainhand and self.Mainhand.GetOriginalLayoutExport then
        text, name = self.Mainhand:GetOriginalLayoutExport()
    end
    if not text or text == "" then return self:Print(L.LAYOUT_NOTICE_unsupported) end
    StaticPopupDialogs["OFFHAND_LAYOUT_BACKUP"] = {
        text="|cffffd100" .. L.HUD_BACKUP_TITLE .. "   %s|r\n\n" .. L.HUD_BACKUP_COPY
            .. "\n\n" .. L.HUD_BACKUP_IMPORT .. "\n\n" .. L.HUD_BACKUP_SCOPE,
        button1=L.HUD_BACKUP_SELECT, button2=L.BTN_CLOSE, gamepadEditBoxText=text,
        timeout=0, whileDead=true, hideOnEscape=true,
    }
    self:ShowPopup("OFFHAND_LAYOUT_BACKUP", name)
end

SLASH_OFFHAND1 = "/offhand"
SLASH_OFFHAND2 = "/oh"
SLASH_OFFHAND3 = "/Offhand"

SlashCmdList["OFFHAND"] = function(msg)
    local input = strtrim(msg or "")
    msg = input:lower()
    local cmd, arg = strsplit(" ", msg, 2)
    if msg == "backup" then return Offhand:ShowHUDBackup() end

    if msg == "coaspan" and Offhand.isLegacyWrath and Offhand.clientBuild == "12340" then
        local viewport = Offhand.Viewport
        viewport.confirmedWrathTopology = _G.OffhandCompanionTopology
        local m = viewport:GetMetrics()
        if not m.companionTopology then
            viewport.confirmedWrathTopology = nil
            Offhand:Print(L["COA_SPAN_SETUP"])
            return
        end
        Offhand:SetEnabled(true)
        Offhand:ApplyFullLayout()
    elseif cmd == "window" and Offhand.LearnedAddonWindows then
        Offhand.LearnedAddonWindows:Run(input:match("^%S+%s*(.*)$"))
    elseif cmd == "preset" and Offhand.WorkspaceProfiles then
        Offhand.WorkspaceProfiles:RunCommand(input:match("^%S+%s*(.*)$"))
    elseif Offhand.Bridges and Offhand.Bridges:RunSlashCommand(cmd, arg) then
        -- A built-in bridge's own command (Bridges:RunSlashCommand ran it).
    elseif cmd == "centerline" or cmd == "centre" or cmd == "center" then
        if Offhand.CenterGuide and not Offhand.CenterGuide:Toggle() then
            Offhand:Print(L["MSG_CENTER_GUIDE_REQUIRES_SPAN"])
        end
    elseif cmd == "notifycapture" then
        local hud = Offhand.HUD
        if not hud or not hud.ArmNotificationCapture then return end
        local action = strtrim(arg or "")
        if action == "stop" then
            hud:StopNotificationCapture()
            Offhand:Print("Notification capture stopped. Read it with /offhand notifycapture show before /reload.")
        elseif action == "show" then
            for _, report in ipairs(hud:GetNotificationCaptureReports() or { "not-armed" }) do
                Offhand:Print("Notification capture: %s.", report)
            end
        elseif action == "" or action == "start" then
            if hud:ArmNotificationCapture() then
                Offhand:Print("Notification capture armed for one hour (64 recent changes). After the popup, use /offhand notifycapture stop and /offhand notifycapture show before /reload.")
            else
                Offhand:Print("Notification capture requires Retail, timers and being out of combat.")
            end
        else
            Offhand:Print("Use /offhand notifycapture start, stop or show.")
        end
    elseif cmd == "diag" or cmd == "metrics" or cmd == "info" then
        local reportMode, reportAction = strsplit(" ", strtrim(arg or ""), 2)
        reportMode, reportAction = reportMode or "", strtrim(reportAction or "")
        if cmd=="diag" and reportAction=="" and Offhand.SupportDiagnostics
            and (reportMode=="" or reportMode=="advanced" or reportMode=="capture") then
            return Offhand.SupportDiagnostics.Print(reportMode)
        end
        if reportMode == "bars" and reportAction == "" and Offhand.WrathActionBars then
            Offhand.WrathActionBars:Report()
            return
        end
        if reportMode == "gamepad" then
            Offhand:RunGamepadDiagnostics(reportAction)
            return
        end
        if reportMode == "addons" and Offhand.AddonResilience then
            Offhand.AddonResilience:Report(reportAction)
            return
        end
        if (reportMode == "dungeon" or reportMode == "merchant") and Offhand.RunInteractionDiagnostics then
            Offhand:RunInteractionDiagnostics(reportMode, reportAction)
            return
        end
        if (reportMode ~= "" and reportMode ~= "full" and reportMode ~= "chat"
            and reportMode ~= "tooltip" and reportMode ~= "panels" and reportMode ~= "debug")
            or (reportAction ~= "" and not (reportMode == "tooltip" and reportAction == "capture")) then
            Offhand:Print("Use /offhand diag [full, chat, tooltip, panels, gamepad, addons, debug]. To capture a hover: /offhand diag tooltip capture.")
            if Offhand.RunInteractionDiagnostics then
                Offhand:Print("Use /offhand diag dungeon capture or /offhand diag merchant capture for a short trace.")
            end
            return
        end
        local debugDiagnostics = reportMode == "debug"
        local fullDiagnostics = reportMode == "full" or debugDiagnostics
        local chatDiagnostics = fullDiagnostics or reportMode == "chat"
        local tooltipDiagnostics = debugDiagnostics or reportMode == "tooltip"
        local panelDiagnostics = debugDiagnostics or reportMode == "panels"
        local snapshot = Offhand.Viewport:CaptureDiagnostics(false, fullDiagnostics)
        local vpStatus = snapshot.viewportMatches and L["MSG_DIAG_PASS"] or L["MSG_DIAG_MISMATCH"]
        Offhand:Print(L["MSG_DIAG_VIEWPORT"], vpStatus)
        if Offhand:HasViewportConflict() then
            Offhand:Print(L["SECOND_MONITOR_PANELS_CONFLICT"])
        end
        local m = snapshot.metrics or (Offhand.Viewport and Offhand.Viewport:GetMetrics()) or {}
        if Offhand.WindowCoverage then
            local coverage = Offhand.WindowCoverage:GetMessage(m, true)
            if coverage then Offhand:Print(coverage) end
        end
        local versions = Offhand:GetVersionDiagnostics(m)
        Offhand:Print("Versions: WoW=%s | Build=%s | Interface=%s | Client=%s | Offhand=%s.",
            versions.clientVersion, versions.clientBuild, versions.interfaceVersion,
            versions.clientProject, versions.addonVersion)
        if Offhand.candidate and Offhand.candidate ~= "" then
            Offhand:Print("Candidate build: %s.", Offhand.candidate)
        end
        Offhand:Print("Companion: Writer=%s | Paired=%s | Minimum=%s | Protocol=%s | Status=%s.",
            tostring(versions.companionWriter), tostring(versions.companionPaired),
            tostring(versions.companionMinimum), tostring(versions.companionProtocol),
            tostring(versions.companionStatus))
        local operating = Offhand:GetOperatingDiagnostics(m)
        Offhand:Print("State: Enabled=%s | Spanned=%s | Source=%s | Combat=%s | Setup=%s.",
            operating.enabled and "1" or "0", operating.spanned and "1" or "0",
            operating.topologySource, operating.inCombat and "1" or "0",
            operating.setupComplete and "1" or "0")
        Offhand:Print("Display rectangles: Mainhand=(%d,%d %dx%d) | Workspace=(%d,%d %dx%d).",
            operating.mainhandLeft, operating.mainhandBottom,
            operating.mainhandWidth, operating.mainhandHeight,
            operating.workspaceLeft, operating.workspaceBottom,
            operating.workspaceWidth, operating.workspaceHeight)
        if Offhand.WorkspaceScale then
            local sizing=Offhand.WorkspaceScale:GetDiagnostics(m)
            for _,region in ipairs(sizing.regions) do
                Offhand:Print("Workspace sizing: Region=%s | Setting=%s | Resolved=%.0f%% | Source=%s | Windows=%s/%s | Chat=%s.",
                    region.id,tostring(region.setting),region.multiplier*100,region.source,
                    tostring(region.workspacePercent or "unknown"),tostring(region.gamePercent or "unknown"),tostring(region.chat))
            end
            Offhand:Print("Workspace sizing ownership: Scaled=%d | Released=%d | LastRejected=%s.",
                sizing.scaled,sizing.released,tostring(sizing.lastFailure or "none"))
        end
        if fullDiagnostics or not snapshot.viewportMatches then
            local function FormatBounds(bounds, status)
                if not bounds then return status or "unavailable" end
                return string.format("(%.1f,%.1f %.1fx%.1f)", bounds.x, bounds.y, bounds.width, bounds.height)
            end
            local frames = snapshot.frames or {}
            Offhand:Print("WorldFrame bounds (physical pixels): actual=%s | planned=(%d,%d %dx%d).",
                FormatBounds(frames.WorldFrame),
                operating.mainhandLeft, operating.mainhandBottom, operating.mainhandWidth, operating.mainhandHeight)
            if fullDiagnostics then
                Offhand:Print("Offhand canvas bounds (physical pixels): actual=%s | planned=(%d,%d %dx%d).",
                    FormatBounds(frames.OffhandCanvasFrame, snapshot.canvasStatus),
                    operating.workspaceLeft, operating.workspaceBottom, operating.workspaceWidth, operating.workspaceHeight)
            end
        end
        local physW, physH = m.physicalWidth or 0, m.physicalHeight or 0
        local screenW = GetScreenWidth()
        local screenH = GetScreenHeight()
        local effScale = UIParent and UIParent:GetEffectiveScale() or 1.0
        Offhand:Print("Geometry: Physical=%dx%d | ScreenUI=%.0fx%.0f | EffectiveScale=%.3f | GameUI=%.0fx%.0f.",
            physW, physH, screenW, screenH, effScale, m.gameWidth or 0, m.gameHeight or 0)
        if fullDiagnostics then
            local graphics = Offhand.Viewport:GetGraphicsDiagnostics()
            local capState = { ["1"] = "on", ["0"] = "off" }
            Offhand:Print("Graphics: FPS=%s | VSync=%s | Foreground cap=%s (maxFPS=%s) | Background cap=%s (maxFPSBk=%s) | API=%s"
                .. " | RenderScale=%s | DynamicRenderScale=%s | ResampleQuality=%s"
                .. " | ResampleAlwaysSharpen=%s | ResampleSharpness=%s"
                .. " | WoWWindow=%s | gxMaximize=%s | gxWindow=%s.",
                graphics.fps and string.format("%.1f", graphics.fps) or "unavailable",
                graphics.gxVSync, capState[graphics.useMaxFPS] or "unknown", graphics.maxFPS,
                capState[graphics.useMaxFPSBk] or "unknown", graphics.maxFPSBk, graphics.gxApi,
                graphics.renderScale, graphics.dynamicRenderScale, graphics.resampleQuality,
                graphics.resampleAlwaysSharpen, graphics.resampleSharpness,
                graphics.gameWindow, graphics.gxMaximize, graphics.gxWindow)
            Offhand:Print("Graphics AA settings: ffxAntiAliasingMode=%s | CMAA2Quality=%s | MSAAQuality=%s | MSAAAlphaTest=%s | OffhandAntiShimmer=%s.",
                graphics.antiAliasingMode, graphics.cmaa2Quality, graphics.msaaQuality, graphics.msaaAlphaTest,
                Offhand.db and Offhand.db.antiShimmer == true and "on" or "off")
            if Offhand.isForever and m.companionTopology and m.gamePixelHeight < physH then
                Offhand:Print("Settled Companion viewport refresh: %s.",
                    Offhand.Viewport.settledCompanionRefresh and "applied" or "not recorded")
            end
        end
        if Offhand.isLegacyWrath then
            Offhand:Print("Legacy Wrath diagnostics: Interface=%s | Timer=%s | PhysicalSource=%s.",
                tostring(Offhand.tocVersion or "unknown"),
                Offhand.legacyTimerShim and "compat" or "native",
                tostring(Offhand.legacyPhysicalSizeSource or "unavailable"))
            if Offhand.clientBuild == "12340" then
                Offhand:Print("Wrath window observations at reload: %s | first=%s | second=%s.",
                    Offhand.Viewport:GetWrathWindowDiagnostics())
                if Offhand.wrathSetupAtLoad then Offhand:Print("Wrath saved state at UI load: %s.", Offhand.wrathSetupAtLoad) end
            end
        end
        local topologyDiag = Offhand.Viewport:GetTopologyDiagnostics()
        if Offhand:HasCompanionWindowModeRisk(m, topologyDiag) then
            Offhand:Print(L["SPAN_WINDOW_MODE_REMEDY"])
        end
        if fullDiagnostics or topologyDiag.status ~= "READY" then
            Offhand:Print("Topology diagnostics: state=%s | loaded=%s | schema=%s | expected=%sx%s | live=%dx%d | canvas=%.0fx%.0f.",
                tostring(topologyDiag.status or "UNKNOWN"),
                topologyDiag.loaded and "yes" or "no",
                tostring(topologyDiag.schema or "none"),
                tostring(topologyDiag.expectedWidth or "unknown"),
                tostring(topologyDiag.expectedHeight or "unknown"),
                topologyDiag.liveWidth, topologyDiag.liveHeight,
                topologyDiag.canvasWidth, topologyDiag.canvasHeight)
        end
        if (debugDiagnostics or (not m.companionTopology and (fullDiagnostics or m.isSpanned)))
            and Offhand.ManualCanvas and Offhand.ManualCanvas.GetDiagnostics then
            local manual = Offhand.ManualCanvas:GetDiagnostics()
            Offhand:Print("Manual canvas diagnostics: state=%s | preference=%s | remembered=%d | selected=%s | source=%s | candidates=%d.",
                tostring(manual.state), tostring(manual.preference), manual.count or 0,
                tostring(manual.name or manual.id or "none"),
                tostring(manual.source or "none"), manual.candidateCount or 0)
        end
        if Offhand.isForever then
            local persistence = Offhand.foreverPersistenceDiagnostics or {}
            if fullDiagnostics then
                Offhand:Print("Forever persistence diagnostics: source=%s | bridge=%s | session=%s | diskRevision=%s | activeRevision=%s.",
                    tostring(persistence.source or "unknown"),
                    tostring(persistence.bridge or "unknown"),
                    tostring(persistence.sessionFallback or "unknown"),
                    tostring(persistence.diskRevision or "none"),
                    tostring(persistence.activeRevision or "none"))
            else
                Offhand:Print("Forever persistence diagnostics: source=%s | bridge=%s | session=%s.",
                    tostring(persistence.source or "unknown"),
                    tostring(persistence.bridge or "unknown"),
                    tostring(persistence.sessionFallback or "unknown"))
            end
        end
        if Offhand.isForever and Offhand.HUD and Offhand.HUD.GetForeverEditModeLayoutStatus then
            local editMode = Offhand.HUD:GetForeverEditModeLayoutStatus()
            Offhand:Print("Forever Edit Mode diagnostics: preferred=%s | preferredID=%s | available=%s | active=%s | activeID=%s | match=%s | recovery=%s.",
                tostring(editMode.preferredName or "unset"),
                tostring(editMode.preferredID or "unresolved"),
                editMode.preferredAvailable and "yes" or "no",
                tostring(editMode.activeName or (editMode.activeIsCustom and "unknown" or "built-in/unavailable")),
                tostring(editMode.activeID or "unknown"),
                editMode.activeMatches and "yes" or "no",
                editMode.recoveryPending and "pending" or "none")
        end
        -- The full support report includes setup intent. Feature-specific frame
        -- probes remain explicit, and a snapshot never arms an asynchronous capture.
        if fullDiagnostics then
            local characterSetup = type(OffhandCharDB) == "table" and OffhandCharDB.characterSetup
            local choice = type(characterSetup) == "table" and characterSetup.choice or "unseen"
            if choice ~= "existing" and choice ~= "customize" and choice ~= "later" then choice = "unseen" end
            local resume = Offhand.GetOnboardingResumeStep and Offhand:GetOnboardingResumeStep() or nil
            Offhand:Print("Setup state: Account=%s | Guide=%s | Resume=%s | Character=%s | Decision=%s.",
                operating.setupComplete and "complete" or "pending",
                Offhand.db and Offhand.db.automaticSetupSuppressed == true and "paused" or "available",
                tostring(resume or "none"), choice,
                type(characterSetup) == "table" and characterSetup.complete == true and "saved" or "pending")
        end
        if debugDiagnostics then
            if Offhand.HUD and Offhand.HUD.GetNotificationCaptureReports then
                for _, report in ipairs(Offhand.HUD:GetNotificationCaptureReports() or {}) do
                    Offhand:Print("Notification capture: %s.", report)
                end
            end
            Offhand:Print("Cinematic skip-dialog diagnostics: %s.",
                tostring(Offhand._cinematicSkipDialogStatus or "not-attached"))
            if Offhand.MainhandCompatibility and Offhand.MainhandCompatibility.GetClassicRightContainerDiagnostics then
                Offhand:Print("Classic tracker placement: %s.", Offhand.MainhandCompatibility.GetClassicRightContainerDiagnostics())
            end
        end
        if tooltipDiagnostics then
            if Offhand.PopupBounds and Offhand.PopupBounds.GetTooltipPresentationDiagnostics then
                for _, report in ipairs(Offhand.PopupBounds:GetTooltipPresentationDiagnostics()) do
                    Offhand:Print("Tooltip presentation: %s.", report)
                end
            end
            if reportAction == "capture" then
                if Offhand.PopupBounds and Offhand.PopupBounds.ArmTooltipPresentationCapture
                    and Offhand.PopupBounds:ArmTooltipPresentationCapture() then
                    Offhand:Print("Tooltip capture armed for 30 seconds: hover an item to capture its visible backdrop.")
                else
                    Offhand:Print("Tooltip capture unavailable: leave combat and try again; this client must support tooltip capture.")
                end
            end
        end
        if panelDiagnostics then
            if Offhand.HUD and Offhand.HUD.GetInteractionVisibilityDiagnostics then
                local absent = 0
                for _, report in ipairs(Offhand.HUD:GetInteractionVisibilityDiagnostics(m)) do
                    if not debugDiagnostics and report:match("=absent%.?$") then absent = absent + 1
                    else Offhand:Print("Interaction visibility: %s.", report) end
                end
                if absent > 0 then Offhand:Print("Interaction visibility: %d unloaded roots omitted; /offhand diag debug includes them.", absent) end
            end
        end
        if debugDiagnostics then
            local perf = Offhand.Viewport:GetWorldTextDiagnostics(m)
            Offhand:Print("Combat text diagnostics: Current=%s | Original=%s | CVar=%s | Method=%s | Enabled=%s | FineTune=%.2f | HeightRatio=%.4f | AppliedRatio=%.4f.",
                perf.worldTextScale, tostring(perf.originalWorldTextScale or "unmanaged"),
                perf.worldTextScaleCVar,
                perf.worldTextMethod, perf.worldTextCompensationEnabled and "yes" or "no",
                perf.worldTextFineTune, perf.worldTextHeightRatio,
                perf.worldTextCompensationRatio)
            if Offhand.modules.ChatBubbles and Offhand.modules.ChatBubbles.GetDiagnostics then
                local bubbles = Offhand.modules.ChatBubbles:GetDiagnostics()
                Offhand:Print("Speech bubble diagnostics: Supported=%s | Visible=%d | Enabled=%s | FineTune=%.2f | Mode=%s | Conflict=%s | Replacements=%d.",
                    bubbles.supported and "yes" or "no", bubbles.visible or 0,
                    bubbles.foreverEnabled and "yes" or "no",
                    bubbles.foreverFineTune or 1,
                    tostring(bubbles.replacementMode or "native"),
                    tostring(bubbles.replacementConflict or "none"),
                    bubbles.visualManaged or 0)
            end
            if Offhand.HUD and Offhand.HUD.GetGroupLootDiagnostics then
                local loot = Offhand.HUD:GetGroupLootDiagnostics(m)
                Offhand:Print("Group loot diagnostics: Presenter=%s | Loaded=%s | Preload=%s | SecureAnchor=%s | RowMover=%s/%s | Rows=%d | Position=%s | Stack=%s | Preview=%s | Conflict=%s | Triggers=%d | Combat=%s.",
                    tostring(loot.presenter or "unknown"),
                    loot.loaded and "yes" or "no",
                    loot.preloadAttempted and "yes" or "no",
                    loot.anchorPrepared and "yes" or "no",
                    loot.rowMoverPrepared and "yes" or "no",
                    loot.rowMoverActive and "active" or "inactive",
                    loot.rowsMoved or 0,
                    loot.customPosition and "custom" or "default",
                    tostring(loot.stackDirection or "UP"),
                    loot.moverShown and "shown" or "hidden",
                    tostring(loot.conflict or "none"),
                    loot.triggerCount or 0,
                    loot.inCombat and "yes" or "no")
                if loot.activeRolls ~= nil then
                    Offhand:Print("Group loot visibility: ActiveRolls=%s | Container=%s | KeyboardRows=%s.",
                        tostring(loot.activeRolls), loot.containerVisibility,
                        #loot.slots > 0 and table.concat(loot.slots, " | ") or "none")
                end
            end
            if Offhand.HUD and Offhand.HUD.GetPetBattleDiagnostics then
                local petBattle = Offhand.HUD:GetPetBattleDiagnostics()
                Offhand:Print("Pet battle diagnostics: Loaded=%s | Preload=%s | Bounds=%s | Conflict=%s | Combat=%s.",
                    petBattle.loaded and "yes" or "no",
                    petBattle.preloadAttempted and "yes" or "no",
                    petBattle.boundsPrepared and "prepared" or "unmanaged",
                    tostring(petBattle.conflict or "none"),
                    petBattle.inCombat and "yes" or "no")
            end
            if Offhand.HUD and Offhand.HUD.GetForeverGroupFrameDiagnostics then
                local groupFrames = Offhand.HUD:GetForeverGroupFrameDiagnostics()
                if groupFrames then Offhand:Print("Group frame diagnostics: %s.", groupFrames) end
            end
            if Offhand.HUD and Offhand.HUD.GetForeverProtectedHUDDiagnostics then
                local protectedHUD = Offhand.HUD:GetForeverProtectedHUDDiagnostics(m)
                if protectedHUD then Offhand:Print("Protected HUD diagnostics: %s.", protectedHUD) end
            end
        end
        if Offhand.Mainhand and Offhand.Mainhand.GetEditModeDiagnostics then
            Offhand:Print("Edit Mode layout diagnostics: %s.",
                Offhand.Mainhand:GetEditModeDiagnostics(not debugDiagnostics))
        end
        if chatDiagnostics and Offhand.CanvasChat and Offhand.CanvasChat.GetPlacementDiagnostics then
            for _, report in ipairs(Offhand.CanvasChat:GetPlacementDiagnostics(reportMode == "full")) do
                Offhand:Print("Chat placement diagnostics: %s.", report)
            end
        end
        if Offhand.Canvas and Offhand.Canvas.GetCompatibilityDiagnostics then
            local compatibility = Offhand.Canvas:GetCompatibilityDiagnostics(not (debugDiagnostics or panelDiagnostics))
            if compatibility then
                Offhand:Print("Compatibility diagnostics: %s.", compatibility)
            end
        end
        if fullDiagnostics and Offhand.HUD and Offhand.HUD.GetForeverInviteDiagnostics then
            local invites = Offhand.HUD:GetForeverInviteDiagnostics()
            if invites then Offhand:Print("Invite placement: %s.", invites) end
        end
        if fullDiagnostics and Offhand.CanvasCompatibility then
            Offhand:Print("Map integrations: %s.", Offhand.CanvasCompatibility.GetMapIntegrationDiagnostics())
            local placement = Offhand.CanvasCompatibility.GetMapPlacementDiagnostics
                and Offhand.CanvasCompatibility.GetMapPlacementDiagnostics()
            if placement then Offhand:Print("Map placement: %s.", placement) end
        end
        if panelDiagnostics and Offhand.Canvas and Offhand.Canvas.GetPanelControllerDiagnostics then
            Offhand:Print("Panel controller diagnostics: %s.",
                Offhand.Canvas:GetPanelControllerDiagnostics())
        end
        if panelDiagnostics and Offhand.Canvas and Offhand.Canvas.GetPanelPlacementDiagnostics then
            for _, report in ipairs(Offhand.Canvas:GetPanelPlacementDiagnostics(reportMode == "panels")) do
                Offhand:Print("Panel placement: %s.", report)
            end
        end
        if panelDiagnostics and Offhand.isForever and Offhand.Canvas and Offhand.Canvas.GetForeverNativeBagDiagnostics then
            local bags = Offhand.Canvas:GetForeverNativeBagDiagnostics()
            if bags then Offhand:Print("Native bag diagnostics: %s.", bags) end
        end
        if panelDiagnostics and Offhand.isForever and Offhand.BagPersistence and Offhand.BagPersistence.GetPanelDiagnostics then
            for _, report in ipairs(Offhand.BagPersistence:GetPanelDiagnostics()) do
                Offhand:Print("%s diagnostics: %s.", report.label, report.text)
            end
        end
        if debugDiagnostics and Offhand.Bridges and Offhand.Bridges.GetDebugDiagnostics then
            for _, report in ipairs(Offhand.Bridges:GetDebugDiagnostics()) do
                Offhand:Print("%s diagnostics: %s.", report.label, report.text)
            end
        end
        if Offhand.UserMedia and Offhand.UserMedia.GetDiagnostics then
            local media = Offhand.UserMedia:GetDiagnostics()
            if debugDiagnostics then
                Offhand:Print("User media diagnostics: status=%s | installed=%s | enabled=%s | schema=%s | generator=%s | image=%sx%s | texture=%sx%s | fit=%s | reason=%s.",
                    tostring(media.status), media.installed and "yes" or "no",
                    media.enabled and "yes" or "no", tostring(media.schema or "none"),
                    tostring(media.generatorVersion or "none"),
                    tostring(media.imageWidth or "unknown"), tostring(media.imageHeight or "unknown"),
                    tostring(media.textureWidth or "unknown"), tostring(media.textureHeight or "unknown"),
                    tostring(media.fit or "none"), tostring(media.reason or "none"))
            elseif media.installed or media.status == "INVALID" then
                Offhand:Print("User media diagnostics: status=%s | enabled=%s | fit=%s | reason=%s.",
                    tostring(media.status), media.enabled and "yes" or "no",
                    tostring(media.fit or "none"), tostring(media.reason or "none"))
            end
        end
        if reportMode == "" then Offhand:Print("More detail: /offhand diag full.")
        elseif fullDiagnostics then Offhand:Print("Focused reports: /offhand diag chat | tooltip | panels | gamepad | debug. Hover capture: /offhand diag tooltip capture.") end
    elseif cmd == "remember" then
        local preview = Offhand.Viewport and Offhand.Viewport.GetManualPreviewMetrics
            and Offhand.Viewport:GetManualPreviewMetrics() or nil
        local requestedName = arg
        local source = "MANUAL"
        if string.lower(arg or "") == "fancyzones" then
            requestedName = "FancyZones"
            source = "FANCYZONES"
        end
        local ok, id, record
        if Offhand.ManualCanvas then
            ok, id, record = Offhand.ManualCanvas:RememberFromMetrics(preview, requestedName, source)
        end
        if ok then
            Offhand:Print(L["MSG_MANUAL_CANVAS_REMEMBERED"], record.name,
                record.referenceWidth, record.referenceHeight)
            Offhand:ApplyFullLayout()
        else
            Offhand:Print(L["MSG_MANUAL_CANVAS_REMEMBER_FAILED"], tostring(id or "unavailable"))
        end
    elseif cmd == "geometry" then
        local value = string.upper(arg or "")
        if Offhand.ManualCanvas and Offhand.ManualCanvas:SetGeometryPreference(value) then
            Offhand:Print(L["MSG_GEOMETRY_SOURCE_CHANGED"], value)
            Offhand:ApplyFullLayout()
        else
            Offhand:Print(L["MSG_GEOMETRY_SOURCE_USAGE"])
        end
    elseif msg == "apply" or msg == "reload" then
        Offhand:ApplyFullLayout()
        Offhand:Print(L["LAYOUT_REAPPLIED"])
    elseif msg == "reset" then
        Offhand:ResetConfig()
    elseif msg == "toggle" then
        if Offhand.SetEnabled then
            Offhand:SetEnabled(not Offhand.db.enabled)
        else
            Offhand.db.enabled = not Offhand.db.enabled
        end
        Offhand:Print(L["MSG_TOGGLED"], Offhand.db.enabled and L["MSG_TOGGLE_ON"] or L["MSG_TOGGLE_OFF"])
        Offhand:ApplyFullLayout()
    elseif msg == "debug" then
        Offhand.db.debugMode = not Offhand.db.debugMode
        Offhand:Print(L["MSG_DEBUG_TOGGLED"], Offhand.db.debugMode and L["MSG_DEBUG_ON"] or L["MSG_DEBUG_OFF"])
    elseif cmd == "whatsnew" and Offhand.WhatsNew then
        Offhand.WhatsNew:Open()
    elseif cmd == "verify" then
        Offhand.DisplayCheck:Open()
    elseif cmd == "guide" or cmd == "setup" then
        if arg and strtrim(arg) == "restart" and Offhand.Onboarding then
            Offhand.Onboarding:RequestRestart()
        elseif Offhand.Onboarding and Offhand.Onboarding.Open then
            Offhand.Onboarding:Open("GUIDE")
        elseif Offhand.Wizard and Offhand.Wizard.Open then
            Offhand.Wizard:Open()
        end
    elseif cmd == "wizard" or cmd == "calibrate" or cmd == "span" then
        if Offhand.Wizard and Offhand.Wizard.Open then
            Offhand.Wizard:Open()
        elseif Offhand.Options and Offhand.Options.Open then
            Offhand.Options:Open(true)
        end
    elseif cmd == "gather" then
        if Offhand.GatherOffScreenUI then
            Offhand:GatherOffScreenUI()
        end
    elseif cmd == "antishimmer" or cmd == "shimmer" then
        if Offhand.SetAntiShimmer then
            local newState
            if arg == "on" or arg == "1" or arg == "true" then
                newState = true
            elseif arg == "off" or arg == "0" or arg == "false" then
                newState = false
            else
                newState = not (Offhand.IsAntiShimmerEnabled and Offhand:IsAntiShimmerEnabled())
            end
            Offhand:SetAntiShimmer(newState)
            Offhand:Print(newState and L["MSG_ANTI_SHIMMER_ON"] or L["MSG_ANTI_SHIMMER_OFF"])
            if Offhand.Options and Offhand.Options.RefreshPanel then
                Offhand.Options:RefreshPanel()
            end
        end
    elseif cmd == "help" or cmd == "?" then
        Offhand:Print("|cffffd100" .. L["CMD_HELP_TITLE"] .. "|r")
        Offhand:Print(L["SLASH_HELP_BODY"])
    else
        if Offhand.Options and Offhand.Options.Open then
            Offhand.Options:Open()
        else
            Offhand:Print(L["MSG_STATUS"],
                Offhand.db.enabled and L["MSG_TOGGLE_ON"] or L["MSG_TOGGLE_OFF"])
        end
    end
end

SlashCmdList["Offhand"] = SlashCmdList["OFFHAND"]



-- Emergency bag layout rescue on logout
local logoutFix = CreateFrame('Frame')
logoutFix:RegisterEvent('PLAYER_LOGOUT')
logoutFix:SetScript('OnEvent', function()
    BeginLogout()
    if Offhand.RawMouse and Offhand.RawMouse.Restore then
        Offhand.RawMouse:Restore()
    end
    if Offhand.Viewport and Offhand.Viewport.Reset then
        Offhand.Viewport:Reset()
    end
    local db = Offhand.db
    if db then
        if db.originalUiScale and SetCVar then
            SetCVar("uiScale", db.originalUiScale)
        end
        if db.originalUseUiScale and SetCVar then
            SetCVar("useUiScale", db.originalUseUiScale)
        end
        local cvarSetter = SetCVar or (C_CVar and C_CVar.SetCVar)
        if db.originalWorldTextScale and cvarSetter then
            local cvarName = db.originalWorldTextScaleCVar
            if not cvarName then
                local getter = GetCVar or (C_CVar and C_CVar.GetCVar)
                local ok, value = getter and pcall(getter, "WorldTextScale_v2")
                cvarName = ok and value ~= nil and "WorldTextScale_v2"
                    or "WorldTextScale"
            end
            cvarSetter(cvarName, db.originalWorldTextScale)
        end
        if db.originalNameplateSize and SetCVar then
            SetCVar("nameplateSize", db.originalNameplateSize)
        end
    end

    -- A disabled profile must be completely inert. The viewport/CVar cleanup
    -- above is still safe and necessary if Offhand was disabled mid-session,
    -- but rewriting Blizzard bag anchors would modify the player's layout even
    -- though Offhand no longer owns it.
    if not db or not db.enabled then return end

    for i = 1, 13 do
        local bag = _G['ContainerFrame'..i]
        if bag then
            bag:ClearAllPoints()
            if i == 1 then
                bag:SetPoint('BOTTOMRIGHT', UIParent, 'BOTTOMRIGHT', -34, 70)
                bag:SetUserPlaced(true)
            else
                bag:SetUserPlaced(false)
            end
        end
    end
end)





-- A window is reachable when enough of its title edge is inside a visible area.
-- Use UIParent units throughout, including when the window has its own scale.
function Offhand:IsWindowReachable(left, top, width, m)
    local function InArea(x1, y1, x2, y2)
        return top >= y1 + 16 and top <= y2 + 2
            and math.min(left + width, x2) - math.max(left, x1) >= math.min(48, width)
    end
    if not m.isSpanned then return InArea(0, 0, m.screenWidth, m.screenHeight) end
    if InArea(m.gameLeft, m.gameBottom, m.gameRight, m.gameTop) then return true end
    for _,r in ipairs(m.workspaceRegions or {}) do
        if InArea(r.x,r.y,r.x+r.width,r.y+r.height) then return true end
    end
    if m.workspaceRegions and #m.workspaceRegions > 0 then return false end
    if m.workspaceLeft ~= nil then
        return InArea(m.workspaceLeft, m.workspaceBottom, m.workspaceRight, m.workspaceTop)
    end
    local deckLeft = self.db.primaryPosition == "LEFT" and (m.gameRight + (m.bezel or 0)) or 0
    return InArea(deckLeft, 0, deckLeft + m.deckWidth, m.screenHeight)
end

function Offhand:GatherOffScreenUI()
    if InCombatLockdown() then self:Print(self.L["GATHER_COMBAT"]); return 0 end
    local m = self.Viewport and self.Viewport:GetMetrics()
    if not m then return 0 end
    local parentScale = UIParent:GetEffectiveScale() or 1
    local compatibility = self.HUDCompatibility
    local customChat = compatibility and compatibility.HasCustomChatAddon
        and compatibility.HasCustomChatAddon()
    local candidates = {}
    for name in pairs(UIPanelWindows or {}) do
        if _G[name] then candidates[_G[name]] = true end
    end
    if UIParent.GetChildren then
        for _, child in ipairs({ UIParent:GetChildren() }) do
            pcall(function()
                if child.IsForbidden and child:IsForbidden() then return end
                if child.IsMovable and child:IsMovable() then candidates[child] = true end
            end)
        end
    end
    local moved = 0
    local map = self.isForever and _G.WorldMapFrame
    if map and m.isSpanned and self.Canvas and self.Canvas.GatherSafeUIToMainhand then
        candidates[map] = nil
        local called, ok, _, recovered = pcall(self.Canvas.GatherSafeUIToMainhand, self.Canvas, true, map)
        if called and ok then moved = recovered end
    end
    for frame in pairs(candidates) do
        local ok, recovered = pcall(function()
            if frame == WorldFrame or frame == self.canvas then return false end
            if frame.IsForbidden and frame:IsForbidden() then return false end
            if not frame:IsShown() or frame:IsProtected() then return false end
            if frame == map and self.CanvasCompatibility and self.CanvasCompatibility.ShouldYieldWorldMap
                and self.CanvasCompatibility.ShouldYieldWorldMap(frame) then return false end
            if customChat then
                local name = frame.GetName and frame:GetName()
                if frame == _G.GeneralDockManager or frame == _G.GENERAL_CHAT_DOCK
                    or (name and name:match("^ChatFrame%d+$")) then return false end
            end
            if frame.IsObjectType and frame:IsObjectType("GameTooltip") then return false end
            local scale = frame:GetEffectiveScale()
            if not scale or scale <= 0 then return false end
            local factor = scale / parentScale
            local left, top, width = frame:GetLeft(), frame:GetTop(), frame:GetWidth()
            if not left or not top or not width or width <= 0 then return false end
            if self:IsWindowReachable(left * factor, top * factor, width * factor, m) then return false end
            local x = (m.gameLeft + m.gameRight - UIParent:GetWidth()) / 2
            local y = (m.gameBottom + m.gameTop - UIParent:GetHeight()) / 2
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", UIParent, "CENTER", x / factor, y / factor)
            return true
        end)
        if ok and recovered then moved = moved + 1 end
    end
    self:Print(string.format(self.L["GATHER_RESULT"], moved))
    return moved
end



local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function()
    local tooltips = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "SettingsTooltip" }

    local function HasActiveSpannedLayout()
        if not Offhand.db or not Offhand.db.enabled then return false end
        if Offhand.Viewport and Offhand.Viewport.GetMetrics then
            local ok, metrics = pcall(Offhand.Viewport.GetMetrics, Offhand.Viewport)
            if ok and metrics and metrics.isSpanned == false then return false end
        end
        return true
    end
    
    -- Dynamically find any other global tooltips safely
    for key, val in pairs(_G) do
        if type(key) == "string" and string.match(key, "Tooltip") and type(val) == "table" and type(rawget(val, 0)) == "userdata" and val.GetObjectType then
            local ok, objType = pcall(function() return val:GetObjectType() end)
            if ok and objType == "GameTooltip" then
                local found = false
                for _, v in ipairs(tooltips) do if v == key then found = true end end
                if not found then table.insert(tooltips, key) end
            end
        end
    end

    local function EnforceTooltipScale(self)
        if not Offhand.isRetail and not Offhand.isForever then return end
        -- PopupBounds owns the Forever party aura panel's reversible scale,
        -- including when a skin refreshes its backdrop after taking ownership.
        if Offhand.isForever and self == _G.PartyMemberBuffTooltip then return end
        if (InCombatLockdown and InCombatLockdown()) or not UIParent or not HasActiveSpannedLayout() then return end
        -- The native size callback can run inside the fit's SetScale call,
        -- before its final ownership record exists. Preserve that transaction
        -- as well as the completed fit and any scale owner it yielded to.
        if Offhand.PopupBounds and Offhand.PopupBounds.PreservesTooltipFitScale
            and Offhand.PopupBounds:PreservesTooltipFitScale(self) then return end
        if self.SetIgnoreParentScale and self.IsIgnoringParentScale and self:IsIgnoringParentScale() then
            self:SetIgnoreParentScale(false)
        end
        
        -- Mathematically calculate the exact local scale required to make the tooltip's absolute size match UIParent.
        -- This flawlessly handles tooltips parented to UIParent (requiring 1.0) AND tooltips parented to WorldFrame (requiring 0.39).
        if self.GetScale then
            local desiredAbsolute = UIParent:GetEffectiveScale() or 1
            local parentAbsolute = (self:GetParent() and self:GetParent():GetEffectiveScale()) or 1
            local desiredLocal = desiredAbsolute / parentAbsolute
            
            if math.abs(self:GetScale() - desiredLocal) > 0.01 then
                self:SetScale(desiredLocal)
            end
        end
    end
    
    if (Offhand.isRetail or Offhand.isForever) and SharedTooltip_SetBackdropStyle then
        hooksecurefunc("SharedTooltip_SetBackdropStyle", EnforceTooltipScale)
    end
    
    for _, name in ipairs(tooltips) do
        local tt = _G[name]
        if tt then
            if Offhand.PopupBounds and Offhand.PopupBounds.ObserveTooltip then
                Offhand.PopupBounds:ObserveTooltip(tt)
            end
            if (Offhand.isRetail or Offhand.isForever) and tt.HookScript then
                tt:HookScript("OnShow", EnforceTooltipScale)
                tt:HookScript("OnSizeChanged", EnforceTooltipScale)
            end
            if (Offhand.isRetail or Offhand.isForever) and tt.SetOwner then
                hooksecurefunc(tt, "SetOwner", EnforceTooltipScale)
            end
            if (Offhand.isRetail or Offhand.isForever) and tt.SetIgnoreParentScale then
                if (not InCombatLockdown or not InCombatLockdown()) and HasActiveSpannedLayout() then tt:SetIgnoreParentScale(false) end
                hooksecurefunc(tt, "SetIgnoreParentScale", function(self, ignore)
                    if InCombatLockdown and InCombatLockdown() then return end
                    if ignore and HasActiveSpannedLayout() then self:SetIgnoreParentScale(false) end
                end)
            end
        end
    end
end)
