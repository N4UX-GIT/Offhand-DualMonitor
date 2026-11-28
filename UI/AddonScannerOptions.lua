local _, Offhand = ...
if not Offhand.AddonScanner then return end

function Offhand.AddonScanner:BuildOptions(parent, card, Text, Button, Choice)
    local L = Offhand.L
    local panel = card(parent, L.SCAN_TITLE, 110, L.SCAN_HELP)
    local modes = {{id="off", label=L.SCAN_OFF}, {id="review", label=L.SCAN_OBSERVE},
        {id="mainhand", label=L.SCAN_AUTO}}
    Choice(panel, 12, -36, 330, modes, function() return self:Mode() end,
        function(mode) self:SetMode(mode); return true end)
    local browser = CreateFrame("Frame", nil, panel)
    browser:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -78)
    browser:SetSize(650, 164)
    browser:Hide()
    local filter = CreateFrame("EditBox", nil, browser, "InputBoxTemplate")
    filter:SetPoint("TOPLEFT", browser, "TOPLEFT", 200, -2)
    filter:SetSize(290, 24)
    filter:SetAutoFocus(false)
    filter:SetMaxLetters(96)
    filter:SetScript("OnEscapePressed", function(box) box:ClearFocus() end)
    Text(browser, L.SCAN_FILTER, 12, -8, 176)
    local addonText = Text(browser, "", 108, -44, 454)
    local windowText = Text(browser, "", 108, -83, 454)
    local kindText = Text(browser, "", 12, -122, 398)
    local inventory, matches, addonIndex, windowIndex = {}, {}, 1, 1
    local selected, prevAddon, nextAddon, prevWindow, nextWindow, ignore

    local function Draw()
        local name = matches[addonIndex]
        local rows = name and self:WindowsFor(name) or {}
        windowIndex = math.min(windowIndex, math.max(1, #rows))
        selected = rows[windowIndex]
        if name then
            local status, bridge = self:AddonStatus(name)
            addonText:SetText(string.format("%d/%d  %s  (%s)", addonIndex, #matches, name,
                L["SCAN_"..status]) .. (bridge and "  "..L.SCAN_HAS_BRIDGE or ""))
        else addonText:SetText(L.SCAN_NO_ADDONS) end
        windowText:SetText(selected and string.format("%d/%d  %s", windowIndex, #rows, selected.name)
            or L.SCAN_NO_WINDOWS)
        kindText:SetText(selected and L["SCAN_"..selected.status] or "")
        prevAddon:SetEnabled(addonIndex > 1)
        nextAddon:SetEnabled(addonIndex < #matches)
        prevWindow:SetEnabled(windowIndex > 1)
        nextWindow:SetEnabled(windowIndex < #rows)
        ignore:SetEnabled(selected and selected.file and selected.status ~= "MANUAL" and selected.status ~= "BRIDGE"
            and self:Mode() ~= "off" or false)
        ignore:SetText(selected and selected.status == "IGNORED" and L.SCAN_ALLOW or L.SCAN_FORGET)
    end
    local function Filter()
        local query = filter:GetText():lower()
        matches, addonIndex, windowIndex = {}, 1, 1
        for _, name in ipairs(inventory) do
            if name:lower():find(query, 1, true) then matches[#matches+1] = name end
        end
        Draw()
    end
    prevAddon = Button(browser, PREVIOUS or "<", 12, -37, 84,
        function() addonIndex = addonIndex - 1; windowIndex = 1; Draw() end)
    nextAddon = Button(browser, NEXT or ">", 568, -37, 74,
        function() addonIndex = addonIndex + 1; windowIndex = 1; Draw() end)
    prevWindow = Button(browser, PREVIOUS or "<", 12, -76, 84,
        function() windowIndex = windowIndex - 1; Draw() end)
    nextWindow = Button(browser, NEXT or ">", 568, -76, 74,
        function() windowIndex = windowIndex + 1; Draw() end)
    ignore = Button(browser, L.SCAN_FORGET, 420, -116, 222, function()
        self:ToggleIgnore(selected)
        Draw()
    end)
    filter:SetScript("OnTextChanged", Filter)
    local elapsed = 0
    browser:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed >= 2 then elapsed = 0; Draw() end
    end)
    local browse
    local function SetInventoryOpen(opening)
        if opening == browser:IsShown() then return end
        if opening then
            inventory = self:Inventory()
            Filter()
            browser:Show()
        else
            filter:ClearFocus()
            browser:Hide()
        end
        browse:SetText(opening and L.SCAN_CLOSE or L.SCAN_BROWSE)
        panel:SetHeight(opening and 238 or 80)
        if panel.onSizingChanged then panel.onSizingChanged(opening) end
    end
    browse = Button(panel, L.SCAN_BROWSE, 354, -36, 288, function()
        SetInventoryOpen(not browser:IsShown())
    end)
    function panel:OpenInventory()
        SetInventoryOpen(true)
    end
    panel:SetHeight(80)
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

    local dialog = create("Frame", nil, overlay, "BackdropTemplate")
    dialog:SetPoint("CENTER")
    dialog:SetWidth(580)
    controls.StyleSurface(dialog, "window")
    local title = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -18)
    title:SetText(L.LEARN_WINDOW_MODE_TITLE)
    local close = create("Button", nil, dialog, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)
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
    local left = Option(-143, L.BINDING_NAME_OFFHAND_LEARN_WINDOW, L.ADDON_TOOLS_PICK_HELP,
        function() Offhand.AddonWindowSelection:Toggle(true) end)
    local right = Option(143, L.SCAN_TITLE, L.ADDON_TOOLS_SCAN_HELP, openScanner)
    dialog:SetHeight(122 + math.max(left, right))
    return overlay
end
