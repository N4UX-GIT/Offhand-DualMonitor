StaticPopupDialogs = {}
-- ============================================================================
-- Offhand Slider Stepping, Fixed Text Entry & Drag Debounce Unit Tests
-- ============================================================================

SlashCmdList = {}
local frames = {}
local registeredEvents = {}

local function makeMockFrame(name, w, h)
    local f = {
        name = name,
        w = w or 100,
        h = h or 100,
        points = {},
        scripts = {},
        shown = true,
        val = 0,
        minVal = 0,
        maxVal = 1,
        step = 0.01,
        text = "",
        enabled = true,
    }
    table.insert(frames, f)
    function f:SetSize(width, height) self.w = width; self.h = height end
    function f:GetWidth() return self.w end
    function f:GetHeight() return self.h end
    function f:SetHeight(height) self.h = height end
    function f:SetWidth(width) self.w = width end
    function f:SetScrollChild(c) self.scrollChild = c end
    function f:SetVerticalScroll(v) self.verticalScroll = v end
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
    function f:GetFontString()
        if not f._fontString then f._fontString = { SetWidth = function() end, SetWordWrap = function() end, SetTextColor = function() end } end
        return f._fontString
    end
    function f:GetText() return self.text or "" end
    function f:SetTextColor() end
    function f:SetAutoFocus() end
    function f:SetNumeric() end
    function f:SetMaxLetters() end
    function f:ClearFocus() self.hasFocus = false end
    function f:HasFocus() return self.hasFocus or false end
    function f:HighlightText() end
    function f:SetFontObject() end
    function f:SetJustifyH() end
    function f:SetOrientation() end
    function f:SetMinMaxValues(min, max) self.minVal, self.maxVal = min, max end
    function f:SetValueStep(step) self.step = step end
    function f:SetObeyStepOnDrag() end
    function f:SetValue(v)
        self.val = v
        if self.scripts["OnValueChanged"] then self.scripts["OnValueChanged"](self, v) end
    end
    function f:GetValue() return self.val end
    function f:SetThumbTexture(t) self.thumb = t end
    function f:SetChecked(c) self.checked = c end
    function f:GetChecked() return self.checked end
    function f:SetEnabled(e) self.enabled = e end
    function f:IsEnabled() return self.enabled end
    function f:CreateFontString()
        local label = {
            points = {},
            text = "",
            ClearAllPoints = function(s) s.points = {} end,
            SetPoint = function(s, pt, rel, relPt, x, y) table.insert(s.points, { point = pt, rel = rel, relPt = relPt, x = x, y = y }) end,
            SetText = function(self, t) self.text = t end,
            SetWidth = function() end,
            SetHeight = function(self, height) self.height = height end,
            SetTextHeight = function(self, height) self.textHeight = height end,
            SetWordWrap = function() end,
            GetText = function(self) return self.text or "" end,
            SetTextColor = function() end,
            SetJustifyH = function() end,
            SetWidth = function() end,
        }
        self.labels = self.labels or {}
        table.insert(self.labels, label)
        return label
    end
    function f:CreateTexture()
        return {
            SetAllPoints = function() end,
            SetColorTexture = function() end,
            SetTexture = function(self, t) self.texture = t end,
            SetVertexColor = function(self, r, g, b, a) self.vertexColor = { r = r, g = g, b = b, a = a } end,
            SetSize = function(self, w, h) self.w = w; self.h = h end,
            SetPoint = function() end,
        }
    end
    function f:RegisterEvent(evt) registeredEvents[evt] = true end
    if name then _G[name] = f end
    return f
end

CreateFrame = function(frameType, name, parent, template)
    local f = makeMockFrame(name or ("mock_" .. tostring(#frames + 1)), 200, 200)
    f.type = frameType
    f.parent = parent
    f.template = template
    return f
end

UIParent = CreateFrame("Frame", "UIParent")
UIParent:SetSize(4000, 2560)
function UIParent:GetEffectiveScale() return 1.0 end
function UIParent:GetScale() return 1.0 end
function UIParent:SetScale(s) self.scale = s end
function UIParent:GetLeft() return 0 end
function UIParent:GetRight() return 4000 end
function UIParent:GetTop() return 2560 end
function UIParent:GetBottom() return 0 end

InCombatLockdown = function() return false end
strtrim = function(s) return (s:gsub("^%s*(.-)%s*$", "%1")) end
strsplit = function(delim, str)
    local t = {}
    for part in string.gmatch(str, "[^" .. delim .. "]+") do table.insert(t, part) end
    return unpack(t)
end

local timerCallbacks = {}
C_Timer = {
    After = function(sec, cb)
        table.insert(timerCallbacks, cb)
    end,
    NewTimer = function(sec, cb) return { Cancel = function() end } end,
}

GetPhysicalScreenSize = function() return 4000, 2560 end
GetScreenWidth = function() return 4000 end
GetScreenHeight = function() return 2560 end
GetBuildInfo = function() return "1.15.5", "58238", "Jan 1 2025", 11505 end
hooksecurefunc = function(t, name, fn) end
UISpecialFrames = {}
local cursorX = 0
GetCursorPosition = function() return cursorX, 0 end

-- Load Offhand modules
local addon = { modules = {} }
assert(loadfile("Core/Init.lua"))("Offhand", addon)
assert(loadfile("Core/ClientRuntime.lua"))("Offhand", addon)
assert(loadfile("Core/Config.lua"))("Offhand", addon)
assert(loadfile("Core/Viewport.lua"))("Offhand", addon)
assert(loadfile("Core/HUDCompatibility.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientPolicy.lua"))("Offhand", addon)
assert(loadfile("Core/HUDRecovery.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientFrames.lua"))("Offhand", addon)
assert(loadfile("Core/SeamRedirect.lua"))("Offhand", addon)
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
assert(loadfile("Locales/enUS.lua"))("Offhand", addon)
assert(loadfile("UI/Themes.lua"))("Offhand", addon)
assert(loadfile("UI/Controls.lua"))("Offhand", addon)
assert(loadfile("Core/TopologyDetection.lua"))("Offhand", addon)
assert(loadfile("UI/OptionsActions.lua"))("Offhand", addon)
assert(loadfile("Core/MapScale.lua"))("Offhand", addon)
dofile("tests/support/core-bridges.lua").Load(addon, { "Bridges/OpenMap/Data.lua", "Bridges/OpenMap/Contract.lua",
    "Bridges/OpenMap/Recovery.lua", "Bridges/OpenMap/Map.lua", "Bridges/OpenMap/Init.lua" })
assert(loadfile("UI/Options.lua"))("Offhand", addon)
assert(loadfile("UI/SetupVisuals.lua"))("Offhand", addon)
assert(loadfile("UI/Wizard.lua"))("Offhand", addon)

local layoutAppliedCount = 0
addon.ApplyFullLayout = function()
    layoutAppliedCount = layoutAppliedCount + 1
end

addon.db = {
    enabled = true,
    layoutPreset = "PORTRAIT_LEFT_LANDSCAPE_RIGHT",
    deckWidthRatio = 0.36,
    primaryPosition = "RIGHT",
    aspectRatioMode = "16_9",
    hudScale = 0.70,
    theme = "CLASSIC",
    trimColor = "GOLD",
    canvasColor = "SOLID_BLACK",
    canvasAlpha = 0.95,
    bezelGap = 0,
    workspaceMapScale = 1.0,
    gameBottomPixels = 0,
}

-- ============================================================================
-- 1. Test Offhand.ParseSliderInput
-- ============================================================================
print("--> Testing Offhand.ParseSliderInput smart parser...")
assert(addon.ParseSliderInput ~= nil, "addon.ParseSliderInput must exist")

-- UI Scale parsing (min 0.25, max 1.25, step 0.01, format "%.0f%%")
assert(math.abs(addon:ParseSliderInput("70%", 0.25, 1.25, 0.01, "%.0f%%") - 0.70) < 0.0001, "70% must parse to 0.70")
assert(math.abs(addon:ParseSliderInput("70", 0.25, 1.25, 0.01, "%.0f%%") - 0.70) < 0.0001, "70 must parse to 0.70")
assert(math.abs(addon:ParseSliderInput("0.70", 0.25, 1.25, 0.01, "%.0f%%") - 0.70) < 0.0001, "0.70 must parse to 0.70")
assert(math.abs(addon:ParseSliderInput("0.7", 0.25, 1.25, 0.01, "%.0f%%") - 0.70) < 0.0001, "0.7 must parse to 0.70")
assert(math.abs(addon:ParseSliderInput("25%", 0.25, 1.25, 0.01, "%.0f%%") - 0.25) < 0.0001, "25% must parse to 0.25")
assert(math.abs(addon:ParseSliderInput("125%", 0.25, 1.25, 0.01, "%.0f%%") - 1.25) < 0.0001, "125% must parse to 1.25")
-- Clamping:
assert(math.abs(addon:ParseSliderInput("10%", 0.25, 1.25, 0.01, "%.0f%%") - 0.25) < 0.0001, "Values below 0.25 must clamp to 0.25")
assert(math.abs(addon:ParseSliderInput("150%", 0.25, 1.25, 0.01, "%.0f%%") - 1.25) < 0.0001, "Values above 1.25 must clamp to 1.25")

-- Seam parsing (min 0.15, max 0.80, step 0.005, format "%.1f%%")
assert(math.abs(addon:ParseSliderInput("36.0%", 0.15, 0.80, 0.005, "%.1f%%") - 0.36) < 0.0001, "36.0% must parse to 0.36")
assert(math.abs(addon:ParseSliderInput("36%", 0.15, 0.80, 0.005, "%.1f%%") - 0.36) < 0.0001, "36% must parse to 0.36")
assert(math.abs(addon:ParseSliderInput("36", 0.15, 0.80, 0.005, "%.1f%%") - 0.36) < 0.0001, "36 must parse to 0.36")
assert(math.abs(addon:ParseSliderInput("0.36", 0.15, 0.80, 0.005, "%.1f%%") - 0.36) < 0.0001, "0.36 must parse to 0.36")
assert(math.abs(addon:ParseSliderInput("50.5%", 0.15, 0.80, 0.005, "%.1f%%") - 0.505) < 0.0001, "50.5% must parse to 0.505")
assert(math.abs(addon:ParseSliderInput("50,5%", 0.15, 0.80, 0.005, "%.1f%%") - 0.505) < 0.0001, "decimal-comma percent must not concatenate digits")
assert(math.abs(addon:ParseSliderInput(" 0,505 ", 0.15, 0.80, 0.005, "%.1f%%") - 0.505) < 0.0001, "decimal-comma ratio must retain its scale")
assert(math.abs(addon:ParseSliderInput("1,5", 0.50, 2.50, 0.05, "%.0f%%") - 1.50) < 0.0001, "decimal-comma scale must match a dot decimal")
assert(math.abs(addon:ParseSliderInput("20,5 px", 0, 100, 0.5, "%.1f px") - 20.5) < 0.0001, "decimal-comma non-percent input must preserve units and stepping")
for _, ambiguous in ipairs({ "1,234.5", "1.234,5", "50,,5%", "50..5%" }) do
    assert(addon:ParseSliderInput(ambiguous, 0, 100, 0.5, "%.1f") == nil,
        "ambiguous decimal separators must not mutate a setting: " .. ambiguous)
end

-- Map Scale parsing (min 0.50, max 2.50, step 0.05, format "%.0f%%")
assert(math.abs(addon:ParseSliderInput("150%", 0.50, 2.50, 0.05, "%.0f%%") - 1.50) < 0.0001, "150% must parse to 1.50")
assert(math.abs(addon:ParseSliderInput("150", 0.50, 2.50, 0.05, "%.0f%%") - 1.50) < 0.0001, "150 must parse to 1.50")
assert(math.abs(addon:ParseSliderInput("1.5", 0.50, 2.50, 0.05, "%.0f%%") - 1.50) < 0.0001, "1.5 must parse to 1.50")

-- Bezel Gap parsing (min 0, max 100, step 2, format "%d px")
assert(math.abs(addon:ParseSliderInput("20 px", 0, 100, 2, "%d px") - 20) < 0.0001, "20 px must parse to 20")
assert(math.abs(addon:ParseSliderInput("20", 0, 100, 2, "%d px") - 20) < 0.0001, "20 must parse to 20")
assert(math.abs(addon:ParseSliderInput("21", 0, 100, 2, "%d px") - 22) < 0.0001, "21 with step 2 must round to 22")

-- Invalid input
assert(addon:ParseSliderInput("notanumber", 0, 100, 1, "%d") == nil, "Invalid strings must return nil")
assert(addon:ParseSliderInput("", 0, 100, 1, "%d") == nil, "Empty strings must return nil")
assert(addon:ParseSliderInput(nil, 0, 100, 1, "%d") == nil, "Nil input must return nil")

-- ============================================================================
-- 2. Test Options Panel Sliders (Single-Click Steppers & EditBox)
-- ============================================================================
print("--> Testing Options panel sliders...")
local renderScale, renderWrites, fpsReads, refuseScale = 1, 0, 0, false
GetMinRenderScale = function() return 1/3 end
GetMaxRenderScale = function() return 1 end
C_CVar = {
    GetCVar = function(key) if key == "RenderScale" then return tostring(renderScale) end end,
    SetCVar = function(key, value)
        assert(key == "RenderScale")
        renderWrites = renderWrites + 1
        if refuseScale or tonumber(value) < GetMinRenderScale() - 1e-12
            or tonumber(value) > GetMaxRenderScale() then return false end
        renderScale = tonumber(value)
    end,
}
GetFramerate = function() fpsReads = fpsReads + 1; return 71.6 end
local configFrame = addon.Options:CreateFloatingPanel()
assert(configFrame ~= nil, "Options floating panel must exist")

local sliders = {}
for _, f in ipairs(frames) do
    if f.type == "Slider" and f.btnMinus and f.btnPlus and f.editBox then
        table.insert(sliders, f)
    end
end
assert(#sliders >= 5, string.format("Must have at least 5 enhanced sliders with steppers and editBox, found %d", #sliders))

local hudSlider = nil
for _, s in ipairs(sliders) do
    if s.title and s.title:GetText() and s.title:GetText() == addon.L["SLIDER_HUD_SCALE"] then
        hudSlider = s
        break
    end
end
assert(hudSlider ~= nil, "hudSlider must be found")
assert(hudSlider.btnMinus ~= nil, "hudSlider must have btnMinus")
assert(hudSlider.btnPlus ~= nil, "hudSlider must have btnPlus")
assert(hudSlider.editBox ~= nil, "hudSlider must have editBox")

do
    local world, bubbles
    for _, s in ipairs(sliders) do
        if s.title:GetText() == addon.L.WORLD_TEXT_SCALE then world = s end
        if s.title:GetText() == addon.L.SPEECH_BUBBLE_SCALE then bubbles = s end
    end
    assert(world and world.minVal == 0.25 and world.maxVal == 1.50 and world.step == 0.01,
        "world text must allow 25% through 150% in single percentage points")
    assert(bubbles and bubbles.minVal == 0.50 and bubbles.maxVal == 1.50)
    assert(world:GetValue() == 1 and world.editBox:GetText() == "100%")
    local saved, layouts = addon.db.worldTextScale, layoutAppliedCount
    local card, button, check, sample, nextCard = world.parent
    for _, frame in ipairs(frames) do
        if frame.parent == card then
            if frame:GetText() == addon.L.WORLD_TEXT_PREVIEW then button = frame end
            if frame.Text and frame.Text.text == addon.L.WORLD_TEXT_COMPENSATION then check = frame end
            if frame.type == "Frame" and frame.labels then sample = frame end
        end
        if frame.sectionLabel == addon.L.CARD_GROUP_LOOT then nextCard = frame end
    end
    assert(button and sample and not sample:IsShown(), "World text needs a collapsed inline preview")
    local height, offset = card:GetHeight(), select(5, nextCard:GetPoint())
    local function checkSizes(value)
        local hits = {}
        for _, label in ipairs(sample.labels) do
            if label.textHeight then hits[#hits+1] = label.textHeight end
        end
        assert(#hits == 4 and hits[2] > hits[1] and hits[3] == hits[1] and hits[4] == hits[1])
        assert(math.abs(hits[1] - 36 * value) < 0.001, "Preview must follow the slider")
    end
    button.scripts.OnClick(button)
    assert(sample:IsShown() and button:GetText() == addon.L.WORLD_TEXT_PREVIEW_HIDE)
    assert(card:GetHeight() > height and select(5, nextCard:GetPoint()) == offset - (card:GetHeight() - height))
    assert(addon.db.worldTextScale == saved and addon.db.worldTextCompensation == nil
        and layoutAppliedCount == layouts and renderWrites == 0, "Opening preview must be read-only")
    checkSizes(1)
    addon.db.worldTextScale = 0.50
    world:UpdateText()
    assert(world.editBox:GetText() == "50%" and layouts == layoutAppliedCount)
    addon.Options:RefreshPanel()
    checkSizes(0.50)
    assert(sample.labels[1].text == addon.L.WORLD_TEXT_PREVIEW_NOTE)
    local beforeDrag = layoutAppliedCount
    world.scripts.OnMouseDown(world, "LeftButton")
    cursorX = cursorX - 48
    world.scripts.OnUpdate(world)
    checkSizes(0.40)
    assert(layoutAppliedCount == beforeDrag, "The preview should update before drag release")
    cursorX = cursorX + 48
    world.scripts.OnUpdate(world)
    world.scripts.OnMouseUp(world, "LeftButton")
    checkSizes(0.50)
    world.btnMinus.scripts.OnClick()
    assert(addon.db.worldTextScale == 0.49)
    checkSizes(0.49)
    for _, pair in ipairs({{"40%", 40}, {"25", 25}, {"20%", 25}, {"151%", 150}}) do
        world.editBox:SetText(pair[1])
        world.editBox.scripts.OnEnterPressed(world.editBox)
        assert(addon.db.worldTextScale == pair[2] / 100 and world.editBox:GetText() == pair[2] .. "%")
        checkSizes(pair[2] / 100)
    end
    check:SetChecked(false)
    check.scripts.OnClick(check)
    assert(addon.db.worldTextCompensation == false)
    assert(sample.labels[1].text == addon.L.WORLD_TEXT_PREVIEW_OFF)
    local beforeClose = layoutAppliedCount
    button.scripts.OnClick(button)
    assert(not sample:IsShown() and button:GetText() == addon.L.WORLD_TEXT_PREVIEW)
    assert(card:GetHeight() == height and select(5, nextCard:GetPoint()) == offset)
    world:SetValue(0.40)
    checkSizes(1.50) -- No hidden updates.
    button.scripts.OnClick(button)
    checkSizes(0.40)
    button.scripts.OnClick(button)
    assert(addon.db.worldTextCompensation == false and layoutAppliedCount == beforeClose + 1)
    addon.db.worldTextCompensation = nil
    assert(addon.db.hudScale == 0.70 and bubbles:GetValue() == 1)
    addon.db.worldTextScale, layoutAppliedCount = saved, layouts
    world:UpdateText()
end

do
    local slider, preset, fullScale
    for _, frame in ipairs(frames) do
        if frame.parent and frame.parent.sectionLabel == addon.L.RENDER_SCALE_TITLE then
            if frame.type == "Slider" then slider = frame end
            if frame:GetText() == "85%" then preset = frame end
            if frame:GetText() == "100%" then fullScale = frame end
        end
    end
    assert(slider and preset and fullScale and slider:GetValue() == 1 and renderWrites == 0)
    local card = slider.parent
    card.IsVisible = function() return true end
    layoutAppliedCount = 0
    preset.scripts.OnClick(preset)
    assert(renderScale == .85 and renderWrites == 1 and slider.editBox:GetText() == "85%")
    fullScale.scripts.OnClick(fullScale)
    assert(renderScale == 1 and renderWrites == 2 and slider.editBox:GetText() == "100%")
    local reads = fpsReads
    card.scripts.OnUpdate(card, .25)
    assert(fpsReads == reads)
    renderScale = .95
    card.scripts.OnUpdate(card, .25)
    assert(fpsReads == reads + 1 and slider:GetValue() == .95 and renderWrites == 2)
    slider.dragSurface.scripts.OnMouseDown(slider.dragSurface, "LeftButton")
    cursorX = cursorX - 50
    slider.scripts.OnUpdate(slider, .1)
    assert(renderWrites == 2)
    slider.dragSurface.scripts.OnMouseUp(slider.dragSurface, "LeftButton")
    assert(renderWrites == 3 and renderScale < .95 and layoutAppliedCount == 0)
    local previousPrint, actual = addon.Print, slider.editBox:GetText()
    local message
    addon.Print = function(_, text) message = text end
    refuseScale = true
    slider.editBox:SetText("90%")
    slider.editBox.scripts.OnEnterPressed(slider.editBox)
    assert(message == addon.L.RENDER_SCALE_REFUSED and slider.editBox:GetText() == actual)
    addon.Print = previousPrint
    C_CVar.SetCVar = nil
    assert(not addon.OptionsActions.CreateRenderScaleCard({}, function() error("unsupported card") end))
    cursorX = 0
end

-- Profile changes must refresh the thumb as well as the displayed number.
do
    local value, writes = 0.70, 0
    local control = addon.UIControls.CreateNativeSlider({}, "Refresh", 0.25, 1.25, 0.01,
        function() return value end, function(v) value = v; writes = writes + 1 end, "%.0f%%")
    value = 0.90
    layoutAppliedCount = 0
    control._isCustomDrag, control._pendingApply = true, true
    control:SetScript("OnUpdate", function() error("stale profile drag resumed") end)
    control:UpdateText()
    assert(control:GetValue() == 0.90 and control.editBox:GetText() == "90%"
            and writes == 0 and layoutAppliedCount == 0,
        "source refresh must align rail and field without setters or layout")
    assert(not control._isCustomDrag and not control._pendingApply and not control.scripts.OnUpdate,
        "changed source must cancel old drag state before synchronizing the thumb")
    control.btnPlus.scripts.OnClick()
    assert(math.abs(value - 0.91) < 0.0001, "first step after refresh must use the new profile value")
    addon.UIControls.SetSliderEnabled(control, false)
    value, writes, layoutAppliedCount = 0.55, 0, 0
    control:UpdateText()
    assert(control:GetValue() == 0.55 and control.editBox:GetText() == "55%"
            and writes == 0 and layoutAppliedCount == 0,
        "read-only refresh must also synchronize disabled controls")
end
addon.db.hudScale, addon.db.gameBottomPixels = 0.90, 12
addon.Options:RefreshPanel()
assert(hudSlider:GetValue() == 0.90 and hudSlider.editBox:GetText() == "90%",
    "Settings refresh must synchronize a changed profile's slider")
assert(configFrame.bottomControl.editBox:GetText() == "12",
    "Settings refresh must synchronize the bottom-offset field without a hide/show")
addon.db.gameBottomPixels = 0

hudSlider:SetValue(0.70)
assert(math.abs(addon.db.hudScale - 0.70) < 0.001, "Initial hudScale must be 0.70")
assert(hudSlider.editBox:GetText():find("70%%"), "editBox must show 70%")

layoutAppliedCount = 0
hudSlider.btnMinus.scripts["OnClick"]()
assert(math.abs(addon.db.hudScale - 0.69) < 0.001, "Single click on [-] must decrement by 1% (0.69)")
assert(hudSlider.editBox:GetText():find("69%%"), "editBox must update to 69%")
assert(layoutAppliedCount > 0, "Single-click step must trigger ApplyFullLayout immediately")

layoutAppliedCount = 0
hudSlider.btnPlus.scripts["OnClick"]()
assert(math.abs(addon.db.hudScale - 0.70) < 0.001, "Single click on [+] must increment by 1% (0.70)")
assert(hudSlider.editBox:GetText():find("70%%"), "editBox must update to 70%")
assert(layoutAppliedCount > 0, "Single-click step must trigger ApplyFullLayout immediately")

layoutAppliedCount = 0
hudSlider.editBox:SetText("85%")
hudSlider.editBox.scripts["OnEnterPressed"](hudSlider.editBox)
assert(math.abs(addon.db.hudScale - 0.85) < 0.001, "Typing 85% into EditBox must set hudScale to 0.85")
assert(hudSlider.editBox:GetText():find("85%%"), "editBox must format to 85%")
assert(layoutAppliedCount > 0, "Enter on EditBox must trigger ApplyFullLayout immediately")

hudSlider.editBox:SetText("65")
hudSlider.editBox.scripts["OnEnterPressed"](hudSlider.editBox)
assert(math.abs(addon.db.hudScale - 0.65) < 0.001, "Typing 65 into EditBox must set hudScale to 0.65")
assert(hudSlider.editBox:GetText():find("65%%"), "editBox must format to 65%")

hudSlider.editBox:SetText("0,65")
hudSlider.editBox.scripts.OnEnterPressed(hudSlider.editBox)
assert(math.abs(addon.db.hudScale - 0.65) < 0.001 and hudSlider.editBox:GetText() == "65%",
    "Settings must commit comma decimals through the normal field path")
hudSlider.editBox:SetText("0,6.5")
hudSlider.editBox.scripts.OnEditFocusLost(hudSlider.editBox)
assert(math.abs(addon.db.hudScale - 0.65) < 0.001 and hudSlider.editBox:GetText() == "65%",
    "ambiguous entry must restore the displayed value without changing Settings")

hudSlider.editBox:SetText("0.75")
hudSlider.editBox.scripts["OnEnterPressed"](hudSlider.editBox)
assert(math.abs(addon.db.hudScale - 0.75) < 0.001, "Typing 0.75 into EditBox must set hudScale to 0.75")
assert(hudSlider.editBox:GetText():find("75%%"), "editBox must format to 75%")

-- WoW may not emit OnValueChanged when Enter commits the value already held by
-- the slider. The edit box must still normalize a bare number to its unit.
hudSlider.editBox.hasFocus = true
hudSlider.editBox:SetText("75")
hudSlider.editBox.scripts["OnEnterPressed"](hudSlider.editBox)
assert(hudSlider.editBox:GetText() == "75%", "unchanged typed input must regain its percent suffix")

layoutAppliedCount = 0
timerCallbacks = {}
cursorX = 100
hudSlider.scripts["OnMouseDown"](hudSlider, "LeftButton")
assert(hudSlider._isCustomDrag == true, "Mouse down must initiate _isCustomDrag state")

cursorX = 160
hudSlider.scripts["OnUpdate"](hudSlider)
assert(math.abs(addon.db.hudScale - 0.85) < 0.001,
    "60 physical pixels must move a full-range slider by 10% with the gentler drag curve")

-- During custom drag, OnValueChanged is a no-op (OnUpdate drives display instead)
-- The editBox is updated by the OnUpdate loop, not by OnValueChanged
-- We only verify that layout is NOT applied synchronously
hudSlider.scripts["OnValueChanged"](hudSlider, 0.76)
hudSlider.scripts["OnValueChanged"](hudSlider, 0.77)
hudSlider.scripts["OnValueChanged"](hudSlider, 0.78)
assert(layoutAppliedCount == 0, "ApplyFullLayout must NOT run during drag (OnValueChanged is skipped)")

-- The native Slider can move its thumb after the last custom OnUpdate. Mouse
-- release must commit that displayed value instead of leaving the setting at
-- the previous drag sample until a step button is clicked.
hudSlider.val = 0.90
hudSlider.scripts["OnMouseUp"](hudSlider, "LeftButton")
assert(hudSlider._isCustomDrag == false or hudSlider._isCustomDrag == nil, "Mouse up must end _isCustomDrag state")
assert(math.abs(addon.db.hudScale - 0.90) < 0.001,
    "Mouse up must commit the slider thumb's final displayed value")
assert(layoutAppliedCount == 1, "Mouse up must apply layout exactly once")

-- Closing the window or changing pages during a drag must not leave an OnUpdate
-- controller that resumes from a stale cursor origin when the slider reappears.
cursorX = 100
hudSlider.scripts.OnMouseDown(hudSlider, "LeftButton")
cursorX = 130
hudSlider.scripts.OnUpdate(hudSlider)
local lastSample = addon.db.hudScale
layoutAppliedCount = 0
hudSlider.scripts.OnHide(hudSlider)
assert(not hudSlider._isCustomDrag and not hudSlider.scripts.OnUpdate
        and hudSlider._dragStartX == nil and hudSlider._dragStartVal == nil,
    "hidden settings sliders must discard their drag controller")
assert(addon.db.hudScale == lastSample and layoutAppliedCount == 1,
    "interrupted drag must apply the last sampled setting exactly once")
hudSlider.scripts.OnHide(hudSlider)
hudSlider.scripts.OnMouseUp(hudSlider, "LeftButton")
assert(layoutAppliedCount == 1, "repeated hide or a stale mouse-up must not apply again")

-- A locked rail must also lock its separate children and reject late input.
do
    local stored = addon.db.hudScale
    hudSlider.scripts.OnMouseDown(hudSlider, "LeftButton")
    layoutAppliedCount = 0
    addon.UIControls.SetSliderEnabled(hudSlider, false)
    assert(not hudSlider.enabled and not hudSlider.btnMinus.enabled
            and not hudSlider.btnPlus.enabled and not hudSlider.editBox.enabled,
        "disabling a slider must disable its rail, field and both steppers")
    assert(not hudSlider._isCustomDrag and not hudSlider.scripts.OnUpdate,
        "locking a slider must cancel any active drag")
    hudSlider.btnPlus.scripts.OnClick()
    hudSlider.btnMinus.scripts.OnClick()
    hudSlider.editBox:SetText("45%")
    hudSlider.editBox.scripts.OnEnterPressed(hudSlider.editBox)
    hudSlider.editBox.scripts.OnEditFocusLost(hudSlider.editBox)
    hudSlider.scripts.OnMouseDown(hudSlider, "LeftButton")
    hudSlider.scripts.OnMouseUp(hudSlider, "LeftButton")
    hudSlider:SetValueDirect(0.45)
    assert(addon.db.hudScale == stored and layoutAppliedCount == 0
            and hudSlider.editBox:GetText() == string.format("%.0f%%", stored * 100),
        "late clicks and field commits must not bypass a locked slider")
    addon.UIControls.SetSliderEnabled(hudSlider, true)
    assert(hudSlider.enabled and hudSlider.btnPlus.enabled and hudSlider.editBox.enabled)
    hudSlider.btnPlus.scripts.OnClick()
    assert(addon.db.hudScale > stored and layoutAppliedCount == 1,
        "unlocking must restore normal step-button interaction")
end

-- ============================================================================
-- 3. Test Wizard Sliders (Seam & Scale EditBoxes and Stepping)
-- ============================================================================
print("--> Testing Wizard sliders & text entry...")
local wiz = addon.Wizard:CreateFrame()
assert(wiz ~= nil, "Wizard frame must exist")
assert(wiz.seamSlider ~= nil, "Wizard must have seamSlider")
assert(wiz.scaleSlider ~= nil, "Wizard must have scaleSlider")
assert(wiz.seamEditBox ~= nil, "Wizard must have seamEditBox")
assert(wiz.scaleEditBox ~= nil, "Wizard must have scaleEditBox")
assert(wiz.seamValText ~= nil, "Wizard must have seamValText")
do
    local oldForever, oldViewport = addon.isForever, addon.Viewport
    addon.isForever = true
    addon.Viewport = {GetHUDScale=function() return .64 end}
    for _, pair in ipairs({{hudSlider,hudSlider.editBox},{wiz.scaleSlider,wiz.scaleEditBox}}) do
        local slider, box = unpack(pair)
        local direct = slider.SetValueDirect
        slider.SetValueDirect = addon.UIControls.SelectHUDScale
        slider.val = .64
        box:SetText("64%")
        addon.UIControls.SetHUDScale(nil)
        layoutAppliedCount = 0
        box.scripts.OnEditFocusGained(box)
        box.scripts.OnEditFocusLost(box)
        box.scripts.OnEditFocusGained(box)
        box:SetText("86%")
        box.scripts.OnEscapePressed(box)
        box.scripts.OnEditFocusLost(box)
        assert(not addon.db.hudScaleExplicit and addon.db.hudScale==.70 and layoutAppliedCount==0)
        box.scripts.OnEditFocusGained(box)
        box.scripts.OnEnterPressed(box)
        box.scripts.OnEditFocusLost(box)
        assert(addon.db.hudScaleExplicit and math.abs(addon.db.hudScale-.64)<.00001 and layoutAppliedCount==1)
        box.scripts.OnEditFocusGained(box)
        box:SetText("85%")
        box.scripts.OnEditFocusLost(box)
        assert(math.abs(addon.db.hudScale-.85)<.00001 and layoutAppliedCount==2)
        slider.SetValueDirect = direct
    end
    addon.isForever, addon.Viewport = oldForever, oldViewport
end
assert(wiz.scaleValText ~= nil, "Wizard must have scaleValText")

wiz.seamEditBox:SetText("45%")
wiz.seamEditBox.scripts["OnEnterPressed"](wiz.seamEditBox)
assert(math.abs(addon.db.deckWidthRatio - 0.45) < 0.001, "Wizard seamEditBox must set deckWidthRatio to 0.45")
assert(wiz.seamValText:GetText():find("45%.0%%"), "seamValText must reflect 45.0%")

wiz.seamEditBox:SetText("50,5%")
wiz.seamEditBox.scripts.OnEnterPressed(wiz.seamEditBox)
assert(math.abs(addon.db.deckWidthRatio - 0.505) < 0.001 and wiz.seamEditBox:GetText() == "50.5%",
    "Calibration must commit decimal-comma seam entry without clamping to the maximum")
wiz.seamEditBox:SetText("50,1%")
wiz.seamEditBox.scripts.OnEnterPressed(wiz.seamEditBox)
assert(math.abs(addon.db.deckWidthRatio - 0.501) < 0.00001,
    "seam calibration must accept 0.1 percentage-point precision")
wiz.seamSlider.btnPlus.scripts.OnClick()
assert(math.abs(addon.db.deckWidthRatio - 0.502) < 0.00001,
    "seam step buttons must match typed precision")
for _, value in ipairs({"10%", "90%"}) do
    wiz.seamEditBox:SetText(value)
    wiz.seamEditBox.scripts.OnEnterPressed(wiz.seamEditBox)
    assert(math.abs(addon.db.deckWidthRatio - tonumber(value:sub(1,-2))/100) < 0.00001,
        "seam calibration must cover the full 10%-90% range")
end
wiz.seamEditBox:SetText("50,5%")
wiz.seamEditBox.scripts.OnEnterPressed(wiz.seamEditBox)
wiz.seamEditBox:SetText("50,5.0%")
wiz.seamEditBox.scripts.OnEditFocusLost(wiz.seamEditBox)
assert(math.abs(addon.db.deckWidthRatio - 0.505) < 0.001 and wiz.seamEditBox:GetText() == "50.5%",
    "Calibration must restore invalid mixed-separator entry without changing the seam")

wiz.scaleEditBox:SetText("70%")
wiz.scaleEditBox.scripts["OnEnterPressed"](wiz.scaleEditBox)
assert(math.abs(addon.db.hudScale - 0.70) < 0.001, "Wizard scaleEditBox must set hudScale to 0.70")
assert(wiz.scaleValText:GetText():find("70%%"), "scaleValText must reflect 70%")

layoutAppliedCount = 0
wiz.scaleSlider.scripts["OnMouseDown"](wiz.scaleSlider, "LeftButton")
assert(wiz.scaleSlider._isCustomDrag == true, "Wizard scaleSlider mouse down must set _isCustomDrag")
-- During custom drag, OnValueChanged is a no-op; OnUpdate drives display
wiz.scaleSlider.scripts["OnValueChanged"](wiz.scaleSlider, 0.72)
wiz.scaleSlider.scripts["OnValueChanged"](wiz.scaleSlider, 0.73)
assert(layoutAppliedCount == 0, "Wizard slider drag must not apply layout until mouse up")

wiz.scaleSlider.val = 0.91
wiz.scaleSlider.scripts["OnMouseUp"](wiz.scaleSlider, "LeftButton")
assert(wiz.scaleSlider._isCustomDrag == false or wiz.scaleSlider._isCustomDrag == nil, "Wizard scaleSlider mouse up must clear _isCustomDrag")
assert(layoutAppliedCount == 1, "Wizard scaleSlider mouse up must apply layout")
assert(math.abs(addon.db.hudScale - 0.91) < 0.001 and wiz.scaleEditBox:GetText() == "91%",
    "Wizard release must commit and display the final native thumb value")
wiz.scaleSlider.scripts.OnMouseDown(wiz.scaleSlider, "LeftButton")
layoutAppliedCount = 0
wiz.scaleSlider.scripts.OnHide(wiz.scaleSlider)
assert(not wiz.scaleSlider._isCustomDrag and not wiz.scaleSlider.scripts.OnUpdate
        and layoutAppliedCount == 1,
    "hiding a Wizard scale step must cancel its drag and apply once")
wiz.scaleSlider.scripts.OnMouseUp(wiz.scaleSlider, "LeftButton")
assert(layoutAppliedCount == 1)

do
    local stored = addon.db.deckWidthRatio
    addon.UIControls.SetSliderEnabled(wiz.seamSlider, false)
    layoutAppliedCount = 0
    wiz.seamSlider.btnPlus.scripts.OnClick()
    wiz.seamSlider.btnMinus.scripts.OnClick()
    wiz.seamEditBox:SetText("60%")
    wiz.seamEditBox.scripts.OnEnterPressed(wiz.seamEditBox)
    wiz.seamEditBox.scripts.OnEditFocusLost(wiz.seamEditBox)
    wiz.seamSlider.scripts.OnValueChanged(wiz.seamSlider, 0.60, true)
    wiz.seamSlider.scripts.OnMouseDown(wiz.seamSlider, "LeftButton")
    assert(addon.db.deckWidthRatio == stored and layoutAppliedCount == 0
            and not wiz.seamSlider.isDragging and not wiz.seamSlider.scripts.OnUpdate,
        "Wizard seam fields and steppers must not bypass Companion geometry ownership")
    addon.UIControls.SetSliderEnabled(wiz.seamSlider, true)
end
wiz.seamSlider.scripts.OnMouseDown(wiz.seamSlider, "LeftButton")
wiz.seamSlider.scripts.OnValueChanged(wiz.seamSlider, 0.45, true)
assert(wiz.seamSlider._pendingApply and wiz.seamSlider.scripts.OnUpdate)
layoutAppliedCount = 0
wiz.seamSlider.scripts.OnHide(wiz.seamSlider)
assert(not wiz.seamSlider.isDragging and not wiz.seamSlider._pendingApply
        and not wiz.seamSlider.scripts.OnUpdate and layoutAppliedCount == 1,
    "hiding a Wizard seam step must cancel its deferred apply controller")
wiz.seamSlider.scripts.OnHide(wiz.seamSlider)
assert(layoutAppliedCount == 1)

-- The actual Options bezel slider opts into one shared geometry countdown.
-- All other slider timing assertions above must remain unchanged.
do
    local bezel
    for _,s in ipairs(sliders) do
        if s.title:GetText()==addon.L.SLIDER_BEZEL_GAP then bezel=s end
    end
    assert(bezel and bezel.coalesceGeometryLayout,'Options bezel did not opt into coalescing')
    local function tick(elapsed)
        for _,f in ipairs(frames) do
            if f.scripts.OnUpdate then f.scripts.OnUpdate(f,elapsed) end
        end
    end
    local plus,minus
    for _,f in ipairs(frames) do
        if f.parent==configFrame.bottomControl then
            if f.text=='+1 px' then plus=f end
            if f.text=='-1 px' then minus=f end
        end
    end
    assert(plus and minus,'actual bottom controls missing')
    bezel:SetValueDirect(20); tick(0.3)
    layoutAppliedCount=0
    plus.scripts.OnClick()
    local finalBottom=addon.db.gameBottomPixels
    local frameCount=#frames
    for _=1,1000 do
        bezel.btnPlus.scripts.OnClick()
        bezel.btnMinus.scripts.OnClick()
    end
    assert(#frames==frameCount,'rapid adjustments allocated extra scheduler frames')
    assert(addon.db.bezelGap==20 and bezel.editBox:GetText()=='20 px'
        and addon.db.gameBottomPixels==finalBottom and layoutAppliedCount==0,
        'burst must retain immediate display/state without synchronous layout')
    tick(0.24)
    assert(layoutAppliedCount==0,'geometry applied before the quiet period')
    bezel.btnPlus.scripts.OnClick()
    tick(0.24)
    assert(layoutAppliedCount==0,'new edit did not restart quiet period')
    tick(0.02)
    assert(layoutAppliedCount==1 and addon.db.bezelGap==22,
        'mixed geometry burst must apply final state once')
    tick(1)
    assert(layoutAppliedCount==1,'settled scheduler kept polling/applying')

    -- Repeated upper-limit clicks and focus-loss commits of the same value
    -- must not request another expensive layout.
    bezel:SetValueDirect(100); tick(0.3); layoutAppliedCount=0
    for _=1,20 do bezel.btnPlus.scripts.OnClick() end
    bezel.editBox.scripts.OnEditFocusLost(bezel.editBox)
    tick(1)
    assert(layoutAppliedCount==0,'unchanged/clamped bezel value requested layout')
    bezel.editBox:SetText('26 px')
    bezel.editBox.scripts.OnEnterPressed(bezel.editBox)
    bezel.editBox.scripts.OnEditFocusLost(bezel.editBox)
    bezel.scripts.OnHide(bezel)
    assert(addon.db.bezelGap==26 and layoutAppliedCount==0)
    tick(0.3)
    assert(layoutAppliedCount==1,'typed commit must survive panel hide and apply once')

    -- A step followed by a drag must not fire its old pending layout during
    -- the drag. Release, hide and disabling each preserve its final value.
    layoutAppliedCount=0
    bezel.btnPlus.scripts.OnClick()
    cursorX=0
    bezel.scripts.OnMouseDown(bezel,'LeftButton')
    cursorX=60; tick(1)
    assert(layoutAppliedCount==0,'pending step applied in the middle of bezel drag')
    local dragged=addon.db.bezelGap
    bezel.scripts.OnMouseUp(bezel,'LeftButton')
    bezel.scripts.OnHide(bezel)
    tick(0.3)
    assert(layoutAppliedCount==1 and addon.db.bezelGap==dragged,
        'release/hide lost the final bezel drag value or applied twice')
    layoutAppliedCount=0
    bezel.scripts.OnMouseDown(bezel,'LeftButton')
    cursorX=120; tick(0.1)
    addon.UIControls.SetSliderEnabled(bezel,false)
    tick(0.3)
    assert(layoutAppliedCount==1 and not bezel._isCustomDrag,
        'disabled drag lost its pending geometry')
    addon.UIControls.SetSliderEnabled(bezel,true)

    -- Dispatcher sees latest current state, not a snapshot owned by an old
    -- profile. Topology/profile changes need not cancel the settings countdown.
    layoutAppliedCount=0
    bezel.btnPlus.scripts.OnClick()
    local previousDB=addon.db
    addon.db={bezelGap=72,gameBottomPixels=3}
    local appliedDB
    local oldApply=addon.ApplyFullLayout
    addon.ApplyFullLayout=function(self) appliedDB=self.db; oldApply(self) end
    tick(0.3)
    assert(layoutAppliedCount==1 and appliedDB==addon.db and addon.db.bezelGap==72,
        'queued geometry replayed the old profile')
    addon.ApplyFullLayout=oldApply
    addon.db=previousDB
end
do
    -- Exercise the actual map card callbacks: AUTO must remain a mode and
    -- owner-specific scaling must not dispatch a full layout of other windows.
    local mapSlider, auto, preset
    for _, f in ipairs(frames) do
        if f.type=="Slider" and f.title and f.title:GetText()==addon.L["MAP_SCALE"] then mapSlider=f end
        if f.text==addon.L["BTN_MAP_AUTOFIT"] then auto=auto or f end
    end
    for _, f in ipairs(frames) do
        if f.text=="100%" and f.parent==auto.parent then preset=f end
    end
    assert(mapSlider and auto and preset)
    local previousMap, previousMetrics = WorldMapFrame, addon.Viewport.GetMetrics
    local previousConfigure, previousRestore = addon.Canvas.ConfigureWorldMap, addon.Canvas.RestoreWorkspacePosition
    local previousSide = addon.Canvas.IsFrameOnWorkspace
    local map = {scale=1}
    function map:IsShown() return true end
    function map:IsMaximized() return false end
    function map:GetScale() return self.scale end
    function map:GetEffectiveScale() return self.scale end
    function map:GetWidth() return 1000 end
    function map:GetHeight() return 800 end
    WorldMapFrame=map
    addon.Viewport.GetMetrics=function() return {isSpanned=true,workspaceWidth=1024,workspaceHeight=824} end
    addon.Canvas.IsFrameOnWorkspace=function() return true end
    addon.Canvas.ConfigureWorldMap=function() map.scale=tonumber(addon.db.workspaceMapScale) or 1 end
    addon.Canvas.RestoreWorkspacePosition=function() end
    addon.db.savedMainPositions, addon.db.savedWorkspacePositions = {}, {}
    layoutAppliedCount=0
    addon.UIControls.SetSliderEnabled(mapSlider,true)
    auto.scripts.OnClick()
    assert(addon.db.workspaceMapScale=="AUTO" and auto.selected and mapSlider:GetValue()==1,
        "Auto Fit display synchronization invoked the numeric setter")
    preset.scripts.OnClick()
    assert(addon.db.workspaceMapScale==1 and not auto.selected, "same-value preset failed to leave AUTO mode")
    mapSlider:SetValue(1.25)
    assert(addon.db.workspaceMapScale==1.25 and map.scale==1.25)
    mapSlider.btnPlus.scripts.OnClick()
    assert(addon.db.workspaceMapScale==1.26 and map.scale==1.26, "Native map must step in 1% increments")
    mapSlider.btnMinus.scripts.OnClick()
    assert(layoutAppliedCount==0, "map settings dispatched an unrelated full layout")
    -- Load-after-panel creation: the SAME slider adopts OpenMap's limits,
    -- saved value and actions. A read-only owner refresh must not change prefs.
    local oldOwner = addon.CanvasCompatibility.GetWorldMapExternalOwner
    local oldForever, oldPresentation = addon.isForever, addon.CanvasMapPresentation
    local oldGamepad = addon.IsGamepadUIEnabled
    local oldNamespace, oldAPI, oldDB = OpenMap, OpenMapAPI, OpenMapDB
    local oldAddOns, oldUnitGUID = C_AddOns, UnitGUID
    local openMapEnableState = 2
    UnitGUID = function() return "Player-SettingsFixture" end
    C_AddOns = {
        IsAddOnLoaded = function(name) return name == "OpenMap", name == "OpenMap" end,
        GetAddOnEnableState = function() return openMapEnableState end,
    }
    local ownerDB, writes = {enabled=true,windowScale=1.4}, 0
    local module = {db=ownerDB}
    function module:WindowOptions(options, get, set, off)
        options.windowScale={min=.5,max=1.6,step=.05,disabled=off,
            set=function(info,v) set(info,v); map.scale=v; writes=writes+1 end}
    end
    OpenMap={version="v0.7.5-beta",GetModule=function() return module end}
    OpenMapAPI={major=1,version=4,IsStitched=function() return true end}
    OpenMapDB={worldmap=ownerDB}
    addon.isForever, addon.CanvasMapPresentation = true, nil
    addon.IsGamepadUIEnabled=function() return false end
    addon.CanvasCompatibility.GetWorldMapExternalOwner=function() return "OpenMap" end
    local clearFocus=mapSlider.editBox.ClearFocus
    mapSlider.editBox.ClearFocus=function(self)
        local hadFocus=self.hasFocus
        self.hasFocus=false
        if hadFocus then self.scripts.OnEditFocusLost(self) end
    end
    mapSlider.editBox:SetText("240%")
    mapSlider.editBox.hasFocus=true
    mapSlider.parent.scripts.OnEvent(mapSlider.parent,"ADDON_LOADED","OpenMap")
    assert(mapSlider.maxVal==1.6 and mapSlider.step==.05 and mapSlider:GetValue()==1.4 and writes==0)
    assert(mapSlider.title:GetText():find("OpenMap",1,true) and mapSlider.uiEnabled)
    assert(addon.db.workspaceMapScale==1.25, "owner refresh overwrote native preference")
    local p200
    for _, f in ipairs(frames) do
        if f.parent==mapSlider.parent and f.text=="200%" then p200=f end
    end
    assert(p200 and p200.enabled==false)
    mapSlider.btnPlus.scripts.OnClick()
    assert(ownerDB.windowScale==1.45 and map.scale==1.45)
    mapSlider.editBox:SetText("190%")
    mapSlider.editBox.scripts.OnEnterPressed(mapSlider.editBox)
    assert(ownerDB.windowScale==1.6 and mapSlider:GetValue()==1.6,
        "typed input used the old native range")
    cursorX=0
    mapSlider.dragSurface.scripts.OnMouseDown(mapSlider.dragSurface,"LeftButton")
    cursorX=-300
    mapSlider.scripts.OnUpdate(mapSlider,.016)
    assert(ownerDB.windowScale==1.05, "drag used the previous native range")
    cursorX=-270
    mapSlider.dragSurface.scripts.OnMouseUp(mapSlider.dragSurface,"LeftButton")
    assert(ownerDB.windowScale==1.1, "release must sample the last physical delta")
    mapSlider.editBox.scripts.OnArrowPressed(mapSlider.editBox, "UP")
    assert(ownerDB.windowScale==1.15 and mapSlider.editBox:GetText()=="115%")
    mapSlider.editBox.scripts.OnArrowPressed(mapSlider.editBox, "DOWN")
    assert(ownerDB.windowScale==1.1)
    -- On the 4000px Forever span, a 60px drag delivered 18 cursor units.
    local previousScale = UIParent.GetEffectiveScale
    UIParent.GetEffectiveScale = function() return .3 end
    cursorX=0
    mapSlider.dragSurface.scripts.OnMouseDown(mapSlider.dragSurface,"LeftButton")
    cursorX=18
    mapSlider.dragSurface.scripts.OnMouseUp(mapSlider.dragSurface,"LeftButton")
    UIParent.GetEffectiveScale = previousScale
    assert(ownerDB.windowScale==1.2, "quick drag must use physical travel on a scaled workspace")
    local savedWrites=writes
    ownerDB.windowScale=.9
    mapSlider.parent.scripts.OnShow()
    assert(mapSlider:GetValue()==.9 and writes==savedWrites,
        "OpenMap settings refresh wrote instead of reading its saved scale")
    openMapEnableState = 0
    mapSlider.parent.scripts.OnShow()
    assert(not mapSlider.title:GetText():find("OpenMap", 1, true),
        "a disabled OpenMap must lose its addon-specific settings label")
    mapSlider.dragSurface.scripts.OnMouseDown(mapSlider.dragSurface,"LeftButton")
    addon.CanvasCompatibility.GetWorldMapExternalOwner=oldOwner
    C_AddOns, UnitGUID = oldAddOns, oldUnitGUID
    addon.isForever, addon.CanvasMapPresentation = oldForever, oldPresentation
    addon.IsGamepadUIEnabled=oldGamepad
    mapSlider.parent.scripts.OnShow()
    assert(mapSlider.maxVal==2.5 and mapSlider.step==.01 and mapSlider:GetValue()==1.25 and p200.enabled,
        "slider failed to return to native settings after ownership changed")
    assert(not mapSlider._isCustomDrag, "owner change retained a stale drag")
    mapSlider.dragSurface.scripts.OnMouseUp(mapSlider.dragSurface,"LeftButton")
    assert(writes==savedWrites and layoutAppliedCount==0 and addon.db.workspaceMapScale==1.25)
    mapSlider.editBox.ClearFocus=clearFocus
    OpenMap, OpenMapAPI, OpenMapDB = oldNamespace, oldAPI, oldDB
    WorldMapFrame, addon.Viewport.GetMetrics = previousMap, previousMetrics
    addon.Canvas.ConfigureWorldMap, addon.Canvas.RestoreWorkspacePosition = previousConfigure, previousRestore
    addon.Canvas.IsFrameOnWorkspace=previousSide
end
print("PASS: sliders, text entry, drag behavior and bounded geometry coalescing verified")

