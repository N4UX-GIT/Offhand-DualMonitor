--[[
    Offhand: Multi-Monitor Setup Addon
    UI/Controls.lua: Shared UI control behavior
--]]

local _, Offhand = ...

local Controls = {}
Offhand.UIControls = Controls

-- Only addon-owned settings controls opt into this presentation layer. Never
-- skin Blizzard windows or modify the global CreateFrame function.
local styledFrames = setmetatable({}, { __mode = "k" })
local fittedDialogs = setmetatable({}, { __mode = "k" })
local layoutFitInstalled = false
local FLAT_BACKDROP = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

function Controls.GetAccent(foreground)
    local db = Offhand.db or {}
    local palettes = Offhand.Themes and Offhand.Themes:GetColorPalettes() or {}
    local color = db.trimColor == "CUSTOM" and db.customTrimColor or palettes[db.trimColor or "GOLD"]
    if foreground and color and db.trimColor ~= "CUSTOM" then color = color.foreground or color end
    return (color and color.r) or 1, (color and color.g) or 0.82, (color and color.b) or 0.12
end

local settingsWindows = {
    OffhandFloatingConfigFrame = true,
    OffhandFirstLaunchFrame = true,
    OffhandSetupWizardFrame = true,
    OffhandDisplayCheckFrame = true,
    OffhandAddonToolsDialog = true,
    OffhandWhatsNewFrame = true,
    OffhandScaleRecoveryFrame = true,
}

local function UsesSettingsBorder(frame)
    return frame and (frame.uiSettingsBorder or (frame.GetName and settingsWindows[frame:GetName()]))
end

function Controls.StyleSurface(frame, kind)
    if not frame or not frame.SetBackdrop or not frame.SetBackdropColor
        or not frame.SetBackdropBorderColor then return end
    kind = kind or "card"
    styledFrames[frame] = kind
    if kind == "window" and UsesSettingsBorder(frame) and Offhand.Themes then
        local theme = Offhand.Themes:GetThemeInfo(Offhand.db and Offhand.db.theme or "CLASSIC")
        frame:SetBackdrop({
            bgFile = FLAT_BACKDROP.bgFile, edgeFile = theme.edgeFile,
            edgeSize = theme.edgeSize, insets = theme.insets,
        })
    else
        frame:SetBackdrop(FLAT_BACKDROP)
    end
    local black = Offhand.db and Offhand.db.theme == "PITCH_BLACK"
    local shade = black and 0 or (kind == "window" and 0.035 or 0.065)
    if kind == "input" then shade = black and 0 or 0.025 end
    local enabled = not frame.IsEnabled or frame:IsEnabled()
    enabled = enabled and enabled ~= 0
    local selected = frame.selected
    local actionHover = frame.uiPrimary and (frame.uiHover or frame.uiFocus)
    local active = selected or frame.uiPrimary or frame.uiHover or frame.uiFocus
    local r, g, b = Controls.GetAccent(true)
    if kind == "button" then
        shade = enabled and (frame.uiPressed and 0.055 or (active and 0.14 or 0.09)) or 0.045
    end
    frame:SetBackdropColor(shade, shade, black and shade or shade + 0.014, 1)
    if frame.uiSetupSurface and not black then
        if kind == "window" then frame:SetBackdropColor(.047,.051,.063,1)
        else frame:SetBackdropColor(.094,.102,.137,1) end
    end
    if kind == "button" and frame.uiPrimary and enabled then
        if actionHover then
            frame:SetBackdropColor(frame.uiPressed and .19 or .25, .19, .065, 1)
        else
            frame:SetBackdropColor(.075, .082, .105, 1)
        end
    end
    if kind == "window" or kind == "header" then
        local borderR, borderG, borderB = Controls.GetAccent()
        local parent = kind == "header" and frame.GetParent and frame:GetParent()
        if UsesSettingsBorder(parent)
            and ((Offhand.db and Offhand.db.theme) or "CLASSIC") == "CLASSIC" then
            -- The bright ridge of the Classic border artwork renders at about
            -- 47% of its tint. The header's solid edge has no texture shading.
            local ridge = 0.47
            borderR, borderG, borderB = borderR * ridge, borderG * ridge, borderB * ridge
        end
        frame:SetBackdropBorderColor(borderR, borderG, borderB, 1)
    elseif active and enabled then
        local strength = frame.uiPrimary and 1 or .85
        if frame.uiPrimary then frame:SetBackdropBorderColor(1,.89,.52,1)
        else frame:SetBackdropBorderColor(r * strength, g * strength, b * strength, 1) end
    else
        if kind == "button" and not enabled then frame:SetBackdropBorderColor(.20,.22,.26,1)
        else frame:SetBackdropBorderColor(.36,.39,.45,1) end
    end
    if kind == "button" then
        local text = frame.GetFontString and frame:GetFontString()
        if text and text.SetTextColor then
            if not enabled then text:SetTextColor(0.45, 0.48, 0.53)
            elseif frame.uiPrimary then text:SetTextColor(1,.97,.88,1)
            elseif frame.uiTextColor then text:SetTextColor(unpack(frame.uiTextColor))
            else text:SetTextColor(0.93, 0.94, 0.96) end
        end
        if frame.selectionMark then
            if frame.selectionMark.SetVertexColor then
                if frame.uiPrimary then frame.selectionMark:SetVertexColor(r, g, b, 1)
                else frame.selectionMark:SetVertexColor(.93, .94, .96, 1) end
            end
            if frame.selected then frame.selectionMark:Show() else frame.selectionMark:Hide() end
        end
    end
    if (kind == "card" or kind == "header" or (kind == "window" and UsesSettingsBorder(frame))) and frame.title and frame.title.SetTextColor then
        frame.title:SetTextColor(r, g, b, 1)
    end
end

function Controls.SetRecommendedButton(button, recommended)
    if button.IsEnabled then
        local enabled=button:IsEnabled()
        recommended=recommended and enabled and enabled~=0
    end
    local wasPrimary = button.uiPrimary
    button.uiPrimary = recommended and true or nil
    if button.SetNormalFontObject then
        button:SetNormalFontObject("GameFontHighlight")
        button:SetHighlightFontObject("GameFontHighlight")
        button:SetDisabledFontObject("GameFontDisable")
    end
    if recommended and not button.recommendationArrow then
        local arrow=button:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        arrow:SetPoint("RIGHT",button,"RIGHT",-6,0)
        arrow:SetText(">")
        button.recommendationArrow=arrow
    end
    local arrow=button.recommendationArrow
    if arrow then
        arrow:SetTextColor(1,.82,.12,1)
        if recommended then if arrow.Show then arrow:Show() end
        elseif arrow.Hide then arrow:Hide() end
    end
    if wasPrimary ~= button.uiPrimary and Offhand.SetupVisuals and Offhand.SetupVisuals.CueAction then
        Offhand.SetupVisuals:CueAction(button, button.uiPrimary)
    end
    local text=button.GetFontString and button:GetFontString()
    if text and text.SetPoint then
        text:SetPoint("TOPRIGHT",button,"TOPRIGHT",recommended and -20 or -5,-2)
    end
    Controls.StyleSurface(button, "button")
    return button.uiPrimary==true
end

function Controls.SetButtonTextColor(button, r, g, b, a)
    if not button then return end
    button.uiTextColor = { r, g, b, a or 1 }
    Controls.StyleSurface(button, "button")
end

function Controls.SetInputFocused(input, focused)
    input.uiFocus = focused and true or nil
    Controls.StyleSurface(input, "input")
end

function Controls.RefreshStyles()
    for frame, kind in pairs(styledFrames) do Controls.StyleSurface(frame, kind) end
end

-- Use native Button state/font handling with addon-owned flat artwork. Small
-- steppers retain their explicit size; labels wrap inside the available bounds.
function Controls.CreateFrame(kind, name, parent, template, ...)
    local button = kind == "Button" and template == "UIPanelButtonTemplate"
    local input = kind == "EditBox" and template == "InputBoxTemplate"
    if button or input then template = not Offhand.isLegacyWrath and "BackdropTemplate" or nil end
    local frame = _G.CreateFrame(kind, name, parent, template, ...)
    if Offhand.isLegacyWrath and (kind == "Button" or kind == "CheckButton")
        and not frame.SetEnabled and frame.Enable and frame.Disable then
        function frame:SetEnabled(enabled)
            if enabled then self:Enable() else self:Disable() end
        end
    end
    if button then
        if frame.SetFontString then
            local text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            text:SetPoint("TOPLEFT", frame, "TOPLEFT", 5, -2)
            text:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -5, 2)
            text:SetJustifyH("CENTER")
            text:SetWordWrap(true)
            frame:SetFontString(text)
            frame:SetNormalFontObject("GameFontHighlightSmall")
            frame:SetHighlightFontObject("GameFontHighlightSmall")
            frame:SetDisabledFontObject("GameFontDisableSmall")
            if frame.SetPushedTextOffset then frame:SetPushedTextOffset(0, -1) end
        end
        local mark = frame.CreateTexture and frame:CreateTexture(nil, "OVERLAY")
        if mark and mark.SetTexture and mark.Show and mark.Hide then
            mark:SetTexture("Interface\\Buttons\\WHITE8X8")
            if mark.SetVertexColor then mark:SetVertexColor(0.93, 0.94, 0.96, 1) end
            mark:SetSize(2, 12)
            mark:SetPoint("LEFT", frame, "LEFT", 2, 0)
            frame.selectionMark = mark
        end
        Controls.StyleSurface(frame, "button")
        if frame.HookScript then
            frame:HookScript("OnEnter", function(self) self.uiHover = true; Controls.StyleSurface(self, "button") end)
            frame:HookScript("OnLeave", function(self) self.uiHover = nil; self.uiPressed = nil; Controls.StyleSurface(self, "button") end)
            frame:HookScript("OnEnable", function(self) Controls.StyleSurface(self, "button") end)
            frame:HookScript("OnDisable", function(self) Controls.StyleSurface(self, "button") end)
            frame:HookScript("OnMouseDown", function(self) self.uiPressed = true; Controls.StyleSurface(self, "button") end)
            frame:HookScript("OnMouseUp", function(self) self.uiPressed = nil; Controls.StyleSurface(self, "button") end)
            frame:HookScript("OnHide", function(self) self.uiHover = nil; self.uiPressed = nil; Controls.StyleSurface(self, "button") end)
        end
    elseif input then
        frame:SetAutoFocus(false)
        if frame.SetFontObject then frame:SetFontObject("GameFontHighlightSmall") end
        if frame.SetTextInsets then frame:SetTextInsets(8, 8, 0, 0) end
        Controls.StyleSurface(frame, "input")
        if frame.HookScript then
            frame:HookScript("OnEditFocusGained", function(self) Controls.SetInputFocused(self, true) end)
            frame:HookScript("OnEditFocusLost", function(self) Controls.SetInputFocused(self, false) end)
        end
    end
    return frame
end

local CreateFrame = Controls.CreateFrame

function Controls.StyleSlider(slider)
    Controls.StyleSurface(slider, "input")
    local thumb = slider.thumb or (slider.GetThumbTexture and slider:GetThumbTexture())
    if thumb then
        if thumb.SetTexture then thumb:SetTexture("Interface\\Buttons\\WHITE8X8") end
        if thumb.SetSize then thumb:SetSize(10, 20) end
        if thumb.SetVertexColor then thumb:SetVertexColor(Controls.GetAccent(true)) end
    end
    if slider.editBox then Controls.StyleSurface(slider.editBox, "input") end
end

-- Fit a logical canvas rather than compressing individual columns. Metrics are
-- UIParent units, so compensate for our local scale when centering in callers.
function Controls.FitDialog(frame, metrics)
    if not frame or not frame.SetScale then return 1 end
    if frame.GetDialogBounds then metrics = frame:GetDialogBounds(metrics) end
    local width = metrics and metrics.gameWidth or (UIParent.GetWidth and UIParent:GetWidth())
    local height = metrics and metrics.gameHeight or (UIParent.GetHeight and UIParent:GetHeight())
    width, height = tonumber(width) or 1920, tonumber(height) or 1080
    if width <= 0 or height <= 0 then return 1 end
    local preferred = frame.GetPreferredDialogScale and frame:GetPreferredDialogScale() or 1
    local scale = math.min(preferred, math.max(1, width - 32) / frame:GetWidth(),
        math.max(1, height - 32) / frame:GetHeight())
    local origin = frame.settingsResizeOrigin
    if origin then
        local right = metrics and metrics.gameRight or UIParent:GetWidth()
        local bottom = metrics and metrics.gameBottom or 0
        -- Keep the opposite corner still when dragging up against an edge.
        scale = math.min(scale, math.max(origin.scale, (right - origin.left) / frame:GetWidth()),
            math.max(origin.scale, (origin.top - bottom) / frame:GetHeight()))
    end
    if frame.fitOnMainhand and metrics and metrics.isSpanned then
        scale = math.min(scale, height * 0.75 / frame:GetHeight(), width * 0.9 / frame:GetWidth())
    end
    if frame.dialogFitFraction then scale = scale * frame.dialogFitFraction end
    local previous = frame.GetScale and frame:GetScale() or 1
    if math.abs(previous - scale) > 0.0001 then
        local cx, cy
        if frame.GetCenter then cx, cy = frame:GetCenter() end
        frame:SetScale(scale)
        -- GetCenter is in frame-local units. Keep its UIParent-space center
        -- stable when changing only this dialog's local scale.
        if origin then
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", origin.left / scale, origin.top / scale)
        elseif cx and cy then
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx * previous / scale, cy * previous / scale)
        end
    end
    if frame.ApplyDialogAnchor and frame:ApplyDialogAnchor(metrics, scale) then return scale end
    -- Wrath changes UIParent scale when calibration activates the viewport or
    -- previews a HUD scale. A taller guide page can also change the dialog fit.
    if frame.CenterInMainhand and Offhand.isLegacyWrath then
        local topology = metrics and metrics.companionTopology and Offhand.Viewport.observedWrathTopology
        local parentScale = topology and UIParent:GetEffectiveScale()
        local changed = topology and (frame.setupWindowTopology ~= topology or frame.setupParentScale ~= parentScale
            or math.abs(previous - scale) > 0.0001)
        frame.setupWindowTopology, frame.setupParentScale = topology, parentScale
        if changed then
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT",
                (metrics.gameLeft + metrics.gameRight) / (2 * scale),
                (metrics.gameBottom + metrics.gameTop) / (2 * scale))
            return scale
        end
    end
    -- Screen clamping sees the entire spanned canvas, including physical voids.
    -- Keep our dialog inside the accepted game rectangle after every reflow.
    if metrics and metrics.isSpanned and frame.GetCenter then
        local cx, cy = frame:GetCenter()
        if cx and cy and metrics.gameLeft and metrics.gameRight
            and metrics.gameBottom and metrics.gameTop then
            cx, cy = cx * scale, cy * scale
            local halfW, halfH = frame:GetWidth() * scale / 2, frame:GetHeight() * scale / 2
            local x = math.max(metrics.gameLeft + halfW,
                math.min(cx, metrics.gameRight - halfW))
            local y = math.max(metrics.gameBottom + halfH,
                math.min(cy, metrics.gameTop - halfH))
            if math.abs(x - cx) > 0.01 or math.abs(y - cy) > 0.01 then
                frame:ClearAllPoints()
                frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
            end
        end
    end
    return scale
end

-- The settings cards use a fixed two-column layout. Scale that canvas as a
-- unit so translated labels, hit regions and scroll shortcuts stay together.
function Controls.AddSettingsResizeGrip(frame)
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(24, 24)
    grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -3, 3)
    local texture = grip:CreateTexture(nil, "ARTWORK")
    texture:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    texture:SetSize(24, 24)
    texture:SetPoint("CENTER", grip, "CENTER")
    frame.resizeGrip = grip

    function frame:GetPreferredDialogScale()
        local value = self.settingsResizeOrigin and self.settingsResizeOrigin.preview
            or (Offhand.db and tonumber(Offhand.db.settingsDialogScale))
        return value and math.max(0.65, math.min(value, 1.5)) or 1
    end
    local function Fit()
        return Controls.FitDialog(frame, Offhand.Viewport and Offhand.Viewport:GetMetrics())
    end
    local function Drag()
        local origin = frame.settingsResizeOrigin
        local x, y = GetCursorPosition()
        if x == origin.lastX and y == origin.lastY then return end
        origin.lastX, origin.lastY = x, y
        local width, height = frame:GetWidth(), frame:GetHeight()
        local delta = ((x - origin.x) * width - (y - origin.y) * height)
            / (origin.parentScale * (width * width + height * height))
        origin.preview = origin.scale + delta
        origin.applied = Fit()
    end
    local function Save(scale)
        if not Offhand.db or Offhand.db.settingsDialogScale == scale then return end
        Offhand.db.settingsDialogScale = scale
        if Offhand.isForever and Offhand.ForeverPersistence then
            Offhand.ForeverPersistence:SaveProfileSnapshot(true)
        end
    end
    local function Stop()
        local origin = frame.settingsResizeOrigin
        if origin and origin.profile == Offhand.db and origin.applied and math.abs(origin.applied - origin.scale) > 0.001 then
            Save(origin.applied)
        end
        frame.settingsResizeOrigin = nil
        grip:SetScript("OnUpdate", nil)
    end
    grip:SetScript("OnMouseDown", function(_, button)
        if button == "RightButton" then
            Stop()
            Save(nil)
            Fit()
        elseif button == "LeftButton" and GetCursorPosition and frame:GetLeft() and frame:GetTop() then
            local x, y = GetCursorPosition()
            local scale = frame:GetScale()
            frame.settingsResizeOrigin = { profile = Offhand.db, x = x, y = y, left = frame:GetLeft() * scale,
                top = frame:GetTop() * scale, scale = scale, preview = scale, parentScale = UIParent:GetEffectiveScale() }
            grip:SetScript("OnUpdate", Drag)
        end
    end)
    grip:SetScript("OnMouseUp", function()
        if frame.settingsResizeOrigin then Drag() end
        Stop()
    end)
    grip:SetScript("OnHide", Stop)
    if Offhand.SetTooltip then
        Offhand:SetTooltip(grip, Offhand.L.SETTINGS_RESIZE, Offhand.L.SETTINGS_RESIZE_HINT)
    end
end

function Controls.RefreshDialogFits()
    local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
    for frame in pairs(fittedDialogs) do
        if frame:IsShown() then Controls.FitDialog(frame, metrics) end
    end
end

function Controls.RegisterDialog(frame)
    fittedDialogs[frame] = true
    -- The hook belongs to the addon, not UIParent or a Blizzard frame. It is
    -- installed once and only revisits our three dialogs after layout changes.
    if not layoutFitInstalled and hooksecurefunc and type(Offhand.ApplyFullLayout) == "function" then
        hooksecurefunc(Offhand, "ApplyFullLayout", Controls.RefreshDialogFits)
        layoutFitInstalled = true
    end
end

-- Geometry controls share one reusable countdown, rather than one timer per
-- click. Keep saved values/text immediate; only the expensive layout settles.
-- The independent frame keeps running when settings/wizard panels are hidden.
local geometryLayoutFrame
local geometryLayoutRemaining
local function GeometryLayoutOnUpdate(self, elapsed)
    geometryLayoutRemaining = geometryLayoutRemaining - elapsed
    if geometryLayoutRemaining > 0 then return end
    self:SetScript("OnUpdate", nil)
    geometryLayoutRemaining = nil
    -- Read current state through the normal dispatcher, including its combat
    -- deferral. Never replay a captured profile, topology or calibration value.
    Offhand:ApplyFullLayout()
end

function Controls.RequestGeometryLayout()
    if not geometryLayoutFrame then geometryLayoutFrame = CreateFrame("Frame") end
    geometryLayoutRemaining = 0.25
    geometryLayoutFrame:SetScript("OnUpdate", GeometryLayoutOnUpdate)
end

local function PauseGeometryLayout()
    if geometryLayoutFrame then geometryLayoutFrame:SetScript("OnUpdate", nil) end
    geometryLayoutRemaining = nil
end

function Controls.EndSliderInteraction(slider)
    local active = slider._isCustomDrag or slider.isDragging or slider._pendingApply
    slider._isCustomDrag = false
    slider.isDragging = false
    slider._pendingApply = false
    slider._dragStartX = nil
    slider._dragStartVal = nil
    slider:SetScript("OnUpdate", nil)
    if active and slider.coalesceGeometryLayout then Controls.RequestGeometryLayout() end
    return active and true or false
end

function Controls.IsSliderEnabled(slider)
    if slider.uiEnabled == false then return false end
    if slider.IsEnabled then
        local enabled = slider:IsEnabled()
        return enabled and enabled ~= 0
    end
    return true
end

function Controls.SetSliderEnabled(slider, enabled)
    enabled = enabled and true or false
    slider.uiEnabled = enabled
    -- Cancel first: clearing a focused field may emit OnEditFocusLost. Its
    -- commit handler must see the locked state and reject the pending edit.
    if not enabled then Controls.EndSliderInteraction(slider) end
    for _, widget in pairs({ rail = slider, minus = slider.btnMinus,
        plus = slider.btnPlus, input = slider.editBox, drag = slider.dragSurface }) do
        if widget.SetEnabled then widget:SetEnabled(enabled)
        elseif enabled and widget.Enable then widget:Enable()
        elseif not enabled and widget.Disable then widget:Disable() end
        if widget.EnableMouse then widget:EnableMouse(enabled) end
    end
    local input = slider.editBox
    if input and input.EnableKeyboard then input:EnableKeyboard(enabled) end
    if not enabled and input and input.ClearFocus then input:ClearFocus() end
    if slider.SetAlpha then slider:SetAlpha(enabled and 1 or 0.55) end
end

function Controls.SetScrollOffset(scroll, offset)
    local child = scroll.GetScrollChild and scroll:GetScrollChild() or scroll.scrollChild
    local range = child and math.max(0, child:GetHeight() - scroll:GetHeight()) or 0
    offset = math.max(0, math.min(range, tonumber(offset) or 0))
    scroll:SetVerticalScroll(offset)
    local name = scroll.GetName and scroll:GetName()
    local bar = scroll.ScrollBar or (name and _G[name .. "ScrollBar"])
    if bar and bar.SetMinMaxValues then bar:SetMinMaxValues(0, range) end
    if bar and bar.SetValue then bar:SetValue(offset) end
    return offset
end

function Controls.EnableWheelScroll(scroll)
    local name = scroll.GetName and scroll:GetName()
    local bar = scroll.ScrollBar or (name and _G[name .. "ScrollBar"])
    if bar and bar.SetThumbTexture and bar.GetThumbTexture then
        bar:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
        local thumb = bar:GetThumbTexture()
        if thumb then thumb:SetVertexColor(0.42, 0.46, 0.53, 1); thumb:SetWidth(8) end
    end
    if not scroll.EnableMouseWheel then return end
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        Controls.SetScrollOffset(self, (self:GetVerticalScroll() or 0) - delta * 40)
    end)
end

function Controls.EnsureScrollVisible(scroll, top, height)
    local offset = scroll.GetVerticalScroll and scroll:GetVerticalScroll() or 0
    if top < offset then
        offset = top
    elseif top + height > offset + scroll:GetHeight() then
        offset = top + height - scroll:GetHeight()
    end
    return Controls.SetScrollOffset(scroll, offset)
end

function Controls.GetHUDScale()
    local viewport = Offhand.Viewport
    if viewport and viewport.GetHUDScale then return viewport:GetHUDScale() end
    return (Offhand.db and Offhand.db.hudScale) or 0.70
end

function Controls.SetHUDScale(value)
    Offhand.db.hudScale = value or 0.70
    if Offhand.isForever then
        Offhand.db.hudScaleExplicit = value ~= nil
        Offhand.db.reviewBeta54Scale = false
    end
end

function Controls.SelectHUDScale(slider, value)
    if not Controls.IsSliderEnabled(slider) then return end
    -- A preset can match the native thumb position. WoW need not emit
    -- OnValueChanged in that case, but the player's choice must persist.
    local current = slider:GetValue()
    if Offhand.isForever and current and math.abs(current - value) < .00001 and not Offhand.db.hudScaleExplicit then
        Controls.SetHUDScale(value)
        Offhand:ApplyFullLayout()
        return
    end
    slider._isDirect = true
    slider:SetValue(value)
    slider._isDirect = nil
end

function Controls.BindNativeHUDScaleReset(button, refresh)
    button:SetScript("OnClick", function()
        Controls.SetHUDScale(nil)
        Offhand:ApplyFullLayout()
        refresh()
    end)
    if Offhand.SetTooltip then
        Offhand:SetTooltip(button, Offhand.L["WIZARD_BTN_SCALE_RESET_TIP_TITLE"], Offhand.L["HUD_SCALE_NATIVE_HELP"])
    end
end

function Controls.CreateNativeSlider(parent, text, minVal, maxVal, step, getVal, setVal, formatStr, tooltipTitle, tooltipText, fineInput)
    local L = Offhand.L or setmetatable({}, { __index = function(_, key) return key end })
    local function BackdropTemplate()
        return not Offhand.isLegacyWrath and "BackdropTemplate" or nil
    end
    local slider = CreateFrame("Slider", nil, parent, BackdropTemplate())
    local function ApplyLayout()
        if slider.applyLayout then slider.applyLayout()
        elseif slider.coalesceGeometryLayout then Controls.RequestGeometryLayout()
        else Offhand:ApplyFullLayout() end
    end
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(220, 16)
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    slider:SetValue(getVal())
    slider:EnableMouse(true)

    slider:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    slider:SetBackdropColor(0.06, 0.06, 0.08, 0.95)
    slider:SetBackdropBorderColor(0.40, 0.38, 0.30, 0.9)

    local thumb = slider:CreateTexture(nil, "OVERLAY")
    if thumb and thumb.SetTexture then
        thumb:SetTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    elseif thumb and thumb.SetColorTexture then
        thumb:SetColorTexture(1.0, 0.82, 0.0, 1.0)
    end
    if thumb and thumb.SetSize then
        thumb:SetSize(18, 20)
    end
    slider:SetThumbTexture(thumb)
    slider.thumb = thumb

    local function FormatValue(value)
        if not value then value = 0 end
        if formatStr and formatStr:find("%%%%") then value = value * 100 end
        return string.format(formatStr or "%d", value)
    end

    -- Value Stepper [+] Button (Top-Right)
    local btnPlus = CreateFrame("Button", nil, slider, "UIPanelButtonTemplate")
    btnPlus:SetSize(24, 24)
    btnPlus:SetPoint("BOTTOMRIGHT", slider, "TOPRIGHT", 0, 3)
    btnPlus:SetText("+")
    slider.btnPlus = btnPlus
    if Offhand.SetTooltip then
        Offhand:SetTooltip(btnPlus, L["SLIDER_STEP_UP_TIP_TITLE"], string.format(L["SLIDER_STEP_UP_TIP_DESC_FMT"], FormatValue(step)))
    end

    -- Direct Value Entry EditBox
    local editBox = CreateFrame("EditBox", nil, slider, BackdropTemplate())
    editBox:SetSize(56, 24)
    editBox:SetPoint("RIGHT", btnPlus, "LEFT", -2, 0)
    editBox:SetAutoFocus(false)
    if editBox.SetFontObject then editBox:SetFontObject("GameFontHighlightSmall") end
    if editBox.SetJustifyH then editBox:SetJustifyH("CENTER") end
    if editBox.SetBackdrop then
        editBox:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        editBox:SetBackdropColor(0.04, 0.04, 0.06, 0.9)
        editBox:SetBackdropBorderColor(0.35, 0.33, 0.28, 0.9)
    end
    editBox:SetText(FormatValue(getVal()))
    slider.editBox = editBox
    if Offhand.SetTooltip then
        Offhand:SetTooltip(editBox, L["SLIDER_EDITBOX_TIP_TITLE"], L["SLIDER_EDITBOX_TIP_DESC"])
    end

    -- Value Stepper [-] Button
    local btnMinus = CreateFrame("Button", nil, slider, "UIPanelButtonTemplate")
    btnMinus:SetSize(24, 24)
    btnMinus:SetPoint("RIGHT", editBox, "LEFT", -2, 0)
    btnMinus:SetText("-")
    slider.btnMinus = btnMinus
    if Offhand.SetTooltip then
        Offhand:SetTooltip(btnMinus, L["SLIDER_STEP_DOWN_TIP_TITLE"], string.format(L["SLIDER_STEP_DOWN_TIP_DESC_FMT"], FormatValue(step)))
    end

    -- Header Title
    local title = slider:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    title:SetPoint("BOTTOMLEFT", slider, "TOPLEFT", 0, 5)
    title:SetPoint("BOTTOMRIGHT", btnMinus, "BOTTOMLEFT", -6, 0)
    title:SetJustifyH("LEFT")
    title:SetText(text)
    slider.title = title

    -- Backward-compatible valueText proxy object
    local valueText = {
        SetText = function(self, t)
            if editBox and not (editBox.HasFocus and editBox:HasFocus()) then
                editBox:SetText(t)
            end
        end,
        GetText = function(self)
            return editBox:GetText()
        end,
    }
    slider.valueText = valueText

    slider.SetValueDirect = function(self, val)
        if not Controls.IsSliderEnabled(self) then return end
        self._isDirect = true
        self:SetValue(val)
        self._isDirect = nil
    end

    local function CommitEditBox()
        if slider._isRefreshing then return end
        if not Controls.IsSliderEnabled(slider) then
            editBox:SetText(FormatValue(getVal()))
            if editBox.ClearFocus then editBox:ClearFocus() end
            return
        end
        local txt = editBox:GetText()
        local parsed = Controls.ParseSliderInput(txt, minVal, maxVal, step, formatStr)
        if parsed then
            slider:SetValueDirect(parsed)
            -- SetValue may not emit OnValueChanged when the parsed value is
            -- unchanged. Always normalize typed input back to its display unit.
            editBox:SetText(FormatValue(slider:GetValue()))
        else
            editBox:SetText(FormatValue(slider:GetValue() or getVal()))
        end
        if editBox.ClearFocus then editBox:ClearFocus() end
    end

    -- The displayed percentage is rounded. Passive blur or Escape must not
    -- convert native sizing to that fixed percentage. Enter remains explicit.
    local hudEdit = setVal == Controls.SetHUDScale
    local originalText
    editBox:SetScript("OnEnterPressed", function(self)
        originalText = nil
        CommitEditBox()
    end)

    editBox:SetScript("OnEscapePressed", function(self)
        originalText = nil
        self:SetText(FormatValue(slider:GetValue() or getVal()))
        if self.ClearFocus then self:ClearFocus() end
    end)

    editBox:SetScript("OnEditFocusLost", function(self)
        local changed = originalText and self:GetText() ~= originalText
        originalText = nil
        if not hudEdit or changed then
            CommitEditBox()
        else
            self:SetText(FormatValue(getVal()))
        end
        Controls.SetInputFocused(self, false)
    end)

    editBox:SetScript("OnEditFocusGained", function(self)
        originalText = self:GetText()
        if self.HighlightText then self:HighlightText() end
        Controls.SetInputFocused(self, true)
    end)

    local function StepValue(direction)
        local stride = IsShiftKeyDown and IsShiftKeyDown() and 5 or 1
        local value = slider:GetValue() + direction * stride * step
        value = math.max(minVal, math.min(maxVal, value))
        local stepped = math.floor(((value - minVal) / step) + 0.5) * step + minVal
        return math.floor(stepped * 10000 + 0.5) / 10000
    end

    local function ClickStep(direction)
        if editBox.ClearFocus then editBox:ClearFocus() end
        slider:SetValueDirect(StepValue(direction))
    end
    btnMinus:SetScript("OnClick", function() ClickStep(-1) end)
    btnPlus:SetScript("OnClick", function() ClickStep(1) end)

    if fineInput and (not editBox.HasScript or editBox:HasScript("OnArrowPressed")) then
        editBox:SetScript("OnArrowPressed", function(self, key)
            if not Controls.IsSliderEnabled(slider) or (key ~= "UP" and key ~= "DOWN") then return end
            local value = StepValue(key == "UP" and 1 or -1)
            slider:SetValueDirect(value)
            self:SetText(FormatValue(slider:GetValue()))
            self:HighlightText()
        end)
    end

    -- Physical-pixel-delta drag controller.
    local DRAG_PIXELS = 600  -- physical pixels of travel for full value range

    local function DragValue(s)
        local curX = GetCursorPosition and select(1, GetCursorPosition()) or s._dragStartX
        local pixelDelta = (curX - s._dragStartX) * (s._dragPixelsPerUnit or 1)
        local valDelta = pixelDelta * ((maxVal - minVal) / DRAG_PIXELS)
        local newVal = math.max(minVal, math.min(maxVal, s._dragStartVal + valDelta))
        newVal = math.floor(((newVal - minVal) / step) + 0.5) * step + minVal
        newVal = math.floor(newVal * 10000 + 0.5) / 10000
        return newVal
    end

    local function StartCustomDrag(self)
        -- A pending step-button apply must not resize the viewport halfway
        -- through a later drag. Release/hide/disable schedules the final state.
        if self.coalesceGeometryLayout then PauseGeometryLayout() end
        self._dragStartX = GetCursorPosition and select(1, GetCursorPosition()) or 0
        if fineInput and GetPhysicalScreenSize then
            -- Forever reports cursor coordinates in UIParent's scaled space.
            -- Capture the conversion once so the ruler stays fixed during a drag.
            local cursorWidth = UIParent:GetWidth() * UIParent:GetEffectiveScale()
            self._dragPixelsPerUnit = cursorWidth > 0 and GetPhysicalScreenSize() / cursorWidth or 1
        end
        self._dragStartVal = self:GetValue()
        self._isCustomDrag = true
        self._lastDragValue = nil
        self:SetScript("OnUpdate", function(s)
            if not s._isCustomDrag or not Controls.IsSliderEnabled(s) then
                Controls.EndSliderInteraction(s)
                return
            end
            local newVal = DragValue(s)
            if fineInput and newVal == s._lastDragValue then return end
            s._lastDragValue = newVal
            -- Update display directly (OnValueChanged returns early during drag)
            if editBox and not (editBox.HasFocus and editBox:HasFocus()) then
                editBox:SetText(FormatValue(newVal))
            end
            setVal(newVal)
            -- Move thumb to computed position (OnValueChanged early-returns for _isCustomDrag)
            s:SetValue(newVal)
        end)
    end

    -- The native thumb also handles a drag. Use one pointer owner for the map
    -- so native track positioning cannot replace the physical delta on release.
    local pointer = slider
    if fineInput then
        pointer = CreateFrame("Frame", nil, slider)
        pointer:SetPoint("TOPLEFT", slider, "TOPLEFT")
        pointer:SetPoint("BOTTOMRIGHT", slider, "BOTTOMRIGHT")
        pointer:EnableMouse(true)
        slider.dragSurface = pointer
        if Offhand.SetTooltip and tooltipTitle then Offhand:SetTooltip(pointer, tooltipTitle, tooltipText) end
    end
    pointer:SetScript("OnMouseDown", function(_, button)
        local self = slider
        if not Controls.IsSliderEnabled(self) then return end
        if editBox and editBox.ClearFocus then editBox:ClearFocus() end
        if button == "LeftButton" then
            StartCustomDrag(self)
        end
    end)

    pointer:SetScript("OnMouseUp", function(_, button)
        local self = slider
        if not Controls.IsSliderEnabled(self) then Controls.EndSliderInteraction(self); return end
        if button == "LeftButton" and self._isCustomDrag then
            local released = fineInput and DragValue(self) or self:GetValue()
            Controls.EndSliderInteraction(self)
            -- Native slider handling can move the thumb after the last custom
            -- OnUpdate. Commit that final displayed value before applying the
            -- layout so a quick drag does not require a step-button click.
            local finalValue = math.max(minVal, math.min(maxVal, released or getVal()))
            finalValue = math.floor(((finalValue - minVal) / step) + 0.5) * step + minVal
            finalValue = math.floor(finalValue * 10000 + 0.5) / 10000
            if editBox and not (editBox.HasFocus and editBox:HasFocus()) then
                editBox:SetText(FormatValue(finalValue))
            end
            setVal(finalValue)
            ApplyLayout()
        end
    end)

    slider:SetScript("OnHide", function(self)
        if Controls.EndSliderInteraction(self) then ApplyLayout() end
    end)

    slider:SetScript("OnValueChanged", function(self, val, userInput)
        if self._isRefreshing then return end
        if not Controls.IsSliderEnabled(self) then
            editBox:SetText(FormatValue(getVal()))
            return
        end
        -- During custom drag, OnUpdate drives value + display; skip here
        if self._isCustomDrag then return end

        val = math.max(minVal, math.min(maxVal, val))
        val = math.floor(((val - minVal) / step) + 0.5) * step + minVal
        val = math.floor(val * 10000 + 0.5) / 10000
        local formatted = FormatValue(val)
        if editBox and not (editBox.HasFocus and editBox:HasFocus()) then
            editBox:SetText(formatted)
        end
        if slider.coalesceGeometryLayout and val == getVal() then return end
        setVal(val)

        -- Direct programmatic set ([-]/[+] buttons, editBox, preset buttons)
        if self._isDirect then
            self._pendingApply = false
            self:SetScript("OnUpdate", nil)
            ApplyLayout()
            return
        end

        -- Fallback for any external SetValue not covered above
        ApplyLayout()
    end)

    slider.UpdateText = function(self)
        local value = getVal()
        -- Profile refresh is read-only. Keep the thumb and step-button origin
        -- aligned with the source without invoking its setter or layout work.
        if self:GetValue() ~= value then
            Controls.EndSliderInteraction(self)
            self._isRefreshing = true
            self:SetValue(value)
            self._isRefreshing = nil
        end
        local formatted = FormatValue(value)
        if editBox and not (editBox.HasFocus and editBox:HasFocus()) then
            editBox:SetText(formatted)
        end
    end

    -- Update the captured bounds used by typing, stepping and custom dragging,
    -- as well as the native thumb. Synchronizing owners must not call setVal.
    slider.SetRange = function(self, lower, upper, increment)
        if type(lower) ~= "number" or type(upper) ~= "number" or lower ~= lower or upper ~= upper
            or lower <= -math.huge or upper >= math.huge or lower >= upper then return false end
        increment = increment or step
        if type(increment) ~= "number" or increment ~= increment
            or increment <= 0 or increment > upper - lower then return false end
        if lower == minVal and upper == maxVal and increment == step then return true end
        Controls.EndSliderInteraction(self)
        minVal, maxVal = lower, upper
        self._isRefreshing = true
        self:SetMinMaxValues(minVal, maxVal)
        if step ~= increment then
            step = increment
            self:SetValueStep(step)
            if Offhand.SetTooltip then
                Offhand:SetTooltip(btnPlus, L["SLIDER_STEP_UP_TIP_TITLE"],
                    string.format(L["SLIDER_STEP_UP_TIP_DESC_FMT"], FormatValue(step)))
                Offhand:SetTooltip(btnMinus, L["SLIDER_STEP_DOWN_TIP_TITLE"],
                    string.format(L["SLIDER_STEP_DOWN_TIP_DESC_FMT"], FormatValue(step)))
            end
        end
        self:SetValue(getVal())
        if editBox.ClearFocus then editBox:ClearFocus() end
        self._isRefreshing = nil
        self:UpdateText()
        return true
    end

    slider.UpdateTheme = function(self, trimKey)
        local key = trimKey or (Offhand.db and Offhand.db.trimColor) or "GOLD"
        local c
        if key == "CUSTOM" and Offhand.db and Offhand.db.customTrimColor then
            c = Offhand.db.customTrimColor
        else
            local pals = Offhand.Themes and Offhand.Themes.GetColorPalettes and Offhand.Themes:GetColorPalettes()
            c = pals and pals[key]
        end
        if c and self.thumb and self.thumb.SetVertexColor then
            self.thumb:SetVertexColor(c.r, c.g, c.b, 1.0)
        elseif self.thumb and self.thumb.SetVertexColor then
            self.thumb:SetVertexColor(1.0, 0.82, 0.0, 1.0)
        end
        Controls.StyleSlider(self)
    end
    slider:UpdateTheme()

    -- Compact right-column fields have no room for a title beside the input.
    -- Put the input beside the rail and give the title its full column width.
    slider.LayoutCompact = function(self)
        btnMinus:ClearAllPoints()
        btnMinus:SetPoint("LEFT", self, "RIGHT", 8, 0)
        editBox:ClearAllPoints()
        editBox:SetPoint("LEFT", btnMinus, "RIGHT", 2, 0)
        btnPlus:ClearAllPoints()
        btnPlus:SetPoint("LEFT", editBox, "RIGHT", 2, 0)
        if title.ClearAllPoints then title:ClearAllPoints() end
        title:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 0, 5)
        title:SetPoint("BOTTOMRIGHT", self, "TOPRIGHT", 116, 5)
    end

    if (tooltipTitle or tooltipText) and Offhand.SetTooltip then
        Offhand:SetTooltip(slider, tooltipTitle, tooltipText)
    end

    return slider
end

function Controls.CreateNativeCheckbox(parent, text, getVal, setVal, tooltipTitle, tooltipText)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(22, 22)

    local label = check:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("LEFT", check, "RIGHT", 8, 1)
    label:SetText(text)
    label:SetWidth(600)
    label:SetJustifyH("LEFT")
    check.Text = label

    local labelButton = CreateFrame("Button", nil, check)
    labelButton:SetPoint("TOPLEFT", label, "TOPLEFT", -4, 5)
    labelButton:SetPoint("BOTTOMRIGHT", label, "BOTTOMRIGHT", 4, -5)
    labelButton:SetScript("OnClick", function()
        if check.IsEnabled and not check:IsEnabled() then return end
        check:SetChecked(not check:GetChecked())
        setVal(not not check:GetChecked())
        Offhand:ApplyFullLayout()
    end)
    check.labelButton = labelButton

    check:SetChecked(getVal())
    check:SetScript("OnClick", function(self)
        -- Original Wrath returns 1/nil. Settings and their saved values use booleans.
        setVal(not not self:GetChecked())
        Offhand:ApplyFullLayout()
    end)
    if (tooltipTitle or tooltipText) and Offhand.SetTooltip then
        Offhand:SetTooltip(check, tooltipTitle, tooltipText)
        Offhand:SetTooltip(labelButton, tooltipTitle, tooltipText)
    end
    return check
end

function Controls.SetCheckboxEnabled(check, enabled)
    if not check then return end
    if check.SetEnabled then check:SetEnabled(enabled) end
    if check.labelButton and check.labelButton.SetEnabled then
        check.labelButton:SetEnabled(enabled)
    end
    if check.SetAlpha then check:SetAlpha(enabled and 1 or 0.55) end
    if check.Text and check.Text.SetTextColor then
        if enabled then
            check.Text:SetTextColor(1, 1, 1)
        else
            check.Text:SetTextColor(0.55, 0.55, 0.55)
        end
    end
end

function Controls.SetChoiceSelected(button, selected)
    if not button then return false end
    button:SetEnabled(true)
    button.selected = selected and true or false
    if selected and button.LockHighlight then
        button:LockHighlight()
    elseif button.UnlockHighlight then
        button:UnlockHighlight()
    end
    if styledFrames[button] then Controls.StyleSurface(button, "button") end
    return true
end

function Controls.StackCards(parent, cards, spacing)
    if not parent or type(cards) ~= "table" then return 0 end
    spacing = tonumber(spacing) or 12
    local height = 0
    for _, card in ipairs(cards) do
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -height)
        height = height + card:GetHeight() + spacing
    end
    parent:SetHeight(height)
    return height
end

function Controls.MeasureSingleLine(fontString, text)
    local measure = fontString and (fontString.GetUnboundedStringWidth or fontString.GetStringWidth)
    local width = measure and measure(fontString)
    if type(width) == "number" and width > 0 then return math.ceil(width) end
    return #tostring(text or "") * 7
end

function Controls.MeasureWrappedText(fontString, text, width, lineHeight)
    if fontString and fontString.GetStringHeight then
        local ok, height = pcall(fontString.GetStringHeight, fontString)
        if ok and type(height) == "number" and height > 0 then return math.ceil(height) end
    end
    -- Conservative byte-based fallback for headless tests and clients that do
    -- not expose font metrics. UTF-8 expansion may add space, never truncate data.
    local columns = math.max(1, math.floor((tonumber(width) or 630) / 7))
    local lines = 0
    local plain = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    for line in (plain .. "\n"):gmatch("(.-)\n") do
        lines = lines + math.max(1, math.ceil(#line / columns))
    end
    return math.max(1, lines) * (lineHeight or 15)
end

-- Popup FontStrings can report only the rendered (already truncated) height.
-- Reserve space for all paragraphs even when native metrics still describe
-- the previous card. This affects addon-owned popup text only.
function Controls.MeasurePopupText(fontString, text, width)
    local measured = Controls.MeasureWrappedText(fontString, text, width)
    local plain = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local columns = math.max(1, math.floor((tonumber(width) or 464) / 8))
    local lines = 0
    for paragraph in (plain .. "\n"):gmatch("(.-)\n") do
        local used = 0
        lines = lines + 1
        for word in paragraph:gmatch("%S+") do
            if used > 0 and used + 1 + #word > columns then
                lines, used = lines + 1, 0
            end
            if used > 0 then used = used + 1 end
            used = used + #word
            while used > columns do lines, used = lines + 1, used - columns end
        end
    end
    return math.max(measured, lines * 18 + 8)
end

-- For addon-owned paragraph blocks that are assigned an explicit height.
-- Measure unconstrained content, not the previously visible/truncated lines.
function Controls.FitParagraphText(fontString, text, width)
    fontString:SetHeight(0)
    local height = Controls.MeasurePopupText(fontString, text, width)
    fontString:SetHeight(height)
    return height
end

function Controls.FitCompactParagraph(fontString, text, width)
    fontString:SetWidth(width)
    fontString:SetHeight(0)
    local height = fontString.GetStringHeight and fontString:GetStringHeight()
    if not (type(height) == "number" and height > 0 and fontString.IsTruncated
        and not fontString:IsTruncated()) then
        height = Controls.MeasurePopupText(fontString, text, width)
    end
    height = math.ceil(height) + 2
    fontString:SetHeight(height)
    return height
end

function Controls.CreateHelpButton(parent, title, ...)
    local button = Controls.CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(26, 24)
    button:SetText("?")
    Controls.SetButtonTextColor(button, .90, .81, .58)
    local paragraphs = {...}
    local popup
    button:SetScript("OnClick", function()
        local body = {}
        for _, paragraph in ipairs(paragraphs) do
            local text = type(paragraph) == "function" and paragraph() or paragraph
            if type(text) == "string" and text ~= "" then body[#body + 1] = text end
        end
        StaticPopupDialogs.OFFHAND_SETTINGS_HELP = {
            text = "|cffffd100%s|r\n\n%s",
            button1 = Offhand.L.BTN_CLOSE,
            timeout = 0, whileDead = true, hideOnEscape = true,
        }
        popup = Offhand:ShowPopup("OFFHAND_SETTINGS_HELP", title, table.concat(body, "\n\n"), button)
    end)
    button:SetScript("OnHide", function()
        if popup and popup.popupKey == "OFFHAND_SETTINGS_HELP" and popup.data == button then popup:Hide() end
        popup = nil
    end)
    if Offhand.SetTooltip then Offhand:SetTooltip(button, title) end
    return button
end

function Controls.GetCardContentTop(card, minimum)
    local width = math.max(1, card:GetWidth() - (card.helpButton and 52 or 24))
    card.title:SetWidth(width)
    if card.title.SetWordWrap then card.title:SetWordWrap(true) end
    return math.max(minimum or 32,
        Controls.MeasureWrappedText(card.title, card.sectionLabel, width) + 20)
end

function Controls.GetGuideLayout(titleHeight, bodyHeight, statusHeight, actionHeight, footerHeight, titleTop)
    local bodyTop = (titleTop or 88) + math.max(18, titleHeight or 0) + 12
    bodyHeight = math.max(15, bodyHeight or 0)
    statusHeight = math.max(42, statusHeight or 0)
    actionHeight = (actionHeight or 0) > 0 and math.max(26, actionHeight) or 0
    local statusBottom = 40 + math.max(28, footerHeight or 0)
    local actionBottom = statusBottom + statusHeight + 12
    local reserved = statusBottom + statusHeight
        + (actionHeight > 0 and (12 + actionHeight) or 0)
    return {
        bodyTop = bodyTop, bodyHeight = bodyHeight,
        statusBottom = statusBottom, statusHeight = statusHeight,
        actionBottom = actionBottom, actionHeight = actionHeight,
        height = math.max(430, bodyTop + bodyHeight + 16 + reserved),
    }
end

function Controls.GetWizardLayout(introHeight, progressHeight, cardHeight, validationHeight, footerHeight, minimumHeight)
    local progressTop = 54 + math.max(15, introHeight or 0) + 12
    local cardTop = progressTop + math.max(15, progressHeight or 0) + 12
    footerHeight = math.max(28, footerHeight or 0)
    validationHeight = math.max(1, validationHeight or 0)
    local validationBottom = 14 + footerHeight + 12
    return {
        progressTop = progressTop, cardTop = cardTop,
        footerHeight = footerHeight, validationHeight = validationHeight,
        validationBottom = validationBottom,
        height = math.max(minimumHeight or 454, cardTop + cardHeight + 12 + validationHeight + validationBottom),
    }
end

function Controls.LayoutChoiceDescriptions(parent, choices, columns)
    columns = math.max(1, math.floor(tonumber(columns) or 2))
    local padding, gap = 12, 16
    local cellWidth = (parent:GetWidth() - padding * 2 - gap * (columns - 1)) / columns
    local textWidth = math.max(1, cellWidth - 24)
    local top = Controls.GetCardContentTop(parent, 32)
    for first = 1, #choices, columns do
        local rowHeight = 0
        for column = 0, columns - 1 do
            local item = choices[first + column]
            if item then
                local radio, body = item.radio, item.body
                local label = radio.Text
                radio:ClearAllPoints()
                radio:SetPoint("TOPLEFT", parent, "TOPLEFT", padding + column * (cellWidth + gap), -top)
                if label.ClearAllPoints then label:ClearAllPoints() end
                label:SetPoint("TOPLEFT", radio, "TOPRIGHT", 6, 0)
                label:SetWidth(textWidth)
                if label.SetWordWrap then label:SetWordWrap(true) end
                local labelHeight = math.max(18,
                    Controls.MeasureWrappedText(label, radio.labelText, textWidth))
                if body.ClearAllPoints then body:ClearAllPoints() end
                body:SetPoint("TOPLEFT", radio, "TOPRIGHT", 6, -(labelHeight + 6))
                body:SetWidth(textWidth)
                if body.SetWordWrap then body:SetWordWrap(true) end
                local bodyHeight = Controls.MeasureWrappedText(body, item.text, textWidth)
                rowHeight = math.max(rowHeight, labelHeight + 6 + bodyHeight + 14)
            end
        end
        top = top + rowHeight
    end
    parent:SetHeight(top + padding)
    return top + padding
end

function Controls.CreateNativeRadioButton(parent, text, getVal, setVal, tooltipTitle, tooltipText)
    local radio = CreateFrame("CheckButton", nil, parent, "UIRadioButtonTemplate")
    radio:SetSize(18, 18)

    local label = radio:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("LEFT", radio, "RIGHT", 6, 1)
    label:SetText(text)
    radio.Text = label
    radio.labelText = text

    radio:SetChecked(getVal())
    local function Select()
        if radio.IsEnabled and not radio:IsEnabled() then return end
        setVal()
        Offhand.Options:RefreshPanel()
    end
    radio:SetScript("OnClick", Select)
    local labelButton = CreateFrame("Button", nil, radio)
    labelButton:SetPoint("TOPLEFT", label, "TOPLEFT", -2, 3)
    labelButton:SetPoint("BOTTOMRIGHT", label, "BOTTOMRIGHT", 2, -3)
    labelButton:SetScript("OnClick", Select)
    radio.labelButton = labelButton
    if (tooltipTitle or tooltipText) and Offhand.SetTooltip then
        Offhand:SetTooltip(radio, tooltipTitle, tooltipText)
        Offhand:SetTooltip(labelButton, tooltipTitle, tooltipText)
    end
    return radio
end

function Controls.ParseSliderInput(inputStr, minVal, maxVal, step, formatStr)
    if not inputStr then return nil end
    local hasExplicitPercent = tostring(inputStr):find("%%") ~= nil
    -- Accept decimal commas without silently turning 50,5% into 505%.
    -- These fields are ungrouped values, so mixed/repeated separators are
    -- ambiguous input rather than thousands separators to discard.
    local cleaned = tostring(inputStr):gsub("%%", ""):gsub("[^%d%.,%-]", "")
    local _, separators = cleaned:gsub("[%.,]", "")
    if separators > 1 then return nil end
    cleaned = cleaned:gsub(",", ".")
    local num = tonumber(cleaned)
    if not num then return nil end
    local isPercent = formatStr and formatStr:find("%%%%")
    if isPercent then
        if hasExplicitPercent then
            num = num / 100
        elseif maxVal <= 2.5 and num > 2.5 then
            num = num / 100
        end
    end
    local clamped = math.max(minVal, math.min(maxVal, num))
    local stepped = math.floor(((clamped - minVal) / step) + 0.5) * step + minVal
    stepped = math.floor(stepped * 10000 + 0.5) / 10000
    return math.max(minVal, math.min(maxVal, stepped))
end

Offhand.ParseSliderInput = function(self, ...)
    if type(self) == "table" and self == Offhand then
        return Controls.ParseSliderInput(...)
    end
    return Controls.ParseSliderInput(self, ...)
end

-- Measure the physical Offhand display inside a remembered side-by-side window.
-- Its visible edges can lie well inside the taller window's full height.
function Controls.CreateWorkspaceHeightControls(parent, onChanged)
    local L = Offhand.L or setmetatable({}, { __index = function(_, key) return key end })
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(480, 32)
    local start, top

    local function available(m)
        local db = Offhand.db
        return db and db.enabled and not InCombatLockdown() and not Offhand._displayGeometryTransitionActive
            and db.layoutPreset ~= "STACKED_VERTICAL" and db.primaryPosition ~= "TOP" and db.primaryPosition ~= "BOTTOM"
            and m and m.isSpanned and m.manualCanvas and m.manualCanvasID and not m.companionTopology
            and m.manualCanvasArrangement == "SIDE_BY_SIDE"
            and Offhand.ManualCanvas and Offhand.ManualCanvas.SetWorkspaceVerticalBounds
    end

    local function currentMetrics()
        return Offhand.Viewport and Offhand.Viewport:GetMetrics()
    end

    local function sameWindow(m)
        return available(m) and start and m.manualCanvasID == start.manualCanvasID
            and m.manualCanvasSource == start.manualCanvasSource
            and m.physicalWidth == start.physicalWidth and m.physicalHeight == start.physicalHeight
            and m.screenWidth == start.screenWidth and m.screenHeight == start.screenHeight
            and m.workspaceLeft == start.workspaceLeft and m.workspaceRight == start.workspaceRight
            and m.workspaceBottom == start.workspaceBottom and m.workspaceTop == start.workspaceTop
    end

    local function prompt(picker, key)
        local width = math.max(1, math.min(420, start.gameRight - start.gameLeft - 16))
        local text = L[key]
        local textWidth = math.max(1, width - 16)
        picker.label:SetWidth(textWidth)
        picker.label:SetText(text)
        picker.panel:SetSize(width, Controls.MeasureWrappedText(picker.label, text, textWidth) + 20)
    end

    local function createPicker()
        local picker = CreateFrame("Frame", nil, UIParent)
        picker:Hide()
        picker:SetAllPoints(UIParent)
        picker:SetFrameStrata("TOOLTIP")
        local panel = CreateFrame("Frame", nil, picker, not Offhand.isLegacyWrath and "BackdropTemplate" or nil)
        Controls.StyleSurface(panel, "window")
        picker.panel = panel
        picker.label = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        picker.label:SetPoint("CENTER")
        if picker.label.SetWordWrap then picker.label:SetWordWrap(true) end
        picker:SetScript("OnKeyDown", function(self, key)
            if key == "ESCAPE" then self:Hide() end
        end)
        picker:SetScript("OnEvent", function(self) self:Hide() end)
        picker:SetScript("OnHide", function(self)
            self:UnregisterAllEvents()
            self:EnableMouse(false)
            self:EnableKeyboard(false)
            start, top = nil, nil
        end)
        picker:SetScript("OnMouseDown", function(self, button)
            if button == "RightButton" then
                self:Hide()
                return
            end
            if button ~= "LeftButton" then return end
            if not sameWindow(currentMetrics()) then
                self:Hide()
                return
            end
            local scale = UIParent:GetEffectiveScale()
            local x, y = GetCursorPosition()
            x, y = x / scale, y / scale
            if x < start.workspaceLeft or x >= start.workspaceRight or y < 0 or y > start.screenHeight then return end
            if not top then
                if y <= 0 then return end
                top = y
                prompt(self, "WORKSPACE_HEIGHT_BOTTOM")
            elseif (top - y) * start.physicalHeight >= start.screenHeight then
                local saved = Offhand.ManualCanvas:SetWorkspaceVerticalBounds(start, y, top)
                self:Hide()
                if saved then onChanged() end
            end
        end)
        return picker
    end

    local function button(label, tip, click)
        local frame = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        frame:SetSize(224, 32)
        frame:SetText(L[label])
        frame:SetScript("OnClick", click)
        if Offhand.SetTooltip then Offhand:SetTooltip(frame, L[label], L[tip]) end
        return frame
    end
    row.measureButton = button("WORKSPACE_HEIGHT_MEASURE", "WORKSPACE_HEIGHT_TIP", function()
        local m = currentMetrics()
        if not available(m) then return end
        if not row.picker then row.picker = createPicker() end
        local picker = row.picker
        start, top = m, nil
        picker.panel:ClearAllPoints()
        picker.panel:SetPoint("CENTER", UIParent, "BOTTOMLEFT", (m.gameLeft + m.gameRight) / 2, (m.gameBottom + m.gameTop) / 2)
        prompt(picker, "WORKSPACE_HEIGHT_TOP")
        for _, event in ipairs({"DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_LEAVING_WORLD"}) do
            pcall(picker.RegisterEvent, picker, event)
        end
        picker:EnableMouse(true)
        picker:EnableKeyboard(true)
        if picker.SetPropagateKeyboardInput then picker:SetPropagateKeyboardInput(false) end
        picker:Show()
    end)
    row.measureButton:SetPoint("TOPLEFT")
    row.resetButton = button("WORKSPACE_HEIGHT_RESET", "WORKSPACE_HEIGHT_RESET_TIP", function()
        local m = currentMetrics()
        if available(m) and Offhand.ManualCanvas:SetWorkspaceVerticalBounds(m, 0, m.screenHeight) then
            onChanged()
        end
    end)
    row.resetButton:SetPoint("LEFT", row.measureButton, "RIGHT", 8, 0)
    row:SetScript("OnHide", function()
        if row.picker then row.picker:Hide() end
    end)
    function row:Refresh(m)
        if start and not sameWindow(m) then self.picker:Hide() end
        local enabled = not not available(m)
        self.measureButton:SetEnabled(enabled)
        self.resetButton:SetEnabled(enabled)
    end
    row:SetScript("OnEvent", function(self)
        if self:IsVisible() then self:Refresh(currentMetrics()) end
    end)
    row:RegisterEvent("PLAYER_REGEN_DISABLED")
    row:RegisterEvent("PLAYER_REGEN_ENABLED")
    return row
end

function Controls.CreateBottomControl(parent)
    local labels = Offhand.L or setmetatable({}, {
        __index = function(_, key) return key end,
    })
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(280, 46)
    local label = row:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    label:SetPoint("TOPLEFT", 0, 0)
    label:SetText(labels["LABEL_BOTTOM_OFFSET_SHORT"])
    label:SetWidth(280)
    if label.SetWordWrap then label:SetWordWrap(true) end
    local labelHeight = Controls.MeasureWrappedText(label, labels["LABEL_BOTTOM_OFFSET_SHORT"], 280)
    local input = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
    row.editBox = input
    input:SetSize(55, 22)
    input:SetPoint("TOPLEFT", 4, -(labelHeight + 6))
    input:SetAutoFocus(false)
    input:SetNumeric(true)
    input:SetMaxLetters(5)
    local function Refresh()
        input:SetText(tostring(math.floor(Offhand.db.gameBottomPixels or 0)))
    end
    local function Apply(delta)
        local value = tonumber(input:GetText())
        if not value then Refresh(); return end
        local _, height = GetPhysicalScreenSize()
        local desired = math.max(0, math.min(height - 1,
            math.floor(value + (delta or 0) + 0.5)))
        local changed = desired ~= (Offhand.db.gameBottomPixels or 0)
        Offhand.db.gameBottomPixels = desired
        Refresh()
        if changed then Controls.RequestGeometryLayout() end
    end
    local previous = input
    local actionHeight = 22
    for _, item in ipairs({ { "-1 px", -1 }, { "+1 px", 1 }, { labels["BTN_APPLY_SHORT"], 0 } }) do
        local button = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        local width = item[2] == 0 and 94 or 54
        button:SetSize(width, 22)
        button:SetPoint("LEFT", previous, "RIGHT", 6, 0)
        button:SetText(item[1])
        local height = math.max(22, Controls.MeasureWrappedText(
            button.GetFontString and button:GetFontString(), item[1], width - 10, 14) + 8)
        button:SetHeight(height)
        actionHeight = math.max(actionHeight, height)
        local delta = item[2]
        button:SetScript("OnClick", function() Apply(delta) end)
        previous = button
    end
    input:SetHeight(actionHeight)
    row:SetHeight(labelHeight + 6 + actionHeight)
    input:SetScript("OnEnterPressed", function(self) Apply(0); self:ClearFocus() end)
    input:SetScript("OnEscapePressed", function(self) Refresh(); self:ClearFocus() end)
    row.Refresh = Refresh
    row:SetScript("OnShow", Refresh)
    Refresh()
    return row
end
