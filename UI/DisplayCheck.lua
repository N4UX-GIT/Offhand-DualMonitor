-- A player judges the final display; WoW can only report its side of the presentation.
local _, Offhand = ...
local Controls, L = Offhand.UIControls, Offhand.L
local DisplayCheck = {}
Offhand.DisplayCheck = DisplayCheck

local WIDTH, TEXT_WIDTH, SQUARE = 460, 420, 128

local function SolidRect(parent, shade, x, y, width, height, layer)
    local texture = parent:CreateTexture(nil, layer)
    if texture.SetColorTexture then texture:SetColorTexture(shade, shade, shade, 1)
    else texture:SetTexture(shade, shade, shade, 1) end
    texture:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    texture:SetSize(width, height)
end

local function CreatePattern(parent)
    local pattern = CreateFrame("Frame", nil, parent)
    pattern:SetSize(SQUARE, SQUARE)
    SolidRect(pattern, 1, 0, 0, SQUARE, SQUARE, "BACKGROUND")
    SolidRect(pattern, 0, 2, 2, SQUARE - 4, SQUARE - 4, "BORDER")
    local stripes = CreateFrame("Frame", nil, pattern)
    stripes:SetAllPoints(pattern)
    for offset = 0, 46, 2 do
        SolidRect(stripes, 1, 10 + offset, 40, 1, 48, "ARTWORK")
        SolidRect(stripes, 1, 70, 40 + offset, 48, 1, "ARTWORK")
    end
    pattern.stripes = stripes
    return pattern
end

local function Paragraph(parent, font)
    local text = parent:CreateFontString(nil, "ARTWORK", font)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(true)
    return text
end

local function SetParagraph(text, value)
    text:SetText(value or "")
    if not value then text:Hide(); return 0 end
    text:Show()
    return Controls.FitCompactParagraph(text, value, TEXT_WIDTH) + 10
end

local function PlaceText(frame, text, top)
    text:ClearAllPoints()
    text:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -top)
end

local function WindowReadout(m)
    if not (m.windowWidth and m.windowHeight) then return nil end
    local window = string.format("%d×%d", m.windowWidth, m.windowHeight)
    if m.planWidth and m.planHeight then
        return string.format(L["DISPLAY_CHECK_DIMENSIONS"], window, string.format("%d×%d", m.planWidth, m.planHeight))
    end
    return string.format(L["DISPLAY_CHECK_WINDOW_SIZE"], window)
end

local function CompanionRecovery(m, previous)
    if m.layout == "MANUAL" then return false end
    local method = Offhand.GetOnboardingSetupMethod and Offhand:GetOnboardingSetupMethod(true)
    if method == "MANUAL" or method == "FANCYZONES" then return false end
    return m.companionSetup or m.layout == "COMPANION" or previous or method == "COMPANION"
end

function DisplayCheck:Layout()
    local frame, m, result, recovery = self.frame, self.measurements, self.result, self.recovery
    local prompt = L["DISPLAY_CHECK_INSTRUCTIONS"]
    local positive, negative = L["DISPLAY_CHECK_LOOKS_GOOD"], L["DISPLAY_CHECK_LOOKS_WRONG"]
    if m.unitPerPixel then
        frame.pattern.stripes:Show()
    else
        frame.pattern.stripes:Hide()
        prompt = L["DISPLAY_CHECK_SHAPE_ONLY"]
        positive, negative = YES or positive, NO or negative
    end
    frame.passButton:SetText(positive)
    frame.issueButton:SetText(negative)
    local outcome
    if result == "PASS" then
        outcome = m.unitPerPixel and L["DISPLAY_CHECK_GOOD_RESULT"] or positive
        local returnToSetup = self.guide and self.guide:IsShown()
        frame.finishButton:SetText(L[returnToSetup and "IDENTIFY_BACK_TO_SETUP" or "BTN_CLOSE"])
        frame.finishButton:Show()
    else
        frame.finishButton:Hide()
        if recovery then
            outcome = L[recovery.companion and "DISPLAY_CHECK_ISSUE_RESULT" or "DISPLAY_CHECK_MANUAL_RESULT"]
        end
    end
    local evidence
    if recovery then
        frame.windowedButton:SetText(L[self.mode == "WINDOWED" and "ONBOARD_MODE_ALREADY_BUTTON" or "ONBOARD_SET_WINDOWED"])
        frame.windowedButton:SetEnabled(self.mode ~= "WINDOWED")
        frame.windowedButton:Show()
        frame.supportButton:Show()
        Controls.SetChoiceSelected(frame.supportButton, recovery.expanded)
        if recovery.expanded then
            evidence = L["DISPLAY_CHECK_EVIDENCE"]
            if recovery.companion then evidence = evidence .. "\n\n" .. L["DISPLAY_CHECK_COMPANION_EVIDENCE"] end
        end
    else
        frame.windowedButton:Hide()
        frame.supportButton:Hide()
    end
    local titleHeight = 42
    local patternTop = titleHeight + SetParagraph(frame.instructions, prompt)
    local dimensionsHeight = SetParagraph(frame.dimensions, WindowReadout(m))
    local warningHeight = SetParagraph(frame.modeWarning, m.windowModeRisk
        and L[recovery and "DISPLAY_CHECK_FULLSCREEN_RISK" or "SPAN_WINDOW_MODE_REMEDY"] or nil)
    local outcomeHeight = SetParagraph(frame.outcomeText, outcome)
    local actionsHeight = (recovery or result == "PASS") and 40 or 0
    local feedbackHeight = SetParagraph(frame.modeFeedback, recovery and recovery.feedback and L[recovery.feedback])
    local evidenceHeight = SetParagraph(frame.supportText, evidence)
    local chromeHeight = patternTop + 12 + 34 + 12 + dimensionsHeight + warningHeight + outcomeHeight
        + actionsHeight + feedbackHeight + evidenceHeight + 10

    -- Scale the dialog text to fit Mainhand, and independently keep the pattern on
    -- the game's pixel grid. Using a single pitch for X and Y exposes stretching.
    local pixel = m.unitPerPixel or 1
    local guide = self.guide
    local bounds = m.layout == "SINGLE" and guide and guide.GetPendingDialogBounds and guide:GetPendingDialogBounds()
    local width = bounds and bounds.gameWidth or m.mainWidth or m.canvasWidth or WIDTH + 16
    local height = bounds and bounds.gameHeight or m.mainHeight or m.canvasHeight or 768
    local scale = math.max(0.05, math.min(1, (width - 16) / WIDTH, (height - 16 - SQUARE * pixel) / chromeHeight))
    local patternHeight = SQUARE * pixel / scale
    local dialogHeight = chromeHeight + patternHeight
    frame:SetScale(scale)
    frame:SetSize(WIDTH, dialogHeight)
    frame:ClearAllPoints()
    PlaceText(frame, frame.instructions, titleHeight)
    frame.pattern:SetScale(pixel / scale)
    frame.pattern:ClearAllPoints()
    local x, y = m.mainCenterX, m.mainCenterY
    if bounds then x, y = bounds.gameLeft + width / 2, bounds.gameBottom + height / 2 end
    if x and y then
        frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
        frame.pattern:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT",
            math.floor(x / pixel - SQUARE / 2 + 0.5),
            math.floor((y + (dialogHeight / 2 - patternTop) * scale) / pixel + 0.5))
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        frame.pattern:SetPoint("TOP", frame, "TOP", 0, -patternTop * scale / pixel)
    end

    local buttonsTop = patternTop + patternHeight + 12
    frame.passButton:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -buttonsTop)
    frame.issueButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -20, -buttonsTop)
    Controls.SetChoiceSelected(frame.passButton, result == "PASS")
    Controls.SetChoiceSelected(frame.issueButton, result == "ISSUE")
    local detailsTop = buttonsTop + 34 + 12
    PlaceText(frame, frame.dimensions, detailsTop)
    PlaceText(frame, frame.modeWarning, detailsTop + dimensionsHeight)
    PlaceText(frame, frame.outcomeText, detailsTop + dimensionsHeight + warningHeight)
    if recovery then
        local actionsTop = detailsTop + dimensionsHeight + warningHeight + outcomeHeight
        frame.windowedButton:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -actionsTop)
        frame.supportButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -20, -actionsTop)
        PlaceText(frame, frame.modeFeedback, actionsTop + actionsHeight)
        PlaceText(frame, frame.supportText, actionsTop + actionsHeight + feedbackHeight)
    end
end

local function SameMeasurements(previous, current)
    if not previous then return false end
    for key, value in pairs(current) do if previous[key] ~= value then return false end end
    for key in pairs(previous) do if current[key] == nil then return false end end
    return true
end

function DisplayCheck:Refresh()
    if not self.frame or not self.frame:IsShown() then return false end
    local guide = self.guide
    local m = Offhand.Viewport:GetDisplayCheckMeasurements(guide and guide:IsShown() and guide or nil)
    local mode = Offhand.Onboarding:GetWindowedState()
    if self.mode == mode and SameMeasurements(self.measurements, m) then return false end
    self.measurements, self.mode, self.result = m, mode, nil
    -- Keep the instructions available for the second capture after Restore Window.
    if self.recovery then self.recovery.companion = CompanionRecovery(m, self.recovery.companion) end
    self:Layout()
    return true
end

function DisplayCheck:SetResult(result)
    if not self.frame or not self.frame:IsShown() or (result ~= "PASS" and result ~= "ISSUE") then return end
    -- If the display changed since the player looked at the pattern, show the
    -- fresh reference and wait for a judgment of that geometry.
    if self:Refresh() then return end
    self.result = result
    if result == "PASS" then
        self.recovery = nil
    elseif not self.recovery then
        self.recovery = {companion = CompanionRecovery(self.measurements)}
    end
    self:Layout()
end

function DisplayCheck:Close()
    if self.frame then self.frame:Hide() end
end

local function Button(frame, onClick)
    local button = Controls.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    button:SetSize((TEXT_WIDTH - 10) / 2, 34)
    button:SetScript("OnClick", onClick)
    return button
end

local function CreateDialog()
    local frame = CreateFrame("Frame", "OffhandDisplayCheckFrame", UIParent, not Offhand.isLegacyWrath and "BackdropTemplate" or nil)
    frame:Hide()
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame.uiSetupSurface = true
    Controls.StyleSurface(frame, "window")

    local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -14)
    title:SetText(L["DISPLAY_CHECK_TITLE"])
    frame.closeButton = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    frame.closeButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)
    frame.closeButton:SetScript("OnClick", function() DisplayCheck:Close() end)
    frame.instructions = Paragraph(frame, "GameFontHighlight")
    frame.pattern = CreatePattern(frame)
    frame.passButton = Button(frame, function() DisplayCheck:SetResult("PASS") end)
    frame.issueButton = Button(frame, function() DisplayCheck:SetResult("ISSUE") end)
    frame.dimensions = Paragraph(frame, "GameFontHighlightSmall")
    frame.modeWarning = Paragraph(frame, "GameFontNormal")
    frame.outcomeText = Paragraph(frame, "GameFontHighlight")
    frame.modeFeedback = Paragraph(frame, "GameFontNormal")
    frame.supportText = Paragraph(frame, "GameFontHighlight")
    frame.windowedButton = Button(frame, function()
        if not frame:IsShown() or not DisplayCheck.recovery then return end
        local _, key = Offhand.Onboarding:RequestWindowedMode()
        if not frame:IsShown() or not DisplayCheck.recovery then return end
        DisplayCheck.recovery.feedback = key
        if not DisplayCheck:Refresh() then DisplayCheck:Layout() end
    end)
    frame.supportButton = Button(frame, function()
        local recovery = DisplayCheck.recovery
        if not frame:IsShown() or not recovery then return end
        recovery.expanded = not recovery.expanded
        if not DisplayCheck:Refresh() then DisplayCheck:Layout() end
    end)
    frame.supportButton:SetText(L["DISPLAY_CHECK_STILL_BLURRY"])
    frame.finishButton = Button(frame, function() DisplayCheck:Close() end)
    frame.finishButton:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -20, 10)

    -- Escape closes just the check while the underlying wizard or settings stays open.
    if frame.SetPropagateKeyboardInput then
        frame:EnableKeyboard(true)
        frame:SetScript("OnKeyDown", function(self, key)
            if InCombatLockdown and InCombatLockdown() then return end
            self:SetPropagateKeyboardInput(key ~= "ESCAPE")
            if key == "ESCAPE" then DisplayCheck:Close() end
        end)
    end
    frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    frame:RegisterEvent("PLAYER_LEAVING_WORLD")
    frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
    frame:RegisterEvent("UI_SCALE_CHANGED")
    frame:RegisterEvent("CVAR_UPDATE")
    frame:SetScript("OnEvent", function(self, event, cvar)
        if not self:IsShown() then return end
        if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_LEAVING_WORLD" then DisplayCheck:Close(); return end
        if event == "CVAR_UPDATE" then
            local name = not (issecretvalue and issecretvalue(cvar)) and type(cvar) == "string" and cvar:lower()
            if name ~= "gxmaximize" and name ~= "gxwindow" then return end
        end
        self:SetScript("OnUpdate", function(dialog)
            dialog:SetScript("OnUpdate", nil)
            DisplayCheck:Refresh()
        end)
    end)
    frame:SetScript("OnHide", function(self)
        self:SetScript("OnUpdate", nil)
        DisplayCheck.measurements, DisplayCheck.result, DisplayCheck.guide = nil, nil, nil
        DisplayCheck.recovery = nil
    end)
    if hooksecurefunc and type(Offhand.ApplyFullLayout) == "function" then
        hooksecurefunc(Offhand, "ApplyFullLayout", function() DisplayCheck:Refresh() end)
    end
    return frame
end

function DisplayCheck:Open(guide)
    if InCombatLockdown and InCombatLockdown() then
        if Offhand.Print then Offhand:Print(L["ONBOARD_DISPLAY_COMBAT"]) end
        return false
    end
    if not self.frame then self.frame = CreateDialog() end
    self.guide = guide
    self.measurements, self.recovery = nil, nil
    self.frame:Show()
    if self.frame.SetPropagateKeyboardInput then self.frame:SetPropagateKeyboardInput(true) end
    self:Refresh()
    self.frame:Raise()
    return true
end
