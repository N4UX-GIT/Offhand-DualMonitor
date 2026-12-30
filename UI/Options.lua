--[[
    Offhand: Multi-Monitor Setup Addon
    UI/Options.lua: Clean Tabbed Settings, Calibration Dashboard & Setup Guide
    Task-oriented settings with shared addon-owned controls.
--]]

local _, Offhand = ...

local L = Offhand.L or setmetatable({}, {
    __index = function(t, key)
        return key
    end
})

local tinsert = table.insert
local COMPANION_DOWNLOAD_URL = Offhand.companionDownloadUrl
local POWERTOYS_DOWNLOAD_URL = Offhand.powerToysDownloadUrl
local Controls = assert(Offhand.UIControls, "Offhand UI controls must load before Options")
local CreateFrame = Controls.CreateFrame
local TopologyDetection = assert(Offhand.TopologyDetection, "Offhand topology detection must load before Options")
local CreateNativeCheckbox = Controls.CreateNativeCheckbox
local SetCheckboxEnabled = Controls.SetCheckboxEnabled
local CreateNativeRadioButton = Controls.CreateNativeRadioButton
-- Professions movement now defaults on and has completed its compatibility
-- burn-in. Keep the reversible control implementation available for a future
-- client regression without presenting the experimental card to players.
local SHOW_FOREVER_PROFESSIONS_COMPATIBILITY_UI = false

local function IsIntegrationActive(name)
    local isLoaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if not isLoaded then return false end
    local ok, loadedOrLoading, loaded = pcall(isLoaded, name)
    if not ok or not loadedOrLoading or loaded == false then return false end

    if C_AddOns and C_AddOns.GetAddOnEnableState then
        local character = UnitGUID and UnitGUID("player")
        if not character then return false end
        local read, state = pcall(C_AddOns.GetAddOnEnableState, name, character)
        return read and type(state) == "number" and state > 0
    elseif GetAddOnEnableState then
        local character = UnitName and UnitName("player")
        if not character then return false end
        local read, state = pcall(GetAddOnEnableState, character, name)
        return read and type(state) == "number" and state > 0
    end
    return true
end

-- Locale text the HUD transfer provider (Offhand.HUDTransfer) names for one
-- of its texts, or "" without one.
local function HUDTransferText(name)
    local transfer = Offhand.HUDTransfer
    local key = transfer and type(transfer.text) == "table" and transfer.text[name]
    return key and L[key] or ""
end

local function BackdropTemplate()
    return not Offhand.isLegacyWrath and "BackdropTemplate" or nil
end

local function SetShown(frame, shown)
    if frame.SetShown then frame:SetShown(shown)
    elseif shown then frame:Show()
    else frame:Hide() end
end

local function SupportsWindowLock()
    local behavior = Offhand.WorkspaceBehavior
    if behavior and type(behavior.IsLockSupported) == "function" then
        return behavior:IsLockSupported() == true
    end
    return not Offhand.isForever
end

local function SetSolidColor(texture, r, g, b, a)
    if not texture then return end
    if texture.SetColorTexture then
        texture:SetColorTexture(r, g, b, a)
    elseif texture.SetTexture then
        texture:SetTexture(r, g, b, a)
    end
end


StaticPopupDialogs["OFFHAND_DOWNLOAD_LINK"] = {
    text = L["COMPANION_DOWNLOAD_LINK_TEXT"],
    button1 = L["BTN_CLOSE"],
    hasEditBox = true,
    editBoxWidth = 260,
    OnShow = function(self)
        local eb = self.EditBox or _G[self:GetName().."EditBox"]
        if eb then
            eb._OffhandSettingDownloadUrl = true
            eb:SetText(COMPANION_DOWNLOAD_URL)
            eb._OffhandSettingDownloadUrl = nil
            eb:HighlightText()
            eb:SetFocus()
        end
    end,
    gamepadEditBoxText = function() return COMPANION_DOWNLOAD_URL end,
    EditBoxOnTextChanged = function(self)
        if self._OffhandSettingDownloadUrl or self:GetText() == COMPANION_DOWNLOAD_URL then return end
        self._OffhandSettingDownloadUrl = true
        self:SetText(COMPANION_DOWNLOAD_URL)
        self._OffhandSettingDownloadUrl = nil
        self:HighlightText()
    end,
    EditBoxOnEscapePressed = function(self)
        self:GetParent():Hide()
    end,
    OnHide = function()
        if Offhand.Onboarding and Offhand.Onboarding.ResumeAfterDownload then
            Offhand.Onboarding:ResumeAfterDownload()
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

function Offhand:OpenCompanionDownloadDialog(onClose)
    local dialog = self.CompanionDownloadDialog
    local platforms = self.companionPlatforms or {
        { label = "Windows · Microsoft Store", url = self.companionStoreUrl or COMPANION_DOWNLOAD_URL },
        { label = "Linux · GitHub", url = "https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/main/Companion/Linux#install" },
    }
    if not dialog then
        dialog = CreateFrame("Frame", "OffhandCompanionDownloadDialog", UIParent,
            not self.isLegacyWrath and "BackdropTemplate" or nil)
        dialog:SetSize(460, 260)
        dialog:SetFrameStrata("TOOLTIP")
        dialog:EnableMouse(true)
        Controls.StyleSurface(dialog, "window")
        dialog:SetPoint("CENTER", UIParent, "CENTER", 0, 20)

        dialog.title = dialog:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        dialog.title:SetPoint("TOPLEFT", 20, -18)
        dialog.title:SetPoint("TOPRIGHT", -20, -18)
        dialog.title:SetJustifyH("LEFT")
        dialog.title:SetText(L["ONBOARD_GET_COMPANION"])

        dialog.body = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        dialog.body:SetPoint("TOPLEFT", 20, -48)
        dialog.body:SetPoint("TOPRIGHT", -20, -48)
        dialog.body:SetJustifyH("LEFT")
        if dialog.body.SetWordWrap then dialog.body:SetWordWrap(true) end
        dialog.body:SetText((L["COMPANION_DOWNLOAD_LINK_TEXT"] or "") .. "\n\n" .. (L["WHATS_NEW_PLATFORM_HINT"] or ""))

        dialog.link = CreateFrame("EditBox", nil, dialog, "InputBoxTemplate")
        dialog.link:SetHeight(24)
        dialog.link:SetAutoFocus(false)
        dialog.link:SetScript("OnEscapePressed", function() dialog:Hide() end)
        dialog.link:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

        local function SelectPlatform(index)
            local choice = platforms[index] or platforms[1]
            dialog.selectedIndex = index
            dialog.currentUrl = choice and choice.url or COMPANION_DOWNLOAD_URL
            for i, btn in ipairs(dialog.platformButtons) do
                Controls.SetChoiceSelected(btn, i == index)
            end
            dialog._settingUrl = true
            dialog.link:SetText(dialog.currentUrl)
            dialog._settingUrl = nil
            if dialog.link.HighlightText then dialog.link:HighlightText() end
            if dialog.link.SetFocus then dialog.link:SetFocus() end
        end

        dialog.link:SetScript("OnTextChanged", function(self)
            if dialog._settingUrl or not dialog.currentUrl or self:GetText() == dialog.currentUrl then return end
            dialog._settingUrl = true
            self:SetText(dialog.currentUrl)
            dialog._settingUrl = nil
            if self.HighlightText then self:HighlightText() end
        end)

        dialog.platformButtons = {}
        for i, platform in ipairs(platforms) do
            local idx = i
            local btn = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
            btn:SetHeight(24)
            btn:SetText(platform.label)
            btn:SetScript("OnClick", function() SelectPlatform(idx) end)
            dialog.platformButtons[i] = btn
        end
        dialog.SelectPlatform = SelectPlatform

        dialog.closeBtn = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
        dialog.closeBtn:SetSize(110, 24)
        dialog.closeBtn:SetText(L["BTN_CLOSE"])
        dialog.closeBtn:SetScript("OnClick", function() dialog:Hide() end)

        dialog:SetScript("OnHide", function(self)
            if self.onClose then
                local cb = self.onClose
                self.onClose = nil
                cb()
            end
        end)

        if Controls.RegisterDialog then Controls.RegisterDialog(dialog) end
        self.CompanionDownloadDialog = dialog
    end

    dialog.onClose = onClose
    local inner = 420
    local bodyHeight = Controls.FitCompactParagraph(dialog.body, dialog.body:GetText(), inner)
    local y = 54 + bodyHeight + 12
    local cols = math.max(1, #dialog.platformButtons)
    local btnW = math.floor((inner - (cols - 1) * 8) / cols)
    for i, btn in ipairs(dialog.platformButtons) do
        btn:SetSize(btnW, 24)
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", dialog, "TOPLEFT", 20 + (i - 1) * (btnW + 8), -y)
    end
    y = y + 34
    dialog.link:ClearAllPoints()
    dialog.link:SetPoint("TOPLEFT", dialog, "TOPLEFT", 24, -y)
    dialog.link:SetWidth(inner - 8)
    y = y + 36
    dialog.closeBtn:ClearAllPoints()
    dialog.closeBtn:SetPoint("BOTTOM", dialog, "BOTTOM", 0, 16)
    dialog:SetSize(460, y + 48)
    Controls.StyleSurface(dialog, "window")
    dialog:Show()
    if Controls.FitDialog and Offhand.Viewport and Offhand.Viewport.GetMetrics then
        Controls.FitDialog(dialog, Offhand.Viewport:GetMetrics())
    end
    dialog.SelectPlatform(1)
    return dialog
end

StaticPopupDialogs["OFFHAND_POWERTOYS_LINK"] = {
    text = L["POWERTOYS_LINK_TEXT"],
    button1 = L["BTN_CLOSE"],
    hasEditBox = true,
    editBoxWidth = 300,
    OnShow = function(self)
        local eb = self.EditBox or _G[self:GetName().."EditBox"]
        if eb then
            eb._OffhandSettingDownloadUrl = true
            eb:SetText(POWERTOYS_DOWNLOAD_URL)
            eb._OffhandSettingDownloadUrl = nil
            eb:HighlightText()
            eb:SetFocus()
        end
    end,
    gamepadEditBoxText = function() return POWERTOYS_DOWNLOAD_URL end,
    EditBoxOnTextChanged = function(self)
        if self._OffhandSettingDownloadUrl or self:GetText() == POWERTOYS_DOWNLOAD_URL then return end
        self._OffhandSettingDownloadUrl = true
        self:SetText(POWERTOYS_DOWNLOAD_URL)
        self._OffhandSettingDownloadUrl = nil
        self:HighlightText()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    OnHide = function()
        if Offhand.Onboarding and Offhand.Onboarding.ResumeAfterDownload then
            Offhand.Onboarding:ResumeAfterDownload()
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["OFFHAND_ENABLE_FOREVER_PROFESSIONS_MOVEMENT"] = {
    text = L["FOREVER_PROF_MOVE_CONFIRM"],
    button1 = L["FOREVER_PROF_MOVE_ENABLE"],
    button2 = L["FOREVER_PROF_MOVE_SAFE"],
    OnAccept = function(_, callback)
        if callback then callback() end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

-- WoW cannot launch an arbitrary browser. Use the existing owned, selectable
-- address card and keep the destinations restricted to our official links.
for _, link in ipairs({
    { key = "OFFHAND_WEBSITE_LINK", text = "WEBSITE_LINK_TEXT", url = Offhand.websiteUrl },
    { key = "OFFHAND_DISCORD_LINK", text = "DISCORD_LINK_TEXT", url = Offhand.discordUrl },
    { key = "OFFHAND_GAMEPAD_AIM_GUIDE", text = "GAMEPAD_AIM_GUIDE", setup = true,
        url = (Offhand.websiteUrl or "https://offhandwow.com/") .. "companion.html#gamepad-aim" },
    { key = "OFFHAND_STUDIO_LINK", text = "USER_MEDIA_STUDIO_LINK_TEXT",
        url = (Offhand.websiteUrl or "https://offhandwow.com/") .. "background-studio.html" },
}) do
    local url = link.url
    StaticPopupDialogs[link.key] = {
        text = L[link.text], button1 = L["BTN_CLOSE"], hasEditBox = true,
        gamepadEditBoxText = function() return url end,
        offhandSetupPopup = link.setup,
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
end

local Options = {}

local function CreateLeaderToolsCard(parent, createCard)
    local card = createCard(parent, L["LEADER_TOOLS"], 112, L["LEADER_TOOLS_HELP"])
    local description = card:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    description:SetPoint("TOPLEFT", 14, -30)
    description:SetPoint("TOPRIGHT", -14, -30)
    description:SetJustifyH("LEFT")
    description:SetText(L["LEADER_TOOLS_HELP"])

    local handle, editingProfile
    local function Cancel()
        editingProfile = nil
        if handle then
            handle:StopMovingOrSizing()
            handle:Hide()
        end
    end
    local move = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
    move:SetSize(155, 24)
    move:SetPoint("BOTTOMLEFT", 14, 10)
    move:SetText(L["GROUP_LOOT_MOVE"])
    move:SetScript("OnClick", function()
        if editingProfile then Cancel() return end
        local area, reason = Offhand.Mainhand:GetLeaderToolsPlacement()
        if not area then Offhand:Print(L[reason]) return end
        if not handle then
            handle = CreateFrame("Button", nil, UIParent, "UIPanelButtonTemplate")
            handle:SetSize(180, 44)
            handle:SetText(L["LEADER_TOOLS"] .. "\n" .. L["GROUP_LOOT_MOVER_DRAG"])
            handle:SetFrameStrata("TOOLTIP")
            handle:SetMovable(true)
            handle:EnableMouse(true)
            handle:RegisterForDrag("LeftButton")
            handle:SetScript("OnDragStart", function(self)
                if editingProfile == Offhand.db and not InCombatLockdown() then self:StartMoving() end
            end)
            handle:SetScript("OnDragStop", function(self)
                self:StopMovingOrSizing()
                local left, top = self:GetLeft(), self:GetTop()
                if editingProfile == Offhand.db and left and top then
                    local ok, why = Offhand.Mainhand:PlaceLeaderTools(left, top)
                    if not ok then Offhand:Print(L[why]) end
                end
                Cancel()
            end)
            handle:RegisterEvent("PLAYER_REGEN_DISABLED")
            handle:SetScript("OnEvent", Cancel)
            Offhand.API.RegisterGeometryCallback("leaderToolsPreview", Cancel)
        end
        editingProfile = Offhand.db
        handle:ClearAllPoints()
        handle:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", area.left + area.x, area.top - area.y)
        handle:Show()
    end)
    local reset = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
    reset:SetSize(155, 24)
    reset:SetPoint("LEFT", move, "RIGHT", 8, 0)
    reset:SetText(L["GROUP_LOOT_RESET"])
    reset:SetScript("OnClick", function()
        Cancel()
        Offhand.Mainhand:ResetLeaderTools()
    end)
    card:SetScript("OnHide", Cancel)
    return card
end
Offhand.Options = Options

_G.BINDING_HEADER_OFFHAND = L["BINDING_HEADER_OFFHAND"]
_G.HEADER_OFFHAND = L["BINDING_HEADER_OFFHAND"]
_G.BINDING_NAME_OFFHAND_TOGGLE_EXPANDED_MAP = L["BINDING_NAME_OFFHAND_TOGGLE_EXPANDED_MAP"]
_G.BINDING_NAME_OFFHAND_TOGGLE_SETTINGS = L["BINDING_NAME_OFFHAND_TOGGLE_SETTINGS"]
_G.BINDING_NAME_OFFHAND_TOGGLE_GAMEPAD_UI_FOCUS =
    L["BINDING_NAME_OFFHAND_TOGGLE_GAMEPAD_UI_FOCUS"]
_G.BINDING_NAME_OFFHAND_LEARN_WINDOW = L["BINDING_NAME_OFFHAND_LEARN_WINDOW"]
_G.BINDING_NAME_OFFHAND_WINDOW_NEXT = L["BINDING_NAME_OFFHAND_WINDOW_NEXT"]
_G.BINDING_NAME_OFFHAND_WINDOW_ADD = L["BINDING_NAME_OFFHAND_WINDOW_ADD"]
_G.BINDING_NAME_OFFHAND_NEXT_PANEL_PRESET = L["BINDING_NAME_OFFHAND_NEXT_PANEL_PRESET"]

function Options:CreateMainhandHUDLayout(options)
    if Offhand.Mainhand and Offhand.Mainhand.CreateOrUpdateEditModeLayout then
        local ok, value, moved, activation = Offhand.Mainhand:CreateOrUpdateEditModeLayout(options)
        Offhand.Mainhand.lastLayoutFailure = not ok and tostring(value or "unavailable") or nil
        return ok, value, moved, activation
    end
    return false, "unavailable"
end

local mainhandFailureKeys = {
    combat = "HUD_FAILURE_COMBAT", open = "HUD_FAILURE_EDITMODE_OPEN",
    disabled = "HUD_FAILURE_DISABLED", ["read-api"] = "HUD_FAILURE_API",
    ["save-api"] = "HUD_FAILURE_API", api = "HUD_FAILURE_API", unsupported = "HUD_FAILURE_API",
    unavailable = "HUD_FAILURE_UNAVAILABLE", presets = "HUD_FAILURE_UNAVAILABLE",
    state = "HUD_FAILURE_STATE", source = "HUD_FAILURE_SOURCE",
    ["repair-system"] = "HUD_FAILURE_REPAIR", already = "HUD_FAILURE_ALREADY",
    save = "HUD_FAILURE_SAVE", ["activate-api"] = "HUD_FAILURE_ACTIVATE",
}
function Options:ConfirmRecovery(key, callback)
    Offhand.OptionsActions.ConfirmRecovery(L[key], callback)
end

function Options:RecoverMissingUI(selectedNames)
    local ok, why, moved, skipped, hud, activation, layout = Offhand.Recovery:Run(nil,selectedNames)
    Offhand:Print(L["RECOVERY_MISSING_RESULT"], moved or 0, hud or 0, skipped or 0)
    if not ok then
        if why == "open" then Offhand:Print(Options:GetMainhandLayoutFailureText(why))
        else Offhand:Print(L[why == "combat" and "GATHER_COMBAT" or "GATHER_MAINHAND_UNAVAILABLE"]) end
    elseif (hud or 0) > 0 then
        if activation == "select" then Offhand.Mainhand:PromptManualLayoutSelection(layout)
        else Offhand.Mainhand:PromptReload() end
    end
end

function Options:PreviewMissingUI()
    local names={}
    local ok, why=Offhand.Recovery:Run(names)
    if not ok then Offhand:Print(self:GetMainhandLayoutFailureText(why)); return end
    if #names==0 then Offhand:Print(L.RECOVERY_PREVIEW_EMPTY); return end
    local line=table.concat(names,", ",1,math.min(#names,6))
    if #names>6 then
        line=line.." (+"..(#names-6)..")"
        Offhand:Print("%s",table.concat(names,", "))
    end
    local message=string.format(L.RECOVERY_PREVIEW_NAMES,line).."\n\n"..L.RECOVERY_MISSING_CONFIRM
    local selected={}
    for _,name in ipairs(names) do selected[name]=true end
    Offhand.OptionsActions.ConfirmRecovery(message,function()Options:RecoverMissingUI(selected)end)
end

function Options:GetMainhandLayoutFailureText(reason)
    if reason == "maximum" then return L["WIZARD_RECOVERY_MAX_BODY"] end
    if reason == "gamepad" then return L["HUD_FAILURE_CONTROLLER"] end
    if reason == "span" then
        local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
            and Offhand.Viewport:GetMetrics() or nil
        if metrics and metrics.topologyStatus == "MISMATCH"
            and not metrics.manualCanvas then
            return L["MAINHAND_LAYOUT_SPAN_MISMATCH"]
        end
        return L["MAINHAND_LAYOUT_SPAN_ACTIONS"]
    end
    return L[mainhandFailureKeys[reason] or "HUD_FAILURE_UNKNOWN"]
end

function Options:GatherSafeUIToMainhand()
    if Offhand.Mainhand and Offhand.Mainhand.GatherSafeUI then
        return Offhand.Mainhand:GatherSafeUI()
    end
    return false, "unavailable", 0, 0
end

-- Shared presentation rules for settings and the wizard. Selection is not disability.
function Options:SetChoiceSelected(button, selected)
    return Controls.SetChoiceSelected(button, selected)
end

function Options:StackCards(parent, cards)
    return Controls.StackCards(parent, cards)
end

function Options:Confirm(message, callback)
    StaticPopupDialogs["OFFHAND_CONFIRM_PROFILE"] = {
        text = "%s", button1 = ACCEPT, button2 = CANCEL,
        OnAccept = function(_, data) data() end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
    Offhand:ShowPopup("OFFHAND_CONFIRM_PROFILE", message, nil, callback)
end

local configFrame
local GamepadFocusBindingStatusText = assert(
    Offhand.OptionsActions,
    "Offhand settings actions must load before Options"
).Install(Options, {
    GetConfigFrame = function() return configFrame end,
    SetSolidColor = SetSolidColor,
})
local setupFrame
local currentTab = 1

-- ============================================================================
-- Topology Detection
-- ============================================================================
function Options:DetectTopology()
    return TopologyDetection.Detect(Offhand.L)
end


local registeredSliders = {}

local function CreateNativeSlider(...)
    local slider = Controls.CreateNativeSlider(...)
    tinsert(registeredSliders, slider)
    return slider
end

function Options:CreateBottomControl(parent)
    return Controls.CreateBottomControl(parent)
end

function Options:GetConfigFrame()
    return configFrame
end

local function SearchText(text)
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")):lower()
end

local function AddSearchLabels(frame, labels)
    if not frame:IsShown() then return end
    if frame:IsObjectType("Button") and frame:GetText() then
        labels[#labels + 1] = frame:GetText()
    end
    for _, region in ipairs({ frame:GetRegions() }) do
        if region:IsObjectType("FontString") and region:IsShown() and region:GetText() then
            labels[#labels + 1] = region:GetText()
        end
    end
    for _, child in ipairs({ frame:GetChildren() }) do
        AddSearchLabels(child, labels)
    end
end

local function CreateSettingsSearch(panel, parent, tabs, cards, showResults, openCard)
    local input = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    input:SetPoint("TOPLEFT", panel, "TOPLEFT", 218, -126)
    input:SetSize(296, 22)
    input:SetMaxLetters(100)
    panel.settingsSearchBox = input

    local hint = input:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hint:SetPoint("LEFT", 8, 0)
    hint:SetText(L["SETTINGS_SEARCH"])

    local clear = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    clear:SetPoint("LEFT", input, "RIGHT", 6, 0)
    clear:SetSize(54, 22)
    clear:SetText(L["SETTINGS_SEARCH_CLEAR"])
    clear:Hide()

    local results = CreateFrame("Frame", nil, parent)
    results:SetPoint("TOPLEFT")
    results:SetPoint("TOPRIGHT")
    results:SetHeight(1)
    results:Hide()
    panel.settingsSearchResults = results

    local empty = results:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    empty:SetPoint("TOPLEFT", 12, -14)
    empty:SetText(L["SETTINGS_SEARCH_EMPTY"])

    local tabByFrame = {}
    for index, tab in ipairs(tabs) do
        tab.searchOrder = index
        tabByFrame[tab.frame] = tab
    end
    local workspace = Offhand.WorkspaceOptions and Offhand.WorkspaceOptions.controls
    local scannerCard = workspace and workspace.scanner
    local shortcut
    local function FitSearchBox(right)
        input:ClearAllPoints()
        input:SetPoint("TOPLEFT", panel, "TOPLEFT", 218, -(panel._actionTop or 126))
        if right then
            input:SetPoint("TOPRIGHT", right, "TOPLEFT", -6, 0)
        else
            input:SetSize(296, 22)
        end
    end
    function panel:RefreshSearchBoxLayout(actionTop)
        self._actionTop = actionTop or 126
        if shortcut then
            FitSearchBox(clear:IsShown() and clear or shortcut)
        else
            FitSearchBox(nil)
        end
    end
    if scannerCard then
        local function OpenAddonBrowser(startReview)
            scannerCard:OpenInventory(startReview)
            openCard(tabByFrame[scannerCard.settingsTab].id, scannerCard)
        end
        panel.OpenAddonBrowser = OpenAddonBrowser
        shortcut = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        shortcut:SetPoint("RIGHT", panel.companionAppBtn, "LEFT", -8, 0)
        local label = Offhand.AddonScanner.inventoryOnly and L.SCAN_BROWSE or L.ADDON_TOOLS_TITLE
        shortcut:SetText(label)
        local labelWidth = Controls.MeasureSingleLine(shortcut:GetFontString(), label)
        shortcut:SetSize(math.max(156, math.min(194, labelWidth + 18)), 26)
        shortcut:SetScript("OnClick", function()
            input:ClearFocus()
            if not panel.addonToolsDialog then
                panel.addonToolsDialog = Offhand.AddonScanner:CreateToolChooser(panel, OpenAddonBrowser)
            end
            panel.addonToolsDialog:Show()
        end)
        clear:ClearAllPoints()
        clear:SetPoint("RIGHT", shortcut, "LEFT", -6, 0)
        FitSearchBox(shortcut)
    end
    local buttons = {}
    local matches = {}

    local function SelectResult(match)
        input:ClearFocus()
        openCard(match.tab.id, match.card)
    end

    local function Refresh()
        local text = input:GetText()
        SetShown(hint, text == "")
        if shortcut and clear:IsShown() ~= (text ~= "") then
            FitSearchBox(text == "" and shortcut or clear)
        end
        SetShown(clear, text ~= "")
        local terms = {}
        for term in SearchText(text):gmatch("%S+") do
            terms[#terms + 1] = term
        end
        if #terms == 0 then
            matches = {}
            if results:IsShown() then
                results:Hide()
                showResults(nil)
            end
            return
        end

        matches = {}
        for _, card in ipairs(cards) do
            local tab = tabByFrame[card.settingsTab]
            if tab and card:IsShown() then
                local labels = { card.sectionLabel, tab.label, card.searchTerms }
                if shortcut and (card == scannerCard or card == workspace.learning) then
                    labels[#labels + 1] = shortcut:GetText()
                end
                AddSearchLabels(card, labels)
                local title = SearchText(card.sectionLabel)
                local haystack = SearchText(table.concat(labels, "\n"))
                local titleMatches = 0
                local allMatch = true
                for _, term in ipairs(terms) do
                    if not haystack:find(term, 1, true) then
                        allMatch = false
                        break
                    end
                    if title:find(term, 1, true) then titleMatches = titleMatches + 1 end
                end
                if allMatch then
                    matches[#matches + 1] = {
                        tab = tab, card = card, score = titleMatches, top = select(5, card:GetPoint(1)) or 0,
                    }
                end
            end
        end
        table.sort(matches, function(a, b)
            if a.score ~= b.score then return a.score > b.score end
            if a.tab ~= b.tab then return a.tab.searchOrder < b.tab.searchOrder end
            return a.top > b.top
        end)

        for index, match in ipairs(matches) do
            local button = buttons[index]
            if not button then
                button = CreateFrame("Button", nil, results, "UIPanelButtonTemplate")
                button:SetPoint("TOPLEFT", 0, -(index - 1) * 40)
                button:SetPoint("TOPRIGHT", 0, -(index - 1) * 40)
                button:SetHeight(36)
                button:GetFontString():SetJustifyH("LEFT")
                button:SetScript("OnClick", function(self) SelectResult(self.match) end)
                buttons[index] = button
            end
            button.match = match
            button:SetText(match.card.sectionLabel .. "   |cffadb4c0" .. match.tab.label .. "|r")
            button:Show()
        end
        for index = #matches + 1, #buttons do buttons[index]:Hide() end
        SetShown(empty, #matches == 0)

        local entering = not results:IsShown()
        local height = math.max(44, #matches * 40)
        results:SetHeight(height)
        results:Show()
        showResults(height, entering)
    end

    input:SetScript("OnTextChanged", Refresh)
    input:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
    end)
    input:SetScript("OnEnterPressed", function(self)
        if matches[1] then SelectResult(matches[1]) else self:ClearFocus() end
    end)
    clear:SetScript("OnClick", function()
        input:SetText("")
        input:SetFocus()
    end)
end

-- Only the relative adjustment is known. Keep samples in the settings card
-- and leave Blizzard's combat text, events and CVars alone.
local function AddWorldTextPreview(card, restack)
    local button = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
    button:SetPoint("TOPRIGHT", card, "TOPLEFT", 320, -62)
    button:SetSize(176, 24)
    button:SetText(L["WORLD_TEXT_PREVIEW"])

    local collapsedHeight = card:GetHeight()
    local preview = CreateFrame("Frame", nil, card, BackdropTemplate())
    preview:SetPoint("TOPLEFT", 12, -96)
    preview:SetSize(638, 126)
    Controls.StyleSurface(preview, "input")
    preview:Hide()

    local note = preview:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    note:SetPoint("TOP", 0, -7)
    note:SetWidth(620)
    local samples = {}
    local function AddSample(x, label, text, height, r, g, b)
        local caption = preview:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        caption:SetPoint("BOTTOM", preview, "BOTTOM", x, 8)
        local number = preview:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        number:SetPoint("CENTER", preview, "CENTER", x, 0)
        number:SetTextColor(r, g, b)
        caption:SetText(label)
        number:SetText(text)
        samples[#samples + 1] = { number = number, height = height }
    end
    AddSample(-234, L["WORLD_TEXT_HIT"], "34", 36, 1, 1, 1)
    AddSample(-78, L["WORLD_TEXT_CRIT"], "68", 46, 1, 0.82, 0)
    AddSample(78, L["WORLD_TEXT_HEAL"], "+42", 36, 0.35, 1, 0.35)
    AddSample(234, L["WORLD_TEXT_XP"], "+25", 36, 0.8, 0.55, 1)

    local lastScale, lastNote
    function card:RefreshWorldTextPreview()
        if not preview:IsShown() then return end
        local db = Offhand.db or {}
        local message = L[db.worldTextCompensation == false and "WORLD_TEXT_PREVIEW_OFF" or "WORLD_TEXT_PREVIEW_NOTE"]
        if message ~= lastNote then
            note:SetText(message)
            lastNote = message
        end
        local scale = math.max(0.25, math.min(1.5, tonumber(db.worldTextScale) or 1))
        if scale == lastScale then return end
        lastScale = scale
        for _, sample in ipairs(samples) do
            sample.number:SetTextHeight(sample.height * scale)
        end
    end

    button:SetScript("OnClick", function()
        local expanded = not preview:IsShown()
        SetShown(preview, expanded)
        button:SetText(L[expanded and "WORLD_TEXT_PREVIEW_HIDE" or "WORLD_TEXT_PREVIEW"])
        card:SetHeight(collapsedHeight + (expanded and preview:GetHeight() + 10 or 0))
        restack(card.settingsTab, card.settingsTab.settingsCards)
        card:RefreshWorldTextPreview()
    end)
end

-- ============================================================================
-- Unified Clean Tabbed Dashboard
-- ============================================================================
function Options:CreateFloatingPanel()
    if configFrame then return configFrame end

    configFrame = CreateFrame("Frame", "OffhandFloatingConfigFrame", UIParent, BackdropTemplate())
    configFrame:SetSize(922, 732)
    Controls.RegisterDialog(configFrame)
    Controls.AddSettingsResizeGrip(configFrame)
    configFrame:SetFrameStrata("DIALOG")
    configFrame:EnableMouse(true)
    configFrame:SetMovable(true)
    configFrame:SetClampedToScreen(true)
    configFrame:RegisterForDrag("LeftButton")
    configFrame:SetScript("OnDragStart", configFrame.StartMoving)
    configFrame:SetScript("OnDragStop", configFrame.StopMovingOrSizing)

    if tinsert and UISpecialFrames then
        tinsert(UISpecialFrames, "OffhandFloatingConfigFrame")
    end

    Offhand.Themes:ApplyBackdrop(configFrame, (Offhand.db and Offhand.db.theme) or "CLASSIC", 0.98)
    
    -- Focused! Style Header
    local header = Offhand.Themes:CreateBayHeader(configFrame, "", 68)
    configFrame.header = header
    
    if header.icon and header.icon.Hide then
        header.icon:Hide()
    end
    
    if header.title then
        if header.title.Hide then header.title:Hide() else header.title:SetText("") end
    end

    local logo = header.CreateTexture and header:CreateTexture(nil, "ARTWORK")
    if logo and logo.SetSize and logo.SetPoint and logo.SetTexture then
        logo:SetSize(48, 48)
        logo:SetPoint("LEFT", header, "LEFT", 16, 0)
        logo:SetTexture("Interface\\AddOns\\Offhand\\Media\\OffhandLogo64x64.blp")
        header.logo = logo
    end

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    if header.logo and header.logo.SetPoint then
        title:SetPoint("TOPLEFT", header.logo, "TOPRIGHT", 14, -4)
    else
        title:SetPoint("TOPLEFT", header, "TOPLEFT", 76, -18)
    end
    title:SetText("|cffffcc00Offhand|r")
    
    do
        local version = header:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        version:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -7)
        version:SetWidth(560)
        version:SetHeight(16)
        version:SetJustifyH("LEFT")
        if version.SetWordWrap then version:SetWordWrap(false) end
        local getMetadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
        local verNum = Offhand.version or (getMetadata and getMetadata("Offhand", "Version")) or "?"
        local addonDisplay = "v" .. verNum
        if Offhand.releaseDisplay and Offhand.releaseDisplay ~= "" then
            addonDisplay = addonDisplay .. " " .. Offhand.releaseDisplay
        end
        local revision = getMetadata and getMetadata("Offhand", "X-Offhand-Revision")
        revision = revision and revision:match("^%d+$")
        if revision then addonDisplay = addonDisplay .. " r" .. revision end
        version:SetText("|cffc7cbd4" .. addonDisplay .. " | " .. L["HEADER_CRAFTED_BY"] .. "|r")
        header.versionText = version

        local versionButton = CreateFrame("Button", nil, header)
        local versionWidth = version.GetStringWidth and version:GetStringWidth() or 220
        versionButton:SetSize(math.max(96, math.min(560, versionWidth + 10)), 18)
        versionButton:SetPoint("TOPLEFT", version, "TOPLEFT", 0, 3)
        configFrame.versionButton = versionButton
        if Offhand.SetTooltip then
            local fullDisplay = "Offhand " .. addonDisplay
            local releaseTag = "v" .. (Offhand.fullVersion or verNum)
            if revision then releaseTag = releaseTag .. "-r" .. revision end
            local tooltipText = string.format(L["VERSION_TOOLTIP_ADDON_BUILD"], releaseTag)
                .. "\n" .. string.format(L["VERSION_TOOLTIP_COMPANION_BUILD"], Offhand.companionVersionDisplay or "?")
                .. "\n\n" .. L["VERSION_TOOLTIP_COMPANION_NOTE"]
            versionButton.offhandTooltipTitle = fullDisplay
            versionButton.offhandTooltipText = tooltipText
            Offhand:SetTooltip(versionButton, fullDisplay, tooltipText)
        end
    end

    local desc = header:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    desc:SetPoint("LEFT", title, "RIGHT", 8, 0)
    desc:SetText("| " .. L["ADDON_DESC"])
    header.titleText, header.taglineText = title, desc
    
    local closeBtn = CreateFrame("Button", nil, configFrame.header, "UIPanelCloseButton")
    configFrame.workspaceCloseButton = closeBtn
    closeBtn:SetSize(28, 28)
    closeBtn:SetPoint("RIGHT", configFrame.header, "RIGHT", -10, 0)
    closeBtn:SetScript("OnClick", function()
        Options:Close()
    end)

    local websiteButton = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
    websiteButton:SetSize(92, 26)
    websiteButton:SetPoint("RIGHT", closeBtn, "LEFT", -12, 0)
    websiteButton:SetText(L["BTN_WEBSITE"])
    websiteButton:SetScript("OnClick", function() Offhand:ShowPopup("OFFHAND_WEBSITE_LINK") end)
    local discordButton = CreateFrame("Button", nil, header, "UIPanelButtonTemplate")
    discordButton:SetSize(92, 26)
    discordButton:SetPoint("RIGHT", websiteButton, "LEFT", -8, 0)
    discordButton:SetText(L["BTN_DISCORD"])
    discordButton:SetScript("OnClick", function() Offhand:ShowPopup("OFFHAND_DISCORD_LINK") end)
    configFrame.websiteButton, configFrame.discordButton = websiteButton, discordButton
    if Offhand.SetTooltip then
        Offhand:SetTooltip(websiteButton, L["BTN_WEBSITE"], L["WEBSITE_LINK_TEXT"])
        Offhand:SetTooltip(discordButton, L["BTN_DISCORD"], L["DISCORD_LINK_TEXT"])
    end

    configFrame:SetScript("OnHide", function(self)
        if self.addonToolsDialog then self.addonToolsDialog:Hide() end
        if self.settingsSearchBox then
            self.settingsSearchBox:ClearFocus()
            self.settingsSearchBox:SetText("")
        end
        Options:HideSeamGuide()
        if Options.gamepadFocusCapture then Options.gamepadFocusCapture:Hide() end
        if Offhand.HUD and Offhand.HUD.SetGroupLootMoverShown then
            Offhand.HUD:SetGroupLootMoverShown(false)
        end
        if Offhand.Wizard and Offhand.Wizard.ResumeFromSettings then
            Offhand.Wizard:ResumeFromSettings()
        end
    end)

    -- Sidebar divider, kept outside the scrolling content.
    local divider = configFrame:CreateTexture(nil, "ARTWORK")
    if divider.SetWidth then divider:SetWidth(1) end
    if divider.SetPoint then
        divider:SetPoint("TOPLEFT", configFrame, "TOPLEFT", 202, -88)
        divider:SetPoint("BOTTOMLEFT", configFrame, "BOTTOMLEFT", 202, 52)
    end
    SetSolidColor(divider, 1, 1, 1, 0.15)
    configFrame.divider = divider

    -- Auto-Setup Wizard Button
    local autoWizardBtn = CreateFrame("Button", nil, configFrame, "UIPanelButtonTemplate")
    autoWizardBtn:SetSize(155, 22)
    autoWizardBtn:SetPoint("TOPRIGHT", -24, -126)
    autoWizardBtn:SetText(L["BTN_AUTO_WIZARD"])
    autoWizardBtn:SetScript("OnClick", function()
        if Offhand.IsSetupComplete and not Offhand:IsSetupComplete()
            and Offhand.Onboarding and Offhand.Onboarding.Open then
            configFrame:Hide()
            Offhand.Onboarding:Open()
        elseif Offhand.Wizard and Offhand.Wizard.Open then
            Offhand.Wizard.openedFromOptions = true
            configFrame:Hide()
            Offhand.Wizard:Open()
        end
    end)

    local compAppBtn = CreateFrame("Button", nil, configFrame, "UIPanelButtonTemplate")
    compAppBtn:SetSize(155, 22)
    compAppBtn:SetPoint("RIGHT", autoWizardBtn, "LEFT", -10, 0)
    compAppBtn:SetText(L["POPUP_BTN_SETUP_GUIDE"])
    compAppBtn:SetScript("OnClick", function()
        if Offhand.Onboarding and Offhand.Onboarding.Open then Offhand.Onboarding:Open("GUIDE") end
    end)

    if Offhand.SetTooltip then
        Offhand:SetTooltip(autoWizardBtn, L["BTN_AUTO_WIZARD_TIP_TITLE"], L["BTN_AUTO_WIZARD_TIP_DESC"])
        Offhand:SetTooltip(compAppBtn, L["POPUP_BTN_SETUP_GUIDE_TIP_TITLE"], L["POPUP_BTN_SETUP_GUIDE_TIP_DESC"])
    end
    configFrame.autoWizardBtn = autoWizardBtn
    configFrame.companionAppBtn = compAppBtn

    -- Status & Topology Detection Banner
    local banner = configFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    banner:SetPoint("TOPLEFT", 218, -94)
    banner:SetPoint("TOPRIGHT", -24, -94)
    banner:SetJustifyH("LEFT")
    configFrame.banner = banner

    -- Data-Driven Tab Buttons will be created after Tab Content Containers

    -- Master ScrollFrame for all Tab Content
    local optionsScrollFrame = CreateFrame("ScrollFrame", "OffhandOptionsScrollFrame", configFrame, "UIPanelScrollFrameTemplate")
    optionsScrollFrame:SetPoint("TOPLEFT", 218, -164)
    optionsScrollFrame:SetPoint("BOTTOMRIGHT", -42, 52)
    configFrame.scrollFrame = optionsScrollFrame
    Controls.EnableWheelScroll(optionsScrollFrame)

    local optionsScrollChild = CreateFrame("Frame", nil, optionsScrollFrame)
    optionsScrollChild:SetSize(662, 10)
    optionsScrollFrame:SetScrollChild(optionsScrollChild)
    configFrame.scrollChild = optionsScrollChild

    -- Tab Content Containers (Anchored to ScrollChild)
    local tab1 = CreateFrame("Frame", nil, optionsScrollChild)
    tab1:SetPoint("TOPLEFT", 0, 0)
    tab1:SetPoint("TOPRIGHT", 0, 0)
    tab1:SetHeight(1)
    configFrame.tab1 = tab1

    local tab2 = CreateFrame("Frame", nil, optionsScrollChild)
    tab2:SetPoint("TOPLEFT", 0, 0)
    tab2:SetPoint("TOPRIGHT", 0, 0)
    tab2:SetHeight(1)
    configFrame.tab2 = tab2

    local tab3 = CreateFrame("Frame", nil, optionsScrollChild)
    tab3:SetPoint("TOPLEFT", 0, 0)
    tab3:SetPoint("TOPRIGHT", 0, 0)
    tab3:SetHeight(1)
    configFrame.tab3 = tab3
    
    local tab4 = CreateFrame("Frame", nil, optionsScrollChild)
    tab4:SetPoint("TOPLEFT", 0, 0)
    tab4:SetPoint("TOPRIGHT", 0, 0)
    tab4:SetHeight(1)
    configFrame.tab4 = tab4

    local tab5 = CreateFrame("Frame", nil, optionsScrollChild)
    tab5:SetPoint("TOPLEFT", 0, 0)
    tab5:SetPoint("TOPRIGHT", 0, 0)
    tab5:SetHeight(1)
    configFrame.tab5 = tab5

    local hudTab = CreateFrame("Frame", nil, optionsScrollChild)
    hudTab:SetPoint("TOPLEFT", 0, 0)
    hudTab:SetPoint("TOPRIGHT", 0, 0)
    hudTab:SetHeight(1)
    configFrame.tab7 = hudTab

    local workspaceTab
    if Offhand.WorkspaceOptions then
        workspaceTab = CreateFrame("Frame", nil, optionsScrollChild)
        workspaceTab:SetPoint("TOPLEFT", 0, 0)
        workspaceTab:SetPoint("TOPRIGHT", 0, 0)
        workspaceTab:SetHeight(1)
        configFrame.tab6 = workspaceTab
    end

    local registeredCards = {}

    local function CreateCard(parent, titleText, height, ...)
        local card = CreateFrame("Frame", nil, parent, BackdropTemplate())
        card:SetSize(662, height)
        card:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)

        Controls.StyleSurface(card, "card")

        local title = card:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        title:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -8)
        title:SetText(titleText)
        card.title = title
        card.settingsTab = parent
        card.sectionLabel = titleText
        if select("#", ...) > 0 then
            title:SetWidth(610)
            title:SetJustifyH("LEFT")
            card.helpButton = Controls.CreateHelpButton(card, titleText, ...)
            card.helpButton:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -4)
        end

        tinsert(registeredCards, card)
        return card
    end

    function Options:UpdateCardThemes()
        local trimKey = (Offhand.db and Offhand.db.trimColor) or "GOLD"

        for _, card in ipairs(registeredCards) do
            Controls.StyleSurface(card, "card")
        end

        for _, slider in ipairs(registeredSliders) do
            if slider.UpdateTheme then
                slider:UpdateTheme(trimKey)
            end
        end
        Controls.RefreshStyles()
        if Offhand.WorkspaceScaleControls then Offhand.WorkspaceScaleControls:RefreshThemes() end

        if Options.UpdateTrimHighlights then
            Options:UpdateTrimHighlights()
        end
        if Options.UpdateCanvasHighlights then
            Options:UpdateCanvasHighlights()
        end
    end

    local tabConfig = {
        { id = 1, frame = tab1, label = L["TAB_DISPLAY"] },
        { id = 2, frame = tab2, label = L["TAB_MAP_WINDOWS"] },
        { id = 7, frame = hudTab, label = L["TAB_GAME_HUD"] },
        { id = 3, frame = tab3, label = L["TAB_THEMES"] },
        { id = 4, frame = tab4, label = L["TAB_PROFILES"] },
        { id = 5, frame = tab5, label = L["TAB_HELP"] }
    }
    if workspaceTab then
        table.insert(tabConfig, 2, { id = 6, frame = workspaceTab, label = L["TAB_PANEL_LAYOUT"] })
    end
    
    local tabButtons = {}
    local sectionButtons = {}
    local sectionTitle = configFrame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    local sectionTop = 100 + #tabConfig * 36
    sectionTitle:SetPoint("TOPLEFT", configFrame, "TOPLEFT", 24, -sectionTop)
    sectionTitle:SetText(L["UI_SECTIONS"])
    configFrame.cards = registeredCards
    configFrame.tabButtons = tabButtons
    configFrame.sectionButtons = sectionButtons
    local tabScrollOffsets = {}
    local activePage

    local function RestackTab(tab, cards)
        tab.settingsCards = cards
        local height = Options:StackCards(tab, cards)
        if tab == activePage and not (configFrame.settingsSearchResults and configFrame.settingsSearchResults:IsShown()) then
            optionsScrollChild:SetHeight(height)
            Controls.SetScrollOffset(optionsScrollFrame,
                optionsScrollFrame.GetVerticalScroll and optionsScrollFrame:GetVerticalScroll() or 0)
        end
    end

    local function ScrollToCard(card, inset)
        local _, _, _, _, y = card:GetPoint(1)
        Controls.SetScrollOffset(optionsScrollFrame, -(y or 0) + (inset or 0))
    end

    local function RefreshSectionShortcuts()
        local pageCards = {}
        for _, card in ipairs(registeredCards) do
            if card.settingsTab == activePage and not card.offhandHidden then
                pageCards[#pageCards + 1] = card
            end
        end
        table.sort(pageCards, function(a, b)
            return (select(5, a:GetPoint(1)) or 0) > (select(5, b:GetPoint(1)) or 0)
        end)
        local shortcutSpace = configFrame:GetHeight() - 56 - sectionTop - 20 - 28
        local shortcutStep = math.min(32, math.floor(shortcutSpace / math.max(1, #pageCards - 1)))
        for index, card in ipairs(pageCards) do
            local button = sectionButtons[index]
            if not button then
                button = CreateFrame("Button", nil, configFrame, "UIPanelButtonTemplate")
                button:SetSize(166, 28)
                sectionButtons[index] = button
            end
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", configFrame, "TOPLEFT", 20, -sectionTop - 20 - (index - 1) * shortcutStep)
            button:SetText(card.sectionLabel)
            local target = card
            button:SetScript("OnClick", function()
                if configFrame.settingsSearchBox then configFrame.settingsSearchBox:SetText("") end
                ScrollToCard(target)
            end)
            if Offhand.SetTooltip then Offhand:SetTooltip(button, card.sectionLabel) end
            button:Show()
        end
        for i = #pageCards + 1, #sectionButtons do sectionButtons[i]:Hide() end
    end

    local function SwitchTab(tabIndex)
        if configFrame.settingsSearchBox then
            configFrame.settingsSearchBox:ClearFocus()
            configFrame.settingsSearchBox:SetText("")
        end
        if activePage and optionsScrollFrame.GetVerticalScroll then
            tabScrollOffsets[currentTab] = optionsScrollFrame:GetVerticalScroll()
        end
        currentTab = tabIndex
        if configFrame.saveStatus then
            configFrame.saveStatus:SetText(tabIndex == 6 and L["SAVE_STATUS_PANEL_LAYOUT"] or L["SETTINGS_SAVED_LIVE"])
        end

        for _, t in ipairs(tabConfig) do
            local isActive = (tabIndex == t.id)
            SetShown(t.frame, isActive)

            local btn = tabButtons[t.id]
            if btn then
                Controls.SetChoiceSelected(btn, isActive)
            end

            if isActive then
                activePage = t.frame
                optionsScrollChild:SetHeight(t.frame:GetHeight())
            end
        end

        Controls.SetScrollOffset(optionsScrollFrame, tabScrollOffsets[tabIndex] or 0)

        RefreshSectionShortcuts()

        if Options.UpdateTrimHighlights then
            Options:UpdateTrimHighlights()
        end
        if Options.UpdateCanvasHighlights then
            Options:UpdateCanvasHighlights()
        end
    end

    -- Dynamically generate the tab buttons
    for i, t in ipairs(tabConfig) do
        local btn = CreateFrame("Button", nil, configFrame, "UIPanelButtonTemplate")
        btn:SetSize(166, 32)
        btn:SetPoint("TOPLEFT", configFrame, "TOPLEFT", 20, -94 - (i - 1) * 36)
        btn:SetText(t.label)
        btn:SetScript("OnClick", function() SwitchTab(t.id) end)
        tabButtons[t.id] = btn
    end

    -- ========================================================================
    -- TAB 1: DISPLAY & VIEWPORT CALIBRATION
    -- ========================================================================
    local card1_1 = CreateCard(tab1, L["CARD_LAYOUT_PRESETS"], 246,
        L["CARD_LAYOUT_PRESETS_DESC"], L["SETTINGS_HELP_LAYOUT_SOURCE"])

    local enableCheck = CreateNativeCheckbox(card1_1, L["ENABLE_OFFHAND"],
        function() return Offhand.db and Offhand.db.enabled end,
        function(val)
            if Offhand.SetEnabled then Offhand:SetEnabled(val) else Offhand.db.enabled = val end
        end,
        L["CHECK_CANVAS_ENABLED_TIP_TITLE"], L["CHECK_CANVAS_ENABLED_TIP_DESC"]
    )
    enableCheck:SetPoint("TOPLEFT", 12, -26)
    configFrame.enableCheck = enableCheck
    local minimapCheck = CreateNativeCheckbox(card1_1, L["SHOW_MINIMAP_ICON"],
        function() return Offhand.db and Offhand.db.showMinimapIcon end,
        function(val) 
            Offhand.db.showMinimapIcon = val 
            if Offhand.UpdateMinimapIcon then Offhand:UpdateMinimapIcon() end
        end,
        L["SHOW_MINIMAP_ICON"], L["SHOW_MINIMAP_ICON_DESC"]
    )
    minimapCheck:SetPoint("TOPLEFT", 12, -122)
    minimapCheck.Text:SetWidth(180)


    local laserCheck = CreateNativeCheckbox(card1_1, L["BTN_LASER_TOGGLE"],
        function() return Options:IsSeamGuideShown() end,
        function(val)
            if val then
                Options:ShowSeamGuide(Offhand.db and Offhand.db.deckWidthRatio)
            else
                Options:HideSeamGuide()
            end
        end,
        L["BTN_LASER_TOGGLE_TIP_TITLE"], L["BTN_LASER_TOGGLE_TIP_DESC"]
    )
    laserCheck:SetPoint("TOPLEFT", 330, -122)
    laserCheck.Text:SetWidth(290)
    configFrame.laserCheck = laserCheck

    do
        local guide = CreateFrame("Button", nil, card1_1, "UIPanelButtonTemplate")
        guide:SetPoint("TOPLEFT", 330, -174)
        guide:SetSize(280, 24)
        guide:SetText(L["TOGGLE_MAINHAND_CENTRE_GUIDE"])
        guide:SetScript("OnClick", function()
            if not Offhand.CenterGuide:Toggle() then Offhand:Print(L["MSG_CENTER_GUIDE_REQUIRES_SPAN"]) end
        end)
    end

    local rawMouseCheck = CreateNativeCheckbox(card1_1, L["RAW_MOUSE_INPUT"],
        function() return Offhand.db and Offhand.db.rawMouseInput ~= false end,
        function(val)
            if Offhand.SetRawMouseInput then Offhand:SetRawMouseInput(val) else Offhand.db.rawMouseInput = val end
        end,
        L["RAW_MOUSE_INPUT_TIP_TITLE"], L["RAW_MOUSE_INPUT_TIP_DESC"]
    )
    rawMouseCheck:SetPoint("TOPLEFT", 12, -146)
    rawMouseCheck.Text:SetWidth(560)
    Offhand.OptionsActions.AddCoACursorSize(card1_1)

    local layoutRadios = {}
    for i, choice in ipairs(TopologyDetection.manualLayouts) do
        local label = L[choice.label]
        if choice.preset == "LANDSCAPE_DUAL" then label = "50/50 · " .. label end
        local radio = CreateNativeRadioButton(card1_1, label,
            function() return TopologyDetection.IsLayoutSelected(choice, Offhand.db) end,
            function() Offhand.ManualCanvas:SelectLayout(choice.preset, choice.mainhand) end,
            choice.tip and L[choice.tip .. "_TIP_TITLE"], choice.tip and L[choice.tip .. "_TIP_DESC"])
        radio:SetPoint("TOPLEFT", 12 + ((i - 1) % 2) * 318, -50 - math.floor((i - 1) / 2) * 24)
        layoutRadios[i] = radio
    end

    local autoDetectBtn = CreateFrame("Button", nil, card1_1, "UIPanelButtonTemplate")
    autoDetectBtn:SetSize(200, 22)
    autoDetectBtn:SetPoint("TOPLEFT", 330, -26)
    autoDetectBtn:SetText(L["BTN_1CLICK_AUTOCONFIG"])
    autoDetectBtn:SetScript("OnClick", function()
        Options:AutoConfigure()
    end)
    if Offhand.SetTooltip then
        Offhand:SetTooltip(autoDetectBtn, L["BTN_1CLICK_AUTOCONFIG_TIP_TITLE"], L["BTN_1CLICK_AUTOCONFIG_TIP_DESC"])
    end
    card1_1.autoDetectBtn = autoDetectBtn
    configFrame.autoDetectBtn = autoDetectBtn

    local identifyDisplays = CreateFrame("Button", nil, card1_1, "UIPanelButtonTemplate")
    identifyDisplays:SetSize(240, 26)
    identifyDisplays:SetPoint("TOPLEFT", 12, -174)
    identifyDisplays:SetText(L["IDENTIFY_DISPLAYS"])
    identifyDisplays:SetScript("OnClick", function()
        if Offhand.DisplayIdentify then Offhand.DisplayIdentify:Show() end
    end)
    if Offhand.SetTooltip then
        local tip = Offhand.IsMacClient and Offhand:IsMacClient() and "IDENTIFY_TIP_MAC" or "IDENTIFY_TIP"
        Offhand:SetTooltip(identifyDisplays, L["IDENTIFY_DISPLAYS"], L[tip])
    end
    configFrame.identifyDisplaysButton = identifyDisplays

    do
        local check = CreateFrame("Button", nil, card1_1, "UIPanelButtonTemplate")
        check:SetSize(240, 26)
        check:SetPoint("TOPLEFT", identifyDisplays, "BOTTOMLEFT", 0, -4)
        check:SetText(L["DISPLAY_CHECK_TITLE"])
        check:SetScript("OnClick", function() Offhand.DisplayCheck:Open() end)
        configFrame.displayCheckButton = check
    end



    local manualCanvasCard = CreateCard(tab1, L["CARD_MANUAL_CANVAS"], 166,
        L["BTN_REMEMBER_CURRENT_WINDOW_TIP_DESC"])
    local manualCanvasStatus = manualCanvasCard:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    manualCanvasStatus:SetPoint("TOPLEFT", 14, -30)
    manualCanvasStatus:SetPoint("RIGHT", manualCanvasCard, "RIGHT", -226, 0)
    manualCanvasStatus:SetJustifyH("LEFT")
    manualCanvasStatus:SetText(L["MANUAL_CANVAS_UNREMEMBERED"])
    configFrame.manualCanvasStatus = manualCanvasStatus

    local rememberCanvasBtn = CreateFrame("Button", nil, manualCanvasCard, "UIPanelButtonTemplate")
    rememberCanvasBtn:SetSize(200, 24)
    rememberCanvasBtn:SetPoint("TOPRIGHT", manualCanvasCard, "TOPRIGHT", -14, -28)
    rememberCanvasBtn:SetText(L["BTN_REMEMBER_CURRENT_WINDOW"])
    rememberCanvasBtn:SetScript("OnClick", function()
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
            if Offhand.ApplyFullLayout then Offhand:ApplyFullLayout() end
            Offhand:Print(L["MSG_MANUAL_CANVAS_REMEMBERED"], record.name,
                record.referenceWidth, record.referenceHeight)
        else
            Offhand:Print(L["MSG_MANUAL_CANVAS_REMEMBER_FAILED"], tostring(reason or "unavailable"))
        end
        Options:RefreshPanel()
    end)
    if Offhand.SetTooltip then
        Offhand:SetTooltip(rememberCanvasBtn, L["BTN_REMEMBER_CURRENT_WINDOW_TIP_TITLE"],
            L["BTN_REMEMBER_CURRENT_WINDOW_TIP_DESC"])
    end
    configFrame.rememberCanvasBtn = rememberCanvasBtn
    configFrame.workspaceHeightControls = Controls.CreateWorkspaceHeightControls(manualCanvasCard, function()
        Offhand:ApplyFullLayout()
        Options:RefreshPanel()
    end)
    configFrame.workspaceHeightControls:SetPoint("BOTTOMLEFT", manualCanvasCard, "BOTTOMLEFT", 14, 10)


    local card1_2 = CreateCard(tab1, L["CARD_VIEWPORT_AR"], 120,
        L["AR_FILL_TIP_DESC"], L["SLIDER_SEAM_WIDTH_TIP_DESC"])

    local r169 = CreateNativeRadioButton(card1_2, L["AR_16_9"],
        function() return (Offhand.db and Offhand.db.aspectRatioMode == "16_9") end,
        function() Offhand.db.aspectRatioMode = "16_9" end,
        L["AR_16_9_TIP_TITLE"], L["AR_16_9_TIP_DESC"]
    )
    r169:SetPoint("TOPLEFT", 12, -26)

    local r219 = CreateNativeRadioButton(card1_2, "21:9 Ultrawide",
        function() return (Offhand.db and Offhand.db.aspectRatioMode == "21_9") end,
        function() Offhand.db.aspectRatioMode = "21_9" end,
        L["AR_21_9_TIP_TITLE"], L["AR_21_9_TIP_DESC"]
    )
    r219:SetPoint("TOPLEFT", 200, -26)

    local rFill = CreateNativeRadioButton(card1_2, L["AR_FILL"],
        function() return (Offhand.db and Offhand.db.aspectRatioMode == "FILL") end,
        function() Offhand.ManualCanvas:UseFullHeight() end,
        L["AR_FILL_TIP_TITLE"], L["AR_FILL_TIP_DESC"]
    )
    rFill:SetPoint("TOPLEFT", 380, -26)

    local seamSlider = CreateNativeSlider(card1_2, L["SLIDER_SEAM_WIDTH"], 0.10, 0.90, 0.001,
        function() return (Offhand.db and Offhand.db.deckWidthRatio) or 0.36 end,
        function(val)
            Offhand.db.deckWidthRatio = val
            Options:ShowSeamGuide(val)
            laserCheck:SetChecked(true)
        end,
        "%.1f%%",
        L["SLIDER_SEAM_WIDTH_TIP_TITLE"], L["SLIDER_SEAM_WIDTH_TIP_DESC"]
    )
    seamSlider:SetPoint("TOPLEFT", 12, -74)
    seamSlider:SetWidth(350)

    local p36Btn = CreateFrame("Button", nil, card1_2, "UIPanelButtonTemplate")
    p36Btn:SetSize(66, 22)
    p36Btn:SetPoint("LEFT", seamSlider, "RIGHT", 16, -6)
    p36Btn:SetText("36%")
    p36Btn:SetScript("OnClick", function() seamSlider:SetValue(0.36) end)
    if Offhand.SetTooltip then Offhand:SetTooltip(p36Btn, L["WIZARD_PRESET_SEAM_36_TIP_TITLE"], L["WIZARD_PRESET_SEAM_36_TIP_DESC"]) end

    local p50Btn = CreateFrame("Button", nil, card1_2, "UIPanelButtonTemplate")
    p50Btn:SetSize(66, 22)
    p50Btn:SetPoint("LEFT", p36Btn, "RIGHT", 6, 0)
    p50Btn:SetText("50%")
    p50Btn:SetScript("OnClick", function() seamSlider:SetValue(0.50) end)
    if Offhand.SetTooltip then Offhand:SetTooltip(p50Btn, L["WIZARD_PRESET_SEAM_50_TIP_TITLE"], L["WIZARD_PRESET_SEAM_50_TIP_DESC"]) end

    local p55Btn = CreateFrame("Button", nil, card1_2, "UIPanelButtonTemplate")
    p55Btn:SetSize(66, 22)
    p55Btn:SetPoint("LEFT", p50Btn, "RIGHT", 6, 0)
    p55Btn:SetText("55%")
    p55Btn:SetScript("OnClick", function() seamSlider:SetValue(0.55) end)
    if Offhand.SetTooltip then Offhand:SetTooltip(p55Btn, L["WIZARD_PRESET_SEAM_55_TIP_TITLE"], L["WIZARD_PRESET_SEAM_55_TIP_DESC"]) end

    if Offhand.WorkspaceVisuals then Offhand.WorkspaceVisuals:Example(card1_2, "seam") end

    local motionCard = CreateCard(tab1, L["CARD_MOTION_CLARITY"], 88,
        L["MOTION_CLARITY_DESC"])

    local motionDesc = motionCard:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    motionDesc:SetPoint("TOPLEFT", 14, -30)
    motionDesc:SetPoint("TOPRIGHT", -14, -30)
    motionDesc:SetJustifyH("LEFT")
    motionDesc:SetText(L["MOTION_CLARITY_DESC"])

    local motionCheck = CreateNativeCheckbox(motionCard, L["CHECK_ANTI_SHIMMER"],
        function()
            return Offhand.IsAntiShimmerEnabled and Offhand:IsAntiShimmerEnabled() or false
        end,
        function(val)
            if Offhand.SetAntiShimmer then
                Offhand:SetAntiShimmer(val)
            elseif Offhand.db then
                Offhand.db.antiShimmer = val
            end
        end,
        L["CHECK_ANTI_SHIMMER_TIP_TITLE"], L["CHECK_ANTI_SHIMMER_TIP_DESC"])
    motionCheck:SetPoint("TOPLEFT", 12, -54)
    motionCheck.Text:SetWidth(500)

    local card1_3 = CreateCard(tab1, L["CARD_SCALE_ALIGNMENT"], 156,
        L["GLOBAL_SCALE_HELP"], L["WIZARD_UI_SCALE_INSTRUCTION"])

    local bottomControl = Options:CreateBottomControl(card1_3)
    configFrame.bottomControl = bottomControl
    bottomControl:SetPoint("TOPLEFT", 12, -26)
    card1_3:SetHeight(math.max(156, 26 + bottomControl:GetHeight() + 12))

    local hudSlider = CreateNativeSlider(card1_3, L["SLIDER_HUD_SCALE"], 0.25, 1.25, 0.01,
        Controls.GetHUDScale, Controls.SetHUDScale,
        "%.0f%%",
        L["SLIDER_HUD_SCALE_TIP_TITLE"], L["SLIDER_HUD_SCALE_TIP_DESC"]
    )
    hudSlider:SetPoint("TOPLEFT", 336, -46)
    hudSlider:SetWidth(200)
    hudSlider:LayoutCompact()

    local p56Btn = CreateFrame("Button", nil, card1_3, "UIPanelButtonTemplate")
    p56Btn:SetSize(56, 22)
    p56Btn:SetPoint("TOPLEFT", 336, -82)
    p56Btn:SetText("56%")
    p56Btn:SetScript("OnClick", function() hudSlider:SetValueDirect(0.56) end)
    if Offhand.SetTooltip then Offhand:SetTooltip(p56Btn, L["WIZARD_PRESET_SCALE_56_TIP_TITLE"], L["WIZARD_PRESET_SCALE_56_TIP_DESC"]) end

    local p65Btn = CreateFrame("Button", nil, card1_3, "UIPanelButtonTemplate")
    p65Btn:SetSize(56, 22)
    p65Btn:SetPoint("LEFT", p56Btn, "RIGHT", 5, 0)
    p65Btn:SetText("65%")
    p65Btn:SetScript("OnClick", function() hudSlider:SetValueDirect(0.65) end)
    if Offhand.SetTooltip then Offhand:SetTooltip(p65Btn, L["WIZARD_PRESET_SCALE_65_TIP_TITLE"], L["WIZARD_PRESET_SCALE_65_TIP_DESC"]) end

    local p70Btn = CreateFrame("Button", nil, card1_3, "UIPanelButtonTemplate")
    p70Btn:SetSize(56, 22)
    p70Btn:SetPoint("LEFT", p65Btn, "RIGHT", 5, 0)
    p70Btn:SetText("70%")
    p70Btn:SetScript("OnClick", function() hudSlider:SetValueDirect(0.70) end)
    if Offhand.SetTooltip then Offhand:SetTooltip(p70Btn, L["WIZARD_PRESET_SCALE_70_TIP_TITLE"], L["WIZARD_PRESET_SCALE_70_TIP_DESC"]) end

    local p85Btn = CreateFrame("Button", nil, card1_3, "UIPanelButtonTemplate")
    p85Btn:SetSize(56, 22)
    p85Btn:SetPoint("LEFT", p70Btn, "RIGHT", 5, 0)
    p85Btn:SetText("85%")
    p85Btn:SetScript("OnClick", function() hudSlider:SetValueDirect(0.85) end)
    if Offhand.SetTooltip then Offhand:SetTooltip(p85Btn, L["WIZARD_PRESET_SCALE_85_TIP_TITLE"], L["WIZARD_PRESET_SCALE_85_TIP_DESC"]) end

    local p100Btn = CreateFrame("Button", nil, card1_3, "UIPanelButtonTemplate")
    p100Btn:SetSize(56, 22)
    p100Btn:SetPoint("LEFT", p85Btn, "RIGHT", 5, 0)
    p100Btn:SetText("100%")
    p100Btn:SetScript("OnClick", function() hudSlider:SetValueDirect(1.00) end)
    if Offhand.SetTooltip then Offhand:SetTooltip(p100Btn, L["WIZARD_PRESET_SCALE_100_TIP_TITLE"], L["WIZARD_PRESET_SCALE_100_TIP_DESC"]) end

    local nativeScale = Offhand.Viewport and Offhand.Viewport.CanUseNativeHUDScale and Offhand.Viewport:CanUseNativeHUDScale()
    if nativeScale then
        hudSlider.SetValueDirect = Controls.SelectHUDScale
        for _, button in ipairs({p56Btn, p65Btn, p70Btn, p85Btn, p100Btn}) do button:SetWidth(46) end
        local reset = CreateFrame("Button", nil, card1_3, "UIPanelButtonTemplate")
        reset:SetSize(50, 22)
        reset:SetPoint("LEFT", p100Btn, "RIGHT", 5, 0)
        reset:SetText("WoW")
        Controls.BindNativeHUDScaleReset(reset, function() hudSlider:UpdateText() end)
    end

    local hudNote = card1_3:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hudNote:SetPoint("TOPLEFT", 336, -112)
    hudNote:SetPoint("TOPRIGHT", -12, -112)
    hudNote:SetJustifyH("LEFT")
    hudNote:SetText((nativeScale and L["HUD_SCALE_RECOVERY_HELP"] or L["GLOBAL_SCALE_HELP"]) .. "\n" .. L["SCALE_CROSS_LINK_HINT"])

    if Offhand.WorkspaceVisuals then
        card1_3:SetHeight(math.max(card1_3:GetHeight(), 120 + hudNote:GetStringHeight()))
        Offhand.WorkspaceVisuals:Example(card1_3, "scale", nil, 336)
    end

    local card1_4 = CreateCard(hudTab, L["CARD_WORLD_TEXT"], 174,
        L["WORLD_TEXT_COMPENSATION_TIP_DESC"], L["SPEECH_BUBBLE_COMPENSATION_TIP_DESC"])
    -- Players search for damage numbers and crits, which only appear in the help.
    card1_4.searchTerms = L["WORLD_TEXT_COMPENSATION_TIP_DESC"] .. " " .. L["WORLD_TEXT_PREVIEW"]
    AddWorldTextPreview(card1_4, RestackTab)

    local worldTextCheck = CreateNativeCheckbox(card1_4, L["WORLD_TEXT_COMPENSATION"],
        function() return Offhand.db and Offhand.db.worldTextCompensation ~= false end,
        function(val)
            Offhand.db.worldTextCompensation = val
            card1_4:RefreshWorldTextPreview()
        end,
        L["WORLD_TEXT_COMPENSATION_TIP_TITLE"], L["WORLD_TEXT_COMPENSATION_TIP_DESC"])
    worldTextCheck:SetPoint("TOPLEFT", 12, -28)
    worldTextCheck.Text:SetWidth(290)

    local worldTextSlider = CreateNativeSlider(card1_4, L["WORLD_TEXT_SCALE"], 0.25, 1.50, 0.01,
        function() return (Offhand.db and Offhand.db.worldTextScale) or 1 end,
        function(val)
            Offhand.db.worldTextScale = val
            card1_4:RefreshWorldTextPreview()
        end,
        "%.0f%%", L["WORLD_TEXT_SCALE_TIP_TITLE"], L["WORLD_TEXT_SCALE_TIP_DESC"])
    worldTextSlider:SetPoint("TOPLEFT", 336, -66)
    worldTextSlider:SetWidth(200)
    worldTextSlider:LayoutCompact()

    local speechBubbleCheck = CreateNativeCheckbox(card1_4, L["SPEECH_BUBBLE_COMPENSATION"],
        function() return Offhand.db and Offhand.db.speechBubbleCompensation ~= false end,
        function(val) Offhand.db.speechBubbleCompensation = val end,
        L["SPEECH_BUBBLE_COMPENSATION_TIP_TITLE"], L["SPEECH_BUBBLE_COMPENSATION_TIP_DESC"])
    speechBubbleCheck:SetPoint("BOTTOMLEFT", 12, 36)
    speechBubbleCheck.Text:SetWidth(290)

    local speechBubbleSlider = CreateNativeSlider(card1_4, L["SPEECH_BUBBLE_SCALE"], 0.50, 1.50, 0.01,
        function() return (Offhand.db and Offhand.db.speechBubbleScale) or 1 end,
        function(val) Offhand.db.speechBubbleScale = val end,
        "%.0f%%", L["SPEECH_BUBBLE_SCALE_TIP_TITLE"], L["SPEECH_BUBBLE_SCALE_TIP_DESC"])
    speechBubbleSlider:SetPoint("BOTTOMLEFT", 336, 20)
    speechBubbleSlider:SetWidth(200)
    speechBubbleSlider:LayoutCompact()

    local groupLootCard = CreateCard(hudTab, L["CARD_GROUP_LOOT"], 126,
        L["GROUP_LOOT_MOVE_DESC"], L["GROUP_LOOT_RESET_TIP_DESC"])

    local groupLootDescription = groupLootCard:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    groupLootDescription:SetPoint("TOPLEFT", 14, -32)
    groupLootDescription:SetWidth(365)
    groupLootDescription:SetJustifyH("LEFT")
    groupLootDescription:SetText(L["GROUP_LOOT_MOVE_DESC"])

    local groupLootMoveButton = CreateFrame("Button", nil, groupLootCard, "UIPanelButtonTemplate")
    groupLootMoveButton:SetSize(128, 24)
    groupLootMoveButton:SetPoint("TOPRIGHT", -150, -38)
    groupLootMoveButton:SetText(L["GROUP_LOOT_MOVE"])
    groupLootMoveButton:SetScript("OnClick", function()
        if not Offhand.HUD or not Offhand.HUD.ToggleGroupLootMover then return end
        local ok, reason = Offhand.HUD:ToggleGroupLootMover()
        if not ok then
            Offhand:Print(L["GROUP_LOOT_MOVE_UNAVAILABLE"], tostring(reason or "unavailable"))
        end
    end)
    if Offhand.SetTooltip then
        Offhand:SetTooltip(groupLootMoveButton,
            L["GROUP_LOOT_MOVE_TIP_TITLE"], L["GROUP_LOOT_MOVE_TIP_DESC"])
    end

    local groupLootResetButton = CreateFrame("Button", nil, groupLootCard, "UIPanelButtonTemplate")
    groupLootResetButton:SetSize(128, 24)
    groupLootResetButton:SetPoint("LEFT", groupLootMoveButton, "RIGHT", 8, 0)
    groupLootResetButton:SetText(L["GROUP_LOOT_RESET"])
    groupLootResetButton:SetScript("OnClick", function()
        if Offhand.HUD and Offhand.HUD.ResetGroupLootPosition then
            local ok, reason = Offhand.HUD:ResetGroupLootPosition()
            if not ok then
                Offhand:Print(L["GROUP_LOOT_MOVE_UNAVAILABLE"], tostring(reason or "unavailable"))
            end
        end
    end)
    if Offhand.SetTooltip then
        Offhand:SetTooltip(groupLootResetButton,
            L["GROUP_LOOT_RESET_TIP_TITLE"], L["GROUP_LOOT_RESET_TIP_DESC"])
    end

    local groupLootDirectionCheck = CreateNativeCheckbox(groupLootCard, L["GROUP_LOOT_STACK_DOWN"],
        function()
            return Offhand.db and Offhand.db.groupLootStackDirection == "DOWN"
        end,
        function(value)
            if Offhand.HUD and Offhand.HUD.SetGroupLootStackDirection then
                Offhand.HUD:SetGroupLootStackDirection(value and "DOWN" or "UP")
            elseif Offhand.db then
                Offhand.db.groupLootStackDirection = value and "DOWN" or "UP"
            end
        end,
        L["GROUP_LOOT_STACK_DOWN_TIP_TITLE"], L["GROUP_LOOT_STACK_DOWN_TIP_DESC"])
    groupLootDirectionCheck:SetPoint("TOPLEFT", 12, -82)
    groupLootDirectionCheck.Text:SetWidth(500)

    local card1_5 = CreateCard(tab1, L["OBS_SETUP"], 110, L["OBS_HELP"])
    
    local obsDesc = card1_5:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    obsDesc:SetPoint("TOPLEFT", 16, -26)
    obsDesc:SetPoint("TOPRIGHT", -16, -26)
    obsDesc:SetJustifyH("LEFT")
    obsDesc:SetText(L["OBS_HELP"])
    
    local obsSource1 = card1_5:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    obsSource1:SetPoint("TOPLEFT", 16, -60)
    obsSource1:SetJustifyH("LEFT")
    
    local obsSource2 = card1_5:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    obsSource2:SetPoint("TOPLEFT", 16, -80)
    obsSource2:SetJustifyH("LEFT")
    
    function Options:UpdateOBSCard()
        local m = Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
        if not m then return end
        
        local pw = m.physicalWidth or 0
        local ph = m.physicalHeight or 0
        local gameCropL = math.floor(m.gamePixelLeft + 0.5)
        local gameCropR = math.floor(pw - (m.gamePixelLeft + m.gamePixelWidth) + 0.5)
        local gameCropT = math.floor(ph - (m.gamePixelBottom + m.gamePixelHeight) + 0.5)
        local gameCropB = math.floor(m.gamePixelBottom + 0.5)
        local workspaceLeft = m.workspacePixelLeft or 0
        local workspaceBottom = m.workspacePixelBottom or 0
        local workspaceWidth = m.workspacePixelWidth or 0
        local workspaceHeight = m.workspacePixelHeight or 0
        local deckCropL = math.floor(workspaceLeft + 0.5)
        local deckCropR = math.floor(pw - (workspaceLeft + workspaceWidth) + 0.5)
        local deckCropT = math.floor(ph - (workspaceBottom + workspaceHeight) + 0.5)
        local deckCropB = math.floor(workspaceBottom + 0.5)

        obsSource1:SetText(string.format(L["OBS_GAME"] .. " — L:%d R:%d T:%d B:%d", gameCropL, gameCropR, gameCropT, gameCropB))
        obsSource2:SetText(string.format(L["OBS_WORKSPACE"] .. " — L:%d R:%d T:%d B:%d", deckCropL, deckCropR, deckCropT, deckCropB))
    end

    -- ========================================================================
    -- TAB 2: WORKSPACE & WORLD MAP
    -- ========================================================================
    local function ResizeMonitorCard(card, height)
        if card.contentHeight == height then return end
        card.contentHeight = height
        card:SetHeight(height)
        local tab = card.settingsTab
        if tab.settingsCards then RestackTab(tab, tab.settingsCards) end
    end

    local card2_1 = CreateCard(tab2, L["MAP_SETTINGS"], Offhand.isForever and 192 or 150,
        function()
            if Offhand.MapScale:GetState().zone then return L.WORKSPACE_ZONES_MAP_HELP end
            return L.MAP_SCALE_TARGET_HELP
        end,
        function()
            if Offhand.MapScale:GetState().zone then return L.WORKSPACE_ZONES_MAP_PLACEMENT end
            return Offhand.isForever and L.MAP_SCALE_HELP_FOREVER or L.MAP_SCALE_HELP
        end)

    local mapScaleSlider = CreateNativeSlider(card2_1, L["MAP_SCALE"], 0.50,
        Offhand.MapScale:GetState().max, 0.01,
        function() return Offhand.MapScale:GetState().value end,
        function(val) Offhand.MapScale:Set(val) end,
        "%.0f%%", L["MAP_SCALE"], L["MAP_SCALE_TARGET_HELP"], true
    )
    -- This action applies through the map owner; a full UI layout can move
    -- unrelated windows and is not needed for a scale preference.
    mapScaleSlider:SetPoint("TOPLEFT", 12, -54)
    mapScaleSlider:SetWidth(270)

    local autoFitBtn = CreateFrame("Button", nil, card2_1, "UIPanelButtonTemplate")
    autoFitBtn:SetSize(140, 22)
    autoFitBtn:SetPoint("LEFT", mapScaleSlider, "RIGHT", 12, -6)
    autoFitBtn:SetText(L["BTN_MAP_AUTOFIT"])
    autoFitBtn:SetScript("OnClick", function()
        Offhand.MapScale:Set("AUTO")
        mapScaleSlider.applyLayout()
    end)
    if Offhand.SetTooltip then Offhand:SetTooltip(autoFitBtn, L["BTN_MAP_AUTOFIT_TIP_TITLE"], L["MAP_SCALE_TARGET_HELP"]) end

    local p100Btn = CreateFrame("Button", nil, card2_1, "UIPanelButtonTemplate")
    p100Btn:SetSize(48, 22)
    p100Btn:SetPoint("LEFT", autoFitBtn, "RIGHT", 5, 0)
    p100Btn:SetText("100%")
    p100Btn:SetScript("OnClick", function() Offhand.MapScale:Set(1.00); mapScaleSlider.applyLayout() end)
    if Offhand.SetTooltip then Offhand:SetTooltip(p100Btn, L["BTN_MAP_100_TIP_TITLE"], L["BTN_MAP_100_TIP_DESC"]) end

    local p150Btn = CreateFrame("Button", nil, card2_1, "UIPanelButtonTemplate")
    p150Btn:SetSize(48, 22)
    p150Btn:SetPoint("LEFT", p100Btn, "RIGHT", 5, 0)
    p150Btn:SetText("150%")
    p150Btn:SetScript("OnClick", function() Offhand.MapScale:Set(1.50); mapScaleSlider.applyLayout() end)
    if Offhand.SetTooltip then Offhand:SetTooltip(p150Btn, L["BTN_MAP_150_TIP_TITLE"], L["BTN_MAP_150_TIP_DESC"]) end

    local p200Btn = CreateFrame("Button", nil, card2_1, "UIPanelButtonTemplate")
    p200Btn:SetSize(48, 22)
    p200Btn:SetPoint("LEFT", p150Btn, "RIGHT", 5, 0)
    p200Btn:SetText("200%")
    p200Btn:SetScript("OnClick", function() Offhand.MapScale:Set(2.00); mapScaleSlider.applyLayout() end)
    if Offhand.SetTooltip then Offhand:SetTooltip(p200Btn, L["BTN_MAP_200_TIP_TITLE"], L["BTN_MAP_200_TIP_DESC"]) end

    local p250Btn = CreateFrame("Button", nil, card2_1, "UIPanelButtonTemplate")
    p250Btn:SetSize(48, 22)
    p250Btn:SetPoint("LEFT", p200Btn, "RIGHT", 5, 0)
    p250Btn:SetText("250%")
    p250Btn:SetScript("OnClick", function() Offhand.MapScale:Set(2.50); mapScaleSlider.applyLayout() end)
    if Offhand.SetTooltip then Offhand:SetTooltip(p250Btn, L["BTN_MAP_250_TIP_TITLE"], L["BTN_MAP_250_TIP_DESC"]) end

    local mapTip = card2_1:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    mapTip:SetPoint("TOPLEFT", 12, -88)
    mapTip:SetWidth(530)
    mapTip:SetWordWrap(true)
    -- Controls bridges add to this card: a scale title suffix and its help
    -- (slot mapScaleTitle, kind suffix), a description prefix (slot
    -- mapDescription, kind prefix), buttons and then checkboxes below the
    -- description (slot map, kinds button and check), each shown while its
    -- owner holds the map and its addon is loaded and enabled for this
    -- character; and a description shown instead of the default one off
    -- Forever while its addon is (slot mapDescription, kind fallback). One
    -- table, because this builder is at Lua's limit of 200 locals.
    local mapExtras = { suffix = {}, prefix = {}, fallback = {}, button = {}, check = {} }
    for _, slot in ipairs({ { "mapScaleTitle", suffix = true }, { "mapDescription", prefix = true, fallback = true },
        { "map", button = true, check = true } }) do
        for _, entry in ipairs(Offhand.Bridges and Offhand.Bridges:GetSettingsContributions(slot[1]) or {}) do
            local kind = entry.kind
            if type(kind) == "string" and slot[kind] and type(entry.text) == "string" and type(entry.addon) == "string"
                and (kind ~= "button" or type(entry.onClick) == "function")
                and (kind ~= "check" or (type(entry.get) == "function" and type(entry.set) == "function")) then
                mapExtras[kind][#mapExtras[kind] + 1] = { entry = entry }
            end
        end
    end
    if Offhand.isForever then
        for _, action in ipairs({{false, "MOVE_WORLD_MAP_MAINHAND"}, {true, "MOVE_WORLD_MAP_OFFHAND"}}) do
            local workspace = action[1]
            mapExtras.button[#mapExtras.button + 1] = {entry = {
                kind = "button", text = L[action[2]], enabled = function() return Offhand.ExpandedMap:CanMoveCompact() end,
                onClick = function() Offhand.ExpandedMap:MoveCompact(workspace) end,
            }}
        end
    end
    function mapExtras.IsShown(entry, owner)
        if entry.addon and not IsIntegrationActive(entry.addon) then return false end
        if type(entry.shown) == "function" and not entry.shown() then return false end
        if entry.owners then return entry.owners[owner or "Blizzard"] == true end
        return owner == entry.owner
    end
    -- The current map owner, read only while an owner control's addon is active.
    function mapExtras.ActiveOwner()
        return Offhand.MapScale:GetState().owner
    end
    local function RefreshMapScaleControls()
        local state = Offhand.MapScale:GetState()
        local titleSuffix, titleHelp = "", nil
        for _, item in ipairs(mapExtras.suffix) do
            if mapExtras.IsShown(item.entry, state.owner) then
                titleSuffix = titleSuffix .. item.entry.text
                titleHelp = titleHelp or item.entry.help
            end
        end
        mapScaleSlider:SetRange(state.min, state.max, state.step)
        mapScaleSlider.title:SetText(state.zone and L.WORKSPACE_ZONES_MAP_SCALE or L["MAP_SCALE"] .. titleSuffix)
        Controls.SetSliderEnabled(mapScaleSlider, state.available)
        Controls.SetChoiceSelected(autoFitBtn, state.available and state.autoFit)
        autoFitBtn:SetEnabled(state.available)
        p100Btn:SetEnabled(state.available and state.max >= 1)
        p150Btn:SetEnabled(state.available and state.max >= 1.5)
        p200Btn:SetEnabled(state.available and state.max >= 2)
        p250Btn:SetEnabled(state.available and state.max >= 2.5)
        local tip = not state.available and L[state.helpKey or "MAP_SCALE_UNAVAILABLE"]
            or (state.zone and L.WORKSPACE_ZONES_MAP_HELP) or titleHelp or L["MAP_SCALE_TARGET_HELP"]
        mapTip:SetText(tip)
        mapTip.contentHeight = Controls.FitCompactParagraph(mapTip, tip, 530)
        mapScaleSlider:UpdateText()
        if card2_1.RefreshIntegration then card2_1.RefreshIntegration(state.owner,state.zone) end
    end
    mapScaleSlider.applyLayout = RefreshMapScaleControls
    card2_1:SetScript("OnShow", RefreshMapScaleControls)
    card2_1:RegisterEvent("PLAYER_REGEN_DISABLED")
    card2_1:RegisterEvent("PLAYER_REGEN_ENABLED")
    card2_1:RegisterEvent("ADDON_LOADED")
    card2_1:SetScript("OnEvent", function() if card2_1:IsShown() then RefreshMapScaleControls() end end)
    Offhand.MapScale:ObserveMapChanges(card2_1, RefreshMapScaleControls)

    function Options:OpenMapSettings()
        if not configFrame:IsShown() then self:Open() end
        SwitchTab(2)
        local _, _, _, _, y = card2_1:GetPoint(1)
        Controls.SetScrollOffset(optionsScrollFrame, -(y or 0))
        RefreshMapScaleControls()
    end

    local mapMoveCheck
    if not Offhand.isForever then
        mapMoveCheck = CreateNativeCheckbox(card2_1, L["MAP_KEEP_OPEN"],
            function() return Offhand.db and Offhand.db.preventMapCloseOnMove end,
            function(val)
                Offhand.db.preventMapCloseOnMove = val
                if Offhand.Canvas and Offhand.Canvas.UpdateMapMovementBehavior then
                    Offhand.Canvas:UpdateMapMovementBehavior()
                end
            end,
            L["MAP_KEEP_OPEN"], L["MAP_KEEP_OPEN_DESC"]
        )
        mapMoveCheck:SetPoint("TOPLEFT", 10, -112)
    end

    do
        local mapDesc = card2_1:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        mapDesc:SetJustifyH("LEFT")
        mapDesc:SetWidth(530)
        mapDesc:SetWordWrap(true)
        for _, item in ipairs(mapExtras.button) do
            local entry = item.entry
            item.button = CreateFrame("Button", nil, card2_1, "UIPanelButtonTemplate")
            item.button:SetHeight(24)
            item.button:SetText(entry.text)
            item.button:SetScript("OnClick", function()
                if mapExtras.IsShown(entry, mapExtras.ActiveOwner()) and (not entry.enabled or entry.enabled()) then
                    entry.onClick()
                    RefreshMapScaleControls()
                end
            end)
        end
        if Offhand.SetTooltip then
            for _, item in ipairs(mapExtras.button) do
                if type(item.entry.tooltip) == "string" then
                    Offhand:SetTooltip(item.button, item.entry.text, item.entry.tooltip)
                end
            end
        end
        for _, item in ipairs(mapExtras.check) do
            local entry = item.entry
            item.check = CreateNativeCheckbox(card2_1, entry.text, entry.get, entry.set, entry.text, entry.tooltip)
        end
        local zoneMapButton
        local function ZoneMapChoices()
            local choices = {{value = false, label = L["ZONEMAP_NATIVE"]},
                {value = true, label = L["ZONEMAP_DEFAULT"]},
                {value = "@mainhand", label = L["WORKSPACE_ROUTE_MAINHAND"]}}
            local metrics = Offhand.Viewport:GetMetrics()
            local regions = metrics and metrics.workspaceRegions
            local value = Offhand.db and Offhand.db.zoneMapDestination or false
            if regions then
                for i, region in ipairs(regions) do
                    if region.id ~= metrics.primaryWorkspaceRegion or region.id == value then
                        choices[#choices + 1] = {value = region.id, label = string.format(L["WORKSPACE_REGION_NUMBER"], i)}
                    end
                end
            end
            for i, choice in ipairs(choices) do
                if choice.value == value then return choices, i, choice.label end
            end
            return choices, 0, string.format(L["WORKSPACE_MISSING_REGION"], tostring(value))
        end
        if Offhand.ZoneMap then
            zoneMapButton = CreateFrame("Button", nil, card2_1, "UIPanelButtonTemplate")
            zoneMapButton:SetSize(510, 24)
            zoneMapButton:SetScript("OnClick", function()
                if not Offhand.db or (InCombatLockdown and InCombatLockdown()) then return end
                local choices, index = ZoneMapChoices()
                local nextChoice = choices[index % #choices + 1]
                Offhand.db.zoneMapDestination = nextChoice.value or nil
                zoneMapButton:SetText(string.format(L["ZONEMAP_DESTINATION"], nextChoice.label))
                local status = Offhand.ZoneMap:Refresh(true)
                if status then Offhand:Print(L[status]) end
            end)
            Offhand:SetTooltip(zoneMapButton, L["ZONEMAP_TITLE"], L["ZONEMAP_HELP"])
        end
        local keepOpenChecks = {}
        if Offhand.WorkspaceToggleKeys and Offhand.WorkspaceToggleKeys:Available() then
            local function AddKeepOpenCheck(key, label)
                local check = CreateNativeCheckbox(card2_1, L[label],
                    function() return Offhand.db and Offhand.db[key] == true end,
                    function(value)
                        Offhand.db[key] = value == true
                        if Offhand.WorkspaceToggleKeys and Offhand.WorkspaceToggleKeys.Refresh then
                            Offhand.WorkspaceToggleKeys:Refresh()
                        end
                    end)
                keepOpenChecks[#keepOpenChecks + 1] = {check = check, key = key}
            end
            AddKeepOpenCheck("keepMapToggleOpen", "KEEP_MAP_TOGGLE_OPEN")
            AddKeepOpenCheck("keepBagToggleOpen", "KEEP_BAG_TOGGLE_OPEN")
        end
        -- owner: the World Map's external owner, or nil.
        local zoneSettings = CreateFrame("Button",nil,card2_1,"UIPanelButtonTemplate")
        zoneSettings:SetHeight(22)
        zoneSettings:SetText(L.WORKSPACE_ZONES_EDIT_ON_SCREEN)
        zoneSettings:SetScript("OnClick",function()
            if Options.OpenZoneEditor then Options:OpenZoneEditor() end
        end)
        function card2_1.RefreshIntegration(owner,zoned)
            local descriptionTop = math.max(112, 94 + (mapTip.contentHeight or 0))
            if mapMoveCheck then
                mapMoveCheck:SetPoint("TOPLEFT", 10, -descriptionTop)
                descriptionTop = descriptionTop + 22
            end
            mapDesc:SetPoint("TOPLEFT", mapMoveCheck and 32 or 12, -descriptionTop)
            local fadeHelp
            if Offhand.isForever then
                local fadeAddon = Offhand.CanvasCompatibility.GetWorldMapFadeAddon()
                local mapAdapter = Offhand.CanvasForeverMap
                -- The fade addon's map.fade entry names its help (helpKey).
                local fadeFacts = fadeAddon and Offhand.Bridges and Offhand.Bridges:GetRoleEntry("map.fade", fadeAddon)
                if mapAdapter and mapAdapter.SupportsAddonMovementFade(fadeAddon, WorldMapFrame) then
                    fadeHelp = "MAP_MOVEMENT_FOREVER"
                elseif fadeFacts and type(fadeFacts.helpKey) == "string" then fadeHelp = fadeFacts.helpKey
                else fadeHelp = "MAP_MOVEMENT_FOREVER" end
            end
            local description
            if fadeHelp then
                description = L[fadeHelp]
            else
                for _, item in ipairs(mapExtras.fallback) do
                    if IsIntegrationActive(item.entry.addon) then
                        description = item.entry.text
                        break
                    end
                end
                description = description or L["MAP_KEEP_OPEN_DESC"]
            end
            for _, item in ipairs(mapExtras.prefix) do
                if mapExtras.IsShown(item.entry, owner) then
                    description = item.entry.text .. " " .. description
                end
            end
            if zoned then description = L.WORKSPACE_ZONES_MAP_PLACEMENT end
            mapDesc:SetText(description)
            local top = descriptionTop + 12 + Controls.FitCompactParagraph(mapDesc, description, 530)
            -- Each button takes its entry's height (default 30) below the
            -- previous one; the card grows to the last shown button.
            local offset, used = 0, 0
            SetShown(zoneSettings,zoned == true)
            if zoned then
                zoneSettings:SetPoint("TOPLEFT",12,-top)
                zoneSettings:SetPoint("TOPRIGHT",-12,-top)
                zoneSettings:SetEnabled(not InCombatLockdown())
                offset, used = 30, 30
            end
            for _, item in ipairs(mapExtras.button) do
                local shown = not zoned and mapExtras.IsShown(item.entry, owner)
                SetShown(item.button, shown)
                if shown then
                    item.button:SetEnabled(not item.entry.enabled or item.entry.enabled())
                    item.button:SetPoint("TOPLEFT", 12, -top - offset)
                    item.button:SetPoint("TOPRIGHT", -12, -top - offset)
                    offset = offset + (item.entry.height or 30)
                    used = offset
                end
            end
            top = top + used
            -- Each check below the buttons, while its entry's shown() also
            -- holds (when given).
            for _, item in ipairs(mapExtras.check) do
                local entry = item.entry
                local shown = mapExtras.IsShown(entry, owner)
                SetShown(item.check, shown)
                if shown then
                    item.check:SetPoint("TOPLEFT", 10, -top)
                    item.check:SetChecked(entry.get() == true)
                    top = top + math.max(28, Controls.MeasureWrappedText(
                        item.check.Text, item.check.Text:GetText(), 530) + 10)
                end
            end
            for _, entry in ipairs(keepOpenChecks) do
                entry.check:SetPoint("TOPLEFT", 10, -top)
                entry.check:SetChecked(Offhand.db and Offhand.db[entry.key] == true)
                top = top + math.max(28, Controls.MeasureWrappedText(entry.check.Text, entry.check.Text:GetText(), 530) + 10)
            end
            if zoneMapButton then
                local _, _, label = ZoneMapChoices()
                zoneMapButton:SetText(string.format(L["ZONEMAP_DESTINATION"], label))
                zoneMapButton:SetEnabled(Offhand.db ~= nil and not (InCombatLockdown and InCombatLockdown()))
                zoneMapButton:SetPoint("TOPLEFT", 12, -top)
                top = top + 36
            end
            ResizeMonitorCard(card2_1, top)
        end
        card2_1.RefreshIntegration(mapExtras.ActiveOwner())
    end

    local card2_2 = CreateCard(tab2, L["CARD_PERSISTENCE"], 374,
        L["CHECK_ALLOW_DRAG_TIP_DESC"], Offhand.isForever and L["CHECK_ESC_PERSIST_TIP_DESC_FOREVER"] or L["CHECK_ESC_PERSIST_TIP_DESC"])
    -- Checkboxes bridges add to the Pop-ups & alerts card, below the redirect
    -- option. Each is shown only while its addon is loaded and enabled for
    -- this character, and that addon's ADDON_LOADED refreshes the card. One
    -- table, because this builder is at Lua's limit of 200 locals.
    local alertsExtras = { items = {}, addons = {} }
    for _, entry in ipairs(Offhand.Bridges and Offhand.Bridges:GetSettingsContributions("alerts") or {}) do
        if entry.kind == "check" and type(entry.get) == "function" and type(entry.set) == "function" then
            alertsExtras.items[#alertsExtras.items + 1] = { entry = entry }
            if type(entry.addon) == "string" then alertsExtras.addons[entry.addon] = true end
        end
    end
    function alertsExtras.IsShown(entry)
        return entry.addon == nil or IsIntegrationActive(entry.addon)
    end
    local alertsCard = CreateCard(hudTab, L["CARD_POPUPS_ALERTS"], 92, L["SETTINGS_HELP_POPUPS"], function()
        local help = {}
        for _, item in ipairs(alertsExtras.items) do
            if type(item.entry.help) == "string" and alertsExtras.IsShown(item.entry) then
                help[#help + 1] = item.entry.help
            end
        end
        if #help > 0 then return table.concat(help, "\n\n") end
    end)
    alertsCard.title:SetJustifyH("LEFT")
    local controllerCard
    local supportsMainhandLayout = (Offhand.GetHUDLayoutProvider and Offhand.GetHUDLayoutProvider())
        or (type(Offhand.HasBlizzardEditMode) == "function" and Offhand:HasBlizzardEditMode())
    -- Forever has two layout-status rows plus wrapped Edit Mode guidance.
    -- Keep the preview checkbox below that text instead of sharing its line.
    local recoveryHeight = Offhand.isForever and 374 or (supportsMainhandLayout and 302 or 152)
    -- The HUD transfer provider (an addon suite whose layout Offhand can
    -- import); the load and enable state of its addon show its controls.
    local transfer = Offhand.HUDTransfer
    local recoveryCard = CreateCard(tab5, L["CARD_RECOVERY"], recoveryHeight,
        L["RECOVERY_MISSING_LABEL"], L["GATHER_MAINHAND_UI_DESC"])
    local advancedCard
    local advancedCheck
    local foreverLayoutStatus
    local mainhandLayoutStatus
    local createLayout
    local gamepadDragHandlesCheck
    local gamepadFocusBindingStatus

    local function CreateRecoveryCaption(text, leftColumn, top)
        local caption = recoveryCard:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        if leftColumn then
            caption:SetPoint("TOPLEFT", recoveryCard, "TOPLEFT", 14, top)
            caption:SetPoint("TOPRIGHT", recoveryCard, "TOP", -8, top)
        else
            caption:SetPoint("TOPLEFT", recoveryCard, "TOP", 8, top)
            caption:SetPoint("TOPRIGHT", recoveryCard, "TOPRIGHT", -14, top)
        end
        caption:SetJustifyH("LEFT")
        caption:SetWordWrap(true)
        caption:SetText(text)
        return caption
    end

    if Offhand.isForever and SHOW_FOREVER_PROFESSIONS_COMPATIBILITY_UI then
        advancedCard = CreateCard(tab5, L["CARD_ADVANCED_COMPAT"], 52, L["FOREVER_PROF_MOVE_DESC"])
        local expanded = false
        local advancedControls = {}

        local disclosure = CreateFrame("Button", nil, advancedCard, "UIPanelButtonTemplate")
        disclosure:SetSize(172, 22)
        disclosure:SetPoint("TOPRIGHT", advancedCard, "TOPRIGHT", -10, -7)
        disclosure:SetText(L["ADVANCED_SHOW"])

        local warning = advancedCard:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        warning:SetPoint("TOPLEFT", advancedCard, "TOPLEFT", 14, -38)
        warning:SetPoint("TOPRIGHT", advancedCard, "TOPRIGHT", -14, -38)
        warning:SetJustifyH("LEFT")
        warning:SetWordWrap(true)
        warning:SetText("|cffffaa00" .. L["FOREVER_PROF_MOVE_DESC"] .. "|r")
        advancedControls[#advancedControls + 1] = warning

        advancedCheck = CreateNativeCheckbox(advancedCard, L["FOREVER_PROF_MOVE"],
            function()
                return Offhand.IsExperimentalForeverProfessionsMovementEnabled
                    and Offhand:IsExperimentalForeverProfessionsMovementEnabled() or false
            end,
            function(enabled)
                if not enabled then
                    if Offhand.SetExperimentalForeverProfessionsMovement then
                        Offhand:SetExperimentalForeverProfessionsMovement(false)
                    end
                    return
                end

                -- The native checkbox reflects committed consent only. Keep it
                -- off while the warning dialog is awaiting a decision.
                advancedCheck:SetChecked(false)
                Offhand:ShowPopup("OFFHAND_ENABLE_FOREVER_PROFESSIONS_MOVEMENT", nil, nil, function()
                    if Offhand.SetExperimentalForeverProfessionsMovement then
                        Offhand:SetExperimentalForeverProfessionsMovement(true)
                    end
                    advancedCheck:SetChecked(Offhand.IsExperimentalForeverProfessionsMovementEnabled
                        and Offhand:IsExperimentalForeverProfessionsMovementEnabled() or false)
                end)
            end,
            L["FOREVER_PROF_MOVE"], L["FOREVER_PROF_MOVE_DESC"]
        )
        advancedCheck:SetPoint("TOPLEFT", advancedCard, "TOPLEFT", 12, -102)
        advancedControls[#advancedControls + 1] = advancedCheck

        local forgetButton = CreateFrame("Button", nil, advancedCard, "UIPanelButtonTemplate")
        forgetButton:SetSize(220, 24)
        forgetButton:SetPoint("TOPLEFT", advancedCard, "TOPLEFT", 14, -138)
        forgetButton:SetText(L["FOREVER_PROF_FORGET"])
        forgetButton:SetScript("OnClick", function()
            if Offhand.Canvas and Offhand.Canvas.RelinquishForeverProfessionsPanels then
                Offhand.Canvas:RelinquishForeverProfessionsPanels()
            end
            Offhand:Print(L["FOREVER_PROF_FORGOT"])
        end)
        advancedControls[#advancedControls + 1] = forgetButton

        local function SetAdvancedExpanded(value)
            expanded = value == true
            advancedCard:SetHeight(expanded and 176 or 52)
            disclosure:SetText(expanded and L["ADVANCED_HIDE"] or L["ADVANCED_SHOW"])
            for _, control in ipairs(advancedControls) do SetShown(control, expanded) end
            if tab5.settingsCards then RestackTab(tab5, tab5.settingsCards) end
        end
        disclosure:SetScript("OnClick", function() SetAdvancedExpanded(not expanded) end)
        SetAdvancedExpanded(false)
    end

    local gatherBtn = CreateFrame("Button", nil, recoveryCard, "UIPanelButtonTemplate")
    gatherBtn:SetSize(160, 26)
    gatherBtn:SetPoint("TOPLEFT", 12, -30)
    gatherBtn:SetText(L["RECOVERY_MISSING"])
    gatherBtn:SetScript("OnClick", function()
        Options:PreviewMissingUI()
    end)
    CreateRecoveryCaption(L["RECOVERY_MISSING_LABEL"], true, -60)
    if Offhand.SetTooltip then
        Offhand:SetTooltip(gatherBtn, L["RECOVERY_MISSING"], L["RECOVERY_MISSING_CONFIRM"])
    end

    local gatherMainhand = CreateFrame("Button", nil, recoveryCard, "UIPanelButtonTemplate")
    gatherMainhand:SetSize(220, 26)
    gatherMainhand:SetPoint("TOPRIGHT", recoveryCard, "TOPRIGHT", -12, -30)
    gatherMainhand:SetText(L["GATHER_MAINHAND_UI"])
    gatherMainhand:SetScript("OnClick", function()
        Options:ConfirmRecovery("RECOVERY_GATHER_CONFIRM", function()
            local ok, why, moved, skipped = Options:GatherSafeUIToMainhand()
            if ok then
                Offhand:Print(L["GATHER_MAINHAND_RESULT"], moved or 0, skipped or 0)
            else
                Offhand:Print(L[why == "combat" and "GATHER_COMBAT" or "GATHER_MAINHAND_UNAVAILABLE"])
            end
        end)
    end)
    if Offhand.SetTooltip then
        Offhand:SetTooltip(gatherMainhand, L["GATHER_MAINHAND_UI"], L["GATHER_MAINHAND_UI_DESC"])
    end
    CreateRecoveryCaption(L["RECOVERY_GATHER_LABEL"], false, -60)

    if supportsMainhandLayout then
        createLayout = CreateFrame("Button", nil, recoveryCard, "UIPanelButtonTemplate")
        createLayout:SetSize(220, 26)
        createLayout:SetPoint("TOPLEFT", recoveryCard, "TOPLEFT", 12, -104)
        createLayout:SetText(L["MAINHAND_LAYOUT_CREATE"])
        createLayout:SetScript("OnClick", function()
            Options:ConfirmRecovery("RECOVERY_LAYOUT_CONFIRM", function()
                local ok, value, moved, activation = Options:CreateMainhandHUDLayout()
                if ok then
                    Offhand:Print(L["MAINHAND_LAYOUT_CREATED"], tostring(value), moved or 0)
                    if activation == "select" and Offhand.Mainhand.PromptManualLayoutSelection then
                        Offhand.Mainhand:PromptManualLayoutSelection(value)
                    elseif activation ~= "applied" then
                        Offhand.Mainhand:PromptReload()
                    end
                else
                    Offhand:Print(Options:GetMainhandLayoutFailureText(value))
                end
                if Options.RefreshPanel then Options:RefreshPanel() end
            end)
        end)
        if Offhand.SetTooltip then
            Offhand:SetTooltip(createLayout, L["MAINHAND_LAYOUT_CREATE"], L["MAINHAND_LAYOUT_CREATE_DESC"])
        end
        CreateRecoveryCaption(L["RECOVERY_CREATE_LABEL"], true, -134)

        if Offhand.isRetail then
            local recoverExtra = CreateFrame("Button", nil, recoveryCard, "UIPanelButtonTemplate")
            recoverExtra:SetSize(220, 26)
            recoverExtra:SetPoint("TOPRIGHT", recoveryCard, "TOPRIGHT", -12, -104)
            recoverExtra:SetText(L["RECOVERY_EXTRA_ABILITIES"])
            recoverExtra:SetScript("OnClick", function()
                Options:ConfirmRecovery("RECOVERY_EXTRA_CONFIRM", function()
                    local ok, value, moved, activation = Options:CreateMainhandHUDLayout({
                        repairFrameName = "ExtraAbilityContainer",
                    })
                    if ok then
                        Offhand:Print(L["MAINHAND_LAYOUT_CREATED"], tostring(value), moved or 0)
                        if activation == "select" and Offhand.Mainhand.PromptManualLayoutSelection then
                            Offhand.Mainhand:PromptManualLayoutSelection(value)
                        else
                            Offhand.Mainhand:PromptReload()
                        end
                    else
                        Offhand:Print(Options:GetMainhandLayoutFailureText(value))
                    end
                    if Options.RefreshPanel then Options:RefreshPanel() end
                end)
            end)
            if Offhand.SetTooltip then
                Offhand:SetTooltip(recoverExtra, L["RECOVERY_EXTRA_ABILITIES"], L["RECOVERY_EXTRA_ABILITIES_DESC"])
            end
            CreateRecoveryCaption(L["RECOVERY_EXTRA_ABILITIES_LABEL"], false, -134)
        end

        mainhandLayoutStatus = recoveryCard:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        mainhandLayoutStatus:SetPoint("TOPLEFT", recoveryCard, "TOPLEFT", 14, -190)
        mainhandLayoutStatus:SetPoint("TOPRIGHT", recoveryCard, "TOPRIGHT", -14, -190)
        mainhandLayoutStatus:SetJustifyH("LEFT")
    end

    if Offhand.isForever then
        foreverLayoutStatus = recoveryCard:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        foreverLayoutStatus:SetPoint("TOPLEFT", recoveryCard, "TOPLEFT", 14, -214)
        foreverLayoutStatus:SetPoint("TOPRIGHT", recoveryCard, "TOPRIGHT", -14, -214)
        foreverLayoutStatus:SetJustifyH("LEFT")

        local useCurrentLayout = CreateFrame("Button", nil, recoveryCard, "UIPanelButtonTemplate")
        useCurrentLayout:SetSize(220, 26)
        useCurrentLayout:SetPoint("TOPRIGHT", recoveryCard, "TOPRIGHT", -12, -104)
        useCurrentLayout:SetText(L["FOREVER_EDIT_MODE_USE_CURRENT"])
        useCurrentLayout:SetScript("OnClick", function()
            local ok, value = Offhand.HUD and Offhand.HUD.UseCurrentForeverEditModeLayout
                and Offhand.HUD:UseCurrentForeverEditModeLayout()
            if ok then
                Offhand:Print(L["FOREVER_EDIT_MODE_LAYOUT_SAVED"], tostring(value))
            else
                Offhand:Print(L["FOREVER_EDIT_MODE_LAYOUT_FAILED"])
            end
            if Options.RefreshPanel then Options:RefreshPanel() end
        end)
        if Offhand.SetTooltip then
            Offhand:SetTooltip(useCurrentLayout, L["FOREVER_EDIT_MODE_USE_CURRENT"],
                L["FOREVER_EDIT_MODE_USE_CURRENT_DESC"])
        end
        CreateRecoveryCaption(L["RECOVERY_DESIGNATE_LABEL"], false, -134)

        local layoutHelp = recoveryCard:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        layoutHelp:SetPoint("TOPLEFT", recoveryCard, "TOPLEFT", 14, -238)
        layoutHelp:SetPoint("TOPRIGHT", recoveryCard, "TOPRIGHT", -14, -238)
        layoutHelp:SetJustifyH("LEFT")
        layoutHelp:SetWordWrap(true)
        layoutHelp:SetText(L["FOREVER_EDIT_MODE_USE_CURRENT_DESC"])
    end

    local proTipDesc = card2_2:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    proTipDesc:SetPoint("TOPLEFT", 10, -26)
    proTipDesc:SetPoint("TOPRIGHT", -10, -26)
    proTipDesc:SetJustifyH("LEFT")
    proTipDesc:SetText(L["CHECK_ALLOW_DRAG_TIP_DESC"])

    local panelCheck = CreateNativeCheckbox(card2_2, L["PANELS_INDEPENDENT"],
        function() return Offhand.db and Offhand.db.independentWorkspacePanels end,
        function(val) Offhand.db.independentWorkspacePanels = val end,
        L["PANELS_INDEPENDENT"], L["PANELS_INDEPENDENT_DESC"]
    )
    panelCheck:SetPoint("TOPLEFT", 10, -66)

    local panelDesc = card2_2:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panelDesc:SetPoint("TOPLEFT", 32, -88)
    panelDesc:SetText(L["PANELS_INDEPENDENT_DESC"])
    panelDesc:SetJustifyH("LEFT")
    panelDesc:SetWidth(530)
    panelDesc:SetWordWrap(true)

    local escapePersistenceDesc = Offhand.isForever
        and L["CHECK_ESC_PERSIST_TIP_DESC_FOREVER"] or L["CHECK_ESC_PERSIST_TIP_DESC"]
    if Offhand.isRetail then
        escapePersistenceDesc = L["CHECK_ESC_PERSIST_LIMITED_DESC"]
    end
    local escapeCheck = CreateNativeCheckbox(card2_2, L["CHECK_ESC_PERSIST"],
        function() return Offhand.db and Offhand.db.persistentWorkspacePanels ~= false end,
        function(val)
            Offhand.db.persistentWorkspacePanels = val
            if Offhand.Canvas and Offhand.Canvas.UpdatePersistenceBehavior then
                Offhand.Canvas:UpdatePersistenceBehavior()
            end
        end,
        L["CHECK_ESC_PERSIST_TIP_TITLE"], escapePersistenceDesc
    )
    escapeCheck:SetPoint("TOPLEFT", 10, -110)

    local escapeDesc = card2_2:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    escapeDesc:SetPoint("TOPLEFT", 32, -132)
    escapeDesc:SetText(escapePersistenceDesc)
    escapeDesc:SetJustifyH("LEFT")
    escapeDesc:SetWidth(530)
    escapeDesc:SetWordWrap(true)

    local reloadCheck = CreateNativeCheckbox(card2_2, L["RELOAD_PERSIST"],
        function() return Offhand.db and Offhand.db.restoreWorkspaceOnReload ~= false end,
        function(val) Offhand.db.restoreWorkspaceOnReload = val end,
        L["RELOAD_PERSIST"], L["RELOAD_PERSIST_DESC"]
    )
    reloadCheck:SetPoint("TOPLEFT", 10, -164)

    local seamCheck = CreateNativeCheckbox(alertsCard, L["REDIRECT_POPUPS"],
        function() return Offhand.db and Offhand.db.seamRedirect end,
        function(val) Offhand.db.seamRedirect = val end,
        L["CHECK_SEAM_REDIRECT_TIP_TITLE"], L["CHECK_SEAM_REDIRECT_TIP_DESC"]
    )

    local hideCloseCheck = CreateNativeCheckbox(card2_2, L["HIDE_WORKSPACE_CLOSE_BUTTONS"],
        function() return Offhand.db and Offhand.db.hideWorkspaceCloseButtons == true end,
        function(val)
            if Offhand.WorkspaceChrome and Offhand.WorkspaceChrome.SetEnabled then
                Offhand.WorkspaceChrome:SetEnabled(val)
            elseif Offhand.db then
                Offhand.db.hideWorkspaceCloseButtons = val == true
            end
        end,
        L["HIDE_WORKSPACE_CLOSE_BUTTONS"], L["HIDE_WORKSPACE_CLOSE_BUTTONS_DESC"]
    )
    hideCloseCheck:SetPoint("TOPLEFT", 10, -190)

    local hideCloseDesc = card2_2:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hideCloseDesc:SetPoint("TOPLEFT", 32, -212)
    hideCloseDesc:SetWidth(530)
    hideCloseDesc:SetJustifyH("LEFT")
    hideCloseDesc:SetWordWrap(true)
    hideCloseDesc:SetText(L["HIDE_WORKSPACE_CLOSE_BUTTONS_DESC"])

    local hideMapMaximizeCheck = CreateNativeCheckbox(card2_2, L["HIDE_WORKSPACE_MAP_MAXIMIZE"],
        function() return Offhand.db and Offhand.db.hideWorkspaceMapMaximizeButton == true end,
        function(val)
            if Offhand.WorkspaceChrome and Offhand.WorkspaceChrome.SetMapMaximizeEnabled then
                Offhand.WorkspaceChrome:SetMapMaximizeEnabled(val)
            elseif Offhand.db then
                Offhand.db.hideWorkspaceMapMaximizeButton = val == true
            end
        end,
        L["HIDE_WORKSPACE_MAP_MAXIMIZE"], L["HIDE_WORKSPACE_MAP_MAXIMIZE_DESC"]
    )
    hideMapMaximizeCheck:SetPoint("TOPLEFT", 10, -256)

    local hideMapMaximizeDesc = card2_2:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hideMapMaximizeDesc:SetPoint("TOPLEFT", 32, -278)
    hideMapMaximizeDesc:SetWidth(530)
    hideMapMaximizeDesc:SetJustifyH("LEFT")
    hideMapMaximizeDesc:SetWordWrap(true)
    hideMapMaximizeDesc:SetText(L["HIDE_WORKSPACE_MAP_MAXIMIZE_DESC"])

    if Offhand.isForever then
        controllerCard = CreateCard(hudTab, L["CARD_CONTROLLER_CONTROLS"], 1,
            L["SHOW_GAMEPAD_DRAG_HANDLES_DESC"], L["GAMEPAD_FOCUS_CONTROL_DESC"])
        controllerCard.title:SetJustifyH("LEFT")
        local contentTop = Controls.GetCardContentTop(controllerCard)
        gamepadDragHandlesCheck = CreateNativeCheckbox(controllerCard,
            L["SHOW_GAMEPAD_DRAG_HANDLES"],
            function()
                if Offhand.Mainhand and Offhand.Mainhand.AreForeverGamepadDragHandlesShown then
                    return Offhand.Mainhand:AreForeverGamepadDragHandlesShown()
                end
                return true
            end,
            function(val)
                if Offhand.Mainhand and Offhand.Mainhand.SetForeverGamepadDragHandlesShown then
                    Offhand.Mainhand:SetForeverGamepadDragHandlesShown(val)
                elseif Offhand.db then
                    Offhand.db.showGamepadPanelDragHandles = val == true
                end
            end,
            L["SHOW_GAMEPAD_DRAG_HANDLES"], L["SHOW_GAMEPAD_DRAG_HANDLES_DESC"]
        )
        gamepadDragHandlesCheck:SetPoint("TOPLEFT", 10, -contentTop)

        local gamepadDragHandlesDesc = controllerCard:CreateFontString(nil,
            "ARTWORK", "GameFontHighlightSmall")
        local descriptionTop = contentTop + math.max(22, Controls.MeasureWrappedText(
            gamepadDragHandlesCheck.Text, L["SHOW_GAMEPAD_DRAG_HANDLES"], 600) + 4)
        gamepadDragHandlesDesc:SetPoint("TOPLEFT", 32, -descriptionTop)
        gamepadDragHandlesDesc:SetWidth(606)
        gamepadDragHandlesDesc:SetJustifyH("LEFT")
        gamepadDragHandlesDesc:SetWordWrap(true)
        gamepadDragHandlesDesc:SetText(L["SHOW_GAMEPAD_DRAG_HANDLES_DESC"])

        local focusTop = descriptionTop + Controls.FitCompactParagraph(
            gamepadDragHandlesDesc, L["SHOW_GAMEPAD_DRAG_HANDLES_DESC"], 606) + 14
        local gamepadFocusTitle = controllerCard:CreateFontString(nil,
            "ARTWORK", "GameFontNormal")
        gamepadFocusTitle:SetPoint("TOPLEFT", controllerCard, "TOPLEFT", 14, -focusTop - 5)
        gamepadFocusTitle:SetWidth(388)
        gamepadFocusTitle:SetJustifyH("LEFT")
        gamepadFocusTitle:SetWordWrap(true)
        gamepadFocusTitle:SetText(L["GAMEPAD_FOCUS_CONTROL_TITLE"])

        local gamepadFocusButton = CreateFrame("Button", nil, controllerCard,
            "UIPanelButtonTemplate")
        gamepadFocusButton:SetText(L["GAMEPAD_FOCUS_CONTROL_BUTTON"])
        local buttonHeight = math.max(26, Controls.MeasureWrappedText(
            gamepadFocusButton:GetFontString(), L["GAMEPAD_FOCUS_CONTROL_BUTTON"], 194) + 8)
        gamepadFocusButton:SetSize(210, buttonHeight)
        gamepadFocusButton:SetPoint("TOPRIGHT", controllerCard, "TOPRIGHT", -14, -focusTop)
        gamepadFocusButton:SetScript("OnClick", function()
            local ok = Options:OpenGamepadFocusKeybindings()
            if not ok then Offhand:Print(L["GAMEPAD_FOCUS_CONTROL_UNAVAILABLE"]) end
        end)

        local gamepadFocusDesc = controllerCard:CreateFontString(nil,
            "ARTWORK", "GameFontHighlightSmall")
        local focusDescriptionTop = focusTop + math.max(buttonHeight,
            Controls.MeasureWrappedText(gamepadFocusTitle, L["GAMEPAD_FOCUS_CONTROL_TITLE"], 388) + 5) + 6
        gamepadFocusDesc:SetPoint("TOPLEFT", controllerCard, "TOPLEFT", 14, -focusDescriptionTop)
        gamepadFocusDesc:SetWidth(634)
        gamepadFocusDesc:SetJustifyH("LEFT")
        gamepadFocusDesc:SetWordWrap(true)
        gamepadFocusDesc:SetText(L["GAMEPAD_FOCUS_CONTROL_DESC"])

        local statusTop = focusDescriptionTop + Controls.FitCompactParagraph(
            gamepadFocusDesc, L["GAMEPAD_FOCUS_CONTROL_DESC"], 634) + 8
        gamepadFocusBindingStatus = controllerCard:CreateFontString(nil,
            "ARTWORK", "GameFontHighlightSmall")
        gamepadFocusBindingStatus:SetPoint("TOPLEFT", controllerCard, "TOPLEFT", 14, -statusTop)
        gamepadFocusBindingStatus:SetWidth(634)
        gamepadFocusBindingStatus:SetJustifyH("LEFT")
        gamepadFocusBindingStatus:SetWordWrap(true)
        gamepadFocusBindingStatus:SetText(GamepadFocusBindingStatusText())
        Options.gamepadFocusBindingStatus = gamepadFocusBindingStatus
        local aimTop = statusTop + 44
        if Offhand.WorkspaceVisuals then
            aimTop = Offhand.WorkspaceVisuals:Example(controllerCard, "focus", aimTop)
        end
        local aimGuide = CreateFrame("Button", nil, controllerCard, "UIPanelButtonTemplate")
        aimGuide:SetText(L["GAMEPAD_AIM_GUIDE_BUTTON"])
        local aimButtonHeight = math.max(26, Controls.MeasureWrappedText(
            aimGuide:GetFontString(), L["GAMEPAD_AIM_GUIDE_BUTTON"], 194) + 8)
        aimGuide:SetSize(210, aimButtonHeight)
        aimGuide:SetPoint("TOPRIGHT", controllerCard, "TOPRIGHT", -14, -aimTop)
        aimGuide:SetScript("OnClick", function() Offhand:ShowPopup("OFFHAND_GAMEPAD_AIM_GUIDE") end)
        local aimDescription = controllerCard:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        aimDescription:SetPoint("TOPLEFT", controllerCard, "TOPLEFT", 14, -aimTop)
        aimDescription:SetWidth(388)
        aimDescription:SetJustifyH("LEFT")
        aimDescription:SetWordWrap(true)
        aimDescription:SetText(L["GAMEPAD_AIM_GUIDE"])
        controllerCard:SetHeight(aimTop + math.max(aimButtonHeight,
            Controls.FitCompactParagraph(aimDescription, L["GAMEPAD_AIM_GUIDE"], 388)) + 14)
    end

    local forceCheck = CreateNativeCheckbox(recoveryCard, L["PREVIEW_DUAL"],
        function() return (Offhand.db and Offhand.db.forceDualOnSingle) or false end,
        function(val) Offhand.db.forceDualOnSingle = val end,
        L["PREVIEW_DUAL"], L["PREVIEW_DUAL_DESC"]
    )
    forceCheck:SetPoint("TOPLEFT", 12,
        Offhand.isForever and -304 or (supportsMainhandLayout and -230 or -112))

    if Offhand.HasBlizzardEditMode and Offhand:HasBlizzardEditMode() then
        local autoEditModeControls = CreateNativeCheckbox(recoveryCard, L["AUTO_RECOVER_EDIT_MODE_CONTROLS"],
            function() return Offhand.db and Offhand.db.autoRecoverEditModeControls ~= false end,
            function(value) Offhand.db.autoRecoverEditModeControls = value == true end,
            L["AUTO_RECOVER_EDIT_MODE_CONTROLS"], L["AUTO_RECOVER_EDIT_MODE_CONTROLS_DESC"])
        autoEditModeControls:SetPoint("TOPLEFT", forceCheck, "BOTTOMLEFT", 0, -6)
    end

    local transferCaption, transferPreview
    if transfer and transfer.ShowPreview then
        transferCaption = recoveryCard:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        transferCaption:SetPoint("RIGHT", recoveryCard, "RIGHT", -12, 0)
        transferCaption:SetJustifyH("LEFT")
        transferCaption:SetWordWrap(true)
        transferCaption:SetText(HUDTransferText("previewDesc"))
        transferPreview = CreateFrame("Button", nil, recoveryCard, "UIPanelButtonTemplate")
        transferPreview:SetSize(220, 26)
        transferPreview:SetText(HUDTransferText("title"))
        transferPreview:SetScript("OnClick", function()
            if transfer:IsAvailable() then transfer:ShowPreview() end
        end)
    end

    local bridgeHUDRows = {}
    local function AttachBridgeActionTooltip(button, titleFn, bodyFn)
        button:SetScript("OnEnter", function(self)
            local title = titleFn and titleFn()
            local body = bodyFn and bodyFn()
            if not GameTooltip or (not title and not body) then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if title then GameTooltip:SetText(title, 1, 0.82, 0) end
            if body then GameTooltip:AddLine(body, 1, 1, 1, true) end
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function()
            if GameTooltip then GameTooltip:Hide() end
        end)
    end

    function recoveryCard.RefreshIntegration(showTransfer)
        local extraHeight = 0
        if transferPreview and transferCaption then
            SetShown(transferPreview, showTransfer)
            SetShown(transferCaption, showTransfer)
            if showTransfer then
                local topOffset = -(recoveryHeight + extraHeight)
                transferPreview:ClearAllPoints()
                transferPreview:SetPoint("TOPLEFT", recoveryCard, "TOPLEFT", 12, topOffset)
                transferCaption:ClearAllPoints()
                transferCaption:SetPoint("TOPLEFT", transferPreview, "BOTTOMLEFT", 0, -6)
                transferCaption:SetPoint("RIGHT", recoveryCard, "RIGHT", -12, 0)
                extraHeight = extraHeight + 48 + Controls.MeasureWrappedText(
                    transferCaption, transferCaption:GetText(), 638)
            end
        end

        local actions = Offhand.Bridges and Offhand.Bridges.GetHUDLayoutActions
            and Offhand.Bridges:GetHUDLayoutActions() or {}
        for i, entry in ipairs(actions) do
            local row = bridgeHUDRows[i]
            if not row then
                row = {}
                row.primary = CreateFrame("Button", nil, recoveryCard, "UIPanelButtonTemplate")
                row.primary:SetSize(210, 26)
                row.secondary = CreateFrame("Button", nil, recoveryCard, "UIPanelButtonTemplate")
                row.secondary:SetSize(210, 26)
                row.status = recoveryCard:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
                row.status:SetJustifyH("LEFT")
                row.status:SetWordWrap(true)
                AttachBridgeActionTooltip(row.primary,
                    function() return row.entry and row.entry.title end,
                    function() return row.entry and row.entry.primaryTooltip end)
                AttachBridgeActionTooltip(row.secondary,
                    function() return row.entry and row.entry.title end,
                    function() return row.entry and row.entry.secondaryTooltip end)
                row.primary:SetScript("OnClick", function()
                    if row.entry and type(row.entry.onPrimary) == "function" then
                        row.entry.onPrimary()
                    end
                end)
                row.secondary:SetScript("OnClick", function()
                    if row.entry and type(row.entry.onSecondary) == "function" then
                        row.entry.onSecondary()
                    end
                end)
                bridgeHUDRows[i] = row
            end
            row.entry = entry
            local topOffset = -(recoveryHeight + extraHeight)
            row.primary:ClearAllPoints()
            row.primary:SetPoint("TOPLEFT", recoveryCard, "TOPLEFT", 12, topOffset)
            row.primary:SetText(entry.primaryLabel or "")
            SetShown(row.primary, type(entry.onPrimary) == "function")

            local hasSecondary = type(entry.onSecondary) == "function" and type(entry.secondaryLabel) == "string"
            row.secondary:ClearAllPoints()
            row.secondary:SetPoint("LEFT", row.primary, "RIGHT", 8, 0)
            row.secondary:SetText(entry.secondaryLabel or "")
            SetShown(row.secondary, hasSecondary)

            local statusText = entry.status or ""
            if entry.stale and statusText ~= "" then
                statusText = "|cffffcc44" .. statusText .. "|r"
            end
            row.status:ClearAllPoints()
            row.status:SetPoint("TOPLEFT", row.primary, "BOTTOMLEFT", 0, -6)
            row.status:SetPoint("RIGHT", recoveryCard, "RIGHT", -12, 0)
            row.status:SetText(statusText)
            SetShown(row.status, statusText ~= "")

            local statusHeight = statusText ~= ""
                and Controls.MeasureWrappedText(row.status, entry.status or "", 638) or 0
            extraHeight = extraHeight + 44 + statusHeight
        end
        for i = #actions + 1, #bridgeHUDRows do
            local row = bridgeHUDRows[i]
            row.entry = nil
            SetShown(row.primary, false)
            SetShown(row.secondary, false)
            SetShown(row.status, false)
        end

        ResizeMonitorCard(recoveryCard, recoveryHeight + extraHeight)
    end

    for _, item in ipairs(alertsExtras.items) do
        local entry = item.entry
        item.check = CreateNativeCheckbox(alertsCard, entry.text, entry.get, entry.set, entry.text, entry.tooltip)
    end
    local alertsTop = Controls.GetCardContentTop(alertsCard)
    seamCheck:SetPoint("TOPLEFT", 10, -alertsTop)
    alertsExtras.top = alertsTop + math.max(30,
        Controls.MeasureWrappedText(seamCheck.Text, L["REDIRECT_POPUPS"], 600) + 12)
    -- Stacks the shown checkboxes below the redirect option and sizes the card.
    function alertsExtras.Layout()
        local contributionTop = alertsExtras.top
        for _, item in ipairs(alertsExtras.items) do
            local entry, shown = item.entry, alertsExtras.IsShown(item.entry)
            SetShown(item.check, shown)
            if item.top ~= contributionTop then
                item.check:SetPoint("TOPLEFT", 10, -contributionTop)
                item.top = contributionTop
            end
            if shown then
                contributionTop = contributionTop + math.max(entry.height or 32,
                    Controls.MeasureWrappedText(item.check.Text, entry.text, entry.width or 600) + 14)
            end
        end
        ResizeMonitorCard(alertsCard, contributionTop)
        for _, item in ipairs(alertsExtras.items) do item.check:SetChecked(item.entry.get() == true) end
    end
    local compatDesc = card2_2:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    compatDesc:SetPoint("TOPLEFT", 32, -330)
    compatDesc:SetWidth(530)
    compatDesc:SetJustifyH("LEFT")
    compatDesc:SetWordWrap(true)
    local function RefreshWindowCompatibility()
        alertsExtras.Layout()
        local hasTransfer = transfer and transfer.ShowPreview and transfer:IsAvailable()
            and IsIntegrationActive(transfer.addon) and true or false
        if hasTransfer and transferPreview then
            transferCaption:SetText(HUDTransferText("previewDesc"))
            transferPreview:SetText(HUDTransferText("title"))
        end
        if recoveryCard.RefreshIntegration then recoveryCard.RefreshIntegration(hasTransfer) end
        if tab5.RefreshTransferHelp then tab5.RefreshTransferHelp(hasTransfer) end
        local bagAddon = Offhand.HasCustomBagAddon and Offhand.HasCustomBagAddon()
        local minimapAddon = Offhand.HasCustomMinimapAddon and Offhand.HasCustomMinimapAddon()
        local key = bagAddon and (minimapAddon and "COMPAT_BOTH" or "COMPAT_BAGS")
            or (minimapAddon and "COMPAT_MINIMAP" or "COMPAT_AUTO")
        local compatLines = { L[key] }
        local compat = Offhand.CanvasCompatibility
        if compat and compat.GetActiveExternalOwners then
            local owners = compat.GetActiveExternalOwners()
            local parts = {}
            if owners.map then parts[#parts + 1] = (L["LOCK_WORKSPACE_MAP"] or "Map") .. ": " .. owners.map end
            if owners.bags then parts[#parts + 1] = (L["LOCK_WORKSPACE_BAGS"] or "Bags") .. ": " .. table.concat(owners.bags, ", ") end
            if owners.minimap then parts[#parts + 1] = "Minimap: " .. owners.minimap end
            if owners.chat then parts[#parts + 1] = "Chat: " .. table.concat(owners.chat, ", ") end
            if owners.unitFrames then parts[#parts + 1] = "Unit Frames: " .. table.concat(owners.unitFrames, ", ") end
            if owners.actionBars then parts[#parts + 1] = "Action Bars: " .. table.concat(owners.actionBars, ", ") end
            if owners.movers then parts[#parts + 1] = "Movers: " .. table.concat(owners.movers, ", ") end
            if #parts > 0 and L["COMPAT_EXTERNAL_OWNERS"] then
                compatLines[#compatLines + 1] = string.format(L["COMPAT_EXTERNAL_OWNERS"], table.concat(parts, " | "))
            end
        end
        if compat and compat.GetExternalControlGuidance then
            for _, tip in ipairs(compat.GetExternalControlGuidance()) do
                if tip.text then compatLines[#compatLines + 1] = "|cffb8d4f0" .. tip.text .. "|r" end
            end
        end
        if compat and compat.GetOwnershipConflicts and compat.FormatConflictMessage then
            local conflicts = compat.GetOwnershipConflicts()
            for _, conflict in ipairs(conflicts) do
                local msg = compat.FormatConflictMessage(conflict)
                if msg then compatLines[#compatLines + 1] = "|cffffcc44" .. msg .. "|r" end
            end
        end
        local compatText = table.concat(compatLines, "\n")
        compatDesc:SetText(compatText)
        ResizeMonitorCard(card2_2, math.max(374, 336 + Controls.MeasureWrappedText(compatDesc, compatText, 530) + 14))
    end

    local lockSupported = SupportsWindowLock()
    local windowControlCard = CreateCard(tab2,
        L[lockSupported and "CARD_WORKSPACE_WINDOW_CONTROL" or "CARD_CHARACTER_WINDOW"],
        lockSupported and 274 or 100, L["CHARACTER_WORKSPACE_SCALE_TIP_DESC"],
        lockSupported and L["LOCK_WORKSPACE_WINDOWS_TIP_DESC"] or "")

    local behavior = Offhand.WorkspaceBehavior
    local characterScaleSlider = CreateNativeSlider(windowControlCard, L["CHARACTER_WORKSPACE_SCALE"],
        behavior and behavior.MIN_CHARACTER_SCALE or 0.35, behavior and behavior.MAX_CHARACTER_SCALE or 1.50, 0.05,
        function()
            return Offhand.WorkspaceBehavior and Offhand.WorkspaceBehavior:GetCharacterScale() or 1
        end,
        function(value)
            if Offhand.WorkspaceBehavior then
                Offhand.WorkspaceBehavior:SetCharacterScale(value)
            elseif Offhand.db then
                Offhand.db.characterWorkspaceScale = value
            end
        end,
        "%.0f%%", L["CHARACTER_WORKSPACE_SCALE_TIP_TITLE"],
        L["CHARACTER_WORKSPACE_SCALE_TIP_DESC"])
    characterScaleSlider:SetPoint("TOPLEFT", windowControlCard, "TOPLEFT", 14, -58)
    characterScaleSlider:SetWidth(260)

    local lockCheck, lockMapCheck, lockBagsCheck, lockCharacterCheck
    if lockSupported then
        lockCheck = CreateNativeCheckbox(windowControlCard, L["LOCK_WORKSPACE_WINDOWS"],
            function() return Offhand.db and Offhand.db.lockWorkspaceWindows == true end,
            function(value)
                if Offhand.WorkspaceBehavior then
                    Offhand.WorkspaceBehavior:SetLockEnabled(value)
                elseif Offhand.db then
                    Offhand.db.lockWorkspaceWindows = value == true
                end
                if C_Timer and C_Timer.After then
                    C_Timer.After(0, function()
                        if Options.RefreshPanel then Options:RefreshPanel() end
                    end)
                end
            end,
            L["LOCK_WORKSPACE_WINDOWS_TIP_TITLE"], L["LOCK_WORKSPACE_WINDOWS_TIP_DESC"])
        lockCheck:SetPoint("TOPLEFT", 12, -104)

        local lockDesc = windowControlCard:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        lockDesc:SetPoint("TOPLEFT", 34, -128)
        lockDesc:SetPoint("TOPRIGHT", -14, -128)
        lockDesc:SetJustifyH("LEFT")
        lockDesc:SetWordWrap(true)
        lockDesc:SetText(L["LOCK_WORKSPACE_WINDOWS_DESC"])

        local function CreateLockTypeCheck(label, kind, top)
            local check = CreateNativeCheckbox(windowControlCard, label,
                function()
                    local types = Offhand.db and Offhand.db.lockedWorkspaceWindowTypes
                    return not types or types[kind] ~= false
                end,
                function(value)
                    if Offhand.WorkspaceBehavior then
                        Offhand.WorkspaceBehavior:SetWindowTypeLocked(kind, value)
                    end
                end,
                L["LOCK_WORKSPACE_WINDOWS_TIP_TITLE"], L["LOCK_WORKSPACE_WINDOWS_TIP_DESC"])
            check:SetPoint("TOPLEFT", 34, top)
            return check
        end

        lockMapCheck = CreateLockTypeCheck(L["LOCK_WORKSPACE_MAP"], "map", -180)
        lockBagsCheck = CreateLockTypeCheck(L["LOCK_WORKSPACE_BAGS"], "bags", -206)
        lockCharacterCheck = CreateLockTypeCheck(L["LOCK_WORKSPACE_CHARACTER"], "character", -232)
    end

    local card2_3 = CreateCard(tab1, L["CARD_BEZEL"], 116, L["SLIDER_BEZEL_GAP_TIP_DESC"])

    local bezelSlider = CreateNativeSlider(card2_3, L["SLIDER_BEZEL_GAP"], 0, 100, 2,
        function() return (Offhand.db and Offhand.db.bezelGap) or 0 end,
        function(val) Offhand.db.bezelGap = val end,
        "%d px",
        L["SLIDER_BEZEL_GAP_TIP_TITLE"], L["SLIDER_BEZEL_GAP_TIP_DESC"]
    )
    bezelSlider:SetPoint("TOPLEFT", 12, -54)
    bezelSlider.coalesceGeometryLayout = true
    bezelSlider:SetWidth(290)


    local bezelNote = card2_3:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    bezelNote:SetPoint("TOPLEFT", 12, -76)
    bezelNote:SetText(L["SLIDER_BEZEL_GAP_TIP_DESC"])
    bezelNote:SetJustifyH("LEFT")
    bezelNote:SetWidth(530)
    bezelNote:SetWordWrap(true)
    configFrame.bezelNote = bezelNote

    -- ========================================================================
    -- TAB 3: THEMES & COLOR CUSTOMIZATION
    -- ========================================================================
    local card3_1 = CreateCard(tab3, L["CARD_THEMES"], 200, L["SETTINGS_HELP_THEMES"], L.TOUR_REDUCE_HINT)

    local rClassic = CreateNativeRadioButton(card3_1, L["THEME_CLASSIC"],
        function() return (Offhand.db and Offhand.db.theme == "CLASSIC") end,
        function()
            Offhand.Themes:SetThemePreset(Offhand.db, "CLASSIC")
            Offhand:UpdateTheme()
        end,
        L["THEME_CLASSIC_TIP_TITLE"], L["THEME_CLASSIC_TIP_DESC"]
    )
    rClassic:SetPoint("TOPLEFT", 12, -26)

    local subClassic = card3_1:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subClassic:SetWidth(280)
    subClassic:SetWordWrap(true)
    subClassic:SetJustifyH("LEFT")
    subClassic:SetPoint("TOPLEFT", 34, -46)
    subClassic:SetText(L["THEME_CLASSIC_DESC"])

    local rSlate = CreateNativeRadioButton(card3_1, L["THEME_SLATE"],
        function() return (Offhand.db and Offhand.db.theme == "BLIZZARD_SLATE") end,
        function()
            Offhand.Themes:SetThemePreset(Offhand.db, "BLIZZARD_SLATE")
            Offhand:UpdateTheme()
        end,
        L["THEME_SLATE_TIP_TITLE"], L["THEME_SLATE_TIP_DESC"]
    )
    rSlate:SetPoint("TOPLEFT", 320, -26)

    local subSlate = card3_1:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subSlate:SetWidth(280)
    subSlate:SetWordWrap(true)
    subSlate:SetJustifyH("LEFT")
    subSlate:SetPoint("TOPLEFT", 342, -46)
    subSlate:SetText(L["THEME_SLATE_DESC"])

    local rTinker = CreateNativeRadioButton(card3_1, L["THEME_TINKER"],
        function() return (Offhand.db and Offhand.db.theme == "GNOMISH_TINKER") end,
        function()
            Offhand.Themes:SetThemePreset(Offhand.db, "GNOMISH_TINKER")
            Offhand:UpdateTheme()
        end,
        L["THEME_TINKER_TIP_TITLE"], L["THEME_TINKER_TIP_DESC"]
    )
    rTinker:SetPoint("TOPLEFT", 12, -142)

    local subTinker = card3_1:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subTinker:SetWidth(280)
    subTinker:SetWordWrap(true)
    subTinker:SetJustifyH("LEFT")
    subTinker:SetPoint("TOPLEFT", 34, -162)
    subTinker:SetText(L["THEME_TINKER_DESC"])

    local rObsidian = CreateNativeRadioButton(card3_1, L["THEME_OBSIDIAN"],
        function() return (Offhand.db and Offhand.db.theme == "OBSIDIAN") end,
        function()
            Offhand.Themes:SetThemePreset(Offhand.db, "OBSIDIAN")
            Offhand:UpdateTheme()
        end,
        L["THEME_OBSIDIAN_TIP_TITLE"], L["THEME_OBSIDIAN_TIP_DESC"]
    )
    rObsidian:SetPoint("TOPLEFT", 12, -84)

    local subObsidian = card3_1:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subObsidian:SetWidth(280)
    subObsidian:SetWordWrap(true)
    subObsidian:SetJustifyH("LEFT")
    subObsidian:SetPoint("TOPLEFT", 34, -104)
    subObsidian:SetText(L["THEME_OBSIDIAN_DESC"])

    local rPitchBlack = CreateNativeRadioButton(card3_1, L["THEME_PITCH_BLACK"],
        function() return (Offhand.db and Offhand.db.theme == "PITCH_BLACK") end,
        function()
            Offhand.Themes:SetThemePreset(Offhand.db, "PITCH_BLACK")
            Offhand:UpdateTheme()
        end,
        L["THEME_PITCH_BLACK_TIP_TITLE"], L["THEME_PITCH_BLACK_TIP_DESC"]
    )
    rPitchBlack:SetPoint("TOPLEFT", 320, -84)

    local subPitchBlack = card3_1:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subPitchBlack:SetWidth(280)
    subPitchBlack:SetWordWrap(true)
    subPitchBlack:SetJustifyH("LEFT")
    subPitchBlack:SetPoint("TOPLEFT", 342, -104)
    subPitchBlack:SetText(L["THEME_PITCH_BLACK_DESC"])

    Controls.LayoutChoiceDescriptions(card3_1, {
        { radio = rClassic, body = subClassic, text = L["THEME_CLASSIC_DESC"] },
        { radio = rSlate, body = subSlate, text = L["THEME_SLATE_DESC"] },
        { radio = rObsidian, body = subObsidian, text = L["THEME_OBSIDIAN_DESC"] },
        { radio = rPitchBlack, body = subPitchBlack, text = L["THEME_PITCH_BLACK_DESC"] },
        { radio = rTinker, body = subTinker, text = L["THEME_TINKER_DESC"] },
    }, 2)

    if Offhand.SetupVisuals then
        local visuals = Offhand.SetupVisuals
        local check = CreateNativeCheckbox(card3_1, L.TOUR_REDUCE,
            function() return visuals:IsMotionReduced() end,
            function(value) visuals:SetMotionReduced(value) end,
            L.TOUR_REDUCE, L.TOUR_REDUCE_HINT, false)
        check:SetPoint("TOPLEFT", card3_1, "TOPLEFT", 12, -card3_1:GetHeight() + 6)
        card3_1:SetHeight(card3_1:GetHeight() + 28)
        card3_1.searchTerms = L.TOUR_REDUCE .. " " .. L.TOUR_REDUCE_HINT
        configFrame.reduceMotionCheck = check
    end

    local card3_2 = CreateCard(tab3, L["CARD_TRIM_COLOR"], 94, L["BTN_TRIM_CUSTOM_TIP_DESC"])

    local trimButtons = {
        { "GOLD", "Gold", 1.00, 0.82, 0.00 },
        { "TINKER_BRASS", "Brass", 0.85, 0.65, 0.18 },
        { "CYAN_GLOW", "Cyan", 0.00, 0.82, 1.00 },
        { "SILVER", "Silver", 0.72, 0.75, 0.78 },
        { "BRONZE", "Bronze", 0.85, 0.58, 0.25 },
        { "EMERALD", "Emerald", 0.22, 0.82, 0.35 },
        { "PURE_BLACK", L["CANVAS_BLACK"], 0.82, 0.82, 0.82 },
    }
    local trimBtnFrames = {}
    local customTrimBtn
    for i, t in ipairs(trimButtons) do
        local btn = CreateFrame("Button", nil, card3_2, "UIPanelButtonTemplate")
        btn:SetSize(155, 24)
        local row = (i <= 4) and 1 or 2
        local col = (i <= 4) and (i - 1) or (i - 5)
        local x = 12 + col * (155 + 8)
        local y = (row == 1) and -30 or -58
        btn:SetPoint("TOPLEFT", x, y)
        local trimKey = t[1]
        btn.trimKey = trimKey
        btn.trimData = t
        btn:SetText(t[2])
        btn:SetScript("OnClick", function()
            Offhand.db.trimColor = trimKey
            Offhand:UpdateTheme()
            Options:RefreshPanel()
        end)
        if Offhand.SetTooltip then
            Offhand:SetTooltip(btn, string.format(L["BTN_TRIM_ACCENT_TIP_TITLE_FMT"], t[2]), string.format(L["BTN_TRIM_ACCENT_TIP_DESC_FMT"], t[2]))
        end
        tinsert(trimBtnFrames, btn)
    end

    customTrimBtn = CreateFrame("Button", nil, card3_2, "UIPanelButtonTemplate")
    customTrimBtn:SetSize(155, 24)
    customTrimBtn:SetPoint("TOPLEFT", 12 + 3 * (155 + 8), -58)
    customTrimBtn:SetText(L["BTN_TRIM_CUSTOM"])
    customTrimBtn:SetScript("OnClick", function()
        local cur = (Offhand.db and Offhand.db.customTrimColor) or { r = 1.0, g = 0.82, b = 0.0 }
        Offhand:OpenColorPicker(cur.r, cur.g, cur.b, 1.0, false, function(r, g, b)
            Offhand.db.customTrimColor = { r = r, g = g, b = b }
            Offhand.db.trimColor = "CUSTOM"
            Offhand:UpdateTheme()
            Options:RefreshPanel()
        end)
    end)
    if Offhand.SetTooltip then
        Offhand:SetTooltip(customTrimBtn, L["BTN_TRIM_CUSTOM_TIP_TITLE"], L["BTN_TRIM_CUSTOM_TIP_DESC"])
    end

    function Options:UpdateTrimHighlights()
        local curTrim = (Offhand.db and Offhand.db.trimColor) or "GOLD"
        for _, btn in ipairs(trimBtnFrames) do
            local t = btn.trimData
            local isSelected = (btn.trimKey == curTrim)
            btn:SetText(t[2])
            Options:SetChoiceSelected(btn, isSelected)
            if isSelected then
                if btn.LockHighlight then btn:LockHighlight() end
                Controls.SetButtonTextColor(btn, 1.0, 0.95, 0.60, 1.0)
            else
                if btn.UnlockHighlight then btn:UnlockHighlight() end
                Controls.SetButtonTextColor(btn, t[3], t[4], t[5], 1.0)
            end
        end
        if customTrimBtn then
            local isCustom = (curTrim == "CUSTOM")
            Options:SetChoiceSelected(customTrimBtn, isCustom)
            local c = (Offhand.db and Offhand.db.customTrimColor) or { r = 1.0, g = 0.82, b = 0.0 }
            if isCustom then
                customTrimBtn:SetText(string.format(L["BTN_TRIM_CUSTOM_ACTIVE_FMT"], math.floor(c.r*255+0.5), math.floor(c.g*255+0.5), math.floor(c.b*255+0.5)))
                if customTrimBtn.LockHighlight then customTrimBtn:LockHighlight() end
                Controls.SetButtonTextColor(customTrimBtn, 0.2, 1.0, 0.4, 1.0)
            else
                customTrimBtn:SetText(L["BTN_TRIM_CUSTOM"])
                if customTrimBtn.UnlockHighlight then customTrimBtn:UnlockHighlight() end
                Controls.SetButtonTextColor(customTrimBtn, 1.0, 0.82, 0.0, 1.0)
            end
        end
    end
    Options:UpdateTrimHighlights()


    local card3_3 = CreateCard(tab3, L["CARD_CANVAS_BACKGROUND"], 210,
        L["BTN_CANVAS_CUSTOM_TIP_DESC"], L["SLIDER_CANVAS_OPACITY_TIP_DESC"])

    local canvasButtons = {
        { "CLASSIC_STONE", "Classic Stone" },
        { "TINKER_SLATE",  "Tinker Slate" },
        { "CHARCOAL",      "Charcoal Slate" },
        { "WARM_NIGHT",    "Warm Night" },
        { "DEEP_BLUE",     "Midnight Navy" },
        { "PURE_BLACK",    L["CANVAS_BLACK"] },
    }
    local canvasBtnFrames = {}
    local customCanvasBtn
    for i, c in ipairs(canvasButtons) do
        local btn = CreateFrame("Button", nil, card3_3, "UIPanelButtonTemplate")
        btn:SetSize(155, 24)
        local row = (i <= 4) and 1 or 2
        local col = (i <= 4) and (i - 1) or (i - 5)
        local x = 12 + col * (155 + 8)
        local y = (row == 1) and -30 or -58
        btn:SetPoint("TOPLEFT", x, y)
        local canvasKey = c[1]
        btn.canvasKey = canvasKey
        btn.canvasTitle = c[2]
        btn:SetText(c[2])
        btn:SetScript("OnClick", function()
            Offhand.db.canvasColor = canvasKey
            Offhand:UpdateTheme()
            Options:RefreshPanel()
        end)
        if Offhand.SetTooltip then
            Offhand:SetTooltip(btn, string.format(L["BTN_CANVAS_TONE_TIP_TITLE_FMT"], c[2]), string.format(L["BTN_CANVAS_TONE_TIP_DESC_FMT"], c[2]))
        end
        tinsert(canvasBtnFrames, btn)
    end

    local alphaSlider -- forward declaration for OpenCustomCanvasPicker

    customCanvasBtn = CreateFrame("Button", nil, card3_3, "UIPanelButtonTemplate")
    customCanvasBtn:SetSize(155, 24)
    customCanvasBtn:SetPoint("TOPLEFT", 12 + 2 * (155 + 8), -58)
    customCanvasBtn:SetText(L["BTN_CANVAS_CUSTOM"])
    local function OpenCustomCanvasPicker()
        local cur = (Offhand.db and Offhand.db.customCanvasColor) or { r = 0.12, g = 0.22, b = 0.35 }
        local curA = (Offhand.db and Offhand.db.canvasAlpha) or 0.95
        Offhand:OpenColorPicker(cur.r, cur.g, cur.b, curA, true, function(r, g, b, a)
            Offhand.db.customCanvasColor = { r = r, g = g, b = b }
            if a ~= nil then
                Offhand.db.canvasAlpha = a
            end
            Offhand.db.canvasColor = "CUSTOM"
            Offhand:UpdateTheme()
            if Options.UpdateCanvasHighlights then
                Options:UpdateCanvasHighlights()
            end
            if alphaSlider and alphaSlider.SetValue then
                alphaSlider:SetValue(Offhand.db.canvasAlpha)
            end
        end)
    end
    customCanvasBtn:SetScript("OnClick", OpenCustomCanvasPicker)
    if Offhand.SetTooltip then
        Offhand:SetTooltip(customCanvasBtn, L["BTN_CANVAS_CUSTOM_TIP_TITLE"], L["BTN_CANVAS_CUSTOM_TIP_DESC"])
    end

    -- Live Offhand Canvas Swatch Preview (Interactive click-to-pick)
    local swatchCard = CreateFrame("Frame", nil, card3_3, BackdropTemplate())
    swatchCard:SetSize(300, 36)
    swatchCard:SetPoint("TOPLEFT", 12, -84)
    if swatchCard.EnableMouse then swatchCard:EnableMouse(true) end
    swatchCard:SetScript("OnMouseDown", OpenCustomCanvasPicker)
    if Offhand.SetTooltip then
        Offhand:SetTooltip(swatchCard, L["BTN_CANVAS_PREVIEW_TIP_TITLE"], L["BTN_CANVAS_PREVIEW_TIP_DESC"])
    end

    local swatchText = swatchCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    swatchText:SetPoint("CENTER", swatchCard, "CENTER", 0, 0)
    card3_3.swatchCard = swatchCard

    function Options:UpdateCanvasHighlights()
        local curColor = (Offhand.db and Offhand.db.canvasColor) or "CHARCOAL"
        local curAlpha = (Offhand.db and Offhand.db.canvasAlpha) or 0.95
        for _, btn in ipairs(canvasBtnFrames) do
            local isSelected = (btn.canvasKey == curColor)
            btn:SetText(btn.canvasTitle)
            Options:SetChoiceSelected(btn, isSelected)
            if isSelected then
                if btn.LockHighlight then btn:LockHighlight() end
                Controls.SetButtonTextColor(btn, 1.0, 0.95, 0.60, 1.0)
            else
                if btn.UnlockHighlight then btn:UnlockHighlight() end
                Controls.SetButtonTextColor(btn, 1.0, 0.82, 0.0, 1.0)
            end
        end
        if customCanvasBtn then
            local isCustom = (curColor == "CUSTOM")
            Options:SetChoiceSelected(customCanvasBtn, isCustom)
            local c = (Offhand.db and Offhand.db.customCanvasColor) or { r = 0.12, g = 0.22, b = 0.35 }
            if isCustom then
                customCanvasBtn:SetText(string.format(L["BTN_CANVAS_CUSTOM_ACTIVE_FMT"], math.floor(c.r*255+0.5), math.floor(c.g*255+0.5), math.floor(c.b*255+0.5)))
                if customCanvasBtn.LockHighlight then customCanvasBtn:LockHighlight() end
                Controls.SetButtonTextColor(customCanvasBtn, 0.2, 1.0, 0.4, 1.0)
            else
                customCanvasBtn:SetText(L["BTN_CANVAS_CUSTOM"])
                if customCanvasBtn.UnlockHighlight then customCanvasBtn:UnlockHighlight() end
                Controls.SetButtonTextColor(customCanvasBtn, 1.0, 0.82, 0.0, 1.0)
            end
        end

        if Offhand.Themes and Offhand.Themes.ApplyCanvasTheme then
            Offhand.Themes:ApplyCanvasTheme(swatchCard)
            local pName
            if curColor == "CUSTOM" then
                local c = (Offhand.db and Offhand.db.customCanvasColor) or { r = 0.12, g = 0.22, b = 0.35 }
                pName = string.format("Custom (#%02x%02x%02x)", math.floor(c.r*255+0.5), math.floor(c.g*255+0.5), math.floor(c.b*255+0.5))
            else
                local pals = Offhand.Themes:GetCanvasPalettes()
                pName = pals and pals[curColor] and pals[curColor].name or curColor
            end
            swatchText:SetText(string.format(L["BTN_CANVAS_PREVIEW_TIP_TITLE"] .. ": %s (%d%%)", pName, math.floor(curAlpha * 100 + 0.5)))
        end
    end

    alphaSlider = CreateNativeSlider(card3_3, L["SLIDER_CANVAS_OPACITY"], 0, 1.0, 0.05,
        function() return (Offhand.db and Offhand.db.canvasAlpha) or 0.95 end,
        function(val)
            Offhand.db.canvasAlpha = val
            Offhand:UpdateTheme()
            if Options.UpdateCanvasHighlights then
                Options:UpdateCanvasHighlights()
            end
        end,
        "%.0f%%",
        L["SLIDER_CANVAS_OPACITY_TIP_TITLE"], L["SLIDER_CANVAS_OPACITY_TIP_DESC"]
    )
    alphaSlider:SetPoint("TOPLEFT", 12, -154)
    alphaSlider:SetWidth(320)

    local themeNote = card3_3:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    themeNote:SetPoint("TOPLEFT", 12, -188)
    themeNote:SetText(L["BTN_CANVAS_PREVIEW_TIP_DESC"])

    local card3_4 = CreateCard(tab3, L["CARD_USER_MEDIA"], 212,
        L["USER_MEDIA_ENABLE_TIP_DESC"], L["USER_MEDIA_RESTART_NOTE"])

    local userMediaStatus = card3_4:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    userMediaStatus:SetPoint("TOPLEFT", 14, -30)
    userMediaStatus:SetPoint("TOPRIGHT", -14, -30)
    userMediaStatus:SetJustifyH("LEFT")
    userMediaStatus:SetWordWrap(true)

    local userMediaEnableCheck = CreateNativeCheckbox(card3_4, L["USER_MEDIA_ENABLE"],
        function() return Offhand.db and Offhand.db.userMediaEnabled == true end,
        function(value)
            local enabled = Offhand.UserMedia and Offhand.UserMedia.SetEnabled
                and Offhand.UserMedia:SetEnabled(value)
            if value and not enabled then
                local status, reason = "MISSING", nil
                if Offhand.UserMedia and Offhand.UserMedia.GetStatus then
                    status, reason = Offhand.UserMedia:GetStatus()
                end
                Offhand:Print(status == "INVALID" and reason == "LEGACY_OR_UNSUPPORTED_SCHEMA"
                    and L["USER_MEDIA_STATUS_LEGACY"]
                    or status == "INVALID" and L["USER_MEDIA_STATUS_INVALID"]
                    or status == "DISABLED" and L["USER_MEDIA_STATUS_DISABLED"]
                    or L["USER_MEDIA_STATUS_MISSING"])
                if status == "MISSING" or status == "INVALID" then
                    Offhand:ShowPopup("OFFHAND_STUDIO_LINK")
                end
            end
            if Options.UpdateUserMediaControls then Options:UpdateUserMediaControls() end
        end,
        L["USER_MEDIA_ENABLE_TIP_TITLE"], L["USER_MEDIA_ENABLE_TIP_DESC"])
    userMediaEnableCheck:SetPoint("TOPLEFT", 12, -70)
    configFrame.userMediaEnableCheck = userMediaEnableCheck

    local function SelectUserMediaFit(mode)
        if Offhand.UserMedia and Offhand.UserMedia.SetFitMode then
            Offhand.UserMedia:SetFitMode(mode)
        elseif Offhand.db then
            Offhand.db.userMediaFitMode = mode
        end
    end

    local userMediaPackageFit = CreateNativeRadioButton(card3_4, L["USER_MEDIA_FIT_PACKAGE"],
        function() return Offhand.db and Offhand.db.userMediaFitMode == "PACKAGE" end,
        function() SelectUserMediaFit("PACKAGE") end,
        L["USER_MEDIA_FIT_TIP_TITLE"], L["USER_MEDIA_FIT_TIP_DESC"])
    userMediaPackageFit:SetPoint("TOPLEFT", 12, -104)

    local userMediaFillFit = CreateNativeRadioButton(card3_4, L["USER_MEDIA_FIT_FILL"],
        function() return Offhand.db and Offhand.db.userMediaFitMode == "FILL" end,
        function() SelectUserMediaFit("FILL") end,
        L["USER_MEDIA_FIT_TIP_TITLE"], L["USER_MEDIA_FIT_TIP_DESC"])
    userMediaFillFit:SetPoint("TOPLEFT", 220, -104)

    local userMediaContainFit = CreateNativeRadioButton(card3_4, L["USER_MEDIA_FIT_FIT"],
        function() return Offhand.db and Offhand.db.userMediaFitMode == "FIT" end,
        function() SelectUserMediaFit("FIT") end,
        L["USER_MEDIA_FIT_TIP_TITLE"], L["USER_MEDIA_FIT_TIP_DESC"])
    userMediaContainFit:SetPoint("TOPLEFT", 330, -104)

    local userMediaStretchFit = CreateNativeRadioButton(card3_4, L["USER_MEDIA_FIT_STRETCH"],
        function() return Offhand.db and Offhand.db.userMediaFitMode == "STRETCH" end,
        function() SelectUserMediaFit("STRETCH") end,
        L["USER_MEDIA_FIT_TIP_TITLE"], L["USER_MEDIA_FIT_TIP_DESC"])
    userMediaStretchFit:SetPoint("TOPLEFT", 430, -104)

    local userMediaRestartNote = card3_4:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    userMediaRestartNote:SetPoint("TOPLEFT", 14, -138)
    userMediaRestartNote:SetPoint("TOPRIGHT", -14, -138)
    userMediaRestartNote:SetJustifyH("LEFT")
    userMediaRestartNote:SetText(L["USER_MEDIA_RESTART_NOTE"])
    do
        local studioLink = CreateFrame("Button", nil, card3_4, "UIPanelButtonTemplate")
        studioLink:SetSize(244, 24)
        studioLink:SetPoint("BOTTOMLEFT", 12, 12)
        studioLink:SetText(L["USER_MEDIA_STUDIO_LINK"])
        studioLink:SetScript("OnClick", function() Offhand:ShowPopup("OFFHAND_STUDIO_LINK") end)
        if Offhand.SetTooltip then
            Offhand:SetTooltip(studioLink, L["CARD_USER_MEDIA"], L["USER_MEDIA_STUDIO_LINK_TEXT"])
        end
        configFrame.userMediaStudioBtn = studioLink
    end

    local userMediaFitControls = {
        userMediaPackageFit, userMediaFillFit, userMediaContainFit, userMediaStretchFit,
    }

    function Options:UpdateUserMediaControls()
        local status, reason, metadata = "MISSING", nil, nil
        if Offhand.UserMedia and Offhand.UserMedia.GetStatus then
            status, reason, metadata = Offhand.UserMedia:GetStatus()
        end
        if status == "AVAILABLE" and metadata then
            userMediaStatus:SetText(string.format(L["USER_MEDIA_STATUS_AVAILABLE"],
                metadata.imageWidth, metadata.imageHeight,
                metadata.textureWidth, metadata.textureHeight, metadata.schema))
        elseif status == "DISABLED" then
            userMediaStatus:SetText(L["USER_MEDIA_STATUS_DISABLED"])
        elseif status == "INVALID" then
            userMediaStatus:SetText(reason == "LEGACY_OR_UNSUPPORTED_SCHEMA"
                and L["USER_MEDIA_STATUS_LEGACY"] or L["USER_MEDIA_STATUS_INVALID"])
        else
            userMediaStatus:SetText(L["USER_MEDIA_STATUS_MISSING"])
        end

        userMediaEnableCheck:SetChecked(Offhand.db and Offhand.db.userMediaEnabled == true or false)
        local configuredFit = Offhand.db and Offhand.db.userMediaFitMode or "PACKAGE"
        userMediaPackageFit:SetChecked(configuredFit == "PACKAGE")
        userMediaFillFit:SetChecked(configuredFit == "FILL")
        userMediaContainFit:SetChecked(configuredFit == "FIT")
        userMediaStretchFit:SetChecked(configuredFit == "STRETCH")
        local available = status == "AVAILABLE"
        for _, control in ipairs(userMediaFitControls) do
            SetCheckboxEnabled(control, available)
        end
    end

    -- ========================================================================
    -- TAB 4: PROFILES
    -- ========================================================================
    local card4_1
    do -- Keep profile-only locals below Lua 5.1's per-function local limit.
        card4_1 = CreateCard(tab4, L["PROFILES_LIST_TITLE"], 416, L["SETTINGS_HELP_PROFILES"])
    
        local activeProfileLabel = card4_1:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")
        activeProfileLabel:SetPoint("TOPLEFT", 16, -24)
        activeProfileLabel:SetWidth(630)
        if activeProfileLabel.SetWordWrap then activeProfileLabel:SetWordWrap(false) end
        local hudLabel = card4_1:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        hudLabel:SetPoint("TOPLEFT", 16, -48)
        hudLabel:SetWidth(630)
        hudLabel:SetJustifyH("LEFT")
        if hudLabel.SetWordWrap then hudLabel:SetWordWrap(false) end

        -- On CoA a backdrop inside the scroll frame can paint over its rows.
        local profileScrollBG = CreateFrame("Frame", nil, card4_1, BackdropTemplate())
        profileScrollBG:SetPoint("TOPLEFT", 12, -70)
        profileScrollBG:SetSize(308, 210)
        Controls.StyleSurface(profileScrollBG, "input")

        local profileScroll = CreateFrame("ScrollFrame", "OffhandProfileScrollFrame", profileScrollBG, "UIPanelScrollFrameTemplate")
        profileScroll:SetPoint("TOPLEFT", 4, -4)
        profileScroll:SetSize(280, 202)
        Controls.EnableWheelScroll(profileScroll)

        local profileScrollContent = CreateFrame("Frame", nil, profileScroll)
        profileScrollContent:SetSize(280, 420)
        if profileScroll.SetScrollChild then profileScroll:SetScrollChild(profileScrollContent) end

        local selectedProfileName = nil
        local profileButtons = {}
        local profileRowHeight = 30
    
        local loadBtn = CreateFrame("Button", nil, card4_1, "UIPanelButtonTemplate")
        loadBtn:SetSize(160, 26)
        loadBtn:SetPoint("TOPLEFT", profileScroll, "TOPRIGHT", 40, 0)
        loadBtn:SetText(L["PROFILES_BTN_LOAD"])
    
        local copyBtn = CreateFrame("Button", nil, card4_1, "UIPanelButtonTemplate")
        copyBtn:SetSize(160, 26)
        copyBtn:SetPoint("TOPLEFT", loadBtn, "BOTTOMLEFT", 0, -8)
        copyBtn:SetText(L["PROFILE_COPY_INTO_CURRENT"])
    
        local deleteBtn = CreateFrame("Button", nil, card4_1, "UIPanelButtonTemplate")
        deleteBtn:SetSize(160, 26)
        deleteBtn:SetPoint("TOPLEFT", copyBtn, "BOTTOMLEFT", 0, -8)
        deleteBtn:SetText(L["PROFILES_BTN_DELETE"])
    
        local resetBtn = CreateFrame("Button", nil, card4_1, "UIPanelButtonTemplate")
        resetBtn:SetSize(160, 26)
        resetBtn:SetPoint("TOPLEFT", deleteBtn, "BOTTOMLEFT", 0, -24)
        resetBtn:SetText(L["PROFILES_BTN_RESET"])

        local reuseHUD = CreateFrame("Button", nil, card4_1, "UIPanelButtonTemplate")
        reuseHUD:SetSize(284, 26)
        reuseHUD:SetPoint("TOPLEFT", resetBtn, "BOTTOMLEFT", 0, -8)
        reuseHUD:SetText(L["PROFILE_REUSE_HUD"])
        reuseHUD:SetScript("OnClick", function(button) Offhand.CharacterSetup:ReviewExisting(button) end)
        if not (Offhand.HasBlizzardEditMode and Offhand:HasBlizzardEditMode() and Offhand.CharacterSetup) then
            reuseHUD:Hide()
        end
    
        local createEditBox = CreateFrame("EditBox", nil, card4_1, "InputBoxTemplate")
        createEditBox:SetSize(200, 26)
        createEditBox:SetPoint("TOPLEFT", profileScroll, "BOTTOMLEFT", 6, -34)
        createEditBox:SetAutoFocus(false)
        createEditBox:SetMaxLetters(40)
        local nameLabel = card4_1:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        nameLabel:SetPoint("TOPLEFT", profileScroll, "BOTTOMLEFT", 0, -14)
        nameLabel:SetText(L["PROFILE_NEW_NAME"])
    
        local createBtn = CreateFrame("Button", nil, card4_1, "UIPanelButtonTemplate")
        createBtn:SetSize(190, 26)
        createBtn:SetPoint("LEFT", createEditBox, "RIGHT", 4, 0)
        createBtn:SetText(L["PROFILE_CREATE_COPY"])
        local freshBtn = CreateFrame("Button", nil, card4_1, "UIPanelButtonTemplate")
        freshBtn:SetSize(190, 26)
        freshBtn:SetPoint("LEFT", createBtn, "RIGHT", 6, 0)
        freshBtn:SetText(L["PROFILE_CREATE_DEFAULTS"])
        if Offhand.SetTooltip then
            Offhand:SetTooltip(freshBtn, L["PROFILE_CREATE_DEFAULTS"], L["PROFILE_CREATE_DEFAULTS_HELP"])
        end
        configFrame.profileControls = {
            rows = profileButtons, scroll = profileScroll, input = createEditBox, hudLabel = hudLabel, reuseHUD = reuseHUD,
            create = createBtn, fresh = freshBtn, load = loadBtn, copy = copyBtn, delete = deleteBtn,
        }

        local autoSaveNote = card4_1:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        autoSaveNote:SetPoint("TOPLEFT", profileScroll, "BOTTOMLEFT", 0, -72)
        autoSaveNote:SetWidth(620)
        autoSaveNote:SetJustifyH("LEFT")
        autoSaveNote:SetText(L["SETTINGS_AUTOSAVE"])

        function Options:UpdateProfileList()
            reuseHUD:SetEnabled(Offhand.db and Offhand.db.enabled == true)
            local profiles = Offhand.GetProfiles and Offhand:GetProfiles() or {"Default"}
            activeProfileLabel:SetText(L["PROFILES_CURRENT_LABEL"] .. " |cff00ff00" .. tostring((OffhandCharDB and OffhandCharDB.activeProfile) or "Default") .. "|r")
            local layout = Offhand.Mainhand and Offhand.Mainhand.GetLayoutStatus and Offhand.Mainhand:GetLayoutStatus()
            local name = layout and layout.configured and layout.generatedName
            hudLabel:SetText(type(name) == "string" and name:match("%S")
                and (L["PROFILE_CHARACTER_HUD"] .. "  " .. name) or "")
        
            -- Hide old buttons
            for _, btn in ipairs(profileButtons) do btn:Hide() end
            local selectionExists = false
            for _, name in ipairs(profiles) do
                if name == selectedProfileName then selectionExists = true; break end
            end
            if not selectionExists then selectedProfileName = nil end
        
            local yOffset = -4
            for i, pName in ipairs(profiles) do
                local btn = profileButtons[i]
                if not btn then
                    btn = CreateFrame("Button", nil, profileScrollContent, "UIPanelButtonTemplate")
                    btn:SetSize(270, 28)
                    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    fs:SetPoint("LEFT", btn, "LEFT", 8, 0)
                    fs:SetWidth(154)
                    fs:SetJustifyH("LEFT")
                    if fs.SetWordWrap then fs:SetWordWrap(false) end
                    btn.text = fs
                    local active = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                    active:SetPoint("RIGHT", btn, "RIGHT", -8, 0)
                    active:SetWidth(90)
                    active:SetJustifyH("RIGHT")
                    if active.SetWordWrap then active:SetWordWrap(false) end
                    btn.activeText = active
                
                    btn:SetScript("OnClick", function(self)
                        selectedProfileName = self.profileName
                        Options:UpdateProfileList()
                    end)
                    profileButtons[i] = btn
                end
                btn.profileName = pName
                btn:ClearAllPoints()
                btn:SetPoint("TOPLEFT", profileScrollContent, "TOPLEFT", 4, yOffset)
                btn.text:SetText(pName)
                btn.activeText:SetText(pName == ((OffhandCharDB and OffhandCharDB.activeProfile) or "Default")
                    and L["PROFILE_ACTIVE"] or "")
                Controls.SetChoiceSelected(btn, pName == selectedProfileName)
                if Offhand.SetTooltip then Offhand:SetTooltip(btn, pName) end
                btn:Show()
                yOffset = yOffset - profileRowHeight
            end
        
            profileScrollContent:SetHeight(math.max(profileScroll:GetHeight(), #profiles * profileRowHeight + 8))
            Controls.SetScrollOffset(profileScroll,
                profileScroll.GetVerticalScroll and profileScroll:GetVerticalScroll() or 0)
            local active = (OffhandCharDB and OffhandCharDB.activeProfile) or "Default"
            loadBtn:SetEnabled(selectedProfileName ~= nil and selectedProfileName ~= active)
            copyBtn:SetEnabled(selectedProfileName ~= nil and selectedProfileName ~= active)
            deleteBtn:SetEnabled(selectedProfileName ~= nil and selectedProfileName ~= (OffhandCharDB and OffhandCharDB.activeProfile) and selectedProfileName ~= "Default")
        end

        loadBtn:SetScript("OnClick", function()
            if selectedProfileName and Offhand.SetProfile then
                Offhand:SetProfile(selectedProfileName)
            end
        end)
        copyBtn:SetScript("OnClick", function()
            if selectedProfileName and Offhand.CopyProfile then
                local source = selectedProfileName
                local destination = (OffhandCharDB and OffhandCharDB.activeProfile) or "Default"
                Options:Confirm(string.format(L["PROFILE_COPY_CONFIRM"], destination, source), function()
                    if ((OffhandCharDB and OffhandCharDB.activeProfile) or "Default") == destination then
                        Offhand:CopyProfile(source)
                    end
                end)
            end
        end)
        deleteBtn:SetScript("OnClick", function()
            if selectedProfileName and Offhand.DeleteProfile then
                local name = selectedProfileName
                Options:Confirm(string.format(L["PROFILE_DELETE_CONFIRM"], name), function()
                    Offhand:DeleteProfile(name)
                    selectedProfileName = nil
                    Options:UpdateProfileList()
                end)
            end
        end)
        resetBtn:SetScript("OnClick", function()
            local name = (OffhandCharDB and OffhandCharDB.activeProfile) or "Default"
            Options:Confirm(string.format(L["PROFILE_RESET_SHARED_CONFIRM"], name), function()
                if ((OffhandCharDB and OffhandCharDB.activeProfile) or "Default") == name then
                    if Offhand.ResetConfig then Offhand:ResetConfig() end
                end
            end)
        end)
        local function CreateProfileFromInput(fromDefaults)
            local t = strtrim(createEditBox:GetText() or "")
            if t ~= "" and Offhand.CreateProfile then
                local success, err = Offhand:CreateProfile(t, fromDefaults)
                if success then
                    createEditBox:SetText("")
                    createEditBox:ClearFocus()
                    selectedProfileName = t
                    Options:UpdateProfileList()
                    for index, name in ipairs(Offhand:GetProfiles()) do
                        if name == t then
                            Controls.EnsureScrollVisible(profileScroll, (index - 1) * profileRowHeight + 4, 28)
                            break
                        end
                    end
                else
                    Offhand:Print("|cffff3333" .. tostring(err) .. "|r")
                end
            end
        end
        createBtn:SetScript("OnClick", function() CreateProfileFromInput(false) end)
        freshBtn:SetScript("OnClick", function() CreateProfileFromInput(true) end)
        createEditBox:SetScript("OnEnterPressed", function() CreateProfileFromInput(false) end)
        createEditBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    end

    -- ========================================================================
    -- TAB 5: FAQ & HELP
    -- ========================================================================
    local function MeasureHelpText(fontString, text)
        return Controls.MeasureWrappedText(fontString, text, 630)
    end

    local function FitHelpCard(card, body, text, reservedHeight, minimumHeight)
        local bodyHeight = MeasureHelpText(body, text)
        card:SetHeight(math.max(minimumHeight or 88, bodyHeight + (reservedHeight or 50)))
    end

    local helpOverview = CreateCard(tab5, L["HELP_OVERVIEW_TITLE"], 1)
    local overviewTop = Controls.GetCardContentTop(helpOverview, 32)
    local overviewBody = helpOverview:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    overviewBody:SetPoint("TOPLEFT", helpOverview, "TOPLEFT", 14, -overviewTop)
    overviewBody:SetWidth(634)
    if overviewBody.SetWordWrap then overviewBody:SetWordWrap(true) end
    overviewBody:SetJustifyH("LEFT")
    overviewBody:SetText(L["HELP_OVERVIEW_BODY"])
    FitHelpCard(helpOverview, overviewBody, L["HELP_OVERVIEW_BODY"], overviewTop + 56, 132)

    local onboardingHelpBtn = CreateFrame("Button", nil, helpOverview, "UIPanelButtonTemplate")
    onboardingHelpBtn:SetSize(190, 26)
    onboardingHelpBtn:SetPoint("BOTTOMLEFT", 14, 14)
    onboardingHelpBtn:SetText(L["POPUP_BTN_SETUP_GUIDE"])
    onboardingHelpBtn:SetScript("OnClick", function()
        if Offhand.Onboarding and Offhand.Onboarding.Open then Offhand.Onboarding:Open("GUIDE") end
    end)

    local wizardHelpBtn = CreateFrame("Button", nil, helpOverview, "UIPanelButtonTemplate")
    wizardHelpBtn:SetSize(190, 26)
    wizardHelpBtn:SetPoint("LEFT", onboardingHelpBtn, "RIGHT", 10, 0)
    wizardHelpBtn:SetText(L["BTN_AUTO_WIZARD"])
    wizardHelpBtn:SetScript("OnClick", function()
        if Offhand.Wizard and Offhand.Wizard.Open then Offhand.Wizard:Open() end
    end)

    local gatherHelpBtn = CreateFrame("Button", nil, helpOverview, "UIPanelButtonTemplate")
    gatherHelpBtn:SetSize(190, 26)
    gatherHelpBtn:SetPoint("LEFT", wizardHelpBtn, "RIGHT", 10, 0)
    gatherHelpBtn:SetText(L["BTN_OPEN_RECOVERY"])
    gatherHelpBtn:SetScript("OnClick", function()
        SwitchTab(5)
        ScrollToCard(recoveryCard)
    end)

    local helpCards = { helpOverview, recoveryCard }
    if not Offhand.isLegacyWrath and C_EditMode and C_EditMode.GetLayouts
        and Offhand.Mainhand and Offhand.Mainhand.GetOriginalLayoutBackup then
        local card = CreateCard(tab5, L.HUD_BACKUP_TITLE, 144)
        table.insert(helpCards, 2, card)
        local top = Controls.GetCardContentTop(card, 32)
        local body = card:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        body:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -top)
        body:SetWidth(630)
        body:SetWordWrap(true)
        body:SetJustifyH("LEFT")
        local function Action(index, label, callback)
            local button = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
            button:SetSize(202, 30)
            button:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 14 + index * 214, 12)
            button:SetText(label)
            button:SetScript("OnClick", callback)
            return button
        end
        local export = Action(0, L.HUD_BACKUP_EXPORT, function() Offhand:ShowHUDBackup() end)
        local restore = Action(1, L.HUD_BACKUP_RESTORE, function() Offhand.Mainhand:RequestOriginalHUD() end)
        Action(2, L.HUD_BACKUP_HOW, function() Offhand:ShowHUDBackupHelp() end)
        local function RefreshBackup()
            local saved = Offhand.Mainhand:GetOriginalLayoutBackup()
            local text = L.LAYOUT_NOTICE_pending
            if saved then
                local stamp = type(saved.capturedAt) == "number" and date and date("%Y-%m-%d %H:%M", saved.capturedAt)
                text = string.format(L.HUD_BACKUP_SAVED, saved.name, UnitName("player") or "?", stamp or L.HUD_BACKUP_UNDATED)
                    .. "\n" .. L.HUD_BACKUP_SCOPE
            end
            export:SetEnabled(saved ~= nil and Offhand.Mainhand:GetOriginalLayoutExport() ~= nil)
            restore:SetEnabled(saved ~= nil and C_EditMode.SetActiveLayout ~= nil)
            body:SetText(text)
            FitHelpCard(card, body, text, top + 56, 120)
        end
        RefreshBackup()
        card:SetScript("OnShow", function()
            local height = card:GetHeight()
            RefreshBackup()
            if height ~= card:GetHeight() then RestackTab(tab5, helpCards) end
        end)
    end
    if Offhand.SupportDiagnostics then
        local diagnostics = Offhand.SupportDiagnostics.Create(tab5, CreateCard, function(card)
            RestackTab(tab5, helpCards)
            ScrollToCard(card)
        end)
        table.insert(helpCards, #helpCards, diagnostics)
    end
    if Offhand.SetupVisuals and Offhand.SetupVisuals.AttachTour then
        local card = CreateCard(tab5, L.TOUR_TITLE, 1)
        Offhand.SetupVisuals:AttachTour(card, function()
            RestackTab(tab5, helpCards)
            ScrollToCard(card)
        end)
        helpCards[#helpCards + 1] = card
    end
    local helpTopics = { "SINGLE", "SETUP", "PANELS", "RECOVERY", "COMPANION", "COLD_LAUNCH", "EDIT_MODE", "WELCOME" }
    for _, topic in ipairs(helpTopics) do
        local title = L["HELP_" .. topic .. "_TITLE"]
        local text = L["HELP_" .. topic .. "_BODY"]
        if topic == "SINGLE" then text = text .. "\n\n" .. L.START_RESUME end
        local card = CreateCard(tab5, title, 1)
        local contentTop = Controls.GetCardContentTop(card, 34)
        local body = card:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        body:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -contentTop)
        body:SetWidth(630)
        if body.SetWordWrap then body:SetWordWrap(true) end
        body:SetJustifyH("LEFT")
        body:SetText(text)
        FitHelpCard(card, body, text, contentTop + 16, 88)
        helpCards[#helpCards + 1] = card
        if topic == "EDIT_MODE" and Offhand.isForever then
            function tab5.RefreshTransferHelp(show)
                local description = show and text .. "\n\n" .. HUDTransferText("helpBody") or text
                if description == body:GetText() then return end
                body:SetText(description)
                FitHelpCard(card, body, description, contentTop + 16, 88)
                RestackTab(tab5, helpCards)
            end
        end
    end

    do
        local cards = {alertsCard, card1_4, groupLootCard}
        if Offhand.isForever or Offhand.isRetail then
            cards[#cards + 1] = CreateLeaderToolsCard(hudTab, CreateCard)
        end
        if controllerCard then cards[#cards + 1] = controllerCard end
        RestackTab(hudTab, cards)
    end
    local tab1AllCards = {card1_1, manualCanvasCard, card1_3, card1_2, card2_3, motionCard, card1_5}
    local renderCard = Offhand.OptionsActions.CreateRenderScaleCard(tab1, CreateCard, CreateNativeSlider)
    if renderCard then tinsert(tab1AllCards, 2, renderCard) end
    function Options:RefreshDisplayCards(manualGeometryEnabled)
        manualCanvasCard.offhandHidden = not manualGeometryEnabled
        card1_2.offhandHidden = not manualGeometryEnabled
        SetShown(manualCanvasCard, manualGeometryEnabled)
        SetShown(card1_2, manualGeometryEnabled)
        local visibleTab1 = {}
        for _, card in ipairs(tab1AllCards) do
            if card == manualCanvasCard or card == card1_2 then
                if manualGeometryEnabled then visibleTab1[#visibleTab1 + 1] = card end
            else
                visibleTab1[#visibleTab1 + 1] = card
            end
        end
        RestackTab(tab1, visibleTab1)
        if tab1 == activePage then RefreshSectionShortcuts() end
    end
    RestackTab(tab1, tab1AllCards)
    RestackTab(tab2, {card2_1, card2_2, windowControlCard})
    if advancedCard then helpCards[#helpCards + 1] = advancedCard end
    RestackTab(tab5, helpCards)
    RefreshWindowCompatibility()
    configFrame:RegisterEvent("ADDON_LOADED")
    configFrame:SetScript("OnEvent", function(_, _, addonName)
        if alertsExtras.addons[addonName] or (transfer and (addonName == transfer.addon or (transfer.addons and transfer.addons[addonName]))) then
            RefreshWindowCompatibility()
        end
    end)
    do
        local appearanceCards = {card3_1, card3_2, card3_3, card3_4}
        local profileCards = {card4_1}
        if workspaceTab then
            local workspace = Offhand.WorkspaceOptions.Build({
                panels = workspaceTab, appearance = tab3, profiles = tab4,
            }, CreateCard, Options)
            local panelCards = {workspace.routing}
            function Options:OpenPanelLayout()
                if not configFrame:IsShown() then self:Open() end
                SwitchTab(6)
                ScrollToCard(workspace.routing)
            end
            if workspace.zones then
                panelCards[#panelCards + 1] = workspace.zones
                Options.OpenZoneEditor = workspace.openZones
            end
            if workspace.learning then panelCards[#panelCards + 1] = workspace.learning end
            if workspace.scanner then panelCards[#panelCards + 1] = workspace.scanner end
            panelCards[#panelCards + 1] = workspace.sizing
            panelCards[#panelCards + 1] = workspace.profiles
            local function RestackPanels()
                RestackTab(workspaceTab, panelCards)
            end
            if workspace.learning then workspace.learning.onSizingChanged = RestackPanels end
            if workspace.scanner then
                workspace.scanner.onSizingChanged = RestackPanels
                workspace.scanner.onInventoryOpened = function(inset)
                    if workspaceTab == activePage then ScrollToCard(workspace.scanner, inset) end
                end
            end
            workspace.routing.onSizingChanged = RestackPanels
            if workspace.zones then workspace.zones.onSizingChanged = RestackPanels end
            if workspace.sizing then
                workspace.sizing.onSizingChanged = function(expanded)
                    RestackPanels()
                    if expanded and workspaceTab == activePage then ScrollToCard(workspace.sizing) end
                end
            end
            appearanceCards[#appearanceCards + 1] = workspace.themes
            workspace.themes.onSizingChanged = function() RestackTab(tab3, appearanceCards) end
            workspace.profiles.onSizingChanged = function(expanded)
                RestackPanels()
                if expanded and workspaceTab == activePage then ScrollToCard(workspace.profiles) end
            end
            RestackPanels()
        end
        Options:StackCards(tab3, appearanceCards)
        Options:StackCards(tab4, profileCards)
    end

    -- ========================================================================
    -- BOTTOM ACTION BAR (Shared across tabs)
    -- ========================================================================
    local applyBtn = CreateFrame("Button", nil, configFrame, "UIPanelButtonTemplate")
    applyBtn:SetSize(150, 28)
    applyBtn:SetPoint("BOTTOMLEFT", 20, 14)
    applyBtn:SetText(L["BTN_REAPPLY"])
    applyBtn.uiPrimary = true
    applyBtn:SetScript("OnClick", function()
        Offhand:ApplyFullLayout()
        Offhand:Print(L["MSG_LAYOUT_APPLIED"])
    end)
    if Offhand.SetTooltip then
        Offhand:SetTooltip(applyBtn, L["BTN_APPLY_LAYOUT_TIP_TITLE"], L["BTN_APPLY_LAYOUT_TIP_DESC"])
    end

    local saveStatus = configFrame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    saveStatus:SetPoint("BOTTOM", configFrame, "BOTTOM", 0, 23)
    saveStatus:SetWidth(540)
    saveStatus:SetJustifyH("CENTER")
    saveStatus:SetText(L["SETTINGS_SAVED_LIVE"])
    configFrame.saveStatus = saveStatus

    local closePanelBtn = CreateFrame("Button", nil, configFrame, "UIPanelButtonTemplate")
    closePanelBtn:SetSize(150, 28)
    closePanelBtn:SetPoint("BOTTOMRIGHT", -34, 14)
    closePanelBtn:SetText(L["BTN_CLOSE"])
    closePanelBtn:SetScript("OnClick", function()
        Options:Close()
    end)
    if Offhand.SetTooltip then
        Offhand:SetTooltip(closePanelBtn, L["BTN_CLOSE"], L["SETTINGS_AUTOSAVE"])
    end

    local function RefreshTopologyBanner(bannerText)
        compAppBtn:Show()
        banner:ClearAllPoints()
        banner:SetPoint("TOPLEFT", 218, -94)
        banner:SetPoint("TOPRIGHT", -24, -94)
        banner:SetText(bannerText)
        local bannerHeight = math.max(24, banner.GetStringHeight and banner:GetStringHeight() or 24)
        local actionTop = 94 + bannerHeight + 8
        autoWizardBtn:ClearAllPoints()
        autoWizardBtn:SetPoint("TOPRIGHT", configFrame, "TOPRIGHT", -24, -actionTop)
        if configFrame.RefreshSearchBoxLayout then configFrame:RefreshSearchBoxLayout(actionTop) end
        optionsScrollFrame:ClearAllPoints()
        optionsScrollFrame:SetPoint("TOPLEFT", 218, -(actionTop + 38))
        optionsScrollFrame:SetPoint("BOTTOMRIGHT", -42, 52)
    end

    function Options:RefreshPanel()
        local incomplete = Offhand.IsSetupComplete and not Offhand:IsSetupComplete()
        autoWizardBtn:SetText(L[incomplete and "ONBOARD_CONTINUE_SETUP" or "BTN_AUTO_WIZARD"])
        if Offhand.SetTooltip then
            Offhand:SetTooltip(autoWizardBtn,
                L[incomplete and "ONBOARD_CONTINUE_SETUP_TIP_TITLE" or "BTN_AUTO_WIZARD_TIP_TITLE"],
                L[incomplete and "ONBOARD_CONTINUE_SETUP_TIP_DESC" or "BTN_AUTO_WIZARD_TIP_DESC"])
        end
        if not configFrame then return end
        if configFrame.reduceMotionCheck then
            configFrame.reduceMotionCheck:SetChecked(Offhand.SetupVisuals:IsMotionReduced())
        end
        local info = Options:DetectTopology()
        local bannerText
        if info.exactTopology then
            bannerText = info.description .. "\n|cffaaaaaa" .. L["EXACT_TOPOLOGY_LOCKED"] .. "|r"
            if info.workspaceRegions then
                local parts={string.format(L["COMPANION_WORKSPACES_SUMMARY"],info.gamePixelWidth,info.gamePixelHeight,#info.workspaceRegions)}
                for i,r in ipairs(info.workspaceRegions) do
                    parts[#parts+1]=string.format(L["COMPANION_WORKSPACE_REGION_LINE"],i,r.pixelWidth,r.pixelHeight)
                        ..(r.id==info.primaryWorkspaceRegion and L["COMPANION_PRIMARY_WORKSPACE"] or "")
                end
                bannerText=table.concat(parts,"\n").."\n|cffaaaaaa"..L["EXACT_TOPOLOGY_LOCKED"].."|r"
            end
        else
            bannerText = string.format(L["TAB_DISPLAY"] .. ": %s (%dx%d)",
                info.description, info.physWidth, info.physHeight)
        end
        RefreshTopologyBanner(bannerText)

        local manualMetrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
            and Offhand.Viewport:GetMetrics() or nil
        local manualDiag = Offhand.ManualCanvas and Offhand.ManualCanvas.GetDiagnostics
            and Offhand.ManualCanvas:GetDiagnostics() or nil
        if configFrame.manualCanvasStatus then
            if manualMetrics and manualMetrics.manualCanvas then
                configFrame.manualCanvasStatus:SetText(string.format(
                    L["MANUAL_CANVAS_MATCHED"],
                    tostring(manualMetrics.manualCanvasName or L["MANUAL_CANVAS_DEFAULT_NAME"]),
                    tostring(manualMetrics.manualCanvasState or "MATCH"),
                    manualMetrics.physicalWidth or 0, manualMetrics.physicalHeight or 0))
            elseif manualDiag and manualDiag.count > 0 then
                configFrame.manualCanvasStatus:SetText(string.format(
                    L["MANUAL_CANVAS_MISMATCH"],
                    manualMetrics and manualMetrics.physicalWidth or 0,
                    manualMetrics and manualMetrics.physicalHeight or 0))
            else
                configFrame.manualCanvasStatus:SetText(L["MANUAL_CANVAS_UNREMEMBERED"])
            end
        end
        configFrame.workspaceHeightControls:Refresh(manualMetrics)
        if configFrame.rememberCanvasBtn then
            configFrame.rememberCanvasBtn:SetEnabled(not info.exactTopology)
            if configFrame.rememberCanvasBtn.SetAlpha then
                configFrame.rememberCanvasBtn:SetAlpha(info.exactTopology and 0.55 or 1)
            end
        end

        seamSlider:UpdateText()
        configFrame.bottomControl:Refresh()

        local manualGeometryEnabled = not info.exactTopology
        Options:RefreshDisplayCards(manualGeometryEnabled)
        if configFrame.autoDetectBtn then
            configFrame.autoDetectBtn:SetEnabled(manualGeometryEnabled)
            if configFrame.autoDetectBtn.SetAlpha then
                configFrame.autoDetectBtn:SetAlpha(manualGeometryEnabled and 1 or 0.55)
            end
            if Offhand.SetTooltip then
                Offhand:SetTooltip(configFrame.autoDetectBtn, L["BTN_1CLICK_AUTOCONFIG_TIP_TITLE"],
                    L[manualGeometryEnabled and "BTN_1CLICK_AUTOCONFIG_TIP_DESC" or "EXACT_TOPOLOGY_AUTOCONFIG_TIP"])
            end
        end
        if configFrame.bezelNote then
            configFrame.bezelNote:SetText(manualGeometryEnabled and L["SLIDER_BEZEL_GAP_TIP_DESC"]
                or (L["SLIDER_BEZEL_GAP_TIP_DESC"] .. " " .. L["EXACT_TOPOLOGY_BEZEL_NOTE"]))
        end

        for _, control in ipairs({r169, r219, rFill, seamSlider, p36Btn, p50Btn, p55Btn}) do
            if control == seamSlider then Offhand.UIControls.SetSliderEnabled(control, manualGeometryEnabled)
            elseif control and control.SetEnabled then control:SetEnabled(manualGeometryEnabled) end
            if control and control.SetAlpha then control:SetAlpha(manualGeometryEnabled and 1 or 0.55) end
        end

        enableCheck:SetChecked((Offhand.db and Offhand.db.enabled) or false)
        laserCheck:SetChecked(Options:IsSeamGuideShown())
        rawMouseCheck:SetChecked((Offhand.db and Offhand.db.rawMouseInput ~= false) or false)
        worldTextCheck:SetChecked((Offhand.db and Offhand.db.worldTextCompensation ~= false) or false)
        speechBubbleCheck:SetChecked((Offhand.db and Offhand.db.speechBubbleCompensation ~= false) or false)
        worldTextSlider:UpdateText()
        card1_4:RefreshWorldTextPreview()
        speechBubbleSlider:UpdateText()

        for i, choice in ipairs(TopologyDetection.manualLayouts) do
            local radio = layoutRadios[i]
            radio:SetChecked(TopologyDetection.IsLayoutSelected(choice, Offhand.db))
            radio:SetEnabled(manualGeometryEnabled)
            if radio.SetAlpha then radio:SetAlpha(manualGeometryEnabled and 1 or 0.55) end
        end

        local aspect = (Offhand.db and Offhand.db.aspectRatioMode) or (manualMetrics and manualMetrics.arMode)
        r169:SetChecked(aspect == "16_9")
        r219:SetChecked(aspect == "21_9")
        rFill:SetChecked(aspect == "FILL")

        seamCheck:SetChecked((Offhand.db and Offhand.db.seamRedirect) or false)
        hideCloseCheck:SetChecked((Offhand.db and Offhand.db.hideWorkspaceCloseButtons == true) or false)
        hideMapMaximizeCheck:SetChecked((Offhand.db and Offhand.db.hideWorkspaceMapMaximizeButton == true) or false)
        if gamepadDragHandlesCheck then
            local showGamepadDragHandles = true
            if Offhand.Mainhand and Offhand.Mainhand.AreForeverGamepadDragHandlesShown then
                showGamepadDragHandles = Offhand.Mainhand:AreForeverGamepadDragHandlesShown()
            end
            gamepadDragHandlesCheck:SetChecked(showGamepadDragHandles)
        end
        if gamepadFocusBindingStatus then
            gamepadFocusBindingStatus:SetText(GamepadFocusBindingStatusText())
        end
        if mapMoveCheck then mapMoveCheck:SetChecked((Offhand.db and Offhand.db.preventMapCloseOnMove) or false) end
        panelCheck:SetChecked((Offhand.db and Offhand.db.independentWorkspacePanels) or false)
        escapeCheck:SetChecked((Offhand.db and Offhand.db.persistentWorkspacePanels ~= false) or false)
        reloadCheck:SetChecked((Offhand.db and Offhand.db.restoreWorkspaceOnReload ~= false) or false)
        forceCheck:SetChecked((Offhand.db and Offhand.db.forceDualOnSingle) or false)
        characterScaleSlider:UpdateText()
        if lockCheck then
            local lockSupported = not Offhand.isForever
            if Offhand.WorkspaceBehavior and Offhand.WorkspaceBehavior.IsLockSupported then
                lockSupported = Offhand.WorkspaceBehavior:IsLockSupported() == true
            end
            lockCheck:SetChecked(lockSupported
                and (Offhand.db and Offhand.db.lockWorkspaceWindows == true) or false)
            local lockTypes = Offhand.db and Offhand.db.lockedWorkspaceWindowTypes or nil
            lockMapCheck:SetChecked(not lockTypes or lockTypes.map ~= false)
            lockBagsCheck:SetChecked(not lockTypes or lockTypes.bags ~= false)
            lockCharacterCheck:SetChecked(not lockTypes or lockTypes.character ~= false)
            SetCheckboxEnabled(lockCheck, lockSupported)
            local lockChildrenEnabled = lockSupported
                and Offhand.db and Offhand.db.lockWorkspaceWindows == true
            SetCheckboxEnabled(lockMapCheck, lockChildrenEnabled)
            SetCheckboxEnabled(lockBagsCheck, lockChildrenEnabled)
            SetCheckboxEnabled(lockCharacterCheck, lockChildrenEnabled)
        end
        if motionCheck then
            motionCheck:SetChecked(Offhand.IsAntiShimmerEnabled and Offhand:IsAntiShimmerEnabled() or false)
        end
        if groupLootDirectionCheck then
            groupLootDirectionCheck:SetChecked(Offhand.db and Offhand.db.groupLootStackDirection == "DOWN" or false)
        end
        if advancedCheck then
            advancedCheck:SetChecked(Offhand.IsExperimentalForeverProfessionsMovementEnabled
                and Offhand:IsExperimentalForeverProfessionsMovementEnabled() or false)
        end
        if foreverLayoutStatus then
            local status = Offhand.HUD and Offhand.HUD.GetForeverEditModeLayoutStatus
                and Offhand.HUD:GetForeverEditModeLayoutStatus() or nil
            local name = status and status.preferredName or L["FOREVER_EDIT_MODE_LAYOUT_UNSET"]
            if status and status.preferredName and not status.preferredAvailable then
                name = string.format(L["FOREVER_EDIT_MODE_LAYOUT_MISSING_STATUS"], status.preferredName)
            end
            foreverLayoutStatus:SetText(string.format(L["FOREVER_EDIT_MODE_LAYOUT_LABEL"], name))
        end
        if mainhandLayoutStatus then
            local controllerLayout = Offhand.Mainhand and Offhand.Mainhand.IsControllerLayout
                and Offhand.Mainhand:IsControllerLayout()
            local canCreateController = controllerLayout and Offhand.Mainhand
                and Offhand.Mainhand.CanCreateControllerLayout
                and Offhand.Mainhand:CanCreateControllerLayout()
            if createLayout then
                local enabled = not controllerLayout or canCreateController
                createLayout:SetEnabled(enabled)
                createLayout:SetAlpha(enabled and 1 or 0.55)
            end
            local status = Offhand.Mainhand and Offhand.Mainhand.GetLayoutStatus
                and Offhand.Mainhand:GetLayoutStatus() or nil
            local name = controllerLayout and (canCreateController
                    and L["MAINHAND_LAYOUT_GAMEPAD_STATUS"] or L["MAINHAND_LAYOUT_GAMEPAD_FAILED"])
                or status and status.deferred and L["MAINHAND_LAYOUT_DEFERRED"]
                or (status and status.configured and status.generatedName
                    or L["MAINHAND_LAYOUT_UNSET"])
            if not controllerLayout and status and status.configured and not status.deferred
                and not status.currentGeometry then
                name = string.format(L["MAINHAND_LAYOUT_STALE"], tostring(name))
            end
            mainhandLayoutStatus:SetText(string.format(L["MAINHAND_LAYOUT_STATUS"], tostring(name)))
        end

        local curTheme = (Offhand.db and Offhand.db.theme) or "CLASSIC"
        rClassic:SetChecked(curTheme == "CLASSIC")
        rSlate:SetChecked(curTheme == "BLIZZARD_SLATE")
        rTinker:SetChecked(curTheme == "GNOMISH_TINKER")
        rObsidian:SetChecked(curTheme == "OBSIDIAN")
        rPitchBlack:SetChecked(curTheme == "PITCH_BLACK")

        if Options.UpdateUserMediaControls then
            Options:UpdateUserMediaControls()
        end

        bezelSlider:UpdateText()
        alphaSlider:UpdateText()
        hudSlider:UpdateText()
        RefreshMapScaleControls()

        if Options.UpdateProfileList then
            Options:UpdateProfileList()
        end

        if Offhand.WorkspaceOptions then Offhand.WorkspaceOptions:Refresh() end

        RefreshWindowCompatibility()
        if Options.UpdateOBSCard then
            Options:UpdateOBSCard()
        end
        Options:UpdateCardThemes()
        Offhand:ApplyFullLayout()
    end

    -- Canvas persistence may restore this frame by calling Show() directly,
    -- bypassing Options:Open(). Always resync checkbox/radio state from the
    -- live profile so a stale construction-time checkbox cannot invert a click.
    configFrame:SetScript("OnShow", function()
        Controls.FitDialog(configFrame, Offhand.Viewport and Offhand.Viewport:GetMetrics())
        Options:RefreshPanel()
    end)

    CreateSettingsSearch(configFrame, optionsScrollChild, tabConfig, registeredCards, function(height, entering)
        if height then
            if entering then tabScrollOffsets[currentTab] = optionsScrollFrame:GetVerticalScroll() end
            activePage:Hide()
            optionsScrollChild:SetHeight(height)
        else
            activePage:Show()
            optionsScrollChild:SetHeight(activePage:GetHeight())
        end
        if optionsScrollFrame.UpdateScrollChildRect then optionsScrollFrame:UpdateScrollChildRect() end
        Controls.SetScrollOffset(optionsScrollFrame, height and 0 or tabScrollOffsets[currentTab] or 0)
    end, function(tabIndex, card)
        SwitchTab(tabIndex)
        local function RevealCard()
            if configFrame:IsShown() and currentTab == tabIndex and not configFrame.settingsSearchResults:IsShown() then
                ScrollToCard(card)
            end
        end
        if C_Timer and C_Timer.After then
            -- Give the scroll frame a layout pass after swapping results for the page.
            C_Timer.After(0, RevealCard)
        else
            RevealCard()
        end
    end)
    SwitchTab(currentTab or 1)
    Options:UpdateCardThemes()
    configFrame:Hide()
    return configFrame
end

function Options:ShowPanelLayout()
    self:CreateFloatingPanel()
    if self.OpenPanelLayout then self:OpenPanelLayout() end
end

function Options:ShowMapSettings()
    self:CreateFloatingPanel()
    self:OpenMapSettings()
end

function Options:ShowAddonBrowser()
    local panel = self:CreateFloatingPanel()
    if not panel.OpenAddonBrowser then return end
    if not panel:IsShown() then self:Open() end
    if panel.addonToolsDialog then panel.addonToolsDialog:Hide() end
    panel.OpenAddonBrowser(true)
end

function Options:Open(showSeamGuide)
    if Offhand.Wizard and Offhand.Wizard.Close then
        Offhand.Wizard:Close()
    end
    local panel = self:CreateFloatingPanel()
    if panel:IsShown() and not showSeamGuide then
        panel:Hide()
        return
    end

    local m = Offhand.Viewport and Offhand.Viewport:GetMetrics()
    local panelScale = Controls.FitDialog(panel, m)
    if m and m.gameWidth and m.gameWidth > 0 then
        local cx = (m.gameLeft + m.gameRight) / 2
        local cy = (m.gameBottom + m.gameTop) / 2
        panel:ClearAllPoints()
        panel:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx / panelScale, cy / panelScale)
    else
        panel:ClearAllPoints()
        panel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end

    self:RefreshPanel()
    panel:Show()

    if showSeamGuide then
        self:ShowSeamGuide(Offhand.db and Offhand.db.deckWidthRatio)
        if configFrame and configFrame.laserCheck then
            configFrame.laserCheck:SetChecked(true)
        end
    end
end

function Options:Close()
    self:HideSeamGuide()
    if configFrame then
        configFrame:Hide()
    end
end

--

function Offhand:InitializeOptions()
    -- Options ready
end



