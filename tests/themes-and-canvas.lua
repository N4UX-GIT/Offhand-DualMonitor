StaticPopupDialogs = {}
-- Test Canvas themes, real-time opacity updates, padded headers, and themed slider handles
local addon = {
    modules = {},
    db = {
        enabled = true,
        seamRedirect = true,
        theme = "CLASSIC",
        trimColor = "GOLD",
        canvasColor = "CHARCOAL",
        canvasAlpha = 0.95,
        savedWorkspacePositions = {}
    }
}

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

local metrics = {
    gameLeft = 1440, gameRight = 4000, gameBottom = 0, gameTop = 1440,
    gameWidth = 2560, gameHeight = 1440, deckWidth = 1440, hudScale = 1,
    screenWidth = 4000, screenHeight = 2560, isSpanned = true,
    physicalWidth = 4000, physicalHeight = 2560,
    gamePixelLeft = 1440, gamePixelBottom = 0, gamePixelWidth = 2560, gamePixelHeight = 1440,
}
addon.Viewport = { GetMetrics = function() return metrics end }
GetPhysicalScreenSize = function() return metrics.screenWidth, metrics.screenHeight end
addon.Print = function() end
addon.ApplyFullLayout = function() end
InCombatLockdown = function() return false end
hooksecurefunc = function() end
UISpecialFrames = {}

local frames = {}
local function makeMockFrame(name, w, h)
    local f = {
        name = name,
        w = w or 100,
        h = h or 100,
        points = {},
        scripts = {},
        shown = true,
        backdrop = nil,
        bgColor = nil,
        borderColor = nil,
    }
    table.insert(frames, f)
    function f:GetName() return self.name end
    function f:GetParent() return self.parent end
    function f:SetSize(width, height) self.w = width; self.h = height end
    function f:GetWidth() return self.w end
    function f:GetHeight() return self.h end
    function f:SetScale(value)self.scale=value end
    function f:GetScale()return self.scale or 1 end
    function f:SetAlpha(value)self.alpha=value end
    function f:GetValue()return self.val end
    function f:GetFontString()if not self.label then self.label=self:CreateFontString()end;self.label:SetText(self:GetText());return self.label end
    function f:SetHeight(height) self.h = height end
    function f:SetWidth(width) self.w = width end
    function f:SetScrollChild(c) self.scrollChild = c end
    function f:SetVerticalScroll(v) self.verticalScroll = v end
    function f:GetVerticalScroll() return self.verticalScroll or 0 end
    function f:SetPoint(pt, relTo, relPt, x, y)
        table.insert(self.points, { point = pt, relTo = relTo, relPt = relPt, x = x, y = y })
    end
    function f:ClearAllPoints() self.points = {} end
    function f:GetPoint(index)
        local p = self.points[index or 1]
        if p then return p.point, p.relTo, p.relPt, p.x, p.y end
    end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:IsShown() return self.shown end
    function f:SetShown(val) self.shown = val end
    function f:SetScript(scriptName, fn) self.scripts[scriptName] = fn end
    function f:SetMovable() end
    function f:SetClampedToScreen() end
    function f:RegisterForDrag() end
    function f:EnableMouse() end
    function f:StartMoving() end
    function f:StopMovingOrSizing() end
    function f:SetBackdrop(bd) self.backdrop = bd end
    function f:SetBackdropColor(r, g, b, a) self.bgColor = { r = r, g = g, b = b, a = a } end
    function f:SetBackdropBorderColor(r, g, b, a) self.borderColor = { r = r, g = g, b = b, a = a } end
    function f:SetFrameStrata() end
    function f:SetFrameLevel() end
    function f:SetText(t) self.text = t end
    function f:GetText() return self.text or "" end
    function f:SetTextColor() end
    function f:SetAutoFocus() end
    function f:SetNumeric() end
    function f:SetMaxLetters() end
    function f:ClearFocus() end
    function f:SetOrientation() end
    function f:SetMinMaxValues() end
    function f:SetValueStep() end
    function f:SetObeyStepOnDrag() end
    function f:SetValue(v) self.val = v end
    function f:SetThumbTexture(t) self.thumb = t end
    function f:SetChecked(c) self.checked = c end
    function f:GetChecked() return self.checked end
    function f:RegisterEvent() end
    function f:SetEnabled(e) self.enabled = e end
    function f:CreateFontString()
        return {
            SetPoint = function() end,
            Show = function(self) self.shown = true end,
            Hide = function(self) self.shown = false end,
            ClearAllPoints=function()end,
            SetText = function(self, t) self.text = t end,
            SetWidth = function() end,
            SetHeight = function(self, height) self.height = height end,
            SetWordWrap = function() end,
            GetText = function(self) return self.text end,
            SetTextColor = function() end,
            SetAlpha = function() end,
            SetJustifyH = function() end,
            SetWidth = function(self, width) self.width = width end,
        }
    end
    function f:CreateTexture()
        return {
            Hide=function()end,Show=function()end,ClearAllPoints=function()end,
            SetAllPoints = function() end,
            SetColorTexture = function(self, ...) self.solidColor = {...} end,
            SetTexture = function(self, t) self.texture = t end,
            SetVertexColor = function(self, r, g, b, a) self.vertexColor = { r = r, g = g, b = b, a = a } end,
            SetSize = function(self, w, h) self.w = w; self.h = h end,
            SetPoint = function() end,
        }
    end
    return f
end

CreateFrame = function(frameType, name, parent, template)
    local f = makeMockFrame(name or ("mock_" .. tostring(#frames + 1)), 200, 200)
    f.template = template
    f.parent = parent
    return f
end

BackdropTemplateMixin = {}
Mixin = function(t, m) end

-- Load Themes and Options
local themesChunk = assert(loadfile("UI/Themes.lua"))
themesChunk("Offhand", addon)

local controlsChunk = assert(loadfile("UI/Controls.lua"))
controlsChunk("Offhand", addon)

assert(loadfile("Core/TopologyDetection.lua"))("Offhand", addon)
assert(loadfile("UI/OptionsActions.lua"))("Offhand", addon)
assert(loadfile("Locales/enUS.lua"))("Offhand",addon)
assert(loadfile("Core/WorkspaceProfiles.lua"))("Offhand",addon)
assert(loadfile("Core/WorkspaceRouting.lua"))("Offhand",addon)
assert(loadfile("Core/WorkspaceScale.lua"))("Offhand",addon)
assert(loadfile("UI/WorkspaceScaleControls.lua"))("Offhand",addon)
assert(loadfile("UI/WorkspaceOptions.lua"))("Offhand",addon)

assert(loadfile("Core/MapScale.lua"))("Offhand", addon)
local optionsChunk = assert(loadfile("UI/Options.lua"))
optionsChunk("Offhand", addon)

-- 1. Test Canvas Palettes and ApplyCanvasTheme
local mockCanvas = makeMockFrame("OffhandCanvasFrame", 1440, 2560)
_G["OffhandCanvasFrame"] = mockCanvas
addon.canvas = mockCanvas

addon.db.canvasColor = "TINKER_SLATE"
addon.db.canvasAlpha = 0.80
addon.Themes:ApplyCanvasTheme(mockCanvas)

assert(mockCanvas.backdrop ~= nil, "Canvas must have a backdrop applied")
assert(mockCanvas.backdrop.tile == true, "Tinker slate canvas must tile")
assert(mockCanvas.backdrop.tileSize == 64, "Canvas tile size must be 64px")
assert(mockCanvas.bgColor ~= nil, "Canvas must have bgColor")
assert(math.abs(mockCanvas.bgColor.a - 0.80) < 0.01, "Canvas opacity must match canvasAlpha (0.80)")
assert(mockCanvas.bgColor.r > 0.08, "Tinker slate r must be vibrant and distinct (> 0.08)")

-- Change to Classic Stone and verify
addon.db.canvasColor = "CLASSIC_STONE"
addon.db.canvasAlpha = 0.50
addon.Themes:ApplyCanvasTheme(mockCanvas)
assert(mockCanvas.backdrop.bgFile:find("UI%-DialogBox%-Background"), "Classic Stone canvas must use Blizzard Dialog Background")
assert(math.abs(mockCanvas.bgColor.a - 0.50) < 0.01, "Canvas opacity must update to 0.50")
do
    local api = addon.API
    addon.isLegacyWrath = true
    addon.API = {IsCoAClient = function() return true end}
    addon.Themes:ApplyCanvasTheme(mockCanvas)
    local fill = mockCanvas.bgTexture.solidColor
    assert(fill[1] < 0.1 and fill[4] == 0.5 and mockCanvas.bgColor.r == 0.72)
    addon.API.IsCoAClient = function() return false end
    addon.Themes:ApplyCanvasTheme(mockCanvas)
    assert(mockCanvas.bgTexture.solidColor[1] == 0.72)
    addon.API, addon.isLegacyWrath = api, nil
end

-- Change to Pure Black and verify
addon.db.canvasColor = "PURE_BLACK"
addon.db.canvasAlpha = 1.00
addon.Themes:ApplyCanvasTheme(mockCanvas)
assert(mockCanvas.backdrop.tile == false, "Pure Black canvas must not tile")
assert(mockCanvas.bgColor.r == 0 and mockCanvas.bgColor.g == 0 and mockCanvas.bgColor.b == 0, "Pure Black must be 0,0,0")

-- Verify Active Theme Border applied to Workspace Canvas
-- A. Classic Warcraft theme with Gold trim
addon.db.theme = "CLASSIC"
addon.db.trimColor = "GOLD"
addon.db.canvasColor = "CLASSIC_STONE"
addon.Themes:ApplyCanvasTheme(mockCanvas)
assert(mockCanvas.backdrop.edgeFile == "Interface\\DialogFrame\\UI-DialogBox-Border", "Classic theme must apply UI-DialogBox-Border to workspace canvas")
assert(mockCanvas.backdrop.edgeSize == 32, "Classic theme edgeSize must be 32")
local function assertTrim(frame, key, strength)
    local color = key == "CUSTOM" and addon.db.customTrimColor or addon.Themes:GetColorPalettes()[key]
    strength = strength or 1
    local border = frame.borderColor
    assert(border.r == color.r * strength and border.g == color.g * strength and border.b == color.b * strength,
        "Rendered trim must match the " .. key .. " swatch")
end
local dialog = makeMockFrame("ThemedDialog", 300, 200)
local settingsWindow = makeMockFrame("OffhandFloatingConfigFrame", 300, 200)
local settingsHeader = addon.Themes:CreateBayHeader(settingsWindow, "Settings")
addon.db.customTrimColor = { r = .25, g = .6, b = .9 }
for _, theme in ipairs({"CLASSIC", "PITCH_BLACK"}) do
    addon.Themes:SetThemePreset(addon.db, theme)
    for _, key in ipairs({"GOLD", "CYAN_GLOW", "EMERALD", "SILVER", "PURE_BLACK", "CUSTOM"}) do
        addon.db.trimColor = key
        addon.Themes:ApplyCanvasTheme(mockCanvas)
        addon.Themes:ApplyBackdrop(dialog)
        addon.Themes:ApplyBackdrop(settingsWindow)
        addon.Themes:UpdateHeader(settingsHeader)
        assertTrim(mockCanvas, key)
        assertTrim(dialog, key)
        assertTrim(settingsWindow, key)
        assertTrim(settingsHeader, key, theme == "CLASSIC" and .47 or 1)
    end
end

-- B. Blizzard Slate theme with Silver trim
addon.db.theme = "BLIZZARD_SLATE"
addon.db.trimColor = "SILVER"
addon.Themes:ApplyCanvasTheme(mockCanvas)
assert(mockCanvas.backdrop.edgeFile == "Interface\\Tooltips\\UI-Tooltip-Border", "Blizzard Slate theme must apply UI-Tooltip-Border to workspace canvas")
assert(mockCanvas.backdrop.edgeSize == 14, "Blizzard Slate edgeSize must be 14")
local pals = addon.Themes:GetColorPalettes()
assert(math.abs(mockCanvas.borderColor.r - pals.SILVER.r) < 0.01, "Blizzard Slate border color must match Silver trim")

-- C. Forged Brass theme with Brass trim
addon.db.theme = "GNOMISH_TINKER"
addon.db.trimColor = "TINKER_BRASS"
addon.Themes:ApplyCanvasTheme(mockCanvas)
assert(mockCanvas.backdrop.edgeFile == "Interface\\DialogFrame\\UI-DialogBox-Border", "Forged Brass must use DialogBox-Border")
assert(math.abs(mockCanvas.borderColor.r - pals.TINKER_BRASS.r) < 0.01, "Forged Brass border color must match Tinker Brass trim")

-- 2. Test BayHeader Padded Dimensions and Anchoring
local mockParent = makeMockFrame("MockParent", 720, 650)
local header = addon.Themes:CreateBayHeader(mockParent, "TEST PADDED HEADER")
assert(header:GetHeight() == 36, "BayHeader height must be 36px for padded breathing room")
local pt = header.points[1]
assert(pt.x == 14 and pt.y == -14, "BayHeader TOPLEFT must be indented (14, -14)")

-- 3. Test Options Panel and Themed Slider Thumbs
local configFrame = addon.Options:CreateFloatingPanel()
assert(configFrame ~= nil, "Options floating panel must be created")
do
    local blackButton
    for _, frame in ipairs(frames) do
        if frame.trimKey == "PURE_BLACK" then blackButton = frame end
    end
    assert(blackButton and blackButton:GetText() == addon.L.CANVAS_BLACK)
    addon.db.canvasColor = "DEEP_BLUE"
    addon.db.customTrimColor = { r = .2, g = .7, b = .1 }
    blackButton.scripts.OnClick()
    assert(blackButton.selected and addon.db.trimColor == "PURE_BLACK")
    assert(addon.db.canvasColor == "DEEP_BLUE" and addon.db.customTrimColor.g == .7)
    local border = mockCanvas.borderColor
    assert(border.r == 0 and border.g == 0 and border.b == 0)
    local r, g, b = addon.UIControls.GetAccent(true)
    assert(r > .7 and g > .7 and b > .7, "Pitch Black controls must stay legible")
end
local dialogs = {}
for _, name in ipairs({"OffhandAddonToolsDialog", "OffhandFirstLaunchFrame", "OffhandSetupWizardFrame",
        "OffhandWhatsNewFrame", "OffhandScaleRecoveryFrame", "OffhandDisplayCheckFrame"}) do
    local window = makeMockFrame(name, 580, 360)
    addon.UIControls.StyleSurface(window, "window")
    dialogs[#dialogs + 1] = {window = window, header = addon.Themes:CreateBayHeader(window, "Title")}
end
do
    local bridgeWindow = makeMockFrame("OffhandBridgeDialog", 580, 360)
    bridgeWindow.uiSettingsBorder = true
    addon.UIControls.StyleSurface(bridgeWindow, "window")
    dialogs[#dialogs + 1] = {window = bridgeWindow, header = addon.Themes:CreateBayHeader(bridgeWindow, "Title")}
end
for _, themeKey in ipairs(addon.Themes:GetThemeList()) do
    addon.Themes:SetThemePreset(addon.db, themeKey)
    addon.Options:UpdateCardThemes()
    local theme = addon.Themes:GetThemeInfo(themeKey)
    assert(configFrame.backdrop.edgeFile == theme.edgeFile and configFrame.backdrop.edgeSize == theme.edgeSize,
        themeKey .. " must apply its border artwork to the settings window after controls refresh")
    for _, dialogParts in ipairs(dialogs) do
        local backdrop = dialogParts.window.backdrop
        assert(backdrop.edgeFile == theme.edgeFile and backdrop.edgeSize == theme.edgeSize and backdrop.insets == theme.insets)
        assertTrim(dialogParts.window, addon.db.trimColor)
        assertTrim(dialogParts.header, addon.db.trimColor, themeKey == "CLASSIC" and .47 or 1)
    end
    local trim = pals[addon.db.trimColor]
    local border = configFrame.borderColor
    assert(border.r == trim.r and border.g == trim.g and border.b == trim.b)
end
-- A player can keep the preset's border artwork while choosing a custom trim.
addon.db.trimColor = "CUSTOM"
addon.db.customTrimColor = {r=.18, g=.67, b=.83}
addon.Options:UpdateCardThemes()
local guideTheme = addon.Themes:GetThemeInfo(addon.db.theme)
for _, parts in ipairs(dialogs) do
    assert(parts.window.backdrop.edgeFile == guideTheme.edgeFile and parts.window.backdrop.edgeSize == guideTheme.edgeSize)
    assertTrim(parts.window, "CUSTOM")
end
assert(addon.WorkspaceOptions.controls.sizing,"Workspace settings omitted region sizing")
assert(configFrame:GetHeight() == 732, "Options floating panel height must be 732px")
local workspace = addon.WorkspaceOptions.controls
local bottom = 0
for _, card in ipairs({workspace.routing, workspace.sizing, workspace.profiles}) do
    assert(card.settingsTab == configFrame.tab6, "Panel controls must share the Panel layout page")
    local _, _, _, _, y = card:GetPoint()
    assert(y and -y >= bottom, "Workspace cards overlap at " .. tostring(card.sectionLabel))
    bottom = -y + card:GetHeight()
end
assert(configFrame.tab6:GetHeight() >= bottom, "Page scroll height omits a workspace card")
assert(workspace.themes.settingsTab == configFrame.tab3 and workspace.profiles.settingsTab == configFrame.tab6,
    "Workspace appearance belongs on Appearance and panel layouts belong on Window placement")
local showPopup = addon.ShowPopup
addon.ShowPopup = function(_, key, title, body)
    assert(key == "OFFHAND_SETTINGS_HELP" and title == addon.L.REGION_SCALE_TITLE and body == addon.L.REGION_SCALE_DETAILS)
end
workspace.sizing.helpButton.scripts.OnClick()
addon.ShowPopup = showPopup
for _, card in ipairs(configFrame.cards) do
    assert(not card.sectionLabel:match("^%d+%."), "Settings navigation should use unnumbered section names")
    assert(card.settingsTab == configFrame.tab5 or card.helpButton, "Settings card is missing contextual help")
end
local settingsScroll = configFrame.scrollFrame
settingsScroll:SetHeight(480)
configFrame.tabButtons[6].scripts.OnClick()
configFrame.sectionButtons[3].scripts.OnClick()
local collapsedOffset = settingsScroll:GetVerticalScroll()
for _, frame in ipairs(frames) do
    if frame.parent == workspace.profiles and frame:GetText() == addon.L.ADVANCED_SHOW then
        frame.scripts.OnClick()
        break
    end
end
local _, _, _, _, presetTop = workspace.profiles:GetPoint()
assert(settingsScroll:GetVerticalScroll() > collapsedOffset
    and -presetTop + workspace.profiles:GetHeight() <= settingsScroll:GetVerticalScroll() + settingsScroll:GetHeight(),
    "Opening Advanced must bring the preset controls into view")

local supportedLocks = 0
local lockText = addon.L and addon.L.LOCK_WORKSPACE_WINDOWS or "LOCK_WORKSPACE_WINDOWS"
for _, frame in ipairs(frames) do
    if frame.Text and frame.Text.text == lockText then
        supportedLocks = supportedLocks + 1
        assert(frame.parent:GetHeight() == 274,
            "supported-client lock controls must keep their full settings section")
    end
end
assert(supportedLocks == 1, "supported clients must retain the existing lock-open control")

-- Change trim color to CYAN_GLOW and check slider thumb tint
addon.db.trimColor = "CYAN_GLOW"
addon.Options:UpdateCardThemes()

local foundThemedSlider = false
for _, f in ipairs(frames) do
    if f.thumb and f.thumb.vertexColor then
        foundThemedSlider = true
        local vc = f.thumb.vertexColor
        assert(vc.r == 0.0 and vc.b == 1.0, "CYAN_GLOW trim must tint slider thumbs to cyan")
    end
end
assert(foundThemedSlider, "Slider thumbs must be registered and themed")

-- Change trim color to GOLD and verify
addon.db.trimColor = "GOLD"
addon.Options:UpdateCardThemes()
for _, f in ipairs(frames) do
    if f.thumb and f.thumb.vertexColor then
        local vc = f.thumb.vertexColor
        assert(vc.r == 1.0 and vc.g == 0.82 and vc.b == 0.0, "GOLD trim must tint slider thumbs to Blizzard gold")
    end
end

-- 4. Test Custom Trim Color
addon.db.trimColor = "CUSTOM"
addon.db.customTrimColor = { r = 0.90, g = 0.10, b = 0.50 }
addon.Options:UpdateCardThemes()
for _, f in ipairs(frames) do
    if f.thumb and f.thumb.vertexColor then
        local vc = f.thumb.vertexColor
        assert(math.abs(vc.r - 0.90) < 0.01 and math.abs(vc.g - 0.10) < 0.01 and math.abs(vc.b - 0.50) < 0.01,
            "CUSTOM trim must tint slider thumbs to user-defined RGB")
    end
end

-- 5. Test Custom Canvas Color
addon.db.canvasColor = "CUSTOM"
addon.db.customCanvasColor = { r = 0.35, g = 0.45, b = 0.55 }
addon.db.canvasAlpha = 0.88
addon.Themes:ApplyCanvasTheme(mockCanvas)
assert(mockCanvas.bgColor ~= nil, "Custom canvas must have bgColor")
assert(math.abs(mockCanvas.bgColor.r - 0.35) < 0.01, "Custom canvas r must match 0.35")
assert(math.abs(mockCanvas.bgColor.g - 0.45) < 0.01, "Custom canvas g must match 0.45")
assert(math.abs(mockCanvas.bgColor.b - 0.55) < 0.01, "Custom canvas b must match 0.55")
assert(math.abs(mockCanvas.bgColor.a - 0.88) < 0.01, "Custom canvas alpha must match 0.88")

print("PASS: Canvas themes, custom color pickers, live opacity, padded header (36px), and themed slider handles verified!")

