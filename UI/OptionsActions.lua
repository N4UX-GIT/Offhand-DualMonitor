-- Settings actions shared with onboarding and the setup wizard.
local _, Offhand = ...
local CreateFrame = assert(Offhand.UIControls, "Offhand UI controls must load before settings actions").CreateFrame
local Actions = {}
Offhand.OptionsActions = Actions

function Actions.CreateRenderScaleCard(parent, createCard, createSlider)
    local view, L = Offhand.Viewport, Offhand.L
    local write = C_CVar and C_CVar.SetCVar or SetCVar
    if not (view and view.GetRenderScale and type(write) == "function"
        and type(GetMinRenderScale) == "function" and type(GetMaxRenderScale) == "function") then return end
    local current = view:GetRenderScale()
    local lower, upper = GetMinRenderScale(), GetMaxRenderScale()
    if not current or type(lower) ~= "number" or type(upper) ~= "number"
        or not (lower > 0 and lower < upper and upper < math.huge) then return end

    -- The native minimum can be one third. A 1% step anchored there would
    -- request 85.33% for the 85% preset and exceed the 100% maximum.
    local sliderMin = math.floor(lower * 100 + 0.5) / 100
    local sliderMax = math.floor(upper * 100 + 0.5) / 100
    if sliderMin >= sliderMax then return end
    local card = createCard(parent, L.RENDER_SCALE_TITLE, 112, L.RENDER_SCALE_HELP)
    local rate = card:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    rate:SetPoint("TOPLEFT", 365, -56)
    local pending
    local slider = createSlider(card, "", sliderMin, sliderMax, 0.01,
        function() return current end, function(value) pending = math.max(lower, math.min(upper, value)) end,
        "%.0f%%", L.RENDER_SCALE_TITLE, L.RENDER_SCALE_HELP, true)
    slider:SetPoint("TOPLEFT", 14, -59)
    slider:SetWidth(320)
    local left = 14
    for _, percent in ipairs({75, 85, 100}) do
        local scale = percent / 100
        if lower <= scale and scale <= upper then
            local button = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
            button:SetSize(64, 22)
            button:SetPoint("TOPLEFT", left, -82)
            button:SetText(percent .. "%")
            button:SetScript("OnClick", function() slider:SetValueDirect(scale) end)
            left = left + 68
        end
    end

    -- Keep dragging cheap. Change the renderer once on release or direct entry.
    slider.applyLayout = function()
        local requested = pending
        pending = nil
        if requested and card:IsVisible() and requested ~= current then
            local ok, accepted = pcall(write, "RenderScale", tostring(requested))
            local actual = view:GetRenderScale()
            if not ok or accepted == false or not actual or math.abs(actual - requested) > 0.005 then
                Offhand:Print(L.RENDER_SCALE_REFUSED)
            end
            current = actual or current
        end
        slider:UpdateText()
    end

    local elapsed = 0
    local function refresh()
        local actual = view:GetRenderScale()
        if actual and actual ~= current and not slider._isCustomDrag then
            current = actual
            slider:UpdateText()
        end
        local fps = view:GetFramerate()
        rate:SetText(string.format(L.RENDER_SCALE_FPS, fps and string.format("%.0f", fps) or "?"))
    end
    card:SetScript("OnShow", function() elapsed = 0; refresh() end)
    card:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        if elapsed >= 0.5 then elapsed = 0; refresh() end
    end)
    refresh()
    return card
end

function Actions.AddCoACursorSize(card)
    if not Offhand.API or not Offhand.API.IsCoAClient or not Offhand.API.IsCoAClient()
        or type(GetCVar) ~= "function" or type(SetCVar) ~= "function" then return end
    local key = "cursorSizePreferred"
    local ok, value = pcall(GetCVar, key)
    if not ok or not tonumber(value) then return end
    local L, choices = Offhand.L, {}
    local label = card:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("TOPLEFT", 14, -245)
    label:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -245)
    label:SetJustifyH("LEFT")
    local function refresh()
        local hardware = GetCVar("gxCursor") == "1"
        label:SetText(hardware and L.COA_CURSOR_HARDWARE or L.COA_CURSOR_SIZE)
        local current = tonumber(GetCVar(key))
        for index, button in ipairs(choices) do
            button:SetEnabled(not hardware)
            Offhand.UIControls.SetChoiceSelected(button, current == index - 2)
        end
    end
    for index, name in ipairs({"COA_CURSOR_AUTO", "COA_CURSOR_SMALL", "COA_CURSOR_MEDIUM", "COA_CURSOR_LARGE"}) do
        local size = index - 2
        local button = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
        button:SetPoint("TOPLEFT", label, "BOTTOMLEFT", -2 + (index - 1) * 154, -6)
        button:SetSize(148, 25)
        button:SetText(L[name])
        button:SetScript("OnClick", function()
            if GetCVar("gxCursor") == "1" then return refresh() end
            -- A resized software cursor can keep its old bitmap scale. CoA
            -- rebuilds it on a preference change, even between Auto and Small.
            if tonumber(GetCVar(key)) == size and GetCVar("gxCursor") == "0" then
                SetCVar(key, size == -1 and "0" or "-1")
            end
            SetCVar(key, tostring(size))
            refresh()
        end)
        Offhand:SetTooltip(button, L.COA_CURSOR_SIZE, L.COA_CURSOR_HELP)
        choices[index] = button
    end
    card:SetHeight(322)
    card:HookScript("OnShow", refresh)
    card:RegisterEvent("CVAR_UPDATE")
    card:HookScript("OnEvent", function(_, _, name)
        name = tostring(name):lower()
        if name == "gxcursor" or name == "cursorsizepreferred" then refresh() end
    end)
    refresh()
end

function Actions.ConfirmRecovery(message, callback)
    StaticPopupDialogs.OFFHAND_CONFIRM_RECOVERY = {
        text="%s", button1=ACCEPT, button2=CANCEL, timeout=0,
        whileDead=true, hideOnEscape=true, preferredIndex=3,
        OnAccept=function(_, data)
            if not data or data.used then return end
            data.used = true
            data.action()
        end,
    }
    Offhand:ShowPopup("OFFHAND_CONFIRM_RECOVERY", message, nil, {action=callback})
end

function Actions.Install(Options, services)
    local L = Offhand.L or setmetatable({}, { __index = function(_, key) return key end })
    local SetSolidColor = services.SetSolidColor
    local function BackdropTemplate()
        return not Offhand.isLegacyWrath and "BackdropTemplate" or nil
    end
    local seamGuideLine
    local regionSeamGuides={}
    local seamGuideRevision = 0

    local GamepadFocusBindingStatusText

    function Options:OpenGamepadFocusKeybindings()
        local behavior = Offhand.WorkspaceBehavior
        if not behavior or behavior:GetGamepadFocusBindingContext() == nil
            or (InCombatLockdown and InCombatLockdown()) then
            return false, "unavailable"
        end
        local frame = self.gamepadFocusCapture
        if not frame then
            frame = CreateFrame("Frame", "OffhandGamepadFocusCapture", UIParent, BackdropTemplate())
            if not frame.EnableGamePadButton then return false, "unavailable" end
            self.gamepadFocusCapture = frame
            frame:SetSize(520, 210)
            frame:SetFrameStrata("FULLSCREEN_DIALOG")
            frame:EnableMouse(true)
            frame:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
                edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", edgeSize = 32,
                insets = { left = 11, right = 12, top = 12, bottom = 11 } })
            local text = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            text:SetPoint("TOPLEFT", 28, -28)
            text:SetPoint("TOPRIGHT", -28, -28)
            text:SetHeight(110)
            text:SetWordWrap(true)
            frame.text = text
            local accept = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
            accept:SetSize(210, 24)
            accept:SetPoint("BOTTOMLEFT", 32, 28)
            accept:SetText(ACCEPT or L["BTN_APPLY_SHORT"])
            frame.accept = accept
            local cancel = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
            cancel:SetSize(210, 24)
            cancel:SetPoint("BOTTOMRIGHT", -32, 28)
            cancel:SetText(CANCEL or L["BTN_CLOSE"])
            cancel:SetScript("OnClick", function() frame:Hide() end)
            local function ConfirmAssignment()
                if not frame.key then return end
                local ok = behavior:AssignGamepadFocusBinding(frame.key, true)
                if ok then frame:Hide()
                else frame.text:SetText(L["GAMEPAD_FOCUS_CONTROL_UNAVAILABLE"]) end
            end
            accept:SetScript("OnClick", ConfirmAssignment)
            frame:SetScript("OnGamePadButtonDown", function(_, key)
                if IsKeyPressIgnoredForBinding and IsKeyPressIgnoredForBinding(key) then return end
                if CreateKeyChordStringUsingMetaKeyState then key = CreateKeyChordStringUsingMetaKeyState(key) end
                if frame.key then
                    if key == frame.key then ConfirmAssignment() end
                    return
                end
                local ok, reason, previous = behavior:AssignGamepadFocusBinding(key)
                if ok then frame:Hide()
                elseif reason == "conflict" then
                    frame.key = key
                    frame.text:SetText(string.format(L["GAMEPAD_FOCUS_CONTROL_CONFLICT"], key,
                        _G["BINDING_NAME_" .. previous] or previous))
                    accept:Show()
                else frame.text:SetText(L["GAMEPAD_FOCUS_CONTROL_UNAVAILABLE"]) end
            end)
            frame:SetScript("OnKeyDown", function(_, key)
                if key == "ESCAPE" then frame:Hide() end
            end)
            frame:SetScript("OnHide", function()
                frame:EnableGamePadButton(false)
                frame:EnableKeyboard(false)
                frame.key = nil
                if Options.gamepadFocusBindingStatus then
                    Options.gamepadFocusBindingStatus:SetText(GamepadFocusBindingStatusText())
                end
            end)
            frame:RegisterEvent("PLAYER_REGEN_DISABLED")
            frame:SetScript("OnEvent", function() frame:Hide() end)
        end
        frame.key = nil
        frame.text:SetText(L["GAMEPAD_FOCUS_CONTROL_CAPTURE"])
        frame.accept:Hide()
        frame:ClearAllPoints()
        local anchor = Offhand.API and Offhand.API.GetMainhandFrame and Offhand.API.GetMainhandFrame()
        frame:SetPoint("CENTER", anchor or UIParent, "CENTER")
        frame:Show()
        frame:EnableGamePadButton(true)
        frame:EnableKeyboard(true)
        return true
    end

    GamepadFocusBindingStatusText = function()
        local first, second
        if Offhand.WorkspaceBehavior then
            first, second = Offhand.WorkspaceBehavior:GetGamepadFocusBindingKeys()
        end
        if not first then return L["GAMEPAD_FOCUS_CONTROL_UNBOUND"] end

        local function DisplayKey(key)
            if type(GetBindingText) == "function" then
                local text = GetBindingText(key, "KEY_", 1)
                if type(text) == "string" and text ~= "" then return text end
            end
            return tostring(key)
        end

        local keys = DisplayKey(first)
        if second then keys = keys .. ", " .. DisplayKey(second) end
        return string.format(L["GAMEPAD_FOCUS_CONTROL_BOUND"], keys)
    end

    function Options:AutoConfigure(silent, fromWizard)
        local info = Options:DetectTopology()
        if not Offhand.db then return info end
        if info.exactRequired then
            if not silent then Offhand:Print(L["ONBOARD_STATUS_COMPANION_RELOAD_REQUIRED"]) end
            return info
        end

        if Offhand.SetEnabled then Offhand:SetEnabled(true) else Offhand.db.enabled = true end
        Offhand.db.layoutPreset = info.recommendedPreset
        Offhand.db.deckWidthRatio = info.recommendedDeckRatio
        Offhand.db.primaryPosition = info.recommendedPosition or "RIGHT"
        if not info.manualLayout then
            Offhand.db.manualLayoutSize = nil
            if info.recommendedAR == "FILL" then
                Offhand.ManualCanvas:UseFullHeight()
            else
                Offhand.db.aspectRatioMode = info.recommendedAR or "16_9"
            end
        end
        if not fromWizard then
            if Offhand.MarkSetupComplete then
                Offhand:MarkSetupComplete()
            else
                Offhand.db.firstRunComplete = true
            end
        end

        if Offhand.ApplyFullLayout then
            Offhand:ApplyFullLayout()
        end

        if not silent then
            Options:ShowSeamGuide(info.recommendedDeckRatio)
            local previewRevision = seamGuideRevision
            if C_Timer and C_Timer.After then
                C_Timer.After(4.0, function()
                    if seamGuideRevision == previewRevision then Options:HideSeamGuide() end
                end)
            end
            if Offhand.Print then
                Offhand:Print(L["MSG_AUTOCONFIG_APPLIED"], info.description)
                local presetLabel = L[Offhand.TopologyDetection.LayoutLabelKey(info.recommendedPreset, info.recommendedPosition)]
                local arLabel = Offhand.TopologyDetection.AspectLabel(L, info.recommendedAR)
                Offhand:Print(L["MSG_AUTOCONFIG_DETAILS"], presetLabel, info.recommendedDeckRatio * 100, arLabel)
            end
            local configFrame = services.GetConfigFrame()
            if configFrame and configFrame.IsShown and configFrame:IsShown() then
                Options:RefreshPanel()
            end
        end
        return info
    end

    -- ============================================================================
    -- Visual Seam Alignment Guide Line (Red Laser)
    -- ============================================================================
    function Options:ShowSeamGuide(deckRatio)
        if not UIParent then return end
        seamGuideRevision = seamGuideRevision + 1
        for _,line in ipairs(regionSeamGuides) do line:Hide() end
        local regionMetrics=Offhand.Viewport and Offhand.Viewport:GetMetrics()
        if regionMetrics and regionMetrics.workspaceRegions and Offhand.WorkspaceRegions then
            if seamGuideLine then seamGuideLine:Hide() end
            for i,segment in ipairs(Offhand.WorkspaceRegions:Seams(regionMetrics)) do
                local line=regionSeamGuides[i]
                if not line then
                    line=CreateFrame("Frame",nil,UIParent);line:SetFrameStrata("TOOLTIP")
                    local texture=line:CreateTexture(nil,"OVERLAY");texture:SetAllPoints()
                    SetSolidColor(texture,1,0.2,0.2,0.85);regionSeamGuides[i]=line
                end
                line:ClearAllPoints();line:SetSize(segment.width,segment.height)
                line:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",segment.x,segment.y);line:Show()
            end
            return
        end
        if not deckRatio then
            deckRatio = (Offhand.db and Offhand.db.deckWidthRatio) or 0.36
        end

        if not seamGuideLine then
            seamGuideLine = CreateFrame("Frame", "OffhandSeamGuideLine", UIParent)
            seamGuideLine:SetFrameStrata("TOOLTIP")
            seamGuideLine:SetWidth(4)

            local tex = seamGuideLine:CreateTexture(nil, "OVERLAY")
            tex:SetAllPoints()
            SetSolidColor(tex, 1.0, 0.2, 0.2, 0.85)
            seamGuideLine.texture = tex

            local label = seamGuideLine:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            label:SetPoint("CENTER", seamGuideLine, "CENTER", 0, 0)
            label:SetText(L["SLIDER_SEAM_WIDTH"])
            label:SetTextColor(1, 1, 1, 1)
        end

        seamGuideLine:ClearAllPoints()
        local m = Offhand.Viewport and Offhand.Viewport:GetMetrics()
        if m and m.companionTopology then
            local vertical = m.workspaceRight <= m.gameLeft + 2 or m.gameRight <= m.workspaceLeft + 2
            if vertical then
                local x = m.workspaceRight <= m.gameLeft + 2 and m.gameLeft or m.workspaceLeft
                local bottom = math.max(m.workspaceBottom, m.gameBottom)
                local top = math.min(m.workspaceTop, m.gameTop)
                if top <= bottom then bottom, top = 0, m.screenHeight end
                seamGuideLine:SetSize(4, math.max(4, top - bottom))
                seamGuideLine:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x - 2, bottom)
            else
                local y = m.workspaceTop <= m.gameBottom + 2 and m.gameBottom or m.workspaceBottom
                local left = math.max(m.workspaceLeft, m.gameLeft)
                local right = math.min(m.workspaceRight, m.gameRight)
                if right <= left then left, right = 0, m.screenWidth end
                seamGuideLine:SetSize(math.max(4, right - left), 4)
                seamGuideLine:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, y - 2)
            end
        else
            local screenW = UIParent:GetWidth() or 1920
            local screenH = UIParent:GetHeight() or 1080
            local db = Offhand.db or {}
            local stacked = db.layoutPreset == "STACKED_VERTICAL"
                or db.primaryPosition == "TOP" or db.primaryPosition == "BOTTOM"
            if stacked then
                local y = screenH * deckRatio
                if db.primaryPosition == "BOTTOM" then y = screenH - y end
                seamGuideLine:SetSize(screenW, 4)
                seamGuideLine:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, y - 2)
            else
                local x = screenW * deckRatio
                if db.primaryPosition == "LEFT" then x = screenW - x end
                seamGuideLine:SetSize(4, screenH)
                seamGuideLine:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x - 2, 0)
            end
        end
        seamGuideLine:Show()
    end

    function Options:HideSeamGuide()
        for _,line in ipairs(regionSeamGuides) do line:Hide() end
        seamGuideRevision = seamGuideRevision + 1
        if seamGuideLine then
            seamGuideLine:Hide()
        end
    end

    function Options:IsSeamGuideShown()
        for _,line in ipairs(regionSeamGuides) do if line:IsShown() then return true end end
        return (seamGuideLine and seamGuideLine.IsShown and seamGuideLine:IsShown()) or false
    end

    return GamepadFocusBindingStatusText
end

