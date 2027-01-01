StaticPopupDialogs = {}
--[[
    tests/wizard-autoconfig.lua
    Verifies 1-click Auto-Configuration heuristics, Options:AutoConfigure,
    Wizard dialog initialization, button bindings, and slash command routing.
--]]

local frames = {}
local registeredEvents = {}
local slashCmds = {}

SLASH_OFFHAND1 = "/offhand"
SlashCmdList = {}
UISpecialFrames = {}

function CreateFrame(kind, name, parent, template)
    local f = {
        kind = kind,
        name = name,
        parent = parent,
        template = template,
        shown = false,
        points = {},
        scripts = {},
        hooks = {},
        texts = {},
        enabled = true,
        checked = false,
        val = 0.36,
        children = {},
        regions = {},
    }
    if parent and type(parent) == "table" and parent.children then
        table.insert(parent.children, f)
    end
    function f:GetChildren() return unpack(self.children) end
    function f:SetParent(nextParent)
        if self.parent and self.parent.children then
            for i,child in ipairs(self.parent.children) do if child==self then table.remove(self.parent.children,i);break end end
        end
        self.parent=nextParent
        if nextParent and nextParent.children then table.insert(nextParent.children,self) end
    end
    function f:GetRegions() return unpack(self.regions) end
    function f:GetObjectType() return self.kind end
    function f:IsObjectType(kind) return self.kind == kind end
    function f:GetLeft() return self.points["TOPLEFT"] and self.points["TOPLEFT"].x or 0 end
    function f:GetRight() return (self:GetLeft() or 0) + (self.width or 0) end
    function f:GetStringWidth() return string.len(self.text or "") * 6 end
    function f:GetFontString() return { GetStringWidth = function() return string.len(self.text or "") * 6 end, SetTextColor = function() end } end
    function f:SetSize(w, h) self.width, self.height = w, h end
    function f:GetSize() return self.width, self.height end
    function f:GetWidth() return self.width or 0 end
    function f:GetHeight() return self.height or 0 end
    function f:SetWidth(w) self.width = w end
    function f:SetHeight(h) self.height = h end
    function f:GetParent() return self.parent end
    function f:SetScrollChild(c) self.scrollChild = c end
    function f:SetVerticalScroll(v) self.verticalScroll = v end
    function f:GetVerticalScroll() return self.verticalScroll or 0 end
    function f:EnableMouseWheel(enabled) self.mouseWheel = enabled end
    function f:SetPoint(point, rel, relPoint, x, y)
        self.points[point] = { point = point, rel = rel, relPoint = relPoint, x = x, y = y }
        self.firstPoint = self.points[point]
    end
    function f:GetPoint(index)
        if self.firstPoint then
            return self.firstPoint.point, self.firstPoint.rel, self.firstPoint.relPoint, self.firstPoint.x, self.firstPoint.y
        end
    end
    function f:SetAllPoints(relativeTo) self.allPoints = relativeTo end
    function f:ClearAllPoints() self.points = {} end
    function f:SetAutoFocus() end
    function f:SetNumeric() end
    function f:SetMaxLetters() end
    function f:HighlightText() end
    function f:ClearFocus() end
    function f:SetFontObject() end
    function f:SetTextColor() end
    function f:SetTextInsets() end
    function f:SetFrameStrata(strata) self.strata = strata end
    function f:GetFrameStrata() return self.strata end
    function f:SetToplevel(value) self.toplevel = value end
    function f:Raise() self.raised = true end
    function f:EnableKeyboard(enabled) self.keyboardEnabled = enabled end
    function f:SetPropagateKeyboardInput(enabled) self.propagateKeyboard = enabled end
    function f:EnableMouse() end
    function f:SetMovable() end
    function f:SetClampedToScreen() end
    function f:RegisterForDrag() end
    function f:SetScript(evt, handler) self.scripts[evt] = handler end
    function f:HookScript(event, callback)
        self.hooks[event] = self.hooks[event] or {}
        table.insert(self.hooks[event], callback)
    end
    function f:Show()
        if self.name == "OffhandSetupWizardFrame" then
            assert(next(self.points),
                "wizard must be anchored before Show; OnShow cannot position an unanchored native frame")
        end
        self.shown = true
        if self.scripts["OnShow"] then self.scripts["OnShow"](self) end
        for _, callback in ipairs(self.hooks.OnShow or {}) do callback(self) end
    end
    function f:Hide()
        self.shown = false
        if self.scripts["OnHide"] then self.scripts["OnHide"](self) end
        for _, callback in ipairs(self.hooks.OnHide or {}) do callback(self) end
    end
    function f:SetShown(shown) if shown then self:Show() else self:Hide() end end
    function f:IsShown() return self.shown end
    function f:SetText(t) self.text = t end
    function f:GetFontString()
        if not f._fontString then f._fontString = { SetPoint = function() end, SetJustifyH = function() end, SetWidth = function(s, width) s.width = width end, SetWordWrap = function(s, enabled) s.wordWrap = enabled end, SetTextColor = function() end } end
        return f._fontString
    end
    function f:GetText() return self.text end
    function f:SetTextColor() end
    function f:SetEnabled(val) self.enabled = val end
    function f:IsEnabled() return self.enabled end
    function f:SetChecked(val) self.checked = val end
    function f:GetChecked() return self.checked end
    function f:LockHighlight() self.highlightLocked = true end
    function f:UnlockHighlight() self.highlightLocked = false end
    function f:SetMinMaxValues(min, max) self.minVal, self.maxVal = min, max end
    function f:SetValueStep(step) self.step = step end
    function f:SetObeyStepOnDrag() end
    function f:SetOrientation() end
    function f:SetValue(v)
        self.val = v
        if self.scripts["OnValueChanged"] then self.scripts["OnValueChanged"](self, v) end
    end
    function f:GetValue() return self.val end
    function f:SetScale(value) self.scale=value end
    function f:SetAlpha(value) self.alpha=value end
    function f:GetScale() return self.scale or 1 end
    function f:SetBackdrop() end
    function f:SetBackdropColor() end
    function f:SetBackdropBorderColor() end
    function f:SetThumbTexture() end
    function f:CreateTexture()
        local t = { Hide=function()end, Show=function()end, ClearAllPoints=function()end,
            SetAllPoints=function()end, SetColorTexture=function(s, ...) s.color = {...} end, SetTexture=function()end,
            SetVertexColor=function(s, ...) s.tint = {...} end,
            SetSize=function(s, width, height) s.width, s.height = width, height end,
            SetPoint=function(s, anchor, relative, relativeAnchor, x, y)
                s.point = {anchor, relative, relativeAnchor, x, y}
            end }
        self.textures = self.textures or {}
        table.insert(self.textures, t)
        return t
    end
    function f:CreateFontString(layer, sublayer, template)
        local fs = {
            text = "",
            shown = true,
            Show = function(s) s.shown=true end,
            Hide = function(s) s.shown=false end,
            IsShown = function(s) return s.shown end,
            points = {},
            SetText = function(s, t) s.text = t end,
            SetWidth = function(s, width) s.width = width end,
            SetHeight = function(s, height) s.height = height end,
            GetHeight = function(s) return s.height or 0 end,
            SetWordWrap = function(s, enabled) s.wordWrap = enabled end,
            SetNonSpaceWrap = function(s, enabled) s.nonSpaceWrap = enabled end,
            SetMaxLines = function(s, count) s.maxLines = count end,
            SetTextScale = function(s, scale) s.textScale = scale end,
            SetTextColor = function() end,
            GetText = function(s) return s.text end,
            SetPoint = function(s, pt, rel, relPt, x, y) s.points[pt] = { rel = rel, relPt = relPt, x = x, y = y } end,
            ClearAllPoints = function(s) s.points = {} end,
            SetJustifyH = function() end,
            SetJustifyV = function() end,
            SetTextColor = function() end,
            SetWidth = function(s, width) s.width = width end,
        }
        return fs
    end
    function f:RegisterEvent(evt) registeredEvents[evt] = true end
    frames[#frames + 1] = f
    if name then _G[name] = f end
    return f
end

UIParent = CreateFrame("Frame", "UIParent")
UIParent:SetSize(4000, 2560)
function UIParent:GetEffectiveScale() return 1.0 end

InCombatLockdown = function() return false end
strtrim = function(s) return (s:gsub("^%s*(.-)%s*$", "%1")) end
strsplit = function(delim, str)
    local t = {}
    for part in string.gmatch(str, "[^" .. delim .. "]+") do table.insert(t, part) end
    return unpack(t)
end

-- Mock C_Timer
C_Timer = {
    After = function(sec, cb) cb() end,
    NewTimer = function(sec, cb) return { Cancel = function() end } end,
}

-- Mock physical resolution: 4000x2560 (portrait left + landscape right)
GetPhysicalScreenSize = function() return 4000, 2560 end
GetScreenWidth = function() return 4000 end
GetScreenHeight = function() return 2560 end
GetBuildInfo = function() return "1.15.5", "58238", "Jan 1 2025", 11505 end
hooksecurefunc = function(t, name, fn) end
C_AddOns = {
    GetAddOnMetadata = function(_, key)
        if key == "Version" then return "2.1.2" end
        if key == "X-Offhand-Release" then return "beta.18" end
        if key == "X-Offhand-Addon-Release" then return "beta.18" end
        if key == "X-Offhand-Companion-Version" then return "2.1.2" end
        if key == "X-Offhand-Companion-Release" then return "beta.18" end
        if key == "X-Offhand-Companion-Protocol" then return "1" end
        if key == "X-Offhand-Companion-Min-Version" then return "2.1.2-beta.18" end
    end,
}

-- Load Offhand modules
local addon = { modules = {} }
assert(loadfile("Core/Init.lua"))("Offhand", addon)
assert(loadfile("Core/ClientRuntime.lua"))("Offhand", addon)
local versionDiagnostics = addon:GetVersionDiagnostics({
    companionVersion = "2.1.2-beta.18",
    companionVersionStatus = "MATCH",
})
assert(versionDiagnostics.clientVersion == "1.15.5"
        and versionDiagnostics.clientBuild == "58238"
        and versionDiagnostics.interfaceVersion == "11505"
        and versionDiagnostics.clientProject == "unknown"
        and versionDiagnostics.addonVersion == "2.1.2-beta.18"
        and versionDiagnostics.companionWriter == "2.1.2-beta.18"
        and versionDiagnostics.companionPaired == "2.1.2-beta.18"
        and versionDiagnostics.companionMinimum == "2.1.2-beta.18"
        and versionDiagnostics.companionProtocol == 1
        and versionDiagnostics.companionStatus == "MATCH",
    "diagnostics must identify the client, addon, and Companion builds")
addon.db = {
    enabled = true,
    firstRunComplete = true,
    layoutPreset = "PORTRAIT_LEFT_LANDSCAPE_RIGHT",
    primaryPosition = "RIGHT",
}
local operatingDiagnostics = addon:GetOperatingDiagnostics({
    isSpanned = true,
    companionTopology = true,
    topologyStatus = "READY",
    preset = "PORTRAIT_LEFT_LANDSCAPE_RIGHT",
    gamePixelLeft = 1440,
    gamePixelBottom = 6,
    gamePixelWidth = 2560,
    gamePixelHeight = 1440,
    workspacePixelLeft = 0,
    workspacePixelBottom = 0,
    workspacePixelWidth = 1440,
    workspacePixelHeight = 2560,
})
assert(operatingDiagnostics.enabled and operatingDiagnostics.spanned
        and operatingDiagnostics.topologySource == "Companion"
        and operatingDiagnostics.layoutPreset == "PORTRAIT_LEFT_LANDSCAPE_RIGHT"
        and operatingDiagnostics.mainhandPosition == "RIGHT"
        and not operatingDiagnostics.inCombat and operatingDiagnostics.setupComplete
        and operatingDiagnostics.mainhandLeft == 1440
        and operatingDiagnostics.mainhandBottom == 6
        and operatingDiagnostics.mainhandWidth == 2560
        and operatingDiagnostics.mainhandHeight == 1440
        and operatingDiagnostics.workspaceLeft == 0
        and operatingDiagnostics.workspaceBottom == 0
        and operatingDiagnostics.workspaceWidth == 1440
        and operatingDiagnostics.workspaceHeight == 2560,
    "diagnostics must expose operating state and exact display rectangles")
assert(StaticPopupDialogs["OFFHAND_COMPANION_VERSION_WARNING"].text
        ~= "POPUP_COMPANION_VERSION_TEXT"
        and StaticPopupDialogs["OFFHAND_COMPANION_VERSION_WARNING"].button1
        ~= "POPUP_BTN_GOT_IT",
    "Companion popups must use readable fallback copy before locale files load")
assert(loadfile("Core/Config.lua"))("Offhand", addon)
assert(loadfile("Core/ManualCanvas.lua"))("Offhand", addon)
assert(loadfile("Core/ManualWindowLayout.lua"))("Offhand", addon)
assert(loadfile("Core/Viewport.lua"))("Offhand", addon)
assert(loadfile("Core/MainhandCompatibility.lua"))("Offhand", addon)
assert(loadfile("Core/HUDCompatibility.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientPolicy.lua"))("Offhand", addon)
assert(loadfile("Core/HUDRecovery.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientFrames.lua"))("Offhand", addon)
assert(loadfile("Core/SeamRedirect.lua"))("Offhand", addon)
assert(loadfile("Core/CanvasCompatibility.lua"))("Offhand", addon)
dofile("tests/support/core-bridges.lua").Load(addon, { "Bridges/Chattynator/Bridge.lua", "Bridges/EllesmereUI/Bridge.lua",
    "Bridges/EllesmereUI/Windows.lua" })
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
assert(loadfile("Locales/enUS.lua"))("Offhand", addon)
assert(loadfile("UI/Themes.lua"))("Offhand", addon)
assert(loadfile("UI/Controls.lua"))("Offhand", addon)
assert(loadfile("Core/WorkspaceScale.lua"))("Offhand", addon)
assert(loadfile("UI/WorkspaceScaleControls.lua"))("Offhand", addon)
assert(loadfile("Core/TopologyDetection.lua"))("Offhand", addon)
assert(loadfile("UI/OptionsActions.lua"))("Offhand", addon)
assert(loadfile("Core/ZoneMap.lua"))("Offhand", addon)
assert(loadfile("Core/MapScale.lua"))("Offhand", addon)
assert(loadfile("UI/Options.lua"))("Offhand", addon)
assert(loadfile("Core/SetupPlacement.lua"))("Offhand", addon)
assert(loadfile("UI/SetupVisuals.lua"))("Offhand", addon)
assert(loadfile("UI/DisplayCheck.lua"))("Offhand", addon)
assert(loadfile("UI/ManualDragGuide.lua"))("Offhand", addon)
assert(loadfile("UI/Onboarding.lua"))("Offhand", addon)
assert(loadfile("UI/Wizard.lua"))("Offhand", addon)

-- Initialize defaults
addon.db = {
    enabled = true,
    layoutPreset = "PORTRAIT_LEFT_LANDSCAPE_RIGHT",
    deckWidthRatio = 0.36,
    primaryPosition = "RIGHT",
    aspectRatioMode = "16_9",
    hudScale = 0.70,
    theme = "CLASSIC",
    firstRunComplete = false,
}

addon:InitializePopups()
local handoffNotice = StaticPopupDialogs["OFFHAND_COMPANION_HANDOFF_NOTICE"]
local topologyWarning = StaticPopupDialogs["OFFHAND_COMPANION_TOPOLOGY_WARNING"]
local versionWarning = StaticPopupDialogs["OFFHAND_COMPANION_VERSION_WARNING"]
assert(not handoffNotice.hasEditBox and not topologyWarning.hasEditBox,
    "layout handoff notices must not imply that Companion needs downloading")
assert(handoffNotice.text:find("versions may already be correct", 1, true),
    "missing-layout guidance must reassure users with matching versions")
assert(handoffNotice.text:find("Span WoW Now", 1, true),
    "missing-layout guidance must give the span action before placement review")
assert(not handoffNotice.text:find("is required", 1, true),
    "missing-layout guidance must not report a version requirement")
assert(versionWarning.hasEditBox,
    "a genuine Companion version mismatch must retain the official download address")

do
    local savedAccount, savedTopology = OffhandDB, OffhandCompanionTopology
    local savedScreenSize = GetPhysicalScreenSize
    local savedWidth, savedHeight = UIParent:GetSize()
    local savedPosition = addon.db.primaryPosition
    local savedWorldFrame = WorldFrame
    OffhandDB = {}
    addon.db.primaryPosition = "LEFT"
    GetPhysicalScreenSize = function() return 3640, 1920 end
    UIParent:SetSize(1456, 768)
    WorldFrame = CreateFrame("Frame")
    WorldFrame.GetEffectiveScale = UIParent.GetEffectiveScale
    OffhandCompanionTopology = nil
    local viewport, manual = addon.Viewport, addon.ManualCanvas
    local companion = {
        schema = 1, physicalWidth = 3640, physicalHeight = 1920, mode = "DUAL_DISPLAY",
        game = { x = 0, y = 0, width = 2560, height = 1440 },
        workspace = { x = 2560, y = 0, width = 1080, height = 1920 },
    }
    assert(manual:RememberFromMetrics(viewport:GetManualPreviewMetrics(), "Older manual layout", "MANUAL"))
    assert(manual:SetGeometryPreference("AUTO"))
    local function expectRememberedManual()
        local result = viewport:GetMetrics()
        assert(result.isSpanned and result.manualCanvas and result.gamePixelWidth == 2330,
            "independent setup must retain its confirmed manual canvas")
        assert(not addon:GetCompanionNoticeKind(result))
    end
    expectRememberedManual() -- Legacy AUTO without a saved onboarding method.
    assert(addon:SetOnboardingSetupMethod("COMPANION"))
    OffhandCompanionTopology = companion
    assert(viewport:GetMetrics().gamePixelWidth == 2560, "legacy Companion AUTO must prefer exact geometry")
    viewport:Apply()
    assert(WorldFrame.points.TOPRIGHT.x == 1024, "exact geometry must anchor the game to Mainhand")

    assert(loadfile("Core/CompanionTopology.lua"))()
    local missing = viewport:GetMetrics()
    assert(not missing.isSpanned and not missing.manualCanvas and missing.gamePixelWidth == 3640
        and missing.topologyStatus == "ABSENT" and missing.manualCanvasState == "EXACT_REQUIRED"
        and OffhandDB.manualCanvases["manual-1"],
        "a packaged placeholder must preserve saved calibration and enter exact recovery")
    viewport:Apply()
    assert(WorldFrame.allPoints == UIParent, "missing topology must release the wrong game rectangle")
    assert(addon:GetCompanionNoticeKind(missing) == "HANDOFF"
        and addon:GetOperatingDiagnostics(missing).topologySource == "Recovery")
    local detection = addon.TopologyDetection.Detect()
    assert(not detection.isSpanned and detection.description:find("Span WoW Now", 1, true),
        "display detection must explain handoff recovery instead of guessing a manual layout")
    assert(addon.Options:AutoConfigure(true).exactRequired and addon.db.primaryPosition == "LEFT",
        "a recovery recommendation must not overwrite calibration while the bridge is missing")
    assert(viewport:GetManualPreviewMetrics().gamePixelWidth == 2330,
        "deliberate manual calibration must still be available")

    assert(manual:SetGeometryPreference("MANUAL"))
    expectRememberedManual()
    assert(manual:SetGeometryPreference("AUTO"))
    for _, method in ipairs({"MANUAL", "FANCYZONES"}) do
        assert(addon:SetOnboardingSetupMethod(method))
        expectRememberedManual()
    end
    assert(addon:SetOnboardingSetupMethod("COMPANION"))
    OffhandCompanionTopology = companion
    GetPhysicalScreenSize = function() return 2560, 1440 end
    UIParent:SetSize(1365.333333, 768)
    local restored = viewport:GetMetrics()
    assert(not restored.isSpanned and restored.topologyStatus == "MISMATCH"
        and addon:GetCompanionNoticeKind(restored) == "TOPOLOGY",
        "a stale span without a native Restore observation must still warn")
    local priorLibrary = addon.EditModeLibrary
    addon.EditModeLibrary = {HandlesDisplaySetup = function() return true end}
    assert(not addon:GetCompanionNoticeKind(restored), "a linked single-screen HUD already explains Restore Window")
    assert(addon:GetCompanionNoticeKind({isSpanned = true, topologyStatus = "MISMATCH"}) == "TOPOLOGY")
    assert(addon:GetCompanionNoticeKind({isSpanned = false, topologyStatus = "MISMATCH",
        manualCanvasState = "EXACT_REQUIRED"}) == "HANDOFF")
    local priorRisk = addon.HasCompanionWindowModeRisk
    addon.HasCompanionWindowModeRisk = function() return true end
    assert(addon:GetCompanionNoticeKind(restored) == "WINDOW_MODE", "window mode risk takes priority")
    addon.HasCompanionWindowModeRisk = priorRisk
    addon.EditModeLibrary.HandlesDisplaySetup = function() return false end
    assert(addon:GetCompanionNoticeKind(restored) == "TOPOLOGY", "unrelated window sizes still warn")
    addon.EditModeLibrary = priorLibrary
    viewport.observedWrathRestore = companion
    for _, preference in ipairs({"AUTO", "EXACT"}) do
        assert(manual:SetGeometryPreference(preference))
        local confirmed = viewport:GetMetrics()
        assert(confirmed.topologyStatus == "RESTORED" and not confirmed.isSpanned)
        assert(not addon:GetCompanionNoticeKind(confirmed) and not confirmed.manualCanvasState)
        assert(not addon.TopologyDetection.Detect().isSpanned)
    end
    viewport.observedWrathRestore = nil
    assert(manual:SetGeometryPreference("AUTO"))
    GetPhysicalScreenSize = function() return 3640, 1920 end
    UIParent:SetSize(1456, 768)
    local respanned = viewport:GetMetrics()
    assert(respanned.isSpanned and respanned.companionTopology and respanned.gamePixelWidth == 2560
        and not addon:GetCompanionNoticeKind(respanned),
        "valid Companion topology must resume without changing configuration")

    do
        local oldGet, oldCVar, oldForever = GetCVar, C_CVar, addon.isForever
        local oldShow, oldShown = addon.ShowPopup, addon._companionNoticesShown
        local fullscreen = "1"
        C_CVar = nil
        GetCVar = function(name) if name == "gxMaximize" then return fullscreen end end
        addon.isForever = true
        assert(not addon:HasCompanionWindowModeRisk(respanned),
            "a full-size native span must not raise a low-resolution warning")
        GetPhysicalScreenSize = function() return 2560, 1440 end
        local accepted = viewport:GetMetrics()
        assert(accepted.isSpanned and addon:GetCompanionNoticeKind(accepted) == "WINDOW_MODE",
            "accepted UI geometry can coexist with a single-monitor native size in Fullscreen (Windowed)")
        local shown = {}
        addon.ShowPopup = function(_, key) shown[#shown+1] = key end
        addon._companionNoticesShown = {}
        addon:ShowCompanionNotice("WINDOW_MODE", accepted)
        addon:ShowCompanionNotice("WINDOW_MODE", accepted)
        assert(#shown == 1 and shown[1] == "OFFHAND_COMPANION_WINDOW_MODE_WARNING",
            "an unchanged fullscreen span must warn once")
        StaticPopupDialogs.OFFHAND_COMPANION_WINDOW_MODE_WARNING.OnAccept()
        addon:HideCompanionNotices()
        addon:ShowCompanionNotice("WINDOW_MODE", accepted)
        assert(#shown == 1, "a display transition must not reopen a dismissed fullscreen warning")
        assert(not addon:RefreshCompanionNoticeState(accepted),
            "a dismissed fullscreen advisory must leave character setup available")
        addon._windowModeWarningDismissed = nil
        for _, mode in ipairs({"0", "unsupported"}) do
            fullscreen = mode
            assert(not addon:GetCompanionNoticeKind(accepted),
                "a single-monitor reading alone must not warn in a working or unknown mode")
        end
        fullscreen = "1"
        companion.mode = "SPLIT_ULTRAWIDE"
        assert(not addon:HasCompanionWindowModeRisk(viewport:GetMetrics()),
            "a single-display split must not receive two-monitor instructions")
        companion.mode = "DUAL_DISPLAY"
        UIParent:SetSize(1365.333333, 768)
        local recovery = viewport:GetMetrics()
        assert(not recovery.isSpanned and addon:HasCompanionWindowModeRisk(recovery)
            and not addon:GetCompanionNoticeKind(recovery),
            "Forever's single-screen HUD recovery must retain ownership of its prompt")
        addon:ShowForeverLayoutRecoveryPrompt("fallback", "My HUD", "Modern", recovery)
        local card = StaticPopupDialogs.OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT
        assert(card.text:find(addon.L["SPAN_WINDOW_MODE_REMEDY"], 1, true) and not card.button3,
            "wrong-mode HUD recovery should explain how to re-span instead of offering a reload")
        assert(manual:SetGeometryPreference("MANUAL"))
        assert(not addon:HasCompanionWindowModeRisk(viewport:GetMetrics()),
            "a stale Companion plan must not deliver Companion instructions during manual placement")
        addon.ShowPopup, addon._companionNoticesShown = oldShow, oldShown
        GetCVar, C_CVar, addon.isForever = oldGet, oldCVar, oldForever
    end

    OffhandDB, OffhandCompanionTopology = savedAccount, savedTopology
    GetPhysicalScreenSize, WorldFrame = savedScreenSize, savedWorldFrame
    addon.db.primaryPosition = savedPosition
    UIParent:SetSize(savedWidth, savedHeight)
end

local readyMatch = {
    topologyStatus = "READY", companionVersionStatus = "MATCH",
}
local readyUnknown = {
    topologyStatus = "READY", companionVersionStatus = "UNKNOWN",
}
local readyMismatch = {
    topologyStatus = "READY", companionVersionStatus = "MISMATCH",
}
assert(addon:GetCompanionNoticeKind(readyMatch, false) == nil,
    "matching Companion topology and version must not show a warning")
assert(addon:GetCompanionNoticeKind(readyUnknown, false) == nil,
    "a valid topology with unknown legacy version must not show a warning")
assert(addon:GetCompanionNoticeKind(readyMismatch, false) == "VERSION",
    "only an explicit version mismatch should request a Companion update")
assert(addon:GetCompanionNoticeKind({ topologyStatus = "ABSENT" }, false) == nil,
    "non-Forever clients must retain their manual-span path")
assert(addon:GetCompanionNoticeKind({ topologyStatus = "MISMATCH", manualCanvas = true }, false) == nil,
    "a remembered independent canvas must supersede stale optional topology")
assert(addon:GetCompanionNoticeKind({ topologyStatus = "ABSENT",
        manualCanvasState = "EXACT_REQUIRED" }, false) == "HANDOFF",
    "explicit exact mode must still explain a missing Companion handoff")
assert(addon:GetCompanionNoticeKind({ topologyStatus = "MISMATCH" }, false) == "TOPOLOGY",
    "non-Forever stale topology must provide layout-only guidance")
addon.isForever = true
assert(addon:GetCompanionNoticeKind({ topologyStatus = "ABSENT" }, false) == nil,
    "Forever must allow an independent remembered-window path without a Companion handoff")
assert(addon:GetCompanionNoticeKind({ topologyStatus = "MISMATCH" }, false) == nil,
    "Forever topology recovery must remain owned by its recovery prompt")
assert(addon:GetCompanionNoticeKind({ topologyStatus = "ABSENT" }, true) == nil,
    "Companion guidance must not compete with an active recovery prompt")
addon.isForever = false

local shownCompanionNotices = {}
local originalCompanionStaticPopupShow = StaticPopup_Show
StaticPopup_Show = function(key)
    shownCompanionNotices[#shownCompanionNotices + 1] = key
end
addon:ShowCompanionNotice("HANDOFF", { topologyStatus = "ABSENT" })
addon:ShowCompanionNotice("HANDOFF", { topologyStatus = "ABSENT" })
assert(#shownCompanionNotices == 1
        and shownCompanionNotices[1] == "OFFHAND_COMPANION_HANDOFF_NOTICE",
    "automatic Companion guidance must appear at most once per UI session")
addon:ShowCompanionNotice("VERSION", {
    companionVersion = "2.1.2-beta.18",
    expectedCompanionVersion = "2.1.2-beta.19",
})
assert(versionWarning.text:find("2.1.2%-beta%.18")
        and versionWarning.text:find("2.1.2%-beta%.19"),
    "version mismatch guidance must identify both actual and required builds")
StaticPopup_Show = originalCompanionStaticPopupShow

local hiddenCompanionPopups = {}
StaticPopup_Hide = function(key) hiddenCompanionPopups[key] = true end
addon.db.firstRunComplete = true
addon._companionNoticesShown = { HANDOFF = true, TOPOLOGY = true, VERSION = true }
local resolvedKind = addon:RefreshCompanionNoticeState({
    topologyStatus = "READY", companionVersionStatus = "MATCH",
    companionTopology = true, isSpanned = true,
})
assert(resolvedKind == nil
        and hiddenCompanionPopups.OFFHAND_COMPANION_HANDOFF_NOTICE
        and hiddenCompanionPopups.OFFHAND_COMPANION_TOPOLOGY_WARNING
        and hiddenCompanionPopups.OFFHAND_COMPANION_VERSION_WARNING
        and hiddenCompanionPopups.OFFHAND_WELCOME_SPAN_WARNING
        and hiddenCompanionPopups.OFFHAND_COMPANION_WARNING,
    "a verified span must dismiss current and legacy Companion/download prompts")
assert(not next(addon._companionNoticesShown),
    "resolved Companion notices must be eligible to appear again after a later regression")
StaticPopup_Hide = nil

local originalManualDiagnostics = addon.ManualCanvas.GetDiagnostics
addon.ManualCanvas.GetDiagnostics = function() return { count = 0 } end
local independentPrompt
StaticPopup_Show = function(key) independentPrompt = key end
addon._independentWindowPromptDismissed = nil
local independentKind = addon:RefreshCompanionNoticeState({
    topologyStatus = "ABSENT", companionTopology = false, isSpanned = false,
    manualCanvasState = "MISMATCH", physicalWidth = 3998, physicalHeight = 2480,
})
assert(independentKind == "INDEPENDENT"
        and independentPrompt == "OFFHAND_CONFIRM_EXISTING_WINDOW",
    "configured upgrades without a remembered canvas must offer explicit recovery")
addon.ManualCanvas.GetDiagnostics = originalManualDiagnostics
StaticPopup_Show = originalCompanionStaticPopupShow

do
    local oldAccount, oldCharacter, oldEditMode = OffhandDB, OffhandCharDB, C_EditMode
    local oldForever, oldGetMetrics, oldAfter = addon.isForever, addon.Viewport.GetMetrics, C_Timer.After
    local oldHide, oldCombat = StaticPopup_Hide, InCombatLockdown
    local oldMainhand, oldEnum = addon.Mainhand, Enum
    local handoff = "OFFHAND_COMPANION_HANDOFF_NOTICE"
    local fallback = "OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT"
    local restore = "OFFHAND_FOREVER_RESTORE_LAYOUT"
    local missing = { topologyStatus = "MISMATCH", manualCanvasState = "EXACT_REQUIRED", isSpanned = false }
    local spanned = { topologyStatus = "READY", companionTopology = true, isSpanned = true }
    local metrics = missing
    local layout = { activeLayout = 4, layouts = {{ layoutName = "Saved Offhand" }} }
    local visible, shown, timers = {}, {}, {}
    OffhandDB = { onboarding = { setupComplete = true, setupMethod = "COMPANION" } }
    OffhandCharDB = { foreverEditModeLayoutID = 4, foreverEditModeLayoutName = "Saved Offhand" }
    addon.isForever = true
    addon.Viewport.GetMetrics = function() return metrics end
    C_EditMode = {
        GetLayouts = function() return layout end,
        SetActiveLayout = function(id) layout.activeLayout = id end,
    }
    C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
    local expectedHUD = "Saved Offhand"
    StaticPopup_Show = function(key, layoutName)
        visible[key] = true
        shown[#shown + 1] = key
        if key == fallback then assert(layoutName == expectedHUD) end
    end
    StaticPopup_Hide = function(key) visible[key] = nil end
    local function Refresh()
        addon.HUD:UpdateForeverRecoveryLayout(metrics)
        addon:RefreshCompanionNoticeState(metrics)
    end
    local function RunTimer()
        assert(#timers == 1)
        table.remove(timers, 1)()
    end

    Refresh()
    assert(#shown == 0, "the Companion notice must wait while Forever checks for a returning span")
    metrics = spanned
    Refresh()
    RunTimer()
    assert(#shown == 0, "a span that returns during the grace period needs no popup")

    metrics = missing
    Refresh()
    InCombatLockdown = function() return true end
    RunTimer()
    assert(#shown == 0, "recovery must wait if the grace period ends during combat")
    InCombatLockdown = oldCombat
    for _, frame in ipairs(frames) do
        if frame.name == "OffhandEventFrame" then frame.scripts.OnEvent(frame, "PLAYER_REGEN_ENABLED") end
    end
    assert(#shown == 1 and shown[1] == fallback and layout.activeLayout == 4,
        "unspanned login must show one prompt and wait for a click before selecting Modern")
    local copy = StaticPopupDialogs[fallback].text
    assert(copy:find("Span WoW Now", 1, true) and copy:find("/reload", 1, true),
        "the combined prompt must explain how to reapply the Companion span")
    local reloadBefore = copy:find("/reload", 1, true)
    local span = copy:find("Span WoW Now", 1, true)
    assert(copy:find("If WoW shrank after spanning", 1, true)
        and reloadBefore < span
        and copy:find("only when the layout is new, changed or not loaded", span, true),
        "a shrunken span needs reload before retrying; a subsequent reload depends on the loaded layout")
    StaticPopup_Hide(fallback)
    StaticPopupDialogs[fallback].OnAccept()
    RunTimer()
    Refresh()
    assert(#shown == 1 and layout.activeLayout == 1,
        "choosing Modern must keep the single-screen session free of another span prompt")
    metrics = spanned
    Refresh()
    local card = assert(addon._gamepadSafePopup, "the returning span must use Offhand's scaled restore card")
    assert(#shown == 1 and card.popupKey == restore and card:IsShown() and card:GetParent() == UIParent
        and card:GetScale() == 1 and card.accept:GetText() == addon.L.FOREVER_RESTORE_SAVED_LAYOUT,
        "ordinary keyboard restore must inherit the HUD scale without entering the native popup stack")
    local priorWizardOpen = addon.Wizard.IsOpen
    addon.Wizard.IsOpen = function() return true end
    addon:RefreshSetupRecoveryPriority()
    assert(not card:IsShown() and OffhandCharDB.foreverEditModeRecovery,
        "opening calibration after HUD recovery must preserve the choice and hide the card")
    Refresh()
    assert(not card:IsShown(), "a layout refresh must not cover the open wizard")
    addon.Wizard.IsOpen = priorWizardOpen
    addon:RefreshSetupRecoveryPriority()
    RunTimer()
    assert(card:IsShown() and card.popupKey == restore and layout.activeLayout == 1,
        "closing calibration must offer the pending choice without selecting it")
    card.accept.scripts.OnClick()
    assert(layout.activeLayout == 4)

    metrics = missing
    Refresh()
    addon:ShowCompanionNotice("HANDOFF", metrics)
    assert(visible[handoff])
    RunTimer()
    assert(visible[fallback] and not visible[handoff], "late recovery must replace an open Companion notice")
    StaticPopup_Hide(fallback)
    StaticPopupDialogs[fallback].OnCancel()
    local afterDecline = #shown
    Refresh()
    assert(#shown == afterDecline and layout.activeLayout == 4,
        "keeping the current layout must dismiss the span prompts for this episode")

    metrics = spanned
    Refresh()
    metrics = missing
    Refresh()
    layout.activeLayout = 2
    RunTimer()
    assert(visible[handoff] and not visible[fallback],
        "ordinary Companion guidance must remain available when there is no saved HUD to recover")
    addon:HideCompanionNotices()
    metrics = spanned
    Refresh()

    addon.Mainhand = {IsNativeGamepadInterface = function() return true end}
    Enum = {EditModePresetLayouts = {Gamepad = 2}, InputDeviceInterfaceType = {Gamepad = 1}}
    expectedHUD = "Controller HUD"
    layout.layouts[2] = { layoutName = expectedHUD, interfaceStyle = 1 }
    layout.activeLayout = 5
    assert(addon.HUD:UseCurrentForeverEditModeLayout())
    assert(OffhandCharDB.foreverEditModeLayoutName == "Saved Offhand"
        and OffhandCharDB.foreverEditModeLayoutNameGamepad == "Controller HUD")
    metrics = missing
    Refresh()
    RunTimer()
    assert(visible[fallback] and StaticPopupDialogs[fallback].offhandAcceptBeforeHide,
        "native Gamepad recovery must preserve the click context until it selects the preset")
    StaticPopup_Hide(fallback)
    StaticPopupDialogs[fallback].OnAccept()
    RunTimer()
    assert(layout.activeLayout == 3, "native Gamepad recovery must select the matching preset")
    metrics = spanned
    Refresh()
    assert(card:IsShown() and card.popupKey == restore and StaticPopupDialogs[restore].offhandAcceptBeforeHide)
    card.accept.scripts.OnClick()
    assert(layout.activeLayout == 5, "the saved Gamepad HUD must be restored by the same hardware click path")
    addon.Mainhand, Enum = oldMainhand, oldEnum
    expectedHUD = "Saved Offhand"
    layout.layouts[2] = nil

    OffhandDB.preferredGeometrySource = "MANUAL"
    layout.activeLayout = 4
    metrics = { topologyStatus = "ABSENT", manualCanvasState = "MISMATCH", isSpanned = false }
    Refresh()
    RunTimer()
    assert(visible[fallback] and not StaticPopupDialogs[fallback].text:find("Span WoW Now", 1, true),
        "manual window recovery must omit Companion steps even after switching from Companion")
    StaticPopup_Hide(fallback)
    StaticPopupDialogs[fallback].OnCancel()
    metrics = spanned
    Refresh()
    OffhandDB, OffhandCharDB, C_EditMode = oldAccount, oldCharacter, oldEditMode
    addon.isForever, addon.Viewport.GetMetrics, C_Timer.After = oldForever, oldGetMetrics, oldAfter
    StaticPopup_Show, StaticPopup_Hide = originalCompanionStaticPopupShow, oldHide
end

do
    local previousReload, previousGamepad = ReloadUI, addon.IsGamepadUIEnabled
    local previousCombat, previousForever = InCombatLockdown, addon.isForever
    local calls = 0
    addon.isForever = true
    addon.IsGamepadUIEnabled = function() return false end
    InCombatLockdown = function() return false end
    ReloadUI = function()
        assert(addon._gamepadSafePopup:IsShown(), "the popup must still be shown when the click calls ReloadUI")
        calls = calls + 1
    end
    addon:ShowForeverLayoutRecoveryPrompt("fallback", "Saved Offhand", "Modern", {manualCanvasState = "EXACT_REQUIRED"})
    local popup = addon._gamepadSafePopup
    assert(popup and popup.alternate:IsShown() and popup.alternate:GetText() == addon.L.ONBOARD_RELOAD_UI
        and popup.accept:IsShown() and popup.cancel:IsShown(), "reload and both HUD choices must be available")
    assert(popup.definition.text:find("click " .. addon.L.ONBOARD_RELOAD_UI, 1, true)
        and not popup.definition.text:find("/reload", 1, true),
        "the prompt should name its Reload UI button when that action is available")
    assert(popup.definition.text:find("only when the layout is new, changed or not loaded", 1, true)
        and popup.definition.text:find("without another reload or calibration", 1, true),
        "recovery must distinguish loading a new layout from reusing the loaded layout")
    popup.alternate.scripts.OnClick()
    assert(calls == 1 and not popup:IsShown(), "the hardware click should request one reload and close the popup")
    do
        local prior, main, hud = OffhandCharDB, addon.Mainhand, addon.HUD
        OffhandCharDB = {foreverEditModeRecovery={restoreLayoutID=6,restoreLayoutName="Saved Offhand"}}
        local choice, approval
        addon.Mainhand = {CanRefreshRestoredLayout=function(_,name,preflight)
            return name=="Saved Offhand" and preflight
        end}
        addon.HUD = {ApplyForeverRecoveryChoice=function(_,kind,data) choice, approval = kind, data end}
        addon:ShowForeverLayoutRecoveryPrompt("restore", "Saved Offhand", "Modern")
        assert(popup.accept:GetText()==addon.L.FOREVER_RESTORE_REFRESH and popup.alternate:IsShown())
        popup.accept.scripts.OnClick()
        assert(choice=="restore" and approval.name=="Saved Offhand" and approval.id==6)
        addon:ShowForeverLayoutRecoveryPrompt("restore", "Saved Offhand", "Modern")
        popup.alternate.scripts.OnClick()
        assert(choice=="restore" and approval==false, "restore-only choice must not approve a layout write")
        OffhandCharDB = {}
        local session = {restoreLayoutID=6, restoreLayoutName="Saved Offhand"}
        addon:ShowForeverLayoutRecoveryPrompt("restore", "Saved Offhand", "Modern", nil, session)
        assert(popup.accept:GetText()==addon.L.FOREVER_RESTORE_REFRESH and popup.alternate:IsShown())
        popup.accept.scripts.OnClick()
        assert(approval.session == session and approval.id == 6 and approval.name == "Saved Offhand")
        addon:ShowForeverLayoutRecoveryPrompt("restore", "Saved Offhand", "Modern", nil, session)
        popup.alternate.scripts.OnClick()
        assert(approval.session == session and approval.restoreOnly)
        session.restoreOnly = true
        addon:ShowForeverLayoutRecoveryPrompt("restore", "Saved Offhand", "Modern", nil, session)
        assert(popup.accept:GetText()==addon.L.FOREVER_RESTORE_SAVED_LAYOUT and not popup.alternate:IsShown())
        popup.accept.scripts.OnClick()
        assert(approval.session == session and not OffhandCharDB.foreverEditModeRecovery)
        addon:ShowForeverLayoutRecoveryPrompt("restore", "Other", "Modern")
        local d = StaticPopupDialogs.OFFHAND_FOREVER_RESTORE_LAYOUT
        assert(d.button1==addon.L.FOREVER_RESTORE_SAVED_LAYOUT and not d.button3 and not d.OnAlt
            and not d.offhandAltBeforeHide and d.offhandAcceptBeforeHide)
        addon:HideForeverLayoutRecoveryPrompt("restore")
        OffhandCharDB, addon.Mainhand, addon.HUD = prior, main, hud
    end
    InCombatLockdown = function() return true end
    addon:ShowForeverLayoutRecoveryPrompt("fallback", "Saved Offhand", "Modern", {manualCanvasState = "EXACT_REQUIRED"})
    assert(not StaticPopupDialogs.OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT.button3
        and StaticPopupDialogs.OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT.text:find("/reload", 1, true),
        "combat recovery must keep the manual reload instructions")
    ReloadUI, addon.IsGamepadUIEnabled = previousReload, previousGamepad
    InCombatLockdown, addon.isForever = previousCombat, previousForever
end

do
    local oldReload, oldStyle, oldCombat = ReloadUI, addon.IsGamepadUIEnabled, InCombatLockdown
    local reloads = 0
    addon.IsGamepadUIEnabled = function() return false end
    InCombatLockdown = function() return false end
    ReloadUI = function()
        assert(addon._gamepadSafePopup:IsShown(), "reload must run before its clicked popup is hidden")
        reloads = reloads + 1
    end
    for _, keys in ipairs({
        {"OFFHAND_COMPANION_HANDOFF_NOTICE", "POPUP_COMPANION_HANDOFF_TEXT"},
        {"OFFHAND_COMPANION_TOPOLOGY_WARNING", "POPUP_COMPANION_TOPOLOGY_TEXT"},
    }) do
        addon:PrepareCompanionLayoutReload(keys[1], keys[2])
        addon:ShowPopup(keys[1])
        local popup = addon._gamepadSafePopup
        assert(popup.alternate:IsShown() and popup.alternate:GetText() == addon.L.ONBOARD_RELOAD_UI)
        assert(popup.definition.text:find("new, changed or not loaded", 1, true)
            and not popup.definition.text:find("/reload", 1, true))
        popup.alternate.scripts.OnClick()
    end
    assert(reloads == 2)
    InCombatLockdown = function() return true end
    addon:PrepareCompanionLayoutReload("OFFHAND_COMPANION_HANDOFF_NOTICE", "POPUP_COMPANION_HANDOFF_TEXT")
    local definition = StaticPopupDialogs.OFFHAND_COMPANION_HANDOFF_NOTICE
    assert(not definition.button3 and not definition.OnAlt and definition.text:find("/reload", 1, true),
        "combat must remove the automatic reload action and retain manual guidance")
    ReloadUI, addon.IsGamepadUIEnabled, InCombatLockdown = oldReload, oldStyle, oldCombat
end

-- Either welcome action must acknowledge the first-run guide without claiming
-- that calibration was completed. This prevents the popup recurring on login.
OffhandDB = { onboarding = {} }
StaticPopupDialogs["OFFHAND_WELCOME_SPAN_WARNING"].OnAccept()
assert(addon:IsWelcomeDismissed(), "Window Setup must acknowledge the welcome guide")
assert(not addon:IsSetupComplete(), "Opening window setup must not complete calibration")
OffhandDB.onboarding = {}
addon.isForever = true
local createMainhandLayoutCount = 0
local reloadPromptCount, reviewHUD = 0, nil
local createMainhandLayoutResult = { true, "Offhand - Mainhand - Test", 52 }
local mainhandLayoutDeferred = false
addon.Mainhand = {
    GetLayoutStatus = function()
        return { configured = false, deferred = mainhandLayoutDeferred }
    end,
    SetEditModeLayoutDeferred = function(_, deferred)
        mainhandLayoutDeferred = deferred == true
        return true
    end,
    PromptReload = function(_, review)
        reloadPromptCount = reloadPromptCount + 1
        reviewHUD = review
        return true
    end,
}
local trackedHUDCreation=addon.Options.CreateMainhandHUDLayout
addon.Options.CreateMainhandHUDLayout = function()
    createMainhandLayoutCount = createMainhandLayoutCount + 1
    return unpack(createMainhandLayoutResult)
end
StaticPopupDialogs["OFFHAND_WELCOME_SPAN_WARNING"].OnCancel()
assert(addon:IsWelcomeDismissed(), "Not Now must acknowledge the welcome guide")

local layoutAppliedCount = 0
function addon:ApplyFullLayout()
    layoutAppliedCount = layoutAppliedCount + 1
end

local originalPreviewMetrics = addon.Viewport.GetManualPreviewMetrics
local originalRememberMetrics = addon.ManualCanvas.RememberFromMetrics
addon.Viewport.GetManualPreviewMetrics = function()
    return { physicalWidth = 3998, physicalHeight = 2480 }
end
addon.ManualCanvas.RememberFromMetrics = function(_, metrics)
    assert(metrics.physicalWidth == 3998 and metrics.physicalHeight == 2480,
        "upgrade recovery must remember the current preview canvas")
    return true, "manual-1", {
        name = "3998x2480 SIDE_BY_SIDE", referenceWidth = 3998, referenceHeight = 2480,
    }
end
StaticPopupDialogs["OFFHAND_CONFIRM_EXISTING_WINDOW"].OnAccept()
assert(layoutAppliedCount == 1,
    "confirming the existing window must immediately reapply the saved layout")
addon.Viewport.GetManualPreviewMetrics = originalPreviewMetrics
addon.ManualCanvas.RememberFromMetrics = originalRememberMetrics

-- ============================================================================
-- 1. Test Topology Detection Heuristics
-- ============================================================================
local infoMixed = addon.Options:DetectTopology()
assert(infoMixed.isSpanned == true, "4000x2560 must be detected as spanned")
assert(infoMixed.recommendedPreset == "PORTRAIT_LEFT_LANDSCAPE_RIGHT", "Mixed setup must recommend PORTRAIT_LEFT_LANDSCAPE_RIGHT")
assert(math.abs(infoMixed.recommendedDeckRatio - 0.36) < 0.001, "Mixed setup must recommend 36% deck ratio")
assert(infoMixed.recommendedPosition == "RIGHT", "Mixed setup must recommend game monitor on RIGHT")
assert(infoMixed.recommendedAR == "16_9", "Mixed setup must recommend 16:9 AR")

do
    local originalLocale, originalDictionary, originalMetrics = GetLocale, addon.L, addon.Viewport.GetMetrics
    local spanish = {L = {}}
    GetLocale = function() return "esES" end
    assert(loadfile("Locales/esES.lua"))("Offhand", spanish)
    addon.L = spanish.L
    local mixed = addon.Options:DetectTopology()
    assert(mixed.description:find(spanish.L.WIZARD_DETECTED_PREFIX, 1, true)
        and mixed.description:find(string.format(spanish.L.TOPOLOGY_MIXED_PAIR, "1440×2560", "2560×1440"), 1, true)
        and mixed.recommendedAR == "16_9", "localize the suggested monitors without changing the aspect setting")
    assert(addon.TopologyDetection.AspectLabel(spanish.L, mixed.recommendedAR) == spanish.L.AR_16_9)
    assert(addon.TopologyDetection.AspectLabel(spanish.L, "32_9") == "32:9")
    addon.Viewport.GetMetrics = function() return {manualCanvas = true} end
    assert(addon.Options:DetectTopology().description == spanish.L.CARD_MANUAL_CANVAS,
        "a remembered window must keep its localized manual label instead of a guessed monitor count")
    addon.L, GetLocale, addon.Viewport.GetMetrics = originalDictionary, originalLocale, originalMetrics
end

-- Exact Companion geometry must classify the monitor rectangles themselves.
-- Treating every side-by-side exact plan as dual landscape corrupts the saved
-- manual fallback and misleads the wizard for portrait + landscape users.
local originalGetMetrics = addon.Viewport.GetMetrics
addon.Viewport.GetMetrics = function()
    return {
        companionTopology = true, topologyMode = "DUAL_DISPLAY",
        physicalWidth = 4000, physicalHeight = 2560,
        gamePixelWidth = 2560, gamePixelHeight = 1440,
        gamePixelLeft = 1440, gamePixelBottom = 0,
        workspacePixelWidth = 1440, workspacePixelHeight = 2560,
        workspacePixelLeft = 0, workspacePixelBottom = 0,
        gameLeft = 1440, gameRight = 4000, gameBottom = 0, gameTop = 1440,
        workspaceLeft = 0, workspaceRight = 1440, workspaceBottom = 0, workspaceTop = 2560,
    }
end
local infoExactMixed = addon.Options:DetectTopology()
assert(infoExactMixed.description:find(addon.L.TOPOLOGY_SIDE_BY_SIDE, 1, true)
        and infoExactMixed.description:find("1440x2560", 1, true),
    "the exact layout summary must include the workspace dimensions and arrangement")
do
    local metrics = addon.Viewport:GetMetrics()
    metrics.topologyMode = "SPLIT_ULTRAWIDE"
    local restoreMetrics = addon.Viewport.GetMetrics
    addon.Viewport.GetMetrics = function() return metrics end
    assert(addon.Options:DetectTopology().description:find(addon.L.TOPOLOGY_ULTRAWIDE_SPLIT, 1, true))
    assert(addon.TopologyDetection.Detect().description:find("single-display split", 1, true),
        "standalone simulation must retain its English diagnostic")
    addon.Viewport.GetMetrics = restoreMetrics
end
assert(infoExactMixed.exactTopology and infoExactMixed.recommendedPreset == "PORTRAIT_LEFT_LANDSCAPE_RIGHT",
    "Exact portrait workspace plus landscape game must not be reported as dual landscape")
assert(infoExactMixed.recommendedPosition == "RIGHT" and math.abs(infoExactMixed.recommendedDeckRatio - 0.36) < 0.001,
    "Exact mixed topology must retain its physical side and workspace ratio")

local originalPhysicalScreenSize = GetPhysicalScreenSize
GetPhysicalScreenSize = function() return 2560, 1440 end
local stalePhysicalMixed = addon.Options:DetectTopology()
assert(stalePhysicalMixed.physWidth == 4000 and stalePhysicalMixed.physHeight == 2560
        and math.abs(stalePhysicalMixed.aspectRatio - 4000 / 2560) < 0.001
        and math.abs(stalePhysicalMixed.recommendedDeckRatio - 0.36) < 0.001,
    "accepted mixed span must use Companion dimensions for wizard size and workspace percentage")
addon.Viewport.GetMetrics = function()
    return {
        companionTopology = true, physicalWidth = 2560, physicalHeight = 2520,
        gamePixelWidth = 2560, gamePixelHeight = 1440,
        workspacePixelWidth = 1920, workspacePixelHeight = 1080,
        gameLeft = 0, gameRight = 2560, gameBottom = 0, gameTop = 1440,
        workspaceLeft = 200, workspaceRight = 2120, workspaceBottom = 1440, workspaceTop = 2520,
    }
end
local stalePhysicalStacked = addon.Options:DetectTopology()
assert(stalePhysicalStacked.description:find(addon.L.STACKED_LAYOUT, 1, true))
assert(stalePhysicalStacked.recommendedPreset == "STACKED_VERTICAL"
        and stalePhysicalStacked.recommendedPosition == "BOTTOM"
        and stalePhysicalStacked.physHeight == 2520
        and math.abs(stalePhysicalStacked.recommendedDeckRatio - 1080 / 2520) < 0.001,
    "accepted stacked span must divide workspace height by full Companion height")
GetPhysicalScreenSize = originalPhysicalScreenSize
addon.Viewport.GetMetrics = originalGetMetrics

-- Both canvases were placed across the same two real displays. Their aspect
-- ratios reach different heuristic branches, neither of which knows the count.
for _, size in ipairs({{3991,1558}, {3998,2480}}) do
    GetPhysicalScreenSize = function() return size[1], size[2] end
    addon.Viewport.GetMetrics = function() return {manualCanvas = true} end
    local remembered = addon.Options:DetectTopology()
    assert(remembered.manualCanvas and remembered.description == addon.L.CARD_MANUAL_CANVAS
        and remembered.physWidth == size[1] and remembered.physHeight == size[2]
        and remembered.recommendedDeckRatio > 0, "identify the remembered window and retain its suggested split")
end
GetPhysicalScreenSize = originalPhysicalScreenSize
addon.Viewport.GetMetrics = originalGetMetrics

-- A valid Companion handoff can briefly disagree with Forever's stale
-- pre-span bordered-window dimensions. Do not reinterpret that one landscape
-- window as a mixed portrait/landscape monitor pair.
GetPhysicalScreenSize = function() return 3818, 2104 end
addon.Viewport.GetMetrics = function()
    return {
        companionTopology = false,
        topologyStatus = "MISMATCH",
        isSpanned = false,
    }
end
local infoPendingExact = addon.Options:DetectTopology()
assert(not infoPendingExact.isSpanned and infoPendingExact.topologyStatus == "MISMATCH",
    "a mismatched exact topology must not fall through to aspect-ratio guesses")
assert(infoPendingExact.description == addon.L.TOPOLOGY_MISMATCH,
    "the wizard must explain the exact-topology mismatch")
assert(addon.Options:GetMainhandLayoutFailureText("span")
        == addon.L["MAINHAND_LAYOUT_SPAN_MISMATCH"],
    "a stale Companion layout must produce actionable manual and Companion recovery guidance")
addon.Viewport.GetMetrics = originalGetMetrics
assert(addon.Options:GetMainhandLayoutFailureText("span")
        == addon.L["MAINHAND_LAYOUT_SPAN_ACTIONS"],
    "an unconfirmed span must explain spanning/reload rather than suggest diagnostics as a repair")

-- Test 3840x1080 (dual landscape side by side)
GetPhysicalScreenSize = function() return 3840, 1080 end
local infoDual = addon.Options:DetectTopology()
assert(infoDual.isSpanned == true, "3840x1080 must be detected as spanned")
assert(infoDual.recommendedPreset == "LANDSCAPE_DUAL", "Dual 1080p must recommend LANDSCAPE_DUAL")
assert(math.abs(infoDual.recommendedDeckRatio - 0.50) < 0.001, "Dual 1080p must recommend 50% seam")
assert(infoDual.recommendedAR == "FILL", "Dual 1080p must fit the actual window height")

for _, size in ipairs({{3840,1180}, {3840,1181}, {3840,1200}, {5120,1600}, {4320,1440}}) do
    GetPhysicalScreenSize = function() return size[1], size[2] end
    local info = addon.Options:DetectTopology()
    assert(info.recommendedAR == "FILL" and info.recommendedDeckRatio == 0.5,
        "dual landscape must fill the measured window at " .. size[1] .. "x" .. size[2])
end

GetPhysicalScreenSize = function() return 3840, 1140 end
addon.db.gameHeightRatio = 0.5625
addon.db.primaryPosition = "RIGHT"
addon.Viewport.GetMetrics = function() return {manualCanvas=true} end
addon.Options:AutoConfigure(true, true)
addon.Viewport.GetMetrics = originalGetMetrics
assert(addon.db.aspectRatioMode == "FILL" and addon.db.gameHeightRatio == 1
    and addon.db.deckWidthRatio == 0.5 and addon.db.primaryPosition == "RIGHT",
    "windowed dual calibration must produce two full-height halves and retain the confirmed Mainhand side")

-- A manually confirmed single 21:9 display preserves a 16:9 Mainhand and
-- assigns only the remaining width to the Offhand workspace.
GetPhysicalScreenSize = function() return 3440, 1440 end
local infoSingleUW = addon.Options:DetectTopology()
assert(infoSingleUW.isSpanned == true, "3440x1440 must support an intentional single-display split")
assert(infoSingleUW.recommendedPreset == "LANDSCAPE_DUAL",
    "single-display ultrawide must use side-by-side landscape regions")
assert(math.abs(infoSingleUW.recommendedDeckRatio - (880 / 3440)) < 0.002,
    "3440x1440 must reserve 880 pixels for the workspace beside a 2560x1440 Mainhand")
assert(infoSingleUW.recommendedPosition == "RIGHT" and infoSingleUW.recommendedAR == "16_9",
    "single-display ultrawide must default to a right-side 16:9 Mainhand")

-- Test 5360x1440 (3440x1440 Ultrawide + 1920x1080 Landscape)
GetPhysicalScreenSize = function() return 5360, 1440 end
local infoUW1080 = addon.Options:DetectTopology()
assert(infoUW1080.isSpanned == true, "5360x1440 must be detected as spanned")
assert(infoUW1080.recommendedPreset == "LANDSCAPE_DUAL", "5360x1440 must recommend LANDSCAPE_DUAL")
assert(math.abs(infoUW1080.recommendedDeckRatio - 0.358) < 0.002, "5360x1440 must recommend ~35.8% seam")
assert(infoUW1080.recommendedAR == "21_9", "5360x1440 must recommend 21:9 AR")
assert(infoUW1080.recommendedPosition == "RIGHT", "5360x1440 must default primary monitor RIGHT")

-- Test 6000x1440 (3440x1440 Ultrawide + 2560x1440 Landscape)
GetPhysicalScreenSize = function() return 6000, 1440 end
local infoUW1440 = addon.Options:DetectTopology()
assert(infoUW1440.isSpanned == true, "6000x1440 must be detected as spanned")
assert(math.abs(infoUW1440.recommendedDeckRatio - 0.427) < 0.002, "6000x1440 must recommend ~42.7% seam")
assert(infoUW1440.recommendedAR == "21_9", "6000x1440 must recommend 21:9 AR")

-- Test 4480x1440 (2560x1440 Landscape + 1920x1080 Landscape)
GetPhysicalScreenSize = function() return 4480, 1440 end
local infoMixedLand = addon.Options:DetectTopology()
assert(infoMixedLand.isSpanned == true, "4480x1440 must be detected as spanned")
assert(math.abs(infoMixedLand.recommendedDeckRatio - 0.429) < 0.002, "4480x1440 must recommend ~42.9% seam")
assert(infoMixedLand.recommendedAR == "16_9", "4480x1440 must recommend 16:9 AR")

-- Test 4480x1080 (2560x1080 Ultrawide + 1920x1080 Landscape)
GetPhysicalScreenSize = function() return 4480, 1080 end
local infoUW1080p = addon.Options:DetectTopology()
assert(infoUW1080p.isSpanned == true, "4480x1080 must be detected as spanned")
assert(math.abs(infoUW1080p.recommendedDeckRatio - 0.429) < 0.002, "4480x1080 must recommend ~42.9% seam")
assert(infoUW1080p.recommendedAR == "21_9", "4480x1080 must recommend 21:9 AR")

-- Test 4880x2560 (Portrait 1440p + Ultrawide 3440x1440)
GetPhysicalScreenSize = function() return 4880, 2560 end
local infoPortUW1440 = addon.Options:DetectTopology()
assert(infoPortUW1440.isSpanned == true, "4880x2560 must be detected as spanned")
assert(math.abs(infoPortUW1440.recommendedDeckRatio - 0.295) < 0.002, "4880x2560 must recommend ~29.5% seam")
assert(infoPortUW1440.recommendedAR == "21_9", "4880x2560 must recommend 21:9 AR")

-- Test 4520x1920 (Portrait 1080p + Ultrawide 3440x1440)
GetPhysicalScreenSize = function() return 4520, 1920 end
local infoPortUW1080 = addon.Options:DetectTopology()
assert(infoPortUW1080.isSpanned == true, "4520x1920 must be detected as spanned")
assert(math.abs(infoPortUW1080.recommendedDeckRatio - 0.239) < 0.002, "4520x1920 must recommend ~23.9% seam")
assert(infoPortUW1080.recommendedAR == "21_9", "4520x1920 must recommend 21:9 AR")

-- Test 3640x1920 (Portrait 1080p + Landscape 1440p)
GetPhysicalScreenSize = function() return 3640, 1920 end
local infoPort1080_1440 = addon.Options:DetectTopology()
assert(infoPort1080_1440.isSpanned == true, "3640x1920 must be detected as spanned")
assert(math.abs(infoPort1080_1440.recommendedDeckRatio - 0.297) < 0.002, "3640x1920 must recommend ~29.7% seam")
assert(infoPort1080_1440.recommendedAR == "16_9", "3640x1920 must recommend 16:9 AR")

-- Test 3000x1920 (Portrait 1080p + Landscape 1080p)
GetPhysicalScreenSize = function() return 3000, 1920 end
local infoPort1080_1080 = addon.Options:DetectTopology()
assert(infoPort1080_1080.isSpanned == true, "3000x1920 must be detected as spanned")
assert(math.abs(infoPort1080_1080.recommendedDeckRatio - 0.360) < 0.002, "3000x1920 must recommend ~36.0% seam")
assert(infoPort1080_1080.recommendedAR == "16_9", "3000x1920 must recommend 16:9 AR")

-- Test 5120x1440 (Dual 1440p)
GetPhysicalScreenSize = function() return 5120, 1440 end
local infoDual1440 = addon.Options:DetectTopology()
assert(infoDual1440.isSpanned == true, "5120x1440 must be detected as spanned")
assert(math.abs(infoDual1440.recommendedDeckRatio - 0.50) < 0.001, "5120x1440 must recommend 50% seam")
assert(infoDual1440.recommendedAR == "FILL", "Dual 1440p must fit the actual window height")

-- Test 7680x2160 (Dual 4K)
GetPhysicalScreenSize = function() return 7680, 2160 end
local infoDual4K = addon.Options:DetectTopology()
assert(infoDual4K.isSpanned == true, "7680x2160 must be detected as spanned")
assert(math.abs(infoDual4K.recommendedDeckRatio - 0.50) < 0.001, "7680x2160 must recommend 50% seam")
assert(infoDual4K.recommendedAR == "FILL", "Dual 4K must fit the actual window height")

-- Test 6400x2160 (4K + 1440p)
GetPhysicalScreenSize = function() return 6400, 2160 end
local info4K_1440 = addon.Options:DetectTopology()
assert(info4K_1440.isSpanned == true, "6400x2160 must be detected as spanned")
assert(math.abs(info4K_1440.recommendedDeckRatio - 0.400) < 0.002, "6400x2160 must recommend ~40.0% seam")
assert(info4K_1440.recommendedAR == "16_9", "6400x2160 must recommend 16:9 AR")

-- Reset back to 4000x2560
GetPhysicalScreenSize = function() return 4000, 2560 end

-- ============================================================================
-- 2. Test 1-Click AutoConfigure Operation
-- ============================================================================
addon.db.deckWidthRatio = 0.50
addon.db.primaryPosition = "LEFT"
addon.db.aspectRatioMode = "FILL"
addon.db.firstRunComplete = false
layoutAppliedCount = 0

addon.db.hudScale = 0.873
local appliedInfo = addon.Options:AutoConfigure(true)
assert(addon.db.hudScale == 0.873, "AutoConfigure must preserve the saved scale")
assert(appliedInfo.isSpanned == true, "AutoConfigure must detect spanned")
assert(math.abs(addon.db.deckWidthRatio - 0.36) < 0.001, "AutoConfigure must apply 36% seam")
assert(addon.db.primaryPosition == "RIGHT", "AutoConfigure must set primary position RIGHT")
assert(addon.db.aspectRatioMode == "16_9", "AutoConfigure must set 16:9 AR")
assert(addon.db.firstRunComplete == true, "AutoConfigure must mark firstRunComplete true")
assert(layoutAppliedCount >= 1, "AutoConfigure must trigger ApplyFullLayout")

-- ============================================================================
-- 3. Test Wizard Dialog Frame & Interactive Controls
-- ============================================================================
assert(addon.Wizard ~= nil, "Offhand.Wizard must exist")
local interactiveMetrics = addon.Viewport.GetMetrics
addon.Viewport.GetMetrics = function()
    local m = interactiveMetrics(addon.Viewport)
    m.isSpanned = true
    return m
end
addon.Wizard:Open()

local wizardFrame = _G["OffhandSetupWizardFrame"]
assert(addon.db.hudScale == 0.873, "Opening calibration must preserve the exact saved scale")
assert(wizardFrame.regionScaleControl,"Calibration omitted the shared region sizing control")
assert(wizardFrame ~= nil, "OffhandSetupWizardFrame must be created")
for _, text in ipairs({wizardFrame.welcomeText,wizardFrame.topoText,wizardFrame.recomText,wizardFrame.statusText,wizardFrame.progressText}) do
    assert(text.wordWrap == true, "Wizard guidance must wrap instead of truncating native text")
end
assert(wizardFrame:IsShown() == true, "Wizard frame must be shown after Wizard:Open()")
do
    local originalCheck = addon.HasViewportConflict
    local intro = wizardFrame.welcomeText
    local originalIntro, originalHeight = intro:GetText(), intro:GetHeight()
    local warning = addon.L.SECOND_MONITOR_PANELS_CONFLICT
    addon.HasViewportConflict = function() return true end

    SlashCmdList.OFFHAND("wizard")
    assert(intro:GetText():find(originalIntro, 1, true) and intro:GetText():find(warning, 1, true)
        and wizardFrame.recommendedButton == wizardFrame.autoBtn and wizardFrame.autoBtn:IsEnabled(),
        "direct calibration must explain the viewport conflict and keep the usual next action")
    assert(intro:GetHeight() > originalHeight
        and -wizardFrame.progressText.points.TOPLEFT.y >= 54 + intro:GetHeight() + 12,
        "the progress controls must clear the wrapped warning")
    wizardFrame:SetStep(2)
    wizardFrame:UpdateState()
    assert(intro:GetText():find(warning, 1, true), "refreshing geometry must retain the warning")
    wizardFrame:ShowRecovery("span")
    assert(intro:GetText():find(addon.L.WIZARD_RECOVERY_INTRO, 1, true)
        and intro:GetText():find(warning, 1, true), "placement recovery must preserve both messages")

    addon.HasViewportConflict = originalCheck
    addon.Wizard:Open(1)
    assert(intro:GetText() == originalIntro and intro:GetHeight() == originalHeight,
        "ordinary calibration should reserve no room for an absent addon")
end
do
    local step, hudScale = wizardFrame.step, addon.db.hudScale
    local setCVar, cvars, setRootScale, updateWindow = SetCVar, C_CVar, UIParent.SetScale, UpdateWindow
    local writes = 0
    local function trackWrite() writes = writes + 1 end
    SetCVar, UIParent.SetScale, UpdateWindow = trackWrite, trackWrite, trackWrite
    C_CVar = {GetCVar = cvars and cvars.GetCVar, SetCVar = trackWrite}
    assert(wizardFrame.displayCheckButton:GetParent() == (wizardFrame.header or wizardFrame),
        "the display check must remain reachable when switching calibration pages")
    wizardFrame.displayCheckButton.scripts.OnClick()
    local check = addon.DisplayCheck
    assert(check.frame:IsShown() and not check.result, "calibration must open a fresh visual check")
    local frame = check.frame
    assert(not frame.finishButton:IsShown() and not frame.windowedButton:IsShown() and not frame.supportButton:IsShown()
        and not frame.supportText:IsShown(), "wait for a visual issue before offering recovery")
    local vertical, horizontal = {}, {}
    addon.UIControls.RefreshStyles()
    local function checkShade(texture, shade)
        local color = texture.color
        assert(color[1] == shade and color[2] == shade and color[3] == shade and color[4] == 1 and not texture.tint,
            "the clarity reference must keep its opaque black and white samples after a style refresh")
    end
    checkShade(frame.pattern.textures[1], 1)
    checkShade(frame.pattern.textures[2], 0)
    for _, texture in ipairs(frame.pattern.stripes.textures) do
        checkShade(texture, 1)
        if texture.width == 1 and texture.height == 48 then table.insert(vertical, texture.point[4]) end
        if texture.width == 48 and texture.height == 1 then table.insert(horizontal, -texture.point[5]) end
    end
    assert(frame.pattern:GetWidth() == 128 and frame.pattern:GetHeight() == 128)
    for _, stripes in ipairs({vertical, horizontal}) do
        table.sort(stripes)
        assert(#stripes == 24 and stripes[1] >= 0 and stripes[#stripes] < 128)
        for i = 2, #stripes do assert(stripes[i] - stripes[i - 1] == 2, "each line needs a one-pixel gap") end
    end
    check.frame.passButton.scripts.OnClick()
    assert(check.result == "PASS" and frame.outcomeText:GetText() == addon.L.DISPLAY_CHECK_GOOD_RESULT)
    assert(frame.finishButton:IsShown() and frame.finishButton:GetText() == addon.L.IDENTIFY_BACK_TO_SETUP)
    frame.finishButton.scripts.OnClick()
    assert(not check.frame:IsShown() and not check.result and wizardFrame:IsShown()
            and wizardFrame.step == step and addon.db.hudScale == hudScale,
        "return to the same calibration step and HUD scale after the optional check")

    -- A smaller Mainhand makes the dialog shrink. The test pattern must keep
    -- its own pixel pitch and align its edges with whole target pixels.
    local measure = addon.Viewport.GetDisplayCheckMeasurements
    local m = {layout = "COMPANION", windowModeRisk = true, windowWidth = 1920, windowHeight = 1080,
        planWidth = 3840, planHeight = 1080, mainWidth = 350, mainHeight = 450,
        mainCenterX = 682.75, mainCenterY = 384, unitPerPixel = 768 / 1080}
    addon.Viewport.GetDisplayCheckMeasurements = function()
        local snapshot = {}
        for k, v in pairs(m) do snapshot[k] = v end
        return snapshot
    end
    local frameCount = #frames
    assert(check:Open() and #frames == frameCount)
    local scale = frame:GetScale()
    assert(scale < 1 and math.abs(frame.pattern:GetScale() * scale - m.unitPerPixel) < .0001)
    local edge, root, origin, x, y = frame.pattern:GetPoint(1)
    assert(edge == "TOPLEFT" and root == UIParent and origin == "BOTTOMLEFT" and x % 1 == 0 and y % 1 == 0,
        "fractional target coordinates can blur a healthy reference")
    assert(math.abs(frame.points.CENTER.x * scale - m.mainCenterX) < .001)
    assert(frame.dimensions:GetText():find("1920×1080", 1, true)
            and frame.dimensions:GetText():find("3840×1080", 1, true))
    frame.passButton.scripts.OnClick()
    assert(check.result == "PASS" and frame.modeWarning:GetText() == addon.L.SPAN_WINDOW_MODE_REMEDY,
        "the player's visual result must not suppress an independent display-mode warning")
    frame.issueButton.scripts.OnClick()
    assert(check.result == "ISSUE" and not frame.finishButton:IsShown() and frame.modeWarning:IsShown() and frame.windowedButton:IsShown()
        and frame.supportButton:IsShown() and not frame.supportText:IsShown())
    frame.supportButton.scripts.OnClick()
    local evidence = frame.supportText:GetText()
    assert(frame.supportText:IsShown() and evidence:find("WoW screenshot", 1, true)
        and evidence:find("full desktop screenshot", 1, true) and evidence:find("/offhand diag full", 1, true)
        and evidence:find("Copy Display Diagnostics", 1, true),
        "the Companion checklist must identify both screenshots and both diagnostic reports")
    assert(frame:GetHeight() * frame:GetScale() <= m.mainHeight
        and math.abs(frame.pattern:GetScale() * frame:GetScale() - m.unitPerPixel) < .0001,
        "expanded instructions must fit the small Mainhand without rescaling the reference pixels")
    m.windowModeRisk, m.layout, m.windowWidth = false, "SINGLE", 1904
    frame.scripts.OnEvent(frame, "DISPLAY_SIZE_CHANGED")
    frame.scripts.OnUpdate(frame, 0)
    assert(not check.result and not frame.modeWarning:IsShown() and not frame.scripts.OnUpdate,
        "a changed measurement invalidates the answer and ends the one-frame refresh")
    assert(frame.supportText:IsShown() and frame.supportText:GetText():find("Copy Display Diagnostics", 1, true)
        and frame.windowedButton:IsShown() and frame.supportButton:IsShown(),
        "after Restore Window, keep the checklist and the action needed for the next step")
    frame.supportButton.scripts.OnClick()
    assert(not frame.supportText:IsShown(), "players can collapse support after collecting their captures")
    m.layout = "COMPANION"
    check:Refresh()
    frame.issueButton.scripts.OnClick()
    assert(frame.outcomeText:GetText() == addon.L.DISPLAY_CHECK_ISSUE_RESULT)
    m.layout, m.planWidth, m.planHeight = "MANUAL", nil, nil
    frame.passButton.scripts.OnClick()
    assert(not check.result, "discard a click if geometry changed before the player answered")
    check:Close()
    assert(check:Open() and not frame.supportButton:IsShown() and not frame.supportText:IsShown(),
        "a new check must start without the previous report's recovery actions")
    frame.issueButton.scripts.OnClick()
    assert(frame.outcomeText:GetText() == addon.L.DISPLAY_CHECK_MANUAL_RESULT
        and not frame.dimensions:GetText():find("3840", 1, true))
    frame.supportButton.scripts.OnClick()
    assert(frame.supportText:IsShown() and frame.supportText:GetText():find("/offhand diag full", 1, true)
        and not frame.supportText:GetText():find("Copy Display Diagnostics", 1, true),
        "a manual span must offer evidence gathering that the player can do without Companion")
    frame.passButton.scripts.OnClick()
    assert(not frame.supportText:IsShown() and not frame.windowedButton:IsShown()
        and not frame.supportButton:IsShown(), "a clear result should dismiss recovery")
    local previousYes, previousNo = YES, NO
    YES, NO = "Yes", "No"
    m.unitPerPixel = nil
    assert(check:Refresh() and not check.result and not frame.finishButton:IsShown() and not frame.pattern.stripes:IsShown())
    assert(frame.instructions:GetText() == addon.L.DISPLAY_CHECK_SHAPE_ONLY
            and frame.passButton:GetText() == YES and frame.issueButton:GetText() == NO,
        "unreadable pixel size permits judging the outline only")
    frame.passButton.scripts.OnClick()
    assert(check.result == "PASS" and frame.outcomeText:GetText() == YES
        and frame.finishButton:IsShown() and frame.finishButton:GetText() == addon.L.BTN_CLOSE)
    YES, NO = previousYes, previousNo
    frame.scripts.OnKeyDown(frame, "ESCAPE")
    assert(not frame:IsShown() and not check.result and wizardFrame:IsShown() and wizardFrame.step == step)
    assert(check:Open())
    frame.scripts.OnEvent(frame, "PLAYER_REGEN_DISABLED")
    local outOfCombat = InCombatLockdown
    InCombatLockdown = function() return true end
    assert(not frame:IsShown() and not check:Open(), "combat must end the test and prevent a new check")
    InCombatLockdown, addon.Viewport.GetDisplayCheckMeasurements = outOfCombat, measure
    SetCVar, C_CVar, UIParent.SetScale, UpdateWindow = setCVar, cvars, setRootScale, updateWindow
    assert(writes == 0 and addon.db.hudScale == hudScale, "display verification must preserve graphics and HUD settings")
end
-- Standalone recovery uses the same guarded mode request as the first-run guide.
-- There is no guide frame to surface its feedback or advance setup in this path.
do
    local check = addon.DisplayCheck
    local frame = check.frame
    local oldCVar, oldUpdate, oldPanel = C_CVar, UpdateWindow, SettingsPanel
    local savedScale, wizardStep = addon.db.hudScale, wizardFrame.step
    local maximize, writes, applies = "1", 0, 0
    C_CVar = {
        GetCVar = function(name) if name == "gxMaximize" then return maximize end end,
        SetCVar = function(name, value)
            assert(name == "gxMaximize" and value == "0", "only the supported mode flag may change")
            maximize, writes = value, writes + 1
        end,
    }
    UpdateWindow = function() applies = applies + 1 end
    assert(check:Open())
    frame.issueButton.scripts.OnClick()
    assert(frame.windowedButton:IsShown() and frame.windowedButton:IsEnabled()
        and frame.windowedButton:GetText() == addon.L.ONBOARD_SET_WINDOWED and writes == 0 and applies == 0)
    SettingsPanel = {IsShown = function() return true end}
    frame.windowedButton.scripts.OnClick()
    assert(frame.modeFeedback:IsShown() and frame.modeFeedback:GetText() == addon.L.ONBOARD_WINDOWED_CLOSE_SETTINGS
        and writes == 0 and applies == 0, "respect an open native settings panel and explain how to proceed")
    SettingsPanel = nil
    frame.windowedButton.scripts.OnClick()
    assert(writes == 1 and applies == 1 and maximize == "0" and frame:IsShown()
        and frame.modeFeedback:IsShown() and frame.modeFeedback:GetText() == addon.L.ONBOARD_WINDOWED_REQUESTED,
        "a deliberate click must apply the supported setting once and leave visible feedback")
    assert(not check.result and frame.supportButton:IsShown(),
        "a changed display mode needs a fresh verdict while preserving a way to report continued blur")
    assert(not frame.windowedButton:IsEnabled() and frame.windowedButton:GetText() == addon.L.ONBOARD_MODE_ALREADY_BUTTON,
        "a verified Windowed mode must be represented as already selected")
    check:Close()
    maximize = nil
    assert(check:Open() and not frame.modeFeedback:IsShown() and not frame.windowedButton:IsShown())
    frame.issueButton.scripts.OnClick()
    frame.windowedButton.scripts.OnClick()
    assert(frame.modeFeedback:IsShown() and frame.modeFeedback:GetText() == addon.L.ONBOARD_WINDOWED_UNAVAILABLE
        and writes == 1 and applies == 1, "unreadable mode must offer manual Graphics instructions")
    assert(addon.db.hudScale == savedScale and wizardFrame.step == wizardStep and wizardFrame:IsShown())
    check:Close()
    C_CVar, UpdateWindow, SettingsPanel = oldCVar, oldUpdate, oldPanel
end
assert(wizardFrame.topoText:GetText():find("4000x2560"), "Wizard topoText must show detected resolution")
assert(wizardFrame.recomText:GetText():find("36.0%%"), "Wizard recomText must show recommended 36% seam")
assert(wizardFrame.recomText:GetText():find(addon.L.AR_16_9, 1, true),
    "the wizard recommendation must use the same aspect label as its control")
assert(wizardFrame.aspectLabel ~= nil and wizardFrame.aspectButtons ~= nil,
    "Wizard step 2 must expose its aspect-ratio label and controls")
local aspectLabelPoint = wizardFrame.aspectLabel.points["TOPLEFT"]
local aspectButtonPoint = wizardFrame.aspectButtons[1].points["TOPLEFT"]
assert(aspectLabelPoint and aspectButtonPoint and aspectButtonPoint.y <= aspectLabelPoint.y - 20,
    "Wizard step 2 aspect-ratio buttons must sit below the label without overlap")

local initialWizardMetrics = addon.Viewport.GetMetrics
addon.Viewport.GetMetrics = function()
    local m=initialWizardMetrics()
    m.companionTopology=true;m.isSpanned=true;m.topologyStatus="READY"
    return m
end
wizardFrame:UpdateState()
wizardFrame:SetStep(2)
assert(not wizardFrame.aspectButtons[1]:IsShown() and not wizardFrame.aspectLabel:IsShown()
        and wizardFrame.exactTopologyHelp:GetText()==addon.L.WIZARD_COMPANION_CHANGE,
    "Companion layout review must hide manual-only choices and show a short change hint")
wizardFrame:SetStep(3)
assert(not wizardFrame.seamSlider:IsShown() and not wizardFrame.seamTitle:IsShown()
        and wizardFrame.laserButton:IsEnabled() and wizardFrame.laserButton:IsShown()
        and wizardFrame.seamHelp:GetText()==addon.L.WIZARD_COMPANION_SEAM,
    "Companion seam review must hide width controls and retain physical alignment")
addon.Viewport.GetMetrics = initialWizardMetrics
do
    local apply, ratio = addon.ApplyFullLayout, addon.db.deckWidthRatio
    local layouts = 0
    addon.ApplyFullLayout = function() layouts = layouts + 1 end
    addon.db.deckWidthRatio = 0.41125
    wizardFrame:UpdateState()
    assert(layouts == 0 and addon.db.deckWidthRatio == 0.41125,
        "displaying the saved seam must not round it or reapply the layout")
    wizardFrame.seamSlider:SetValue(0.45)
    assert(layouts == 1 and math.abs(addon.db.deckWidthRatio - 0.45) < 0.00001,
        "a manual seam change must still apply the player's layout")
    addon.ApplyFullLayout, addon.db.deckWidthRatio = apply, ratio
end
wizardFrame:UpdateState()
wizardFrame:SetStep(2)
assert(wizardFrame.aspectButtons[1]:IsShown() and wizardFrame.aspectButtons[1]:IsEnabled() == true
        and wizardFrame.exactTopologyHelp:GetText() == "",
    "Wizard step 2 must remove the lock explanation when manual geometry is available")
assert(wizardFrame.seamSlider:IsEnabled() == true
        and wizardFrame.seamHelp:GetText() == addon.L["WIZARD_SEAM_INSTRUCTION"],
    "Wizard step 3 must restore normal guidance when manual geometry is available")

addon.db.gameHeightRatio = 0.5625
wizardFrame.aspectButtons[3].scripts.OnClick()
assert(addon.db.gameHeightRatio == 1 and addon.db.aspectRatioMode == "FILL",
    "selecting Fit Window Height must clear the legacy partial height")
wizardFrame.aspectButtons[1].scripts.OnClick()
assert(addon.db.aspectRatioMode == "16_9")

-- First-install users may follow Next instead of the optional recommendation.
-- Opening a guide remains inert; explicitly advancing confirmed calibration
-- must activate the saved geometry before the HUD transaction can use it.
do
    local savedMetrics, savedApply = addon.Viewport.GetMetrics, addon.ApplyFullLayout
    local savedRatio, savedScale = addon.db.deckWidthRatio, addon.db.hudScale
    local savedComplete = OffhandDB.onboarding.setupComplete
    local applied = 0
    addon.Viewport.GetMetrics = function()
        return {
            companionTopology = true, topologyStatus = "READY", isSpanned = true,
            companionVersionStatus = "MATCH", physicalWidth = 4480, physicalHeight = 1440,
            gamePixelLeft = 1920, gamePixelBottom = 0, gamePixelWidth = 2560, gamePixelHeight = 1440,
            workspacePixelLeft = 0, workspacePixelBottom = 5, workspacePixelWidth = 1920, workspacePixelHeight = 1080,
            gameLeft = 1920, gameRight = 4480, gameBottom = 0, gameTop = 1440,
            workspaceLeft = 0, workspaceRight = 1920, workspaceBottom = 5, workspaceTop = 1085,
        }
    end
    addon.ApplyFullLayout = function()
        if addon.db.enabled then applied = applied + 1 end
    end
    OffhandDB.onboarding.setupComplete = false
    addon.db.firstRunComplete = false
    addon.db.deckWidthRatio, addon.db.hudScale = 0.43, 0.81
    addon:SetEnabled(false)
    addon.Wizard:Open(1)
    assert(not addon.db.enabled and applied == 0,
        "merely opening calibration must preserve an explicitly disabled viewport")
    wizardFrame.finishBtn.scripts.OnClick()
    assert(addon.db.enabled and applied == 1 and wizardFrame.step == 2,
        "fresh-install Next must activate confirmed calibration without requiring Auto-Configure")
    assert(addon.db.deckWidthRatio == 0.43 and addon.db.hudScale == 0.81
            and not addon:IsSetupComplete() and not addon.db.automaticSetupSuppressed,
        "manual continuation must preserve calibration and leave HUD setup incomplete")
    wizardFrame.finishBtn.scripts.OnClick()
    assert(applied == 1, "later calibration steps must not repeatedly activate an already enabled profile")

    addon:SetEnabled(false)
    addon.Wizard:Open(3)
    wizardFrame.finishBtn.scripts.OnClick()
    assert(addon.db.enabled and applied == 2 and wizardFrame.step == 4,
        "resumed calibration must not strand a disabled profile at a later step")

    local savedCreate, savedPrompt = addon.Options.CreateMainhandHUDLayout, addon.Mainhand.PromptReload
    local created = 0
    addon.Options.CreateMainhandHUDLayout = function()
        assert(addon.db.enabled, "manual setup must activate before requesting the native HUD transaction")
        created = created + 1
        return true, "Offhand", 52
    end
    addon.Mainhand.PromptReload = function() end
    wizardFrame.finishBtn.scripts.OnClick()
    assert(wizardFrame.step == 5 and not addon:IsSetupComplete())
    addon:SetEnabled(false)
    local previousLibrary, paired = addon.EditModeLibrary
    addon.EditModeLibrary = {FinishSetup=function(_, name)
        assert(name == "Offhand" and created == 1 and addon.db.enabled and not addon:IsSetupComplete())
        paired = true
    end}
    wizardFrame.finishBtn.scripts.OnClick()
    addon.EditModeLibrary = previousLibrary
    assert(paired, "wizard must pass the generated layout to the library before marking setup complete")
    assert(addon.db.enabled and created == 1 and addon:IsSetupComplete() and not wizardFrame:IsShown(),
        "fresh manual setup must complete the HUD transaction without the recommendation action")
    -- A full-suite profile has its own activation and reload transaction.
    -- A stale callback cannot complete setup after the player navigates away.
    do
        local previousBridges, ready = addon.Bridges
        local entry = {suitePattern="^Example$", wizard={
            title="Example HUD", help="Confirm the Example profile.", finish="Apply and reload",
            apply=function(callback) ready=callback; return true end,
        }}
        addon.Bridges = setmetatable({GetRoleOwners=function(_, role, accept)
            if role=="hud.layoutSignature" and accept(entry) then return {"Example"}, {entry} end
            return {}, {}
        end}, {__index=previousBridges})
        OffhandDB.onboarding.setupComplete = false
        addon.db.firstRunComplete = false
        addon.Wizard:Open(5)
        assert(wizardFrame.finishBtn:GetText()==entry.wizard.finish and wizardFrame.mainhandLayoutHelp:GetText()==entry.wizard.help)
        wizardFrame.finishBtn.scripts.OnClick()
        assert(ready and created==1 and not addon:IsSetupComplete())
        wizardFrame:SetStep(4)
        assert(not ready("Stale",true) and not addon:IsSetupComplete())
        wizardFrame:SetStep(5)
        wizardFrame.finishBtn.scripts.OnClick()
        assert(ready("Example profile",false) and not wizardFrame:IsShown() and addon:IsSetupComplete() and created==1)
        addon.Bridges = previousBridges
    end
    addon.Options.CreateMainhandHUDLayout, addon.Mainhand.PromptReload = savedCreate, savedPrompt
    OffhandDB.onboarding.setupComplete = false
    addon.db.firstRunComplete = false

    local beforeRejected, validMetrics = applied, addon.Viewport.GetMetrics
    addon:SetEnabled(false)
    addon.Viewport.GetMetrics = function()
        return { companionTopology = false, topologyStatus = "MISMATCH", isSpanned = false }
    end
    addon.Wizard:Open(1)
    wizardFrame.finishBtn.scripts.OnClick()
    assert(not addon.db.enabled and applied == beforeRejected,
        "a stale or restored window must never be activated by calibration continuation")
    addon.Viewport.GetMetrics = function()
        local metrics = validMetrics()
        metrics.companionVersionStatus = "MISMATCH"
        return metrics
    end
    addon.Wizard:Open(1)
    wizardFrame.finishBtn.scripts.OnClick()
    assert(not addon.db.enabled and applied == beforeRejected,
        "an incompatible Companion version must not activate calibration")

    addon.Viewport.GetMetrics, addon.ApplyFullLayout = savedMetrics, savedApply
    addon.db.deckWidthRatio, addon.db.hudScale = savedRatio, savedScale
    OffhandDB.onboarding.setupComplete = savedComplete
    addon:SetEnabled(true)
    addon.Wizard:Open(1)
end

-- Click 1-Click Auto-Configure inside wizard
addon.db.deckWidthRatio = 0.55
addon.db.firstRunComplete = false
wizardFrame:SetStep(1)
assert(wizardFrame.recommendedButton==wizardFrame.autoBtn and wizardFrame.autoBtn.uiPrimary
    and not wizardFrame.finishBtn.uiPrimary,
    "wizard discovery must highlight Apply recommendations rather than bypass it")
wizardFrame.autoBtn.scripts["OnClick"]()
assert(not addon.db.firstRunComplete, "Applying a recommendation must not finish the wizard")
assert(math.abs(addon.db.deckWidthRatio - 0.36) < 0.001, "AutoConfigure button in Wizard must set 36% seam")
assert(wizardFrame.step == 2, "Applying recommendations must advance to layout review")
assert(wizardFrame.statusText:GetText() == addon.L["WIZARD_CHECK_RECOMMENDATION"], "Auto detection must ask the user to check calibration")
assert(wizardFrame.totalSteps == 5 and #wizardFrame.pages == 5,
    "Forever setup must include the generated Mainhand HUD layout step")
for step = 1, wizardFrame.totalSteps do
    wizardFrame:SetStep(step)
    for index, page in ipairs(wizardFrame.pages) do
        assert(page:IsShown() == (index == step), "Only the current setup step may be visible")
    end
    assert(addon.Options:IsSeamGuideShown() == (step == 3), "Seam guide belongs to alignment step")
end
wizardFrame:SetStep(5)
assert(wizardFrame.recommendedButton==wizardFrame.finishBtn and wizardFrame.finishBtn.uiPrimary
    and wizardFrame.progressText:GetText()==string.format(addon.L.STEP_PROGRESS,5,wizardFrame.totalSteps)
    and wizardFrame.nextActionText:GetText()==string.format(addon.L.SETUP_NEXT_ACTION,wizardFrame.finishBtn:GetText())
    and wizardFrame.nextActionText.points.TOPLEFT.rel==wizardFrame.progressText
    and wizardFrame.nextActionText.points.TOPLEFT.relPt=="BOTTOMLEFT"
    and wizardFrame.nextActionText.points.TOPLEFT.y<0,
    "wizard must highlight and name its recommended next action")
assert(wizardFrame.welcomeText:GetText() == addon.L["STEP_5_HELP"]
        and wizardFrame.mainhandLayoutHelp:GetText()==addon.L.WIZARD_HUD_SHORT_BODY
        and not wizardFrame.mainhandLayoutHelp:GetText():find("Readiness:",1,true),
    "HUD setup must use short player instructions without diagnostic readiness fields")
wizardFrame:SetStep(4)
assert(wizardFrame.stepIllustration.legend:GetText():find("87%%"),
    "the scale preview must show the current UI percentage")
addon.db.hudScale=.85;wizardFrame:UpdateState()
assert(wizardFrame.stepIllustration.legend:GetText():find("85%%"),
    "the scale preview must follow current scale changes")
addon.db.hudScale=.70;wizardFrame:UpdateState();wizardFrame:SetStep(5)
assert(wizardFrame.skipLayoutBtn:IsShown() and not wizardFrame.advBtn:IsShown(),
    "the final HUD step must replace All Settings with an explicit finish-without-layout path")
do
    local function CheckWizardBounds()
        local card = wizardFrame.pages[wizardFrame.step]
        local top = -select(5, card:GetPoint(1))
        local validationTop = wizardFrame:GetHeight() - wizardFrame.validationStatus.points.BOTTOMLEFT.y
            - wizardFrame.validationStatus:GetHeight()
        assert(top + card:GetHeight() + 12 <= validationTop,
            "wizard card must clear the validation region on step " .. wizardFrame.step)
        local progressTop = -wizardFrame.progressText.points.TOPLEFT.y
        local action = wizardFrame.nextActionText
        local height = wizardFrame.progressText:GetHeight() + (action:GetText()~="" and 6+action:GetHeight() or 0)
        assert(-wizardFrame.progressRail.points.TOPLEFT.y >= progressTop+height,
            "the separate step caption and recommendation must fit above the rail")
        assert(progressTop >= 54 + addon.UIControls.MeasureWrappedText(
                wizardFrame.welcomeText, wizardFrame.welcomeText:GetText(), 632) + 12,
            "wizard progress must follow its wrapped introduction")
        assert(top >= progressTop + addon.UIControls.MeasureWrappedText(
                wizardFrame.progressText, wizardFrame.progressText:GetText(), 632) + 12,
            "wizard card must follow its progress text")
        assert(wizardFrame.validationStatus.points.BOTTOMLEFT.y
                >= 14 + wizardFrame.finishBtn:GetHeight() + 12,
            "wizard validation must stay above the complete footer")
    end
    for step = 1, wizardFrame.totalSteps do wizardFrame:SetStep(step); CheckWizardBounds() end
    do
        local oldBridges, oldAPI = addon.Bridges, addon.API
        local editor, resume = {}, nil
        addon.Bridges = {GetHUDLayoutActions = function()
            return {{editor=editor, primaryLabel="Align suite", title="Align", primaryTooltip="Guide"},
                {primaryLabel="Other action"}}
        end}
        addon.API = setmetatable({OpenHUDEditor=function(provider, callback)
            assert(provider == editor)
            resume = callback
            return true
        end}, {__index=oldAPI or {}})
        wizardFrame:LayoutStep()
        CheckWizardBounds()
        local buttons = wizardFrame.pages[5].editorButtons
        assert(#buttons == 1 and buttons[1]:IsShown(), "only editors belong on the wizard HUD card")
        local enter = buttons[1].scripts.OnEnter
        wizardFrame:LayoutStep()
        assert(enter == buttons[1].scripts.OnEnter, "do not stack editor tooltips")
        buttons[1].scripts.OnClick(buttons[1])
        assert(not wizardFrame:IsShown() and addon.Wizard:IsOpen())
        resume(false)
        assert(not addon.Wizard:IsOpen(), "an interrupted editor must release the hidden wizard")
        wizardFrame:Show()
        buttons[1].scripts.OnClick(buttons[1])
        addon.Bridges, addon.API = oldBridges, oldAPI
        resume(true)
        assert(wizardFrame:IsShown() and wizardFrame.step == 5, "return to HUD after the suite closes")
        wizardFrame:LayoutStep()
        assert(not buttons[1]:IsShown())
    end
    local frameCount, height, cardHeight=#frames,wizardFrame:GetHeight(),wizardFrame.pages[5]:GetHeight()
    for _=1,50 do wizardFrame:LayoutStep();CheckWizardBounds() end
    assert(#frames==frameCount and wizardFrame:GetHeight()==height and wizardFrame.pages[5]:GetHeight()==cardHeight,
        "visual refresh allocated frames or accumulated illustration height")
    assert(wizardFrame.progressRail.cells[1].state=="complete" and wizardFrame.progressRail.cells[5].state=="current")

    local originalHelp = wizardFrame.mainhandLayoutHelp:GetText()
    local originalStatus = wizardFrame.mainhandLayoutStatus:GetText()
    local originalFinish = wizardFrame.finishBtn:GetText()
    local originalHeight = wizardFrame:GetHeight()
    wizardFrame.mainhandLayoutHelp:SetText(string.rep("Expanded readiness guidance ", 120))
    wizardFrame.mainhandLayoutStatus:SetText(string.rep("Long layout status ", 20))
    wizardFrame.finishBtn:SetText(string.rep("Translated finish action ", 5))
    wizardFrame:LayoutStep()
    CheckWizardBounds()
    assert(wizardFrame:GetHeight() > originalHeight,
        "the final readiness card must expand instead of clipping its detailed guidance")
    local bodyBottom = -wizardFrame.mainhandLayoutHelp.points.TOPLEFT.y
        + wizardFrame.mainhandLayoutHelp:GetHeight()
    assert(bodyBottom + 14 <= -wizardFrame.mainhandLayoutStatus.points.TOPLEFT.y,
        "final layout status must stay below the full guidance text")
    wizardFrame.mainhandLayoutHelp:SetText(originalHelp)
    wizardFrame.mainhandLayoutStatus:SetText(originalStatus)
    wizardFrame.finishBtn:SetText(originalFinish)
    wizardFrame:LayoutStep()
    assert(wizardFrame:GetHeight() == originalHeight, "wizard relayout must not accumulate height")
end
wizardFrame:SetStep(1)
assert(not wizardFrame.skipLayoutBtn:IsShown() and wizardFrame.advBtn:IsShown(),
    "the HUD skip action must remain isolated to the final wizard step")
addon.db.firstRunComplete = false
wizardFrame.finishBtn.scripts.OnClick()
assert(wizardFrame.step == 2 and not addon.db.firstRunComplete, "Next must not complete setup")
wizardFrame.backBtn.scripts.OnClick()
assert(wizardFrame.step == 1, "Back must return to the previous step")

local wizardMetrics = addon.Viewport.GetMetrics
addon.isForever = true
local previousWizardCharDB = OffhandCharDB
OffhandCharDB = {}
addon.Viewport.GetMetrics = function()
    return { companionTopology=false, topologyStatus="ABSENT", isSpanned=true }
end
OffhandDB.onboarding.setupComplete = false
wizardFrame:SetStep(4)
wizardFrame.finishBtn.scripts.OnClick()
assert(wizardFrame.step == 5 and not addon:IsSetupComplete(),
    "Forever setup must require the Mainhand HUD layout action after calibration")
local printedSetupReview, previousPrint = false, addon.Print
addon.Print = function(_, message)
    if message == addon.L.SETUP_REVIEW_HUD then printedSetupReview = true end
end
wizardFrame.finishBtn.scripts.OnClick()
addon.Print = previousPrint
assert(addon:IsSetupComplete() and createMainhandLayoutCount == 1 and reloadPromptCount == 1,
    "creating the Mainhand HUD layout must finish setup and offer the required reload")
assert(reviewHUD == true and printedSetupReview, "final calibration must surface the Mainhand HUD review")
assert(OffhandCharDB.wizardWorkspaceReadyPending == "firstCalibration" and not addon.Wizard:ShowPendingWorkspaceReady(),
    "the ready guidance must wait for the required HUD reload")
do
    local currentWizard = addon.Wizard
    assert(loadfile("UI/Wizard.lua"))("Offhand", addon)
    local previousScanner = addon.AddonScanner
    addon.AddonScanner = {}
    assert(addon.Wizard:ShowPendingWorkspaceReady() and addon._gamepadSafePopup.popupKey == "OFFHAND_WORKSPACE_READY",
        "a new UI session must offer the pending workspace guidance")
    local popup = addon._gamepadSafePopup
    assert(popup.accept:GetText() == addon.L.SCAN_TITLE and popup.cancel:GetText() == addon.L.WHATS_NEW_DONE
        and popup.text:GetText():find(addon.L.SCAN_OBSERVE, 1, true))
    popup.cancel.scripts.OnClick()
    assert(addon:IsSetupComplete() and not popup:IsShown(), "Done dismisses the offer after setup has saved")
    assert(not OffhandCharDB.wizardWorkspaceReadyPending and not addon.Wizard:ShowPendingWorkspaceReady(),
        "a new UI session must consume the guidance after displaying it")
    addon.Wizard = currentWizard
    addon.AddonScanner = previousScanner
end
OffhandCharDB = previousWizardCharDB
OffhandDB.onboarding.setupComplete = false
addon.Viewport.GetMetrics = function()
    return {
        companionTopology=true, topologyStatus="READY", isSpanned=true,
        companionVersionStatus="MISMATCH", companionVersion="2.1.2-beta.12",
        expectedCompanionVersion="2.1.2-beta.18",
        gamePixelWidth=2560, gamePixelHeight=1440,
        workspacePixelWidth=1440, workspacePixelHeight=2560,
        workspaceTop=2560, workspaceBottom=0, workspaceLeft=0,
        gameTop=1446, gameBottom=6, gameLeft=1440,
        topologyMode="DUAL_DISPLAY",
    }
end
wizardFrame:SetStep(4)
wizardFrame.finishBtn.scripts.OnClick()
assert(wizardFrame.step == 4 and not addon:IsSetupComplete()
        and wizardFrame.validationStatus:GetText():find(
            "2.1.2-beta.12", 1, true),
    "a known Companion mismatch must block completion and explain the problem on the current step")
addon.Viewport.GetMetrics = function()
    return {
        companionTopology=false, topologyStatus="MISMATCH", isSpanned=false,
    }
end
wizardFrame:SetStep(4)
assert(wizardFrame.step == 4 and not addon:IsSetupComplete()
        and wizardFrame.recoveryReason == "span"
        and wizardFrame.recoveryBody:GetText():find("Choose placement method", 1, true),
    "a stale topology must block wizard completion with actionable guidance on the current step")

-- FancyZones targets the Windows work area and sizes the decorated outer
-- window, while WoW reports the smaller render client area. A confirmed
-- manual canvas must therefore remain valid
-- even when a stale Companion bridge still describes the same display union
-- as a larger borderless 4000x2560 window.
addon.Viewport.GetMetrics = function()
    return {
        companionTopology=false, topologyStatus="MISMATCH", isSpanned=true,
        manualCanvas=true, manualCanvasState="MATCH", manualCanvasSource="FANCYZONES",
        physicalWidth=3998, physicalHeight=2480,
        screenWidth=1200, screenHeight=744,
        gamePixelLeft=1439, gamePixelBottom=0,
        gamePixelWidth=2559, gamePixelHeight=1440,
        workspacePixelLeft=0, workspacePixelBottom=0,
        workspacePixelWidth=1439, workspacePixelHeight=2480,
    }
end
wizardFrame:SetStep(4)
wizardFrame.finishBtn.scripts.OnClick()
assert(wizardFrame.step == 5 and not addon:IsSetupComplete()
        and wizardFrame.validationStatus:GetText() == "",
    "a remembered FancyZones canvas must override stale Companion topology during wizard validation")
addon.Viewport.GetMetrics = wizardMetrics

createMainhandLayoutResult = { false, "combat" }
wizardFrame:Show()
wizardFrame:SetStep(5)
wizardFrame.finishBtn.scripts.OnClick()
assert(not addon:IsSetupComplete() and wizardFrame.step == 5 and wizardFrame:IsShown()
        and wizardFrame.mainhandLayoutStatus:GetText():find("combat", 1, true),
    "a failed Mainhand HUD layout action must keep setup open on the final step")
createMainhandLayoutResult = { false, "span" }
addon.Viewport.GetMetrics = function()
    return { companionTopology=false, topologyStatus="MISMATCH", isSpanned=false }
end
wizardFrame.finishBtn.scripts.OnClick()
assert(wizardFrame.recoveryReason == "span"
        and wizardFrame.finishBtn:GetText():find("Choose placement method", 1, true),
    "the final HUD action must replace the cryptic span token with recovery guidance")
addon.Viewport.GetMetrics = wizardMetrics
createMainhandLayoutResult = { true, "Offhand - Mainhand - Test", 52 }

-- HUD generation is recommended but must not make onboarding impossible when
-- Blizzard's layout slots or APIs cannot complete the transaction.
OffhandDB.onboarding.setupComplete = false
addon.db.firstRunComplete = false
wizardFrame:Show()
wizardFrame:SetStep(5)
local skipCharacter = OffhandCharDB
OffhandCharDB = {}
local previousLibrary, finishedWithoutHUD = addon.EditModeLibrary, false
addon.EditModeLibrary = {FinishSetup=function(_, name)
    assert(name == nil and not finishedWithoutHUD and not addon:IsSetupComplete())
    finishedWithoutHUD = true
end}
-- At capacity the player can back out and defer HUD creation without
-- opening Edit Mode, retrying the write or consuming the staged export.
do
    local previousResult, attempts = createMainhandLayoutResult, createMainhandLayoutCount
    createMainhandLayoutResult = {false, "maximum"}
    wizardFrame.finishBtn.scripts.OnClick()
    assert(wizardFrame.recoveryReason == "maximum" and wizardFrame.recoveryBackButton:IsShown()
        and not finishedWithoutHUD and not addon:IsSetupComplete())
    wizardFrame.recoveryBackButton.scripts.OnClick()
    assert(not wizardFrame.recoveryReason and wizardFrame.skipLayoutBtn:IsShown()
        and not finishedWithoutHUD and createMainhandLayoutCount == attempts + 1)
    createMainhandLayoutResult = previousResult
end
local skipPopup
local skipPopupShow = StaticPopup_Show
StaticPopup_Show = function(key, text, _, callback)
    skipPopup = { key = key, callback = callback }
end
wizardFrame.skipLayoutBtn.scripts.OnClick()
if addon._gamepadSafePopup and addon._gamepadSafePopup.popupKey then
    skipPopup = { key = addon._gamepadSafePopup.popupKey, callback = addon._gamepadSafePopup.data }
end
assert(skipPopup and skipPopup.key == "OFFHAND_WIZARD_SKIP_MAINHAND_LAYOUT"
        and not addon:IsSetupComplete() and not mainhandLayoutDeferred and not finishedWithoutHUD,
    "skipping HUD generation must require confirmation before changing setup state")
local skipPrint, skipMessages = addon.Print, {}
addon.Print = function(_, message) skipMessages[#skipMessages + 1] = message end
addon._gamepadSafePopup.accept.scripts.OnClick()
addon.Print = skipPrint
addon.EditModeLibrary = previousLibrary
assert(finishedWithoutHUD, "confirmed skip must discard the staged export before completing setup")
assert(#skipMessages == 2 and skipMessages[1] == addon.L.WIZARD_SKIP_HUD_COMPLETE
        and skipMessages[2] == addon.L.WIZARD_SKIP_HUD_NEXT,
    "HUD skip must report pending work without completed-HUD messaging")
assert(addon:IsSetupComplete() and mainhandLayoutDeferred and OffhandCharDB.hudSetupReminder and not wizardFrame:IsShown(),
    "confirmed HUD deferral must complete setup, persist the choice, and close the wizard")
assert(addon._gamepadSafePopup.popupKey == "OFFHAND_WORKSPACE_READY"
        and addon._gamepadSafePopup.text:GetText():find(addon.L.WORKSPACE_READY_BODY, 1, true)
        and addon._gamepadSafePopup.text:GetText():find(addon.L.WORKSPACE_READY_EDIT_MODE, 1, true)
        and addon._gamepadSafePopup.text:GetText():find(addon.L.WORKSPACE_READY_ADDON, 1, true)
        and not OffhandCharDB.wizardWorkspaceReadyPending,
    "the workspace-ready dialog must explain the empty canvas and all supported placement paths")
addon:HidePopup("OFFHAND_WORKSPACE_READY")
assert(not addon.Wizard:ShowPendingWorkspaceReady(), "completion guidance must display once")
StaticPopup_Show = skipPopupShow
OffhandCharDB = skipCharacter
OffhandDB.onboarding.setupComplete = false
addon.db.firstRunComplete = false
mainhandLayoutDeferred = false

-- Test Continuous Global UI Scale Slider in Wizard
assert(wizardFrame.scaleSlider ~= nil, "Wizard must have scaleSlider")
assert(wizardFrame.scaleValText ~= nil, "Wizard must have scaleValText")

addon.db.hudScale = 0.70
wizardFrame.scaleSlider:SetValue(0.56)
assert(math.abs(addon.db.hudScale - 0.56) < 0.001, "scaleSlider must set hudScale to 0.56")
assert(wizardFrame.scaleValText:GetText():find("56%%"), "scaleValText must reflect 56%")
assert(wizardFrame.scalePresetButtons[1].highlightLocked == true
        and wizardFrame.scalePresetButtons[3].highlightLocked == false,
    "56% must highlight Compact and clear the Standard preset highlight")

wizardFrame.scaleSlider:SetValue(0.85)
assert(math.abs(addon.db.hudScale - 0.85) < 0.001, "scaleSlider must set hudScale to 0.85")
assert(wizardFrame.scaleValText:GetText():find("85%%"), "scaleValText must reflect 85%")
for _, button in ipairs(wizardFrame.scalePresetButtons) do
    assert(button.highlightLocked == false,
        "a custom scale must clear every preset highlight")
end

-- Test Laser Toggle in Wizard
assert(addon.Options.IsSeamGuideShown ~= nil, "Options:IsSeamGuideShown must exist")
local seamGuideLine = _G["OffhandSeamGuideLine"]
assert(seamGuideLine ~= nil, "Seam guide line must exist")

-- Side-by-side monitor layouts use a vertical seam; stacked layouts use a
-- horizontal seam. This must work both with manual topology and Companion's
-- exact rectangles.
local guideMetrics = addon.Viewport.GetMetrics
addon.Viewport.GetMetrics = function() return nil end
addon.db.layoutPreset = "STACKED_VERTICAL"
addon.db.primaryPosition = "TOP"
addon.Options:ShowSeamGuide(0.36)
assert(seamGuideLine.width == UIParent:GetWidth() and seamGuideLine.height == 4,
    "manual stacked layouts must render a horizontal seam guide")
assert(math.abs(seamGuideLine.points.BOTTOMLEFT.y - (UIParent:GetHeight() * 0.36 - 2)) < 0.01,
    "manual stacked Game Top guide must follow the workspace height ratio")

addon.db.layoutPreset = "PORTRAIT_LEFT_LANDSCAPE_RIGHT"
addon.db.primaryPosition = "RIGHT"
addon.Options:ShowSeamGuide(0.36)
assert(seamGuideLine.width == 4 and seamGuideLine.height == UIParent:GetHeight(),
    "manual side-by-side layouts must render a vertical seam guide")

addon.Viewport.GetMetrics = function()
    return {
        companionTopology = true, screenWidth = 2560, screenHeight = 2520,
        workspaceLeft = 200, workspaceRight = 2120,
        workspaceBottom = 1440, workspaceTop = 2520,
        gameLeft = 0, gameRight = 2560, gameBottom = 0, gameTop = 1440,
    }
end
addon.Options:ShowSeamGuide(0.36)
assert(seamGuideLine.width > seamGuideLine.height
        and seamGuideLine.points.BOTTOMLEFT.y == 1438,
    "Companion-controlled stacked layouts must render the guide on the horizontal boundary")
addon.Viewport.GetMetrics = guideMetrics

-- Close Wizard
addon.Wizard:Close()
assert(wizardFrame:IsShown() == false, "Wizard:Close must hide wizardFrame")
assert(addon.Options:IsSeamGuideShown() == false, "Wizard:Close must hide seam guide")
addon.isForever = false

-- ============================================================================
-- 4. Test Slash Commands Routing
-- ============================================================================
local wizardOpened = false
local originalWizardOpen = addon.Wizard.Open
addon.Wizard.Open = function() wizardOpened = true end

SlashCmdList["Offhand"]("verify")
assert(addon.DisplayCheck.frame:IsShown() and not wizardOpened, "verify opens independently of calibration")
addon.DisplayCheck.frame.issueButton.scripts.OnClick()
assert(addon.DisplayCheck.result == "ISSUE")
addon.DisplayCheck.frame.passButton.scripts.OnClick()
assert(addon.DisplayCheck.frame.finishButton:IsShown() and addon.DisplayCheck.frame.finishButton:GetText() == addon.L.BTN_CLOSE)
addon.DisplayCheck.frame.finishButton.scripts.OnClick()
assert(not addon.DisplayCheck.frame:IsShown() and not wizardOpened, "finishing a standalone check just dismisses it")

SlashCmdList["Offhand"]("wizard")
assert(wizardOpened == true, "/Offhand wizard must call Offhand.Wizard:Open()")

local onboardingOpened = false
local originalOnboardingOpen = addon.Onboarding.Open
addon.Onboarding.Open = function() onboardingOpened = true end
SlashCmdList["Offhand"]("setup")
assert(onboardingOpened == true, "/Offhand setup must open first-time onboarding")

onboardingOpened = false
SlashCmdList["Offhand"]("guide")
assert(onboardingOpened == true, "/Offhand guide must reopen first-time onboarding")
addon.Onboarding.Open = originalOnboardingOpen

wizardOpened = false
SlashCmdList["Offhand"]("calibrate")
assert(wizardOpened == true, "/Offhand calibrate must call Offhand.Wizard:Open()")

addon.Wizard.Open = originalWizardOpen

-- The named FancyZones shortcut must retain every return value from the
-- remember operation and identify the independent placement method correctly.
local originalManualRemember = addon.ManualCanvas.RememberFromMetrics
local originalManualPreview = addon.Viewport.GetManualPreviewMetrics
local originalApplyFullLayout = addon.ApplyFullLayout
local originalPrint = addon.Print
local rememberedName, rememberedSource, appliedRememberedLayout, rememberedMessage
addon.Viewport.GetManualPreviewMetrics = function()
    return { physicalWidth = 3998, physicalHeight = 2480,
        screenWidth = 1934.5, screenHeight = 1200 }
end
addon.ManualCanvas.RememberFromMetrics = function(_, _, name, source)
    rememberedName, rememberedSource = name, source
    return true, "manual-1", {
        name = name, referenceWidth = 3998, referenceHeight = 2480,
    }
end
addon.ApplyFullLayout = function() appliedRememberedLayout = true end
addon.Print = function(_, formatString, ...)
    rememberedMessage = string.format(formatString, ...)
end
SlashCmdList["Offhand"]("remember FancyZones")
assert(rememberedName == "FancyZones" and rememberedSource == "FANCYZONES",
    "/Offhand remember FancyZones must store a canonical FancyZones record")
assert(appliedRememberedLayout and rememberedMessage
        and rememberedMessage:find("FancyZones", 1, true),
    "a successful remember command must retain its record and apply the layout")
addon.ManualCanvas.RememberFromMetrics = originalManualRemember
addon.Viewport.GetManualPreviewMetrics = originalManualPreview
addon.ApplyFullLayout = originalApplyFullLayout
addon.Print = originalPrint

-- The installation guide is distinct from display calibration. It does not
-- acknowledge the welcome until the verified handoff into the Wizard.
local originalGuideCvar = GetCVar
GetCVar = function(name)
    if name == "gxWindow" then return "1" end
    if name == "gxMaximize" then return "0" end
    if originalGuideCvar then return originalGuideCvar(name) end
end
OffhandDB.onboarding = {}
addon.Viewport.GetMetrics = function()
    return {
        companionTopology = true, isSpanned = true, topologyStatus = "MATCH",
        companionVersionStatus = "MATCH", gameLeft = 1440, gameRight = 4000,
        gameBottom = 0, gameTop = 1440, gameWidth = 2560,
    }
end
addon:SetEnabled(false)
assert(addon.db.automaticSetupSuppressed == true)
addon.Onboarding:Open()
assert(addon.db.enabled == false and addon.db.automaticSetupSuppressed == false,
    "explicit guide entry must clear setup suppression without activating the viewport")
local onboardingFrame = OffhandFirstLaunchFrame
assert(onboardingFrame and onboardingFrame:IsShown() and onboardingFrame.page == 1,
    "first-time onboarding must open at its introduction")
for _, name in ipairs(UISpecialFrames) do
    assert(name ~= "OffhandFirstLaunchFrame", "Escape must not dismiss the installation guide")
end
onboardingFrame.closeButton.scripts.OnClick()
assert(not onboardingFrame:IsShown() and not addon:IsSetupComplete(),
    "the explicit close button must remain available without completing setup")
addon.Onboarding:Open()
do
    local oldIsMacClient = IsMacClient
    local oldOnboarding = OffhandDB.onboarding
    local oldMetrics = addon.Viewport.GetMetrics
    local oldCharacterData = OffhandCharDB
    local oldPreference = OffhandDB.preferredGeometrySource
    OffhandDB.onboarding = {setupMethod = "COMPANION", resumeStep = 4}
    OffhandCharDB = {wizardRecoveryStep = 2}
    addon.Viewport.GetMetrics = function()
        return {isSpanned = false, topologyStatus = "ABSENT", physicalWidth = 2000, physicalHeight = 1000}
    end
    IsMacClient = function() return true end
    addon.Onboarding:Open()
    assert(onboardingFrame.page == 2 and addon:GetOnboardingSetupMethod() == "COMPANION",
        "macOS resumes at the manual choice when the old method lacks a usable bridge")
    assert(OffhandCharDB.wizardRecoveryStep == 2,
        "opening the macOS guide must wait for the manual choice before changing saved progress")
    local oldNotices, oldShow = addon._companionNoticesShown, StaticPopup_Show
    local handoffKey, topologyKey = "OFFHAND_COMPANION_HANDOFF_NOTICE", "OFFHAND_COMPANION_TOPOLOGY_WARNING"
    local oldHandoff, oldTopology = {}, {}
    for key, value in pairs(StaticPopupDialogs[handoffKey]) do oldHandoff[key] = value end
    for key, value in pairs(StaticPopupDialogs[topologyKey]) do oldTopology[key] = value end
    addon._companionNoticesShown = {}
    StaticPopup_Show = function() end
    addon:ShowCompanionNotice("HANDOFF", {topologyStatus = "ABSENT"})
    addon:ShowCompanionNotice("TOPOLOGY", {topologyStatus = "MISMATCH"})
    for _, key in ipairs({handoffKey, topologyKey}) do
        local dialog = StaticPopupDialogs[key]
        assert(dialog.text == addon.L.ONBOARD_MAC_CHOOSE_BRIEF
            and dialog.button1 == addon.L.POPUP_BTN_SETUP_GUIDE,
            "stale macOS Companion notices must offer manual setup")
        dialog.OnAccept()
        assert(onboardingFrame.page == 2)
    end
    local mismatch = {topologyStatus = "MISMATCH", manualCanvasState = "EXACT_REQUIRED"}
    assert(addon:ShowForeverLayoutRecoveryPrompt("fallback", "Offhand", "Modern", mismatch) == false
        and addon._layoutRecoveryDeferred, "HUD recovery must wait for the open guide")
    addon.Onboarding:Close()
    addon:ShowForeverLayoutRecoveryPrompt("fallback", "Offhand", "Modern", mismatch)
    local recoveryText = StaticPopupDialogs.OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT.text
    assert(recoveryText:find("/offhand guide", 1, true) and not recoveryText:find("Span WoW Now", 1, true),
        "macOS single-screen HUD recovery must include the manual guide")
    addon.Onboarding:Open()
    addon._companionNoticesShown, StaticPopup_Show = oldNotices, oldShow
    StaticPopupDialogs[handoffKey], StaticPopupDialogs[topologyKey] = oldHandoff, oldTopology
    assert(onboardingFrame.pageBody:GetText() == addon.L.ONBOARD_MAC_CHOOSE_BRIEF
        and onboardingFrame.actionButton:GetText() == addon.L.ONBOARD_USE_MANUAL
        and not onboardingFrame.secondaryActionButton:IsShown()
        and not onboardingFrame.tertiaryActionButton:IsShown(),
        "macOS must offer manual placement without the Windows tools")
    onboardingFrame.actionButton.scripts.OnClick()
    assert(onboardingFrame.page == 3 and addon:GetOnboardingSetupMethod() == "MANUAL",
        "the manual action must use the established placement workflow")
    onboardingFrame.helpButton.scripts.OnClick()
    assert(onboardingFrame.pageBody:GetText():find(addon.L.ONBOARD_MAC_WINDOWED_HELP, 1, true)
        and not onboardingFrame.pageBody:GetText():find(addon.L.ONBOARD_PATH_MANUAL_3, 1, true),
        "expanded macOS help must use macOS-specific guidance")
    onboardingFrame:SetPage(4)
    assert(onboardingFrame.pageBody:GetText():find(addon.L.ONBOARD_MAC_DISPLAY_PLACEMENT, 1, true),
        "macOS must receive display arrangement guidance before confirming placement")
    IsMacClient = oldIsMacClient
    OffhandDB.onboarding = oldOnboarding
    addon.Viewport.GetMetrics = oldMetrics
    OffhandCharDB = oldCharacterData
    OffhandDB.preferredGeometrySource = oldPreference
    onboardingFrame:SetPage(2)
    assert(onboardingFrame.actionButton:GetText() == addon.L.ONBOARD_USE_COMPANION
        and onboardingFrame.secondaryActionButton:IsShown() and onboardingFrame.tertiaryActionButton:IsShown(),
        "a client with no platform API must retain the existing placement choices")
end
local identifyCalls = 0
addon.DisplayIdentify = { Show = function() identifyCalls = identifyCalls + 1 end, Hide = function() end }
onboardingFrame:SetPage(4)
assert(onboardingFrame.secondaryActionButton:IsShown(), "region labels must be available during placement")
do
    local previousEllesmere, wasForever = EllesmereUI, addon.isForever
    addon.isForever = true
    EllesmereUI = {ExportProfile = function() error("opening setup must not export a profile") end}
    onboardingFrame:RefreshPlacementState()
    assert(onboardingFrame.pageBody:GetText():find(addon.L.ELLESMERE_HUD_BACKUP_BEFORE_SPAN, 1, true),
        "placement refresh must show backup guidance before spanning")
    EllesmereUI, addon.isForever = previousEllesmere, wasForever
    onboardingFrame:RefreshPlacementState()
end
onboardingFrame.secondaryActionButton.scripts.OnClick()
assert(identifyCalls == 1)
do
    local oldSettings, oldPanel, oldGraphics = Settings, SettingsPanel, GRAPHICS_LABEL
    local oldVideo, oldShow, oldCombat = VideoOptionsFrame, ShowUIPanel, InCombatLockdown
    local openedCategory
    GRAPHICS_LABEL = "Localized graphics"
    SettingsPanel = CreateFrame("Frame")
    function SettingsPanel:GetAllCategories()
        return {{GetName = function() return GRAPHICS_LABEL end, GetID = function() return 987 end}}
    end
    Settings = {OpenToCategory = function(id) openedCategory = id; SettingsPanel:Show() end}
    onboardingFrame:SetPage(3)
    assert(not onboardingFrame.secondaryActionButton:IsShown(), "manual settings should start in troubleshooting")
    onboardingFrame.helpButton.scripts.OnClick()
    assert(onboardingFrame.secondaryActionButton:IsShown())
    onboardingFrame.secondaryActionButton.scripts.OnClick()
    assert(openedCategory == 987 and not onboardingFrame:IsShown()
        and OffhandDB.onboarding.resumeStep == 3,
        "the display button must resolve the localized category and preserve its handoff step")
    local watcher = frames[#frames]
    watcher.scripts.OnUpdate(watcher, 0.2)
    SettingsPanel:Hide()
    watcher.scripts.OnUpdate(watcher, 0.2)
    assert(onboardingFrame:IsShown() and onboardingFrame.page == 3
        and not watcher.scripts.OnUpdate and OffhandDB.onboarding.resumeStep == 3,
        "closing game settings must return to the same guide step without completing setup")
    assert(not addon:IsSetupComplete())
    -- Unknown category IDs open general settings, never a guessed numeric ID.
    SettingsPanel.GetAllCategories = nil
    onboardingFrame.secondaryActionButton.scripts.OnClick()
    assert(openedCategory == nil)
    watcher.scripts.OnUpdate(watcher, 0.2)
    SettingsPanel:Hide()
    watcher.scripts.OnUpdate(watcher, 0.2)
    Settings.OpenToCategory = function() error("unavailable") end
    assert(not addon.Onboarding:OpenDisplaySettings() and onboardingFrame:IsShown()
        and OffhandDB.onboarding.resumeStep == 3,
        "a rejected native opener must leave a reachable manual instruction")
    Settings, SettingsPanel = nil, nil
    VideoOptionsFrame = CreateFrame("Frame")
    ShowUIPanel = function(panel) assert(panel == VideoOptionsFrame); panel:Show() end
    assert(addon.Onboarding:OpenDisplaySettings())
    watcher.scripts.OnUpdate(watcher, 0.2)
    VideoOptionsFrame:Hide()
    watcher.scripts.OnUpdate(watcher, 0.2)
    assert(onboardingFrame:IsShown(), "legacy Video settings must also return to the guide")
    VideoOptionsFrame, ShowUIPanel = nil, nil
    assert(not addon.Onboarding:OpenDisplaySettings() and onboardingFrame:IsShown())
    local attempts = 0
    SettingsPanel = CreateFrame("Frame")
    Settings = {OpenToCategory = function() attempts = attempts + 1 end}
    InCombatLockdown = function() return true end
    assert(not addon.Onboarding:OpenDisplaySettings() and attempts == 0)
    InCombatLockdown = oldCombat
    assert(addon.Onboarding:OpenDisplaySettings())
    watcher.scripts.OnUpdate(watcher, 3)
    assert(onboardingFrame:IsShown() and not watcher.scripts.OnUpdate,
        "an opener that never shows a panel must not strand the guide")
    Settings.OpenToCategory = function() SettingsPanel:Show() end
    addon.Onboarding:OpenDisplaySettings()
    watcher.scripts.OnUpdate(watcher, 600)
    assert(not watcher.scripts.OnUpdate and OffhandDB.onboarding.resumeStep == 3,
        "abandoned settings must stop polling while preserving reload recovery")
    addon.Onboarding:Open()
    assert(onboardingFrame.page == 3 and OffhandDB.onboarding.resumeStep == 3)
    addon.Onboarding:OpenDisplaySettings()
    addon.Onboarding:Close()
    assert(not watcher.scripts.OnUpdate, "world-transition cleanup must cancel the settings observer")
    Settings, SettingsPanel, GRAPHICS_LABEL = oldSettings, oldPanel, oldGraphics
    VideoOptionsFrame, ShowUIPanel, InCombatLockdown = oldVideo, oldShow, oldCombat
    addon.Onboarding:Open()
end
onboardingFrame:SetPage(1)
do
    local oldCVar, oldGet, oldSet, oldInfo = C_CVar, GetCVar, SetCVar, GetCVarInfo
    local oldUpdate, oldRestart, oldCombat = UpdateWindow, RestartGx, InCombatLockdown
    local oldSettingsPanel, oldVideo = SettingsPanel, VideoOptionsFrame
    SettingsPanel, VideoOptionsFrame = nil, nil
    local values, writes, applies = {gxMaximize = "1"}, {}, 0
    C_CVar = {
        GetCVar = function(name) return values[name] end,
        SetCVar = function(name, value) writes[#writes + 1] = name; values[name] = value end,
        GetCVarInfo = function(name) return values[name], "0", false, false, false, false, false end,
    }
    UpdateWindow = function() applies = applies + 1 end
    do
        local wrath, build, realmAPI = addon.isLegacyWrath, addon.clientBuild, C_Realm
        local method = addon.GetOnboardingSetupMethod
        addon.isLegacyWrath, addon.clientBuild, C_Realm = true, "12340", {}
        addon.GetOnboardingSetupMethod = function() return "COMPANION" end
        values.gxWindow = "1"
        onboardingFrame:SetPage(3)
        assert(onboardingFrame.nextButton:IsEnabled() and addon.Onboarding:SetWindowedMode())
        assert(#writes == 0 and applies == 0 and values.gxMaximize == "1")
        C_Realm = nil -- Stock Wrath on Warmane has no Ascension realm API.
        onboardingFrame:SetPage(3)
        assert(onboardingFrame.nextButton:IsEnabled() and addon.Onboarding:SetWindowedMode())
        assert(#writes == 0 and applies == 0, "accept the windowed Warmane client without restarting graphics")
        addon.clientBuild = "12339"
        onboardingFrame:SetPage(3)
        assert(not onboardingFrame.nextButton:IsEnabled(), "unrecognized builds keep the ordinary windowed check")
        addon.clientBuild = "12340"
        values.gxWindow = "0"
        onboardingFrame:SetPage(3)
        assert(not onboardingFrame.nextButton:IsEnabled(), "exclusive fullscreen must still be rejected")
        values.gxWindow = "1"
        addon.GetOnboardingSetupMethod = function() return "MANUAL" end
        onboardingFrame:SetPage(3)
        assert(not onboardingFrame.nextButton:IsEnabled(), "borderless acceptance is specific to Companion")
        addon.isLegacyWrath, addon.clientBuild, C_Realm = wrath, build, realmAPI
        addon.GetOnboardingSetupMethod, values.gxWindow = method, nil
    end
    onboardingFrame:SetPage(3)
    assert(onboardingFrame.statusText:GetText() == addon.L["ONBOARD_STATE_MODE_OTHER"])
    onboardingFrame.nextButton.scripts.OnClick()
    assert(onboardingFrame.page == 3, "a known fullscreen setting must not advance to placement verification")
    onboardingFrame.actionButton.scripts.OnClick()
    assert(values.gxMaximize == "0" and #writes == 1 and applies == 1,
        "modern Windowed mode must change only gxMaximize and apply once")
    assert(onboardingFrame.actionButton:GetText() == addon.L["ONBOARD_MODE_ALREADY_BUTTON"]
        and not onboardingFrame.actionButton:IsEnabled() and onboardingFrame.nextButton:IsEnabled(),
        "the successful request must replace the action with an already-selected indicator")
    assert(values.gxWindow == nil and values.gxMonitor == nil and values.gxWindowedResolution == nil,
        "the action must not invent CVars, change monitors or change resolution")
    assert(onboardingFrame.page == 3 and not addon:IsSetupComplete(),
        "requesting Windowed mode must not bypass span verification or complete setup")
    onboardingFrame:SetPage(3)
    assert(onboardingFrame.statusText:GetText() == addon.L["ONBOARD_STATE_MODE_READY"])
    assert(addon.Onboarding:SetWindowedMode() and #writes == 1 and applies == 1,
        "already-windowed spans must not be resized or reapplied")
    values.gxMaximize = "1"
    onboardingFrame.scripts.OnEvent(onboardingFrame, "CVAR_UPDATE", "GXMAXIMIZE")
    assert(onboardingFrame.actionButton:IsEnabled() and not onboardingFrame.nextButton:IsEnabled()
        and onboardingFrame.actionButton:GetText() == addon.L["ONBOARD_SET_WINDOWED"],
        "an external return to fullscreen must refresh the action and block progression")
    values.gxMaximize = "0"
    onboardingFrame.scripts.OnEvent(onboardingFrame, "CVAR_UPDATE", "gxmaximize")
    assert(not onboardingFrame.actionButton:IsEnabled() and onboardingFrame.nextButton:IsEnabled())
    local previousGet = C_CVar.GetCVar
    C_CVar.GetCVar = function() error("irrelevant event must not read mode") end
    onboardingFrame.scripts.OnEvent(onboardingFrame, "CVAR_UPDATE", "unrelatedSetting")
    onboardingFrame:Hide()
    onboardingFrame.scripts.OnEvent(onboardingFrame, "CVAR_UPDATE", "gxmaximize")
    C_CVar.GetCVar = previousGet
    onboardingFrame:Show()
    values = {gxWindow = "0", gxMaximize = "1"}
    writes, applies = {}, 0
    assert(addon.Onboarding:SetWindowedMode() and values.gxWindow == "1"
        and values.gxMaximize == "0" and #writes == 2 and applies == 1,
        "exclusive fullscreen clients need both mode flags changed")
    values, writes, applies = {gxWindow = "0", gxMaximize = "1"}, {}, 0
    C_CVar.GetCVarInfo = function(name) return values[name], "0", false, false, false, true, false end
    assert(not addon.Onboarding:SetWindowedMode() and #writes == 0 and applies == 0,
        "secure CVars must never be written")
    assert(onboardingFrame.helpExpanded and onboardingFrame.secondaryActionButton:IsShown(),
        "a rejected one-click action must reveal the manual settings fallback automatically")
    C_CVar.GetCVarInfo = function(name) return values[name], "0", false, false, true, false, false end
    assert(not addon.Onboarding:SetWindowedMode() and #writes == 0, "locked CVars must never be written")
    C_CVar.GetCVarInfo = function(name) return values[name], "0", false, false, false, false, true end
    assert(not addon.Onboarding:SetWindowedMode() and #writes == 0, "read-only CVars must never be written")
    C_CVar.GetCVarInfo = function(name) return values[name], "0", false, false, false, false, false end
    C_CVar.SetCVar = function(name, value)
        writes[#writes + 1] = name
        if name == "gxMaximize" and value == "0" then return false end
        values[name] = value
    end
    assert(not addon.Onboarding:SetWindowedMode() and values.gxWindow == "0"
        and values.gxMaximize == "1" and applies == 0,
        "partial writes must roll back without applying an incomplete mode")
    C_CVar.SetCVar = function(name, value) values[name] = value end
    UpdateWindow = function() error("blocked by client") end
    assert(not addon.Onboarding:SetWindowedMode() and values.gxWindow == "0"
        and values.gxMaximize == "1", "native apply errors must restore requested CVar values")
    UpdateWindow, RestartGx = nil, nil
    assert(not addon.Onboarding:SetWindowedMode() and values.gxWindow == "0",
        "missing apply APIs must not leave pending mode changes")
    -- Legacy getters/setters and graphics apply fallback.
    GetCVar, SetCVar, GetCVarInfo = C_CVar.GetCVar, C_CVar.SetCVar, C_CVar.GetCVarInfo
    C_CVar = nil
    RestartGx = function() applies = applies + 1 end
    assert(addon.Onboarding:SetWindowedMode() and applies == 1)
    values = {}
    assert(not addon.Onboarding:SetWindowedMode(), "unavailable mode CVars require manual settings")
    onboardingFrame:SetPage(3)
    assert(onboardingFrame.statusText:GetText() == addon.L["ONBOARD_STATE_MODE_UNKNOWN"]
        and onboardingFrame.secondaryActionButton:IsShown()
        and onboardingFrame.actionButton:GetText() ~= addon.L["ONBOARD_MODE_ALREADY_BUTTON"],
        "unknown mode must expose manual settings, never show Already Windowed")
    local previousPopup, modeConfirmation = addon.ShowPopup
    addon.ShowPopup = function(_, key, _, _, callback)
        assert(key == "OFFHAND_CONFIRM_WINDOWED_MODE")
        modeConfirmation = callback
        return {SetFrameStrata = function() end, Raise = function() end}
    end
    onboardingFrame.nextButton.scripts.OnClick()
    assert(onboardingFrame.page == 3 and modeConfirmation,
        "unknown mode must require an explicit player confirmation before placement")
    values.gxMaximize = "1"
    modeConfirmation()
    assert(onboardingFrame.page == 3, "confirmation must reject a newly detected wrong mode")
    values.gxMaximize = nil
    modeConfirmation()
    assert(onboardingFrame.page == 4, "an acknowledged unknown mode may continue without claiming detection")
    addon.ShowPopup = previousPopup
    onboardingFrame:SetPage(3)
    GetCVar = function(name) if name == "gxWindow" then error("unreadable") end; return "0" end
    onboardingFrame:RefreshModeState(true)
    assert(onboardingFrame.statusText:GetText() == addon.L["ONBOARD_STATE_MODE_UNKNOWN"],
        "a partial CVar read failure must never produce Already Windowed")
    GetCVar = previousGet
    values = {gxMaximize = "1"}
    InCombatLockdown = function() return true end
    onboardingFrame.scripts.OnEvent(onboardingFrame, "PLAYER_REGEN_DISABLED")
    assert(not onboardingFrame.actionButton:IsEnabled() and not onboardingFrame.nextButton:IsEnabled())
    assert(not addon.Onboarding:SetWindowedMode() and values.gxMaximize == "1")
    InCombatLockdown = oldCombat
    onboardingFrame.scripts.OnEvent(onboardingFrame, "PLAYER_REGEN_ENABLED")
    assert(onboardingFrame.actionButton:IsEnabled())
    SettingsPanel = {IsShown = function() return true end}
    assert(not addon.Onboarding:SetWindowedMode() and values.gxMaximize == "1",
        "pending native settings must not be committed or discarded")
    C_CVar, GetCVar, SetCVar, GetCVarInfo = oldCVar, oldGet, oldSet, oldInfo
    UpdateWindow, RestartGx, InCombatLockdown = oldUpdate, oldRestart, oldCombat
    SettingsPanel, VideoOptionsFrame = oldSettingsPanel, oldVideo
    onboardingFrame:SetPage(1)
end
do
    local function CheckGuideBounds()
        local bodyBottom = -onboardingFrame.pageBody.points.TOPLEFT.y + onboardingFrame.pageBody:GetHeight()
        local statusTop = onboardingFrame:GetHeight() - onboardingFrame.statusText.points.BOTTOMLEFT.y
            - onboardingFrame.statusText:GetHeight()
        local contentBottom = statusTop
        if onboardingFrame.actionButton:IsShown() then
            contentBottom = onboardingFrame:GetHeight() - onboardingFrame.actionButton.points.BOTTOM.y
                - onboardingFrame.actionButton:GetHeight()
            assert(onboardingFrame:GetHeight() - onboardingFrame.actionButton.points.BOTTOM.y + 12 <= statusTop,
                "setup status must not overlap the action row")
        end
        assert(bodyBottom + 16 <= contentBottom, "setup body must not overlap actions or status")
        if onboardingFrame.modeIllustration:IsShown() then
            local illustrationBottom = -onboardingFrame.modeIllustration.points.TOPLEFT.y + onboardingFrame.modeIllustration:GetHeight()
            assert(illustrationBottom + 16 <= contentBottom,
                "the mode illustration must not overlap actions or status")
        end
    end
    for page = 1, 6 do
        onboardingFrame:SetPage(page);CheckGuideBounds()
        assert(onboardingFrame.modeIllustration:IsShown()==(page>=3),
            "non-illustrated guide tasks exposed the native-default visible pool")
    end
    do
        local body = onboardingFrame.pageBody
        local text, measure, truncated = body:GetText(), body.GetStringHeight, body.IsTruncated
        body:SetText(string.rep("Проверьте положение окна. ", 12))
        body.GetStringHeight = function() return 48 end
        body.IsTruncated = function() return false end
        onboardingFrame:LayoutPage()
        assert(body:GetHeight() >= 48 and body:GetHeight() <= 52,
            "a fully rendered guide paragraph should use its measured height")
        body.IsTruncated = function(self) return self:GetHeight() > 0 end
        onboardingFrame:LayoutPage()
        assert(body:GetHeight() > 52, "a clipped guide paragraph still needs the conservative fallback")
        body.GetStringHeight, body.IsTruncated = measure, truncated
        body:SetText(text)
        onboardingFrame:LayoutPage()
    end
    local frameCount,height=#frames,onboardingFrame:GetHeight()
    for _=1,50 do onboardingFrame:LayoutPage();CheckGuideBounds() end
    assert(#frames==frameCount and onboardingFrame:GetHeight()==height,
        "guide visual refresh allocated frames or changed the stable layout")

    for _, page in ipairs({3, 4}) do
        onboardingFrame:SetPage(page)
        onboardingFrame.helpButton.scripts.OnClick()
        CheckGuideBounds()
        onboardingFrame.helpButton.scripts.OnClick()
        CheckGuideBounds()
    end
    do
        local dictionary, oldLocale = {}, GetLocale
        for key,value in pairs(addon.L) do dictionary[key]=value end
        local oldMethod, oldCheckpoint=addon:GetOnboardingSetupMethod(),addon:GetPlacementCheckpoint()
        local oldMetrics,oldPreview=addon.Viewport.GetMetrics,addon.Viewport.GetManualPreviewMetrics
        addon.Viewport.GetMetrics=function() return {isSpanned=true,physicalWidth=4000,physicalHeight=2560,
            gameWidth=2560,gameHeight=1440,gameLeft=1440,gameRight=4000,gameBottom=0,gameTop=1440} end
        addon.Viewport.GetManualPreviewMetrics=function() return {physicalWidth=4000,physicalHeight=2560} end
        for _,locale in ipairs({"enUS","deDE","esES","esMX","frFR","itIT","ptBR","ruRU","koKR","zhCN","zhTW"}) do
            for key in pairs(addon.L) do addon.L[key]=nil end
            for key,value in pairs(dictionary) do addon.L[key]=value end
            GetLocale=function() return locale end
            assert(loadfile("Locales/"..locale..".lua"))("Offhand",addon)
            addon:SetOnboardingSetupMethod("MANUAL")
            addon.SetupPlacement:Reset()
            onboardingFrame:SetPage(4)
            CheckGuideBounds()
            assert(onboardingFrame.actionButton.uiPrimary and not onboardingFrame.nextButton.enabled)
            assert(onboardingFrame.pageBody:GetText():find(addon.L.ONBOARD_SPAN_ACK,1,true))
            onboardingFrame.actionButton.scripts.OnClick()
            CheckGuideBounds()
            assert(onboardingFrame.pageBody:GetText():find(
                addon:GetReloadUIFunction() and addon.L.ONBOARD_RELOAD_UI or "/reload",1,true))
            assert(onboardingFrame.actionButton:IsShown() == (addon:GetReloadUIFunction() ~= nil),
                "manual reload guidance must not show a nonfunctional action button")
            assert(addon.SetupPlacement:RequestReload())
            assert(loadfile("Core/SetupPlacement.lua"))("Offhand",addon)
            onboardingFrame:SetPage(4)
            CheckGuideBounds()
            assert(onboardingFrame.nextButton.uiPrimary and onboardingFrame.nextButton.enabled,
                "review action was not highlighted after reload for "..locale)
            assert(onboardingFrame.pageBody:GetText():find(addon.L.ONBOARD_CONFIRM_PLACEMENT,1,true))
            addon:SetOnboardingSetupMethod("COMPANION")
            addon.SetupPlacement:Reset()
            assert(addon.SetupPlacement:AcknowledgeSpan() and addon.SetupPlacement:RequestReload())
            assert(loadfile("Core/SetupPlacement.lua"))("Offhand",addon)
            onboardingFrame:SetPage(4)
            CheckGuideBounds()
            assert(onboardingFrame.placementPhase==1 and not onboardingFrame.nextButton.enabled
                and onboardingFrame.pageBody:GetText():find(addon.L.ONBOARD_RELOAD_COMPLETE_PLACE,1,true),
                "localized span recovery must acknowledge the completed reload: "..locale)
            addon:SetOnboardingSetupMethod("MANUAL")
            wizardFrame:SetStep(5)
            local card=wizardFrame.pages[5]
            local top=-select(5,card:GetPoint(1))
            local validationTop=wizardFrame:GetHeight()-wizardFrame.validationStatus.points.BOTTOMLEFT.y
                -wizardFrame.validationStatus:GetHeight()
            assert(top+card:GetHeight()+12<=validationTop,"localized wizard caption overlaps content: "..locale)
        end
        for key in pairs(addon.L) do addon.L[key]=nil end
        for key,value in pairs(dictionary) do addon.L[key]=value end
        GetLocale=oldLocale
        OffhandDB.onboarding.setupMethod=oldMethod
        addon.Viewport.GetMetrics,addon.Viewport.GetManualPreviewMetrics=oldMetrics,oldPreview
        addon:SetPlacementCheckpoint(oldCheckpoint)
        assert(loadfile("Core/SetupPlacement.lua"))("Offhand",addon)
        wizardFrame:SetStep(5)
    end
    onboardingFrame:SetPage(2)
    onboardingFrame:SetStatusText(string.rep("Expanded setup status ", 60))
    CheckGuideBounds()
    assert(onboardingFrame:GetHeight() > 430, "long setup status must expand rather than overlap the content")
    onboardingFrame:SetPage(5)
    assert(onboardingFrame.actionButton.points.BOTTOM.x == 0,
        "a single action must be recentered after the three-method page")
    onboardingFrame:SetPage(1)
end
local originalStaticPopupShow = StaticPopup_Show
local originalGuidePopup, guidePopupCalls = addon.ShowPopup, 0
addon.ShowPopup = function(self, ...)
    guidePopupCalls = guidePopupCalls + 1
    return originalGuidePopup(self, ...)
end
local downloadDialog = { SetFrameStrata = function(self, strata) self.strata = strata end }
StaticPopup_Show = function(key)
    assert(key == "OFFHAND_POWERTOYS_LINK", "the primary Windows path must open the PowerToys dialog")
    return downloadDialog
end
onboardingFrame:SetPage(2)
assert(onboardingFrame.actionButton:GetText() == addon.L["ONBOARD_USE_COMPANION"],
    "Companion must be the first placement choice")
onboardingFrame.secondaryActionButton.scripts.OnClick()
assert(onboardingFrame:IsShown() and onboardingFrame.methodDetails == "FANCYZONES"
        and not onboardingFrame.nextButton:IsShown() and guidePopupCalls == 0,
    "choosing FancyZones must show Already installed / Get, without opening a download")
assert(onboardingFrame.pageBody:GetText():find(onboardingFrame.actionButton:GetText(), 1, true)
        and onboardingFrame.pageBody:GetText():find(addon.L["ONBOARD_GET_POWERTOYS"], 1, true),
    "FancyZones instructions must name the installed and PowerToys download buttons")
onboardingFrame.secondaryActionButton.scripts.OnClick()
downloadDialog = addon._gamepadSafePopup or downloadDialog
assert(downloadDialog.popupKey == "OFFHAND_POWERTOYS_LINK", "setup must use the owned download card")
assert(not onboardingFrame:IsShown() and downloadDialog.strata == "TOOLTIP",
    "download dialog must temporarily replace the onboarding guide")
assert(addon:GetOnboardingSetupMethod() == "FANCYZONES",
    "choosing FancyZones must persist the setup method across reload")
StaticPopupDialogs["OFFHAND_POWERTOYS_LINK"].OnHide()
assert(onboardingFrame:IsShown() and onboardingFrame.page == 2,
    "closing the download dialog must return to onboarding step 2")
assert(onboardingFrame.methodDetails == "FANCYZONES",
    "returning from a download must retain the selected software handoff")
onboardingFrame.actionButton.scripts.OnClick()
assert(onboardingFrame.page == 3, "already-installed FancyZones must continue without downloading again")
assert(guidePopupCalls == 1)
onboardingFrame.backButton.scripts.OnClick()

onboardingFrame.actionButton.scripts.OnClick()
assert(onboardingFrame:IsShown() and onboardingFrame.methodDetails == "COMPANION" and guidePopupCalls == 1,
    "choosing Companion must not automatically open its download")
assert(onboardingFrame.pageBody:GetText():find(addon.L["ONBOARD_GET_COMPANION"], 1, true),
    "Companion instructions must name its own download button")
onboardingFrame.secondaryActionButton.scripts.OnClick()
assert(addon:GetOnboardingSetupMethod() == "COMPANION",
    "choosing Companion must persist the setup method across reload")
local companionDialog = assert(addon.CompanionDownloadDialog,
    "Companion Get button must open the multi-platform Companion download dialog")
assert(companionDialog:IsShown() and #companionDialog.platformButtons == 2
    and companionDialog.link:GetText() == addon.companionStoreUrl,
    "Companion download dialog must offer Windows Store first")
companionDialog.platformButtons[2].scripts.OnClick()
assert(companionDialog.link:GetText() == "https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/main/Companion/Linux#install",
    "Companion download dialog must switch to Linux GitHub URL when clicked")
companionDialog.closeBtn.scripts.OnClick()
assert(not companionDialog:IsShown() and onboardingFrame:IsShown() and onboardingFrame.page == 2,
    "closing Companion download dialog must return to onboarding step 2")
onboardingFrame.backButton.scripts.OnClick()
assert(onboardingFrame.page == 2 and not onboardingFrame.methodDetails,
    "Back from the software handoff must allow another method")
onboardingFrame.tertiaryActionButton.scripts.OnClick()
assert(onboardingFrame.page == 3 and addon:GetOnboardingSetupMethod() == "MANUAL",
    "manual placement needs no software installation handoff")
onboardingFrame.backButton.scripts.OnClick()
onboardingFrame.actionButton.scripts.OnClick()
onboardingFrame.actionButton.scripts.OnClick()
assert(onboardingFrame.page == 3 and addon:GetOnboardingSetupMethod() == "COMPANION",
    "already-installed Companion must continue without opening a download")
assert(guidePopupCalls == 1, "only explicit Get actions may open software downloads")
addon.ShowPopup = originalGuidePopup
StaticPopup_Show = originalStaticPopupShow

local reloadCount = 0
ReloadUI = function() reloadCount = reloadCount + 1 end
onboardingFrame:SetPage(4)
assert(not onboardingFrame.nextButton.enabled and onboardingFrame.actionButton.uiPrimary,
    "placement must start with a highlighted window-position acknowledgement")
onboardingFrame.actionButton.scripts.OnClick()
assert(reloadCount==1 and addon.SetupPlacement:GetStage()=="RELOAD" and not onboardingFrame.nextButton.enabled)
assert(addon.SetupPlacement:GetStage()=="RELOAD", "requesting Reload UI counted as a completed reload")
assert(reloadCount == 1 and OffhandDB.onboarding.resumeStep == 4,
    "step 4 Reload UI must persist its resume point before reloading")
OffhandDB.onboarding.welcomeDismissed = true
assert(addon:GetOnboardingResumeStep() == 4 and addon:IsWelcomeDismissed(),
    "a pending Step 4 resume must remain discoverable for users who dismissed the older welcome")
addon.Onboarding:Open()
assert(onboardingFrame.page == 4 and OffhandDB.onboarding.resumeStep == 4,
    "unfinished onboarding must retain step 4 across subsequent reloads")
do
    local previousStyle = addon.IsGamepadUIEnabled
    addon.IsGamepadUIEnabled = function() return true end
    local previousForever, previousUI, previousMetrics = addon.isForever, C_UI, addon.Viewport.GetMetrics
    local protectedReloadCalls = 0
    addon.isForever = true
    C_UI = { Reload = function() protectedReloadCalls = protectedReloadCalls + 1 end }
    addon.Viewport.GetMetrics = function() return {
        isSpanned=true, companionTopology=true, topologyStatus="READY", companionVersionStatus="MATCH",
        physicalWidth=4000,physicalHeight=2560,gameWidth=2560,gameHeight=1440,
        gameLeft=1440,gameRight=4000,gameBottom=0,gameTop=1440,
    } end
    addon.SetupPlacement:Reset()
    onboardingFrame:SetPage(4)
    onboardingFrame.actionButton.scripts.OnClick()
    local stage, signature = addon.SetupPlacement:GetStage()
    assert(stage == "RELOAD" and protectedReloadCalls == 0
        and not onboardingFrame.actionButton:IsShown() and not onboardingFrame.nextButton.enabled
        and onboardingFrame.pageBody:GetText():find(addon.L.SETUP_MANUAL_RELOAD, 1, true)
        and onboardingFrame.tertiaryActionButton:IsShown()
        and addon:GetOnboardingResumeStep() == 4,
        "Forever must save its manual reload handoff without invoking either reload API")
    assert(not addon.SetupPlacement:Confirm(signature),
        "preparing manual reload must not unlock placement in the current UI session")
    onboardingFrame:RefreshPlacementState()
    assert(not onboardingFrame.nextButton.enabled and protectedReloadCalls == 0)
    assert(loadfile("Core/SetupPlacement.lua"))("Offhand",addon)
    onboardingFrame:SetPage(4)
    assert(addon.SetupPlacement:GetStage() == "CONFIRM" and onboardingFrame.nextButton.enabled,
        "a modeled real UI reload must unlock the saved placement review")
    addon.isForever, C_UI, addon.Viewport.GetMetrics = previousForever, previousUI, previousMetrics
    addon.IsGamepadUIEnabled = previousStyle
end

-- Reproduce a real reload without an applied Companion span. Reload remains
-- complete, but the next task must be placement, never a repeated reload loop.
do
    local oldMetrics, oldMethod = addon.Viewport.GetMetrics, addon:GetOnboardingSetupMethod()
    local oldCheckpoint, oldUI, oldStyle = addon:GetPlacementCheckpoint(), C_UI, addon.IsGamepadUIEnabled
    local reloads, matched = 0, false
    C_UI = {Reload=function() reloads=reloads+1 end}
    addon.IsGamepadUIEnabled=function() return false end
    addon:SetOnboardingSetupMethod("COMPANION")
    addon.Viewport.GetMetrics=function() return {
        physicalWidth=4000,physicalHeight=2560,screenWidth=1200,screenHeight=768,
        topologyStatus=matched and "READY" or "MISMATCH",companionTopology=matched,
        companionVersionStatus="MATCH",isSpanned=matched,
        gameLeft=1440,gameRight=4000,gameBottom=0,gameTop=1440,gameWidth=2560,
    } end
    addon.SetupPlacement:Reset()
    assert(addon.SetupPlacement:AcknowledgeSpan() and addon.SetupPlacement:RequestReload())
    assert(loadfile("Core/SetupPlacement.lua"))("Offhand",addon)
    local checkpoint=addon:GetPlacementCheckpoint()
    onboardingFrame:SetPage(4)
    assert(addon.SetupPlacement:GetStage()=="CONFIRM" and addon:GetPlacementCheckpoint()==checkpoint,
        "an unsuccessful span must not erase the fact that the UI actually reloaded")
    assert(onboardingFrame.placementPhase==1 and onboardingFrame.modeIllustration.kind=="POSITION"
        and onboardingFrame.actionButton:GetText() == addon.L.ONBOARD_RELOAD_UI
        and onboardingFrame.pageBody:GetText():find(addon.L.ONBOARD_RELOAD_COMPLETE_PLACE,1,true)
        and not onboardingFrame.nextButton.enabled,
        "an unspanned post-reload window must show placement instructions and lock confirmation")
    do
        local wrath, build, realm = addon.isLegacyWrath, addon.clientBuild, C_Realm
        local plan, first, second = OffhandCompanionTopology, OffhandCoAWindow, OffhandCoAWindowConfirm
        local oldStatus = addon.Viewport.wrathWindowStatus
        addon.isLegacyWrath, addon.clientBuild, C_Realm = true, "12340", nil
        OffhandCompanionTopology = {schema=1, mode="DUAL_DISPLAY", generatedAt="test-layout",
            physicalWidth=3840, physicalHeight=2160, game={x=0,y=0,width=1920,height=1080},
            workspace={x=1920,y=0,width=1920,height=1080}}
        OffhandCoAWindow, OffhandCoAWindowConfirm = nil, nil
        assert(select(2, addon.Viewport:GetCompanionTopology(1920, 1080, 1024, 768)) == "MISMATCH")
        local function checkHint(key)
            addon.Viewport:CheckWrathWindow()
            onboardingFrame:RefreshPlacementState()
            assert(onboardingFrame.statusText:GetText() == addon.L[key], key)
            assert(onboardingFrame.page == 4 and not onboardingFrame.nextButton.enabled)
        end
        checkHint("ONBOARD_STATUS_WRATH_WINDOW_MISSING")
        C_Realm = {} -- Ascension receives the ordinary mismatch message.
        checkHint("ONBOARD_STATUS_TOPOLOGY_MISMATCH")
        C_Realm = nil
        OffhandCoAWindow = {token="window",layout="test-layout",width=3840,height=2160,serial=1}
        OffhandCoAWindowConfirm = OffhandCoAWindow -- Same serial read twice on reload.
        checkHint("ONBOARD_STATUS_TOPOLOGY_MISMATCH")
        addon.isLegacyWrath, addon.clientBuild, C_Realm = wrath, build, realm
        OffhandCompanionTopology, OffhandCoAWindow, OffhandCoAWindowConfirm = plan, first, second
        addon.Viewport.wrathWindowStatus = oldStatus
        onboardingFrame:RefreshPlacementState()
    end
    onboardingFrame.nextButton.scripts.OnClick()
    assert(onboardingFrame.page==4 and reloads==0,"a stale confirmation bypassed missing span")
    assert(onboardingFrame.actionButton.enabled, "the reload action must be available while exact topology is unavailable")
    matched=true
    addon.SetupPlacement:Reset()
    onboardingFrame:RefreshPlacementState()
    assert(onboardingFrame.actionButton.enabled)
    onboardingFrame.actionButton.scripts.OnClick()
    assert(reloads==1 and addon.SetupPlacement:GetStage()=="RELOAD" and not onboardingFrame.nextButton.enabled,
        "a reload request after spanning must still wait for a new UI session")
    assert(loadfile("Core/SetupPlacement.lua"))("Offhand",addon)
    onboardingFrame:SetPage(4)
    assert(onboardingFrame.placementPhase==3 and onboardingFrame.nextButton.enabled
        and not onboardingFrame.actionButton:IsShown(),"valid placement must unlock after the actual reload")
    matched=false
    onboardingFrame:RefreshPlacementState()
    assert(not onboardingFrame.nextButton.enabled and onboardingFrame.placementPhase==1,
        "losing the valid span must lock confirmation and restore placement guidance")
    addon.Viewport.GetMetrics, C_UI, addon.IsGamepadUIEnabled=oldMetrics,oldUI,oldStyle
    addon:SetOnboardingSetupMethod(oldMethod)
    addon:SetPlacementCheckpoint(oldCheckpoint)
    assert(loadfile("Core/SetupPlacement.lua"))("Offhand",addon)
end

local function PreparePlacementReview()
    onboardingFrame:SetPage(4)
    if addon.SetupPlacement:GetStage()=="SPAN" then onboardingFrame.actionButton.scripts.OnClick() end
    if addon.SetupPlacement:GetStage()=="RELOAD" then
        if addon:GetOnboardingSetupMethod() ~= "COMPANION" then onboardingFrame.actionButton.scripts.OnClick() end
        -- A fresh module models a new UI session; merely calling ReloadUI above
        -- intentionally leaves the checkpoint locked in the old session.
        assert(loadfile("Core/SetupPlacement.lua"))("Offhand", addon)
    end
    onboardingFrame:SetPage(4)
    local stage=addon.SetupPlacement:GetStage()
    assert(stage=="CONFIRM" or stage=="READY", "placement fixture did not perform a modeled reload")
end

-- Manual spanning and intentional single-ultrawide layouts are first-class
-- paths, but WoW cannot expose physical display boundaries. They must require
-- explicit acknowledgement rather than claim automatic span detection.
addon.Viewport.GetMetrics = function()
    return {
        companionTopology = false, topologyStatus = "ABSENT", isSpanned = true,
        gameLeft = 1440, gameRight = 4000, gameBottom = 0, gameTop = 1440,
        gameWidth = 2560, physicalWidth = 4000, physicalHeight = 2560,
        screenWidth = 1200, screenHeight = 768,
        gamePixelLeft = 1440, gamePixelBottom = 0,
        gamePixelWidth = 2560, gamePixelHeight = 1440,
        workspacePixelLeft = 0, workspacePixelBottom = 0,
        workspacePixelWidth = 1440, workspacePixelHeight = 2560,
    }
end
assert(addon:SetOnboardingSetupMethod("MANUAL") == true,
    "manual setup method must be accepted")
onboardingFrame:SetPage(4)
local manualPopup
local originalManualShowPopup = addon.ShowPopup
addon.ShowPopup = function(_, key, text, _, callback)
    local frame = {
        SetFrameStrata = function(self, strata) self.strata = strata end,
        Raise = function(self) self.raised = true end,
    }
    manualPopup = { key = key, text = text, callback = callback, frame = frame }
    return frame
end
PreparePlacementReview()
onboardingFrame.nextButton.scripts.OnClick()
assert(onboardingFrame.page == 4 and manualPopup
        and manualPopup.key == "OFFHAND_CONFIRM_MANUAL_LAYOUT",
    "manual geometry must wait for explicit acknowledgement at onboarding step 4")
assert(manualPopup.frame.strata == "TOOLTIP" and manualPopup.frame.raised,
    "the manual-layout confirmation must be raised above the onboarding window")
do
    -- Modal acceptance must recheck live state, not trust the opening snapshot.
    local checkpoint=addon:GetPlacementCheckpoint()
    addon._displayGeometryTransitionActive=true
    StaticPopupDialogs[manualPopup.key].OnAccept(nil,manualPopup.callback)
    assert(onboardingFrame.page==4 and addon:GetPlacementCheckpoint()==checkpoint)
    addon._displayGeometryTransitionActive=nil
    onboardingFrame:SetPage(4)
    onboardingFrame.nextButton.scripts.OnClick()
    local stale=manualPopup.callback
    onboardingFrame:SetPage(3)
    onboardingFrame:SetPage(4)
    stale()
    assert(onboardingFrame.page==4 and addon:GetPlacementCheckpoint()==checkpoint,
        "a modal from a previous page visit confirmed placement")
    onboardingFrame.nextButton.scripts.OnClick()
    local metrics=addon.Viewport.GetMetrics
    addon.Viewport.GetMetrics=function()
        local m=metrics();m.physicalWidth=m.physicalWidth+100;return m
    end
    StaticPopupDialogs[manualPopup.key].OnAccept(nil,manualPopup.callback)
    assert(onboardingFrame.page==4 and addon:GetPlacementCheckpoint()==checkpoint,
        "resizing while the modal was open accepted the old preview")
    addon.Viewport.GetMetrics=metrics
    onboardingFrame:SetPage(4)
    onboardingFrame.nextButton.scripts.OnClick()
    local combat=InCombatLockdown
    InCombatLockdown=function() return true end
    StaticPopupDialogs[manualPopup.key].OnAccept(nil,manualPopup.callback)
    assert(onboardingFrame.page==4 and addon:GetPlacementCheckpoint()==checkpoint
        and not onboardingFrame.nextButton.enabled,
        "combat accepted a placement review or left confirmation enabled")
    InCombatLockdown=combat
    onboardingFrame:SetPage(4)
    onboardingFrame.nextButton.scripts.OnClick()
end
StaticPopupDialogs[manualPopup.key].OnAccept(nil, manualPopup.callback)
assert(onboardingFrame.page == 6,
    "confirmed manual geometry must advance directly to the calibration handoff")

assert(addon:SetOnboardingSetupMethod("FANCYZONES") == true,
    "FancyZones setup method must be accepted")
onboardingFrame:SetPage(4)
manualPopup = nil
PreparePlacementReview()
onboardingFrame.nextButton.scripts.OnClick()
assert(onboardingFrame.page == 4 and manualPopup
        and manualPopup.key == "OFFHAND_CONFIRM_MANUAL_LAYOUT",
    "FancyZones must use the same explicit remembered-canvas confirmation as manual placement")

addon.Viewport.GetMetrics = function()
    return {
        companionTopology = false, topologyStatus = "ABSENT", isSpanned = false,
        physicalWidth = 2560, physicalHeight = 1440,
        screenWidth = 1365, screenHeight = 768,
        gamePixelLeft = 0, gamePixelBottom = 0,
        gamePixelWidth = 2560, gamePixelHeight = 1440,
        workspacePixelLeft = 0, workspacePixelBottom = 0,
        workspacePixelWidth = 922, workspacePixelHeight = 1440,
    }
end
onboardingFrame:SetPage(4)
manualPopup = nil
PreparePlacementReview()
onboardingFrame.nextButton.scripts.OnClick()
assert(onboardingFrame.page == 4 and manualPopup
        and manualPopup.key == "OFFHAND_CONFIRM_MANUAL_LAYOUT",
    "an unverified single-screen canvas must require the same deliberate manual-layout acknowledgement")
assert(onboardingFrame.page == 4,
    "cancelling manual layout acknowledgement must remain on onboarding step 4")

addon.Viewport.GetMetrics = function()
    return {
        companionTopology = false, topologyStatus = "MISMATCH", isSpanned = true,
        physicalWidth = 4000, physicalHeight = 2560,
        screenWidth = 1200, screenHeight = 768,
        gamePixelLeft = 1440, gamePixelBottom = 0,
        gamePixelWidth = 2560, gamePixelHeight = 1440,
        workspacePixelLeft = 0, workspacePixelBottom = 0,
        workspacePixelWidth = 1440, workspacePixelHeight = 2560,
    }
end
manualPopup = nil
PreparePlacementReview()
onboardingFrame.nextButton.scripts.OnClick()
assert(onboardingFrame.page == 4 and manualPopup
        and manualPopup.key == "OFFHAND_CONFIRM_MANUAL_LAYOUT",
    "manual setup must be able to relinquish stale generated Companion topology explicitly")

addon:SetOnboardingSetupMethod("COMPANION")
addon.Viewport.GetMetrics = function()
    return { companionTopology = false, topologyStatus = "ABSENT", isSpanned = true }
end
onboardingFrame.nextButton.scripts.OnClick()
assert(onboardingFrame.page == 4 and not onboardingFrame.nextButton.enabled,
    "Companion setup must wait for generated topology to load after a span")

addon._displayGeometryTransitionActive = true
onboardingFrame.nextButton.scripts.OnClick()
assert(onboardingFrame.page == 4 and onboardingFrame.statusText:GetText():find(
        addon.L["ONBOARD_STATUS_GEOMETRY_SETTLING"], 1, true),
    "onboarding must not validate geometry while the display is still settling")
addon._displayGeometryTransitionActive = nil

addon.Viewport.GetMetrics = function()
    return {
        companionTopology = true, isSpanned = true, topologyStatus = "MATCH",
        companionVersionStatus = "MATCH", gameLeft = 1440, gameRight = 4000,
        gameBottom = 0, gameTop = 1440, gameWidth = 2560,
    }
end
addon.ShowPopup = originalManualShowPopup
StaticPopup_Show = originalStaticPopupShow
addon.isForever = true
onboardingFrame:SetPage(5)
assert(onboardingFrame.page == 6 and not onboardingFrame.actionButton:IsShown()
        and onboardingFrame.stepText:GetText() == string.format(addon.L["ONBOARD_PROGRESS"], 5, 5),
    "legacy preview progress must lead to task 5 of 5, not a disabled action")
addon.isForever = false
local originalHasBlizzardEditMode = addon.HasBlizzardEditMode
addon.HasBlizzardEditMode = function() return true end
onboardingFrame:SetPage(5)
assert(onboardingFrame.pageBody:GetText() == string.format(addon.L["ONBOARD_CALIBRATE_TASK_EDITMODE"], "|cffffd100" .. onboardingFrame.nextButton:GetText() .. "|r") .. "\n\n" .. addon.L.SETUP_FIRST_PANEL,
    "non-Forever clients with Edit Mode must receive client-neutral HUD guidance")
onboardingFrame:SetPage(6)
assert(onboardingFrame.pageBody:GetText() == string.format(addon.L["ONBOARD_CALIBRATE_TASK_EDITMODE"], "|cffffd100" .. onboardingFrame.nextButton:GetText() .. "|r") .. "\n\n" .. addon.L.SETUP_FIRST_PANEL,
    "Edit Mode completion guidance must not be restricted to Retail by name")
addon.HasBlizzardEditMode = function() return false end
onboardingFrame:SetPage(5)
assert(onboardingFrame.pageTitle:GetText() == addon.L["ONBOARD_CALIBRATE_TASK_TITLE"]
        and onboardingFrame.pageBody:GetText() == string.format(addon.L["ONBOARD_CALIBRATE_TASK_CLASSIC"], "|cffffd100" .. onboardingFrame.nextButton:GetText() .. "|r") .. "\n\n" .. addon.L.SETUP_FIRST_PANEL
        and not onboardingFrame.actionButton:IsShown(),
    "Classic-family clients without Edit Mode must receive non-Retail preparation guidance")
onboardingFrame:SetPage(6)
assert(onboardingFrame.pageBody:GetText() == string.format(addon.L["ONBOARD_CALIBRATE_TASK_CLASSIC"], "|cffffd100" .. onboardingFrame.nextButton:GetText() .. "|r") .. "\n\n" .. addon.L.SETUP_FIRST_PANEL,
    "Classic-family completion guidance must describe the four-step wizard")
addon.HasBlizzardEditMode = originalHasBlizzardEditMode
onboardingFrame:SetPage(1)
local previousQuickOpen = addon.Wizard.UseConfirmedCompanionLayout
local quickChoices = {}
addon.Wizard.UseConfirmedCompanionLayout = function(_, adjust)
    quickChoices[#quickChoices+1] = adjust and "adjust" or "use"
    addon.Onboarding:Close()
end
onboardingFrame.nextButton.scripts.OnClick()
onboardingFrame.actionButton.scripts.OnClick() -- choose Companion
onboardingFrame.actionButton.scripts.OnClick() -- Already installed
onboardingFrame.nextButton.scripts.OnClick() -- Windowed -> placement
addon.SetupPlacement:Reset()
onboardingFrame:RefreshPlacementState()
local beforeQuickReload = reloadCount
assert(onboardingFrame.actionButton:GetText() == addon.L.ONBOARD_RELOAD_UI)
onboardingFrame.actionButton.scripts.OnClick()
assert(reloadCount == beforeQuickReload + 1 and addon:GetOnboardingResumeStep() == 4)
assert(not onboardingFrame.nextButton.enabled and #quickChoices == 0)
assert(loadfile("Core/SetupPlacement.lua"))("Offhand", addon)
onboardingFrame:SetPage(4)
assert(onboardingFrame.nextButton:GetText() == addon.L.QUICK_CONFIRM)
assert(onboardingFrame.secondaryActionButton:GetText() == addon.L.QUICK_ADJUST)
onboardingFrame.nextButton.scripts.OnClick()
assert(quickChoices[1] == "use" and addon.SetupPlacement:GetStage() == "READY")
addon.Wizard.UseConfirmedCompanionLayout = previousQuickOpen
assert(addon:IsWelcomeDismissed(),
    "onboarding must acknowledge the welcome only when handing off to calibration")

assert(OffhandDB.onboarding.resumeStep == 6 and not addon:IsSetupComplete(),
    "calibration handoff must retain incomplete setup rather than silently dismiss it")
addon.Onboarding:Close()
addon.Onboarding:Open()
assert(onboardingFrame.page == 6 and OffhandDB.onboarding.resumeStep == 6,
    "abandoned calibration must resume its handoff stage with saved values intact")
local resumeMetrics = addon.Viewport.GetMetrics
addon.Viewport.GetMetrics = function() return {isSpanned = false} end
addon.Onboarding:Open()
assert(onboardingFrame.page == 4, "a restored single-window session must recheck placement before calibration")
addon.Viewport.GetMetrics = resumeMetrics
for _, method in ipairs({"FANCYZONES", "COMPANION", "MANUAL"}) do
    addon:SetOnboardingSetupMethod(method)
    addon.SetupPlacement:Reset()
    for _, page in ipairs({3, 4}) do
        onboardingFrame:SetPage(page)
        local checkLabel = "|cffffd100" .. addon.L.DISPLAY_CHECK_TITLE .. "|r"
        local expectedBody = page == 3 and (addon.L.ONBOARD_MODE_READY_BODY .. "\n\n" ..
                string.format(addon.L.ONBOARD_CLARITY_TIMING, checkLabel))
            or (method == "FANCYZONES" and addon.L.ONBOARD_WINDOWS_DISPLAY_PLACEMENT .. "\n\n" or "") ..
                string.format(addon.L["ONBOARD_SPAN_" .. method], checkLabel,
                    "|cffffd100" .. addon.L[method == "COMPANION" and "ONBOARD_RELOAD_UI" or "ONBOARD_SPAN_ACK"] .. "|r")
        assert(onboardingFrame.pageBody:GetText() == expectedBody,
            "preparation must be one task and placement must describe only the selected method")
        onboardingFrame.helpButton.scripts.OnClick()
        local helpKey = "ONBOARD_PATH_" .. method .. "_" .. page
        assert(rawget(addon.L, helpKey) and onboardingFrame.pageBody:GetText():find(addon.L[helpKey], 1, true),
            "troubleshooting must reveal only the selected method's detailed instructions")
        onboardingFrame.helpButton.scripts.OnClick()
    end
    assert(onboardingFrame.tertiaryActionButton:IsShown()
        and onboardingFrame.tertiaryActionButton.points.BOTTOM.x == -202
        and onboardingFrame.actionButton.points.BOTTOM.x == 0
        and onboardingFrame.secondaryActionButton.points.BOTTOM.x == 202,
        "all methods should show the optional clarity check alongside the existing placement actions")
end
-- Migrate older welcome-dismissed/incomplete records without a resume marker.
OffhandDB.onboarding.resumeStep = nil
addon:SetOnboardingSetupMethod("COMPANION")
addon.Onboarding:Open()
assert(onboardingFrame.page == 4, "legacy incomplete acknowledgements must verify placement before calibration")
OffhandDB.onboarding.resumeStep = nil
OffhandDB.onboarding.setupMethod = nil
addon.Viewport.GetMetrics = function() return {isSpanned = false} end
addon.Onboarding:Open()
assert(onboardingFrame.page == 2, "a missing method must return to method selection")
addon.Viewport.GetMetrics = resumeMetrics
addon:SetOnboardingSetupMethod("COMPANION")
onboardingFrame:SetPage(6)
OffhandDB.onboarding.setupComplete = true
OffhandDB.onboarding.resumeStep = nil
addon.Onboarding:Open()
assert(onboardingFrame.page == 1 and not OffhandDB.onboarding.resumeStep,
    "completed users may inspect the guide without becoming incomplete again")
OffhandDB.onboarding.setupComplete = false
addon.Wizard.Open = originalWizardOpen
addon.Viewport.GetMetrics = originalGetMetrics
GetCVar = originalGuideCvar

-- ============================================================================
-- 5. Test Options Dialog 1-Click and Wizard Integration Buttons
-- ============================================================================
assert(loadfile("Core/WorkspaceProfiles.lua"))("Offhand", addon)
assert(loadfile("Core/WorkspaceRouting.lua"))("Offhand", addon)
assert(loadfile("UI/WorkspaceOptions.lua"))("Offhand", addon)
dofile("tests/support/core-bridges.lua").Load(addon, { "Bridges/ProcDoc/Data.lua", "Bridges/ProcDoc/Bridge.lua" })
local optPanel
do
    local original, edit, unit = addon.Mainhand, C_EditMode, UnitName
    addon.Mainhand = addon.Mainhand or {}
    function addon.Mainhand:GetOriginalLayoutBackup() return {name="Modern"} end
    function addon.Mainhand:GetOriginalLayoutExport() return "layout code","Modern" end
    C_EditMode={GetLayouts=function() end,SetActiveLayout=function() end}
    UnitName=function() return "Tester" end
    addon.L.HUD_BACKUP_SAVED="Saved %s %s %s"
    optPanel = addon.Options:CreateFloatingPanel()
    addon.Mainhand,C_EditMode,UnitName=original,edit,unit
end
optPanel:Show()
optPanel.displayCheckButton.scripts.OnClick()
assert(addon.DisplayCheck.frame:IsShown() and not addon.DisplayCheck.result,
    "the Display & HUD settings button must start a fresh test")
addon.DisplayCheck.frame.passButton.scripts.OnClick()
assert(addon.DisplayCheck.frame.finishButton:IsShown() and addon.DisplayCheck.frame.finishButton:GetText() == addon.L.BTN_CLOSE)
addon.DisplayCheck.frame.finishButton.scripts.OnClick()
assert(optPanel:IsShown() and not addon.DisplayCheck.frame:IsShown(), "finishing a check returns to the open settings")
optPanel:Hide()
optPanel.identifyDisplaysButton.scripts.OnClick()
assert(identifyCalls == 2, "settings must expose the same identification action")
assert(addon.fullVersion == "2.1.2-beta.18" and addon.releaseDisplay == "Beta 18",
    "addon metadata must expose the exact standardized pre-release build")
assert(addon.companionRelease == "beta.18",
    "addon metadata must retain the frozen Companion compatibility release")
assert(addon.companionVersion == "2.1.2"
        and addon.companionFullVersion == "2.1.2-beta.18"
        and addon.companionVersionDisplay == "v2.1.2 Beta 18",
    "addon metadata must expose the exact paired Companion build")
assert(optPanel.versionButton and optPanel.versionButton.scripts.OnEnter
        and optPanel.versionButton.scripts.OnLeave,
    "the settings header version must expose an exact-build hover tooltip")
assert(optPanel.header.versionText:GetText():find("v2.1.2 Beta 18", 1, true)
        and not optPanel.header.versionText:GetText():find("Companion", 1, true),
    "the settings header must identify the addon build; the paired Companion build belongs in its tooltip")
assert(optPanel.header.versionText:GetText():find("N4UX", 1, true),
    "the version row must credit the addon author")
assert(optPanel.header.taglineText:GetText() == "| " .. addon.L.ADDON_DESC
    and optPanel.header.taglineText.points.LEFT.rel == optPanel.header.titleText
    and optPanel.header.taglineText.points.LEFT.relPt == "RIGHT"
    and optPanel.header.versionText:GetHeight() == 16,
    "the tagline must share the title row, above one readable version row")
do
    local previous, shown = addon.ShowPopup
    addon.ShowPopup = function(_, key) shown = key end
    optPanel.websiteButton.scripts.OnClick()
    assert(shown == "OFFHAND_WEBSITE_LINK"
        and StaticPopupDialogs[shown].gamepadEditBoxText() == "https://offhandwow.com/")
    optPanel.discordButton.scripts.OnClick()
    assert(shown == "OFFHAND_DISCORD_LINK"
        and StaticPopupDialogs[shown].gamepadEditBoxText() == "https://discord.gg/J2P3SM6pAY")
    addon.ShowPopup = previous
end
assert(optPanel.versionButton.offhandTooltipText:find("v2.1.2-beta.18", 1, true)
        and optPanel.versionButton.offhandTooltipText:find("v2.1.2 Beta 18", 1, true),
    "the version tooltip must distinguish addon and paired Companion builds")
addon.db.enabled = false
optPanel:Show()
assert(optPanel.enableCheck:GetChecked() == false,
    "Directly restored Options panel must sync the master checkbox from the live profile")
optPanel:Hide()
addon.db.enabled = true
optPanel:Show()
assert(optPanel.enableCheck:GetChecked() == true,
    "Restored Options panel must not retain a stale unchecked master state")
optPanel:Hide()
-- Check the real generated card rectangles, not hardcoded expected offsets.
for tabIndex = 1, 7 do
    local tab = optPanel["tab" .. tabIndex]
    local previousBottom = 0
    local cards = {}
    for _, card in ipairs(optPanel.cards) do
        if card.parent == tab and not card.offhandHidden then cards[#cards + 1] = card end
    end
    table.sort(cards, function(a, b) return select(5, a:GetPoint(1)) > select(5, b:GetPoint(1)) end)
    for _, card in ipairs(cards) do
        local top = -select(5, card:GetPoint(1))
        assert(top >= previousBottom, "Settings cards overlap on tab " .. tabIndex)
        previousBottom = top + card:GetHeight()
        assert(previousBottom <= tab:GetHeight(), "Scroll content must include every card")
    end
    assert(#cards > 0, "Each tab must contain cards")
end
assert(optPanel.autoWizardBtn ~= nil, "Options dashboard must have autoWizardBtn in top banner")
assert(#optPanel.tabButtons == 7 and optPanel.tabButtons[1].selected,
    "settings must open on display setup and expose every page")

optPanel.scrollFrame:SetHeight(400) -- anchored viewport height in the real client
optPanel.scrollFrame.scripts.OnMouseWheel(optPanel.scrollFrame, -10)
assert(optPanel.scrollFrame:GetVerticalScroll() == 400)
optPanel.tabButtons[2].scripts.OnClick()
assert(optPanel.scrollFrame:GetVerticalScroll() == 0 and optPanel.tabButtons[2].selected
        and not optPanel.tabButtons[1].selected,
    "a newly visited settings page must begin at its top")
optPanel.tabButtons[1].scripts.OnClick()
assert(optPanel.scrollFrame:GetVerticalScroll() == 400,
    "returning to a page must restore that page's session scroll position")
local lastSection = optPanel.sectionButtons[7]
assert(lastSection and lastSection:IsShown(), "Display must expose every section shortcut")
assert(-lastSection.points.TOPLEFT.y + lastSection:GetHeight() < optPanel:GetHeight() - 52,
    "section shortcuts must not overlap the fixed footer")
lastSection.scripts.OnClick()
assert(optPanel.scrollFrame:GetVerticalScroll() > 400,
    "section shortcuts must jump to their actual stacked card offset")
optPanel.tabButtons[4].scripts.OnClick()
assert(not lastSection:IsShown() and optPanel.sectionButtons[1]:IsShown(),
    "shorter pages must hide stale section shortcuts")
optPanel.tabButtons[1].scripts.OnClick()
addon.UIControls.SetScrollOffset(optPanel.scrollFrame, 0)
do
    local function Sections(tab)
        local cards = {}
        for _, card in ipairs(optPanel.cards) do
            if card.parent == tab and not card.offhandHidden then cards[#cards+1] = card end
        end
        table.sort(cards, function(a,b) return select(5,a:GetPoint(1)) > select(5,b:GetPoint(1)) end)
        return cards
    end
    local display, monitor, appearance = Sections(optPanel.tab1), Sections(optPanel.tab2), Sections(optPanel.tab3)
    local hud = Sections(optPanel.tab7)
    if addon.isForever or addon.isRetail then
        local card = hud[4]
        assert(card.sectionLabel == addon.L.LEADER_TOOLS)
        local move, reset
        for _, child in ipairs(card.children) do
            if child:GetText() == addon.L.GROUP_LOOT_MOVE then move = child end
            if child:GetText() == addon.L.GROUP_LOOT_RESET then reset = child end
        end
        local previous, register = addon.Mainhand, addon.API.RegisterGeometryCallback
        local x, y, cleared
        addon.Mainhand = {
            GetLeaderToolsPlacement = function() return {left=800, top=900, x=200, y=100} end,
            PlaceLeaderTools = function(_, left, top) x, y = left, top return true end,
            ResetLeaderTools = function() cleared = true end,
        }
        addon.API.RegisterGeometryCallback = function() end
        move.scripts.OnClick()
        local handle
        for _, frame in ipairs(frames) do
            if frame:GetText() == addon.L.LEADER_TOOLS .. "\n" .. addon.L.GROUP_LOOT_MOVER_DRAG then handle = frame end
        end
        assert(handle:IsShown() and handle:GetLeft() == 1000)
        handle.StartMoving = function(self) self.moving = true end
        handle.StopMovingOrSizing = function(self) self.moving = false end
        handle.GetTop = function() return 700 end
        handle.scripts.OnDragStart(handle)
        assert(handle.moving)
        handle.scripts.OnDragStop(handle)
        assert(x == 1000 and y == 700 and not handle:IsShown())
        move.scripts.OnClick()
        handle.scripts.OnEvent(handle, "PLAYER_REGEN_DISABLED")
        assert(not handle:IsShown())
        reset.scripts.OnClick()
        assert(cleared)
        addon.Mainhand, addon.API.RegisterGeometryCallback = previous, register
    end
    assert(#display == 7
        and display[1].sectionLabel == addon.L.CARD_LAYOUT_PRESETS
        and display[2].sectionLabel == addon.L.CARD_MANUAL_CANVAS
        and display[3].sectionLabel == addon.L.CARD_SCALE_ALIGNMENT
        and display[4].sectionLabel == addon.L.CARD_VIEWPORT_AR,
        "display setup and measurement must precede display adjustments")
    do
        local prevDetect = addon.Options.DetectTopology
        addon.Options.DetectTopology = function()
            return {exactTopology = true, companionTopology = true, canDetect = true, description = "Companion"}
        end
        addon.Options:RefreshPanel()
        local companionDisplay = Sections(optPanel.tab1)
        assert(#companionDisplay == 5
            and companionDisplay[1].sectionLabel == addon.L.CARD_LAYOUT_PRESETS
            and companionDisplay[2].sectionLabel == addon.L.CARD_SCALE_ALIGNMENT
            and not display[2]:IsShown() and not display[4]:IsShown(),
            "Companion Display tab must hide manual geometry cards while Companion is active")
        assert(not optPanel.sectionButtons[6]:IsShown() and optPanel.sectionButtons[5]:IsShown(),
            "Display section shortcuts must hide entries for Companion-disabled cards")
        addon.Options.DetectTopology = prevDetect
        addon.Options:RefreshPanel()
        display = Sections(optPanel.tab1)
        assert(#display == 7 and display[2]:IsShown() and display[4]:IsShown()
            and optPanel.sectionButtons[7]:IsShown(),
            "manual geometry cards and shortcuts must return outside Companion control")
    end
    assert(monitor[1].sectionLabel == addon.L.MAP_SETTINGS
        and monitor[2].sectionLabel == addon.L.CARD_PERSISTENCE
        and monitor[3].sectionLabel == addon.L[addon.isForever
            and "CARD_CHARACTER_WINDOW" or "CARD_WORKSPACE_WINDOW_CONTROL"],
        "map and everyday window controls must lead the Offhand page")
    do
        local nativeLabel = string.format(addon.L.ZONEMAP_DESTINATION, addon.L.ZONEMAP_NATIVE)
        local button
        for _, child in ipairs(monitor[1].children) do
            if child:GetText() == nativeLabel then button = child; break end
        end
        assert(button, "Zone Map destination must be discoverable in the map card")
        local savedMetrics = addon.Viewport.GetMetrics
        addon.Viewport.GetMetrics = function() return {primaryWorkspaceRegion="left", workspaceRegions={{id="left"},{id="right"}}} end
        button.scripts.OnClick()
        assert(addon.db.zoneMapDestination == true and button:GetText()
            == string.format(addon.L.ZONEMAP_DESTINATION, addon.L.ZONEMAP_DEFAULT))
        button.scripts.OnClick()
        assert(addon.db.zoneMapDestination == "@mainhand" and button:GetText()
            == string.format(addon.L.ZONEMAP_DESTINATION, addon.L.WORKSPACE_ROUTE_MAINHAND))
        button.scripts.OnClick()
        assert(addon.db.zoneMapDestination == "right")
        button.scripts.OnClick()
        assert(addon.db.zoneMapDestination == nil and button:GetText() == nativeLabel)
        addon.Viewport.GetMetrics = savedMetrics
    end
    if addon.isForever then
        assert(monitor[3]:GetHeight() == 100, "Forever must use a compact Character scale card")
        for _, child in ipairs(monitor[3].children) do
            assert(not child.Text or child.Text:GetText() ~= addon.L.LOCK_WORKSPACE_WINDOWS,
                "unsupported lock controls must not be created in Forever settings")
        end
    end
    assert(#monitor == 3 and hud[1].sectionLabel == addon.L.CARD_POPUPS_ALERTS
        and hud[2].sectionLabel == addon.L.CARD_WORLD_TEXT and hud[3].sectionLabel == addon.L.CARD_GROUP_LOOT,
        "HUD text, alerts and group tools must be accessible from the Game HUD page")
    local function ContainsCheckbox(card, label)
        for _, child in ipairs(card.children) do
            if child.Text and child.Text:GetText() == label then return child end
        end
        return false
    end
    local procDoc = ContainsCheckbox(hud[1], addon.L.PROCDOC_MAINHAND)
    local compactAlertsHeight = hud[1]:GetHeight()
    assert(ContainsCheckbox(hud[1], addon.L.REDIRECT_POPUPS) and procDoc and not procDoc:IsShown(),
        "the ProcDoc control must be hidden when its addon is absent")
    do
        local loaded, state = false, 2
        local oldUnitGUID = UnitGUID
        UnitGUID = function() return "Player-SettingsFixture" end
        C_AddOns.IsAddOnLoaded = function(name)
            return name == "ProcDoc" and loaded, name == "ProcDoc" and loaded
        end
        C_AddOns.GetAddOnEnableState = function(name, character)
            assert(name == "ProcDoc" and character == "Player-SettingsFixture",
                "visibility must use the current character's addon enable state")
            return state
        end
        optPanel.scripts.OnEvent(optPanel, "ADDON_LOADED", "ProcDoc")
        assert(not procDoc:IsShown(), "an enabled but unloaded addon must leave its option hidden")
        loaded = true
        optPanel.scripts.OnEvent(optPanel, "ADDON_LOADED", "ProcDoc")
        assert(procDoc:IsShown() and hud[1]:GetHeight() > compactAlertsHeight,
            "a loaded and enabled ProcDoc must expand Pop-ups & alerts")
        state = 0
        optPanel.scripts.OnEvent(optPanel, "ADDON_LOADED", "ProcDoc")
        assert(not procDoc:IsShown() and hud[1]:GetHeight() == compactAlertsHeight,
            "disabling ProcDoc must hide the control and remove its space even if still loaded")
        C_AddOns.IsAddOnLoaded, C_AddOns.GetAddOnEnableState, UnitGUID = nil, nil, oldUnitGUID
    end
    if addon.isForever then
        assert(hud[5].sectionLabel == addon.L.CARD_CONTROLLER_CONTROLS
            and ContainsCheckbox(hud[5], addon.L.SHOW_GAMEPAD_DRAG_HANDLES),
            "Forever's controller controls must have their own HUD shortcut")
    end
    assert(#appearance == 5 and appearance[1].sectionLabel == addon.L.CARD_THEMES
        and appearance[4].sectionLabel == addon.L.CARD_USER_MEDIA
        and appearance[5].sectionLabel == addon.L.WORKSPACE_THEMES_TITLE,
        "Appearance must lead with global controls and end with workspace overrides")
    local profiles = Sections(optPanel.tab4)
    assert(#profiles == 1 and profiles[1].sectionLabel == addon.L.PROFILES_LIST_TITLE,
        "Profiles tab must focus exclusively on account-wide Offhand profiles")
    local helpCards, workspaces = Sections(optPanel.tab5), Sections(optPanel.tab6)
    assert(#workspaces == 3 and workspaces[1].sectionLabel == addon.L.WORKSPACE_ROUTING_TITLE
        and workspaces[2].sectionLabel == addon.L.REGION_SCALE_TITLE
        and workspaces[3].sectionLabel == addon.L.WORKSPACE_PROFILES_TITLE,
        "Panel layout must contain panel opening rules, in-game window scale, and panel layouts")
    for tabIndex, cards in ipairs({display, monitor, appearance, profiles, helpCards, workspaces, hud}) do
        optPanel.tabButtons[tabIndex].scripts.OnClick()
        for index, card in ipairs(cards) do
            assert(optPanel.sectionButtons[index]:GetText() == card.sectionLabel,
                "section shortcuts must follow the displayed order on tab " .. tabIndex)
        end
    end
    local previousTop = 0
    for _, id in ipairs({1, 6, 2, 7, 3, 4, 5}) do
        local top = optPanel.tabButtons[id].points.TOPLEFT.y
        assert(top < previousTop, "sidebar must follow the display, window, HUD, customization and help workflow")
        previousTop = top
    end
    optPanel.tabButtons[3].scripts.OnClick()
    local themesCard = appearance[5]
    local compactHeight = themesCard:GetHeight()
    themesCard:SetHeight(compactHeight + 200)
    themesCard.onSizingChanged()
    assert(optPanel.scrollChild:GetHeight() == optPanel.tab3:GetHeight(),
        "the open Appearance page must expose its new scroll range immediately")
    optPanel.sectionButtons[5].scripts.OnClick()
    local expandedOffset = optPanel.scrollFrame:GetVerticalScroll()
    themesCard:SetHeight(compactHeight)
    themesCard.onSizingChanged()
    assert(optPanel.scrollChild:GetHeight() == optPanel.tab3:GetHeight()
        and optPanel.scrollFrame:GetVerticalScroll() < expandedOffset,
        "a compact workspace card must clamp scroll to the shorter page")
    local help = helpCards[1]
    assert(help.sectionLabel == addon.L.HELP_OVERVIEW_TITLE, "the setup overview must lead Help & Setup")
    local recoveryLink
    for _,child in ipairs(help.children) do
        if child.GetText and child:GetText() == addon.L.BTN_OPEN_RECOVERY then recoveryLink=child end
    end
    assert(recoveryLink, "setup help must link to the existing recovery section")
    recoveryLink.scripts.OnClick()
    local recoveryIndex=2
    if not addon.isLegacyWrath then
        local backup=helpCards[2]
        assert(backup.sectionLabel==addon.L.HUD_BACKUP_TITLE)
        local actions={}
        for _,child in ipairs(backup.children) do
            if child.GetText and child:GetText() then actions[child:GetText()]=child end
        end
        assert(actions[addon.L.HUD_BACKUP_EXPORT] and actions[addon.L.HUD_BACKUP_RESTORE] and actions[addon.L.HUD_BACKUP_HOW])
        recoveryIndex=3
    end
    assert(optPanel.tabButtons[5].selected and helpCards[recoveryIndex].sectionLabel == addon.L.CARD_RECOVERY
        and optPanel.scrollFrame:GetVerticalScroll() == -select(5,helpCards[recoveryIndex]:GetPoint(1)))
    -- In WoW child frames start shown, even when their page is hidden. Typing
    -- or clearing an edit box also fires OnTextChanged.
    local input, results = optPanel.settingsSearchBox, optPanel.settingsSearchResults
    local originalSetText, wasShown = input.SetText, optPanel.shown
    optPanel.shown = true
    function input:SetText(value)
        originalSetText(self, value)
        self.scripts.OnTextChanged(self)
    end
    for _, match in ipairs({{display[2], 1}, {hud[3], 7}, {monitor[2], 2}, {workspaces[1], 6},
        {hud[2], 7, "damage numbers"}, {hud[2], 7, "floating combat text"}, {hud[2], 7, "crit"}}) do
        local target, tab = match[1], match[2]
        target.shown = true
        input:SetText(match[3] or target.sectionLabel)
        assert(results:IsShown() and results.children[1].match and results.children[1].match.card == target
            and results.children[1].match.tab.id == tab, "settings search missed " .. input:GetText())
        input.scripts.OnEnterPressed(input)
        local offset = math.min(-select(5, target:GetPoint(1)),
            math.max(0, optPanel.scrollChild:GetHeight() - optPanel.scrollFrame:GetHeight()))
        assert(optPanel.tabButtons[tab].selected and not results:IsShown()
            and optPanel.scrollFrame:GetVerticalScroll() == offset,
            "Enter must open the matching page and reveal the requested section")
    end
    input.SetText, optPanel.shown = originalSetText, wasShown
    optPanel.tabButtons[1].scripts.OnClick()
    addon.UIControls.SetScrollOffset(optPanel.scrollFrame,0)
end
assert(optPanel.companionAppBtn ~= nil, "Options dashboard must expose its Companion App button")

-- An active Companion plan owns exact monitor geometry. The settings header
-- must summarize that plan without colliding with a redundant download button.
local panelGetMetrics = addon.Viewport.GetMetrics
addon.Viewport.GetMetrics = function()
    return {
        companionTopology = true, topologyMode = "DUAL_DISPLAY",
        physicalWidth = 4000, physicalHeight = 2560,
        gamePixelWidth = 2560, gamePixelHeight = 1440,
        gamePixelLeft = 1440, gamePixelBottom = 0,
        workspacePixelWidth = 1440, workspacePixelHeight = 2560,
        workspacePixelLeft = 0, workspacePixelBottom = 0,
        gameLeft = 1440, gameRight = 4000, gameBottom = 0, gameTop = 1440,
        workspaceLeft = 0, workspaceRight = 1440, workspaceBottom = 0, workspaceTop = 2560,
    }
end
addon.Options:RefreshPanel()
assert(optPanel.banner:GetText():find("Companion active: Game 2560x1440 | Workspace 1440x2560", 1, true),
    "Exact Companion status must use a concise game/workspace summary")
assert(optPanel.companionAppBtn:IsShown(),
    "Window Setup must remain available when Companion is actively supplying geometry")
local lockedSeamSlider
for _, frame in ipairs(frames) do
    if frame.title and frame.title.GetText and frame.title:GetText() == addon.L.SLIDER_SEAM_WIDTH
        and frame.btnPlus then lockedSeamSlider = frame; break end
end
assert(lockedSeamSlider and not lockedSeamSlider.enabled and not lockedSeamSlider.btnPlus.enabled
        and not lockedSeamSlider.editBox.enabled,
    "exact topology must lock the complete settings seam control, not just its rail")
assert(optPanel.banner.points["TOPRIGHT"].rel == -24
        and optPanel.banner.points["TOPLEFT"].rel == 218,
    "Exact Companion status must have a dedicated full-width row above setup actions")

addon.Viewport.GetMetrics = panelGetMetrics
addon.Options:RefreshPanel()
assert(lockedSeamSlider.enabled and lockedSeamSlider.btnPlus.enabled and lockedSeamSlider.editBox.enabled,
    "returning to manual geometry must re-enable the complete seam control")
assert(optPanel.companionAppBtn:IsShown(),
    "Window Setup must remain available when exact Companion geometry is absent")
assert(optPanel.banner.points["TOPRIGHT"].rel == -24,
    "Manual display status must retain the dedicated status row")

-- Test Window Overlap Prevention:
-- When Options is shown and Auto-Setup Wizard is clicked, Options must hide and Wizard must open
addon.Options:Open()
assert(optPanel:IsShown() == true, "Options panel must be shown")

assert(optPanel.autoWizardBtn:GetText() == addon.L["ONBOARD_CONTINUE_SETUP"])
optPanel.autoWizardBtn.scripts["OnClick"]()
assert(onboardingFrame:IsShown() and not optPanel:IsShown(),
    "unfinished users need a visible route back to setup, not standalone calibration")
addon.Onboarding:Close()
local previousSetupComplete = OffhandDB.onboarding.setupComplete
OffhandDB.onboarding.setupComplete = true
addon.Options:Open()
assert(optPanel.autoWizardBtn:GetText() == addon.L["BTN_AUTO_WIZARD"])
optPanel.autoWizardBtn.scripts["OnClick"]()
assert(optPanel:IsShown() == false, "Options panel must hide when Wizard opens from it")
assert(wizardFrame:IsShown() == true, "Wizard must be shown")
OffhandDB.onboarding.setupComplete = previousSetupComplete

-- When clicking Advanced Settings in Wizard, Wizard hides and Options panel reopens
addon.Wizard:Close()
addon.Options:Open()
assert(optPanel:IsShown() == true, "Options panel re-opened")
assert(wizardFrame:IsShown() == false, "Wizard hidden when Options opens")

-- Card 1_1 1-Click button
assert(optPanel.tab1 ~= nil, "Tab 1 must exist")
local card1_1 = optPanel.tab1
local foundAutoDetectBtn = false
local autoConfigMethod = addon:GetOnboardingSetupMethod()
assert(addon:SetOnboardingSetupMethod("MANUAL"))
for _, f in ipairs(frames) do
    if f.text == "1-Click Auto-Configure" then
        foundAutoDetectBtn = true
        addon.db.deckWidthRatio = 0.50
        f.scripts["OnClick"]()
        assert(math.abs(addon.db.deckWidthRatio - 0.36) < 0.001, "Card 1_1 1-Click button must auto-configure")
    end
end
assert(addon:SetOnboardingSetupMethod(autoConfigMethod))
assert(foundAutoDetectBtn, "Card 1_1 must contain 1-Click Auto-Configure button")

do
    local db, getMetrics = addon.db, addon.Viewport.GetMetrics
    addon.db = setmetatable({}, {__index=db})
    addon.Viewport.GetMetrics = function()
        local m = getMetrics(addon.Viewport)
        m.physicalWidth, m.physicalHeight = 2560, 1024
        m.companionTopology, m.manualCanvas, m.manualCanvasSize = false, true, "2560x1024"
        return m
    end
    for _, choice in ipairs({
        {"50/50 · " .. addon.L.WORKSPACE_SIDE_LEFT, "RIGHT", "LANDSCAPE_DUAL"},
        {"50/50 · " .. addon.L.WORKSPACE_SIDE_RIGHT, "LEFT", "LANDSCAPE_DUAL"},
        {addon.L.PRESET_STACK_BOTTOM, "BOTTOM", "STACKED_VERTICAL"},
        {addon.L.PRESET_STACK_TOP, "TOP", "STACKED_VERTICAL"},
    }) do
        local settings, wizard
        for _, f in ipairs(frames) do
            if f.labelText == choice[1] then settings = f end
            if f.text == choice[1] and f.scripts.OnClick then wizard = f end
        end
        assert(settings and wizard, "missing layout control: " .. choice[1])
        for _, button in ipairs({settings,wizard}) do
            addon.db.primaryPosition = nil
            button.scripts.OnClick()
            assert(addon.db.primaryPosition == choice[2] and addon.db.layoutPreset == choice[3])
            if button == settings then assert(settings.checked) else assert(wizard.selected) end
            addon.db.deckWidthRatio, addon.db.aspectRatioMode, addon.db.gameHeightRatio = 0.44, "FILL", 0.84
            local info = addon.Options:AutoConfigure(true,true)
            assert(info.manualLayout and addon.db.primaryPosition == choice[2] and addon.db.deckWidthRatio == 0.44
                and addon.db.gameHeightRatio == 0.84, "recalibration lost the selected split: " .. choice[1])
            addon.Options:ShowSeamGuide()
            local line = _G.OffhandSeamGuideLine
            local point = line.points.BOTTOMLEFT
            local horizontalSplit = choice[3] == "LANDSCAPE_DUAL"
            local farSide = choice[2] == "LEFT" or choice[2] == "BOTTOM"
            local length = horizontalSplit and UIParent:GetWidth() or UIParent:GetHeight()
            local expected = length * (farSide and 0.56 or 0.44) - 2
            assert(math.abs((horizontalSplit and point.x or point.y) - expected) < 0.01)
            addon.Options:HideSeamGuide()
        end
    end
    addon.Viewport.GetMetrics, addon.db = getMetrics, db
    addon.Options:RefreshPanel()
end

-- Recovery must preserve reachable panels on both monitors and skip protected UI.
local recoveryMetrics = { isSpanned = true, screenWidth = 4000, screenHeight = 2560,
    gameLeft = 1440, gameRight = 4000, gameBottom = 0, gameTop = 1440, deckWidth = 1440 }
local getMetrics = addon.Viewport.GetMetrics
addon.Viewport.GetMetrics = function() return recoveryMetrics end
addon.db.primaryPosition = "RIGHT"
local function RecoveryFrame(left, top, scale, protected, reject)
    return {
        IsShown = function() return true end,
        IsProtected = function() return protected end,
        GetEffectiveScale = function() return scale end,
        GetLeft = function() return left end, GetTop = function() return top end,
        GetWidth = function() return 200 end,
        ClearAllPoints = function() end,
        SetPoint = function(self, ...) if reject then error("rejected") end; self.moved = true end,
    }
end
local deck = RecoveryFrame(100, 2200, 1)
local game = RecoveryFrame(1800, 1000, 1)
local lost = RecoveryFrame(1000, 1200, 2) -- physically in the void after scale conversion
local secure = RecoveryFrame(2000, 2400, 1, true)
local rejected = RecoveryFrame(2000, 2400, 1, false, true)
UIPanelWindows = {}
for index, frame in ipairs({deck, game, lost, secure, rejected}) do
    local name = "RecoveryTest" .. index
    _G[name] = frame
    UIPanelWindows[name] = {}
end
assert(addon:GatherOffScreenUI() == 1, "Only successfully moved, off-screen panels may count")
assert(lost.moved and not deck.moved and not game.moved and not secure.moved)
do
    local loadCheck = C_AddOns.IsAddOnLoaded
    local getChildren = UIParent.GetChildren
    local previousChat, previousDock = ChatFrame1, GeneralDockManager
    ChatFrame1, GeneralDockManager = RecoveryFrame(2000, 2400, 1), RecoveryFrame(1900, 2400, 1)
    ChatFrame1.GetName = function() return "ChatFrame1" end
    ChatFrame1.AddMessage = function() end
    ChatFrame1.IsMovable, GeneralDockManager.IsMovable = function() return true end, function() return true end
    UIParent.GetChildren = function() return ChatFrame1, GeneralDockManager end
    C_AddOns.IsAddOnLoaded = function(name) return name == "EllesmereUIChat" end
    lost.moved = nil
    assert(addon:GatherOffScreenUI() == 1 and lost.moved,
        "chat ownership must not exclude unrelated movable panels from Gather")
    assert(not ChatFrame1.moved and not GeneralDockManager.moved,
        "Gather must leave the native anchors used by the replacement chat intact")
    C_AddOns.IsAddOnLoaded = function() return false end
    assert(addon:GatherOffScreenUI() == 3 and ChatFrame1.moved and GeneralDockManager.moved,
        "legacy Gather without a replacement chat provider must keep its established behavior")
    C_AddOns.IsAddOnLoaded, UIParent.GetChildren = loadCheck, getChildren
    ChatFrame1, GeneralDockManager = previousChat, previousDock
end
InCombatLockdown = function() return true end
assert(addon:GatherOffScreenUI() == 0, "Recovery must do nothing in combat")
InCombatLockdown = function() return false end
addon.db.primaryPosition = "LEFT"
recoveryMetrics.gameLeft, recoveryMetrics.gameRight = 0, 2560
assert(addon:IsWindowReachable(2800, 2200, 200, recoveryMetrics), "Right workspace must remain reachable")
assert(not addon:IsWindowReachable(200, 2200, 200, recoveryMetrics), "Void over left game monitor must be recoverable")
recoveryMetrics.workspaceLeft, recoveryMetrics.workspaceRight = 2560, 4000
recoveryMetrics.workspaceBottom, recoveryMetrics.workspaceTop = 0, 2560
recoveryMetrics.workspaceRegions = {{x=2560,y=0,width=1440,height=900},{x=2560,y=1800,width=1440,height=760}}
assert(not addon:IsWindowReachable(2800, 1300, 200, recoveryMetrics), "Gap between workspaces must not count as reachable")
assert(addon:IsWindowReachable(2800, 2200, 200, recoveryMetrics), "Explicit upper workspace must remain reachable")
local previousForever, previousCanvas, previousMap = addon.isForever, addon.Canvas, WorldMapFrame
local map = RecoveryFrame(500, 2300, 1)
addon.isForever, WorldMapFrame = true, map
UIPanelWindows.WorldMapFrame = {}
local recoveredMap = 0
addon.Canvas = {GatherSafeUIToMainhand=function(_, missingOnly, target)
    assert(missingOnly and target==map, "Legacy gather must use the guarded map-only recovery path")
    recoveredMap = recoveredMap + 1
    return true, nil, 1
end}
assert(addon:GatherOffScreenUI() >= 1 and recoveredMap==1 and not map.moved,
    "Legacy gather failed to count map recovery or moved the map twice")
addon.isForever, addon.Canvas, WorldMapFrame = previousForever, previousCanvas, previousMap
UIPanelWindows.WorldMapFrame = nil
addon.Viewport.GetMetrics = getMetrics

-- A profile mutation must be deferred until the confirmation is accepted.
StaticPopupDialogs = {}
ACCEPT, CANCEL = "Accept", "Cancel"
local mutations = 0
addon.Options:Confirm("Replace profile?", function() mutations = mutations + 1 end)
assert(mutations == 0, "Opening a confirmation must not modify a profile")
assert(addon._gamepadSafePopup.popupKey == "OFFHAND_CONFIRM_PROFILE")
addon._gamepadSafePopup.accept.scripts.OnClick()
assert(mutations == 1, "Accept must run the deferred profile operation once")

-- ============================================================================
-- 6. Test Localization & Tooltips Integration
-- ============================================================================
assert(addon.L ~= nil, "Offhand.L must be defined")
assert(addon.L["WIZARD_TITLE"] == "OFFHAND AUTO-CONFIGURATION WIZARD", "Localization must have WIZARD_TITLE")
assert(addon.L["SLIDER_HUD_SCALE_TIP_TITLE"] ~= nil, "Localization must have SLIDER_HUD_SCALE_TIP_TITLE")
assert(addon.L["CHECK_CANVAS_ENABLED_TIP_DESC"] ~= nil, "Localization must have CHECK_CANVAS_ENABLED_TIP_DESC")
assert(addon.SetTooltip ~= nil, "Offhand:SetTooltip must be defined")

print("PASS: 1-click auto-configuration, topology heuristics, wizard frame, UI scale slider, overlap prevention, and tooltips verified!")

-- Discord v23 regression: a directly opened/resumed wizard must not reach HUD
-- creation with missing Companion geometry, or strand a player at a full list.
do
    local savedMetrics, savedMethod = addon.Viewport.GetMetrics, addon:GetOnboardingSetupMethod()
    local savedCharDB=OffhandCharDB
    OffhandCharDB={}
    local savedReload, savedEditMode, savedShow, savedCombat = ReloadUI, EditModeManagerFrame, ShowUIPanel, InCombatLockdown
    local ready = false
    addon:SetOnboardingSetupMethod("COMPANION")
    addon.Viewport.GetMetrics = function()
        if not ready then return {isSpanned=false, topologyStatus="ABSENT"} end
        return {isSpanned=true, companionTopology=true, topologyStatus="READY",
            companionVersionStatus="MATCH", physicalWidth=4000, physicalHeight=2560,
            screenWidth=4000,screenHeight=2560,
            gamePixelWidth=2560, gamePixelHeight=1440, workspacePixelWidth=1440, workspacePixelHeight=2560,
            gameLeft=1440, gameRight=4000, gameBottom=0, gameTop=1440,
            workspaceLeft=0, workspaceRight=1440, workspaceTop=2560, workspaceBottom=0, topologyMode="DUAL_DISPLAY"}
    end
    InCombatLockdown=function() return false end
    addon.Wizard:Open()
    assert(wizardFrame.recoveryReason=='span' and wizardFrame.recoveryCard:IsShown())
    local body = wizardFrame.recoveryBody
    local originalHeight = body.GetStringHeight
    body.GetStringHeight = function() return 12 end -- stale ellipsized native metrics
    wizardFrame:LayoutStep()
    assert(body.height > 100 and body.width == wizardFrame.recoveryCard:GetWidth() - 28,
        'recovery must reserve full paragraphs despite truncated native metrics')
    local reserved = body.height
    body.GetStringHeight = function() return reserved + 40 end
    wizardFrame.scripts.OnEvent(wizardFrame, 'DISPLAY_SIZE_CHANGED')
    assert(body.height >= reserved + 40
        and wizardFrame.recoveryCard:GetHeight() >= body.height + 36 + 12,
        'display changes must remeasure and contain the full recovery text')
    body.GetStringHeight = originalHeight
    wizardFrame:LayoutStep()
    for _,card in ipairs(wizardFrame.pages) do assert(not card:IsShown()) end
    assert(not wizardFrame.skipLayoutBtn:IsShown() and not wizardFrame.backBtn:IsShown(),
        'missing placement must not offer navigation/finish paths around its recovery')
    local initialCreates=createMainhandLayoutCount
    wizardFrame:SetStep(5)
    local reloads=0
    ReloadUI=function() reloads=reloads+1 end
    InCombatLockdown=function() return true end
    wizardFrame.finishBtn.scripts.OnClick()
    assert(reloads==0 and not OffhandCharDB.wizardRecoveryStep,'combat must not persist a reload request')
    InCombatLockdown=function() return false end
    wizardFrame.finishBtn.scripts.OnClick()
    assert(reloads==1 and OffhandCharDB.wizardRecoveryStep==5 and addon:GetOnboardingResumeStep()==6)
    do
        local previousForever, previousStyle = addon.isForever, addon.IsGamepadUIEnabled
        addon.isForever = true
        addon.IsGamepadUIEnabled = function() return true end
        wizardFrame:ShowRecovery('span')
        assert(wizardFrame.finishBtn:GetText():find(addon.L.BTN_RELOAD_INSTRUCTIONS,1,true)
            and wizardFrame.recoveryBody:GetText() == addon.L.WIZARD_RECOVERY_COMPANION_MANUAL_BODY)
        wizardFrame.finishBtn.scripts.OnClick()
        local prompt = addon._gamepadSafePopup
        assert(reloads == 1 and OffhandCharDB.wizardRecoveryStep == 5
            and prompt.popupKey == "OFFHAND_SETUP_MANUAL_RELOAD" and not prompt.definition.OnAccept,
            "Forever recovery must save the wizard step and offer instructions without reloading")
        prompt.accept.scripts.OnClick()
        assert(reloads == 1, "dismissing reload instructions must never call a reload API")
        addon.isForever, addon.IsGamepadUIEnabled = previousForever, previousStyle
        wizardFrame:ShowRecovery('span')
    end
    assert(createMainhandLayoutCount==initialCreates,'missing placement must not call HUD generation')
    -- Simulate the persisted handoff in a newly opened guide after /reload.
    addon.Onboarding:Open()
    assert(wizardFrame.step==5 and wizardFrame.recoveryReason=='span'
        and not OffhandCharDB.wizardRecoveryStep,'failed reload must remain recoverable at the saved step')
    wizardFrame.finishBtn.scripts.OnClick()
    ready=true
    addon.Onboarding:Open()
    assert(wizardFrame.step==5 and not wizardFrame.recoveryReason and wizardFrame.pages[5]:IsShown(),
        'loaded geometry must resume the same step without automatically creating a layout')
    assert(wizardFrame.backBtn:IsShown(),'normal Back must reappear after span recovery')
    ready=false
    do
        local oldIsMacClient = IsMacClient
        IsMacClient = function() return true end
        wizardFrame:SetStep(2)
        assert(wizardFrame.recoveryBody:GetText() == addon.L.ONBOARD_MAC_CHOOSE_BRIEF
            and wizardFrame.finishBtn:GetText():find(addon.L.WIZARD_RECOVERY_CHOOSE_METHOD, 1, true),
            "macOS with a stale Companion selection must offer manual placement rather than reload")
        local oldReloads = reloads
        wizardFrame.finishBtn.scripts.OnClick()
        assert(onboardingFrame:IsShown() and onboardingFrame.page == 2 and reloads == oldReloads,
            "the macOS recovery action must open placement choice without reloading")
        IsMacClient = oldIsMacClient
        addon.Wizard:Open(2)
    end
    wizardFrame:SetStep(2)
    wizardFrame.recoveryBackButton.scripts.OnClick()
    assert(onboardingFrame:IsShown() and onboardingFrame.page==4 and not wizardFrame:IsShown())
    ready=true
    addon.Wizard:OpenHUDSetup()
    addon.Wizard:OpenLayoutCapacityRecovery()
    assert(wizardFrame.step == wizardFrame.totalSteps and wizardFrame.recoveryReason == 'maximum',
        'Repair HUD capacity failure must enter actionable wizard recovery')
    addon.Wizard:OpenHUDSetup()
    createMainhandLayoutResult={false,'maximum'}
    wizardFrame.finishBtn.scripts.OnClick()
    assert(wizardFrame.recoveryReason=='maximum' and wizardFrame.recoveryBody:GetText():find('layout dropdown',1,true))
    assert(not wizardFrame.recoveryBody:GetText():find('Limit is 5',1,true))
    assert(wizardFrame:GetHeight() >= wizardFrame.recoveryCard:GetHeight()+100,
        'recovery text must participate in the measured layout')
    local manager={shown=false,IsShown=function(self) return self.shown end,CanEnterEditMode=function() return true end}
    EditModeManagerFrame=manager
    ShowUIPanel=function(frame) assert(frame==manager);frame.shown=true end
    InCombatLockdown=function() return true end
    assert(not addon.Wizard:OpenLayoutManagement() and not manager.shown)
    InCombatLockdown=function() return false end
    assert(addon.Wizard:OpenLayoutManagement() and not wizardFrame:IsShown() and manager.shown)
    local watcher
    for _,frame in ipairs(frames) do
        if frame.scripts.OnUpdate and frame~=wizardFrame and frame~=onboardingFrame then watcher=frame end
    end
    assert(watcher,'Edit Mode return must have an addon-owned observer')
    watcher.scripts.OnUpdate(watcher,0.25)
    assert(not wizardFrame:IsShown(),'opening Edit Mode must keep calibration out of the way')
    manager.shown=false
    watcher.scripts.OnUpdate(watcher,0.25)
    assert(wizardFrame:IsShown() and wizardFrame.step==5 and not watcher.scripts.OnUpdate,
        'closing Edit Mode must resume HUD setup and stop observing')
    assert(wizardFrame.backBtn:IsShown(),'normal Back must reappear after Edit Mode recovery')
    assert(createMainhandLayoutCount==initialCreates+1,'return must not automatically retry or delete a layout')
    -- Repeated visits reuse the watcher, and explicit guide navigation cancels it.
    wizardFrame:ShowRecovery('maximum')
    assert(addon.Wizard:OpenLayoutManagement())
    addon.Onboarding:Open()
    assert(not watcher.scripts.OnUpdate and not addon.Wizard.editModeReturnStep)
    manager.shown=false
    assert(not manager.scripts and not manager.hooks,'native Edit Mode manager must not receive addon hooks/fields')
    -- Each placement method must lead with an action that can resolve its state.
    ready=false
    for _,method in ipairs({'MANUAL','FANCYZONES'}) do
        addon:SetOnboardingSetupMethod(method)
        wizardFrame:SetStep(3)
        assert(wizardFrame.finishBtn:GetText():find('Return to window setup',1,true))
        assert(not wizardFrame.recoveryBody:GetText():find('Span WoW Now',1,true))
        assert(wizardFrame.recoveryBody:GetText():find('Confirm placement',1,true))
        wizardFrame.recoveryBackButton.scripts.OnClick()
        assert(wizardFrame.recoveryReason=='span','rechecking must not confirm a missing placement')
        wizardFrame.finishBtn.scripts.OnClick()
        assert(onboardingFrame:IsShown() and onboardingFrame.page==4)
    end
    OffhandDB.onboarding.setupMethod=nil
    wizardFrame:SetStep(3)
    assert(wizardFrame.finishBtn:GetText():find('Choose placement method',1,true))
    wizardFrame.finishBtn.scripts.OnClick()
    assert(onboardingFrame.page==2,'unknown method must return to method selection')
    addon:SetOnboardingSetupMethod('COMPANION')
    ready=true
    OffhandDB.onboarding.setupComplete=false
    addon.Wizard:Open(3)
    local ratio=addon.db.deckWidthRatio
    addon.Wizard:Close()
    addon.Wizard:Open()
    assert(wizardFrame.step==3 and wizardFrame.restartButton:IsShown() and wizardFrame.backBtn:IsShown(),
        'ordinary close/reopen must resume the incomplete task with navigation intact')
    assert(wizardFrame.validationStatus:GetText():find('Continuing calibration',1,true))
    addon.Wizard:Close()
    addon.Onboarding:Open()
    assert(wizardFrame:IsShown() and wizardFrame.step==3 and not onboardingFrame:IsShown(),
        'login guide handoff must resume incomplete calibration without overlapping dialogs')
    wizardFrame.restartButton.scripts.OnClick()
    assert(wizardFrame.step==1 and addon.db.deckWidthRatio==ratio and not wizardFrame.restartButton:IsShown(),
        'restart must reset navigation only, not saved calibration values')
    for _,bad in ipairs({0,6,'invalid'}) do
        OffhandCharDB.wizardProgressStep=bad
        assert(not addon.Wizard:GetSavedStep(),'invalid saved task must not become an actionable step')
    end
    OffhandCharDB.wizardProgressStep=3
    createMainhandLayoutResult={true,'Offhand - Mainhand - Test',52}
    wizardFrame:SetStep(5)
    wizardFrame.finishBtn.scripts.OnClick()
    assert(not OffhandCharDB.wizardProgressStep and not OffhandCharDB.wizardRecoveryStep,
        'successful setup must clear pending calibration markers')
    addon.Wizard:Open()
    assert(wizardFrame.step==1,'completed users must start fresh when intentionally reopening calibration')
    local reasons={combat='HUD_FAILURE_COMBAT',open='HUD_FAILURE_EDITMODE_OPEN',
        disabled='HUD_FAILURE_DISABLED',['read-api']='HUD_FAILURE_API',['save-api']='HUD_FAILURE_API',
        api='HUD_FAILURE_API',unsupported='HUD_FAILURE_API',unavailable='HUD_FAILURE_UNAVAILABLE',
        presets='HUD_FAILURE_UNAVAILABLE',state='HUD_FAILURE_STATE',source='HUD_FAILURE_SOURCE',
        ['repair-system']='HUD_FAILURE_REPAIR',already='HUD_FAILURE_ALREADY',save='HUD_FAILURE_SAVE',
        ['activate-api']='HUD_FAILURE_ACTIVATE',gamepad='HUD_FAILURE_CONTROLLER'}
    for reason,key in pairs(reasons) do
        local message=addon.Options:GetMainhandLayoutFailureText(reason)
        assert(message==addon.L[key] and not message:find('('..reason..')',1,true),
            'HUD failure must have actionable localized guidance: '..reason)
    end
    assert(addon.Options:GetMainhandLayoutFailureText('future-api-reason')==addon.L.HUD_FAILURE_UNKNOWN)
    local originalCreate=addon.Mainhand.CreateOrUpdateEditModeLayout
    addon.Mainhand.CreateOrUpdateEditModeLayout=function() return false,'save' end
    assert(not trackedHUDCreation(addon.Options) and addon.Mainhand.lastLayoutFailure=='save',
        'the technical failure reason must remain available on the addon namespace')
    addon.Mainhand.CreateOrUpdateEditModeLayout=function() return true,'layout',3,'select' end
    local success,name,moved,activation=trackedHUDCreation(addon.Options)
    assert(success and name=='layout' and moved==3 and activation=='select' and not addon.Mainhand.lastLayoutFailure,
        'successful HUD creation must preserve results and clear the stale technical failure')
    addon.Mainhand.CreateOrUpdateEditModeLayout=originalCreate
    local preference=addon.ManualCanvas:GetGeometryPreference()
    OffhandCharDB.wizardProgressStep=5
    OffhandCharDB.wizardRecoveryStep=5
    onboardingFrame:SelectMethod('MANUAL')
    assert(not OffhandCharDB.wizardProgressStep and not OffhandCharDB.wizardRecoveryStep and addon.db.deckWidthRatio==ratio,
        'changing placement methods must restart review without resetting calibration values')
    addon.ManualCanvas:SetGeometryPreference(preference)
    addon.Viewport.GetMetrics=savedMetrics
    if savedMethod then addon:SetOnboardingSetupMethod(savedMethod) end
    ReloadUI,EditModeManagerFrame,ShowUIPanel,InCombatLockdown=savedReload,savedEditMode,savedShow,savedCombat
    OffhandCharDB=savedCharDB
    print('PASS: missing-span reload handoff and Edit Mode capacity recovery without native hooks')
end

local oldAfter = C_Timer.After
local previewMethod = addon:GetOnboardingSetupMethod()
assert(addon:SetOnboardingSetupMethod("MANUAL"))
local previewTimeout
C_Timer.After = function(delay, callback)
    if delay == 4 then previewTimeout = callback end
end
addon.Options:AutoConfigure(false)
assert(previewTimeout, "Auto setup must schedule its temporary guide preview")
addon.Options:ShowSeamGuide(addon.db.deckWidthRatio)
previewTimeout()
assert(addon.Options:IsSeamGuideShown(), "Old auto-setup timeout must not hide a manually enabled guide")
addon.Options:HideSeamGuide()
C_Timer.After = oldAfter
assert(addon:SetOnboardingSetupMethod(previewMethod))

-- Profile presentation must retain selection, keyboard and scroll contracts
-- without changing the profile storage/mutation implementation.
do
    local controls = assert(optPanel.profileControls)
    do
        local originalSetup, reviews = addon.CharacterSetup, 0
        addon.CharacterSetup = {ReviewExisting=function() reviews = reviews + 1 end}
        controls.reuseHUD.scripts.OnClick()
        assert(reviews == 1 and controls.reuseHUD:GetText() == addon.L.PROFILE_REUSE_HUD)
        addon.CharacterSetup = originalSetup
    end
    local getLayoutStatus = addon.Mainhand.GetLayoutStatus
    addon.Mainhand.GetLayoutStatus = function() return {configured=true, generatedName="Raid HUD", generatedID=12} end
    addon.Options:UpdateProfileList()
    assert(controls.hudLabel:IsShown() and controls.hudLabel:GetText():find("Raid HUD", 1, true),
        "Profiles must show this character's saved HUD name")
    addon.Mainhand.GetLayoutStatus = function() return {configured=true, generatedName=12, generatedID=12} end
    addon.Options:UpdateProfileList()
    assert(controls.hudLabel:GetText() == "", "a native layout ID must never become a HUD label")
    addon.Mainhand.GetLayoutStatus = getLayoutStatus
    addon.Options:UpdateProfileList()
    local originalGet, originalCreate = addon.GetProfiles, addon.CreateProfile
    local originalCharacterDB = OffhandCharDB
    OffhandCharDB = OffhandCharDB or {}
    local originalActive = OffhandCharDB.activeProfile
    local profileNames = { "Default" }
    for i = 1, 20 do profileNames[#profileNames + 1] = string.format("Profile %02d", i) end
    addon.GetProfiles = function() return profileNames end
    OffhandCharDB.activeProfile = "Default"
    addon.Options:UpdateProfileList()
    assert(#controls.rows == 21 and controls.rows[1].activeText:GetText() == addon.L.PROFILE_ACTIVE)
    assert(controls.rows[1].text:GetText() == "Default",
        "profile names and active-state labels must use separate text regions")
    controls.rows[2].scripts.OnClick(controls.rows[2])
    assert(controls.rows[2].selected and controls.load.enabled and controls.copy.enabled
        and controls.delete.enabled, "selecting an inactive profile must enable its existing actions")
    addon.UIControls.SetScrollOffset(controls.scroll, 10000)
    profileNames = { "Default" }
    addon.Options:UpdateProfileList()
    assert(not controls.load.enabled and not controls.copy.enabled and not controls.delete.enabled,
        "removing a selected profile must clear its stale action state")
    assert(controls.scroll:GetVerticalScroll() == 0 and not controls.rows[2]:IsShown(),
        "shrinking the list must clamp scrolling and hide obsolete rows")
    local creations, freshProfile = 0, nil
    addon.CreateProfile = function(_, name, fromDefaults)
        creations = creations + 1
        freshProfile = fromDefaults
        profileNames[#profileNames + 1] = name
        OffhandCharDB.activeProfile = name
        return true
    end
    controls.input:SetText("   ")
    controls.input.scripts.OnEnterPressed(controls.input)
    assert(creations == 0, "Enter on an empty profile name must do nothing")
    controls.input:SetText("Keyboard profile")
    controls.input.scripts.OnEscapePressed(controls.input)
    assert(creations == 0 and controls.input:GetText() == "Keyboard profile",
        "Escape must only leave the profile field, not create or discard a name")
    for i = 1, 20 do profileNames[#profileNames + 1] = string.format("Profile %02d", i) end
    controls.input:SetText("  Keyboard profile  ")
    controls.input.scripts.OnEnterPressed(controls.input)
    assert(creations == 1 and freshProfile == false and profileNames[#profileNames] == "Keyboard profile"
        and controls.input:GetText() == "", "Enter must use the same trimmed creation path as the button")
    assert(controls.rows[#profileNames].selected and controls.scroll:GetVerticalScroll() > 0,
        "newly created profiles must be selected and revealed even in a long list")
    controls.input:SetText("Clean profile")
    controls.fresh.scripts.OnClick()
    assert(creations == 2 and freshProfile and OffhandCharDB.activeProfile == "Clean profile",
        "Start from defaults must select the fresh profile creation path")
    addon.GetProfiles, addon.CreateProfile = originalGet, originalCreate
    OffhandCharDB.activeProfile = originalActive
    OffhandCharDB = originalCharacterDB
    addon.Options:UpdateProfileList()
end


-- Retired internal step 5 aliases 6 for saved resumes, but Back must skip it.
onboardingFrame:SetPage(6)
onboardingFrame.backButton.scripts.OnClick()
assert(onboardingFrame.page == 4, "Back from calibration handoff must return to placement")
onboardingFrame.backButton.scripts.OnClick()
assert(onboardingFrame.page == 3, "placement Back must still return to Windowed setup")
-- Preserve legacy saved-resume markers.
onboardingFrame:SetPage(5)
assert(onboardingFrame.page == 6, "calibration handoff must remain reachable")

-- First-time Settings is a detour, not an exit from calibration.
OffhandDB.onboarding.setupComplete = false
addon.db.firstRunComplete = false
addon.Wizard:Open()
wizardFrame:SetStep(3)
wizardFrame.advBtn.scripts.OnClick()
assert(optPanel:IsShown() and not wizardFrame:IsShown() and addon.Wizard.settingsResumeStep == 3,
    "All Settings must retain the unfinished calibration step")
addon.Options:Close()
assert(wizardFrame:IsShown() and wizardFrame.step == 3 and not addon.Wizard.settingsResumeStep,
    "closing Settings must return to the same first-time wizard step")
addon:MarkSetupComplete()
wizardFrame.advBtn.scripts.OnClick()
addon.Options:Close()
assert(not wizardFrame:IsShown(), "completed users must retain ordinary Settings close behavior")

-- Display changes recenter the visible guide without changing its task.
do
    local body, status = onboardingFrame.pageBody, onboardingFrame.statusText
    local bodyMeasure, statusMeasure = body.GetStringHeight, status.GetStringHeight
    body.GetStringHeight = function() return 12 end
    status.GetStringHeight = function() return 12 end
    onboardingFrame:SetPage(4)
    onboardingFrame:SetStatusText(string.rep("Full status instructions. ", 40))
    assert(body.height > 15 and status.height > 42,
        "guide paragraphs and status must grow past stale truncated measurements")
    body.GetStringHeight, status.GetStringHeight = bodyMeasure, statusMeasure
end
local metricsGetter = addon.Viewport.GetMetrics
addon.Viewport.GetMetrics = function() return {
    isSpanned = true, gameWidth = 1600, gameLeft = 1000, gameRight = 2600,
    gameBottom = 100, gameTop = 1000,
} end
onboardingFrame:SetPage(4)
onboardingFrame:Show()
onboardingFrame.scripts.OnEvent(onboardingFrame, "DISPLAY_SIZE_CHANGED")
assert(onboardingFrame.page == 4 and onboardingFrame.points.CENTER.relPoint == "BOTTOMLEFT",
    "resizing must recenter the guide in Mainhand without leaving placement")
addon.Viewport.GetMetrics = metricsGetter

-- Existing-layout warnings expose recovery actions, not an acknowledgement only.
do
    local guideModule, wizardModule = addon.Onboarding, addon.Wizard
    local guides, calibrations = 0, 0
    addon.Onboarding = {Open = function() guides = guides + 1 end}
    addon.Wizard = {Open = function() calibrations = calibrations + 1 end}
    for _, notice in ipairs({handoffNotice, topologyWarning, versionWarning}) do
        assert(notice.button1 and notice.button2,
            "recovery warnings must retain guide and dismiss actions")
        notice.OnAccept()
    end
    for _, notice in ipairs({versionWarning}) do
        assert(notice.button1 and notice.button2 and notice.button3,
            "version warnings must retain their calibration action")
        notice.OnAlt()
    end
    assert(guides == 3 and calibrations == 1, "warning actions must launch their named recovery flow")
    addon.Onboarding, addon.Wizard = guideModule, wizardModule
end

-- Recompute the wizard center from current geometry across native window
-- changes, including delayed topology acceptance and local dialog scaling.
do
    local oldGetter, oldTimer = addon.Viewport.GetMetrics, C_Timer.After
    local oldSetScale, oldGetScale = wizardFrame.SetScale, wizardFrame.GetScale
    local pending, reads = {}, 0
    local metrics = {isSpanned = false, gameWidth = 1920, gameHeight = 1080}
    C_Timer.After = function(delay, callback)
        pending[#pending + 1] = {delay = delay, callback = callback}
    end
    addon.Viewport.GetMetrics = function() reads = reads + 1; return metrics end
    wizardFrame.SetScale = function(self, scale) self.testScale = scale end
    wizardFrame.GetScale = function(self) return self.testScale or 1 end
    wizardFrame:Show()
    local step, reason = wizardFrame.step, wizardFrame.recoveryReason
    local function centered(x, y)
        local point = wizardFrame.points.CENTER
        local scale = wizardFrame:GetScale()
        assert(point.relPoint == "BOTTOMLEFT"
            and math.abs(point.x * scale - x) < 0.001
            and math.abs(point.y * scale - y) < 0.001,
            "wizard center must match Mainhand in UIParent units")
    end
    local function resize(event)
        pending = {}
        wizardFrame.scripts.OnEvent(wizardFrame, event or "DISPLAY_SIZE_CHANGED")
        assert(#pending == 2 and pending[2].delay > 0.75,
            "resize must use bounded settling checks after the geometry debounce")
    end
    -- The immediate event can still see the ordinary client rectangle.
    resize()
    local stale = pending
    metrics = {isSpanned = true, gameWidth = 1600, gameHeight = 900,
        gameLeft = 1440, gameRight = 3040, gameBottom = 0, gameTop = 900}
    pending[2].callback()
    centered(2240, 450)
    -- Repeat span/restore without accumulating the old absolute anchor.
    for i = 1, 3 do
        metrics = {isSpanned = false, gameWidth = 1920, gameHeight = 1080}
        resize()
        local point = wizardFrame.points.CENTER
        assert(point.relPoint == "CENTER" and point.x == 0 and point.y == 0,
            "restored wizard must center on the ordinary client")
        metrics = {isSpanned = true, gameWidth = 1600, gameHeight = 900,
            gameLeft = 1440, gameRight = 3040, gameBottom = 0, gameTop = 900}
        resize()
        centered(2240, 450)
    end
    local previousReads = reads
    for _, timer in ipairs(stale) do timer.callback() end
    assert(reads == previousReads, "superseded resize callbacks must do no work")
    metrics = {isSpanned = true, gameWidth = 400, gameHeight = 600,
        gameLeft = 1600, gameRight = 2000, gameBottom = 120, gameTop = 720}
    resize("UI_SCALE_CHANGED")
    assert(wizardFrame:GetScale() < 1, "small Mainhand must fit the dialog")
    centered(1800, 420)
    assert(wizardFrame.step == step and wizardFrame.recoveryReason == reason,
        "repositioning must preserve the calibration step and recovery state")
    wizardFrame:Hide()
    previousReads = reads
    for _, timer in ipairs(pending) do timer.callback() end
    wizardFrame.scripts.OnEvent(wizardFrame, "DISPLAY_SIZE_CHANGED")
    assert(reads == previousReads, "hidden wizard must cancel queued geometry work")
    assert(not wizardFrame.scripts.OnUpdate, "centering must not add continuous polling")
    addon.Viewport.GetMetrics, C_Timer.After = oldGetter, oldTimer
    wizardFrame.SetScale, wizardFrame.GetScale = oldSetScale, oldGetScale
    wizardFrame.testScale = nil
end
print("PASS: wizard centers across span, restore, scale and delayed geometry without task changes")

do
    local detectedMetrics = addon.Viewport.GetMetrics
    addon.Viewport.GetMetrics = function(self)
        local metrics = detectedMetrics(self)
        metrics.isSpanned = true
        return metrics
    end
    addon:SetOnboardingSetupMethod("MANUAL")
    addon.HasBlizzardEditMode = function() return true end
    OffhandCharDB = {}
    local generated, reopen, reloads
    local characterOwned = false
    local ellesmereReview, importReload, importPrompts, previewGamepad
    addon.HUDTransfer = {
        id = "EllesmereUI", addon = "EllesmereUI", copyDirection = "ellesmere",
        text = addon.API.GetBridgeNamespace("EllesmereUI").transferText,
        IsAvailable = function() return true end,
        ShowPreview = function(_, direction, callback)
            assert(direction == ((previewGamepad or ellesmereReview) and "ellesmere" or "fit")
                and not wizardFrame:IsShown(),
                "the wizard must be hidden before the visual preview opens")
            reopen = callback
            return true
        end,
        HasPendingReload = function() return importReload end,
        PromptImportReload = function()
            if not importReload then return end
            assert(not wizardFrame:IsShown(), "the reload prompt must follow setup completion")
            importPrompts = (importPrompts or 0) + 1
        end,
    }
    addon.Mainhand.GetHUDTransferSource = function()
        return {generated = generated, generatedActive = true, characterOwned = characterOwned,
            controller = previewGamepad}
    end
    addon.Mainhand.PromptReload = function()
        assert(not wizardFrame:IsShown() and OffhandCharDB.wizardRecoveryStep == 6)
        reloads = (reloads or 0) + 1
    end
    local available = addon.HUDTransfer.IsAvailable
    addon.HUDTransfer.IsAvailable = function() return false end
    addon.HUDTransfer.ManualHelp = function() return "DPP_HUD_MANUAL" end
    addon.Wizard:Open(5)
    assert(wizardFrame.totalSteps == 5 and wizardFrame.mainhandLayoutHelp:GetText():find("/dpp move", 1, true))
    addon.HUDTransfer.IsAvailable, addon.HUDTransfer.ManualHelp = available, nil
    addon.Wizard:Open(6)
    assert(wizardFrame.totalSteps == 6 and wizardFrame.step == 5 and not wizardFrame.pages[6]:IsShown(),
        "missing native layout must prevent Step 6")
    generated = {layoutName = "Offhand (3)"}
    addon.Wizard:Open(6)
    assert(wizardFrame.step == 5 and wizardFrame.finishBtn:GetText() == addon.L.MAINHAND_LAYOUT_CREATE,
        "a shared account layout must not bypass the character HUD creation step")
    local creates = createMainhandLayoutCount
    createMainhandLayoutResult = {true, "Offhand", 3, "active"}
    wizardFrame.finishBtn.scripts.OnClick()
    assert(createMainhandLayoutCount == creates + 1 and reloads == 1
        and not addon.Wizard:ResumeAfterReload(), "native creation must queue Step 6 for a real reload")

    generated = {layoutName = "Offhand"}
    characterOwned = true
    assert(loadfile("UI/Wizard.lua"))("Offhand", addon)
    assert(addon.Wizard:ResumeAfterReload(), "the new session must consume the saved handoff")
    wizardFrame = _G.OffhandSetupWizardFrame
    assert(wizardFrame:IsShown() and wizardFrame.step == 6 and not OffhandCharDB.wizardRecoveryStep,
        string.format("reload must open Step 6 (step %s, total %s, recovery %s)", tostring(wizardFrame.step),
            tostring(wizardFrame.totalSteps), tostring(wizardFrame.recoveryReason)))
    local previewButton, keepButton
    for _, child in ipairs({wizardFrame.pages[6]:GetChildren()}) do
        if child:GetObjectType() == "Button" and child:GetText() == addon.L.ELLESMERE_HUD_VISUAL then
            previewButton = child
        end
    end
    for _, child in ipairs({wizardFrame:GetChildren()}) do
        if child:GetObjectType() == "Button" and child:GetText() == addon.L.ELLESMERE_HUD_FINISH_CURRENT then
            keepButton = child
        end
    end
    assert(previewButton and not previewButton:IsShown() and keepButton and keepButton:IsShown()
        and not wizardFrame.pages[5]:IsShown())
    assert(wizardFrame.recommendedButton == wizardFrame.finishBtn
        and wizardFrame.finishBtn:GetText() == addon.L.ELLESMERE_HUD_VISUAL,
        "preview must be the recommended action before profile review")
    do
        local original = addon.Bridges
        local shortcut = {preview=addon.HUDTransfer, primaryLabel="Align DefaultUI++",
            title="Align DefaultUI++", primaryTooltip="Fit"}
        addon.Bridges = setmetatable({GetHUDLayoutActions=function() return {shortcut} end}, {__index=original})
        wizardFrame:SetStep(5)
        local align = wizardFrame.pages[5].editorButtons[1]
        assert(align:IsShown())
        characterOwned = false
        align.scripts.OnClick(align)
        assert(wizardFrame:IsShown() and not align:IsShown() and not reopen)
        characterOwned = true
        wizardFrame:SetStep(5)
        align.scripts.OnClick(align)
        assert(reopen and not wizardFrame:IsShown())
        addon.Bridges = original
        reopen()
        reopen = nil
        assert(wizardFrame:IsShown() and wizardFrame.step == 6)
    end
    local transferTab = wizardFrame.progressRail.cells[6]
    assert(transferTab.text:GetText() == addon.L.SETUP_STAGE_ELLESMERE,
        "the progress tab must use the short product label")
    local rail = wizardFrame.progressRail
    local placement = rail.cells[2]
    placement.text.GetUnboundedStringWidth = function() return 142 end
    wizardFrame:LayoutStep()
    assert(placement.text.width >= 142 and placement.text.textScale == 1
        and not placement.text.wordWrap and not placement.text.nonSpaceWrap and placement.text.maxLines == 1,
        "a longer stage must get a wider tab at the normal text size")
    for index = 1, 6 do
        local cell = rail.cells[index]
        cell.text.GetUnboundedStringWidth = function() return 115 end
    end
    wizardFrame:LayoutStep()
    assert(rail:GetHeight() == 30 and transferTab.text.textScale < 1
        and transferTab.text.width >= 115 * transferTab.text.textScale
        and math.abs(transferTab.points.TOPLEFT.x + transferTab:GetWidth() - rail:GetWidth()) < 0.01,
        "long translated labels must fit on one line within the full rail")
    for index = 1, 6 do rail.cells[index].text.GetUnboundedStringWidth = nil end
    wizardFrame:LayoutStep()
    assert(transferTab.text.textScale == 1, "the next layout must restore the base tab text scale")
    wizardFrame.finishBtn.scripts.OnClick()
    assert(reopen and not wizardFrame:IsShown())
    reopen()
    assert(wizardFrame:IsShown() and wizardFrame.step == 6, "closing the preview returns to the same wizard step")
    assert(keepButton:IsShown() and wizardFrame.finishBtn:GetText() == addon.L.ELLESMERE_HUD_VISUAL)
    previewGamepad = true
    wizardFrame.finishBtn.scripts.OnClick()
    assert(addon.Wizard:IsOpen(), "the Gamepad preview must keep automatic setup from covering the wizard")
    reopen()
    previewGamepad = nil
    wizardFrame.backBtn.scripts.OnClick()
    assert(wizardFrame.step == 5 and wizardFrame.finishBtn:GetText() == addon.L.BTN_NEXT)
    wizardFrame.finishBtn.scripts.OnClick()
    assert(wizardFrame.step == 6 and createMainhandLayoutCount == creates + 1 and reloads == 1,
        "a matching existing layout must advance without being recreated or reloaded")
    addon.Mainhand.GetHUDTransferSource = function() return {generated = generated, generatedActive = false} end
    keepButton.scripts.OnClick()
    assert(wizardFrame:IsShown() and wizardFrame.step == 5,
        "Finish Setup must recheck that Blizzard still has the matching layout active")
    addon.Mainhand.GetHUDTransferSource = function() return {generated = generated, generatedActive = true} end
    wizardFrame.finishBtn.scripts.OnClick()
    keepButton.scripts.OnClick()
    assert(not wizardFrame:IsShown() and not OffhandCharDB.wizardProgressStep
        and not OffhandCharDB.wizardRecoveryStep, "Finish Setup must be available without an import")

    -- A single suite may report an already fitting profile without
    -- requiring an import. Stale measurements must revoke the shortcut.
    local currentFit = {summary = "Side · Custom", signature = "before"}
    addon.HUDTransfer.GetWizardFit = function() return currentFit end
    addon.Wizard:Open(6)
    assert(wizardFrame.profileFit == currentFit and previewButton:IsShown() and not keepButton:IsShown())
    assert(wizardFrame.finishBtn:GetText() == addon.L.BTN_FINISH)
    currentFit = nil
    wizardFrame.finishBtn.scripts.OnClick()
    assert(wizardFrame:IsShown() and wizardFrame.step == 6 and keepButton:IsShown() and not previewButton:IsShown())
    currentFit = {summary = "Classic · Original", signature = "after"}
    wizardFrame:SetStep(6)
    wizardFrame.finishBtn.scripts.OnClick()
    assert(not wizardFrame:IsShown() and not OffhandCharDB.wizardProgressStep)
    addon.HUDTransfer.GetWizardFit = nil

    -- An explicit close after the current profile matched the layout
    -- recommends Finish without implying that another import occurred.
    addon.Wizard:Open(6)
    wizardFrame.finishBtn.scripts.OnClick()
    reopen("current", "Offhand HUD 3")
    assert(wizardFrame:IsShown() and wizardFrame.step == 6 and previewButton:IsShown() and not keepButton:IsShown())
    assert(wizardFrame.finishBtn:GetText() == addon.L.BTN_FINISH and wizardFrame.recommendedButton == wizardFrame.finishBtn)
    assert(wizardFrame.pages[6].title:GetText() == addon.L.BTN_FINISH and addon.Wizard.transferSummary == "Offhand HUD 3")
    wizardFrame.finishBtn.scripts.OnClick()
    assert(not wizardFrame:IsShown() and not OffhandCharDB.wizardProgressStep and not addon.Wizard.transferSummary)

    -- The suite bridge has already verified the new active profile. Only
    -- Finish Setup remains, even after an optional second look at the HUD.
    addon.Wizard:Open(6)
    wizardFrame.finishBtn.scripts.OnClick()
    reopen("applied", "Offhand HUD is active")
    assert(wizardFrame:IsShown() and wizardFrame.step == 6 and not keepButton:IsShown())
    assert(previewButton:IsShown() and wizardFrame.finishBtn:GetText() == addon.L.BTN_FINISH)
    assert(wizardFrame.pages[6].title:GetText() == addon.L.BTN_FINISH)
    previewButton.scripts.OnClick()
    reopen()
    assert(wizardFrame.finishBtn:GetText() == addon.L.BTN_FINISH)
    wizardFrame.finishBtn.scripts.OnClick()
    assert(not wizardFrame:IsShown() and not OffhandCharDB.wizardProgressStep and not addon.Wizard.transferSummary)

    ellesmereReview = true
    addon.Mainhand.GetHUDTransferSource = function()
        return {generated = generated, generatedActive = true, characterOwned = true, transferReview = true}
    end
    addon.Wizard:OpenHUDSetup(true)
    assert(wizardFrame.step == 6 and createMainhandLayoutCount == creates + 1 and reloads == 1,
        "enabling EllesmereUI with an active character layout must open Step 6 directly")
    wizardFrame.finishBtn.scripts.OnClick()
    reopen("inactive")
    assert(wizardFrame.finishBtn:GetText() == addon.L.BTN_FINISH and not keepButton:IsShown() and not importPrompts,
        "an inactive profile must leave Finish unchanged")
    previewButton.scripts.OnClick()
    importReload = true
    reopen("reload")
    assert(wizardFrame.finishBtn:GetText() == addon.L.ELLESMERE_HUD_FINISH_RELOAD and not importPrompts)
    wizardFrame.finishBtn.scripts.OnClick()
    assert(importPrompts == 1 and reloads == 1 and createMainhandLayoutCount == creates + 1,
        "Finish after an active import must prompt once without rewriting Blizzard's layout")
    importReload, ellesmereReview = nil, nil

    local selectPrompt
    addon.Mainhand.GetHUDTransferSource = function() return {generated = generated, generatedActive = false} end
    addon.Mainhand.GetLayoutStatus = function() return {generatedName = "Other mode"} end
    addon.Mainhand.UseExistingEditModeLayout = function(_, name)
        assert(name == "Offhand", "wizard activation must target the current mode's matching layout")
        return false, "activate-api"
    end
    addon.Mainhand.PromptManualLayoutSelection = function(_, name, resumeWizard)
        selectPrompt = name == "Offhand" and resumeWizard
    end
    addon.Wizard:Open(6)
    assert(wizardFrame.step == 5, "an inactive layout must stay at the native step even without a pending flag")
    wizardFrame.finishBtn.scripts.OnClick()
    assert(selectPrompt and OffhandCharDB.wizardRecoveryStep == 6 and not wizardFrame:IsShown(),
        "the manual selection path must instruct the user to reload into Step 6")
    addon.Wizard:Open(5)
    assert(wizardFrame.finishBtn:GetText() == addon.L.BTN_NEXT,
        "reopening the wizard before manual selection must still offer layout selection first")
    print("PASS: EllesmereUI wizard preview, native reload handoff, reuse and optional completion")
end

-- A resize event disables placement while Core's debounce is active. Recenter
-- timers are not readiness notifications: the final layout pass must refresh
-- the visible guide, including when combat delays settlement past both timers.
do
    local coreFrame
    for _, frame in ipairs(frames) do if frame.name == "OffhandEventFrame" then coreFrame = frame end end
    assert(coreFrame and coreFrame.scripts.OnEvent)
    local oldTimer, oldAfter, oldCombat = C_Timer.NewTimer, C_Timer.After, InCombatLockdown
    local oldGetCVar, oldCCVar = GetCVar, C_CVar
    local oldMetrics, oldApply = addon.Viewport.GetMetrics, addon.ApplyFullLayout
    local oldCanvas, oldRawMouse, oldNotice = addon.Canvas, addon.RawMouse, addon.RefreshCompanionNoticeState
    GetCVar = function(name) if name == "gxWindow" then return "1" elseif name == "gxMaximize" then return "0" end end
    C_CVar = nil
    -- Reported resolutions are known; physical offsets/side are not. Exercise
    -- both representative top-aligned portrait placements without claiming the
    -- screenshot establishes either actual Windows arrangement.
    local geometry = {
        companionTopology = true, topologyStatus = "READY", companionVersionStatus = "MATCH", isSpanned = true,
        physicalWidth = 3640, physicalHeight = 1920, screenWidth = 3640, screenHeight = 1920,
        gameWidth = 2560, gameHeight = 1600, gameLeft = 1080, gameRight = 3640, gameBottom = 320, gameTop = 1920,
        workspaceLeft = 0, workspaceRight = 1080, workspaceBottom = 0, workspaceTop = 1920,
    }
    addon.Viewport.GetMetrics = function() return geometry end
    addon.ApplyFullLayout = function() end
    addon.Canvas, addon.RawMouse = nil, nil
    addon.RefreshCompanionNoticeState = function() return true end
    local locked, pending, settle
    InCombatLockdown = function() return locked end
    C_Timer.NewTimer = function(_, callback) settle = callback; return {Cancel = function() end} end
    C_Timer.After = function(_, callback) pending[#pending + 1] = callback end
    addon:SetOnboardingSetupMethod("COMPANION")
    for _, portraitLeft in ipairs({true, false}) do
      geometry.gameLeft, geometry.gameRight = portraitLeft and 1080 or 0, portraitLeft and 3640 or 2560
      geometry.workspaceLeft, geometry.workspaceRight = portraitLeft and 0 or 2560, portraitLeft and 1080 or 3640
      for _, deferred in ipairs({false, true}) do
        pending, locked = {}, false
        addon.SetupPlacement:Reset()
        onboardingFrame:SetPage(4)
        onboardingFrame:Show()
        local refresh, refreshes = onboardingFrame.RefreshPlacementState, 0
        onboardingFrame.RefreshPlacementState = function(self)
            refreshes = refreshes + 1
            refresh(self)
        end
        for i = 1, 100 do onboardingFrame.scripts.OnEvent(onboardingFrame, "CVAR_UPDATE", "Sound_MusicVolume") end
        assert(refreshes == 0, "unrelated CVar updates must not rebuild the placement page")
        onboardingFrame.scripts.OnEvent(onboardingFrame, "CVAR_UPDATE", "gxMaximize")
        assert(refreshes == 1, "window mode changes must still update placement readiness")
        onboardingFrame.RefreshPlacementState = refresh
        if deferred then
            onboardingFrame.scripts.OnEvent(onboardingFrame, "DISPLAY_SIZE_CHANGED")
            coreFrame.scripts.OnEvent(coreFrame, "DISPLAY_SIZE_CHANGED")
        else
            coreFrame.scripts.OnEvent(coreFrame, "DISPLAY_SIZE_CHANGED")
            onboardingFrame.scripts.OnEvent(onboardingFrame, "DISPLAY_SIZE_CHANGED")
        end
        if deferred then
            -- A second scale notification brings the UI into the active
            -- transition even if it received the original size event first.
            onboardingFrame.scripts.OnEvent(onboardingFrame, "UI_SCALE_CHANGED")
        end
        assert(not onboardingFrame.actionButton.enabled and onboardingFrame.statusText:GetText():find(
            addon.L.ONBOARD_STATUS_GEOMETRY_SETTLING, 1, true), "fixture must reproduce the disabled settling guide")
        assert(onboardingFrame.tertiaryActionButton:IsShown() and not onboardingFrame.tertiaryActionButton:IsEnabled(),
            "wait for the measured window to settle before running the guide's clarity check")
        if deferred then
            locked = true
            settle()
            for _, callback in ipairs(pending) do callback() end
            locked = false
            -- Guide can receive REGEN before Core drains its queued layout.
            onboardingFrame.scripts.OnEvent(onboardingFrame, "PLAYER_REGEN_ENABLED")
            coreFrame.scripts.OnEvent(coreFrame, "PLAYER_REGEN_ENABLED")
        else
            settle()
            for _, callback in ipairs(pending) do callback() end
        end
        assert(not addon._displayGeometryTransitionActive, "fixture core transition must finish")
        assert(onboardingFrame.actionButton.enabled,
            "settled standard dual-monitor placement must re-enable Window is positioned without another event or reopening the guide")
        assert(onboardingFrame.page == 4 and addon.SetupPlacement:GetStage() == "SPAN"
            and not onboardingFrame.nextButton.enabled, "settlement must not acknowledge placement or bypass reload/confirmation")
        assert(not onboardingFrame.statusText:GetText():find(addon.L.ONBOARD_STATUS_GEOMETRY_SETTLING, 1, true),
            "completed settlement must remove the stale waiting message")
      end
    end
    -- A Restore/Span cycle must also refresh the guide while retaining the
    -- valid-geometry check on final confirmation.
    pending = {}
    geometry.isSpanned, geometry.topologyStatus, geometry.companionTopology = false, "MISMATCH", false
    coreFrame.scripts.OnEvent(coreFrame, "DISPLAY_SIZE_CHANGED")
    onboardingFrame.scripts.OnEvent(onboardingFrame, "DISPLAY_SIZE_CHANGED")
    settle()
    assert(not onboardingFrame.nextButton.enabled and onboardingFrame.actionButton.enabled
        and onboardingFrame.actionButton:GetText() == addon.L.ONBOARD_RELOAD_UI,
        "Restore must offer another reload while blocking placement confirmation")
    geometry.isSpanned, geometry.topologyStatus, geometry.companionTopology = true, "READY", true
    coreFrame.scripts.OnEvent(coreFrame, "DISPLAY_SIZE_CHANGED")
    onboardingFrame.scripts.OnEvent(onboardingFrame, "DISPLAY_SIZE_CHANGED")
    settle()
    assert(onboardingFrame.actionButton.enabled and not onboardingFrame.nextButton.enabled,
        "respan must restore the action while still requiring the reload checkpoint")
    pending = {}
    coreFrame.scripts.OnEvent(coreFrame, "DISPLAY_SIZE_CHANGED")
    onboardingFrame:Hide()
    local hiddenStatus = onboardingFrame.statusText:GetText()
    settle()
    assert(not onboardingFrame:IsShown() and onboardingFrame.statusText:GetText() == hiddenStatus,
        "geometry settlement must not reopen or update a hidden guide")
    C_Timer.NewTimer, C_Timer.After, InCombatLockdown = oldTimer, oldAfter, oldCombat
    GetCVar, C_CVar = oldGetCVar, oldCCVar
    addon.Viewport.GetMetrics, addon.ApplyFullLayout = oldMetrics, oldApply
    addon.Canvas, addon.RawMouse, addon.RefreshCompanionNoticeState = oldCanvas, oldRawMouse, oldNotice
    print("PASS: standard 2560x1600/1080x1920 guide refreshes after settlement, combat deferral and Restore/Span")
end


-- The first Companion span can be loaded only after the addon reloads.
do
    local original = _G.OffhandCompanionTopology
    local getMetrics = addon.Viewport.GetMetrics
    local method, oldCheckpoint = addon:GetOnboardingSetupMethod(), addon:GetPlacementCheckpoint()
    local oldUI, loadAddon = C_UI, C_AddOns.LoadAddOn
    local reloads = 0
    local metrics = {
        companionTopology=false, topologyStatus="ABSENT", isSpanned=false,
        physicalWidth=4000, physicalHeight=2560,
    }
    addon.Viewport.GetMetrics = function() return metrics end
    local getCVar, cvar, enabled = GetCVar, C_CVar, addon.db.enabled
    local maximize = "0"
    C_CVar = nil
    GetCVar = function(name)
        if name == "gxWindow" then return "1" end
        if name == "gxMaximize" then return maximize end
        return getCVar and getCVar(name)
    end
    addon.db.enabled = false
    _G.OffhandCompanionTopology = nil
    C_AddOns.LoadAddOn = function() error("Companion setup must not load a second addon") end
    C_UI = {Reload=function() reloads=reloads+1 end}
    addon:SetOnboardingSetupMethod("COMPANION")
    addon.SetupPlacement:Reset()
    onboardingFrame:SetPage(3)
    onboardingFrame:Show()
    local verify, check = onboardingFrame.tertiaryActionButton, addon.DisplayCheck
    assert(not verify:IsShown(), "ordinary single-window setup should introduce the test without asking for a result yet")
    maximize = "1"
    onboardingFrame.scripts.OnEvent(onboardingFrame, "CVAR_UPDATE", "gxMaximize")
    assert(verify:IsShown() and verify:IsEnabled() and verify:GetText() == addon.L.DISPLAY_CHECK_TITLE,
        "offer a diagnostic on the Windowed step when a fullscreen window may already have been stretched")
    local checkpoint = addon:GetPlacementCheckpoint()
    verify.scripts.OnClick()
    assert(check.frame:IsShown() and onboardingFrame.page == 3 and not onboardingFrame.nextButton.enabled)
    check.frame.issueButton.scripts.OnClick()
    assert(check.frame.outcomeText:GetText() == addon.L.DISPLAY_CHECK_ISSUE_RESULT,
        "an unrecognized Companion span should still offer its Restore Window instructions")
    check.frame.supportButton.scripts.OnClick()
    assert(check.frame.supportText:IsShown() and check.frame.supportText:GetText():find("Copy Display Diagnostics", 1, true)
        and maximize == "1" and onboardingFrame.page == 3,
        "first-span support must recognize the guide's Companion choice before layout detection")
    check:Close()
    assert(onboardingFrame:IsShown() and addon:GetPlacementCheckpoint() == checkpoint and not addon.db.enabled,
        "reporting blur must leave the display-mode gate, saved checkpoint and viewport unchanged")
    maximize = "0"
    onboardingFrame.scripts.OnEvent(onboardingFrame, "CVAR_UPDATE", "gxMaximize")
    onboardingFrame:SetPage(4)
    assert(verify:IsShown() and verify:IsEnabled(), "players can check clarity before reloading the first Companion span")
    verify.scripts.OnClick()
    assert(check.frame:IsShown() and check.measurements.layout == "SINGLE", "a fresh install has no confirmed plan before reloading")
    check:Close()
    assert(onboardingFrame:GetDialogBounds(metrics) == metrics, "never assume a Mainhand before topology is loaded")
    -- The temporary guide fit must not authorize placement, move the game,
    -- or carry a side override across Restore Window.
    do
        local prior, oldSide, world = addon.Viewport.GetSetupDisplaySizes, addon.db.primaryPosition, WorldFrame
        WorldFrame = nil
        local a, b = {width=2560,height=1440}, {width=2560,height=1440}
        addon.Viewport.GetSetupDisplaySizes = function() return nil, nil, {{width=1440,height=2560},a,b} end
        local m = {isSpanned=false,topologyStatus="ABSENT",physicalWidth=5120,physicalHeight=1440,
            screenWidth=3200,screenHeight=900}
        addon.db.primaryPosition = "RIGHT"
        addon.Viewport.GetMetrics = function() return m end
        local function Center(x,y)
            onboardingFrame:CenterInMainhand()
            local p = onboardingFrame.points.CENTER
            local scale = onboardingFrame:GetScale()
            assert(math.abs(p.x*scale-x)<.01 and math.abs(p.y*scale-y)<.01,
                "the guide must fit on one screen before the first Companion reload")
        end
        -- Review 7: Companion can have the opposite side from the saved
        -- default. The first resize and its retries must use the user's pick.
        m.physicalWidth,m.screenWidth=2560,1600
        onboardingFrame:RefreshPlacementState()
        local picker = onboardingFrame.guideDirectionBar
        assert(picker:IsShown() and not onboardingFrame.dragDirectionBar:IsShown())
        picker.buttons[1].scripts.OnClick()
        assert(onboardingFrame.guideSide=="LEFT" and addon.db.primaryPosition=="RIGHT")
        m.physicalWidth,m.screenWidth=5120,3200
        onboardingFrame.scripts.OnEvent(onboardingFrame, "DISPLAY_SIZE_CHANGED")
        assert(math.abs(onboardingFrame.points.CENTER.x*onboardingFrame:GetScale()-800)<.01)
        Center(800,450)
        assert(not m.isSpanned and addon:GetPlacementCheckpoint()==checkpoint)
        m.physicalWidth,m.screenWidth=2560,1600
        onboardingFrame:CenterInMainhand()
        assert(not onboardingFrame.guideSide)
        addon.db.primaryPosition="LEFT"
        onboardingFrame:RefreshPlacementState()
        picker.buttons[2].scripts.OnClick()
        m.physicalWidth,m.screenWidth=5120,3200
        Center(2400,450)
        addon.db.primaryPosition="RIGHT"
        assert(onboardingFrame.moveGuide:IsShown() and not onboardingFrame.nextButton.enabled)
        onboardingFrame.moveGuide.scripts.OnClick()
        local p = onboardingFrame.points.CENTER
        assert(math.abs(p.x*onboardingFrame:GetScale()-800)<.01)
        verify.scripts.OnClick()
        assert(check.measurements.layout == "SINGLE" and math.abs(check.frame.points.CENTER.x * check.frame:GetScale()-800)<.01,
            "the clarity check must follow the provisional guide without confirming the display")
        check:Close()
        local stub = addon.DisplayIdentify
        assert(loadfile("UI/DisplayIdentify.lua"))("Offhand", addon)
        local pending = addon.DisplayIdentify:GetRegions(m, onboardingFrame)
        assert(#pending==1 and pending[1].unspanned and pending[1].width==1600 and pending[1].x==0,
            "the unconfirmed regions message must stay on the guide screen")
        assert(addon.DisplayIdentify:GetRegions(m)[1].width == UIParent:GetWidth())
        addon.DisplayIdentify = stub
        assert(not m.isSpanned and not m.gameWidth and addon.db.primaryPosition=="RIGHT")
        m.physicalWidth,m.screenWidth=2560,1600
        onboardingFrame:CenterInMainhand()
        assert(not onboardingFrame.moveGuide:IsShown() and not onboardingFrame.guideFlipped)
        addon.db.primaryPosition = "LEFT"
        m.physicalWidth,m.screenWidth=5120,3200
        Center(800,450)
        for index, side in ipairs({"TOP","BOTTOM"}) do
            m.physicalWidth,m.screenWidth,m.physicalHeight,m.screenHeight=2560,1600,1440,900
            onboardingFrame:CenterInMainhand()
            onboardingFrame:RefreshPlacementState()
            assert(picker:IsShown())
            picker.buttons[index+2].scripts.OnClick()
            assert(onboardingFrame.guideSide==side and addon.db.primaryPosition=="LEFT")
            m.physicalHeight,m.screenHeight=2880,1800
            Center(800,side=="TOP" and 1350 or 450)
        end
        m.physicalHeight,m.screenHeight=1440,900
        onboardingFrame:CenterInMainhand()
        assert(not onboardingFrame.guideSide)
        m.physicalWidth,m.screenWidth,m.physicalHeight,m.screenHeight=2560,1600,2880,1800
        addon.db.primaryPosition = "TOP"
        Center(800,1350)
        onboardingFrame.moveGuide.scripts.OnClick()
        Center(800,450)
        m.companionTopology,m.isSpanned,m.gameLeft,m.gameBottom=true,true,0,900
        m.gameRight,m.gameTop,m.gameWidth,m.gameHeight=1600,1800,1600,900
        Center(800,1350)
        assert(not onboardingFrame.moveGuide:IsShown())
        addon.Viewport.GetSetupDisplaySizes,addon.db.primaryPosition,WorldFrame = prior,oldSide,world
        addon.Viewport.GetMetrics = function() return metrics end
        onboardingFrame:CenterInMainhand()
    end
    assert(onboardingFrame.actionButton.enabled and not onboardingFrame.nextButton.enabled,
        "a first span must offer Reload UI without claiming that its topology is known")
    onboardingFrame.actionButton.scripts.OnClick()
    assert(reloads==1 and addon:GetOnboardingResumeStep()==4 and not onboardingFrame.nextButton.enabled)
    assert(loadfile("Core/SetupPlacement.lua"))("Offhand", addon)
    onboardingFrame:SetPage(4)
    assert(onboardingFrame.placementPhase==1 and not onboardingFrame.nextButton.enabled,
        "a reload without a Companion snapshot must never confirm placement")
    onboardingFrame.actionButton.scripts.OnClick()
    assert(reloads==2, "after spanning, the user can retry the reload")
    assert(loadfile("Core/SetupPlacement.lua"))("Offhand", addon)
    metrics = {
        companionTopology=true, topologyStatus="READY", isSpanned=true, companionVersionStatus="MATCH",
        physicalWidth=4000, physicalHeight=2560,
        gamePixelLeft=1440,gamePixelBottom=6,gamePixelWidth=2560,gamePixelHeight=1440,
        workspacePixelLeft=0,workspacePixelBottom=0,workspacePixelWidth=1440,workspacePixelHeight=2560,
        gameLeft=432,gameBottom=1.8,gameRight=1200,gameTop=433.8,gameWidth=768,gameHeight=432,
    }
    onboardingFrame:SetPage(4)
    assert(onboardingFrame.placementPhase==3 and onboardingFrame.nextButton.enabled,
        "the first valid snapshot must unlock confirmation after reload")
    assert(onboardingFrame:GetDialogBounds(metrics) == metrics, "the guide uses the loaded Mainhand bounds")
    addon.Viewport.GetMetrics = getMetrics
    _G.OffhandCompanionTopology, C_UI, C_AddOns.LoadAddOn = original, oldUI, loadAddon
    addon:SetOnboardingSetupMethod(method)
    addon:SetPlacementCheckpoint(oldCheckpoint)
    assert(loadfile("Core/SetupPlacement.lua"))("Offhand", addon)
    GetCVar, C_CVar, addon.db.enabled = getCVar, cvar, enabled
end

-- Unconfirmed independent placement uses the proposed game area only for the guide.
do
    local v = addon.Viewport
    local current, preview, method = v.GetMetrics, v.GetManualPreviewMetrics, addon:GetOnboardingSetupMethod()
    local safe = {isSpanned=false, physicalWidth=3998, physicalHeight=2480}
    local main = {isSpanned=true, gameLeft=360, gameRight=1000, gameBottom=0, gameTop=360,
        gameWidth=640, gameHeight=360, physicalWidth=3998, physicalHeight=2480}
    v.GetMetrics = function() return safe end
    v.GetManualPreviewMetrics = function() return main end
    for _, route in ipairs({"MANUAL", "FANCYZONES"}) do
        addon:SetOnboardingSetupMethod(route)
        onboardingFrame:SetPage(3)
        onboardingFrame:SetPage(4)
        onboardingFrame:Show()
        onboardingFrame:CenterInMainhand()
        local point, scale = onboardingFrame.points.CENTER, onboardingFrame:GetScale()
        assert(math.abs(point.x * scale - 680) < 0.01 and math.abs(point.y * scale - 180) < 0.01)
        assert(onboardingFrame:GetHeight()*scale <= main.gameHeight*0.75 + 0.01)
        assert(onboardingFrame:GetDialogBounds(main)==main and not safe.isSpanned)
    end
    v.GetMetrics, v.GetManualPreviewMetrics = current, preview
    if method then addon:SetOnboardingSetupMethod(method) end
end

-- Use the real guide and wizard callbacks across a simulated UI reload.
do
    addon:SetOnboardingSetupMethod("COMPANION")
    addon.IsGamepadUIEnabled = function() return false end
    local reloads = 0
    C_UI = {Reload = function() reloads = reloads + 1 end}
    local geometry = {
        companionTopology = true, topologyStatus = "READY", isSpanned = true,
        companionVersionStatus = "MATCH", physicalWidth = 4000, physicalHeight = 2560,
        gamePixelLeft = 1440, gamePixelBottom = 0, gamePixelWidth = 2560, gamePixelHeight = 1440,
        workspacePixelLeft = 0, workspacePixelBottom = 0, workspacePixelWidth = 1440, workspacePixelHeight = 2560,
        gameLeft = 1440, gameRight = 4000, gameBottom = 0, gameTop = 1440, gameWidth = 2560,
        workspaceLeft = 0, workspaceRight = 1440, workspaceBottom = 0, workspaceTop = 2560,
    }
    addon.Viewport.GetMetrics = function()
        -- Activation rescales UIParent. Physical monitor identity stays fixed.
        geometry.gameLeft = addon.db.enabled and 720 or 1440
        geometry.gameRight = addon.db.enabled and 2000 or 4000
        geometry.gameWidth = geometry.gameRight - geometry.gameLeft
        return geometry
    end
    addon.db.hudScale = 0.873
    local windows, cv = IsWindowsClient, C_CVar
    IsWindowsClient = function() return true end
    C_CVar = {GetCVar=function(name) return ({gxWindow="1",gxMaximize="0"})[name] end}
    local originalMap = addon.ExpandedMap
    for _, choice in ipairs({"changed", "adjust", "use", "map", "unavailable", "mapChanged", "noHUD"}) do
        local preview = choice == "map" or choice == "unavailable" or choice == "mapChanged"
        local target, opened = {}, 0
        addon.ExpandedMap = preview and {
            MapStartCandidate=function(_, metrics) assert(metrics); return target end,
            OpenSetupMap=function(_, approved)
                assert(addon.db.enabled and approved==target and not addon:IsSetupComplete())
                opened=opened+1
                return choice=="map"
            end,
        } or originalMap
        addon.Wizard:Close()
        OffhandDB.onboarding.setupComplete = false
        addon.db.firstRunComplete = false
        addon:SetEnabled(false)
        addon.SetupPlacement:Reset()
        onboardingFrame:SetPage(4)
        onboardingFrame:Show()
        local before = reloads
        onboardingFrame.actionButton.scripts.OnClick()
        assert(reloads == before + 1 and addon.SetupPlacement:GetStage() == "RELOAD")
        assert(onboardingFrame.modeIllustration.kind == "POSITION" and not addon.db.enabled)
        assert(loadfile("Core/SetupPlacement.lua"))("Offhand", addon)
        onboardingFrame:SetPage(4)
        assert(onboardingFrame.nextButton.enabled and onboardingFrame.nextButton:GetText() == (preview and addon.L.START_FULL or addon.L.QUICK_CONFIRM))
        if preview then assert(onboardingFrame.actionButton:IsShown() and onboardingFrame.actionButton:GetText()==addon.L.START_MAP_CONFIRM) end
        local art = onboardingFrame.modeIllustration
        assert(onboardingFrame.shortRoute)
        assert(art.kind == "PREVIEW" and not art.plan.example and not addon.db.enabled
            and addon.SetupPlacement:GetStage() == "CONFIRM" and addon.db.hudScale == 0.873,
            "review must leave the real viewport, scale and confirmation checkpoint alone")
        assert(onboardingFrame.pageTitle:GetText() == addon.L.QUICK_PENDING
            and onboardingFrame.pageBody:GetText() == string.format(addon.L.QUICK_PENDING_BODY,
                "|cffffbd0aMainhand|r", "|cff26a8c4Offhand|r") .. (preview and "\n\n"..addon.L.START_MAP_CHOICE or ""))
        assert(art.before:IsShown() and art.before:GetText() == addon.L.SETUP_VISUAL_NOW
            and art.caption:GetText() == addon.L.SETUP_VISUAL_PREVIEW
            and not art.legend:GetText():find(addon.L.SETUP_VISUAL_CONFIGURED, 1, true))
        for i = 1, 2 do
            local game, work = art.boxes[i*2-1], art.boxes[i*2]
            assert(game:IsShown() and work:IsShown() and game:GetWidth() > game:GetHeight()
                and work:GetWidth() < work:GetHeight() and game.points.BOTTOMLEFT.x > work.points.BOTTOMLEFT.x,
                "both diagrams must keep the detected portrait workspace to the left of the game")
        end
        assert(art.boxes[1]:GetWidth() == art.boxes[3]:GetWidth() and art.boxes[2]:GetHeight() == art.boxes[4]:GetHeight())
        for _, bar in ipairs(art.bars) do assert(not bar:IsShown(), "no promises about HUD placement") end
        if choice=="map" then
            local projected={isSpanned=true,gameLeft=800,gameRight=3360,gameBottom=0,gameTop=1440,
                workspaceLeft=0,workspaceRight=800,workspaceBottom=360,workspaceTop=1440,
                primaryWorkspaceRegion="a",workspaceRegions={
                    {id="b",x=3360,y=360,width=800,height=1080},{id="a",x=0,y=360,width=800,height=1080}}}
            for _,kind in ipairs({"PREVIEW","HUD","POSITION"}) do
                art:Update(kind,projected)
                assert(art.boxes[5]:IsShown() and art.boxes[5].points.BOTTOMLEFT.x>art.boxes[1].points.BOTTOMLEFT.x)
                assert(art.boxes[2].points.BOTTOMLEFT.x<art.boxes[1].points.BOTTOMLEFT.x)
                assert(art.boxes[7]:IsShown()==(kind~="POSITION"))
                assert(not art.boxes[6]:IsShown() and not art.boxes[8]:IsShown())
            end
            projected.workspaceRegions[3]={id="c",x=3360,y=1440,width=800,height=720}
            art:Update("PREVIEW",projected)
            assert(art.boxes[6]:IsShown() and art.boxes[8]:IsShown())
            assert(art.boxes[6].points.BOTTOMLEFT.y>art.boxes[5].points.BOTTOMLEFT.y)
            onboardingFrame:RefreshPlacementState()
            for i=5,8 do assert(not art.boxes[i]:IsShown(), "clear unused workspace outlines") end
        end
        if choice == "use" then
            local checkpoint, resume = addon:GetPlacementCheckpoint(), addon:GetOnboardingResumeStep()
            local verify = onboardingFrame.tertiaryActionButton
            assert(verify:IsShown() and verify:IsEnabled() and verify:GetText() == addon.L.DISPLAY_CHECK_TITLE,
                "offer the test again after reload while the first span is ready for visual confirmation")
            verify.scripts.OnClick()
            assert(addon.DisplayCheck.frame:IsShown())
            addon.DisplayCheck.frame.passButton.scripts.OnClick()
            assert(addon.DisplayCheck.frame.finishButton:IsShown()
                and addon.DisplayCheck.frame.finishButton:GetText() == addon.L.IDENTIFY_BACK_TO_SETUP)
            addon.DisplayCheck.frame.finishButton.scripts.OnClick()
            assert(onboardingFrame:IsShown() and onboardingFrame.page == 4 and not addon.db.enabled
                and checkpoint == addon:GetPlacementCheckpoint() and resume == addon:GetOnboardingResumeStep()
                and not addon:IsSetupComplete() and reloads == before + 1,
                "a visual result must leave confirmation, reload and saved guide progress to their existing controls")
        end
        if choice == "changed" or choice == "mapChanged" then
            geometry.workspacePixelHeight = geometry.workspacePixelHeight - 128
            local confirm = preview and onboardingFrame.actionButton or onboardingFrame.nextButton
            confirm.scripts.OnClick()
            assert(opened==0)
            assert(not addon.db.enabled and addon.SetupPlacement:GetStage() == "SPAN"
                and not onboardingFrame.nextButton.enabled, "reject a changed workspace on the same canvas")
            assert(art.kind == "POSITION" and not art.before:IsShown() and art.caption.points.TOP,
                "discard the comparison when the monitor plan changes")
        elseif choice == "adjust" then
            onboardingFrame.secondaryActionButton.scripts.OnClick()
            assert(addon.db.enabled and wizardFrame:IsShown() and wizardFrame.step == 3
                and not addon:IsSetupComplete(), "adjustment should open at the seam with scale still available")
        else
            if choice == "noHUD" then wizardFrame.pages[5] = nil end
            local originalTransfer = addon.HUDTransfer
            if choice == "map" then
                -- Live HUD bridges can only resolve the player layout after activation.
                addon.HUDTransfer = {
                    IsAvailable = function() return addon.db.enabled end,
                    ShowPreview = function() error("preview requires a player choice") end,
                    text = {setupDesc = "ELLESMERE_HUD_SETUP_DESC", stage = "SETUP_STAGE_HUD"},
                }
            end
            local confirm = preview and onboardingFrame.actionButton or onboardingFrame.nextButton
            confirm.scripts.OnClick()
            if choice == "map" then
                assert(wizardFrame.totalSteps == 6 and wizardFrame.pages[6]
                    and wizardFrame.mainhandLayoutHelp:GetText():find(addon.L.ELLESMERE_HUD_SETUP_DESC, 1, true),
                    "show the newly active HUD bridge on first confirmation, without Back and Next")
                assert(wizardFrame.shortRoute and wizardFrame.step == 5 and not wizardFrame.progressRail.cells[4]:IsShown())
                addon.HUDTransfer = originalTransfer
            end
            if preview then
                assert(opened==1 and wizardFrame.setupMapOpened==(choice=="map") and reloads==before+1)
            end
            assert(addon.db.enabled and addon.SetupPlacement:GetStage() == "READY")
            if choice == "use" then
                assert(wizardFrame.step == 5 and wizardFrame.progressRail.cells[3].state == "current"
                    and not wizardFrame.progressRail.cells[4]:IsShown()
                    and wizardFrame.progressText:GetText():find(string.format(addon.L.ONBOARD_PROGRESS,3,3),1,true))
            end
            if choice == "noHUD" then
                assert(addon:IsSetupComplete() and not wizardFrame:IsShown(), "finish on clients without HUD setup")
            else
                assert(not addon:IsSetupComplete() and wizardFrame:IsShown() and wizardFrame.step == 5,
                    "let the player choose a HUD layout after confirming placement")
            end
        end
        if choice == "use" or choice == "adjust" then
            local point = wizardFrame.points.CENTER
            assert(math.abs(point.x * wizardFrame:GetScale() - 1360) < 0.01,
                "center the next step using the new Mainhand coordinates after activation")
        end
        assert(addon.db.hudScale == 0.873, "the Companion handoff must preserve the exact saved scale")
    end
    addon.ExpandedMap = originalMap
    IsWindowsClient, C_CVar = windows, cv
    onboardingFrame:SetPage(4)
    assert(onboardingFrame.modeIllustration.kind == "POSITION" and not onboardingFrame.modeIllustration.before:IsShown()
        and onboardingFrame.pageTitle:GetText() == addon.L.QUICK_CHECK
        and onboardingFrame.pageBody:GetText() == addon.L.QUICK_REVIEW, "already active workspaces must not be described as hidden")
    print("PASS: two-click Companion placement, changed workspace, manual adjustment, scale and HUD branches")
end

-- Drive both player-facing entry points. The native request and settlement are
-- controlled separately so the UI cannot mistake its own input for a result.
do
    assert(loadfile("UI/DisplayIdentify.lua"))("Offhand", addon)
    assert(not optPanel.sizeWindowButton, "the confusing Size WoW window settings button must be removed")
    local manager = addon.ManualCanvas
    local estState = {width = 2114, height = 1353, canSeedLayout = true, displays = {
        {index = 1, width = 2560, height = 1440}, {index = 2, width = 1440, height = 2560}}}
    local stagedSide, stagedArrangement
    function manager:GetWindowEstimate(arrangement)
        estState.arrangement = arrangement
        estState.mainIndex, estState.offIndex = 1, 2
        estState.mainWidth, estState.mainHeight = 2560, 1440
        if arrangement == "STACKED" then
            estState.guessWidth, estState.guessHeight = 2560, 4000
        else
            estState.guessWidth, estState.guessHeight = 4000, 2560
        end
        return estState
    end
    function manager:StageWindowLayout(proposal, side)
        stagedSide = proposal and side or nil
        stagedArrangement = proposal and proposal.arrangement or nil
    end

    addon:SetOnboardingSetupMethod("COMPANION")
    addon.SetupPlacement:Reset()
    onboardingFrame:SetPage(4)
    onboardingFrame:Show()
    assert(not onboardingFrame.dragDirectionBar:IsShown() and not addon.ManualDragGuide.shown,
        "Companion setup must not show the manual drag selector or corner arrow")

    addon:SetOnboardingSetupMethod("MANUAL")
    addon.SetupPlacement:Reset()
    onboardingFrame:SetPage(4)
    onboardingFrame:Show()
    assert(onboardingFrame.dragDirectionBar:IsShown() and addon.ManualDragGuide.shown,
        "Manual placement Step 4 must show the inline direction selector and golden corner arrow")
    assert(onboardingFrame.secondaryActionButton:GetText() == addon.L.IDENTIFY_DISPLAYS)
    assert(onboardingFrame.recommendedButton == onboardingFrame.actionButton)
    local body = onboardingFrame.pageBody:GetText()
    assert(body:find("2114×1353", 1, true) and body:find("#2 1440×2560", 1, true)
        and body:find(string.format(addon.L.SETUP_SPAN_SIDE_BY_SIDE, 1, 2, 4000, 2560), 1, true),
        "manual placement shows current window, monitor defaults and combined estimate inline")

    local dirButtons = {}
    for _, btn in ipairs(onboardingFrame.dragDirectionBar.buttons) do
        dirButtons[btn.sideId] = btn
    end
    dirButtons.RIGHT.scripts.OnClick()
    assert(addon.ManualDragGuide.offhandSide == "RIGHT" and addon.ManualDragGuide.frame.arrow.direction == "RIGHT"
        and addon.ManualDragGuide.frame.points.BOTTOMRIGHT and addon.ManualDragGuide.hintFrame:IsShown()
        and stagedSide == "LEFT" and stagedArrangement == "SIDE_BY_SIDE"
        and onboardingFrame.modeIllustration.plan.workspace.x > onboardingFrame.modeIllustration.plan.game.x,
        "choosing Offhand Right must anchor the arrow bottom-right, stage Mainhand Left, and preview Offhand right")

    dirButtons.TOP.scripts.OnClick()
    assert(addon.ManualDragGuide.offhandSide == "TOP" and addon.ManualDragGuide.frame.arrow.direction == "UP"
        and addon.ManualDragGuide.frame.points.TOP and not addon.ManualDragGuide.hintFrame:IsShown()
        and stagedSide == "BOTTOM" and stagedArrangement == "STACKED"
        and onboardingFrame.modeIllustration.plan.workspace.y > onboardingFrame.modeIllustration.plan.game.y,
        "choosing Offhand Above must anchor the arrow top-center, stage Mainhand Bottom, and preview Offhand above")

    dirButtons.BOTTOM.scripts.OnClick()
    assert(addon.ManualDragGuide.offhandSide == "BOTTOM" and addon.ManualDragGuide.frame.arrow.direction == "DOWN"
        and addon.ManualDragGuide.frame.points.BOTTOM and stagedSide == "TOP" and stagedArrangement == "STACKED",
        "choosing Offhand Below must anchor the arrow bottom-center and stage Mainhand Top")

    dirButtons.LEFT.scripts.OnClick()
    assert(addon.ManualDragGuide.offhandSide == "LEFT" and addon.ManualDragGuide.frame.arrow.direction == "LEFT"
        and addon.ManualDragGuide.frame.points.BOTTOMLEFT and addon.ManualDragGuide.hintFrame:IsShown()
        and stagedSide == "RIGHT" and stagedArrangement == "SIDE_BY_SIDE",
        "choosing Offhand Left must anchor the arrow bottom-left and stage Mainhand Right")

    dirButtons.ULTRAWIDE.scripts.OnClick()
    assert(not addon.ManualDragGuide.shown and not stagedSide
        and onboardingFrame.pageBody:GetText():find(addon.L.MANUAL_DRAG_ULTRAWIDE_HINT, 1, true),
        "choosing Ultrawide must hide the corner arrow, clear the multi-monitor draft, and show ultrawide guidance")

    dirButtons.RIGHT.scripts.OnClick()
    estState.width, estState.height = 4000, 2560
    onboardingFrame.scripts.OnEvent(onboardingFrame, "DISPLAY_SIZE_CHANGED")
    assert(addon.ManualDragGuide.shown and addon.ManualDragGuide.ready
        and addon.ManualDragGuide.frame.title:GetText() == addon.L.MANUAL_DRAG_READY_TITLE,
        "DISPLAY_SIZE_CHANGED settling at the spanned size must switch the corner drag indicator to ready")

    InCombatLockdown = function() return true end
    onboardingFrame:RefreshPlacementState()
    assert(not addon.ManualDragGuide.shown, "combat must hide the drag indicator")
    InCombatLockdown = function() return false end
    onboardingFrame:RefreshPlacementState()
    assert(addon.ManualDragGuide.shown)

    onboardingFrame.actionButton.scripts.OnClick()
    assert(not onboardingFrame.dragDirectionBar:IsShown() and not addon.ManualDragGuide.shown,
        "advancing past Phase 1 must hide the inline direction bar and corner arrow")

    addon.SetupPlacement:Reset()
    onboardingFrame:RefreshPlacementState()
    assert(addon.ManualDragGuide.shown)
    onboardingFrame:Hide()
    assert(not addon.ManualDragGuide.shown, "hiding the guide must dismiss the corner arrow")

    -- Regression: selecting Manual on an already-spanned mixed-height canvas must keep
    -- Page 3 centered on Mainhand (never dropping into the top-right void).
    do
        local savedGetMetrics = addon.Viewport.GetMetrics
        local savedGetCompanionTopology = addon.Viewport.GetCompanionTopology
        local savedGetSetupDisplaySizes = addon.Viewport.GetSetupDisplaySizes
        local savedGetPreview = addon.Viewport.GetManualPreviewMetrics
        local savedUiWidth, savedUiHeight = UIParent.GetWidth, UIParent.GetHeight
        local savedWorldFrame = WorldFrame

        UIParent.GetWidth = function() return 4000 end
        UIParent.GetHeight = function() return 2560 end
        local unspannedMetrics = {
            isSpanned = false, companionTopology = false,
            screenWidth = 4000, screenHeight = 2560,
            physicalWidth = 4000, physicalHeight = 2560,
            gameLeft = 0, gameBottom = 0, gameRight = 4000, gameTop = 2560,
            gameWidth = 4000, gameHeight = 2560,
        }
        addon.Viewport.GetMetrics = function() return unspannedMetrics end
        addon.Viewport.GetCompanionTopology = function() return nil, "NONE" end
        addon.Viewport.GetSetupDisplaySizes = function()
            return 4000, 2560, {{index = 1, width = 2560, height = 1440}, {index = 2, width = 1440, height = 2560}}, 2
        end
        WorldFrame = {
            GetRect = function() return 1440, 0, 2560, 1440 end,
            GetEffectiveScale = function() return 1 end,
        }

        addon:SetOnboardingSetupMethod("COMPANION")
        onboardingFrame:SetPage(2)
        onboardingFrame:Show()
        onboardingFrame:SelectMethod("MANUAL")
        assert(onboardingFrame.page == 3)
        local pt, scale = onboardingFrame.points.CENTER, onboardingFrame:GetScale()
        assert(pt and math.abs(pt.x * scale - 2720) < 0.01 and math.abs(pt.y * scale - 720) < 0.01,
            "confined WorldFrame must keep Page 3 centered on bottom-right Mainhand")
        assert((pt.y * scale + onboardingFrame:GetHeight() * scale / 2) <= 1440 + 0.01,
            "Page 3 must stay below the top-right void")

        -- Also verify TOP drag guide avoids the mixed-height void above Mainhand.
        addon.ManualDragGuide:Show(onboardingFrame, "TOP", {width = 4000, height = 2560})
        local topPt = addon.ManualDragGuide.frame.points.TOP
        local dgScale = addon.ManualDragGuide.frame:GetScale()
        assert(topPt and topPt.relPoint == "BOTTOMLEFT" and math.abs(topPt.x * dgScale - 2720) < 0.01
            and topPt.y * dgScale < 1440,
            "TOP drag guide must stay inside Mainhand rather than anchoring into the top void")
        addon.ManualDragGuide:Hide()

        -- With unconfined WorldFrame, active Companion topology still centers Page 3 on Mainhand.
        WorldFrame = {
            GetRect = function() return 0, 0, 4000, 2560 end,
            GetEffectiveScale = function() return 1 end,
        }
        addon.Viewport.GetCompanionTopology = function()
            return {
                schema = 1, mode = "DUAL_DISPLAY", physicalWidth = 4000, physicalHeight = 2560,
                game = {x = 1440, y = 0, width = 2560, height = 1440},
                workspace = {x = 0, y = 0, width = 1440, height = 2560},
            }, "READY"
        end
        onboardingFrame:SetPage(2)
        onboardingFrame:SelectMethod("MANUAL")
        pt, scale = onboardingFrame.points.CENTER, onboardingFrame:GetScale()
        assert(pt and math.abs(pt.x * scale - 2720) < 0.01 and math.abs(pt.y * scale - 720) < 0.01,
            "active Companion topology must keep Page 3 centered on Mainhand even when WorldFrame is full")

        -- Single unspanned window must center on UIParent CENTER on both Page 3 and Page 4.
        UIParent.GetWidth = function() return 2114 end
        UIParent.GetHeight = function() return 1353 end
        unspannedMetrics.screenWidth, unspannedMetrics.screenHeight = 2114, 1353
        unspannedMetrics.physicalWidth, unspannedMetrics.physicalHeight = 2114, 1353
        unspannedMetrics.gameRight, unspannedMetrics.gameTop = 2114, 1353
        unspannedMetrics.gameWidth, unspannedMetrics.gameHeight = 2114, 1353
        WorldFrame = {
            GetRect = function() return 0, 0, 2114, 1353 end,
            GetEffectiveScale = function() return 1 end,
        }
        addon.Viewport.GetCompanionTopology = function() return nil, "NONE" end
        addon.Viewport.GetSetupDisplaySizes = function()
            return 2114, 1353, {{index = 1, width = 2560, height = 1440}, {index = 2, width = 1440, height = 2560}}, 2
        end
        addon.Viewport.GetManualPreviewMetrics = function()
            return {isSpanned = true, gameLeft = 1000, gameRight = 2114, gameBottom = 0, gameTop = 1353,
                gameWidth = 1114, gameHeight = 1353}
        end
        onboardingFrame:SetPage(2)
        onboardingFrame:SelectMethod("MANUAL")
        assert(onboardingFrame.points.CENTER.relPoint == "CENTER",
            "unspanned window on Page 3 must center on UIParent CENTER")
        onboardingFrame:SetPage(4)
        assert(onboardingFrame.points.CENTER.relPoint == "CENTER",
            "single-monitor window on Page 4 must center on UIParent CENTER")

        -- Re-selecting Configure manually from Step 2 after completing placement must restart at Step 1 of 3.
        addon.SetupPlacement:Reset()
        assert(addon:SetOnboardingSetupMethod("MANUAL"))
        assert(addon.SetupPlacement:AcknowledgeSpan() and addon.SetupPlacement:RequestReload())
        assert(loadfile("Core/SetupPlacement.lua"))("Offhand", addon)
        local st, sig = addon.SetupPlacement:GetStage()
        assert(st == "CONFIRM" and addon.SetupPlacement:Confirm(sig))
        assert(addon.SetupPlacement:GetStage() == "READY")
        -- Simulating re-open via Onboarding:Open without re-clicking Step 2 preserves Step 3 of 3.
        onboardingFrame:SetPage(4)
        assert(onboardingFrame.placementPhase == 3,
            "existing completed placement must resume at Step 3 of 3 when opened directly")
        -- Re-clicking Configure manually in Step 2 resets placement back to Step 1 of 3.
        onboardingFrame:SetPage(2)
        onboardingFrame:SelectMethod("MANUAL")
        assert(addon.SetupPlacement:GetStage() == "SPAN",
            "re-selecting MANUAL on Step 2 must reset SetupPlacement back to SPAN")
        onboardingFrame:SetPage(4)
        assert(onboardingFrame.placementPhase == 1 and onboardingFrame.dragDirectionBar:IsShown(),
            "Page 4 after re-selecting MANUAL must start at Step 1 of 3 with dragDirectionBar shown")

        addon.Viewport.GetMetrics = savedGetMetrics
        addon.Viewport.GetCompanionTopology = savedGetCompanionTopology
        addon.Viewport.GetSetupDisplaySizes = savedGetSetupDisplaySizes
        addon.Viewport.GetManualPreviewMetrics = savedGetPreview
        UIParent.GetWidth, UIParent.GetHeight = savedUiWidth, savedUiHeight
        WorldFrame = savedWorldFrame
    end
    print("PASS: inline manual drag direction selector, corner arrow indicator, and onboarding lifecycle")
end

-- Fresh original-Wrath guide, with its selected video mode still reporting one monitor.
do
    GetLocale = function() return "frFR" end
    assert(loadfile("Locales/frFR.lua"))("Offhand", addon)
    addon.isLegacyWrath, addon.clientBuild, addon.isForever, C_Realm = true, "12340", false, nil
    OffhandDB, OffhandCharDB = {onboarding = {}}, {}
    addon.db = {enabled = false}
    WorldFrame, OffhandCompanionTopology, OffhandCoAWindow, OffhandCoAWindowConfirm = nil, nil, nil, nil
    GetPhysicalScreenSize = function() return 1920, 1080 end
    GetCVar = function(name)
        if name == "gxWindow" then return "1" end
        if name == "gxMaximize" then return "0" end
    end
    UIParent:SetSize(768, 432)
    UIParent:SetScale(2.5)
    UIParent.GetEffectiveScale = UIParent.GetScale
    assert(loadfile("Core/Viewport.lua"))("Offhand", addon)
    assert(loadfile("Core/SetupPlacement.lua"))("Offhand", addon)
    assert(loadfile("UI/Onboarding.lua"))("Offhand", addon)
    local createFrame = CreateFrame
    CreateFrame = function(...)
        local frame = createFrame(...)
        frame.shown = true -- Native frames start shown relative to their parent.
        return frame
    end
    addon.Onboarding:Open()
    local guide = OffhandFirstLaunchFrame
    assert(guide.page == 1 and guide.nextButton:GetText() == "Commencer"
        and guide.nextButton:IsShown() and guide.nextButton:IsEnabled())

    -- Test the drawn rectangle in UIParent units, including the real anchor and
    -- the final local scale. A correctly sized window can still straddle the void.
    local function guideRect()
        local point, parent, relative, x, y = guide:GetPoint(1)
        assert(parent == UIParent)
        local scale = guide:GetScale()
        x, y = (x or 0) * scale, (y or 0) * scale
        if relative == "CENTER" then
            x, y = x + UIParent:GetWidth() / 2, y + UIParent:GetHeight() / 2
        elseif relative == "TOPRIGHT" then
            x, y = x + UIParent:GetWidth(), y + UIParent:GetHeight()
        else assert(relative == "BOTTOMLEFT") end
        local width, height = guide:GetWidth() * scale, guide:GetHeight() * scale
        if point == "CENTER" then
            x, y = x + width / 2, y + height / 2
        else
            assert(point == "TOPRIGHT")
        end
        return x - width, y - height, x, y
    end
    local function checkVisible(left, bottom, right, top)
        local l, b, r, t = guideRect()
        assert(l >= left - 0.01 and r <= right + 0.01 and b >= bottom - 0.01 and t <= top + 0.01,
            string.format("French page %d guide/footer [%.1f, %.1f, %.1f, %.1f] outside Mainhand [%d, %d, %d, %d]",
                guide.page, l, b, r, t, left, bottom, right, top))
        if guide.nextButton:IsShown() then
            local nextAnchor = assert(guide.nextButton.points.BOTTOMRIGHT)
            assert(nextAnchor.rel == guide and nextAnchor.y >= 0
                and nextAnchor.y + guide.nextButton:GetHeight() <= guide:GetHeight()
                and nextAnchor.x <= 0 and guide.nextButton:GetWidth() - nextAnchor.x <= guide:GetWidth(),
                "the complete footer action must be clickable inside the fitted guide")
        end
    end
    checkVisible(0, 0, 768, 432)

    -- Span is clicked with Step 1 already open. No new plan can load until
    -- reload, and no event fires. Only the upper part of the old canvas is now
    -- visible: the header is reachable while Begin is cut off.
    guide.GetRight = function() return select(3, guideRect()) / guide:GetScale() end
    guide.GetTop = function() return select(4, guideRect()) / guide:GetScale() end
    guide.GetCenter = function()
        local left, bottom, right, top = guideRect()
        return (left + right) / (2 * guide:GetScale()), (bottom + top) / (2 * guide:GetScale())
    end
    local initialScale = guide:GetScale()
    local _, initialBottom, initialRight, initialTop = guideRect()
    local visibleLeft, visibleBottom = 384, 216
    local footer = guide.nextButton
    assert(initialBottom + (footer.points.BOTTOMRIGHT.y + footer:GetHeight()) * initialScale < visibleBottom)
    local smaller, larger = guide.smallerButton, guide.largerButton
    assert(smaller and larger and smaller:IsShown() and larger:IsShown()
        and smaller:IsEnabled() and not larger:IsEnabled(), "stock Wrath needs reachable guide-size controls")
    assert(smaller:GetParent() == guide.header and larger:GetParent() == guide.header,
        "guide-size controls must remain in the visible header")
    local headerAnchor = guide.header.points.TOPRIGHT
    local headerTop = initialTop + headerAnchor.y * initialScale
    local headerCenter = headerTop - guide.header:GetHeight() * initialScale / 2
    local edge, neighbor = initialRight + headerAnchor.x * initialScale, guide.header
    for _, button in ipairs({guide.closeButton, larger, smaller}) do
        local anchor = button.points.RIGHT
        assert(anchor.rel == neighbor and anchor.relPoint == (neighbor == guide.header and "RIGHT" or "LEFT"))
        local buttonRight = edge + anchor.x * initialScale
        local halfHeight = button:GetHeight() * initialScale / 2
        edge = buttonRight - button:GetWidth() * initialScale
        assert(edge >= visibleLeft and buttonRight <= 768
            and headerCenter - halfHeight >= visibleBottom and headerCenter + halfHeight <= 432,
            "the entire header button must be clickable on the visible physical monitor")
        neighbor = button
    end
    local checkpoint = addon:GetPlacementCheckpoint()
    for _ = 1, 20 do
        if not smaller:IsEnabled() then break end
        local before = guide:GetScale()
        smaller.scripts.OnClick(smaller)
        assert(guide:GetScale() < before, "each enabled minus click must shrink the guide")
    end
    assert(not smaller:IsEnabled() and larger:IsEnabled(), "shrinking must have a lower limit")
    local reduced = guide:GetScale()
    local _, _, right, top = guideRect()
    assert(math.abs(right - initialRight) < 0.01 and math.abs(top - initialTop) < 0.01,
        "keep the visible corner in place so the footer moves toward the player")
    checkVisible(visibleLeft, visibleBottom, 768, 432)
    guide.nextButton.scripts.OnClick()
    assert(guide.page == 2 and guide.actionButton:IsShown(), "the recovered French Begin button must advance")
    checkVisible(visibleLeft, visibleBottom, 768, 432)
    guide.backButton.scripts.OnClick()
    guide:LayoutPage()
    assert(guide.page == 1 and math.abs(guide:GetScale() - reduced) < 0.001,
        "reflow and page navigation must preserve the guide-size choice")
    for _ = 1, 20 do
        if not larger:IsEnabled() then break end
        local before = guide:GetScale()
        larger.scripts.OnClick(larger)
        assert(guide:GetScale() > before, "each enabled plus click must enlarge the guide")
    end
    assert(not larger:IsEnabled() and math.abs(guide:GetScale() - initialScale) < 0.001 and UIParent:GetScale() == 2.5
        and not addon.db.enabled and addon:GetPlacementCheckpoint() == checkpoint and not addon:IsSetupComplete(),
        "guide sizing must stay within automatic fit and leave global scale, layout and setup progress intact")

    -- Companion pads two horizontally aligned 1080p monitors to 16:9.
    -- Its exported rectangles start at bottom-left. The bottom half is a void.
    OffhandCompanionTopology = {schema = 1, mode = "DUAL_DISPLAY", generatedAt = "French guide",
        physicalWidth = 3840, physicalHeight = 2160,
        game = {x = 1920, y = 1080, width = 1920, height = 1080},
        workspace = {x = 0, y = 1080, width = 1920, height = 1080}}
    addon.Viewport:CheckWrathWindow()
    assert(addon.Viewport:GetMetrics().topologyStatus == "MISMATCH" and not addon:GetOnboardingSetupMethod())
    guide.scripts.OnEvent(guide, "DISPLAY_SIZE_CHANGED")
    checkVisible(384, 216, 768, 432)
    addon.UIControls.RefreshDialogFits()
    checkVisible(384, 216, 768, 432)
    guide.nextButton.scripts.OnClick()
    assert(guide.page == 2 and guide.actionButton:IsShown())
    checkVisible(384, 216, 768, 432)
    guide.actionButton.scripts.OnClick()
    guide.actionButton.scripts.OnClick()
    assert(guide.page == 3)
    checkVisible(384, 216, 768, 432)
    guide.nextButton.scripts.OnClick()
    assert(guide.page == 4 and not guide.nextButton:IsEnabled(),
        "fitting a provisional Mainhand must keep Companion placement unconfirmed")
    checkVisible(384, 216, 768, 432)

    local function observe(mode)
        local function sample(serial)
            return {token = "window", layout = OffhandCompanionTopology.generatedAt,
                width = 3840, height = 2160, displayMode = mode, serial = serial}
        end
        OffhandCoAWindow, OffhandCoAWindowConfirm = sample(4), sample(5)
        addon.Viewport:CheckWrathWindow()
        guide.scripts.OnEvent(guide, "DISPLAY_SIZE_CHANGED")
    end
    observe("observed")
    assert(addon.Viewport:GetMetrics().companionTopology, "fresh window evidence must resolve exact Mainhand")
    checkVisible(384, 216, 768, 432)
    guide:SetPage(1)
    smaller.scripts.OnClick(smaller)
    checkVisible(384, 216, 768, 432)
    observe("window-restored")
    assert(addon.Viewport:GetMetrics().topologyStatus == "RESTORED" and guide.points.CENTER.relPoint == "CENTER",
        "Restore must discard the padded placement and center on the single monitor")
    checkVisible(0, 0, 768, 432)
    guide:Hide()
    assert(loadfile("UI/Onboarding.lua"))("Offhand", addon)
    addon.Onboarding:Open()
    guide = OffhandFirstLaunchFrame
    guide:SetPage(1)
    assert(not guide.largerButton:IsEnabled() and math.abs(guide:GetScale() - initialScale) < 0.001,
        "session-only guide sizing must reset after a reload")
    print("PASS: French stock-Wrath guide fits the visible Mainhand at high UI scale on pages 1–4")
end

assert(loadfile("tests/support/setup-navigation.lua"))(addon)
