--[[
    Offhand: Multi-Monitor Setup Addon
    UI/Onboarding.lua: account-wide first-launch installation and window setup guide

    This is intentionally separate from UI/Wizard.lua. Onboarding explains and
    verifies the installation workflow; the existing wizard calibrates a window
    that has already been spanned successfully.
--]]

local _, Offhand = ...
local Controls = assert(Offhand.UIControls, "Offhand UI controls must load before Onboarding")
local CreateFrame = Controls.CreateFrame
local L = Offhand.L

local Onboarding = {}
Offhand.Onboarding = Onboarding

local guideFrame
-- Keep persisted page IDs compatible. Former HUD-preview page 5 now aliases
-- calibration handoff 6; players see five tasks, not a disabled preview page.
local PAGE_COUNT = 6
local DISPLAY_PAGE_COUNT = 5
local resumeAfterDownload
local settingsReturnWatcher

local function SetShown(frame, shown)
    if frame.SetShown then frame:SetShown(shown)
    elseif shown then frame:Show()
    else frame:Hide() end
end

local function SetTextureColor(texture, r, g, b, a)
    if texture.SetColorTexture then texture:SetColorTexture(r, g, b, a)
    else texture:SetTexture(r, g, b, a) end
end

local function IsWrathWindowClient()
    return Offhand.isLegacyWrath and Offhand.clientBuild == "12340" and not (Offhand.IsMacClient and Offhand:IsMacClient())
end

local function IsWrathCompanionSetup()
    return IsWrathWindowClient() and Offhand.GetOnboardingSetupMethod and Offhand:GetOnboardingSetupMethod() == "COMPANION"
end

local modeCVars = {{"gxWindow", "1"}, {"gxMaximize", "0"}}

local function IsSecret(value)
    return issecretvalue and issecretvalue(value)
end

local function ReadModeCVar(getter, name)
    local ok, value = pcall(getter, name)
    if not ok or IsSecret(value) then return false end
    return true, value
end

local function WindowedState()
    local getter = C_CVar and C_CVar.GetCVar or GetCVar
    if type(getter) ~= "function" then return "UNKNOWN" end
    local known, uncertain = false, false
    for _, entry in ipairs(modeCVars) do
        local ok, value = ReadModeCVar(getter, entry[1])
        if ok and (value == "0" or value == "1") then
            known = true
            if value ~= entry[2] then
                if entry[1] == "gxMaximize" and IsWrathCompanionSetup() then
                    local read, windowed = pcall(getter, "gxWindow")
                    if read and windowed == "1" then return "WINDOWED" end
                end
                return "OTHER"
            end
        elseif not ok or (value ~= nil and value ~= "") then
            uncertain = true
        end
    end
    return known and not uncertain and "WINDOWED" or "UNKNOWN"
end

Onboarding.GetWindowedState = WindowedState

local function ClarityHint()
    return string.format(L["ONBOARD_CLARITY_TIMING"], "|cffffd100" .. L["DISPLAY_CHECK_TITLE"] .. "|r")
end

local function ModeBody(mode, method, expanded, showClarity)
    local key = mode == "WINDOWED" and "ONBOARD_MODE_READY_BODY"
        or (mode == "UNKNOWN" and "ONBOARD_MODE_UNKNOWN_BODY" or "ONBOARD_MODE_TASK_BODY")
    local text = L[key]
    if showClarity then text = text .. "\n\n" .. ClarityHint() end
    if expanded and method and not (mode == "WINDOWED" and IsWrathCompanionSetup()) then
        local helpKey = method == "MANUAL" and Offhand.IsMacClient and Offhand:IsMacClient()
            and "ONBOARD_MAC_WINDOWED_HELP"
            or ("ONBOARD_PATH_" .. method .. "_3")
        text = text .. "\n\n" .. L[helpKey]
    end
    return text
end

function Onboarding:SaveProgress(page)
    if Offhand.IsSetupComplete and not Offhand:IsSetupComplete()
        and Offhand.SetOnboardingResumeStep then
        Offhand:SetOnboardingResumeStep(page)
    end
end

-- Called directly by the guide and clarity check buttons. The caller owns
-- feedback and rechecks placement after the player spans the window.
function Onboarding:RequestWindowedMode()
    if InCombatLockdown and InCombatLockdown() then
        return false, "ONBOARD_DISPLAY_COMBAT"
    end
    if IsWrathCompanionSetup() and WindowedState() == "WINDOWED" then
        return true, "ONBOARD_WINDOWED_ALREADY"
    end
    -- Do not apply or discard somebody else's pending Graphics changes.
    if Offhand.Viewport:GraphicsSettingsOpen() then return false, "ONBOARD_WINDOWED_CLOSE_SETTINGS" end
    local getter = C_CVar and C_CVar.GetCVar or GetCVar
    local setter = C_CVar and C_CVar.SetCVar or SetCVar
    local info = C_CVar and C_CVar.GetCVarInfo or GetCVarInfo
    local apply = type(UpdateWindow) == "function" and UpdateWindow
        or (type(RestartGx) == "function" and RestartGx)
    if type(getter) ~= "function" then
        return false, "ONBOARD_WINDOWED_UNAVAILABLE"
    end
    local changes, known = {}, 0
    -- gxWindow is present on older clients with exclusive fullscreen. Modern
    -- clients may expose only gxMaximize. Never create an absent CVar.
    for _, entry in ipairs(modeCVars) do
        local ok, value = ReadModeCVar(getter, entry[1])
        if ok and (value == "0" or value == "1") then
            known = known + 1
            if value ~= entry[2] then
                if type(info) == "function" then
                    local readable, _, _, _, _, locked, secure, readOnly = pcall(info, entry[1])
                    if not readable or IsSecret(locked) or IsSecret(secure) or IsSecret(readOnly)
                        or locked or secure or readOnly then
                        return false, "ONBOARD_WINDOWED_UNAVAILABLE"
                    end
                end
                changes[#changes + 1] = {name = entry[1], old = value, value = entry[2]}
            end
        elseif not ok or (value ~= nil and value ~= "") then
            return false, "ONBOARD_WINDOWED_UNAVAILABLE"
        end
    end
    if known == 0 then
        return false, "ONBOARD_WINDOWED_UNAVAILABLE"
    end
    if #changes == 0 then
        return true, "ONBOARD_WINDOWED_ALREADY"
    end
    if type(setter) ~= "function" or not apply then return false, "ONBOARD_WINDOWED_UNAVAILABLE" end
    local changed = {}
    local function Restore()
        for index = #changed, 1, -1 do
            local entry = changed[index]
            pcall(setter, entry.name, entry.old)
        end
        return false, "ONBOARD_WINDOWED_UNAVAILABLE"
    end
    for _, entry in ipairs(changes) do
        -- Include a rejected write in rollback in case the API changed state
        -- before returning an error. Never use securecall to bypass restrictions.
        changed[#changed + 1] = entry
        local ok, accepted = pcall(setter, entry.name, entry.value)
        local readable, value = ReadModeCVar(getter, entry.name)
        if not ok or IsSecret(accepted) or accepted == false or not readable or value ~= entry.value then
            return Restore()
        end
    end
    if Offhand.DisplayIdentify then Offhand.DisplayIdentify:Hide() end
    local ok, accepted = pcall(apply)
    if not ok or IsSecret(accepted) or accepted == false then return Restore() end
    -- CVar readback is not proof of native window placement or a valid span.
    -- Keep the guide here and let the existing span verification run later.
    return true, "ONBOARD_WINDOWED_REQUESTED"
end

function Onboarding:SetWindowedMode()
    local f = guideFrame
    if not f then return false end
    f.modeRequestInProgress = true
    local success, key = self:RequestWindowedMode()
    f.modeRequestInProgress = nil
    if f.page == 3 and (key == "ONBOARD_WINDOWED_UNAVAILABLE" or key == "ONBOARD_WINDOWED_CLOSE_SETTINGS") then
        f.helpExpanded = true
        f:SetPage(3)
    end
    if f.RefreshModeState then f:RefreshModeState(false) end
    f:SetStatusText(L[key])
    return success
end

function Onboarding:OpenDisplaySettings()
    local f = guideFrame
    if not f then return false end
    if InCombatLockdown and InCombatLockdown() then
        f:SetStatusText(L["ONBOARD_DISPLAY_COMBAT"])
        return false
    end
    local open, panel
    if Settings and type(Settings.OpenToCategory) == "function" and SettingsPanel then
        panel = SettingsPanel
        local categoryID
        -- Category IDs vary by client. Match Blizzard's localized category name.
        if type(panel.GetAllCategories) == "function" and GRAPHICS_LABEL then
            for _, category in ipairs(panel:GetAllCategories() or {}) do
                if type(category.GetName) == "function" and category:GetName() == GRAPHICS_LABEL
                    and type(category.GetID) == "function" then
                    categoryID = category:GetID()
                    break
                end
            end
        end
        open = function() Settings.OpenToCategory(categoryID) end
    elseif VideoOptionsFrame and type(ShowUIPanel) == "function" then
        panel = VideoOptionsFrame
        open = function() ShowUIPanel(panel) end
    end
    if not open then
        f:SetStatusText(L["ONBOARD_DISPLAY_MANUAL"])
        return false
    end
    if Offhand.DisplayIdentify then Offhand.DisplayIdentify:Hide() end
    if Offhand.SetOnboardingResumeStep then Offhand:SetOnboardingResumeStep(f.page) end
    f:Hide()
    local ok = pcall(open)
    if not ok then
        if Offhand.SetOnboardingResumeStep then Offhand:SetOnboardingResumeStep(nil) end
        self:SaveProgress(f.page)
        f:Show()
        f:SetStatusText(L["ONBOARD_DISPLAY_MANUAL"])
        return false
    end
    -- Observe visibility from an addon-owned frame. Do not hook or annotate
    -- Blizzard's settings frames, and do not change any display CVars.
    if not settingsReturnWatcher then settingsReturnWatcher = CreateFrame("Frame") end
    local elapsed, interval, seen = 0, 0, false
    settingsReturnWatcher:SetScript("OnUpdate", function(self, delta)
        elapsed, interval = elapsed + delta, interval + delta
        if interval < 0.2 then return end
        interval = 0
        local shown = panel:IsShown()
        seen = seen or shown
        if (seen and not shown) or (not seen and elapsed >= 3) then
            self:SetScript("OnUpdate", nil)
            if Offhand.SetOnboardingResumeStep then Offhand:SetOnboardingResumeStep(nil) end
            Onboarding:SaveProgress(f.page)
            f:Show()
            if seen and f.page == 3 and f.RefreshModeState then
                f:RefreshModeState(true)
            else
                f:SetStatusText(L[seen and "ONBOARD_DISPLAY_RETURN" or "ONBOARD_DISPLAY_MANUAL"])
            end
        elseif elapsed >= 600 then
            -- Stop watching an abandoned settings session. The saved guide
            -- step remains available on reload/login or /offhand guide.
            self:SetScript("OnUpdate", nil)
        end
    end)
    return true
end

local function BringPopupForward(dialog)
    if not dialog then return nil end
    if dialog.SetFrameStrata then dialog:SetFrameStrata("TOOLTIP") end
    if dialog.Raise then dialog:Raise() end
    return dialog
end

local function PreparePlacementReload()
    if not Offhand.SetupPlacement:RequestReload() then return false end
    if type(OffhandCharDB) == "table" then OffhandCharDB.wizardRecoveryStep = nil end
    if Offhand.SetOnboardingResumeStep then Offhand:SetOnboardingResumeStep(4) end
    return true
end

StaticPopupDialogs["OFFHAND_CONFIRM_MANUAL_LAYOUT"] = {
    text = L["ONBOARD_MANUAL_CONFIRM_TEXT"] .. "\n\n" .. L["ONBOARD_CONFIRM_REVIEW"],
    button1 = L["ONBOARD_MANUAL_CONFIRM_ACCEPT"],
    button2 = L["BTN_BACK"],
    OnAccept = function(_, callback)
        if callback then callback() end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["OFFHAND_CONFIRM_MANUAL_LAYOUT_FOREVER"] = {
    text = L["ONBOARD_MANUAL_CONFIRM_TEXT_FOREVER"] .. "\n\n" .. L["ONBOARD_CONFIRM_REVIEW"],
    button1 = L["ONBOARD_MANUAL_CONFIRM_ACCEPT"],
    button2 = L["BTN_BACK"],
    OnAccept = function(_, callback)
        if callback then callback() end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["OFFHAND_CONFIRM_WINDOWED_MODE"] = {
    text = L["ONBOARD_MODE_CONFIRM_TEXT"],
    button1 = L["ONBOARD_MODE_CONFIRM_ACCEPT"],
    button2 = L["BTN_BACK"],
    OnAccept = function(_, callback) if callback then callback() end end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["OFFHAND_RESTART_GUIDE"] = {
    text = L["ONBOARD_RESTART_CONFIRM"],
    button1 = L["ONBOARD_RESTART_GUIDE"],
    button2 = CANCEL or L["BTN_BACK"],
    OnAccept = function(_, callback) if callback then callback() end end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

local function Metrics()
    return Offhand.Viewport and Offhand.Viewport.GetMetrics
        and Offhand.Viewport:GetMetrics() or nil
end

local function RestartPage()
    local page = type(OffhandCharDB) == "table" and OffhandCharDB.guideRestartPage
    if page == 1 or page == 2 then return page end
end

local function SetupInCombat()
    if InCombatLockdown and InCombatLockdown() then
        if Offhand.Print then Offhand:Print(L["ONBOARD_GUIDE_COMBAT"]) end
        return true
    end
end

function Onboarding:RequestRestart()
    if SetupInCombat() then return end
    local account, character, profile = OffhandDB, OffhandCharDB, Offhand.db
    local dialog = Offhand:ShowPopup("OFFHAND_RESTART_GUIDE", nil, nil, function()
        if account ~= OffhandDB or character ~= OffhandCharDB or profile ~= Offhand.db or SetupInCombat() then return end
        Offhand:RestartGuideProgress()
        self:Open("RESTART")
    end, guideFrame and guideFrame:IsShown() and guideFrame:GetDialogBounds(Metrics()) or nil)
    BringPopupForward(dialog)
    return dialog
end

local function FinitePositive(value)
    return not IsSecret(value) and type(value) == "number" and value == value
        and value > 0 and value < math.huge
end

local function FiniteNumber(value)
    return not IsSecret(value) and type(value) == "number" and value == value
        and value > -math.huge and value < math.huge
end

local function ActiveWorldFrameBounds()
    local wf = _G.WorldFrame
    if not wf or type(wf.GetRect) ~= "function" or type(wf.GetEffectiveScale) ~= "function"
        or not UIParent or type(UIParent.GetWidth) ~= "function"
        or type(UIParent.GetHeight) ~= "function"
        or type(UIParent.GetEffectiveScale) ~= "function" then
        return nil
    end
    local okRect, x, y, w, h = pcall(wf.GetRect, wf)
    local okWfScale, wfScale = pcall(wf.GetEffectiveScale, wf)
    local okUiScale, uiScale = pcall(UIParent.GetEffectiveScale, UIParent)
    local okSw, sw = pcall(UIParent.GetWidth, UIParent)
    local okSh, sh = pcall(UIParent.GetHeight, UIParent)
    if not (okRect and okWfScale and okUiScale and okSw and okSh) then return nil end
    if not (FiniteNumber(x) and FiniteNumber(y) and FinitePositive(w) and FinitePositive(h)
        and FinitePositive(wfScale) and FinitePositive(uiScale)
        and FinitePositive(sw) and FinitePositive(sh)) then
        return nil
    end
    local factor = wfScale / uiScale
    local left, bottom, width, height = x * factor, y * factor, w * factor, h * factor
    if width < 200 or height < 150 or left < -2 or bottom < -2
        or left + width > sw + 2 or bottom + height > sh + 2 then
        return nil
    end
    if width >= sw - 4 and height >= sh - 4 then return nil end
    return {
        isSpanned = true,
        gameLeft = left,
        gameBottom = bottom,
        gameRight = left + width,
        gameTop = bottom + height,
        gameWidth = width,
        gameHeight = height,
    }
end

local function ActiveCompanionDialogBounds(m)
    local viewport = Offhand.Viewport
    if not viewport or type(viewport.GetCompanionTopology) ~= "function" or not m then return nil end
    local pw, ph, sw, sh = m.physicalWidth, m.physicalHeight, m.screenWidth, m.screenHeight
    if not (FinitePositive(pw) and FinitePositive(ph) and FinitePositive(sw) and FinitePositive(sh)) then
        return nil
    end
    local topology, status = viewport:GetCompanionTopology(pw, ph, sw, sh)
    if not topology or status ~= "READY" or type(topology.game) ~= "table" then return nil end
    local game = topology.game
    local gx, gy, gw, gh = tonumber(game.x), tonumber(game.y), tonumber(game.width), tonumber(game.height)
    if not (FiniteNumber(gx) and FiniteNumber(gy) and FinitePositive(gw) and FinitePositive(gh)) then
        return nil
    end
    local uy = sh / ph
    return {
        isSpanned = true,
        gameLeft = gx * uy,
        gameBottom = gy * uy,
        gameRight = (gx + gw) * uy,
        gameTop = (gy + gh) * uy,
        gameWidth = gw * uy,
        gameHeight = gh * uy,
    }
end

local function DisplaySpanState(pw, ph)
    local viewport = Offhand.Viewport
    if not (FinitePositive(pw) and FinitePositive(ph))
        or not viewport or type(viewport.GetSetupDisplaySizes) ~= "function" then
        return "UNKNOWN"
    end
    local _, _, displays = viewport:GetSetupDisplaySizes()
    if type(displays) ~= "table" or #displays == 0 then return "UNKNOWN" end
    for _, display in ipairs(displays) do
        local dw, dh = display and display.width, display and display.height
        if FinitePositive(dw) and FinitePositive(dh) and pw <= dw + 2 and ph <= dh + 2 then
            return "FITS_ONE"
        end
    end
    return "EXCEEDS_ONE"
end

-- The new Companion file only becomes readable after Reload UI. Until then,
-- fit just this guide to a plausible screen, never the viewport or saved layout.
-- Accept a pair only when the observed canvas matches two reported displays.
local function PendingGuideBounds(m, flipped, guideSide)
    local pw, ph, sw, sh = m.physicalWidth, m.physicalHeight, m.screenWidth, m.screenHeight
    if not (FinitePositive(pw) and FinitePositive(ph) and FinitePositive(sw) and FinitePositive(sh))
        or math.abs(pw/ph - sw/sh) > .01 or not Offhand.Viewport.GetSetupDisplaySizes then return end
    local _, _, screens = Offhand.Viewport:GetSetupDisplaySizes()
    if type(screens) ~= "table" then return end
    local function Match(a,b) return math.abs(a-b) <= 2 end
    local function Valid(d) return d and FinitePositive(d.width) and FinitePositive(d.height) end
    for _, d in ipairs(screens) do
        if Valid(d) and pw <= d.width+2 and ph <= d.height+2 then return end
    end
    for i, a in ipairs(screens) do
        for j = i+1, #screens do
            local b = screens[j]
            if Valid(a) and Valid(b) then
                local across = Match(pw,a.width+b.width) and Match(ph,math.max(a.height,b.height))
                local stacked = Match(ph,a.height+b.height) and Match(pw,math.max(a.width,b.width))
                if across or stacked then
                    local side = guideSide or (Offhand.db and Offhand.db.primaryPosition)
                    local first = across and side == "LEFT" or stacked and side ~= "TOP"
                    if flipped then first = not first end
                    -- The perpendicular offset isn't reported by WoW. Keep the
                    -- dialog in the common band for a mixed-height/width pair.
                    local w = across and math.max(a.width,b.width) or math.min(a.width,b.width)
                    local h = across and math.min(a.height,b.height) or math.max(a.height,b.height)
                    if flipped or guideSide then
                        if across then w = math.min(a.width,b.width) else h = math.min(a.height,b.height) end
                    end
                    local width, height = sw*w/pw, sh*h/ph
                    local x = across and (first and 0 or sw-width) or (sw-width)/2
                    local y = stacked and (first and 0 or sh-height) or (sh-height)/2
                    return {isSpanned=true, guideOnly=true, gameLeft=x, gameBottom=y,
                        gameRight=x+width, gameTop=y+height, gameWidth=width, gameHeight=height}
                end
            end
        end
    end
end

local function AddGuideSizeButtons(f)
    -- An unmeasured native span can hide the virtual canvas center below a
    -- bezel. Keep the clicked header corner reachable as the footer moves up.
    local rightFraction, topFraction
    local function RememberHeader()
        local right, top = f:GetRight(), f:GetTop()
        local width, height = UIParent:GetWidth(), UIParent:GetHeight()
        if right and top and width > 0 and height > 0 then
            rightFraction, topFraction = right * f:GetScale() / width, top * f:GetScale() / height
        end
    end
    function f:ApplyDialogAnchor(m, scale)
        if m and (m.isSpanned or m.topologyStatus == "RESTORED") then
            rightFraction, topFraction = nil, nil
        end
        if not rightFraction then return end
        local width, height = UIParent:GetWidth(), UIParent:GetHeight()
        local right = math.max(self:GetWidth() * scale, math.min(width, rightFraction * width))
        local top = math.max(self:GetHeight() * scale, math.min(height, topFraction * height))
        self:ClearAllPoints()
        self:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right / scale, top / scale)
        return true
    end
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if rightFraction then RememberHeader() end
    end)
    local step = 10
    local function AddButton(label, tooltip, delta, neighbor)
        local button = CreateFrame("Button", nil, f.header or f, "UIPanelButtonTemplate")
        button:SetSize(26, 24)
        button:SetPoint("RIGHT", neighbor, "LEFT", -4, 0)
        button:SetText(label)
        if Offhand.SetTooltip then Offhand:SetTooltip(button, tooltip) end
        button:SetScript("OnClick", function()
            local nextStep = math.max(4, math.min(10, step + delta))
            if step == nextStep then return end
            local bounds = f:GetDialogBounds(Metrics())
            if not bounds or not bounds.isSpanned then RememberHeader() end
            step = nextStep
            f.dialogFitFraction = step / 10
            f.smallerButton:SetEnabled(step > 4)
            f.largerButton:SetEnabled(step < 10)
            f:CenterInMainhand()
        end)
        button:Show()
        return button
    end
    f.largerButton = AddButton("+", L.ONBOARD_GUIDE_LARGER, 1, f.closeButton)
    f.smallerButton = AddButton("-", L.ONBOARD_GUIDE_SMALLER, -1, f.largerButton)
    f.largerButton:SetEnabled(false)
    local move = CreateFrame("Button", nil, f.header or f, "UIPanelButtonTemplate")
    move:SetSize(38, 24)
    move:SetPoint("RIGHT", f.smallerButton, "LEFT", -4, 0)
    move:SetText("< >")
    if Offhand.SetTooltip then Offhand:SetTooltip(move, L.ONBOARD_MOVE_GUIDE) end
    move:SetScript("OnClick", function()
        local bounds = f:GetDialogBounds(Metrics())
        if not bounds or not bounds.guideOnly then return end
        f.guideFlipped = not f.guideFlipped
        f:CenterInMainhand()
    end)
    move:Hide()
    f.moveGuide = move
end

local function SupportsGeneratedMainhandLayout()
    return (Offhand.GetHUDLayoutProvider and Offhand.GetHUDLayoutProvider())
        or (type(Offhand.HasBlizzardEditMode) == "function" and Offhand:HasBlizzardEditMode())
end

local function SetupStatus()
    local m = Metrics()
    local method = Offhand.GetOnboardingSetupMethod
        and Offhand:GetOnboardingSetupMethod() or nil
    if Offhand._displayGeometryTransitionActive then
        return false, L["ONBOARD_STATUS_GEOMETRY_SETTLING"]
    end
    if WindowedState() == "OTHER" then
        return false, L["ONBOARD_STATE_MODE_OTHER"]
    end
    if not method then
        return false, L["ONBOARD_STATUS_METHOD_REQUIRED"]
    end
    if not m then
        return false, L["ONBOARD_STATUS_NOT_SPANNED"]
    end
    if method == "COMPANION" and m.topologyStatus == "MISMATCH" then
        if IsWrathCompanionSetup() and type(C_Realm) ~= "table"
            and Offhand.Viewport:IsWrathWindowPairMissing() then
            return false, L["ONBOARD_STATUS_WRATH_WINDOW_MISSING"]
        end
        return false, L["ONBOARD_STATUS_TOPOLOGY_MISMATCH"]
    end
    -- Reported display modes do not tell us which physical screens the window
    -- actually covers or where their edges meet. Therefore an
    -- absent Companion topology cannot honestly distinguish a dual-display
    -- span, an intentional single-ultrawide split, and an ordinary window.
    -- Require the player to acknowledge the manual logical split instead of
    -- reporting an automatic detection that the client cannot perform.
    if method == "COMPANION" and not m.companionTopology then
        return false, L["ONBOARD_STATUS_COMPANION_RELOAD_REQUIRED"]
    end
    if method == "MANUAL" or method == "FANCYZONES" then
        local preview = Offhand.Viewport and Offhand.Viewport.GetManualPreviewMetrics
            and Offhand.Viewport:GetManualPreviewMetrics(method == "MANUAL") or nil
        if not preview or not preview.physicalWidth or preview.physicalWidth <= 0
            or not preview.physicalHeight or preview.physicalHeight <= 0 then
            return false, L["ONBOARD_STATUS_NOT_SPANNED"]
        end
        return true, L["ONBOARD_STATUS_MANUAL_CONFIRM"], true, preview
    end
    if not m.isSpanned then
        return false, L["ONBOARD_STATUS_NOT_SPANNED"]
    end
    if m.companionVersionStatus == "MISMATCH" then
        return false, string.format(L["ONBOARD_STATUS_VERSION_MISMATCH"],
            tostring(m.companionVersion or "?"),
            tostring(m.expectedCompanionVersion or Offhand.companionFullVersion or "?"))
    end
    if m.companionVersionStatus == "UNKNOWN" then
        return true, L["ONBOARD_STATUS_VERSION_UNKNOWN"]
    end
    return true, L["ONBOARD_STATUS_READY"]
end

-- A completed reload and valid placement are separate facts. A rejected or
-- missing bridge needs another span attempt, not an endless Reload UI action.
local function NeedsPlacementRetry(stage, ready)
    if ready or (stage ~= "CONFIRM" and stage ~= "READY") then return false end
    if Offhand._displayGeometryTransitionActive or WindowedState() == "OTHER" then return false end
    local m = Metrics()
    return Offhand:GetOnboardingSetupMethod() == "COMPANION" and m
        and (m.topologyStatus == "MISMATCH" or not m.companionTopology) or false
end

-- Re-evaluate on click. A missing platform API, a restart, or a deliberate
-- alternative keeps the full method chooser. No new saved progress values.
local function OfferCompanion(frame)
    if frame.layoutNotice or frame.calibrationResumeStep or RestartPage()
        or IsWrathWindowClient() or Offhand:IsSetupComplete() then return false end
    local method = Offhand:GetOnboardingSetupMethod()
    if method and method ~= "COMPANION" then return false end
    if Offhand.IsMacClient and Offhand:IsMacClient() then return false end
    if type(IsWindowsClient) == "function" then return IsWindowsClient() == true end
    return type(IsMacClient) == "function" and IsMacClient() == false
end

local function WindowReady()
    return WindowedState() == "WINDOWED" and not Offhand._displayGeometryTransitionActive
        and not (Offhand.Viewport and Offhand.Viewport.GraphicsSettingsOpen
            and Offhand.Viewport:GraphicsSettingsOpen())
end

function Onboarding:CreateFrame()
    if guideFrame then return guideFrame end
    if not CreateFrame then return nil end

    local f = CreateFrame("Frame", "OffhandFirstLaunchFrame", UIParent,
        not Offhand.isLegacyWrath and "BackdropTemplate" or nil)
    f:SetSize(660, 430)
    Controls.RegisterDialog(f)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    -- Deliberately not an Escape-dismissable UISpecialFrame. Keep the explicit
    -- close button without changing global bindings; close cleanly out of combat.
    if f.SetPropagateKeyboardInput then
        f:EnableKeyboard(true)
        f:SetPropagateKeyboardInput(true)
        f:SetScript("OnKeyDown", function(self, key)
            if InCombatLockdown and InCombatLockdown() then return end
            local focused = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
            if key == "ESCAPE" and not focused then
                self:SetPropagateKeyboardInput(false)
                self:Hide()
                if Offhand.Print and L["ONBOARD_CLOSED_CHAT"] then
                    Offhand:Print(L["ONBOARD_CLOSED_CHAT"])
                end
            else
                self:SetPropagateKeyboardInput(true)
            end
        end)
    end

    if Offhand.Themes and Offhand.Themes.ApplyBackdrop then
        Offhand.Themes:ApplyBackdrop(f, (Offhand.db and Offhand.db.theme) or "CLASSIC", 1)
    end
    if Offhand.Themes and Offhand.Themes.CreateBayHeader then
        f.header = Offhand.Themes:CreateBayHeader(f, L["ONBOARD_TITLE"])
    end

    local close = CreateFrame("Button", nil, f.header or f, "UIPanelCloseButton")
    close:SetSize(28, 28)
    if f.header then
        close:SetPoint("RIGHT", f.header, "RIGHT", -6, 0)
        f.header.uiSetupSurface = true
        Controls.StyleSurface(f.header, "header")
    else close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -18, -18) end
    close:SetScript("OnClick", function()
        f:Hide()
        if Offhand.Print and L["ONBOARD_CLOSED_CHAT"] then
            Offhand:Print(L["ONBOARD_CLOSED_CHAT"])
        end
    end)
    f.closeButton = close
    AddGuideSizeButtons(f)

    local step = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    step:SetPoint("TOPLEFT", f, "TOPLEFT", 24, -58)
    f.stepText = step
    step:SetWidth(612)

    local rail = Offhand.SetupVisuals:CreateProgress(f,612)
    rail:SetPoint("TOPLEFT",f,"TOPLEFT",24,-84)
    f.progressRail = rail
    local taskCard = CreateFrame("Frame",nil,f,not Offhand.isLegacyWrath and "BackdropTemplate" or nil)
    taskCard.uiSetupSurface=true
    Controls.StyleSurface(taskCard,"card")
    taskCard:EnableMouse(false)
    f.taskCard=taskCard
    f.uiSetupSurface=true
    Controls.StyleSurface(f,"window")

    local title = taskCard:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 24, -88)
    title:SetPoint("TOPRIGHT", f, "TOPRIGHT", -24, -88)
    title:SetJustifyH("LEFT")
    f.pageTitle = title

    local body = taskCard:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    body:SetPoint("TOPLEFT", f, "TOPLEFT", 24, -126)
    body:SetPoint("TOPRIGHT", f, "TOPRIGHT", -24, -126)
    body:SetHeight(190)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    if body.SetWordWrap then body:SetWordWrap(true) end
    f.pageBody = body

    local illustration = Offhand.SetupVisuals:CreateIllustration(taskCard,588)
    f.modeIllustration=illustration

    local dragBar = CreateFrame("Frame", nil, taskCard)
    dragBar:SetSize(588, 52)
    dragBar:Hide()
    local dragPrompt = dragBar:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    dragPrompt:SetPoint("TOPLEFT", dragBar, "TOPLEFT", 0, 0)
    dragPrompt:SetPoint("TOPRIGHT", dragBar, "TOPRIGHT", 0, 0)
    dragPrompt:SetJustifyH("LEFT")
    if dragPrompt.SetWordWrap then dragPrompt:SetWordWrap(true) end
    dragBar.prompt = dragPrompt
    dragBar.buttons = {}
    local dragOptions = {
        { id = "LEFT", key = "MANUAL_DRAG_SIDE_LEFT" },
        { id = "RIGHT", key = "MANUAL_DRAG_SIDE_RIGHT" },
        { id = "TOP", key = "MANUAL_DRAG_SIDE_TOP" },
        { id = "BOTTOM", key = "MANUAL_DRAG_SIDE_BOTTOM" },
        { id = "ULTRAWIDE", key = "MANUAL_DRAG_SIDE_ULTRAWIDE" },
    }
    local dragGap = 6
    local dragBtnW = math.floor((588 - dragGap * (#dragOptions - 1)) / #dragOptions)
    for index, option in ipairs(dragOptions) do
        local btn = CreateFrame("Button", nil, dragBar, "UIPanelButtonTemplate")
        btn:SetSize(dragBtnW, 24)
        btn:SetPoint("BOTTOMLEFT", dragBar, "BOTTOMLEFT", (index - 1) * (dragBtnW + dragGap), 0)
        btn:SetText(L[option.key])
        btn.sideId = option.id
        btn.labelKey = option.key
        btn:SetScript("OnClick", function()
            f.manualOffhandSide = option.id
            if option.id == "ULTRAWIDE" and Offhand.ManualCanvas and Offhand.ManualCanvas.StageWindowLayout then
                Offhand.ManualCanvas:StageWindowLayout(nil)
            end
            f:RefreshPlacementState()
        end)
        dragBar.buttons[index] = btn
    end
    f.dragDirectionBar = dragBar

    -- Companion's selected display is not available to Lua until reload.
    -- This is a temporary guide anchor only, independent of manual setup.
    local guideBar = CreateFrame("Frame", nil, taskCard)
    guideBar:SetSize(588, 52)
    guideBar:Hide()
    guideBar.prompt = guideBar:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    guideBar.prompt:SetPoint("TOPLEFT", guideBar, "TOPLEFT", 0, 0)
    guideBar.prompt:SetPoint("TOPRIGHT", guideBar, "TOPRIGHT", 0, 0)
    guideBar.prompt:SetJustifyH("LEFT")
    guideBar.prompt:SetText(L["ONBOARD_GUIDE_SCREEN"])
    guideBar.buttons = {}
    for i = 1, 4 do
        local option = dragOptions[i]
        local btn = CreateFrame("Button", nil, guideBar, "UIPanelButtonTemplate")
        btn:SetSize(142, 24)
        btn:SetPoint("BOTTOMLEFT", guideBar, "BOTTOMLEFT", (i-1)*148, 0)
        btn:SetText(L[option.key])
        btn.sideId = option.id
        btn:SetScript("OnClick", function()
            f.guideSide, f.guideFlipped = option.id, nil
            f:RefreshPlacementState()
            f:CenterInMainhand()
        end)
        guideBar.buttons[i] = btn
    end
    f.guideDirectionBar = guideBar

    local status = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    status:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 24, 74)
    status:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -24, 74)
    status:SetHeight(42)
    status:SetJustifyH("CENTER")
    status:SetJustifyV("MIDDLE")
    if status.SetWordWrap then status:SetWordWrap(true) end
    f.statusText = status

    local action = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    action:SetSize(190, 26)
    action:SetPoint("BOTTOM", f, "BOTTOM", 0, 115)
    f.actionButton = action

    local secondaryAction = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    secondaryAction:SetSize(190, 26)
    secondaryAction:SetPoint("LEFT", action, "RIGHT", 12, 0)
    f.secondaryActionButton = secondaryAction

    local tertiaryAction = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    tertiaryAction:SetSize(190, 26)
    tertiaryAction:SetPoint("LEFT", secondaryAction, "RIGHT", 12, 0)
    f.tertiaryActionButton = tertiaryAction

    local function OpenDisplayCheck()
        if Offhand._displayGeometryTransitionActive then return end
        Offhand.DisplayCheck:Open(f)
    end

    local back = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    back:SetSize(96, 28)
    back:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 24, 24)
    back:SetText(L["BTN_BACK"])
    back:SetScript("OnClick", function()
        if f.page == 2 and f.methodDetails then
            f.methodDetails = nil
            f:SetPage(2)
        else
            f:SetPage(f.page == 6 and 4 or f.page - 1)
        end
    end)
    f.backButton = back

    local pauseButton = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    pauseButton:SetSize(112, 28)
    pauseButton:SetPoint("LEFT", back, "RIGHT", 8, 0)
    pauseButton:SetText(L["ONBOARD_PAUSE_SETUP"])
    pauseButton:SetScript("OnClick", function()
        if Offhand.SetAutomaticSetupSuppressed then Offhand:SetAutomaticSetupSuppressed(true) end
        f:Hide()
        if Offhand.Print and L["ONBOARD_PAUSED_CHAT"] then
            Offhand:Print(L["ONBOARD_PAUSED_CHAT"])
        end
    end)
    f.pauseButton = pauseButton

    local help = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    help:SetSize(172, 28)
    help:SetPoint("BOTTOM", 4, 24)
    help:SetScript("OnClick", function()
        f.helpExpanded = not f.helpExpanded
        f:SetPage(f.page)
    end)
    f.helpButton = help

    local nextButton = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    nextButton:SetSize(200, 28)
    nextButton:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -24, 24)
    local function UseCompanionLayout(adjust, mapTarget)
        local ready = SetupStatus()
        local stage, signature = Offhand.SetupPlacement:GetStage()
        if f.page ~= 4 or Offhand:GetOnboardingSetupMethod() ~= "COMPANION"
            or not ready or signature ~= f.reviewSignature
            or (stage ~= "CONFIRM" and stage ~= "READY")
            or not Offhand.SetupPlacement:Confirm(signature) then
            f:RefreshPlacementState()
            return
        end
        Onboarding:SaveProgress(6)
        Offhand:MarkWelcomeDismissed()
        Offhand.Wizard:UseConfirmedCompanionLayout(adjust, f.shortRoute, mapTarget)
    end
    nextButton:SetScript("OnClick", function()
        if f.layoutNotice then
            if f.layoutNotice == "pending" then
                f.layoutNotice = Offhand.Mainhand:CaptureOriginalLayout()
                f:SetPage(1)
                return
            end
            OffhandDB.onboarding.layoutNoticeAccepted = true
            if Offhand.isForever and Offhand.ForeverPersistence then
                Offhand.ForeverPersistence:SaveProfileSnapshot(true)
            end
            f.layoutNotice = nil
            f:SetPage(f.afterNotice or 1)
            f.afterNotice = nil
            return
        end
        if f.page == 1 and f.calibrationResumeStep then
            if not SetupInCombat() then Offhand.Wizard:ContinueFromGuide() end
            return
        end
        if f.page == 1 and f.quickStart then
            if not OfferCompanion(f) then f:SetPage(1); return end
            if not SetupInCombat() then f:SelectMethod("COMPANION", true) end
            return
        end
        if f.page == 2 then
            if f.methodDetails then return end
            f:SetStatusText("|cffff5555" .. L["ONBOARD_STATUS_METHOD_REQUIRED"] .. "|r")
            return
        end
        if f.page == 3 then
            if WindowedState() == "OTHER" then
                f:SetStatusText(L["ONBOARD_STATE_MODE_OTHER"])
                return
            end
            if Offhand._displayGeometryTransitionActive then
                f:SetStatusText(L["ONBOARD_STATUS_GEOMETRY_SETTLING"])
                return
            end
            if WindowedState() == "UNKNOWN" then
                local dialog = Offhand:ShowPopup("OFFHAND_CONFIRM_WINDOWED_MODE", nil, nil, function()
                    if f.page ~= 3 then return end
                    if WindowedState() == "OTHER" or Offhand._displayGeometryTransitionActive
                        or (InCombatLockdown and InCombatLockdown()) then
                        f:RefreshModeState(true)
                        return
                    end
                    f:SetPage(4)
                end)
                BringPopupForward(dialog)
                return
            end
        end
        if f.page == 4 then
            if Offhand:GetOnboardingSetupMethod() == "COMPANION" then
                UseCompanionLayout(false)
                return
            end
            local ready, message = SetupStatus()
            local stage, signature = Offhand.SetupPlacement:GetStage()
            if not ready then f:SetStatusText("|cffff5555" .. message .. "|r"); return end
            if (stage ~= "CONFIRM" and stage ~= "READY") or (InCombatLockdown and InCombatLockdown()) then
                f:RefreshPlacementState()
                return
            end
            local revision = f.placementRevision
            local popup = Offhand.isForever and "OFFHAND_CONFIRM_MANUAL_LAYOUT_FOREVER"
                or "OFFHAND_CONFIRM_MANUAL_LAYOUT"
            local dialog = Offhand:ShowPopup(popup, nil, nil, function()
                if not f:IsShown() or f.page ~= 4 or f.placementRevision ~= revision then return end
                local currentStage, currentSignature = Offhand.SetupPlacement:GetStage()
                local valid, reason, confirmManual, preview = SetupStatus()
                if not valid or currentSignature ~= signature
                    or (currentStage ~= "CONFIRM" and currentStage ~= "READY")
                    or (InCombatLockdown and InCombatLockdown()) then
                    f:RefreshPlacementState()
                    if not valid then f:SetStatusText(reason) end
                    return
                end
                if confirmManual then
                    local method = Offhand:GetOnboardingSetupMethod()
                    local ok = Offhand.ManualCanvas and Offhand.ManualCanvas:RememberFromMetrics(preview, nil, method)
                    if not ok then f:SetStatusText(L["ONBOARD_STATUS_NOT_SPANNED"]); return end
                end
                if not Offhand.SetupPlacement:Confirm(signature) then f:RefreshPlacementState(); return end
                if confirmManual and Offhand.Canvas and Offhand.isForever then
                    Offhand.Canvas.workspaceRestorePending = true
                end
                if confirmManual and Offhand.ApplyFullLayout then Offhand:ApplyFullLayout() end
                f:SetPage(6)
            end, f:GetDialogBounds(Metrics()))
            BringPopupForward(dialog)
            return
        end
        if f.page == 1 then
            local m = Metrics()
            if not RestartPage()
                and Offhand.GetOnboardingSetupMethod and Offhand:GetOnboardingSetupMethod() == "COMPANION"
                and not (Offhand.IsMacClient and Offhand:IsMacClient())
                and not IsWrathCompanionSetup() and WindowReady()
                and m and m.companionTopology and m.isSpanned and m.topologyStatus == "READY" then
                f:SetPage(4)
                return
            end
        end
        if f.page < PAGE_COUNT then
            f:SetPage(f.page + 1)
            return
        end
        local ready, message = SetupStatus()
        local m = Metrics()
        local placementReady = Offhand.SetupPlacement:GetStage() == "READY"
        if not ready or not m or not m.isSpanned or not placementReady then
            f:SetPage(4)
            f:SetStatusText(not placementReady and L["ONBOARD_CHECKPOINT_REQUIRED"]
                or message or L["ONBOARD_STATUS_NOT_SPANNED"])
            return
        end
        Onboarding:SaveProgress(6)
        if Offhand.MarkWelcomeDismissed then Offhand:MarkWelcomeDismissed() end
        f:Hide()
        if Offhand.Wizard and Offhand.Wizard.Open then Offhand.Wizard:Open() end
    end)
    f.nextButton = nextButton

    local manualSideMap = {
        LEFT = { mainSide = "RIGHT", arrangement = "SIDE_BY_SIDE" },
        RIGHT = { mainSide = "LEFT", arrangement = "SIDE_BY_SIDE" },
        TOP = { mainSide = "BOTTOM", arrangement = "STACKED" },
        BOTTOM = { mainSide = "TOP", arrangement = "STACKED" },
        ULTRAWIDE = { mainSide = nil, arrangement = "SIDE_BY_SIDE" },
    }

    local function DefaultOffhandSide()
        local pos = Offhand.db and Offhand.db.primaryPosition
        if pos == "LEFT" then return "RIGHT"
        elseif pos == "RIGHT" then return "LEFT"
        elseif pos == "BOTTOM" then return "TOP"
        elseif pos == "TOP" then return "BOTTOM" end
        return "LEFT"
    end

    function f:UpdateRecommendedAction()
        local recommended = self.nextButton
        if self.page == 2 then
            recommended = self.methodDetails and self.secondaryActionButton or self.actionButton
            local m = Metrics()
            if self.methodDetails == "COMPANION" and m and m.companionTopology then recommended = self.actionButton end
        elseif self.page == 3 then
            local mode = WindowedState()
            recommended = mode == "OTHER" and self.actionButton
                or (mode == "UNKNOWN" and self.secondaryActionButton or self.nextButton)
        elseif self.page == 4 then
            recommended = self.actionButton:IsShown() and self.actionButton or self.nextButton
            if WindowedState() == "OTHER" then recommended = self.backButton end
        end
        self.recommendedButton = nil
        for _, button in ipairs({self.actionButton,self.secondaryActionButton,self.tertiaryActionButton,self.nextButton,self.backButton}) do
            local active = button == recommended and button:IsShown()
                and (not button.IsEnabled or button:IsEnabled())
            active=Controls.SetRecommendedButton(button, active)
            if active then self.recommendedButton = button end
        end
    end

    function f:RefreshPlacementState()
        if self.page ~= 4 then return end
        if IsWrathCompanionSetup() then Offhand.SetupPlacement:AwaitCoAWindow() end
        local stage, signature = Offhand.SetupPlacement:GetStage()
        local method = Offhand:GetOnboardingSetupMethod()
        local companion = method == "COMPANION"
        local combat = InCombatLockdown and InCombatLockdown()
        local ready, message = SetupStatus()
        local retryPlacement = NeedsPlacementRetry(stage, ready)
        local needsSpan = stage == "SPAN" or retryPlacement
        local showGuideSide = needsSpan and companion and not IsWrathWindowClient()
        if showGuideSide then
            local m = Metrics()
            showGuideSide = m and not (m.companionTopology or m.isSpanned or PendingGuideBounds(m))
        end
        SetShown(guideBar, showGuideSide)
        if showGuideSide then
            for _, btn in ipairs(guideBar.buttons) do
                Controls.SetChoiceSelected(btn, btn.sideId == self.guideSide)
            end
        end
        local phase = needsSpan and 1 or stage == "RELOAD" and 2 or 3
        self.placementPhase = phase
        local manualReload = not Offhand:GetReloadUIFunction()
        self.reviewSignature = phase == 3 and ready and signature or nil
        local phaseTitleKey = phase == 1 and "ONBOARD_PLACE_TITLE"
            or (phase == 2 and "ONBOARD_RELOAD_PHASE_TITLE" or "ONBOARD_CONFIRM_PHASE_TITLE")
        -- The first activation changes UIParent scale and frame positions.
        -- Show the planned split here and leave activation to the user's click.
        local review = companion and phase == 3
        self.previewSplit = review and ready and not (Offhand.db and Offhand.db.enabled)
        self.pageTitle:SetText(L[self.previewSplit and "QUICK_PENDING" or review and "QUICK_CHECK" or phaseTitleKey])
        local wrathAwaitingSpan = false
        if IsWrathCompanionSetup() then
            local m = Metrics()
            wrathAwaitingSpan = not (m and (m.isSpanned or Offhand.Viewport:GetWrathGuidePreview(m)))
        end
        local key = needsSpan and ("ONBOARD_SPAN_" .. (method or "MANUAL"))
            or (stage == "RELOAD" and (manualReload and "SETUP_MANUAL_RELOAD" or "ONBOARD_RELOAD_TASK")
                or "ONBOARD_CONFIRM_TASK")
        local buttonKey = needsSpan and (companion and "ONBOARD_RELOAD_UI" or "ONBOARD_SPAN_ACK")
            or stage == "RELOAD" and "ONBOARD_RELOAD_UI" or "ONBOARD_CONFIRM_PLACEMENT"
        local nextLabel = "|cffffd100" .. L[buttonKey] .. "|r"
        local checkLabel = "|cffffd100" .. L["DISPLAY_CHECK_TITLE"] .. "|r"
        local text
        if needsSpan then
            text = string.format(L[key], checkLabel, nextLabel)
            if wrathAwaitingSpan then text = L["ONBOARD_COA_FIRST_SPAN"] end
            local mac = Offhand.IsMacClient and Offhand:IsMacClient()
            if mac and method == "MANUAL" then
                text = L["ONBOARD_MAC_DISPLAY_PLACEMENT"] .. "\n\n" .. text
            elseif not mac and (method == "FANCYZONES" or (method == "MANUAL" and self.helpExpanded)) then
                text = L["ONBOARD_WINDOWS_DISPLAY_PLACEMENT"] .. "\n\n" .. text
            end
        elseif review then
            -- The optional clarity check still has its own button below the diagram.
            text = self.previewSplit and string.format(L["QUICK_PENDING_BODY"],
                "|cffffbd0aMainhand|r", "|cff26a8c4Offhand|r") or L["QUICK_REVIEW"]
        else
            text = ClarityHint() .. "\n\n" .. string.format(L[key], nextLabel)
        end
        if needsSpan and method == "MANUAL" then
            local side = self.manualOffhandSide
            if not manualSideMap[side] then
                side = DefaultOffhandSide()
                self.manualOffhandSide = side
            end
            local map = manualSideMap[side]
            self.dragDirectionBar.prompt:SetText(L["MANUAL_DRAG_PICK_PROMPT"])
            for _, btn in ipairs(self.dragDirectionBar.buttons) do
                if btn.labelKey then btn:SetText(L[btn.labelKey]) end
                Controls.SetChoiceSelected(btn, btn.sideId == side)
            end
            self.dragDirectionBar:Show()
            local estimate
            if side ~= "ULTRAWIDE" then
                estimate = Offhand.ManualCanvas and Offhand.ManualCanvas.GetWindowEstimate
                    and Offhand.ManualCanvas:GetWindowEstimate(map.arrangement) or nil
                if estimate and estimate.canSeedLayout and estimate.guessWidth and Offhand.ManualCanvas.StageWindowLayout then
                    Offhand.ManualCanvas:StageWindowLayout(estimate, map.mainSide)
                elseif Offhand.ManualCanvas and Offhand.ManualCanvas.StageWindowLayout then
                    Offhand.ManualCanvas:StageWindowLayout(nil)
                end
                local identify = Offhand.DisplayIdentify
                local sizes = identify and identify.GetSetupSizeText and identify:GetSetupSizeText(estimate)
                if sizes then text = text .. "\n\n" .. sizes end
            else
                if Offhand.ManualCanvas and Offhand.ManualCanvas.StageWindowLayout then
                    Offhand.ManualCanvas:StageWindowLayout(nil)
                end
                text = text .. "\n\n" .. L["MANUAL_DRAG_ULTRAWIDE_HINT"]
            end
            if Offhand.ManualDragGuide then
                if self:IsShown() then
                    Offhand.ManualDragGuide:Show(self, side, estimate)
                else
                    Offhand.ManualDragGuide:Hide()
                end
            end
        else
            self.dragDirectionBar:Hide()
            if Offhand.ManualDragGuide then Offhand.ManualDragGuide:Hide() end
        end
        if retryPlacement then text = L["ONBOARD_RELOAD_COMPLETE_PLACE"] .. "\n\n" .. text end
        if self.helpExpanded and method then text = text .. "\n\n" .. L["ONBOARD_PATH_" .. method .. "_4"] end
        if needsSpan then
            -- Bridges may add advice for this step (such as a profile backup).
            local bridges = Offhand.Bridges
            local note = bridges and bridges.GetSetupNotes and bridges:GetSetupNotes("before-span")
            if note then text = text .. "\n\n" .. note end
        end
        local mapTarget = review and ready and OfferCompanion(self) and WindowReady()
            and Offhand.ExpandedMap and Offhand.ExpandedMap.MapStartCandidate
            and Offhand.ExpandedMap:MapStartCandidate(Metrics())
        if mapTarget then
            text = text .. "\n\n" .. L.START_MAP_CHOICE
        end
        if review and ready and Offhand.Bridges and Offhand.Bridges.GetSetupNotes then
            local note = Offhand.Bridges:GetSetupNotes("confirm-placement")
            if note then text = text .. "\n\n" .. note end
        end
        self.pageBody:SetText(text)
        self.nextButton:SetText(L[mapTarget and "START_FULL" or companion and "QUICK_CONFIRM" or "ONBOARD_CONFIRM_PLACEMENT"])
        SetShown(self.nextButton, not companion or phase == 3)
        self.nextButton:SetEnabled(phase == 3 and ready and not combat)
        -- A fullscreen span can still look like one monitor to WoW. The
        -- visual check stays available even when placement cannot advance.
        self.tertiaryActionButton:Show()
        self.tertiaryActionButton:SetEnabled(not combat and not Offhand._displayGeometryTransitionActive)
        local adjust = companion and phase == 3 and ready
        self.secondaryActionButton:SetText(L[adjust and "QUICK_ADJUST" or "IDENTIFY_DISPLAYS"])
        self.secondaryActionButton:SetEnabled(not adjust or not combat)
        self.secondaryActionButton:SetScript("OnClick", function()
            if adjust then UseCompanionLayout(true)
            elseif Offhand.DisplayIdentify then Offhand.DisplayIdentify:Show(self) end
        end)
        local settingsOpen = Offhand.Viewport and Offhand.Viewport.GraphicsSettingsOpen
            and Offhand.Viewport:GraphicsSettingsOpen() or false
        SetShown(self.actionButton, mapTarget and true or phase < 3 and not (phase == 2 and manualReload)
            and not (phase == 1 and companion and (manualReload or wrathAwaitingSpan)))
        self.actionButton:SetEnabled(not combat and not Offhand._displayGeometryTransitionActive
            and method ~= nil and WindowedState() ~= "OTHER" and not settingsOpen)
        self.actionButton:SetText(L[mapTarget and "START_MAP_CONFIRM" or buttonKey])
        self.actionButton:SetScript("OnClick",function()
            if WindowedState() == "OTHER" then self:SetStatusText(L["ONBOARD_STATE_MODE_OTHER"]); return end
            if Offhand.Viewport and Offhand.Viewport.GraphicsSettingsOpen and Offhand.Viewport:GraphicsSettingsOpen() then
                self:SetStatusText(L["ONBOARD_WINDOWED_CLOSE_SETTINGS"])
                return
            end
            if InCombatLockdown and InCombatLockdown() then self:SetStatusText(L["ONBOARD_RELOAD_COMBAT"]); return end
            if Offhand._displayGeometryTransitionActive then
                self:RefreshPlacementState()
                return
            end
            if mapTarget then
                if not OfferCompanion(self) or not WindowReady() then self:RefreshPlacementState(); return end
                UseCompanionLayout(false, mapTarget)
                return
            end
            local current = Offhand.SetupPlacement:GetStage()
            local currentReady = SetupStatus()
            local reload = Offhand:GetReloadUIFunction()
            if current == "SPAN" or NeedsPlacementRetry(current, currentReady) then
                if Offhand.SetupPlacement:AcknowledgeSpan() then
                    if not PreparePlacementReload() then Offhand.SetupPlacement:Reset()
                    elseif companion then
                        if reload then reload() else Offhand:ShowManualReloadPrompt() end
                    end
                end
            elseif current == "RELOAD" or current == "CONFIRM" or current == "READY" then
                if PreparePlacementReload() then
                    if reload then reload() else Offhand:ShowManualReloadPrompt() end
                end
            end
            self:RefreshPlacementState()
        end)
        self.statusText:SetText(combat and L["ONBOARD_RELOAD_COMBAT"] or "")
        if not combat then
            if settingsOpen and WindowedState() ~= "OTHER" then
                self.statusText:SetText(L["ONBOARD_WINDOWED_CLOSE_SETTINGS"])
            elseif phase == 3 or retryPlacement or Offhand._displayGeometryTransitionActive or WindowedState() == "OTHER" then
                self.statusText:SetText(message)
            elseif not companion then
                self.statusText:SetText(ready and L["ONBOARD_CHECKPOINT_REQUIRED"] or message)
            end
        end
        if self.SetScript then
            if settingsOpen then
                local waitElapsed = 0
                self:SetScript("OnUpdate", function(frame, delta)
                    waitElapsed = waitElapsed + (delta or 0)
                    if waitElapsed < 0.2 then return end
                    waitElapsed = 0
                    local stillOpen = Offhand.Viewport and Offhand.Viewport.GraphicsSettingsOpen
                        and Offhand.Viewport:GraphicsSettingsOpen() or false
                    if not frame:IsShown() or frame.page ~= 4 or not stillOpen then
                        frame:SetScript("OnUpdate", nil)
                        if frame:IsShown() and frame.page == 4 then frame:RefreshPlacementState() end
                    end
                end)
            else
                self:SetScript("OnUpdate", nil)
            end
        end
        self:LayoutPage()
    end

    function f:LayoutPage(reserveExtraLines)
        self:UpdateRecommendedAction()
        -- Progress describes the visible route. Resume and validation still
        -- use the original page numbers, including after a placement reload.
        local short = (self.quickStart or (self.page == 4 and Offhand:GetOnboardingSetupMethod() == "COMPANION"
            and OfferCompanion(self))) and WindowReady()
        self.shortRoute = short == true
        local labels = short and Offhand.SetupVisuals:GuideStages()
            or {L.SETUP_STAGE_START,L.SETUP_STAGE_METHOD,L.SETUP_STAGE_WINDOW,L.SETUP_STAGE_PLACE,L.SETUP_STAGE_CALIBRATE}
        local stage = short and (self.page == 1 and 1 or 2) or math.min(self.page or 1, DISPLAY_PAGE_COUNT)
        SetShown(self.progressRail, not self.layoutNotice)
        self.progressRail:Update(stage, labels)
        local heading = self.layoutNotice and L.LAYOUT_NOTICE_STEP or string.format(L.ONBOARD_PROGRESS, stage, #labels)
        Offhand.SetupVisuals:SetStepHeading(self, self.stepText, heading, 612)
        local titleTop=84+(self.layoutNotice and 0 or self.progressRail:GetHeight()+16)
        self.pageTitle:ClearAllPoints()
        self.pageTitle:SetPoint("TOPLEFT",self,"TOPLEFT",24,-titleTop)
        self.pageTitle:SetPoint("TOPRIGHT",self,"TOPRIGHT",-24,-titleTop)
        local footerHeight=28
        for _,button in ipairs({self.backButton,self.pauseButton,self.helpButton,self.nextButton}) do
            if button and button:IsShown() then
                footerHeight=math.max(footerHeight,Controls.MeasureWrappedText(button:GetFontString(),button:GetText(),button:GetWidth()-24)+10)
            end
        end
        for _,button in ipairs({self.backButton,self.pauseButton,self.helpButton,self.nextButton}) do
            if button then button:SetHeight(footerHeight) end
        end
        local kind=self.quickStart and "POSITION" or self.page==3 and "WINDOW" or self.page==4 and "POSITION" or self.page==6 and "HUD" or nil
        if self.page==4 then
            local phase=self.placementPhase or 1
            local manualSide = (Offhand:GetOnboardingSetupMethod() == "MANUAL" and phase == 1) and self.manualOffhandSide or nil
            if self.previewSplit then
                self.modeIllustration:Update("PREVIEW", Metrics(), phase)
            elseif phase > 1 and Offhand:GetOnboardingSetupMethod() ~= "COMPANION" then
                kind="RELOAD"
                self.modeIllustration:Update(kind,Metrics(),phase)
            else self.modeIllustration:Update(kind,Metrics(),phase,manualSide) end
        elseif kind then self.modeIllustration:Update(kind,Metrics()) end
        SetShown(self.modeIllustration,kind~=nil)
        local actionHeight = 0
        local actions = { self.actionButton, self.secondaryActionButton, self.tertiaryActionButton }
        if self.page == 4 then
            actions = {self.tertiaryActionButton, self.actionButton, self.secondaryActionButton}
        end
        for _, button in ipairs(actions) do
            if button:IsShown() then
                actionHeight = math.max(actionHeight, 26,
                    Controls.MeasureWrappedText(button:GetFontString(), button:GetText(), 180, 14) + 8)
            end
        end
        local fitBody = reserveExtraLines and Controls.FitParagraphText or Controls.FitCompactParagraph
        local bodyHeight = fitBody(self.pageBody, self.pageBody:GetText(), 612)
        local bar = guideBar:IsShown() and guideBar or self.dragDirectionBar
        local dragShown = self.page == 4 and bar:IsShown()
        local dragHeight = 0
        if dragShown then
            local promptHeight = Controls.MeasureWrappedText(bar.prompt, bar.prompt:GetText(), 588)
            local btnHeight = 24
            for _, btn in ipairs(bar.buttons) do
                btnHeight = math.max(btnHeight, Controls.MeasureWrappedText(btn:GetFontString(), btn:GetText(), btn:GetWidth() - 10, 14) + 8)
            end
            for _, btn in ipairs(bar.buttons) do btn:SetHeight(btnHeight) end
            dragHeight = promptHeight + 6 + btnHeight
            bar:SetHeight(dragHeight)
        end
        local illustrated = self.modeIllustration:IsShown()
        local extraBody = (dragShown and (dragHeight + 12) or 0)
            + (illustrated and (self.modeIllustration:GetHeight() + 12) or 0)
        local layout = Controls.GetGuideLayout(
            Controls.MeasureWrappedText(self.pageTitle, self.pageTitle:GetText(), 612),
            bodyHeight + extraBody,
            Controls.FitParagraphText(self.statusText, self.statusText:GetText(), 612),
            actionHeight,footerHeight,titleTop)
        self:SetHeight(layout.height)
        self.pageBody:ClearAllPoints()
        self.pageBody:SetPoint("TOPLEFT", self, "TOPLEFT", 24, -layout.bodyTop)
        self.pageBody:SetPoint("TOPRIGHT", self, "TOPRIGHT", -24, -layout.bodyTop)
        self.pageBody:SetHeight(math.max(15, bodyHeight))
        local nextTop = layout.bodyTop + bodyHeight
        if dragShown then
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", self, "TOPLEFT", 36, -nextTop - 12)
            nextTop = nextTop + 12 + dragHeight
        end
        self.modeIllustration:ClearAllPoints()
        self.modeIllustration:SetPoint("TOPLEFT", self, "TOPLEFT", 36, -nextTop - 12)
        self.taskCard:ClearAllPoints()
        self.taskCard:SetPoint("TOPLEFT",self,"TOPLEFT",12,-titleTop+10)
        self.taskCard:SetSize(636,nextTop-titleTop+(illustrated and self.modeIllustration:GetHeight()+12 or 0)+24)
        self.statusText:ClearAllPoints()
        self.statusText:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", 24, layout.statusBottom)
        self.statusText:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -24, layout.statusBottom)
        self.statusText:SetHeight(layout.statusHeight)
        local actionCount = (self.actionButton:IsShown() and 1 or 0)
            + (self.secondaryActionButton:IsShown() and 1 or 0)
            + (self.tertiaryActionButton:IsShown() and 1 or 0)
        local actionX = -101 * math.max(0, actionCount - 1)
        for _, button in ipairs(actions) do
            button:ClearAllPoints()
            button:SetPoint("BOTTOM", self, "BOTTOM", actionX, layout.actionBottom)
            button:SetHeight(math.max(26, layout.actionHeight))
            if button:IsShown() then actionX = actionX + 202 end
        end
        Controls.FitDialog(self, Metrics())
        -- Fitting the entire guide changes the font scale and can rewrap the last line.
        if not reserveExtraLines and self.pageBody.IsTruncated and self.pageBody:IsTruncated() then
            self:LayoutPage(true)
        end
    end

    function f:RefreshModeState(updateStatus)
        if self.page ~= 3 or self.modeRequestInProgress then return end
        local mode = WindowedState()
        local combat = InCombatLockdown and InCombatLockdown()
        local method = Offhand.GetOnboardingSetupMethod and Offhand:GetOnboardingSetupMethod()
        self.pageTitle:SetText(L[mode == "WINDOWED" and "ONBOARD_MODE_READY_TITLE"
            or (mode == "UNKNOWN" and "ONBOARD_MODE_UNKNOWN_TITLE" or "ONBOARD_MODE_TASK_TITLE")])
        self.actionButton:SetText(L[mode == "WINDOWED" and "ONBOARD_MODE_ALREADY_BUTTON" or "ONBOARD_SET_WINDOWED"])
        self.actionButton:SetEnabled(mode ~= "WINDOWED" and not combat)
        SetShown(self.actionButton, mode ~= "WINDOWED")
        self.nextButton:SetEnabled(mode ~= "OTHER" and not combat)
        local m = mode ~= "OTHER" and Metrics()
        local showClarity = mode == "OTHER" or (m and m.isSpanned)
        self.pageBody:SetText(ModeBody(mode, method, self.helpExpanded, showClarity))
        SetShown(self.secondaryActionButton, self.helpExpanded == true or mode == "UNKNOWN")
        SetShown(self.tertiaryActionButton, showClarity)
        self.tertiaryActionButton:SetEnabled(not combat and not Offhand._displayGeometryTransitionActive)
        if updateStatus then
            local key = combat and "ONBOARD_DISPLAY_COMBAT" or (mode == "WINDOWED" and "ONBOARD_STATE_MODE_READY"
                or (mode == "OTHER" and "ONBOARD_STATE_MODE_OTHER" or "ONBOARD_STATE_MODE_UNKNOWN"))
            self.statusText:SetText(L[key])
        end
        self:LayoutPage()
    end

    function f:SetStatusText(message)
        self.statusText:SetText(message)
        self:LayoutPage()
    end

    function f:SelectMethod(method, quick)
        local m = Metrics()
        local companionFastPath = method == "COMPANION"
            and not (Offhand.IsMacClient and Offhand:IsMacClient())
            and not IsWrathWindowClient() and WindowReady()
            and m and m.companionTopology and m.isSpanned and m.topologyStatus == "READY"
        -- A validated plan already loaded in this session must keep its
        -- checkpoint. A new selection still goes through the normal reset.
        if not companionFastPath then Offhand.SetupPlacement:Reset() end
        self.manualOffhandSide = nil
        if Offhand.ManualDragGuide then
            Offhand.ManualDragGuide:ResetSession()
            Offhand.ManualDragGuide:Hide()
        end
        if type(OffhandCharDB) == "table" then
            -- Selecting a placement workflow from Step 2 starts a fresh review
            -- rather than jumping to an earlier session's final task. Keep all values.
            OffhandCharDB.wizardProgressStep = nil
            OffhandCharDB.wizardRecoveryStep = nil
            OffhandCharDB.guideRestartPage = nil
        end
        if Offhand.SetOnboardingSetupMethod then Offhand:SetOnboardingSetupMethod(method) end
        if Offhand.ManualCanvas then
            Offhand.ManualCanvas:SetGeometryPreference(method == "COMPANION" and "AUTO" or "MANUAL")
        end
        if quick and method == "COMPANION" then
            self:SetPage(WindowReady() and 4 or 3)
            return
        end
        self.methodDetails = (not companionFastPath and method ~= "MANUAL") and method or nil
        self:SetPage(companionFastPath and 4 or (method == "MANUAL" and 3 or 2))
    end

    function f:OpenSoftwareDownload(method)
        resumeAfterDownload = self.page == 1 and 1 or 2
        self:Hide()
        local dialog
        if method ~= "FANCYZONES" and Offhand.OpenCompanionDownloadDialog then
            dialog = Offhand:OpenCompanionDownloadDialog(function()
                if Offhand.Onboarding and Offhand.Onboarding.ResumeAfterDownload then
                    Offhand.Onboarding:ResumeAfterDownload()
                end
            end)
        else
            dialog = Offhand:ShowPopup(method == "FANCYZONES" and "OFFHAND_POWERTOYS_LINK" or "OFFHAND_DOWNLOAD_LINK")
            BringPopupForward(dialog)
        end
        if not dialog then
            resumeAfterDownload = nil
            self:Show()
        end
    end

    function f:SetPage(page)
        self.placementRevision = (self.placementRevision or 0) + 1
        local nextPage = math.max(1, math.min(PAGE_COUNT, page or 1))
        if nextPage == 5 then nextPage = 6 end
        local pageChanged = nextPage ~= self.page
        if pageChanged then self.helpExpanded = false end
        local library = Offhand.EditModeLibrary
        if pageChanged and nextPage <= 4 and library and library.CaptureSetup then
            library:CaptureSetup()
        end
        if nextPage ~= 2 then self.methodDetails = nil end
        self.page = nextPage
        if self.page ~= 1 then self.calibrationResumeStep = nil end
        self.quickStart = self.page == 1 and OfferCompanion(self)
        if not self.layoutNotice and not self.calibrationResumeStep then
            Onboarding:SaveProgress(self.page)
            if self.page <= 2 and RestartPage() then
                OffhandCharDB.guideRestartPage = self.page
            end
        end
        local titleKey = "ONBOARD_STEP_" .. self.page .. "_TITLE"
        if self.page == 6 then titleKey = "ONBOARD_CALIBRATE_TASK_TITLE" end
        if self.page == 3 then titleKey = "ONBOARD_MODE_TASK_TITLE" end
        self.pageTitle:SetText(L[titleKey])
        local bodyKey = "ONBOARD_STEP_" .. self.page .. "_BODY"
        if self.page == 1 then bodyKey = "ONBOARD_INTRO_BRIEF" end
        if self.page == 6 then
            bodyKey = SupportsGeneratedMainhandLayout() and "ONBOARD_CALIBRATE_TASK_EDITMODE"
                or "ONBOARD_CALIBRATE_TASK_CLASSIC"
        end
        local method = Offhand.GetOnboardingSetupMethod and Offhand:GetOnboardingSetupMethod()
        local mac = Offhand.IsMacClient and Offhand:IsMacClient()
        if self.page == 2 then
            bodyKey = mac and "ONBOARD_MAC_CHOOSE_BRIEF" or "ONBOARD_CHOOSE_BRIEF"
        end
        if self.page == 3 then bodyKey = "ONBOARD_MODE_TASK_BODY" end
        -- RefreshPlacementState supplies the title and instructions for the current phase.
        if self.page ~= 4 then
            self.pageBody:SetText(L[bodyKey])
            if self.dragDirectionBar then self.dragDirectionBar:Hide() end
            guideBar:Hide()
            self.guideSide = nil
            if Offhand.ManualDragGuide then Offhand.ManualDragGuide:Hide() end
        end
        SetShown(self.pauseButton, not (Offhand.IsSetupComplete and Offhand:IsSetupComplete()))
        SetShown(self.modeIllustration, self.page == 3)
        SetShown(self.helpButton, self.page == 3 or self.page == 4)
        self.helpButton:SetText(L[self.helpExpanded and "ONBOARD_HIDE_HELP" or "ONBOARD_SHOW_HELP"])
        self.backButton:SetEnabled(self.page > 1)
        self.nextButton:Show()
        self.nextButton:SetEnabled(true)
        self.nextButton:SetText(self.page == PAGE_COUNT
            and L["ONBOARD_START_CALIBRATION"] or L["BTN_NEXT"])
        if self.page == PAGE_COUNT and Offhand.IsWelcomeDismissed and Offhand:IsWelcomeDismissed()
            and Offhand.IsSetupComplete and not Offhand:IsSetupComplete() then
            self.nextButton:SetText(L["ONBOARD_RESUME_CALIBRATION"])
        end
        if self.page == 1 then
            self.nextButton:SetText(L[self.calibrationResumeStep and "ONBOARD_RESUME_CALIBRATION" or "ONBOARD_BEGIN"])
        elseif self.page == 3 then self.nextButton:SetText(L["ONBOARD_PLACE_NEXT"])
        elseif self.page == 4 then self.nextButton:SetText(L["ONBOARD_CONFIRM_PLACEMENT"])
        end
        if self.page == 6 then
            local transfer = Offhand.HUDTransfer
            local transferKey = transfer and type(transfer.text) == "table" and transfer.text.setupDesc
            local transferHelp = transfer and transfer.ShowPreview and transfer:IsAvailable()
                and ("\n\n" .. (transferKey and L[transferKey] or "")) or ""
            self.pageBody:SetText(string.format(L[bodyKey], "|cffffd100" .. self.nextButton:GetText() .. "|r")
                .. transferHelp .. "\n\n" .. L["SETUP_FIRST_PANEL"])
        end
        local stateKey
        if self.page == 3 then
            local mode = WindowedState()
            stateKey = mode == "WINDOWED" and "ONBOARD_STATE_MODE_READY"
                or (mode == "OTHER" and "ONBOARD_STATE_MODE_OTHER" or "ONBOARD_STATE_MODE_UNKNOWN")
        elseif self.page == 4 then
            stateKey = method == "COMPANION" and "ONBOARD_STATE_EXACT_PENDING" or "ONBOARD_STATE_CANVAS_PENDING"
        elseif self.page >= 5 then
            stateKey = "ONBOARD_STATE_CALIBRATION_PENDING"
        end
        self.statusText:SetText(stateKey and L[stateKey] or "")
        self.actionButton:Hide()
        self.secondaryActionButton:Hide()
        self.tertiaryActionButton:Hide()
        self.actionButton:SetEnabled(true)
        self.tertiaryActionButton:SetEnabled(true)
        self.actionButton:SetScript("OnClick", nil)
        if self.page == 3 or self.page == 4 then
            self.tertiaryActionButton:SetText(L["DISPLAY_CHECK_TITLE"])
            self.tertiaryActionButton:SetScript("OnClick", OpenDisplayCheck)
        end
        if self.quickStart then
            self.pageBody:SetText(L.START_WORKSPACE)
            local main = Offhand.Mainhand
            local backup = main and main.GetOriginalLayoutBackup and main:GetOriginalLayoutBackup()
            if backup then self.statusText:SetText(L.HUD_BACKUP_TITLE .. " · " .. backup.name) end
            self.nextButton:SetText(L.ONBOARD_USE_COMPANION)
            self.actionButton:SetText(L.ONBOARD_GET_COMPANION)
            self.actionButton:SetScript("OnClick", function() self:OpenSoftwareDownload("COMPANION") end)
            self.secondaryActionButton:SetText(L.START_OTHER_METHODS)
            self.secondaryActionButton:SetScript("OnClick", function() self:SetPage(2) end)
            self.actionButton:Show()
            self.secondaryActionButton:SetEnabled(true)
            self.secondaryActionButton:Show()
        elseif self.page == 1 and self.calibrationResumeStep then
            self.actionButton:SetText(L["ONBOARD_RESTART_GUIDE"])
            self.actionButton:SetScript("OnClick", function() Onboarding:RequestRestart() end)
            self.actionButton:Show()
        elseif self.page == 3 then
            self.actionButton:SetText(L["ONBOARD_SET_WINDOWED"])
            self.actionButton:SetScript("OnClick", function()
                Onboarding:SetWindowedMode()
            end)
            self.secondaryActionButton:SetText(L["ONBOARD_OPEN_DISPLAY"])
            self.secondaryActionButton:SetScript("OnClick", function()
                Onboarding:OpenDisplaySettings()
            end)
            self.actionButton:Show()
            SetShown(self.secondaryActionButton, self.helpExpanded == true)
        elseif self.page == 2 then
            self.nextButton:Hide()
            if mac then
                self.methodDetails = nil
                self.actionButton:SetText(L["ONBOARD_USE_MANUAL"])
                self.actionButton:SetScript("OnClick", function() self:SelectMethod("MANUAL") end)
                self.actionButton:Show()
            elseif self.methodDetails then
                local selected = self.methodDetails
                self.pageTitle:SetText(L[selected == "FANCYZONES" and "ONBOARD_SOFTWARE_FANCYZONES_TITLE" or "ONBOARD_SOFTWARE_COMPANION_TITLE"])
                local installed = L["ONBOARD_ALREADY_INSTALLED"]
                local download = L[selected == "FANCYZONES" and "ONBOARD_GET_POWERTOYS" or "ONBOARD_GET_COMPANION"]
                self.pageBody:SetText(string.format(L["ONBOARD_SOFTWARE_BRIEF"], installed, download))
                local m = Metrics()
                local detected = selected == "COMPANION" and m and m.companionTopology
                self.statusText:SetText(L[detected and "ONBOARD_SOFTWARE_COMPANION_DETECTED" or "ONBOARD_SOFTWARE_NOT_DETECTED"])
                self.actionButton:SetText(installed)
                self.actionButton:SetScript("OnClick", function() self:SetPage(3) end)
                self.secondaryActionButton:SetText(download)
                self.secondaryActionButton:SetScript("OnClick", function() self:OpenSoftwareDownload(selected) end)
                self.actionButton:Show()
                self.secondaryActionButton:Show()
            else
                self.actionButton:SetText(L["ONBOARD_USE_COMPANION"])
                self.actionButton:SetScript("OnClick", function() self:SelectMethod("COMPANION") end)
                self.secondaryActionButton:SetText(L["ONBOARD_USE_FANCYZONES"])
                self.secondaryActionButton:SetScript("OnClick", function() self:SelectMethod("FANCYZONES") end)
                self.tertiaryActionButton:SetText(L["ONBOARD_USE_MANUAL"])
                self.tertiaryActionButton:SetScript("OnClick", function() self:SelectMethod("MANUAL") end)
                self.actionButton:Show()
                self.secondaryActionButton:Show()
                self.tertiaryActionButton:Show()
            end
        elseif self.page == 4 then
            self.secondaryActionButton:Show()
        end
        if self.layoutNotice then
            self.pageTitle:SetText(L["LAYOUT_NOTICE_TITLE"])
            local message = L["LAYOUT_NOTICE_" .. self.layoutNotice]
            local main = Offhand.Mainhand
            if self.layoutNotice == "saved" and main.GetOriginalLayoutExport then
                local text, name = main:GetOriginalLayoutExport()
                if text and text ~= "" then
                    message = message .. "\n\n" .. string.format(L.HUD_BACKUP_NOTICE, name, L.TAB_HELP, L.HUD_BACKUP_TITLE)
                    self.actionButton:SetText(L.HUD_BACKUP_EXPORT)
                    self.actionButton:SetScript("OnClick", function() Offhand:ShowHUDBackup() end)
                    self.actionButton:Show()
                end
            end
            self.pageBody:SetText(message .. "\n\n" .. L["LAYOUT_NOTICE_BODY"])
            self.nextButton:SetText(L[self.layoutNotice == "pending" and "LAYOUT_NOTICE_RETRY" or "LAYOUT_NOTICE_ACCEPT"])
        end
        if self.page == 3 then self:RefreshModeState(true)
        elseif self.page == 4 then self:RefreshPlacementState()
        else self:LayoutPage() end
        if self:IsShown() and (pageChanged or (self.page == 4 and IsWrathCompanionSetup())) then self:CenterInMainhand() end
    end

    -- Read-only, event-driven refresh. Hidden guides do no work, and applying
    -- a request suppresses intermediate CVar events until rollback/apply ends.
    function f:GetDialogBounds(m)
        if not m or m.companionTopology or m.isSpanned then return m end
        if IsWrathWindowClient() and m.topologyStatus == "RESTORED" then return m end
        local worldBounds = ActiveWorldFrameBounds()
        if worldBounds then return worldBounds end
        local method = Offhand:GetOnboardingSetupMethod()
        if IsWrathWindowClient() and (not method or method == "COMPANION")
            and (type(C_Realm) ~= "table" or (self.page == 4 and method == "COMPANION")) then
            local preview = Offhand.Viewport:GetWrathGuidePreview(m)
            if preview then return preview end
        end
        if method == "COMPANION" and self.page == 4 and not IsWrathWindowClient()
            and m.topologyStatus ~= "RESTORED" then
            return PendingGuideBounds(m, self.guideFlipped, self.guideSide) or m
        end
        if method == "MANUAL" or method == "FANCYZONES" then
            if (self.page or 1) >= 2 then
                local exactBounds = ActiveCompanionDialogBounds(m)
                if exactBounds then return exactBounds end
            end
            local spanState = DisplaySpanState(m.physicalWidth, m.physicalHeight)
            if (self.page == 4 and spanState ~= "FITS_ONE")
                or (self.page == 3 and spanState == "EXCEEDS_ONE") then
                return Offhand.Viewport:GetManualPreviewMetrics(method == "MANUAL") or m
            end
        end
        return m
    end
    -- Child dialogs may share the temporary anchor, never the proposed layout.
    function f:GetPendingDialogBounds()
        if not self:IsShown() or self.page ~= 4 then return end
        local bounds = self:GetDialogBounds(Metrics())
        if bounds and bounds.guideOnly then return bounds end
    end
    f.fitOnMainhand = true

    function f:PositionGuide(m, scale)
        if m and m.guideOnly then
            self.guideWasSpanned = true
        else
            if self.guideWasSpanned or (m and (m.companionTopology or m.isSpanned)) then self.guideSide = nil end
            self.guideWasSpanned, self.guideFlipped = nil, nil
        end
        SetShown(self.moveGuide, m and m.guideOnly or false)
        if self:ApplyDialogAnchor(m, scale) then return end
        self:ClearAllPoints()
        if m and m.isSpanned and m.gameWidth and m.gameWidth > 0 then
            self:SetPoint("CENTER", UIParent, "BOTTOMLEFT",
                (m.gameLeft + m.gameRight) / (2 * scale), (m.gameBottom + m.gameTop) / (2 * scale))
        else
            self:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        end
    end

    function f:CenterInMainhand()
        if not self:IsShown() then return end
        self:LayoutPage()
        self:PositionGuide(self:GetDialogBounds(Metrics()), self:GetScale())
    end
    for _, event in ipairs({"CVAR_UPDATE", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED"}) do
        f:RegisterEvent(event)
    end
    f:SetScript("OnEvent", function(self, event, name)
        if not self:IsShown() then return end
        if event == "CVAR_UPDATE" then
            name = type(name) == "string" and string.lower(name) or ""
            if name ~= "gxwindow" and name ~= "gxmaximize" then return end
        end
        if event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then
            self:CenterInMainhand()
            -- Viewport listeners may settle after this event. Two bounded
            -- retries follow the current show session without polling.
            self.recenterGeneration = (self.recenterGeneration or 0) + 1
            local generation = self.recenterGeneration
            if C_Timer and C_Timer.After then
                for _, delay in ipairs({0.15, 0.8}) do
                    C_Timer.After(delay, function()
                        if self.recenterGeneration == generation then
                            self:CenterInMainhand()
                            self:RefreshPlacementState()
                        end
                    end)
                end
            end
        end
        if self.page == 4 and event == "PLAYER_REGEN_ENABLED" then self:CenterInMainhand() end
        if self.page == 4 then self:RefreshPlacementState(); return end
        if self.page ~= 3 then return end
        self:RefreshModeState(true)
    end)
    f:SetScript("OnShow", function(self)
        if Offhand.RefreshSetupRecoveryPriority then Offhand:RefreshSetupRecoveryPriority() end
        if self.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then
            self:SetPropagateKeyboardInput(true)
        end
        self:RefreshModeState(true); self:RefreshPlacementState(); self:CenterInMainhand()
    end)
    f:SetScript("OnHide", function(self)
        if Offhand.RefreshSetupRecoveryPriority then Offhand:RefreshSetupRecoveryPriority() end
        self.recenterGeneration = (self.recenterGeneration or 0) + 1
        if self.dragDirectionBar then self.dragDirectionBar:Hide() end
        guideBar:Hide()
        self.guideSide, self.guideWasSpanned, self.guideFlipped = nil, nil, nil
        if Offhand.ManualDragGuide then
            Offhand.ManualDragGuide:ResetSession()
            Offhand.ManualDragGuide:Hide()
        end
    end)

    guideFrame = f
    return f
end

-- Called by the completed core geometry transition, not a guessed timer. A
-- recenter alone does not update disabled actions or their waiting message.
function Onboarding:RefreshDisplayState()
    local f = guideFrame
    if not f or not f:IsShown() then return end
    if f.page == 3 then f:RefreshModeState(true)
    elseif f.page == 4 then f:RefreshPlacementState() end
    f:CenterInMainhand()
end

function Onboarding:Open(intent)
    -- A delayed login handoff can arrive after the player opened the guide.
    if not intent and guideFrame and guideFrame:IsShown() and guideFrame.calibrationResumeStep then return end
    if Offhand.SetAutomaticSetupSuppressed then Offhand:SetAutomaticSetupSuppressed(false) end
    local method = Offhand.GetOnboardingSetupMethod and Offhand:GetOnboardingSetupMethod()
    local mac = Offhand.IsMacClient and Offhand:IsMacClient()
    local m = mac and Metrics()
    local exactPlacement = m and m.companionTopology and (not method or method == "COMPANION")
    local needsMacMethod = mac and method ~= "MANUAL" and not exactPlacement
    if not intent and not needsMacMethod and Offhand.Wizard and Offhand.Wizard.ResumeAfterReload
        and Offhand.Wizard:ResumeAfterReload() then return end
    local wizard, calibrationStep = Offhand.Wizard
    if intent == "GUIDE" and not needsMacMethod and wizard and wizard.GetGuideResumeStep then
        local step, recovering = wizard:GetGuideResumeStep()
        local guidePage = Offhand:GetOnboardingResumeStep()
        -- A deliberate return to method or placement takes priority over an
        -- older progress cursor from a wizard that has since been closed.
        if recovering or wizard:IsOpen() or not (guidePage and guidePage >= 2 and guidePage <= 4) then
            calibrationStep = step
        end
    end
    if Offhand.Wizard and Offhand.Wizard.CancelEditModeReturn then Offhand.Wizard:CancelEditModeReturn() end
    if Offhand.Wizard then Offhand.Wizard.settingsResumeStep = nil end
    resumeAfterDownload = nil
    if settingsReturnWatcher then settingsReturnWatcher:SetScript("OnUpdate", nil) end
    local f = self:CreateFrame()
    if not f then return end
    f.calibrationResumeStep = calibrationStep or nil
    if Offhand.CharacterSetup and Offhand.CharacterSetup.shown then Offhand.CharacterSetup:Hide() end
    f.methodDetails = nil
    f.helpExpanded = false
    if intent == "RESTART" then
        f.manualOffhandSide = nil
        f.reviewSignature = nil
        if Offhand.ManualDragGuide then
            Offhand.ManualDragGuide:ResetSession()
            Offhand.ManualDragGuide:Hide()
        end
    end
    if Offhand.Options and Offhand.Options.GetConfigFrame then
        local options = Offhand.Options:GetConfigFrame()
        if options and options:IsShown() then options:Hide() end
    end
    if Offhand.Wizard and Offhand.Wizard.Close then Offhand.Wizard:Close() end

    if not mac then m = Metrics() end
    local panelScale = Controls.FitDialog(f, m)
    Controls.RefreshStyles()
    local restartPage = RestartPage()
    if not calibrationStep and not restartPage and not method and m and m.companionTopology and Offhand.SetOnboardingSetupMethod then
        Offhand:SetOnboardingSetupMethod("COMPANION")
        method = "COMPANION"
    end
    f:PositionGuide(f:GetDialogBounds(m), panelScale)
    local resumeStep = not calibrationStep and Offhand.ConsumeOnboardingResumeStep
        and Offhand:ConsumeOnboardingResumeStep() or nil
    if calibrationStep or restartPage then
        f:SetPage(calibrationStep and 1 or restartPage)
        f:Show()
        return
    end
    if not resumeStep and Offhand.IsWelcomeDismissed and Offhand:IsWelcomeDismissed()
        and Offhand.IsSetupComplete and not Offhand:IsSetupComplete() then
        resumeStep = 6
    end
    if (needsMacMethod and method) or (resumeStep and resumeStep >= 3 and not method) then
        resumeStep = 2
    elseif resumeStep and resumeStep >= 3 and WindowedState() == "OTHER" then
        resumeStep = 3
    elseif resumeStep == 6 then
        local ready = SetupStatus()
        if not ready or not m or not m.isSpanned or Offhand.SetupPlacement:GetStage() ~= "READY" then resumeStep = 4 end
    end
    if Offhand.Mainhand and Offhand.Mainhand.CaptureOriginalLayout and OffhandDB and OffhandDB.onboarding
        and not OffhandDB.onboarding.layoutNoticeAccepted and not Offhand:IsSetupComplete() then
        f.layoutNotice = Offhand.Mainhand:CaptureOriginalLayout()
        f.afterNotice = resumeStep or 1
        -- Preserve a previously saved step across a close or reload.
        self:SaveProgress(f.afterNotice)
    else
        f.layoutNotice, f.afterNotice = nil, nil
    end
    f:SetPage(f.layoutNotice and 1 or resumeStep or 1)
    f:Show()
end

function Onboarding:ResumeAfterDownload()
    if not resumeAfterDownload or not guideFrame then return end
    local page = resumeAfterDownload
    resumeAfterDownload = nil
    guideFrame:SetPage(page)
    guideFrame:Show()
end

function Onboarding:IsOpen()
    return guideFrame and guideFrame:IsShown() or false
end

function Onboarding:Close()
    resumeAfterDownload = nil
    if settingsReturnWatcher then settingsReturnWatcher:SetScript("OnUpdate", nil) end
    if Offhand.ManualDragGuide then Offhand.ManualDragGuide:Hide() end
    if guideFrame then guideFrame:Hide() end
end
