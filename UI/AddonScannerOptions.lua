local _, Offhand = ...
if not Offhand.AddonScanner then return end

function Offhand.AddonScanner:BuildOptions(parent, card, Text, Button)
    local L, controls = Offhand.L, Offhand.UIControls
    local inventoryOnly = self.inventoryOnly
    local intro = inventoryOnly and L.SCAN_KNOWN_HELP or L.SCAN_INTRO
    local panel = card(parent, inventoryOnly and L.SCAN_BROWSE or L.SCAN_TITLE, 110,
        inventoryOnly and L.SCAN_KNOWN_HELP or L.SCAN_HELP)
    local function Paragraph(owner, value, x, top, width)
        local label = Text(owner, value, x, -top, width)
        return controls.FitCompactParagraph(label, value, width)
    end
    local top = 42 + Paragraph(panel, intro, 12, 34, 628)
    for _, entry in ipairs(Offhand.Bridges and Offhand.Bridges:GetSettingsContributions("addonTools") or {}) do
        local button = Button(panel, L[entry.label], 12, -top, 213, function()
            if entry.open() then Offhand.Options:Close() end
        end)
        local height = math.max(32, Paragraph(panel, L[entry.help], 237, top + 4, 403) + 8)
        button:SetHeight(height)
        top = top + height + 6
    end
    local modes = inventoryOnly and {} or {
        {id = "off", label = L.SCAN_OFF, help = L.SCAN_OFF_HELP},
        {id = "review", label = L.SCAN_OBSERVE, help = L.SCAN_OBSERVE_HELP},
        {id = "mainhand", label = L.SCAN_AUTO, help = L.SCAN_AUTO_HELP},
    }
    for _, mode in ipairs(modes) do
        mode.button = Button(panel, mode.label, 12, -top, 213, function()
            if self:Mode() ~= mode.id then self:SetMode(mode.id) end
            panel:Refresh()
        end)
        local height = math.max(32, Paragraph(panel, mode.help, 237, top + 4, 403) + 8)
        mode.button:SetHeight(height)
        top = top + height + 6
    end

    local browser = CreateFrame("Frame", nil, panel)
    local closedHeight = top + 40
    browser:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -closedHeight)
    browser:SetWidth(650)
    browser:Hide()
    local filterTop = 8 + Paragraph(browser, L.SCAN_BROWSE_HELP, 12, 0, 628)
    Text(browser, L.SCAN_FILTER, 12, -filterTop - 6, 190)
    local filter = controls.CreateFrame("EditBox", nil, browser, "InputBoxTemplate")
    filter:SetPoint("TOPLEFT", browser, "TOPLEFT", 212, -filterTop)
    filter:SetSize(430, 26)
    filter:SetAutoFocus(false)
    filter:SetMaxLetters(96)
    filter:SetScript("OnEscapePressed", function(box) box:ClearFocus() end)
    local addonTop = filterTop + 34
    local addonText = Text(browser, "", 110, -addonTop, 438)
    local windowText = Text(browser, "", 110, 0, 438)
    local kindText = Text(browser, "", 12, 0, 628)
    local inventory, matches, addonIndex, windowIndex = {}, {}, 1, 1
    local selected, prevAddon, nextAddon, prevWindow, nextWindow, ignore
    local fixed = not inventoryOnly and Offhand.FixedAddonWindows
    local placementButtons, outline, editing, preview = {}
    local function CancelOutline()
        editing, preview = nil, nil
        if outline then outline:StopMovingOrSizing(); outline:Hide() end
    end
    local function Position(widget, x, y)
        widget:ClearAllPoints()
        widget:SetPoint("TOPLEFT", browser, "TOPLEFT", x, -y)
    end
    local function Resize(height)
        if panel:GetHeight() == height then return end
        panel:SetHeight(height)
        if panel.onSizingChanged then panel.onSizingChanged() end
    end
    local lastAddon, lastWindow, lastDetail, lastAction, lastPlacement
    local function Draw()
        local name = matches[addonIndex]
        local rows = name and self:WindowsFor(name) or {}
        windowIndex = math.min(windowIndex, math.max(1, #rows))
        selected = rows[windowIndex]
        local addonLine, windowLine, detail = L.SCAN_NO_ADDONS, "", ""
        local mode = self:Mode()
        local status, bridge
        if name then
            status, bridge = self:AddonStatus(name)
            addonLine = string.format(L.SCAN_ADDON_ROW, addonIndex, #matches, name)
                .. "  (" .. L["SCAN_" .. status] .. ")" .. (bridge and "  " .. L.SCAN_HAS_BRIDGE or "")
            if selected then
                windowLine = string.format(L.SCAN_WINDOW_ROW, windowIndex, #rows, selected.name)
                detail = L["SCAN_" .. selected.status]
            elseif inventoryOnly then windowLine = L.SCAN_EMPTY_KNOWN
            elseif status == "DISABLED" then windowLine = L.SCAN_EMPTY_DISABLED
            elseif mode == "off" then windowLine = L.SCAN_EMPTY_OFF
            else windowLine = L.SCAN_NO_WINDOWS end
        end
        local action
        local hasPlacement = selected and (selected.status == "PLACED" or selected.status == "YIELDED")
        local placement = fixed and selected and (selected.status == "FIXED" or hasPlacement
            or selected.status == "COVERED" and selected.file) or false
        if editing and (not selected or editing.name ~= selected.name or editing.profile ~= Offhand.db) then CancelOutline() end
        if selected and selected.file and not placement and selected.status ~= "IDENTIFY"
            and not self:HasPlacementOwner(selected.owner, selected.name) and selected.status ~= "MANUAL" and selected.status ~= "BRIDGE"
            and selected.status ~= "FULL" and mode ~= "off" then
            action = selected.status == "IGNORED" and L.SCAN_ALLOW or L.SCAN_FORGET
            detail = detail .. "\n" .. (selected.status == "IGNORED" and L.SCAN_ALLOW_HELP or L.SCAN_FORGET_HELP)
        end
        prevAddon:SetEnabled(addonIndex > 1)
        nextAddon:SetEnabled(addonIndex < #matches)
        prevWindow:SetEnabled(windowIndex > 1)
        nextWindow:SetEnabled(windowIndex < #rows)
        if lastAddon == addonLine and lastWindow == windowLine and lastDetail == detail and lastAction == action
            and lastPlacement == placement then return end
        lastPlacement = placement
        lastAddon, lastWindow, lastDetail, lastAction = addonLine, windowLine, detail, action
        addonText:SetText(addonLine)
        windowText:SetText(windowLine)
        kindText:SetText(detail)
        local windowTop = addonTop + math.max(26, controls.FitCompactParagraph(addonText, addonLine, 438)) + 10
        Position(prevWindow, 12, windowTop)
        Position(nextWindow, 558, windowTop)
        Position(windowText, 110, windowTop + 2)
        if name then prevWindow:Show(); nextWindow:Show() else prevWindow:Hide(); nextWindow:Hide() end
        local bottom = windowTop
        if name then
            bottom = bottom + math.max(26, controls.FitCompactParagraph(windowText, windowLine, 438)) + 8
        end
        Position(kindText, 12, bottom)
        if detail ~= "" then bottom = bottom + controls.FitCompactParagraph(kindText, detail, 628) + 6 end
        if action then
            Position(ignore, 12, bottom)
            ignore:SetText(action)
            ignore:Show()
            bottom = bottom + 32
        else ignore:Hide() end
        for i, button in ipairs(placementButtons) do
            if placement then
                Position(button, 12 + (i-1)%2*316, bottom + math.floor((i-1)/2)*32)
                button:SetEnabled(i ~= 4 or hasPlacement)
                button:Show()
            else button:Hide() end
        end
        if placement then bottom = bottom + 64 end
        browser:SetHeight(bottom)
        Resize(closedHeight + bottom + 8)
    end
    local function Filter()
        local query = filter:GetText():lower()
        matches, addonIndex, windowIndex = {}, 1, 1
        for _, name in ipairs(inventory) do
            if name:lower():find(query, 1, true) then matches[#matches+1] = name end
        end
        Draw()
    end
    prevAddon = Button(browser, PREVIOUS or "<", 12, -addonTop, 84,
        function() addonIndex = addonIndex - 1; windowIndex = 1; Draw() end)
    nextAddon = Button(browser, NEXT or ">", 558, -addonTop, 84,
        function() addonIndex = addonIndex + 1; windowIndex = 1; Draw() end)
    prevWindow = Button(browser, PREVIOUS or "<", 12, 0, 84,
        function() windowIndex = windowIndex - 1; Draw() end)
    nextWindow = Button(browser, NEXT or ">", 558, 0, 84,
        function() windowIndex = windowIndex + 1; Draw() end)
    ignore = Button(browser, L.SCAN_FORGET, 12, 0, 222, function()
        self:ToggleIgnore(selected)
        Draw()
    end)
    if fixed then
        local function Failed(row) Offhand:Print(L.FIXED_FAILED, row.name) end
        local function Adjust(row)
            local info, _, _, x, y = fixed:Preview(row)
            if not info then Failed(row); return end
            if not outline then
                outline = controls.CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
                controls.StyleSurface(outline, "card")
                outline:SetBackdropColor(0.08, 0.1, 0.14, 0.25)
                outline:SetFrameStrata("TOOLTIP")
                outline:EnableMouse(true)
                outline:SetMovable(true)
                outline:RegisterForDrag("LeftButton")
                outline.label = outline:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                outline.label:SetPoint("CENTER")
                outline:SetScript("OnDragStart", function(f)
                    if editing and not InCombatLockdown() then f:StartMoving() end
                end)
                outline:SetScript("OnDragStop", function(f)
                    f:StopMovingOrSizing()
                    local current = editing
                    if current and not fixed:Place(current, nil, f:GetLeft(), f:GetTop(), preview) then Failed(current) end
                    CancelOutline()
                    Draw()
                end)
                outline:SetScript("OnMouseUp", function(_, button)
                    if button == "RightButton" then CancelOutline() end
                end)
                outline:RegisterEvent("PLAYER_REGEN_DISABLED")
                outline:SetScript("OnEvent", CancelOutline)
                Offhand.API.RegisterGeometryCallback(outline, CancelOutline)
            end
            editing, preview = row, info
            outline.label:SetText(row.name .. "\n" .. L.FIXED_DRAG_HINT)
            outline:SetSize(info.width, info.height)
            outline:ClearAllPoints()
            outline:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
            outline:Show()
        end
        for i, key in ipairs({"FIXED_MAIN", "FIXED_OFF", "GROUP_LOOT_MOVE", "GROUP_LOOT_RESET"}) do
            placementButtons[i] = Button(browser, L[key], 12, 0, 307, function()
                local row = selected
                CancelOutline()
                if not row then return end
                if i == 3 then Adjust(row)
                elseif i == 4 then fixed:Reset(row)
                elseif not fixed:Place(row, i == 1 and "MAINHAND" or "OFFHAND") then Failed(row) end
                Draw()
            end)
            placementButtons[i]:Hide()
        end
        browser:SetScript("OnHide", CancelOutline)
    end
    filter:SetScript("OnTextChanged", Filter)
    local elapsed = 0
    browser:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed >= 2 then elapsed = 0; Draw() end
    end)
    panel.Refresh = function()
        local current = self:Mode()
        for _, mode in ipairs(modes) do
            local chosen = current == mode.id
            controls.SetChoiceSelected(mode.button, chosen)
            mode.button:SetText(chosen and "|TInterface\\Buttons\\UI-CheckBox-Check:16:16|t " .. mode.label or mode.label)
        end
        if browser:IsShown() then Draw() end
    end
    local browse
    panel.OpenInventory = function()
        if browser:IsShown() then return end
        inventory = self:Inventory()
        lastAddon = nil
        browser:Show()
        browse:SetText(L.SCAN_CLOSE)
        Filter()
    end
    browse = Button(panel, L.SCAN_BROWSE, 12, -top, 270, function()
        if browser:IsShown() then
            filter:ClearFocus()
            browser:Hide()
            browse:SetText(L.SCAN_BROWSE)
            Resize(closedHeight)
        else panel:OpenInventory() end
    end)
    panel:SetHeight(closedHeight)
    panel:Refresh()
    return panel
end

function Offhand.AddonScanner:CreateToolChooser(settings, openScanner)
    local L, controls = Offhand.L, Offhand.UIControls
    local create = controls.CreateFrame
    local overlay = create("Frame", nil, settings)
    overlay:Hide()
    overlay:SetAllPoints(settings)
    overlay:SetFrameStrata("FULLSCREEN_DIALOG")
    overlay:EnableMouse(true)
    overlay:EnableMouseWheel(true)
    overlay:EnableKeyboard(true)
    overlay:SetScript("OnKeyDown", function(self, key)
        if key == "ESCAPE" then self:Hide() end
    end)
    local shade = overlay:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints()
    shade:SetColorTexture(0, 0, 0, 0.62)

    local dialog = create("Frame", "OffhandAddonToolsDialog", overlay, "BackdropTemplate")
    dialog:SetPoint("CENTER")
    dialog:SetWidth(580)
    local title = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -18)
    title:SetText(L.ADDON_TOOLS_TITLE)
    dialog.title = title
    controls.StyleSurface(dialog, "window")
    local close = create("Button", nil, dialog, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -12, -12)
    close:SetScript("OnClick", function() overlay:Hide() end)

    local divider = dialog:CreateTexture(nil, "ARTWORK")
    divider:SetWidth(1)
    divider:SetPoint("TOP", dialog, "TOP", 0, -54)
    divider:SetPoint("BOTTOM", dialog, "BOTTOM", 0, 18)
    divider:SetColorTexture(1, 1, 1, 0.25)
    local function Option(offset, label, explanation, action)
        local button = create("Button", nil, dialog, "UIPanelButtonTemplate")
        button:SetSize(246, 32)
        button:SetPoint("TOP", dialog, "TOP", offset, -58)
        button:SetText(label)
        button:SetScript("OnClick", function()
            overlay:Hide()
            action()
        end)
        local info = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        info:SetPoint("TOP", button, "BOTTOM", 0, -10)
        info:SetJustifyH("CENTER")
        info:SetWordWrap(true)
        info:SetText(explanation)
        return controls.FitCompactParagraph(info, explanation, 244)
    end
    local left = Option(-143, L.ADDON_TOOLS_PICK, L.ADDON_TOOLS_PICK_HELP,
        function() Offhand.AddonWindowSelection:Toggle(true) end)
    local right = Option(143, L.ADDON_TOOLS_SCAN, L.ADDON_TOOLS_SCAN_HELP, openScanner)
    dialog:SetHeight(122 + math.max(left, right))
    return overlay
end
