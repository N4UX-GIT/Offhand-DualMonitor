-- Account-wide release notes and a copyable link to the verified Store release.
local _, Offhand = ...
local L, Controls = Offhand.L, Offhand.UIControls
local WhatsNew = {}
Offhand.WhatsNew = WhatsNew

-- The paired Companion and the version published in Microsoft Store can differ.
-- See docs/ADDON-RELEASE-NOTICES.md before updating either value.
local storeVersion = "2.1.9-beta.4"
local releases = {
    ["2.1.5-beta.56"] = { pages = {"SETUP", "HELP", "COMPANION"}, prefix = "WHATS_NEW_56_",
        foreverPages = {"MAP", "HELP", "FOREVER", "COMPANION"},
        retailPages = {"SETUP", "HELP", "RETAIL", "COMPANION"} },
    ["2.1.5-beta.55"] = { pages = {"SUMMARY"}, prefix = "WHATS_NEW_54_",
        foreverPages = {"HUD", "SCALE", "ADDONS", "WINDOWS", "PLACEMENT"},
        pageKeys = { SCALE = "WHATS_NEW_55_RECOVERY", PLACEMENT = "WHATS_NEW_55_PLACEMENT" } },
    ["2.1.5-beta.54"] = { pages = {"SUMMARY"}, prefix = "WHATS_NEW_54_",
        foreverPages = {"HUD", "SCALE", "ADDONS", "WINDOWS"} },
    ["2.1.5-beta.53"] = { pages = {"REGIONS"}, prefix = "WHATS_NEW_53_",
        foreverPages = {"REGIONS", "DPP"} },
    ["2.1.5-beta.52"] = { pages = {"COMPANION"}, prefix = "WHATS_NEW_52_",
        retailPages = {"RETAIL", "PAIR", "SWITCH", "COMPANION"},
        foreverPages = {"FOREVER", "PAIR", "SWITCH", "DPP", "FIXES", "COMPANION"} },
    ["2.1.5-beta.51"] = { pages = {"ADDONS"}, prefix = "WHATS_NEW_51_",
        foreverPages = {"LAYOUTS", "DISPLAYS", "HUD", "PROFILES", "ADDONS", "FOREVER", "BAGS"} },
    ["2.1.5-beta.50"] = { pages = {"SETUP", "ADDONS", "GAMEPAD", "HUD", "COMPANION"}, prefix = "WHATS_NEW_50_" },
    ["2.1.5-beta.49"] = { pages = {"FOREVER", "HUD", "GAMEPAD"}, prefix = "WHATS_NEW_49_" },
    ["2.1.5-beta.48"] = { pages = {"FOREVER", "MANUAL", "SETTINGS"}, prefix = "WHATS_NEW_48_" },
    ["2.1.5-beta.47"] = { pages = {"ADDONS", "ALERTS", "FIXES", "COMPANION"},
        coaPage = "COA", prefix = "WHATS_NEW_47_" },
    ["2.1.5-beta.46"] = { pages = {"ADDONS", "ALERTS", "LEADER", "FIXES"},
        coaPage = "COA", prefix = "WHATS_NEW_46_" },
    ["2.1.5-beta.45"] = { pages = {"ADDONS", "MAPS", "PANELS", "INTEGRATIONS",
        "COMPANION", "SETUP", "CHAT_BAGS", "ADDON_FIXES"}, prefix = "WHATS_NEW_45_" },
    ["2.1.5-beta.44"] = { highlights = "WHATS_NEW_BETA44",
        notes = "https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.5-beta.44-r2" },
    ["2.1.5-beta.43"] = { highlights = "WHATS_NEW_BETA43" },
    ["2.1.5-beta.42"] = { highlights = "WHATS_NEW_BETA42", companion = "2.1.9-beta.4" },
    ["2.1.5-beta.41"] = { highlights = "WHATS_NEW_BETA41" },
    ["2.1.5-beta.40"] = { highlights = "WHATS_NEW_BETA40", companion = "2.1.9-beta.3",
        companionNote = "WHATS_NEW_BETA40_COMPANION" },
    ["2.1.5-beta.39"] = { highlights = "WHATS_NEW_BETA39", highlightsOnly = true },
    ["2.1.5-beta.38"] = { highlights = "WHATS_NEW_BETA38", companion = "2.1.9-beta.2",
        companionNote = "WHATS_NEW_BETA38_COMPANION" },
    ["2.1.5-beta.37"] = { highlights = "WHATS_NEW_BETA37", companion = "2.1.9-beta.1",
        companionNote = "WHATS_NEW_BETA37_COMPANION" },
    ["2.1.5-beta.36"] = { highlights = "WHATS_NEW_BETA36" },
    ["2.1.5-beta.35"] = { highlights = "WHATS_NEW_BETA35", notes = "https://www.curseforge.com/wow/addons/offhand/files" },
    ["2.1.5-beta.34"] = { highlights = "WHATS_NEW_BETA34", companion = "2.1.9-beta.1" },
    ["2.1.5-beta.33"] = { highlights = "WHATS_NEW_BETA33" },
    ["2.1.5-beta.32"] = { highlights = "WHATS_NEW_BETA32", companion = "2.1.7" },
}
local releasesUrl = "https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v"
local dialog

local function Compare(actual, expected)
    return Offhand.Viewport:CompareReleaseVersions(actual, expected)
end

local function CoAPage(release)
    if release and release.coaPage and Offhand.API and Offhand.API.IsCoAClient
        and Offhand.API.IsCoAClient() then return release.coaPage end
end

function WhatsNew:HasUnseenRelease()
    local current = Offhand.fullVersion
    if type(OffhandDB) ~= "table" or type(current) ~= "string" or current == "" then return false end
    local seen = OffhandDB.lastSeenRelease
    if seen == current then
        return OffhandDB.lastSeenCoARelease ~= current and CoAPage(releases[current]) ~= nil
    end
    local order = Compare(current, seen)
    return order == nil or order > 0
end

local function LegacyMessage(release)
    local lines = { L[release and release.highlights or "WHATS_NEW_FALLBACK"] }
    if release and not release.highlightsOnly then
        lines[#lines + 1] = release.companion
            and L[release.companionNote or "WHATS_NEW_COMPANION_PAIRED"]:format(release.companion)
            or L["WHATS_NEW_COMPANION_UNCHANGED"]
    end

    return table.concat(lines, "\n\n")
end

local function WindowsSpanVersion()
    local bridge = _G.OffhandCompanionTopology
    local version
    if bridge == nil then
        -- Addon updates can replace the generated file with the packaged stub.
        version = OffhandDB and OffhandDB.lastWindowsSpanVersion
    elseif type(bridge) == "table" and (bridge.companionPlatform == nil or bridge.companionPlatform == "Windows") then
        -- Linux reports a protocol compatibility version on a separate release track.
        version = bridge.companionVersion
    end
    if type(version) ~= "string" or #version > 40 then return end
    local normalized = version:lower()
    if normalized:match("^v?%d+%.%d+%.%d+$") or normalized:match("^v?%d+%.%d+%.%d+%-beta%.%d+$") then
        return version
    end
end

function WhatsNew:RememberSpanWriter()
    -- Capture even after dismissal or during onboarding. A different platform
    -- or an unreadable new handoff invalidates the previous Windows hint.
    if OffhandDB and _G.OffhandCompanionTopology ~= nil then
        OffhandDB.lastWindowsSpanVersion = WindowsSpanVersion()
    end
end

local function CompanionSuggestion()
    local lastUsed = WindowsSpanVersion()
    if not lastUsed then return end
    if (Compare(Offhand.fullVersion, "2.1.5-beta.52") or -1) >= 0 then
        local paired = Offhand.companionFullVersion
        if Compare(lastUsed, paired) == -1 then
            return L.WHATS_NEW_SPAN_VERSION:format(lastUsed, paired, L.WHATS_NEW_UPDATES)
        end
    else
        -- Archived notices only advertised a confirmed Microsoft Store release.
        return nil, Compare(lastUsed, storeVersion) == -1
    end
end

local function FitReader(f, inner, top, limit)
    if f.pages then
        f.heading:SetPoint("TOPLEFT", f, "TOPLEFT", 24, -top)
        top = top + Controls.FitCompactParagraph(f.heading, f.heading:GetText(), inner) + 8
    end
    local footer = 56
    if f.pages then
        local navWidth = math.floor(inner * .30)
        f.previous:SetWidth(navWidth)
        f.next:SetWidth(navWidth)
        f.progress:SetWidth(inner - 2 * navWidth - 8)
        local function LabelWidth(button)
            return Controls.MeasureSingleLine(button.GetFontString and button:GetFontString(), button:GetText())
        end
        local labelWidth = math.max(LabelWidth(f.updateButton), LabelWidth(f.notesButton))
        local actionWidth = math.min(math.floor((inner - 8) / 2), math.max(96, labelWidth + 20))
        local actionHeight = labelWidth > actionWidth - 10 and 40 or 30
        f.updateButton:SetSize(actionWidth, actionHeight)
        f.notesButton:SetSize(actionWidth, actionHeight)
        footer = footer + actionHeight + 8
    end
    if f.link:IsShown() then
        f.link:SetWidth(inner)
        f.link:SetPoint("BOTTOM", f, "BOTTOM", 0, footer - 4)
        footer = footer + 34 + Controls.FitCompactParagraph(f.copyHint, L.WHATS_NEW_COPY_HINT, inner)
    end
    local textWidth = inner
    local textHeight = Controls.FitCompactParagraph(f.body, f.body:GetText(), textWidth)
    local available = math.max(60, limit - top - footer)
    if textHeight > available then
        textWidth = inner - 22
        textHeight = Controls.FitCompactParagraph(f.body, f.body:GetText(), textWidth)
    end
    local height = math.min(textHeight, available)
    f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 24, -top)
    f.scroll:SetSize(textWidth, height)
    f.scrollChild:SetSize(textWidth, textHeight)
    Controls.SetScrollOffset(f.scroll, f.scroll:GetVerticalScroll())
    local bar = f.scroll.ScrollBar or _G.OffhandWhatsNewScrollScrollBar
    if bar then
        if textHeight > height then bar:Show() else bar:Hide() end
    end
    return top + height + footer
end

local function FitChooser(chooser, inner, top)
    for _, button in ipairs(chooser.platforms) do
        button:SetWidth(inner)
        button:SetPoint("TOP", chooser, "TOP", 0, -top)
        top = top + button:GetHeight() + 6
    end
    chooser.hint:SetPoint("TOPLEFT", chooser, "TOPLEFT", 24, -top)
    top = top + Controls.FitCompactParagraph(chooser.hint, L.WHATS_NEW_PLATFORM_HINT, inner)
    if chooser.link:IsShown() then
        chooser.link:SetWidth(inner)
        chooser.link:SetPoint("TOP", chooser, "TOP", 0, -top - 6)
        top = top + 6 + chooser.link:GetHeight()
    end
    return top + 10 + chooser.back:GetHeight() + 14
end

local function Fit(f, metrics)
    local choosing = f.chooser:IsShown()
    local gameWidth = metrics and metrics.gameWidth or UIParent:GetWidth()
    local gameHeight = metrics and metrics.gameHeight or UIParent:GetHeight()
    local width = choosing and 380 or f.pages and 580 or 560
    if choosing or f.pages then width = math.max(340, math.min(width, gameWidth - 32)) end
    f:SetWidth(width)
    local inner = width - 48
    f.title:SetText(choosing and L.WHATS_NEW_UPDATES or L.WHATS_NEW_TITLE:format(Offhand.fullVersion))
    local top = 20 + Controls.FitCompactParagraph(f.title, f.title:GetText(), inner - 28) + 12
    local limit = gameHeight - 32
    if choosing then
        f:SetHeight(FitChooser(f.chooser, inner, top))
    else
        f:SetHeight(FitReader(f, inner, top, limit - (f.readerInset or 0)))
    end
    local scale = Controls.FitDialog(f, metrics)
    local left, bottom = 0, 0
    if metrics and metrics.isSpanned then
        left, bottom = metrics.gameLeft or 0, metrics.gameBottom or 0
    end
    local spare = math.max(0, limit - f:GetHeight() * scale)
    local inset = spare / 2
    if f.pages and not choosing then
        -- Center the first page; grow upward from its footer on subsequent pages.
        f.readerInset = f.readerInset or inset
        inset = math.min(spare, f.readerInset)
    end
    f:ClearAllPoints()
    f:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", (left + gameWidth / 2) / scale,
        (bottom + 16 + inset) / scale)
end

local function Metrics()
    return Offhand.Viewport:GetMetrics()
end

local function SelectLink(link, url)
    link:SetText(url)
    link:Show()
    if not Offhand:IsGamepadUIEnabled() then
        link:SetFocus()
        link:HighlightText()
    end
end

local function Focus(f, button)
    if f.focused then
        f.focused.uiFocus = nil
        Controls.StyleSurface(f.focused, "button")
    end
    f.focused = button
    if button then
        button.uiFocus = true
        Controls.StyleSurface(button, "button")
    end
end

local function SetPage(f, page, metrics)
    local release = f.release
    local pages = f.pages
    f.page = page
    local reminder = pages and pages[page] == "SPAN_VERSION"
    local message
    if pages then
        if reminder then
            f.heading:SetText(L.WHATS_NEW_SPAN_VERSION_TITLE)
            message = f.spanReminder
        else
            local key = release.pageKeys and release.pageKeys[pages[page]] or release.prefix .. pages[page]
            f.heading:SetText(L[key .. "_TITLE"])
            message = L[key .. "_BODY"]
        end
        f.progress:SetText(L.WHATS_NEW_PAGE_COUNT:format(page, #pages))
        f.previous:SetEnabled(page > 1)
        f.next:SetText(page == #pages and L.WHATS_NEW_DONE or L.WHATS_NEW_NEXT)
    else
        message = LegacyMessage(release)
    end
    f.updateButton.uiPrimary = reminder or f.suggestStore or nil
    Controls.StyleSurface(f.updateButton, "button")
    if f.suggestStore and (pages and pages[page] == "COMPANION" or not pages and not (release and release.highlightsOnly)) then
        message = message .. "\n\n" .. L.WHATS_NEW_COMPANION_CHECK
    end
    f.body:SetText(message)
    f.link:ClearFocus()
    f.link:Hide()
    f.copyHint:Hide()
    Controls.SetScrollOffset(f.scroll, 0)
    Fit(f, metrics)
    if f.focused == f.previous and page == 1 then Focus(f, f.next) end
end

local function Turn(f, delta)
    local dest = f.page + delta
    if dest >= 1 and dest <= #f.pages then SetPage(f, dest, Metrics()) end
end

local function CycleFocus(f, delta)
    local choosing = f.chooser:IsShown()
    local order = choosing and f.chooser.order or {f.previous, f.next, f.updateButton, f.notesButton}
    local index = delta > 0 and 0 or 1
    for i, button in ipairs(order) do if button == f.focused then index = i; break end end
    repeat index = (index - 1 + delta) % #order + 1 until choosing or index ~= 1 or f.page > 1
    Focus(f, order[index])
end

local function ScrollPage(f, direction)
    local amount = math.max(36, f.scroll:GetHeight() - 20)
    Controls.SetScrollOffset(f.scroll, f.scroll:GetVerticalScroll() + direction * amount)
end

local function Activate(f)
    (f.focused or f.next):Click()
end

local function CloseGuide()
    WhatsNew:Dismiss()
end

local function CloseChooser(f)
    f.chooser.link:ClearFocus()
    f.chooser:Hide()
    f.reader:Show()
    Focus(f, f.updateButton)
    if f.SetPropagateKeyboardInput then
        f:EnableKeyboard(f.pages ~= nil)
        if f.EnableGamePadButton then f:EnableGamePadButton(f.pages ~= nil) end
    end
    Fit(f, Metrics())
end

local function NavigationAction(f, key)
    local choosing = f.chooser:IsShown()
    if not f:IsShown() or not (f.pages or choosing) or Offhand:IsBlizzardInputReserved()
        or GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() or f.link.HasFocus and f.link:HasFocus()
        or choosing and f.chooser.link.HasFocus and f.chooser.link:HasFocus()
        or IsControlKeyDown and IsControlKeyDown() or IsAltKeyDown and IsAltKeyDown()
        or key:sub(1, 3) == "PAD" and not Offhand:IsGamepadUIEnabled() then return end
    if key == "TAB" then return CycleFocus, IsShiftKeyDown and IsShiftKeyDown() and -1 or 1 end
    if key == "PADDLEFT" or key == "PADDRIGHT" then return CycleFocus, key == "PADDLEFT" and -1 or 1 end
    if choosing then
        if key == "ESCAPE" or key == "PAD2" then return CloseChooser end
        if key == "PADDUP" or key == "PADDDOWN" then return CycleFocus, key == "PADDUP" and -1 or 1 end
        if key == "PAD1" or key == "SPACE" or key == "ENTER" then return Activate end
        return
    end
    if key == "PADLSHOULDER" or (key == "LEFT" and f.focused) then return Turn, -1 end
    if key == "PADRSHOULDER" or (key == "RIGHT" and f.focused) then return Turn, 1 end
    if key == "PAGEUP" or key == "PADDUP" then return ScrollPage, -1 end
    if key == "PAGEDOWN" or key == "PADDDOWN" then return ScrollPage, 1 end
    if key == "PAD1" or ((key == "SPACE" or key == "ENTER") and f.focused) then return Activate end
    if key == "PAD2" or key == "ESCAPE" then return CloseGuide end
end

function WhatsNew:Dismiss()
    if not dialog or not dialog:IsShown() then return end
    if self:HasUnseenRelease() then
        OffhandDB.lastSeenRelease = Offhand.fullVersion
        if dialog.coaPage then
            OffhandDB.lastSeenCoARelease = Offhand.fullVersion
        end
    end
    local afterDismiss = self.afterDismiss
    self:Interrupt()
    if afterDismiss then C_Timer.After(0, afterDismiss) end
end

function WhatsNew:IsShown()
    return dialog and dialog:IsShown() or Offhand.ScaleRecovery and Offhand.ScaleRecovery:IsShown()
end

function WhatsNew:Interrupt()
    self.afterDismiss = nil
    if dialog and dialog:IsShown() then dialog:Hide() end
    if Offhand.ScaleRecovery then Offhand.ScaleRecovery:Interrupt() end
end

local recoveryChoices = { OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT = true, OFFHAND_FOREVER_RESTORE_LAYOUT = true }
local nativeRecovery, displayOffer
local function RecoveryChoiceVisible()
    local card = Offhand._gamepadSafePopup
    return nativeRecovery and nativeRecovery:IsShown()
        or displayOffer and displayOffer:IsShown()
        or card and (recoveryChoices[card.popupKey] or card.popupKey == "OFFHAND_MAINHAND_LAYOUT_RELOAD")
            and card:IsShown()
end

-- The linked HUD offer is created on demand and may use either popup host.
function WhatsNew:DisplayOfferChanged(frame, shown)
    if shown then displayOffer = frame
    elseif displayOffer == frame then displayOffer = nil end
    self:RefreshForeverRecovery()
end

function WhatsNew:RefreshForeverRecovery()
    local pending = Offhand.HUD and Offhand.HUD.foreverMismatchConfirmationPending
    if RecoveryChoiceVisible() or (pending and self.afterDismiss) then
        self.afterRecovery = self.afterDismiss or self.afterRecovery
        self:Interrupt()
    elseif not pending and self.afterRecovery then
        local resume = self.afterRecovery
        self.afterRecovery = nil
        -- The native popup can hide before its hardware-click callback finishes.
        -- Re-enter the normal login checks on the next frame with fresh state.
        C_Timer.After(0, resume)
    end
end

for key in pairs(recoveryChoices) do
    local choice = StaticPopupDialogs and StaticPopupDialogs[key]
    if choice then
        choice.OnShow = function(frame)
            nativeRecovery = frame
            WhatsNew:RefreshForeverRecovery()
        end
        choice.OnHide = function(frame)
            if nativeRecovery == frame then nativeRecovery = nil end
            WhatsNew:RefreshForeverRecovery()
        end
    end
end

local function CreateDialog()
    local f = CreateFrame("Frame", "OffhandWhatsNewFrame", UIParent,
        not Offhand.isLegacyWrath and "BackdropTemplate" or nil)
    f:SetSize(560, 300)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f.uiSetupSurface = true
    Controls.RegisterDialog(f)

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)
    close:SetScript("OnClick", function() WhatsNew:Dismiss() end)

    local title = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 24, -20)
    title:SetJustifyH("LEFT")
    f.title = title

    local reader = CreateFrame("Frame", nil, f)
    reader:SetPoint("TOPLEFT", f, "TOPLEFT")
    reader:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT")
    f.reader = reader
    local heading = reader:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    heading:SetJustifyH("LEFT")
    f.heading = heading
    local scroll = CreateFrame("ScrollFrame", "OffhandWhatsNewScroll", reader, "UIPanelScrollFrameTemplate")
    scroll:SetSize(490, 1)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(490, 1)
    scroll:SetScrollChild(child)
    Controls.EnableWheelScroll(scroll)
    f.scroll, f.scrollChild = scroll, child
    local body = child:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    body:SetPoint("TOPLEFT", child, "TOPLEFT")
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    if body.SetWordWrap then body:SetWordWrap(true) end
    if body.SetNonSpaceWrap then body:SetNonSpaceWrap(true) end
    f.body = body

    local function Button(label, point, x, action, parent)
        parent = parent or reader
        local button = Controls.CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
        button:SetSize(160, 30)
        button:SetPoint(point, parent, point, x, 14)
        button:SetText(label)
        button:SetScript("OnClick", action)
        return button
    end
    local chooser = CreateFrame("Frame", nil, f)
    f.chooser = chooser
    chooser:SetPoint("TOPLEFT", f, "TOPLEFT")
    chooser:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT")
    chooser.hint = chooser:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    chooser.hint:SetJustifyH("LEFT")
    chooser.hint:SetText(L.WHATS_NEW_PLATFORM_HINT)
    chooser.link = Controls.CreateFrame("EditBox", nil, chooser, "InputBoxTemplate")
    chooser.link:SetHeight(24)
    chooser.link:SetScript("OnEscapePressed", chooser.link.ClearFocus)
    chooser.link:SetScript("OnEnterPressed", chooser.link.ClearFocus)
    chooser.link:SetScript("OnTabPressed", function(self)
        self:ClearFocus()
        CycleFocus(f, IsShiftKeyDown and IsShiftKeyDown() and -1 or 1)
    end)
    chooser.platforms, chooser.order = {}, {}
    local platforms = Offhand.companionPlatforms or {
        {label = "Windows · Microsoft Store", url = Offhand.companionStoreUrl},
        {label = "Linux · GitHub", url = "https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/main/Companion/Linux#install"},
    }
    for _, platform in ipairs(platforms) do
        local button = Button(platform.label, "TOP", 0, function(self)
            Focus(f, self)
            SelectLink(chooser.link, platform.url)
            Fit(f, Metrics())
        end, chooser)
        chooser.platforms[#chooser.platforms + 1] = button
        chooser.order[#chooser.order + 1] = button
    end
    chooser.back = Button(L.BTN_BACK, "BOTTOM", 0, function() CloseChooser(f) end, chooser)
    table.insert(chooser.order, chooser.back)
    chooser:Hide()
    f.updateButton = Button(L.WHATS_NEW_UPDATES, "BOTTOMLEFT", 24, function()
        f.link:ClearFocus()
        chooser.link:ClearFocus()
        chooser.link:Hide()
        reader:Hide()
        chooser:Show()
        Fit(f, Metrics())
        Focus(f, chooser.platforms[1])
        if f.SetPropagateKeyboardInput then
            f:EnableKeyboard(true)
            if f.EnableGamePadButton then f:EnableGamePadButton(true) end
        end
    end)
    f.notesButton = Button(L["WHATS_NEW_NOTES_LINK"], "BOTTOM", 0, function()
        local release = releases[Offhand.fullVersion]
        SelectLink(f.link, release and release.notes or releasesUrl .. Offhand.fullVersion)
        f.copyHint:Show()
        Fit(f, Metrics())
    end)
    f.close = Button(L["BTN_CLOSE"], "BOTTOMRIGHT", -24, function() WhatsNew:Dismiss() end)
    f.previous = Button(L.WHATS_NEW_PREVIOUS, "BOTTOMLEFT", 24, function() Turn(f, -1) end)
    f.next = Button(L.WHATS_NEW_NEXT, "BOTTOMRIGHT", -24, function()
        if f.page == #f.pages then WhatsNew:Dismiss() else Turn(f, 1) end
    end)
    local progress = reader:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    progress:SetPoint("BOTTOM", f, "BOTTOM", 0, 22)
    f.progress = progress

    local link = Controls.CreateFrame("EditBox", nil, reader, "InputBoxTemplate")
    link:SetSize(512, 24)
    link:SetPoint("BOTTOM", 0, 52)
    link:SetScript("OnEscapePressed", link.ClearFocus)
    link:SetScript("OnEnterPressed", link.ClearFocus)
    link:SetScript("OnTabPressed", function(self)
        self:ClearFocus()
        if f.pages then CycleFocus(f, IsShiftKeyDown and IsShiftKeyDown() and -1 or 1) end
    end)
    f.link = link
    local hint = reader:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hint:SetPoint("BOTTOMLEFT", link, "TOPLEFT", 0, 4)
    hint:SetJustifyH("LEFT")
    hint:SetText(L["WHATS_NEW_COPY_HINT"])
    Controls.FitCompactParagraph(hint, L["WHATS_NEW_COPY_HINT"], 512)
    f.copyHint = hint
    f:SetScript("OnHide", function()
        link:ClearFocus()
        chooser.link:ClearFocus()
        chooser:Hide()
        Focus(f, nil)
    end)
    if f.SetPropagateKeyboardInput then
        local function Dispatch(self, key)
            if InCombatLockdown() then return end
            local action, direction = NavigationAction(self, key)
            self:SetPropagateKeyboardInput(action == nil)
            if action then action(self, direction) end
        end
        f:SetScript("OnKeyDown", Dispatch)
        if f.EnableGamePadButton then f:SetScript("OnGamePadButtonDown", Dispatch) end
    end
    f:RegisterEvent("DISPLAY_SIZE_CHANGED")
    f:RegisterEvent("UI_SCALE_CHANGED")
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:SetScript("OnEvent", function(self, event)
        if not self:IsShown() then return end
        if event == "PLAYER_REGEN_DISABLED" then
            if not self.pages and not self.chooser:IsShown() then return end
            local resume = WhatsNew.afterDismiss
            WhatsNew:Interrupt()
            if resume then Offhand:RunOrQueueCombat(resume) end
        else
            self.readerInset = nil
            Fit(self, Metrics())
        end
    end)
    f:Hide()
    return f
end

function WhatsNew:Open(metrics)
    if Offhand.ScaleRecovery and Offhand.ScaleRecovery:IsShown() then return false end
    local release = releases[Offhand.fullVersion]
    if RecoveryChoiceVisible() or Offhand:IsBlizzardInputReserved()
        or release and release.pages and InCombatLockdown() then return false end
    if dialog and dialog:IsShown() then return true end
    dialog = dialog or CreateDialog()
    Controls.StyleSurface(dialog, "window")
    dialog.release = release
    dialog.pages = release and release.pages
    if release and release.foreverPages and Offhand.isForever then
        dialog.pages = release.foreverPages
    elseif release and release.retailPages and Offhand.isRetail then
        dialog.pages = release.retailPages
    end
    dialog.coaPage = CoAPage(release)
    if dialog.coaPage then dialog.pages = {dialog.coaPage, unpack(dialog.pages)} end
    dialog.spanReminder, dialog.suggestStore = CompanionSuggestion()
    if dialog.spanReminder and dialog.pages then
        dialog.pages = {"SPAN_VERSION", unpack(dialog.pages)}
    end
    local paged = dialog.pages
    dialog.readerInset = nil
    dialog.reader:Show()
    for _, control in ipairs({dialog.heading, dialog.previous, dialog.next, dialog.progress}) do
        if paged then control:Show() else control:Hide() end
    end
    dialog.updateButton:ClearAllPoints()
    dialog.notesButton:ClearAllPoints()
    if paged then
        dialog.close:Hide()
        dialog.updateButton:SetPoint("BOTTOMRIGHT", dialog, "BOTTOM", -4, 52)
        dialog.notesButton:SetPoint("BOTTOMLEFT", dialog, "BOTTOM", 4, 52)
    else
        dialog.updateButton:SetSize(160, 30)
        dialog.notesButton:SetSize(160, 30)
        dialog.close:Show()
        dialog.updateButton:SetPoint("BOTTOMLEFT", dialog, "BOTTOMLEFT", 24, 14)
        dialog.notesButton:SetPoint("BOTTOM", dialog, "BOTTOM", 0, 14)
    end
    if dialog.SetPropagateKeyboardInput then
        dialog:SetPropagateKeyboardInput(true)
        dialog:EnableKeyboard(paged ~= nil)
        if dialog.EnableGamePadButton then dialog:EnableGamePadButton(paged ~= nil) end
    end
    SetPage(dialog, 1, metrics or Metrics())
    dialog:Show()
    return true
end

function WhatsNew:MaybeShow(metrics, afterDismiss)
    local review = Offhand.ScaleRecovery
    if review then review.entry = afterDismiss end
    local offer = review and review:CanOffer(metrics)
    if not offer and not self:HasUnseenRelease() then return false end
    if RecoveryChoiceVisible() or Offhand.HUD and Offhand.HUD.foreverMismatchConfirmationPending then
        self.afterRecovery = afterDismiss
        return true
    end
    self.afterRecovery = nil
    if InCombatLockdown() then
        if not self.queued then
            self.queued = true
            Offhand:RunOrQueueCombat(function()
                self.queued = nil
                afterDismiss()
            end)
        end
        return true
    end
    if offer and not (dialog and dialog:IsShown()) then
        review:Show(metrics)
    elseif not self:Open(metrics) then
        return false
    end
    -- A resize can offer the HUD choice before the login timer fires.
    -- Hide without declining it. Dismissal re-evaluates the current layout.
    if Offhand.CharacterSetup and Offhand.CharacterSetup.shown then Offhand.CharacterSetup:Hide() end
    self.afterDismiss = afterDismiss
    return true
end
