-- Addon-owned presentation, interaction states, scrolling and viewport fitting.
local addon = { db = { trimColor = "GOLD" } }
local function Region()
    local region = { shown = true }
    function region:SetPoint(...) self.point = { ... } end
    function region:ClearAllPoints() self.point = nil end
    function region:SetSize(w, h) self.width, self.height = w, h end
    function region:SetWidth(w) self.width = w end
    function region:SetHeight(h) self.height = h end
    function region:SetWordWrap(wrap) self.wrap = wrap end
    function region:SetJustifyH(value) self.justify = value end
    function region:SetTextColor(...) self.color = { ... } end
    function region:SetColorTexture(...) self.color = { ... } end
    function region:SetVertexColor(...) self.color = { ... } end
    function region:SetTexture(path) self.texture = path end
    function region:SetText(text) self.text = text end
    function region:GetText() return self.text end
    function region:Show() self.shown = true end
    function region:Hide() self.shown = false end
    return region
end
local function Frame(kind, name, parent, template)
    local frame = Region()
    frame.kind, frame.name, frame.parent, frame.template = kind, name, parent, template
    frame.scripts, frame.hooks, frame.enabled = {}, {}, true
    function frame:SetScript(event, callback) self.scripts[event] = callback end
    function frame:HookScript(event, callback)
        self.hooks[event] = self.hooks[event] or {}
        table.insert(self.hooks[event], callback)
    end
    function frame:Fire(event, ...)
        if self.scripts[event] then self.scripts[event](self, ...) end
        for _, callback in ipairs(self.hooks[event] or {}) do callback(self, ...) end
    end
    function frame:SetEnabled(enabled) self.enabled = enabled; self:Fire(enabled and "OnEnable" or "OnDisable") end
    function frame:IsEnabled() return self.enabled end
    function frame:SetChecked(checked) self.checked = checked end
    function frame:GetChecked() return self.checked end
    function frame:CreateFontString() return Region() end
    function frame:CreateTexture() return Region() end
    function frame:SetFontString(text) self.label = text end
    function frame:GetFontString() return self.label end
    function frame:SetBackdrop(backdrop) self.backdrop = backdrop end
    function frame:SetBackdropColor(...) self.background = { ... } end
    function frame:SetBackdropBorderColor(...) self.border = { ... } end
    function frame:SetScale(scale) self.scale = scale; self.scaleWrites = (self.scaleWrites or 0) + 1 end
    function frame:GetScale() return self.scale or 1 end
    function frame:IsShown() return self.shown end
    function frame:GetCenter()
        if self.centerX then return self.centerX / self:GetScale(), self.centerY / self:GetScale() end
    end
    function frame:SetPoint(...)
        self.point = { ... }
        if self.point[1] == "CENTER" and self.point[3] == "BOTTOMLEFT" then
            self.centerX, self.centerY = self.point[4] * self:GetScale(), self.point[5] * self:GetScale()
        end
    end
    function frame:GetWidth() return self.width or 0 end
    function frame:GetHeight() return self.height or 0 end
    function frame:GetScrollChild() return self.child end
    function frame:SetVerticalScroll(offset) self.offset = offset end
    function frame:GetVerticalScroll() return self.offset or 0 end
    function frame:SetValue(value) self.value = value end
    function frame:ClearFocus() self.clearedFocus = true end
    function frame:EnableMouse(enabled) self.mouseEnabled = enabled end
    function frame:EnableKeyboard(enabled) self.keyboardEnabled = enabled end
    function frame:SetMinMaxValues(low, high) self.low, self.high = low, high end
    function frame:EnableMouseWheel(enabled) self.wheel = enabled end
    function frame:SetThumbTexture(texture) self.thumbPath = texture end
    function frame:GetThumbTexture() return self.thumb end
    function frame:GetName() return self.name end
    for _, method in ipairs({ "SetNormalFontObject", "SetHighlightFontObject", "SetDisabledFontObject",
        "SetPushedTextOffset", "SetFontObject", "SetTextInsets", "SetAutoFocus", "LockHighlight", "UnlockHighlight" }) do
        frame[method] = function() end
    end
    return frame
end
CreateFrame = Frame
local nativeFactory = CreateFrame
UIParent = Frame("Frame")
UIParent:SetSize(1920, 1080)
assert(loadfile("UI/Themes.lua"))("Offhand", addon)
assert(loadfile("UI/Controls.lua"))("Offhand", addon)
local ui = addon.UIControls
local button = ui.CreateFrame("Button", nil, UIParent, "UIPanelButtonTemplate")
assert(CreateFrame == nativeFactory, "presentation must never replace the global frame factory")
assert(button.template == "BackdropTemplate" and button:GetFontString().wrap,
    "addon buttons must use flat addon-owned artwork with wrapping labels")
assert(not button.selectionMark.shown)
ui.SetChoiceSelected(button, true)
assert(button.enabled and button.selected and button.selectionMark.shown,
    "selection must have a non-color marker without disabling the choice")
ui.SetChoiceSelected(button, false)
button:Fire("OnEnter")
local hoverShade = button.background[1]
assert(button.uiHover and button.border[1] > button.border[2])
button:Fire("OnMouseDown")
assert(button.background[1] < hoverShade, "press must visibly differ from hover")
button:Fire("OnMouseUp")
assert(button.background[1] == hoverShade)
button:SetEnabled(false)
assert(button:GetFontString().color[1] < 0.5 and button.border[1] == 0.2,
    "disabled actions must lose their active styling")
button:Fire("OnHide")
assert(not button.uiHover and not button.uiPressed, "hidden controls must discard transient state")
ui.SetButtonTextColor(button, 0.2, 0.8, 0.4)
assert(button:GetFontString().color[1] < 0.5, "semantic text colors must not override disabled styling")
button:SetEnabled(true)
button:Fire("OnEnter")
button:Fire("OnMouseDown")
button:Fire("OnMouseUp")
button:Fire("OnLeave")
assert(button:GetFontString().color[1] == 0.2 and button:GetFontString().color[2] == 0.8,
    "hover and press states must retain a palette or custom-color cue")
local close = ui.CreateFrame("Button", nil, UIParent, "UIPanelCloseButton")
assert(close.template == "UIPanelCloseButton" and not close.backdrop,
    "native close controls and unrequested templates must remain untouched")
local input = ui.CreateFrame("EditBox", nil, UIParent, "InputBoxTemplate")
-- Application handlers must coexist with focus styling through HookScript.
local focusEvents = 0
input:SetScript("OnEditFocusGained", function() focusEvents = focusEvents + 1 end)
input:Fire("OnEditFocusGained")
assert(focusEvents == 1 and input.uiFocus and input.border[1] > 0.8)
input:Fire("OnEditFocusLost")
assert(not input.uiFocus and input.border[1] >= .3 and input.border[1] < .5
    and input.border[1] < input.border[2], "unfocused fields retain a visible neutral border")
addon.isLegacyWrath = true
CreateFrame = function(...)
    local legacyFrame = Frame(...)
    legacyFrame.SetEnabled = nil
    function legacyFrame:Enable() self.enabled = true end
    function legacyFrame:Disable() self.enabled = false end
    function legacyFrame:CreateTexture()
        local texture = Region()
        texture.SetColorTexture = nil
        return texture
    end
    return legacyFrame
end
local legacy = ui.CreateFrame("Button", nil, UIParent, "UIPanelButtonTemplate")
legacy:SetEnabled(false)
assert(not legacy:IsEnabled())
legacy:SetEnabled(true)
assert(legacy:IsEnabled())
assert(legacy.template == nil and legacy.backdrop,
    "legacy clients must not require BackdropTemplate")
ui.SetChoiceSelected(legacy, true)
assert(legacy.selectionMark and legacy.selectionMark.shown,
    "legacy selection must retain its non-color cue without SetColorTexture")
CreateFrame = nativeFactory
addon.db.theme = "PITCH_BLACK"
ui.StyleSurface(input, "input")
assert(input.background[1] == 0 and input.background[2] == 0 and input.background[3] == 0)
addon.db.trimColor, addon.db.customTrimColor = "CUSTOM", { r = 0.2, g = 0.8, b = 0.4 }
ui.SetChoiceSelected(button, true)
ui.RefreshStyles()
assert(math.abs(button.border[2] - 0.68) < 0.001, "custom accents must refresh existing widgets")
ui.SetInputFocused(input, true)
ui.RefreshStyles()
assert(input.uiFocus and math.abs(input.border[2] - 0.68) < 0.001,
    "numeric focus borders must follow custom accents and survive theme refresh")
ui.SetInputFocused(input, false)
assert(input.border[1] >= .3 and input.border[1] < .5 and input.border[1] < input.border[2])
local slider = Frame("Slider")
slider.thumb = Region()
ui.StyleSlider(slider)
assert(slider.thumb.texture == "Interface\\Buttons\\WHITE8X8" and slider.thumb.width == 10)
local scroll = Frame("ScrollFrame")
scroll:SetSize(662, 400)
scroll.child = Frame("Frame"); scroll.child:SetSize(662, 1200)
scroll.ScrollBar = Frame("Slider"); scroll.ScrollBar.thumb = Region()
ui.EnableWheelScroll(scroll)
assert(scroll.wheel and scroll.ScrollBar.thumb.width == 8)
do
    local rail = Frame("Slider")
    rail.btnMinus, rail.btnPlus, rail.editBox = Frame("Button"), Frame("Button"), Frame("EditBox")
    rail._isCustomDrag, rail._pendingApply = true, true
    rail:SetScript("OnUpdate", function() error("cancelled drag resumed") end)
    ui.SetSliderEnabled(rail, false)
    assert(not ui.IsSliderEnabled(rail) and not rail.btnPlus:IsEnabled()
            and rail.editBox.clearedFocus and not rail.editBox.keyboardEnabled
            and not rail.scripts.OnUpdate, "slider lock must cover keyboard, mouse and pending work")
    ui.SetSliderEnabled(rail, true)
    assert(ui.IsSliderEnabled(rail) and rail.btnPlus:IsEnabled() and rail.editBox.keyboardEnabled)
    rail.IsEnabled = function() return 0 end
    assert(not ui.IsSliderEnabled(rail), "legacy zero-valued disabled states must not count as enabled")
end
assert(ui.SetScrollOffset(scroll, 10000) == 800 and scroll.ScrollBar.value == 800)
assert(scroll.ScrollBar.high == 800, "restored offsets must not use a previous page's scrollbar range")
scroll:Fire("OnMouseWheel", 1)
assert(scroll.offset == 760 and scroll.ScrollBar.value == 760)
scroll:Fire("OnMouseWheel", -100)
assert(scroll.offset == 800)
assert(ui.SetScrollOffset(scroll, -20) == 0)
assert(ui.EnsureScrollVisible(scroll, 700, 28) == 328,
    "a new selection below the viewport must be revealed with minimal scrolling")
assert(ui.EnsureScrollVisible(scroll, 100, 28) == 100,
    "a new selection above the viewport must be revealed")
assert(ui.EnsureScrollVisible(scroll, 200, 28) == 100,
    "an already visible selection must not move the viewport")
assert(ui.MeasureWrappedText({ GetStringHeight = function() return 37.2 end }, "short", 200) == 38,
    "text layout must prefer measured client metrics and round height upward")
assert(ui.MeasureWrappedText({ GetStringHeight = function() error("unavailable") end }, "one\ntwo", 100) == 30,
    "unavailable metrics must retain explicit line breaks in the fallback")
assert(ui.MeasureWrappedText(nil, "|cffff0000hello|r", 35) == 15,
    "fallback measurement must not count color markup as visible text")
local clippedPopup = { GetStringHeight = function() return 16 end }
local popupCopy = "Title\n\n" .. string.rep("A complete recovery instruction. ", 20)
assert(ui.MeasurePopupText(clippedPopup, popupCopy, 464) > 180,
    "popup sizing must reserve full copy when native metrics report only a clipped line")
assert(ui.MeasurePopupText(nil, "|cffffd100Resume|r", 464) == ui.MeasurePopupText(nil, "Resume", 464),
    "highlight markup must not inflate popup layout")
assert(ui.MeasurePopupText(clippedPopup, popupCopy, 200) > ui.MeasurePopupText(clippedPopup, popupCopy, 464),
    "narrow popup text must reserve more wrapped lines")
local compactText = Region()
compactText.GetStringHeight = function(self)
    assert(self.height == 0 and self.width == 392, "set the new width and clear the previous height before measuring")
    return 26
end
compactText.IsTruncated = function() return false end
assert(ui.FitCompactParagraph(compactText, popupCopy, 392) == 28,
    "complete native metrics must take precedence over the conservative estimate")
compactText.IsTruncated = function() return true end
assert(ui.FitCompactParagraph(compactText, popupCopy, 392) > 180,
    "a clipped measurement must fall back to the full paragraph estimate")
for _, heights in ipairs({ { 18, 190, 42, 26 }, { 45, 450, 90, 50 }, { 18, 40, 42, 0 } }) do
    local guide = ui.GetGuideLayout(unpack(heights))
    local statusTop = guide.height - guide.statusBottom - guide.statusHeight
    local bodyBottom = guide.bodyTop + guide.bodyHeight
    assert(guide.height >= 430 and guide.statusBottom >= 68,
        "setup guide must retain its minimum size and footer separation")
    if guide.actionHeight > 0 then
        local actionTop = guide.height - guide.actionBottom - guide.actionHeight
        assert(bodyBottom + 16 <= actionTop and guide.height - guide.actionBottom + 12 <= statusTop,
            "setup instructions, actions and status text must have explicit non-overlapping gaps")
    else
        assert(bodyBottom + 16 <= statusTop, "pages without actions must still clear the status area")
    end
end
assert(ui.GetWizardLayout(14, 48, 154, 0, 28, 0).height < 454,
    "the EllesmereUI review may fit below the calibration wizard's minimum height")
for _, heights in ipairs({ { 30, 15, 208, 0, 28 }, { 150, 30, 600, 120, 50 } }) do
    local wizard = ui.GetWizardLayout(unpack(heights))
    assert(wizard.progressTop >= 54 + heights[1] + 12
            and wizard.cardTop >= wizard.progressTop + heights[2] + 12,
        "wizard progress and card must clear the introductory text")
    assert(wizard.cardTop + heights[3] + 12
            <= wizard.height - wizard.validationBottom - wizard.validationHeight,
        "wizard validation must not overlap the active card")
    assert(wizard.validationBottom >= 14 + wizard.footerHeight + 12,
        "wizard validation must reserve the full translated footer-button height")
end
local choiceCard = Frame("Frame"); choiceCard:SetSize(662, 1)
choiceCard.title = Region()
choiceCard.title.GetStringHeight = function() return 45 end
choiceCard.sectionLabel = "A wrapped theme heading"
local function Choice(labelHeight, bodyHeight)
    local control = Frame("CheckButton"); control:SetSize(18, 18)
    control.Text = Region()
    control.Text.GetStringHeight = function() return labelHeight end
    control.labelText = "Long translated choice"
    local body = Region()
    body.GetStringHeight = function() return bodyHeight end
    return { radio = control, body = body, text = "Long translated description" }
end
local choices = { Choice(30, 60), Choice(15, 15), Choice(15, 30) }
local measuredHeight = ui.LayoutChoiceDescriptions(choiceCard, choices, 2)
assert(choices[1].radio.point[5] == -65,
    "choice content must begin below a wrapped card heading")
assert(choices[1].body.point[5] == -36 and choices[1].radio.Text.width == 287,
    "description and label widths must follow the bounded column and measured title")
assert(choices[3].radio.point[5] == -(65 + 30 + 6 + 60 + 14),
    "the next row must clear the tallest description in either previous column")
assert(measuredHeight == choiceCard:GetHeight() and measuredHeight == 65 + 110 + 68 + 12,
    "card height must include all expanded rows and bottom padding")
choices[1].radio.Text.GetStringHeight = function() return 15 end
choices[1].body.GetStringHeight = function() return 15 end
assert(ui.LayoutChoiceDescriptions(choiceCard, choices, 2) < measuredHeight,
    "relayout must derive height anew rather than accumulating padding")
-- Exercise every shipped locale dictionary with metric-free controls as well.
-- This establishes bounded columns and row arithmetic, not actual font rendering.
for _, locale in ipairs({ "enUS", "deDE", "esES", "esMX", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
    GetLocale = function() return locale end
    local localized = { L = {} }
    assert(loadfile("Locales/" .. locale .. ".lua"))("Offhand", localized)
    for page = 1, 6 do
        local guide = ui.GetGuideLayout(
            ui.MeasureWrappedText(nil, localized.L["ONBOARD_STEP_" .. page .. "_TITLE"], 612),
            ui.MeasureWrappedText(nil, localized.L["ONBOARD_STEP_" .. page .. "_BODY"], 612),
            ui.MeasureWrappedText(nil, localized.L.ONBOARD_STATUS_MANUAL_CONFIRM, 612), 36)
        assert(guide.bodyTop + guide.bodyHeight + 16
                <= guide.height - guide.actionBottom - guide.actionHeight,
            locale .. ": setup instructions must clear the actions on page " .. page)
    end
    for step = 1, 5 do
        local wizard = ui.GetWizardLayout(
            ui.MeasureWrappedText(nil, localized.L["STEP_" .. step .. "_HELP"], 632), 15,
            ui.MeasureWrappedText(nil, localized.L.WIZARD_STEP_5_BODY, 600) + 100,
            ui.MeasureWrappedText(nil, localized.L.MAINHAND_LAYOUT_SPAN_MISMATCH, 632), 36)
        assert(wizard.cardTop + ui.MeasureWrappedText(nil, localized.L.WIZARD_STEP_5_BODY, 600) + 112
                <= wizard.height - wizard.validationBottom - wizard.validationHeight,
            locale .. ": wizard card and validation regions must remain separated")
    end
    local card = Frame("Frame"); card:SetSize(662, 1)
    card.title, card.sectionLabel = Region(), localized.L.CARD_THEMES
    local entries = {}
    for _, key in ipairs({ "CLASSIC", "SLATE", "OBSIDIAN", "PITCH_BLACK", "TINKER" }) do
        local control = Frame("CheckButton"); control:SetSize(18, 18)
        control.Text, control.labelText = Region(),
            key == "PITCH_BLACK" and localized.L.CANVAS_BLACK or localized.L["THEME_" .. key]
        entries[#entries + 1] = { radio = control, body = Region(), text = localized.L["THEME_" .. key .. "_DESC"] }
    end
    ui.LayoutChoiceDescriptions(card, entries, 2)
    for i, entry in ipairs(entries) do
        local top = -entry.radio.point[5]
        local bottom = top - entry.body.point[5]
            + ui.MeasureWrappedText(entry.body, entry.text, entry.body.width)
        assert(entry.radio.point[4] + 24 + entry.body.width <= 650,
            locale .. ": translated choices must stay in their assigned columns")
        assert(bottom < card:GetHeight(), locale .. ": expanded descriptions must fit the card")
        if entries[i + 2] then
            assert(bottom < -entries[i + 2].radio.point[5], locale .. ": translated rows must not overlap")
        end
    end
end
scroll.child:SetSize(662, 200)
assert(ui.SetScrollOffset(scroll, 300) == 0, "short pages must not scroll beyond content")
local dialog = Frame("Frame"); dialog:SetSize(922, 732)
local scale = ui.FitDialog(dialog, { gameWidth = 800, gameHeight = 600 })
assert(scale < 1 and 922 * scale <= 768 and 732 * scale <= 568,
    "dialog must fit within the game viewport with an edge margin")
assert(ui.FitDialog(dialog, { gameWidth = 2560, gameHeight = 1440 }) == 1,
    "fitting must reset a previous reduction and never enlarge a dialog")
assert(dialog.scale == 1, "resetting fit must write the full scale back to the dialog")
assert(ui.FitDialog(dialog, nil) == 1, "single-screen recovery must use UIParent dimensions")
do
    local settings = Frame("Frame", nil, UIParent)
    settings:SetSize(922, 732)
    settings.GetLeft = function(self) return 100 / self:GetScale() end
    settings.GetTop = function(self) return 1000 / self:GetScale() end
    UIParent.GetEffectiveScale = function() return 0.5 end
    local x, y = 600, 300
    GetCursorPosition = function() return x, y end
    ui.AddSettingsResizeGrip(settings)
    local grip = settings.resizeGrip
    grip:Fire("OnMouseDown", "LeftButton")
    x, y = x + 922 * 0.1, y - 732 * 0.1
    grip:Fire("OnUpdate")
    assert(math.abs(settings:GetScale() - 1.2) < .0001 and settings.point[1] == "TOPLEFT"
        and math.abs(settings.point[4] * settings:GetScale() - 100) < .001
        and math.abs(settings.point[5] * settings:GetScale() - 1000) < .001,
        "drag must follow physical cursor movement with the top-left held fixed")
    assert(addon.db.settingsDialogScale == nil, "a live preview must not write on every frame")
    grip:Fire("OnMouseUp", "LeftButton")
    local saved = addon.db.settingsDialogScale
    assert(math.abs(saved - 1.2) < .0001 and not grip.scripts.OnUpdate, "release must save scale and stop polling")
    assert(ui.FitDialog(settings, { gameWidth = 800, gameHeight = 600 }) < 1
        and addon.db.settingsDialogScale == saved and ui.FitDialog(settings, nil) == saved,
        "a smaller display must temporarily fit the dialog and recover the preferred scale on return")
    grip:Fire("OnMouseDown", "LeftButton")
    x, y = x - 5000, y + 5000
    grip:Fire("OnUpdate")
    grip:Fire("OnHide")
    assert(addon.db.settingsDialogScale == .65 and not grip.scripts.OnUpdate,
        "hiding during a drag must stop it and preserve the readable minimum")
    grip:Fire("OnMouseDown", "LeftButton")
    x, y = x + 5000, y - 5000
    grip:Fire("OnMouseUp", "LeftButton")
    assert(math.abs(settings:GetScale() - 1000 / 732) < .001, "drag cannot extend below the visible edge")
    grip:Fire("OnMouseDown", "RightButton")
    assert(not addon.db.settingsDialogScale and settings:GetScale() == 1,
        "right-click restores the original automatic fit")
    UIParent.GetEffectiveScale, GetCursorPosition = nil, nil
end
local choiceWrites, choiceLayouts, choiceRefreshes = 0, 0, 0
addon.ApplyFullLayout = function() choiceLayouts = choiceLayouts + 1 end
addon.Options = { RefreshPanel = function() choiceRefreshes = choiceRefreshes + 1 end }
local radio = ui.CreateNativeRadioButton(UIParent, "Choice", function() return false end,
    function() choiceWrites = choiceWrites + 1 end)
assert(radio.labelButton, "radio labels must be clickable like checkbox labels")
radio.labelButton:Fire("OnClick")
assert(choiceWrites == 1 and choiceRefreshes == 1)
radio:SetEnabled(false)
radio.labelButton:Fire("OnClick")
assert(choiceWrites == 1, "a disabled radio must reject label clicks even when disabled directly")
ui.SetCheckboxEnabled(radio, false)
assert(not radio.labelButton:IsEnabled(), "disabled radio labels must share their control state")
local checkbox = ui.CreateNativeCheckbox(UIParent, "Toggle", function() return false end,
    function(value) assert(value == true); choiceWrites = choiceWrites + 1 end)
checkbox:SetEnabled(false)
checkbox.labelButton:Fire("OnClick")
assert(choiceWrites == 1 and choiceLayouts == 0, "disabled checkbox labels must not mutate a setting")
checkbox:SetEnabled(true)
checkbox.labelButton:Fire("OnClick")
assert(choiceWrites == 2 and choiceLayouts == 1 and checkbox:GetChecked())
local legacyValue
local legacyCheck = ui.CreateNativeCheckbox(UIParent, "Wrath toggle", function() return false end,
    function(value) legacyValue = value end)
function legacyCheck:GetChecked() return self.checked and 1 or nil end
legacyCheck:SetChecked(true)
legacyCheck:Fire("OnClick")
assert(legacyValue == true, "Wrath numeric checked state must enable a boolean setting")
legacyCheck.labelButton:Fire("OnClick")
assert(legacyValue == false, "Wrath unchecked state must persist as false")
local fitHooks, layouts = 0, 0
addon.ApplyFullLayout = function() layouts = layouts + 1 end
hooksecurefunc = function(owner, method, callback)
    assert(owner == addon and method == "ApplyFullLayout", "only addon layout may be hooked")
    fitHooks = fitHooks + 1
    local original = owner[method]
    owner[method] = function(...) original(...); callback(...) end
end
local fitMetrics = { gameWidth = 800, gameHeight = 600 }
addon.Viewport = { GetMetrics = function() return fitMetrics end }
dialog.centerX, dialog.centerY = 700, 400
local hidden = Frame("Frame"); hidden:SetSize(922, 732); hidden:Hide()
ui.RegisterDialog(dialog)
ui.RegisterDialog(dialog)
ui.RegisterDialog(hidden)
assert(fitHooks == 1, "registering dialogs must never multiply the layout hook")
addon:ApplyFullLayout()
assert(layouts == 1 and dialog.scale < 1 and hidden.scaleWrites == nil,
    "layout changes must refit only visible registered dialogs")
assert(math.abs(dialog.centerX - 700) < 0.001 and math.abs(dialog.centerY - 400) < 0.001,
    "refitting must preserve the dialog's UIParent-space center")
local scaleWrites = dialog.scaleWrites
addon:ApplyFullLayout()
assert(dialog.scaleWrites == scaleWrites and dialog.scripts.OnUpdate == nil,
    "unchanged fits must not rewrite scale or install polling")
fitMetrics = { gameWidth = 1920, gameHeight = 1080 }
addon:ApplyFullLayout()
assert(dialog.scale == 1 and math.abs(dialog.centerX - 700) < 0.001,
    "restoring the viewport must recover full dialog scale without center drift")
print("PASS: addon-owned UI styling, interaction states, wheel limits, scrollbar sync and viewport fitting")
-- Exercise the real workspace option callbacks against the real data modules.
;(function()
    local factory=addon.UIControls.CreateFrame
    local controls={}
    addon.UIControls.CreateFrame=function(...)
        local frame=factory(...);controls[#controls+1]=frame
        frame.SetMaxLetters=function(self,n)self.maxLetters=n end
        return frame
    end
    local region=Region
    local originalFont=UIParent.CreateFontString
    local function font()local f=region();f.SetAlpha=function(self,a)self.alpha=a end;return f end
    local tabs={panels=Frame('Frame'),appearance=Frame('Frame'),profiles=Frame('Frame')}
    local cards={}
    local function card(parent,title,height)
        local frame=Frame('Frame',nil,parent);frame.CreateFontString=font
        cards[#cards+1]=frame;return frame
    end
    addon.L={};assert(loadfile('Locales/enUS.lua'))('Offhand',addon)
    addon.db={enabled=true,savedWorkspacePositions={},savedMainPositions={}}
    local m={isSpanned=true,workspaceRegions={{id='a'},{id='b'}}}
    addon.Viewport={GetMetrics=function()return m end}
    InCombatLockdown=function()return false end
    assert(loadfile('Core/WorkspaceProfiles.lua'))('Offhand',addon)
    assert(loadfile('Core/WorkspaceRouting.lua'))('Offhand',addon)
    assert(loadfile('UI/WorkspaceOptions.lua'))('Offhand',addon)
    local confirm,confirmation
    addon.WorkspaceOptions.Build(tabs,card,{Confirm=function(_,text,fn)confirmation,confirm=text,fn end})
    local ui=addon.WorkspaceOptions
    assert(#cards==3 and ui.controls.picker:GetText():find('Default',1,true),'Workspace cards failed initial refresh')
    local function click(text,parent)
        for _,f in ipairs(controls)do
            if f:GetText()==text and (not parent or f.parent==parent or f.parent.parent==parent)then
                f:Fire('OnClick');return f
            end
        end
        error('Missing action '..text)
    end
    local body=ui.controls.picker.parent
    local collapsed=ui.controls.profiles:GetHeight()
    assert(not body:IsShown(),'Manual preset controls must start collapsed')
    click(addon.L.ADVANCED_SHOW,ui.controls.profiles)
    assert(body:IsShown() and ui.controls.profiles:GetHeight()>collapsed,'Advanced preset controls must expand the card')
    ui.controls.name:SetText('Raid');click(addon.L.WORKSPACE_PROFILE_NEW)
    assert(select(2,addon.WorkspaceProfiles:List())~='default' and ui.controls.picker:GetText():find('Raid',1,true),'Save as new did not select the new profile')
    ui.controls.picker:Fire('OnClick');click(addon.L.PROFILES_BTN_LOAD)
    assert(select(2,addon.WorkspaceProfiles:List())=='default','Profile picker load failed')
    click(addon.L.ADVANCED_HIDE,ui.controls.profiles)
    assert(not body:IsShown() and ui.controls.profiles:GetHeight()==collapsed,'Manual preset controls must collapse cleanly')
    local originalMenu=MenuUtil
    local items
    MenuUtil={CreateContextMenu=function(owner,generate)
        items={}
        generate(owner,{CreateRadio=function(_,label,checked,set,id)
            items[#items+1]={label=label,checked=function()return checked(id)end,select=function()set(id)end}
        end})
    end}
    local panelButton=click(addon.L.WORKSPACE_ROUTE_MAP,ui.controls.routing)
    assert(#items==6 and items[1].checked() and not items[2].checked(),'Panel dropdown must list all six types')
    items[2].select()
    assert(panelButton:GetText():find(addon.L.WORKSPACE_ROUTE_CHARACTER,1,true) and not addon.db.workspacePanelRoutes,
        'Picking a panel must leave its routing rules untouched')
    local routeButton=click(addon.L.WORKSPACE_ROUTE_AUTO,ui.controls.routing)
    assert(#items==4 and items[1].checked(),'Destination dropdown must list the current workspaces')
    items[2].select()
    local expandedRoutingHeight=ui.controls.routing:GetHeight()
    assert(addon.db.workspacePanelRoutes.character=='MAINHAND' and not addon.db.workspacePanelRoutes.map,
        'Destination must update the selected panel only')
    addon.db.savedMainPositions.CharacterFrame={x=10,y=20}
    addon.db.savedMainPositions.WorldMapFrame={x=30,y=40}
    click(addon.L.WORKSPACE_ROUTE_RESET,ui.controls.routing)
    assert(confirm and confirmation:find(addon.L.WORKSPACE_ROUTE_CHARACTER,1,true),
        'Reset confirmation must identify the selected panel')
    panelButton:Fire('OnClick');items[1].select()
    assert(routeButton:GetText():find(addon.L.WORKSPACE_ROUTE_AUTO,1,true),'Panel selection did not refresh its own destination')
    confirm()
    assert(not addon.db.savedMainPositions.CharacterFrame and addon.db.savedMainPositions.WorldMapFrame,
        'Reset must apply to the confirmed panel even if the selection changes')
    MenuUtil=originalMenu
    ui.controls.regions[1].button:Fire('OnClick')
    assert(addon.db.workspaceRegionThemes.a.theme=='CLASSIC' and not addon.db.workspaceRegionThemes.b,'Region theme choice leaked')
    ui.controls.regions[1].media:Fire('OnClick')
    ui.controls.regions[2].media:Fire('OnClick');ui.controls.regions[2].media:Fire('OnClick')
    ui.controls.regions[2].fit:Fire('OnClick')
    assert(addon.db.workspaceRegionThemes.a.userMediaMode=='THEME'
        and addon.db.workspaceRegionThemes.b.userMediaMode=='IMAGE'
        and addon.db.workspaceRegionThemes.b.userMediaFitMode=='PACKAGE','Region background controls failed')
    m.workspaceRegions={};ui:Refresh()
    assert(not routeButton.parent:IsShown() and ui.controls.routing:GetHeight()<expandedRoutingHeight,
        'Panel opening rules must collapse to guidance outside a custom layout')
    assert(not ui.controls.regions[1].button:IsEnabled() and not ui.controls.regions[2].button:IsEnabled()
        and not ui.controls.regions[1].button:IsShown() and not ui.controls.regions[2].button:IsShown(),
        'Unavailable regions must collapse to the setup instructions')
    assert(not ui.controls.regions[1].media:IsEnabled() and not ui.controls.regions[2].fit:IsEnabled(),'Unavailable region image controls remained editable')
    addon.db.workspaceProfiles.version=99;ui:Refresh();ui.controls.picker:Fire('OnClick')
    assert(addon.db.workspaceProfiles.version==99,'Malformed/future picker overwrote data')
    addon.UIControls.CreateFrame=factory
end)()
print('PASS: workspace option profile creation/loading, routing/reset confirmation, independent themes, inactive regions and future-data refusal')
dialog.centerX, dialog.centerY = 800, 1300
ui.FitDialog(dialog, { isSpanned = true, gameWidth = 1950, gameHeight = 1097,
    gameLeft = 1097, gameRight = 3047, gameBottom = 4, gameTop = 1101 })
assert(dialog.centerX - dialog:GetWidth() * dialog:GetScale() / 2 >= 1097
        and dialog.centerY + dialog:GetHeight() * dialog:GetScale() / 2 <= 1101,
    'reflow must recover a dialog from the seam or physical void into Mainhand')
