StaticPopupDialogs = {}
-- Run from the project root with Lua 5.1.
local addon = {}
local events = {}
local registeredEvents = {}
local combat = false
GetBuildInfo = function() return "", "", "", 11509 end
CreateFrame = function(_, frameName)
    return { RegisterEvent = function(_, event) registeredEvents[event] = true end,
        SetScript = function(_, name, fn)
            if frameName == "OffhandEventFrame" then events[name] = fn end
        end }
end
InCombatLockdown = function() return combat end
SlashCmdList = {}
assert(loadfile("Core/Init.lua"))("Offhand", addon)
assert(loadfile("Core/ClientRuntime.lua"))("Offhand", addon)

do
    local oldUI, oldReload = C_UI, ReloadUI
    local legacy, modern = function() end, function() end
    C_UI, ReloadUI = { Reload = modern }, legacy
    assert(addon:GetReloadUIFunction() == modern, "prefer the current reload API when both exist")
    local previousForever = addon.isForever
    addon.isForever = true
    assert(addon:GetReloadUIFunction() == modern,
        "Forever keyboard clicks retain the native reload API")
    local previousStyle = addon.IsGamepadUIEnabled
    addon.IsGamepadUIEnabled = function() return true end
    assert(addon:GetReloadUIFunction() == nil, "unverified Forever controller reload remains manual")
    addon.IsGamepadUIEnabled = previousStyle
    addon.isForever = previousForever
    ReloadUI = nil
    assert(addon:GetReloadUIFunction() == modern, "reload must work without the legacy global")
    C_UI, ReloadUI = {}, legacy
    assert(addon:GetReloadUIFunction() == legacy, "retain original-client reload compatibility")
    ReloadUI = nil
    assert(addon:GetReloadUIFunction() == nil, "missing capabilities must not pretend to reload")
    C_UI, ReloadUI = oldUI, oldReload
end

-- The live interface-style API is authoritative when available, with
-- InputUtil retained only for builds/load orders that do not expose it yet.
Enum = { InputDeviceInterfaceType = { Mkb = 1, Gamepad = 2 } }
C_InputInterfaceStyle = { GetCurrentStyle = function() return 2 end }
InputUtil = { IsGamepadUIEnabled = function() return false end }
assert(addon:IsGamepadUIEnabled(),
    "native Gamepad UI detection must prefer the live interface style")
C_InputInterfaceStyle.GetCurrentStyle = function() return 1 end
InputUtil.IsGamepadUIEnabled = function() return true end
assert(not addon:IsGamepadUIEnabled(),
    "a live keyboard/mouse style must not be overridden by a stale utility result")
C_InputInterfaceStyle = nil
assert(addon:IsGamepadUIEnabled(),
    "Gamepad UI detection must fall back to InputUtil when the style API is unavailable")

-- Native Gamepad UI must not use a Blizzard StaticPopup for Edit Mode recovery.
-- Closing that popup asks FrameControlsManager to restore its previous focus,
-- which can be a stale LootFrame control. The addon-owned card keeps the same
-- hardware-click boundary without entering Blizzard's popup focus stack.
local originalCreateFrame = CreateFrame
local originalUIParent = UIParent
local originalStaticPopupShow = StaticPopup_Show
local originalStaticPopupHide = StaticPopup_Hide
local createdFrames = {}
local function makePromptFrame(name)
    local frame = { name = name, shown = false, scripts = {}, points = {} }
    function frame:SetSize(width, height) self.width, self.height = width, height end
    function frame:SetHeight(value) self.height = value end
    function frame:SetWidth(value) self.width = value end
    function frame:SetFrameStrata(value) self.strata = value end
    function frame:SetClampedToScreen(value) self.clamped = value end
    function frame:EnableMouse(value) self.mouse = value end
    function frame:SetBackdrop(value) self.backdrop = value end
    function frame:SetBackdropColor(...) self.backdropColor = {...} end
    function frame:ClearAllPoints() self.points = {} end
    function frame:SetPoint(...) self.points[#self.points + 1] = { ... } end
    function frame:SetText(value) self.text = value end
    function frame:SetScript(event, callback) self.scripts[event] = callback end
    function frame:Show()
        if self.name == "OffhandGamepadSafePopup" then
            assert(not self.shown and #self.points == 1 and self.points[1][1] == "CENTER",
                "owned confirmations must be hidden and positioned before becoming visible")
        end
        self.shown = true
        if self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    function frame:Hide()
        local wasShown = self.shown
        self.shown = false
        if wasShown and self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    function frame:SetAutoFocus(value) self.autoFocus = value end
    function frame:SetCursorPosition(value) self.cursorPosition = value end
    function frame:ClearFocus() self.focused = false end
    function frame:CreateFontString()
        local text = { points = {} }
        function text:SetPoint(...) self.points[#self.points + 1] = { ... } end
        function text:SetWidth(value) self.width = value end
        function text:SetHeight(value) self.height = value end
        function text:SetJustifyH(value) self.justifyH = value end
        function text:SetJustifyV(value) self.justifyV = value end
        function text:SetWordWrap(value) self.wordWrap = value end
        function text:SetText(value) self.text = value end
        function text:GetText() return self.text end
        return text
    end
    createdFrames[#createdFrames + 1] = frame
    return frame
end
CreateFrame = function(_, name) return makePromptFrame(name) end
UIParent = {
    GetEffectiveScale = function() return 1 end,
}
local mainhand = makePromptFrame("Mainhand")
addon.API = { GetMainhandFrame = function() return mainhand end }
local accepted, declined = 0, 0
addon.HUD = {
    BringForeverEditModeControlsToMainhand = function() accepted = accepted + 1 end,
    DismissForeverEditModeControlsPrompt = function() declined = declined + 1 end,
}
local staticShows, staticHides = 0, 0
StaticPopup_Show = function() staticShows = staticShows + 1 end
StaticPopup_Hide = function() staticHides = staticHides + 1 end
addon:ShowForeverEditModeControlsPrompt()
local gamepadPrompt = addon._foreverGamepadEditModeControlsPrompt
assert(gamepadPrompt and gamepadPrompt.shown and staticShows == 0,
    "native Gamepad Edit Mode recovery must bypass Blizzard StaticPopup focus")
assert(gamepadPrompt.points[1] and gamepadPrompt.points[1][1] == "CENTER"
        and gamepadPrompt.points[1][2] == mainhand
        and gamepadPrompt.points[1][3] == "CENTER",
    "native Gamepad Edit Mode recovery card must be centered on Mainhand")
gamepadPrompt.accept.scripts.OnClick()
assert(accepted == 1 and not gamepadPrompt.shown and staticHides == 0,
    "Gamepad recovery click must move controls without closing a Blizzard popup")
addon:ShowForeverEditModeControlsPrompt()
gamepadPrompt.cancel.scripts.OnClick()
assert(declined == 1 and not gamepadPrompt.shown and staticHides == 0,
    "Gamepad recovery dismissal must remain outside Blizzard's popup stack")

local safeAccepted, safeCancelled, safeHidden = 0, 0, 0
StaticPopupDialogs.OFFHAND_GAMEPAD_SAFE_TEST = {
    text = "Safe %s",
    button1 = "Accept",
    button2 = "Cancel",
    gamepadEditBoxText = function() return "https://example.invalid" end,
    OnAccept = function(_, callback) safeAccepted = safeAccepted + 1; callback() end,
    OnCancel = function() safeCancelled = safeCancelled + 1 end,
    OnHide = function() safeHidden = safeHidden + 1 end,
}
local dataCalled = 0
local safePrompt = addon:ShowPopup("OFFHAND_GAMEPAD_SAFE_TEST", "Gamepad", nil,
    function() dataCalled = dataCalled + 1 end)
assert(safePrompt and safePrompt.shown and staticShows == 0
        and safePrompt.text.text == "Safe Gamepad"
        and safePrompt.EditBox.text == "https://example.invalid"
        and safePrompt.points[1][1] == "CENTER"
        and safePrompt.points[1][2] == mainhand,
    "native Gamepad dialogs must render through the addon-owned popup card")
assert(safePrompt.backdrop.bgFile == "Interface\\Buttons\\WHITE8X8"
        and safePrompt.backdropColor[4] == 1,
    "owned popup background must be opaque over underlying wizard text")
safePrompt.accept.scripts.OnClick()
assert(safeAccepted == 1 and dataCalled == 1 and safeHidden == 1
        and not safePrompt.shown and staticHides == 0,
    "accepting a Gamepad-safe dialog must preserve callback data without Blizzard popup calls")
addon:ShowPopup("OFFHAND_GAMEPAD_SAFE_TEST", "Gamepad")
safePrompt.cancel.scripts.OnClick()
assert(safeCancelled == 1 and safeHidden == 2 and staticHides == 0,
    "cancelling a Gamepad-safe dialog must remain outside Blizzard's focus stack")
StaticPopupDialogs.OFFHAND_GAMEPAD_SAFE_TEST = nil
do
    local old=addon.Mainhand
    local code=string.rep("123 ",900)
    local selected,focused=false,false
    function safePrompt.EditBox:SetFocus() focused=true end
    function safePrompt.EditBox:HighlightText() selected=true end
    addon.Mainhand={GetOriginalLayoutExport=function() return code,"Modern" end}
    addon.L.HUD_BACKUP_TITLE="HUD Backup"
    addon.L.HUD_BACKUP_COPY="Copy"
    addon.L.HUD_BACKUP_IMPORT="Import"
    addon.L.HUD_BACKUP_SCOPE="Edit Mode only"
    addon.L.HUD_BACKUP_SELECT="Select All"
    addon:ShowHUDBackup()
    assert(safePrompt.shown and safePrompt.EditBox.text==code and safePrompt.text.text:find("Modern"))
    safePrompt.EditBox.text="accidental edit"
    safePrompt.accept.scripts.OnClick()
    assert(safePrompt.shown and safePrompt.EditBox.text==code and focused and selected)
    safePrompt.cancel.scripts.OnClick()
    assert(not safePrompt.shown)
    addon.Mainhand=old
end

do
    local previousText = addon.L["FOREVER_GAMEPAD_SINGLE_SCREEN_LAYOUT_TEXT"]
    local previousName = LAYOUT_STYLE_GAMEPAD
    addon.L["FOREVER_GAMEPAD_SINGLE_SCREEN_LAYOUT_TEXT"] = "Use the Gamepad preset. Restore '%s' later."
    LAYOUT_STYLE_GAMEPAD = "Gamepad preset"
    local choice
    addon.HUD.ApplyForeverRecoveryChoice = function(_, value)
        assert(safePrompt.shown, "the recovery action must run before the clicked card closes")
        choice = value
    end

    addon:ShowForeverLayoutRecoveryPrompt("fallback", "Offhand Gamepad", "Gamepad")
    assert(safePrompt.shown and staticShows == 0
        and safePrompt.text.text == "Use the Gamepad preset. Restore 'Offhand Gamepad' later."
        and safePrompt.accept.text == "Gamepad preset", "Gamepad recovery must name its own preset")
    safePrompt.accept.scripts.OnClick()
    assert(choice == "fallback" and not safePrompt.shown)

    addon:ShowForeverLayoutRecoveryPrompt("restore", "Offhand Gamepad", "Gamepad")
    local characterSetup = addon.CharacterSetup
    local setupChecks = 0
    addon.CharacterSetup = { Refresh = function()
        setupChecks = setupChecks + 1
        addon:ShowPopup("OFFHAND_HUD_SETUP_REMINDER")
        return true
    end }
    addon:RefreshMainhandLayoutAttention()
    assert(setupChecks == 0 and safePrompt.popupKey == "OFFHAND_FOREVER_RESTORE_LAYOUT",
        "automatic HUD setup must not replace the visible Gamepad recovery card")
    assert(safePrompt.shown and safePrompt.cancel.text == addon.L["FOREVER_KEEP_CURRENT_LAYOUT"],
        "the Gamepad restore prompt must offer to keep the current preset")
    safePrompt.accept.scripts.OnClick()
    assert(choice == "restore" and not safePrompt.shown)
    addon:RefreshMainhandLayoutAttention()
    assert(setupChecks == 1, "setup may resume after the Gamepad recovery card closes")
    addon:HidePopup("OFFHAND_HUD_SETUP_REMINDER")
    addon.CharacterSetup = characterSetup
    addon.HUD.ApplyForeverRecoveryChoice = nil
    addon.L["FOREVER_GAMEPAD_SINGLE_SCREEN_LAYOUT_TEXT"] = previousText
    LAYOUT_STYLE_GAMEPAD = previousName
end

-- Keyboard setup confirmations must sit above the fullscreen wizard, inside
-- Mainhand, without changing any native popup's strata or point handlers.
InputUtil.IsGamepadUIEnabled = function() return false end
do
    local ticket = {inactive = true, restoreLayoutID = 6, restoreLayoutName = "Inactive Suite"}
    local key, text = "FOREVER_INACTIVE_LAYOUT_TEXT", "The addon for '%s' is disabled. Use Modern?"
    local before, applied = addon.L[key], false
    local hideNotice = StaticPopup_Hide
    StaticPopup_Hide = function(id) assert(id ~= "OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT") end
    addon.L[key] = text
    addon.HUD.ApplyForeverRecoveryChoice = function(_, choice, data)
        assert(choice == "fallback" and data.session == ticket and safePrompt.shown)
        applied = true
    end
    addon:ShowForeverLayoutRecoveryPrompt("fallback", ticket.restoreLayoutName, "Modern", {isSpanned=false}, ticket)
    assert(safePrompt.text.text == string.format(text, ticket.restoreLayoutName) and not safePrompt.alternate.shown,
        "a disabled addon does not imply a missing monitor or require a Companion reload")
    safePrompt.accept.scripts.OnClick()
    assert(applied)
    StaticPopup_Hide = hideNotice
    addon.HUD.ApplyForeverRecoveryChoice, addon.L[key] = nil, before
end
addon.Viewport = { GetMetrics = function() return {
    isSpanned = true, gameWidth = 1950, gameLeft = 1097, gameRight = 3047,
    gameBottom = 4, gameTop = 1101,
} end }
assert(loadfile("UI/Controls.lua"))("Offhand", addon)
addon.UIControls.FitDialog = function() return 0.8 end
do
    local oldForever, oldMainhand, oldPrint = addon.isForever, addon.Mainhand, addon.Print
    local name, saved, reload = "Offhand Main - Example", 0, 0
    addon.isForever = true
    addon:InitializePopups()
    addon.Print = function() end
    addon.Mainhand = {
        CanRefreshRestoredLayout = function(_, expected) return expected == name end,
        CreateOrUpdateEditModeLayout = function()
            assert(safePrompt.shown, "the refresh must use the live player's button")
            saved = saved + 1
            return true, name, 2, "active"
        end,
        PromptReload = function() reload = reload + 1 end,
    }
    local function offer()
        return addon:ShowPopup("OFFHAND_MAINHAND_LAYOUT_ATTENTION", nil, nil, name)
    end
    local prompt = offer()
    assert(prompt == safePrompt and prompt.accept.text == addon.L.MAINHAND_LAYOUT_REFRESH
        and prompt.text.text == addon.L.MAINHAND_LAYOUT_REFRESH_BODY and saved == 0)
    name = "Another"
    prompt.accept.scripts.OnClick()
    assert(saved == 0, "an intervening layout selection must invalidate the refresh")
    offer().cancel.scripts.OnClick()
    assert(saved == 0 and reload == 0, "declining refresh must leave the restored HUD unchanged")
    offer().accept.scripts.OnClick()
    assert(saved == 1 and reload == 1 and not prompt.shown, "explicit refresh should offer a reload")
    addon._mainhandLayoutAttentionDismissed = nil
    local approval = {id=6, name=name, session={restoreLayoutID=6}}
    addon.Mainhand.CreateOrUpdateEditModeLayout = function(_, options)
        assert(options.refreshModern == approval and not addon._mainhandLayoutAttentionDismissed,
            "restore marked its own approval stale before saving the inactive row")
        return true, name, 2, "active"
    end
    addon:RefreshRestoredHUDLayout(name, approval)
    assert(addon._mainhandLayoutAttentionDismissed and reload == 2)
    addon._mainhandLayoutAttentionDismissed = nil
    addon.isForever, addon.Mainhand, addon.Print = oldForever, oldMainhand, oldPrint
    addon:InitializePopups()
end
do
    local originalForever = addon.isForever
    local oldSpecial = UISpecialFrames
    UISpecialFrames = {"OtherPanel"}
    addon.isForever = true
    do
        local restored, kept = 0, 0
        local previousScale, hideNotice = UIParent.GetEffectiveScale, StaticPopup_Hide
        StaticPopup_Hide = function(id) assert(id ~= "OFFHAND_FOREVER_RESTORE_LAYOUT") end
        UIParent.GetEffectiveScale = function() return .64 end
        addon.HUD.ApplyForeverRecoveryChoice = function(_, kind)
            assert(kind == "restore" and safePrompt.shown, "restore must keep its hardware click until selection")
            restored = restored + 1
        end
        addon.HUD.CancelForeverRecoveryChoice = function(_, kind)
            assert(kind == "restore")
            kept = kept + 1
        end
        local function restore()
            addon:ShowForeverLayoutRecoveryPrompt("restore", "Saved", "Modern")
            assert(safePrompt.shown and safePrompt.popupKey == "OFFHAND_FOREVER_RESTORE_LAYOUT"
                and staticShows == 0 and UISpecialFrames[2] == safePrompt.name and #UISpecialFrames == 2)
        end
        restore()
        safePrompt:Hide() -- Escape through UISpecialFrames
        assert(kept == 1 and #UISpecialFrames == 1)
        restore()
        addon:HideForeverLayoutRecoveryPrompt("restore")
        assert(kept == 1 and #UISpecialFrames == 1, "temporarily hiding restore must preserve the saved choice")
        restore()
        safePrompt.cancel.scripts.OnClick()
        restore()
        safePrompt.accept.scripts.OnClick()
        assert(kept == 2 and restored == 1 and #UISpecialFrames == 1,
            "restore and cancel clicks must each run their own callback once")
        UIParent.GetEffectiveScale, StaticPopup_Hide = previousScale, hideNotice
        addon.HUD.ApplyForeverRecoveryChoice, addon.HUD.CancelForeverRecoveryChoice = nil, nil
    end
    local key, applied, cancelled = "OFFHAND_DISPLAY_SWITCH", 0, 0
    local request = {}
    StaticPopupDialogs[key] = {
        text = "Load %s?", button1 = "Apply", button2 = "Cancel",
        offhandAcceptBeforeHide = true,
        OnAccept = function(frame, data)
            assert(frame.shown and request == data)
            applied = applied + 1
        end,
        OnCancel = function() cancelled = cancelled + 1 end,
    }
    local offer = addon:ShowPopup(key, "One screen", nil, request)
    assert(offer == safePrompt and staticShows == 0, "Forever display offer entered Blizzard popup pool")
    assert(UISpecialFrames[2] == offer.name, "keyboard display offers must still close on Escape")
    offer.accept.scripts.OnClick()
    assert(applied == 1 and not offer.shown and #UISpecialFrames == 1)
    addon:ShowPopup(key, "Two screens", nil, request).cancel.scripts.OnClick()
    assert(cancelled == 1 and not offer.shown)
    addon:ShowPopup(key, "One screen", nil, request)
    addon:HidePopup(key)
    assert(not offer.shown and staticHides == 0 and staticShows == 0)
    do
        local recovery = "OFFHAND_CONFIRM_RECOVERY"
        local previous = StaticPopupDialogs[recovery]
        local moved = 0
        StaticPopupDialogs[recovery] = {
            text = "%s", button1 = "Accept", button2 = "Cancel", hideOnEscape = true,
            OnAccept = function() moved = moved + 1 end,
        }
        local prompt = addon:ShowPopup(recovery, "Recover two windows?")
        assert(prompt == safePrompt and UISpecialFrames[2] == prompt.name,
            "keyboard recovery must receive Escape before the game menu")
        prompt:Hide()
        assert(#UISpecialFrames == 1 and not prompt.popupKey and moved == 0,
            "Escape must release the recovery preview without applying it")
        addon:ShowPopup(recovery, "Recover?").cancel.scripts.OnClick()
        assert(#UISpecialFrames == 1 and moved == 0)
        addon:ShowPopup(recovery, "Recover?").accept.scripts.OnClick()
        assert(#UISpecialFrames == 1 and moved == 1)
        local style = addon.IsGamepadUIEnabled
        addon.IsGamepadUIEnabled = function() return true end
        addon:ShowPopup(recovery, "Recover?")
        assert(#UISpecialFrames == 1, "gamepad recovery must keep its native input path")
        addon:HidePopup(recovery)
        addon.IsGamepadUIEnabled = style
        StaticPopupDialogs[recovery] = previous
    end
    for _, event in ipairs({"PLAYER_CAMPING", "PLAYER_QUITING"}) do
        addon.WhatsNew = {afterRecovery = function() error("guide during countdown") end}
        addon:ShowPopup(key, "One screen", nil, request)
        events.OnEvent(nil, event)
        assert(not addon.WhatsNew.afterRecovery)
        addon.WhatsNew = nil
        assert(not offer.shown and applied == 1 and #UISpecialFrames == 1)
        assert(UISpecialFrames[1] == "OtherPanel" and staticHides == 0)
    end
    UISpecialFrames = oldSpecial
    StaticPopupDialogs[key] = nil
    addon.isForever = originalForever
end
StaticPopupDialogs.OFFHAND_WIZARD_SKIP_MAINHAND_LAYOUT = {
    text = 'Confirm', button1 = 'Finish', button2 = 'Back',
    OnAccept = function(_, callback) callback() end,
}
local confirmed = 0
local prompt = addon:ShowPopup('OFFHAND_WIZARD_SKIP_MAINHAND_LAYOUT', nil, nil,
    function() confirmed = confirmed + 1 end)
assert(prompt.strata == 'TOOLTIP' and staticShows == 0 and prompt.width == 440
        and prompt.height == prompt.text.height + 70 and prompt.height < 120,
    "short confirmations should size to their text and action row")
assert(prompt.points[1][2] == UIParent and prompt.points[1][4] == 2072 / 0.8,
    'setup confirmation must use Mainhand geometry, not a stale anchor')
events.OnEvent(nil, "PLAYER_CAMPING")
assert(prompt.shown, "the logout handler must leave unrelated prompts alone")
prompt.accept.scripts.OnClick()
assert(confirmed == 1 and not prompt.shown, 'owned setup confirmation must preserve callback data')
-- Guide placement and the HUD completion/reload prompts must never enter the
-- native stack, even in keyboard UI. Reuse must not inherit the previous card's
-- anchor or accidentally invoke its callback when a new prompt replaces it.
local setupKeys = {
    "OFFHAND_WEBSITE_LINK", "OFFHAND_DISCORD_LINK",
    "OFFHAND_CONFIRM_WINDOWED_MODE", "OFFHAND_CONFIRM_PLACEMENT",
    "OFFHAND_CONFIRM_PROFILE",
    "OFFHAND_CONFIRM_MANUAL_LAYOUT", "OFFHAND_CONFIRM_MANUAL_LAYOUT_FOREVER",
    "OFFHAND_MAINHAND_LAYOUT_RELOAD", "OFFHAND_MAINHAND_LAYOUT_SELECT",
}
for _, key in ipairs(setupKeys) do
    local previous = StaticPopupDialogs[key]
    local accepts, cancels = 0, 0
    StaticPopupDialogs[key] = {
        text = "Review %s", button1 = "Continue", button2 = "Back",
        OnAccept = function(_, data) accepts = accepts + data end,
        OnCancel = function() cancels = cancels + 1 end,
    }
    local card = addon:ShowPopup(key, "placement", nil, 2)
    assert(card == prompt and staticShows == 0 and card.strata == "TOOLTIP"
            and card.text.text == "Review placement"
            and card.points[1][2] == UIParent and card.points[1][3] == "BOTTOMLEFT"
            and card.points[1][4] == 2072 / 0.8 and card.points[1][5] == 552.5 / 0.8,
        key .. " must open centered inside Mainhand without a native TOP/seam anchor")
    addon:ShowPopup(key, "placement", nil, 2)
    assert(accepts == 0 and cancels == 0, "replacing a prompt must not accept or cancel it")
    card.cancel.scripts.OnClick()
    assert(cancels == 1 and accepts == 0 and not card.shown)
    addon:ShowPopup(key, "placement", nil, 2).accept.scripts.OnClick()
    assert(accepts == 2 and not card.shown, "owned dialogs must retain callback data")
    addon:ShowPopup(key, "placement", nil, 2)
    assert(addon:HidePopup(key) and not card.shown and staticHides == 0,
        "hiding an owned setup prompt must leave the native stack untouched")
    StaticPopupDialogs[key] = previous
end
-- Reload callbacks must run while the clicked parent is visible. Ordinary
-- callbacks retain hide-first semantics, and reopened cards survive cleanup.
do
    local key = "OFFHAND_MAINHAND_LAYOUT_RELOAD"
    local accepts, hides = 0, 0
    local definition = {
        text = "Reload", button1 = "Reload", button2 = "Later",
        offhandAcceptBeforeHide = true,
        OnHide = function() hides = hides + 1 end,
        OnAccept = function(card, data)
            assert(card.shown and hides == 0 and data == 42,
                "reload must retain the visible hardware-click target until its callback")
            accepts = accepts + 1
        end,
    }
    StaticPopupDialogs[key] = definition
    addon:ShowPopup(key,nil,nil,42).accept.scripts.OnClick()
    assert(accepts == 1 and hides == 1 and not prompt.shown)
    -- Daylight's setup reload also needs a visible click target.
    local providerKey = "OFFHAND_DAYLIGHTUI_HUD_RELOAD"
    definition.offhandSetupPopup = true
    StaticPopupDialogs[providerKey] = definition
    hides = 0
    local providerCard = addon:ShowPopup(providerKey, nil, nil, 42)
    assert(providerCard == prompt and staticShows == 0)
    providerCard.accept.scripts.OnClick()
    assert(accepts == 2 and hides == 1 and not providerCard.shown)
    StaticPopupDialogs[providerKey] = nil
    definition.offhandSetupPopup = nil
    definition.OnAccept = function()
        addon:ShowPopup(key,nil,nil,99)
    end
    addon:ShowPopup(key).accept.scripts.OnClick()
    assert(prompt.shown and prompt.data == 99,
        "a callback reopening the same definition must keep its replacement card")
    addon:HidePopup(key)
    definition.offhandAcceptBeforeHide = nil
    definition.OnAccept = function(card) assert(not card.shown, "ordinary callbacks remain hide-first") end
    addon:ShowPopup(key).accept.scripts.OnClick()
    definition.offhandAcceptBeforeHide = true
    definition.OnAccept = function() error("cancel must not invoke accept") end
    addon:ShowPopup(key).cancel.scripts.OnClick()
    assert(not prompt.shown)
    StaticPopupDialogs[key] = nil
end
addon:ShowManualReloadPrompt()
assert(prompt.popupKey == "OFFHAND_SETUP_MANUAL_RELOAD" and prompt.strata == "TOOLTIP"
        and not prompt.definition.OnAccept and not prompt.cancel.shown and staticShows == 0,
    "manual reload must only show the owned instruction card, with no reload callback")
prompt.accept.scripts.OnClick()
assert(not prompt.shown, "closing instructions must not request a native reload")
addon:ShowPopup("OFFHAND_NATIVE_KEYBOARD_PROBE")
assert(staticShows == 1, "unrelated keyboard popups must retain their existing native route")
staticShows = 0
local reminderCharacter = OffhandCharDB
local reminderEditMode = addon.HasBlizzardEditMode
OffhandCharDB = {mainhandLayoutDeferred = true}
addon.HasBlizzardEditMode = function() return true end
do
    local previous = addon.EditModeLibrary
    addon.EditModeLibrary = {HandlesDisplaySetup = function() return true end}
    assert(not addon:RefreshMainhandLayoutAttention() and not addon._hudSetupReminderShown
        and OffhandCharDB.mainhandLayoutDeferred, "a display link defers the reminder without declining it")
    addon.EditModeLibrary = previous
end
assert(addon:RefreshMainhandLayoutAttention() and prompt.popupKey == "OFFHAND_HUD_SETUP_REMINDER",
    "previously skipped HUD setup must offer recovery at the next entry check")
assert(not addon:RefreshMainhandLayoutAttention(), "HUD reminders must not repeat in one UI session")
prompt.cancel.scripts.OnClick()
assert(OffhandCharDB.hudSetupReminderDeclined, "explicit decline must persist per character")
addon._hudSetupReminderShown = nil
assert(not addon:RefreshMainhandLayoutAttention(), "declined reminders must stay suppressed across sessions")
OffhandCharDB.hudSetupReminderDeclined = nil
local resumed = 0
addon.Wizard = {OpenHUDSetup = function() resumed = resumed + 1 end}
assert(addon:RefreshMainhandLayoutAttention())
prompt.accept.scripts.OnClick()
assert(resumed == 1 and OffhandCharDB.mainhandLayoutDeferred,
    "resuming must open HUD setup without claiming the layout is repaired")
addon.Wizard, addon.HasBlizzardEditMode, addon._hudSetupReminderShown = nil, reminderEditMode, nil
local priorMainhand, priorCharacterSetup = addon.Mainhand, addon.CharacterSetup
addon.Mainhand = {GetGeometrySignature = function() return "character-test" end}
OffhandCharDB = {}
addon.Wizard = {OpenHUDSetup = function() resumed = resumed + 1 end}
assert(loadfile("Core/CharacterSetup.lua"))("Offhand", addon)
assert(addon.CharacterSetup:Show("CHARACTER_SETUP_WAITING_FOR_SPAN"))
assert(prompt.shown and prompt.strata == "TOOLTIP" and not prompt.alternate.shown
        and prompt.accept.text == addon.L.POPUP_BTN_GOT_IT
        and prompt.cancel.shown and prompt.cancel.text == addon.L.CHARACTER_SETUP_HIDE_SPAN_NOTICE,
    "the span notice must offer both temporary and persistent dismissal")
addon.CharacterSetup:Hide()
assert(not OffhandCharDB.hudSpanNoticeDismissed, "hiding the notice must not persist dismissal")
assert(addon.CharacterSetup:Show("CHARACTER_SETUP_WAITING_FOR_SPAN"))
prompt.accept.scripts.OnClick()
assert(not prompt.shown and addon.CharacterSetup.spanNoticeDismissed
        and not OffhandCharDB.hudSpanNoticeDismissed and not OffhandCharDB.characterSetup,
    "Got it must only acknowledge the notice for this UI session")
assert(addon.CharacterSetup:Show("CHARACTER_SETUP_WAITING_FOR_SPAN"))
prompt.cancel.scripts.OnClick()
assert(not prompt.shown and OffhandCharDB.hudSpanNoticeDismissed and not OffhandCharDB.characterSetup,
    "the persistent dismissal button must save only the notice preference")
local characterMessage = rawget(addon.L, "CHARACTER_SETUP_TEXT")
addon.L.CHARACTER_SETUP_TEXT = "Set up this character's HUD\n\nChoose how to set up your HUD.\n\n%s"
assert(addon.CharacterSetup:Show("CHARACTER_SETUP_READY"))
assert(prompt.popupKey == "OFFHAND_CHARACTER_SETUP" and prompt.strata == "TOOLTIP"
        and prompt.alternate.shown and prompt.alternate.text == addon.L.CHARACTER_SETUP_CUSTOMIZE,
    "the three-choice character check must use the owned Mainhand popup in keyboard UI")
assert(prompt.width == 520 and prompt.height > 120 and not prompt.EditBox.shown
        and prompt.accept.points[1][4] + prompt.accept.width / 2
            < prompt.alternate.points[1][4] - prompt.alternate.width / 2
        and prompt.alternate.points[1][4] + prompt.alternate.width / 2
            < prompt.cancel.points[1][4] - prompt.cancel.width / 2,
    "a reused character card must expand for its paragraphs and keep three distinct actions")
addon.L.CHARACTER_SETUP_TEXT = characterMessage
prompt.alternate.scripts.OnClick()
assert(resumed == 2 and OffhandCharDB.characterSetup.choice == "customize"
        and not OffhandCharDB.characterSetup.complete,
    "the owned third button must preserve the character's Customize choice")
addon.Mainhand, addon.CharacterSetup, addon.Wizard = priorMainhand, priorCharacterSetup, nil
OffhandCharDB = reminderCharacter
StaticPopupDialogs.OFFHAND_WIZARD_SKIP_MAINHAND_LAYOUT = nil
local aim = assert(addon:ShowControllerSpanHint("CONTROLLER_SPAN_ON_HINT"))
assert(aim.cancel.text == addon.L.CONTROLLER_SPAN_WHY)
aim.cancel.scripts.OnClick()
assert(aim.shown and aim.text.text == addon.L.CONTROLLER_SPAN_EXPLANATION and not aim.cancel.shown,
    "Why align aim opens the explanation in the same Mainhand card")
aim.accept.scripts.OnClick()
assert(not aim.shown, "Close dismisses the explanation")
addon.Viewport, addon.UIControls = nil, nil

CreateFrame = originalCreateFrame
UIParent = originalUIParent
StaticPopup_Show = originalStaticPopupShow
StaticPopup_Hide = originalStaticPopupHide
addon._foreverGamepadEditModeControlsPrompt = nil
addon._gamepadSafePopup = nil
addon.API = nil
addon.HUD = nil
InputUtil, Enum = nil, nil

local initSource = assert(io.open("Core/Init.lua", "rb")):read("*a")
for _, obsolete in ipairs({
    "Performance diagnostics:", "AA diagnostics:", "Scaling diagnostics:",
    "Nameplate frame diagnostics:", "Nameplate visibility diagnostics:",
    "Addon bag diagnostics:",
    "Forever native bag diagnostics:", "Panel reload diagnostics:",
    "Panel motion diagnostics:", "Group-frame diagnostics:",
    "Protected-HUD diagnostics:",
}) do
    assert(not initSource:find(obsolete, 1, true),
        "resolved test probe remains in /offhand diag: " .. obsolete)
end
for _, current in ipairs({
    "Topology diagnostics:", "Combat text diagnostics:",
    "Speech bubble diagnostics:", "Group loot diagnostics:", "Pet battle diagnostics:",
    "Edit Mode layout diagnostics:",
}) do
    assert(initSource:find(current, 1, true),
        "current support diagnostic is missing: " .. current)
end
local printedDiagnostic
DEFAULT_CHAT_FRAME = {
    AddMessage = function(_, message) printedDiagnostic = message end,
}
addon:Print("Optional diagnostic=%s", nil)
assert(printedDiagnostic and string.find(printedDiagnostic,
        "Optional diagnostic=unavailable", 1, true),
    "a missing optional diagnostic value aborted formatted chat output")
local initOnEvent = events.OnEvent
local attentionPopup
StaticPopup_Show = function(name) attentionPopup = name end
addon.isForever = false
addon.Mainhand = { NeedsEditModeLayoutAttention = function() return true, "missing" end }
assert(addon:RefreshMainhandLayoutAttention()
        and attentionPopup == "OFFHAND_MAINHAND_LAYOUT_ATTENTION",
    "an existing setup missing its generated HUD layout must receive a repair action")
StaticPopupDialogs.OFFHAND_MAINHAND_LAYOUT_ATTENTION.OnCancel()
attentionPopup = nil
assert(not addon:RefreshMainhandLayoutAttention() and attentionPopup == nil,
    "declining Mainhand HUD repair must suppress repeats for the current UI session")
addon._mainhandLayoutAttentionDismissed = nil
local repairPrint, reloadPrompted
addon.Mainhand = {
    NeedsEditModeLayoutAttention = function() return true, "missing" end,
    CreateOrUpdateEditModeLayout = function()
        return true, "Offhand - Mainhand - Tester", 12
    end,
    PromptReload = function() reloadPrompted = true end,
}
addon.Print = function(_, key, name, moved)
    repairPrint = { key, name, moved }
end
StaticPopupDialogs.OFFHAND_MAINHAND_LAYOUT_ATTENTION.OnAccept()
assert(repairPrint and repairPrint[2] == "Offhand - Mainhand - Tester"
        and repairPrint[3] == 12 and reloadPrompted,
    "the migration repair action must preserve the layout name and moved-system count")
addon.Mainhand = nil
assert(not addon:HasBlizzardEditMode(),
    "a Classic-family client without an Edit Mode module must retain legacy ownership")
C_AddOns = {
    DoesAddOnExist = function(name) return name == "Blizzard_EditMode" end,
}
assert(addon:HasBlizzardEditMode(),
    "Classic and Anniversary clients must detect load-on-demand Blizzard Edit Mode")
C_AddOns = nil
GetAddOnInfo = function(name)
    return name == "Blizzard_EditMode" and name or nil
end
assert(addon:HasBlizzardEditMode(),
    "legacy addon discovery must detect Blizzard Edit Mode before its API is loaded")
GetAddOnInfo = function(name) return name, nil, nil, nil, nil, "MISSING", "INSECURE" end
assert(not addon:HasBlizzardEditMode(), "Wrath echoes the names of missing addons")
GetAddOnInfo = nil
assert(loadfile("Core/Config.lua"))("Offhand", addon)
local messages = {}
addon.Print = function(_, message) messages[#messages + 1] = message end

OffhandDB = { deckWidthRatio = 0.55, hudScale = 0.85 }
addon:InitializeConfig()
assert(addon.db.deckWidthRatio == 0.55, "migration changed seam")
assert(addon.db.hudScale == 0.85, "migration changed HUD scale")
OffhandDB = "invalid"
addon:InitializeConfig()
local defaultSeam = addon.db.deckWidthRatio
local defaultHeight = addon.db.gameHeightRatio
addon:ResetConfig()
assert(addon.db.deckWidthRatio == defaultSeam)
assert(addon.db.gameHeightRatio == defaultHeight)
assert(registeredEvents.CINEMATIC_START and registeredEvents.CINEMATIC_STOP,
    "cinematic viewport recovery events were not registered")
assert(registeredEvents.PLAYER_CONTROL_LOST and registeredEvents.PLAYER_CONTROL_GAINED,
    "Blizzard input-ownership events were not registered")

local calls = 0
addon.UpdateViewport = function() calls = calls + 1 end
addon.UpdateCanvas = function() assert(not combat) end
combat = true
for i = 1, 20 do addon:ApplyFullLayout() end
assert(calls == 0, "layout ran during combat")
combat = false
events.OnEvent(nil, "PLAYER_REGEN_ENABLED")
assert(calls == 1, "combat requests were not coalesced")
do
    local original, forever = addon.Canvas, addon.isForever
    local released, drained = false, false
    addon.isForever = true
    addon.Canvas = {
        ResetForeverMapZone = function() error("map reset failed") end,
        ReleaseCombatPanelClamps = function() released = true; error("clamp release failed") end,
    }
    combat = true
    addon:RunOrQueueCombat(function() drained = true end)
    combat = false
    events.OnEvent(nil, "PLAYER_REGEN_ENABLED")
    assert(released and drained, "independent cleanup errors must not strand queued actions")
    addon.Canvas, addon.isForever = original, forever
end
addon.UpdateCanvas = function() error("injected layout failure") end
addon:ApplyFullLayout()
assert(messages[#messages] == "MSG_LAYOUT_ERROR", "failure was hidden")
addon.UpdateCanvas = function() addon:ApplyFullLayout() end
addon:ApplyFullLayout()
assert(calls == 3, "layout guard did not recover or prevent recursion")

local menuRefreshes, tooltipRefreshes = 0, 0
local previousViewport, previousMenus, previousPopupBounds = addon.Viewport, addon.MenuPlacement, addon.PopupBounds
addon.Viewport = {GetMetrics=function() return {isSpanned=false} end}
addon.MenuPlacement = {Refresh=function() menuRefreshes=menuRefreshes+1 end}
addon.PopupBounds = {ApplyLayout=function() tooltipRefreshes=tooltipRefreshes+1 end}
local previousPopupModule = addon.modules.PopupBounds
addon.modules.PopupBounds = addon.PopupBounds
addon.UpdateCanvas = function() end
addon:ApplyFullLayout()
assert(menuRefreshes==1,"single-window fallback must refresh owned open menus, not only spanned HUD")
assert(tooltipRefreshes==1,"single-window fallback must release tooltip comparison bounds")
addon.Viewport.GetMetrics = function() return {isSpanned=true} end
addon:ApplyFullLayout()
assert(tooltipRefreshes==2,"spanned layout must refresh tooltip comparison bounds once")
addon.Viewport,addon.MenuPlacement,addon.PopupBounds=previousViewport,previousMenus,previousPopupBounds
addon.modules.PopupBounds=previousPopupModule

do
    local oldViewport=addon.Viewport
    local rootWrites=0
    addon.Viewport={GetMetrics=function()return{isSpanned=true}end,
        ApplyGlobalScale=function()rootWrites=rootWrites+1 end}
    local before=calls
    addon:ApplyFullLayout(true)
    assert(calls==before+1 and rootWrites==0,'external scale refresh must run geometry without replacing root scale')
    addon:ApplyFullLayout()
    assert(rootWrites==1,'ordinary layout lost its scale ownership')
    addon.Viewport=oldViewport
end

do
    local oldViewport=addon.Viewport
    local rootWrites=0
    addon.Viewport={GetMetrics=function()return{isSpanned=true}end,
        ApplyGlobalScale=function()rootWrites=rootWrites+1 end}
    local before=calls
    addon:ApplyFullLayout(true)
    assert(calls==before+1 and rootWrites==0,'external scale refresh must run geometry without replacing root scale')
    addon:ApplyFullLayout()
    assert(rootWrites==1,'ordinary layout lost its scale ownership')
    addon.Viewport=oldViewport
end

-- Verify ADDON_LOADED initializes Canvas and SeamRedirect without recursion / stack overflow
UIParent = {
    GetEffectiveScale = function() return 1 end,
    GetWidth = function() return 4000 end,
    GetHeight = function() return 2560 end,
    GetLeft = function() return 0 end,
    GetRight = function() return 4000 end,
    GetTop = function() return 2560 end,
    GetBottom = function() return 0 end,
    GetScale = function() return 1 end,
    SetScale = function() end,
}
WorldFrame = { ClearAllPoints = function() end, SetAllPoints = function() end, SetPoint = function() end }
hooksecurefunc = function() end
UISpecialFrames = {}
addon.Viewport = {
    GetMetrics = function()
        return { isSpanned = true, gameWidth = 2560, gameHeight = 1440, deckWidth = 1440, bezel = 0, gameLeft = 1440, gameRight = 4000, gameBottom = 0, gameTop = 1440 }
    end,
    Apply = function() end,
}
local function makeMockFrame()
    local f = {}
    f.RegisterEvent = function() end
    f.SetScript = function(_, name, fn) events[name] = fn end
    f.SetFrameStrata = function() end
    f.SetFrameLevel = function() end
    f.CreateTexture = function() return { SetAllPoints = function() end } end
    f.SetAllPoints = function() end
    f.ClearAllPoints = function() end
    f.SetPoint = function() end
    f.Hide = function() end
    f.Show = function() end
    f.HookScript = function() end
    return f
end
CreateFrame = function() return makeMockFrame() end
assert(loadfile("Core/CanvasCompatibility.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasFrameState.lua"))("Offhand", addon)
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
assert(loadfile("Core/Canvas.lua"))("Offhand", addon)
assert(loadfile("Core/HUDCompatibility.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientPolicy.lua"))("Offhand", addon)
assert(loadfile("Core/HUDRecovery.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientFrames.lua"))("Offhand", addon)
assert(loadfile("Core/SeamRedirect.lua"))("Offhand", addon)
C_Timer = {After=function() end}
local initOk, initErr = pcall(function()
    initOnEvent(nil, "ADDON_LOADED", "Offhand")
end)
assert(initOk, "ADDON_LOADED failed with error: " .. tostring(initErr))
assert(type(addon.InitializeCanvas) == "function", "InitializeCanvas missing")
assert(type(addon.InitializeSeamRedirect) == "function", "InitializeSeamRedirect missing")

-- Display changes are a burst during Companion spanning. The prior timer must
-- be cancelled, persistence capture suspended, and layout restored only after
-- the final geometry settles.
local displayTimers = {}
C_Timer.NewTimer = function(delay, fn)
    local timer = { delay = delay, fn = fn, cancelled = false }
    function timer:Cancel() self.cancelled = true end
    displayTimers[#displayTimers + 1] = timer
    return timer
end
-- A root or provider scale write can start a new display event synchronously,
-- after the old debounce has fired. Exercise the real layout entry point.
do
    local vp, bridges, recovery = addon.Viewport, addon.Bridges, addon.Recovery
    local restore = addon.Canvas.RestorePersistentFrames
    local before, staleWork = calls, 0
    local function supersede() initOnEvent(nil, "UI_SCALE_CHANGED") end
    local function stale() staleWork = staleWork + 1 end
    addon.Recovery = {RepairSettingsPanelSize = stale}
    addon.Canvas.RestorePersistentFrames = stale
    addon.Viewport = {ApplyGlobalScale = supersede, GetMetrics = vp.GetMetrics}
    addon.Bridges = {RefreshScale = stale}
    initOnEvent(nil, "DISPLAY_SIZE_CHANGED")
    displayTimers[#displayTimers].fn()
    assert(calls == before and staleWork == 0 and addon._displayGeometryTransitionActive,
        "superseded root scale pass reached provider, viewport or panel restoration")
    addon.Viewport, addon.Bridges = vp, {RefreshScale = supersede}
    displayTimers[#displayTimers].fn()
    assert(calls == before and staleWork == 0 and addon._displayGeometryTransitionActive,
        "superseded provider pass reached viewport or panel restoration")
    addon.Bridges, addon.Recovery = bridges, recovery
    addon.Canvas.RestorePersistentFrames = restore
end
local displayApplies, displayRestores = 0, 0
local displayGuideRefreshes, previousDisplayGuide = 0, addon.Onboarding
addon.Onboarding = {RefreshDisplayState = function()
    assert(addon._displayGeometryTransitionActive == false,
        "guide readiness must refresh after the transition flag is cleared")
    displayGuideRefreshes = displayGuideRefreshes + 1
end}
addon.ApplyFullLayout = function() displayApplies = displayApplies + 1 end
addon.Canvas.RestorePersistentFrames = function() displayRestores = displayRestores + 1 end
initOnEvent(nil, "DISPLAY_SIZE_CHANGED")
local superseded = displayTimers[#displayTimers]
initOnEvent(nil, "UI_SCALE_CHANGED")
local finalTimer = displayTimers[#displayTimers]
assert(superseded.cancelled == true, "display debounce did not cancel the superseded geometry pass")
assert(addon._displayGeometryTransitionActive == true, "display transition did not suspend persistence capture")
superseded.fn()
assert(displayApplies == 0, "superseded display geometry pass applied a layout")
assert(displayGuideRefreshes == 0, "superseded display generation refreshed the guide")
finalTimer.fn()
assert(displayApplies == 1 and displayRestores == 1,
    "settled display geometry did not apply and restore exactly once")
assert(addon._displayGeometryTransitionActive == false,
    "display transition remained active after settled layout restore")
assert(displayGuideRefreshes == 1, "settled display geometry must refresh the guide exactly once")

-- A graphics reset can settle while combat still blocks layout writes. A later
-- reset must invalidate work already queued by the older debounce callback.
local originalRunOrQueueCombat = addon.RunOrQueueCombat
local queuedDisplayWork = {}
addon.RunOrQueueCombat = function(_, callback) queuedDisplayWork[#queuedDisplayWork + 1] = callback end
local appliesBeforeQueue, restoresBeforeQueue = displayApplies, displayRestores
local oldLibrary, oldHUD = addon.EditModeLibrary, addon.HUD
local dismissals, offers = 0, 0
addon.EditModeLibrary = {
    HasLinks=function() return true end,
    DismissDisplayOffer=function() dismissals=dismissals+1 end,
    ObserveDisplay=function() end,
}
addon.HUD = {UpdateForeverRecoveryLayout=function()
    assert(not addon._displayGeometryTransitionActive)
    offers=offers+1
end}
initOnEvent(nil, "DISPLAY_SIZE_CHANGED")
displayTimers[#displayTimers].fn()
initOnEvent(nil, "DISPLAY_SIZE_CHANGED")
displayTimers[#displayTimers].fn()
assert(#queuedDisplayWork == 2)
queuedDisplayWork[1]()
assert(displayApplies == appliesBeforeQueue and displayRestores == restoresBeforeQueue
        and addon._displayGeometryTransitionActive,
    "a superseded combat-queued resize must not restore layout or end the newer transition")
assert(displayGuideRefreshes == 1, "stale queued geometry must not refresh guide readiness")
assert(dismissals==2 and offers==0)
queuedDisplayWork[2]()
assert(offers==1)
do
    local wasForever = addon.isForever
    addon.isForever = true
    addon.EditModeLibrary.HasLinks = function() return false end
    initOnEvent(nil, "DISPLAY_SIZE_CHANGED")
    displayTimers[#displayTimers].fn()
    assert(offers == 1, "unlinked recovery ran during resize")
    queuedDisplayWork[3]()
    assert(offers == 2, "unlinked Forever recovery must run after geometry commits")
    addon.isForever = wasForever
end
addon.EditModeLibrary,addon.HUD = oldLibrary,oldHUD
assert(displayApplies == appliesBeforeQueue + 2 and displayRestores == restoresBeforeQueue + 2
        and not addon._displayGeometryTransitionActive,
    "only the latest combat-queued display reset may restore the settled layout")
assert(displayGuideRefreshes == 3, "only settled transitions may refresh guide readiness")
addon.RunOrQueueCombat = originalRunOrQueueCombat
addon.Onboarding = previousDisplayGuide

-- In-engine cinematics can restore WorldFrame across the entire spanned
-- window. Start/stop transitions must reassert only the viewport after
-- Blizzard settles, cancel stale transition timers, and coalesce combat work.
local cinematicTimers = {}
C_Timer.After = function(delay, fn)
    cinematicTimers[#cinematicTimers + 1] = { delay = delay, fn = fn }
end
local cinematicApplies = 0
local rawMouseRefreshes = 0
local onboardingCloses, cinematicPopupShows = 0, 0
local skipDialogHook
local skipDialog = {
    shown = false,
    points = {},
    IsShown = function(self) return self.shown end,
    IsForbidden = function() return false end,
    IsProtected = function() return false end,
    GetEffectiveScale = function() return 1 end,
    ClearAllPoints = function(self) self.points = {} end,
    SetPoint = function(self, ...) self.points[#self.points + 1] = {...} end,
    HookScript = function(_, event, fn) if event == "OnShow" then skipDialogHook = fn end end,
}
CinematicFrame = { closeDialog = skipDialog, IsShown = function() return true end }
GetScreenWidth = function() return UIParent:GetWidth() end
addon.db.enabled = true
addon.isForever = true
addon.Viewport.Apply = function() cinematicApplies = cinematicApplies + 1 end
addon.RawMouse = {Refresh = function() rawMouseRefreshes = rawMouseRefreshes + 1 end}
addon.Onboarding = {Close = function() onboardingCloses = onboardingCloses + 1 end}
StaticPopup_Show = function() cinematicPopupShows = cinematicPopupShows + 1 end
addon.ApplyFullLayout = function() error("cinematic recovery rebuilt the full layout") end
initOnEvent(nil, "CINEMATIC_START")
assert(type(skipDialogHook) == "function",
    "Forever cinematic start must observe the native skip dialog without replacing key handling")
skipDialog.shown = true
skipDialogHook(skipDialog)
local skipPoint = skipDialog.points[#skipDialog.points]
assert(skipPoint and skipPoint[1] == "CENTER" and skipPoint[2] == UIParent
        and skipPoint[3] == "BOTTOMLEFT",
    "shown cinematic skip dialog must be centered in the visible Mainhand rectangle")
addon.isForever = false
addon:ShowCompanionNotice("HANDOFF", { topologyStatus = "ABSENT" })
assert(addon:IsCinematicOrMovieActive() and onboardingCloses == 1
        and cinematicPopupShows == 0,
    "intro cinematics must hide first-launch UI and suppress automatic popups so Escape reaches Blizzard")
local startTimers = cinematicTimers
cinematicTimers = {}
CinematicFrame.IsShown = function() return false end
skipDialog.shown = false
initOnEvent(nil, "CINEMATIC_STOP")
local stopTimers = cinematicTimers
for _, timer in ipairs(startTimers) do timer.fn() end
assert(cinematicApplies == 0, "stale cinematic-start timers were not superseded")
assert(#stopTimers == 5 and stopTimers[1].delay == 0
        and stopTimers[2].delay == 0.1 and stopTimers[3].delay == 0.5
        and stopTimers[4].delay == 0.5 and stopTimers[5].delay == 0.75,
    "cinematic recovery did not schedule the expected settling passes")
for _, timer in ipairs(stopTimers) do timer.fn() end
assert(cinematicApplies == 3, "cinematic stop did not reassert the viewport")
assert(rawMouseRefreshes == 1,
    "cinematic stop did not refresh native raw-mouse registration")
assert(not addon:IsCinematicOrMovieActive(),
    "cinematic stop must release automatic UI deferral")
MovieFrame = { IsShown = function() return true end }
local popupsBeforeMovie = cinematicPopupShows
addon:ShowForeverLayoutRecoveryPrompt("fallback", "Offhand")
assert(cinematicPopupShows == popupsBeforeMovie and addon._automaticUIPendingAfterCinematic,
    "movie playback must suppress recovery popups without relying on cinematic events")
MovieFrame = nil
addon._automaticUIPendingAfterCinematic = nil

-- Flight paths, fears, and charms fire PLAYER_CONTROL_LOST / PLAYER_CONTROL_GAINED
-- during normal gameplay. When no Offhand UI is open, regaining control must NOT
-- re-trigger EvaluateEntryNotices or reopen a previously dismissed setup guide.
addon._automaticUIPendingAfterCinematic = nil
cinematicTimers = {}
local flightGuideOpens = 0
local savedOnboarding = addon.Onboarding
addon.Onboarding = {
    IsOpen = function() return false end,
    Open = function() flightGuideOpens = flightGuideOpens + 1 end,
    Close = function() end,
}
initOnEvent(nil, "PLAYER_CONTROL_LOST")
assert(addon:IsBlizzardInputReserved() and not addon._automaticUIPendingAfterCinematic,
    "PLAYER_CONTROL_LOST with no open Offhand UI must not schedule automatic UI replay")
initOnEvent(nil, "PLAYER_CONTROL_GAINED")
for _, timer in ipairs(cinematicTimers) do timer.fn() end
assert(not addon:IsBlizzardInputReserved() and flightGuideOpens == 0,
    "ending a flight path or fear must not reopen dismissed onboarding or notices")

-- If Onboarding actually WAS open when PLAYER_CONTROL_LOST fired, defer and resume it.
local onboardingOpen = true
addon.Onboarding = {
    IsOpen = function() return onboardingOpen end,
    Open = function() flightGuideOpens = flightGuideOpens + 1; onboardingOpen = true end,
    Close = function() onboardingOpen = false end,
}
cinematicTimers = {}
initOnEvent(nil, "PLAYER_CONTROL_LOST")
assert(not onboardingOpen and addon._automaticUIPendingAfterCinematic,
    "PLAYER_CONTROL_LOST must close and defer an actually open onboarding window")
initOnEvent(nil, "PLAYER_CONTROL_GAINED")
assert(#cinematicTimers > 0, "PLAYER_CONTROL_GAINED must schedule resume when open UI was deferred")
addon._automaticUIPendingAfterCinematic = nil
addon.Onboarding = savedOnboarding

-- Some first-character intros reserve player input without a cinematic frame.
-- Automatic UI and inherited workspace restoration must remain deferred until
-- Blizzard returns control.
local inputRestoreCalls = 0
addon.Canvas.RestorePersistentFrames = function() inputRestoreCalls = inputRestoreCalls + 1 end
initOnEvent(nil, "PLAYER_CONTROL_LOST")
addon:ShowCompanionNotice("HANDOFF", { topologyStatus = "ABSENT" })
assert(addon:IsBlizzardInputReserved() and cinematicPopupShows == popupsBeforeMovie
    and addon._automaticUIPendingAfterCinematic,
    "PLAYER_CONTROL_LOST must suppress and defer automatic UI attempted during control loss")
cinematicTimers = {}
addon.Canvas.persistentRestorePendingForInput = true
initOnEvent(nil, "PLAYER_CONTROL_GAINED")
assert(not addon:IsBlizzardInputReserved() and inputRestoreCalls == 1,
    "PLAYER_CONTROL_GAINED must release and resume inherited workspace restoration")
for _, timer in ipairs(cinematicTimers) do timer.fn() end

cinematicTimers = {}
combat = true
initOnEvent(nil, "CINEMATIC_STOP")
for _, timer in ipairs(cinematicTimers) do timer.fn() end
assert(cinematicApplies == 3, "cinematic viewport changed during combat")
combat = false
initOnEvent(nil, "PLAYER_REGEN_ENABLED")
assert(cinematicApplies == 4, "combat cinematic recovery was not coalesced")

-- Disabled profiles must not mutate Blizzard frame placement or user CVars at login.
local loginMutations = 0
addon.db.enabled = false
addon.ApplyFullLayout = function() end
ChatFrame1 = { SetClampedToScreen = function() loginMutations = loginMutations + 1 end }
ContainerFrame1 = { SetUserPlaced = function() loginMutations = loginMutations + 1 end }
PlayerFrame = { SetUserPlaced = function() loginMutations = loginMutations + 1 end }
SetCVar = function() loginMutations = loginMutations + 1 end
initOnEvent(nil, "PLAYER_LOGIN")
assert(loginMutations == 0, "disabled Offhand profile mutated Blizzard frames or CVars at login")

-- Forever owns protected HUD placement through Blizzard Edit Mode. Login may
-- normalize bag placement, but must not mark PlayerFrame, TargetFrame or the
-- minimap as user-placed; even that seemingly harmless write can taint secret
-- status-bar values when CharacterFrame later closes.
local foreverBagMutations, foreverHudMutations = 0, 0
addon.db.enabled = true
addon.isForever = true
ChatFrame1 = { SetClampedToScreen = function() end }
ContainerFrame1 = { SetUserPlaced = function() foreverBagMutations = foreverBagMutations + 1 end }
PlayerFrame = { SetUserPlaced = function() foreverHudMutations = foreverHudMutations + 1 end }
TargetFrame = { SetUserPlaced = function() foreverHudMutations = foreverHudMutations + 1 end }
MinimapCluster = { SetUserPlaced = function() foreverHudMutations = foreverHudMutations + 1 end }
initOnEvent(nil, "PLAYER_LOGIN")
assert(foreverBagMutations == 1,
    "Forever login regression did not exercise the enabled placement path")
assert(foreverHudMutations == 0,
    "Forever login must not mutate protected PlayerFrame, TargetFrame or minimap placement")

-- Forever /reload may emit PLAYER_LOGOUT without PLAYER_LEAVING_WORLD. Capture
-- visibility there, and do not let a later teardown event overwrite it.
local capturedOpenPanels
local capturedProfileOpenPanels
addon.db.enabled = true
addon.db.restoreWorkspaceOnReload = true
addon.db.savedWorkspacePositions = { TestWorkspaceFrame = { x = 10, y = 20 } }
TestWorkspaceFrame = { IsVisible = function() return true end }
addon.db.savedWorkspacePositions.ItemTextFrame = {x=20, y=30}
addon.db.openWorkspacePanels = {ItemTextFrame=true}
ItemTextFrame = {IsVisible=function() return true end}
addon.ForeverPersistence = {
    SaveOpenPanels = function(_, panels)
        capturedOpenPanels = {}
        for name, value in pairs(panels) do capturedOpenPanels[name] = value end
    end,
    SaveProfileSnapshot = function()
        capturedProfileOpenPanels = {}
        for name, value in pairs(addon.db.openWorkspacePanels or {}) do
            capturedProfileOpenPanels[name] = value
        end
    end,
}
initOnEvent(nil, "PLAYER_LOGOUT")
assert(capturedOpenPanels and capturedOpenPanels.TestWorkspaceFrame == true,
    "PLAYER_LOGOUT must capture open workspace panels for /reload")
assert(capturedProfileOpenPanels and capturedProfileOpenPanels.TestWorkspaceFrame == true,
    "the complete Forever snapshot must be written after open-panel capture")
assert(not capturedOpenPanels.ItemTextFrame and not capturedProfileOpenPanels.ItemTextFrame
    and addon.db.savedWorkspacePositions.ItemTextFrame,
    "logout must keep an open book's position without persisting its reading session")
ItemTextFrame = nil
TestWorkspaceFrame.IsVisible = function() return false end
local zoneExit
addon.Canvas.ResetForeverMapZone = function(_, inWorld, event)
    assert(not inWorld)
    zoneExit = event
end
initOnEvent(nil, "PLAYER_LEAVING_WORLD")
assert(zoneExit == "PLAYER_LEAVING_WORLD", "distinguish a loading screen from a combat reset")
addon.Canvas.ResetForeverMapZone = nil
assert(capturedOpenPanels.TestWorkspaceFrame == true,
    "a later teardown event must not overwrite the captured visibility snapshot")

-- Forever may hide panels before the first teardown event is delivered. The
-- continuously tracked state must survive that already-hidden first snapshot.
addon._openPanelsCapturedForTransition = false
addon.db.openWorkspacePanels = { TestWorkspaceFrame = true }
capturedOpenPanels = nil
TestWorkspaceFrame.IsVisible = function() return false end
initOnEvent(nil, "PLAYER_LOGOUT")
assert(capturedOpenPanels and capturedOpenPanels.TestWorkspaceFrame == true,
    "PLAYER_LOGOUT must preserve the last explicit open state after Blizzard teardown hiding")

do
    local priorMap, priorSpells = WorldMapFrame, PlayerSpellsFrame
    local priorForever = addon.isForever
    addon.isForever = true
    addon.db.savedWorkspacePositions.WorldMapFrame = {x=100,y=300}
    addon.db.savedWorkspacePositions.PlayerSpellsFrame = {x=200,y=400}
    for _, mapOpen in ipairs({true, false}) do
        WorldMapFrame = {IsShown=function() return mapOpen end}
        PlayerSpellsFrame = {IsShown=function() return not mapOpen end}
        addon.db.openWorkspacePanels = {WorldMapFrame=not mapOpen, PlayerSpellsFrame=mapOpen}
        addon._openPanelsCapturedForTransition = false
        initOnEvent(nil, "PLAYER_LOGOUT")
        assert(capturedProfileOpenPanels.WorldMapFrame == (mapOpen or nil))
        assert(capturedProfileOpenPanels.PlayerSpellsFrame == (not mapOpen or nil))
    end
    addon.db.savedWorkspacePositions.WorldMapFrame = nil
    addon.db.savedWorkspacePositions.PlayerSpellsFrame = nil
    WorldMapFrame, PlayerSpellsFrame = priorMap, priorSpells
    addon.isForever = priorForever
end

-- A restricted return from IsShown succeeds at pcall. Lua 5.1 cannot create
-- a native secret boolean, so mark an opaque value and check that it never
-- becomes open/closed intent or prevents the rest of the real handler running.
do
    local priorBridges, priorSecret = addon.Bridges, issecretvalue
    local priorMap, priorSpells = WorldMapFrame, PlayerSpellsFrame
    local priorWorkspace = addon.Canvas.IsFrameOnWorkspace
    local secret, unrelatedReads, childReads, forbiddenReads = {}, 0, 0, 0
    issecretvalue = function(value) return rawequal(value, secret) end
    local function root(shown, parent)
        return {[0]=io.stdout, IsShown=function() return shown end,
            GetParent=function() return parent end}
    end
    addon.Bridges = {PrepareTransition=function() end,
        MatchName=function(_, rule, key) return rule=="bagNamespace.logoutScan" and key:match("^TestTransitionBag") end}
    TestTransitionUnrelated = root(true, UIParent)
    TestTransitionUnrelated.IsShown = function() unrelatedReads=unrelatedReads+1; return secret end
    TestTransitionBagChild = root(true, {})
    TestTransitionBagChild.IsShown = function() childReads=childReads+1; return true end
    TestTransitionBagShown = root(true, UIParent)
    TestTransitionBagSecret = root(secret, UIParent)
    TestTransitionBagHidden = root(false, UIParent)
    TestTransitionBagGeometry = root(true, UIParent)
    TestTransitionBagForbidden = root(true, UIParent)
    TestTransitionBagForbidden.IsForbidden = function() return true end
    TestTransitionBagForbidden.IsShown = function() forbiddenReads=forbiddenReads+1; return true end
    TestTransitionSaved = {IsVisible=function() return secret end}
    TestTransitionUnreadable = {IsVisible=function() error("unreadable") end}
    WorldMapFrame = {IsShown=function() return secret end}
    PlayerSpellsFrame = {IsShown=function() error("unreadable") end}
    addon.Canvas.IsFrameOnWorkspace = function(frame)
        if frame == TestTransitionBagGeometry then return secret end
        return true
    end
    addon.db.savedWorkspacePositions = {WorldMapFrame={}, PlayerSpellsFrame={},
        TestTransitionSaved={}, TestTransitionUnreadable={}}
    addon.db.openWorkspacePanels = {WorldMapFrame=true, PlayerSpellsFrame=true}
    addon._openPanelsCapturedForTransition = false
    initOnEvent(nil, "PLAYER_LEAVING_WORLD")
    assert(unrelatedReads==0 and childReads==0 and forbiddenReads==0,
        "logout must not query visibility for unrelated, nested or forbidden frames")
    assert(capturedProfileOpenPanels.WorldMapFrame==true and capturedProfileOpenPanels.PlayerSpellsFrame==true,
        "unknown root visibility must preserve the last explicit intent through the profile save")
    assert(capturedOpenPanels.TestTransitionBagShown and addon.db.savedWorkspacePositions.TestTransitionBagShown)
    for _,name in ipairs({"TestTransitionBagSecret","TestTransitionBagHidden","TestTransitionBagChild",
        "TestTransitionBagGeometry","TestTransitionBagForbidden","TestTransitionSaved","TestTransitionUnreadable"}) do
        assert(not capturedOpenPanels[name] and not capturedProfileOpenPanels[name],name.." was spuriously opened")
    end
    addon.Bridges, issecretvalue, addon.Canvas.IsFrameOnWorkspace = priorBridges, priorSecret, priorWorkspace
    WorldMapFrame, PlayerSpellsFrame = priorMap, priorSpells
    for _,name in ipairs({"TestTransitionUnrelated","TestTransitionBagChild","TestTransitionBagShown",
        "TestTransitionBagSecret","TestTransitionBagHidden","TestTransitionBagGeometry","TestTransitionBagForbidden",
        "TestTransitionSaved","TestTransitionUnreadable"}) do _G[name]=nil end
    addon.db.savedWorkspacePositions = {TestWorkspaceFrame={x=10,y=20}}
end

-- Restore Window can leave Forever without any loaded exact topology. Do not
-- replace the last spanned-session visibility snapshot with the temporary
-- single-screen state during logout or /reload.
addon._openPanelsCapturedForTransition = false
addon.db.openWorkspacePanels = { TestWorkspaceFrame = true }
capturedOpenPanels = nil
addon.Viewport.GetMetrics = function()
    return { isSpanned = false, topologyStatus = "ABSENT" }
end
addon.Viewport.IsSingleScreenRecovery = function(_, metrics)
    return metrics and not metrics.isSpanned
        and (metrics.topologyStatus == "MISMATCH" or metrics.topologyStatus == "ABSENT")
end
initOnEvent(nil, "PLAYER_LOGOUT")
assert(capturedOpenPanels == nil and addon.db.openWorkspacePanels.TestWorkspaceFrame == true,
    "Forever absent-topology recovery must preserve the last workspace visibility snapshot")

-- A welcome acknowledgement is not calibration completion. Entry notices must
-- resume enabled incomplete setups, but leave completed/disabled users alone.
do
    local queue, opened = {}, 0
    C_Timer.After = function(_, callback) queue[#queue + 1] = callback end
    addon.IsBlizzardInputReserved = function() return false end
    addon.HideCompanionNotices = function() end
    addon.HideResolvedSpanPrompts = function() end
    addon.RefreshCompanionNoticeState = function() return false end
    addon.RefreshMainhandLayoutAttention = function() end
    addon.ApplyFullLayout = function() end
    addon.RawMouse = nil
    local zoneEntry
    addon.Canvas = {ResetForeverMapZone = function(_, inWorld, event)
        assert(inWorld)
        zoneEntry = event
    end}
    addon.Viewport.GetMetrics = function() return {isSpanned = false} end
    addon.Onboarding = {Open = function() opened = opened + 1 end}
    addon.IsWelcomeDismissed = function() return true end
    addon.GetOnboardingResumeStep = function() return nil end
    local complete = false
    addon.IsSetupComplete = function() return complete end
    addon.db.firstRunComplete = false
    addon.db.enabled = true
    -- The preceding cases tear down the simulated UI. This block represents
    -- a fresh session using the same fixture.
    addon._loggingOut = nil
    addon._displayGeometryTransitionActive = false
    local function Enter(first, initialLogin, reload)
        if first then addon._hasEnteredWorld = nil end
        initOnEvent(nil, "PLAYER_ENTERING_WORLD", initialLogin, reload)
        assert(zoneEntry == "PLAYER_ENTERING_WORLD", "pass the zone transition to the persistent map")
        zoneEntry = nil
        local count = 0
        while #queue > 0 do
            count = count + 1
            assert(count < 10, "entry notices must not poll indefinitely")
            table.remove(queue, 1)()
        end
    end
    Enter(true)
    assert(opened == 1, "login must resume a dismissed welcome whose calibration is incomplete")
    Enter(false)
    assert(opened == 1, "zone transitions must not repeatedly reopen onboarding")
    complete = true
    Enter(true)
    assert(opened == 1, "completed users must not be forced through setup again")
    complete, addon.db.enabled = false, false
    addon.db.automaticSetupSuppressed = true
    addon.GetOnboardingResumeStep = function() return 6 end
    Enter(true)
    assert(opened == 1, "a deliberately disabled profile must not receive incomplete-setup prompts")
    addon.db.enabled = true
    addon.Viewport.GetMetrics = function() return {isSpanned = true} end
    local restores = {}
    addon.isForever = true
    addon.Canvas.RestorePersistentFrames = function(canvas)
        restores[#restores + 1] = canvas.workspaceRestorePending and "reopen" or "layout"
        canvas.workspaceRestorePending = nil
    end
    Enter(true, true, false)
    Enter(true, false, true)
    Enter(false, false, false)
    assert(table.concat(restores, ",") == "reopen,reopen,layout",
        "login and reload must request saved visibility once, while zoning only reapplies layout")
    addon.Viewport.GetMetrics = function() return {isSpanned = false} end
    Enter(true, true, false)
    assert(addon.Canvas.workspaceRestorePending and #restores == 3,
        "login before spanning must leave saved visibility pending")
    addon.Canvas.workspaceRestorePending = nil
    addon.db.restoreWorkspaceOnReload = false
    Enter(true, true, false)
    assert(not addon.Canvas.workspaceRestorePending, "disabled restoration must not arm a login request")

    local previousRestore, previousApply, previousMetrics = addon.db.restoreWorkspaceOnReload, addon.ApplyFullLayout, addon.Viewport.GetMetrics
    -- A reload can enter the world while size and scale events are still
    -- settling. The display pass must restore saved visibility exactly once.
    addon.db.restoreWorkspaceOnReload = true
    addon.Viewport.GetMetrics = function() return {isSpanned = true} end
    local applies = 0
    addon.ApplyFullLayout = function() applies = applies + 1 end
    initOnEvent(nil, "DISPLAY_SIZE_CHANGED")
    Enter(true, false, true)
    assert(applies == 0 and #restores == 3 and addon.Canvas.workspaceRestorePending,
        "entry opened saved panels during a pending display transition")

    local superseded = displayTimers[#displayTimers]
    addon.ApplyFullLayout = function()
        applies = applies + 1
        initOnEvent(nil, "UI_SCALE_CHANGED")
    end
    superseded.fn()
    assert(applies == 1 and #restores == 3 and addon.Canvas.workspaceRestorePending,
        "a new scale event during layout must keep saved visibility pending")

    addon.ApplyFullLayout = function() applies = applies + 1 end
    displayTimers[#displayTimers].fn()
    assert(applies == 2 and #restores == 4 and restores[4] == "reopen",
        "the final display generation must consume saved visibility once")
    addon.db.restoreWorkspaceOnReload, addon.ApplyFullLayout, addon.Viewport.GetMetrics = previousRestore, previousApply, previousMetrics
end
-- Exercise Init's actual timer ordering. On 71542 the map can be shown
-- throughout the port, but only visible on the workspace after restoration.
do
    local now, timers, order = 0, {}, 0
    C_Timer.After = function(delay, fn)
        order = order + 1
        timers[#timers+1] = {time=now+delay, order=order, fn=fn}
    end
    local function drain()
        while #timers>0 do
            assert(order<40, "map transfer did not settle")
            table.sort(timers,function(a,b)
                return a.time<b.time or (a.time==b.time and a.order<b.order)
            end)
            local timer=table.remove(timers,1)
            now=timer.time
            timer.fn()
        end
    end
    local player, displayed, kind = 1453, 1453, "none"
    local workspace, visible, requests = true, true, 0
    addon.Viewport.GetMetrics=function() return {isSpanned=true} end
    addon.db.persistentWorkspacePanels=true
    addon.ApplyFullLayout=function() workspace=true end
    addon.Canvas.RestorePersistentFrames=function() visible=true end
    IsInInstance=function() return kind~="none",kind end
    WorldMapFrame={
        IsShown=function() return true end, IsVisible=function() return visible end,
        IsMaximized=function() return false end, IsForbidden=function() return false end,
        GetMapID=function() return displayed end,
    }
    C_Map={GetBestMapForUnit=function() return player end, OpenWorldMap=function(id)
        assert(visible and workspace and not combat and id==player)
        requests,displayed=requests+1,id
    end}
    assert(loadfile("Core/CanvasMapPresentation.lua"))("Offhand",addon)
    addon.CanvasMapPresentation.InstallBehavior(addon.Canvas,{IsFrameOnWorkspace=function() return workspace end})
    initOnEvent(nil,"PLAYER_ENTERING_WORLD",false,true)
    drain()
    assert(requests==0,"never infer a crossing from a reload")
    initOnEvent(nil,"PLAYER_LEAVING_WORLD")
    player,kind,workspace,visible=1460,"pvp",false,false
    initOnEvent(nil,"PLAYER_ENTERING_WORLD",false,false)
    drain()
    assert(displayed==1460 and requests==1,"refresh WSG after Init restores the workspace")
    player,kind,workspace,visible=1453,"none",false,false
    initOnEvent(nil,"PLAYER_ENTERING_WORLD",false,false)
    initOnEvent(nil,"ZONE_CHANGED_NEW_AREA")
    drain()
    assert(displayed==1453 and requests==2,"return once even with an unpaired entry and overlapping zone event")
end
print("PASS: lifecycle, entry notice resumption, disabled isolation and completed-setup preservation")

