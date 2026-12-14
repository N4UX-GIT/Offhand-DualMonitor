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
    local policyTop = top + 38
    local policy = CreateFrame("Frame", nil, panel)
    policy:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -policyTop)
    policy:SetWidth(650)
    policy:Hide()
    local policyHeight = 0
    local modes = inventoryOnly and {} or {
        {id = "off", label = L.SCAN_OFF, help = L.SCAN_OFF_HELP},
        {id = "review", label = L.SCAN_OBSERVE, help = L.SCAN_OBSERVE_HELP},
        {id = "mainhand", label = L.SCAN_AUTO, help = L.SCAN_AUTO_HELP},
    }
    for _, mode in ipairs(modes) do
        mode.button = Button(policy, mode.label, 12, -policyHeight, 213, function()
            if self:Mode() ~= mode.id then self:SetMode(mode.id) end
            panel:Refresh()
        end)
        local height = math.max(32, Paragraph(policy, mode.help, 237, policyHeight + 4, 403) + 8)
        mode.button:SetHeight(height)
        policyHeight = policyHeight + height + 6
    end
    policy:SetHeight(math.max(1, policyHeight))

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
    local inventory, titles = {}, {}
    local chosenAddon, chosenWindow, selected, ignore
    local review, remember
    local showDetails, recentOnly = false, false
    local Draw
    local function Words(name)
        return (name:gsub("[_%-]+", " "):gsub("(%u)(%u%l)", "%1 %2"):gsub("(%l)(%u)", "%1 %2"))
    end
    local function WindowLabel(row)
        if row.owner == "BeastTrainingTracker" and row.name == "BeastTrainingTrackerToast" then return L.SCAN_LEARNED_ALERT end
        local name = row.name
        if name:sub(1, #row.owner) == row.owner and #name > #row.owner then name = name:sub(#row.owner + 1) end
        local label = Words(name):gsub("^%s+", ""):gsub(" Frame$", "")
        if label == "Frame" then return titles[row.owner] or Words(row.owner) end
        return label ~= "" and label or Words(row.name)
    end

    local listTop = filterTop + (inventoryOnly and 36 or 66)
    -- Reuse four row buttons per column even for a large installation.
    local function List(x, heading, choose)
        local title = Text(browser, heading, x, -listTop, 300)
        if title.SetMaxLines then title:SetMaxLines(1) end
        local rows, offset, items, current = {}, 0, {}, nil
        local updating
        local function SelectionVisible()
            for i = 1, #rows do
                if items[offset+i] and items[offset+i].id == current then return true end
            end
            return false
        end
        local bar = controls.CreateFrame("Slider", nil, browser)
        bar:SetSize(14, 100)
        bar:SetPoint("TOPLEFT", browser, "TOPLEFT", x + 291, -listTop - 24)
        bar:SetOrientation("VERTICAL")
        bar:SetValueStep(1)
        local track = bar:CreateTexture(nil, "BACKGROUND")
        track:SetAllPoints()
        track:SetTexture("Interface\\Buttons\\WHITE8X8")
        track:SetVertexColor(0.17, 0.18, 0.2, 0.9)
        bar:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
        bar:GetThumbTexture():SetSize(18, 24)
        local function Paint()
            for i, button in ipairs(rows) do
                local item = items[offset+i]
                if item then
                    if button:GetText() ~= item.label then button:SetText(item.label) end
                    if button.selected ~= (item.id == current) then controls.SetChoiceSelected(button, item.id == current) end
                    button:Show()
                else button:Hide() end
            end
        end
        local function Wheel(_, delta)
            bar:SetValue(math.max(0, math.min(#items - 4, offset - delta)))
        end
        for i = 1, 4 do
            local button = Button(browser, "", x, -listTop - 22 - (i-1)*26, 286, function()
                local item = items[offset+i]
                if item then choose(item.id); Draw() end
            end)
            button:SetHeight(25)
            button:EnableMouseWheel(true)
            button:SetScript("OnMouseWheel", Wheel)
            rows[i] = button
        end
        bar:EnableMouseWheel(true)
        bar:SetScript("OnMouseWheel", Wheel)
        bar:SetScript("OnValueChanged", function(_, value)
            local wasVisible = SelectionVisible()
            offset = math.floor(value + 0.5)
            Paint()
            if not updating and wasVisible ~= SelectionVisible() then Draw() end
        end)
        return function(values, selection, reset)
            items, current = values, selection
            local limit = math.max(0, #items - 4)
            local nextOffset = reset and 0 or math.min(offset, limit)
            updating = true
            bar:SetMinMaxValues(0, limit)
            bar:SetValue(nextOffset)
            updating = false
            offset = nextOffset
            if limit > 0 then bar:Show() else bar:Hide() end
            Paint()
            return SelectionVisible()
        end, title
    end
    local resetAddons, resetWindows = true, true
    local addons = List(12, L.SCAN_ADDONS, function(id)
        chosenAddon, chosenWindow, resetWindows = id, nil, true
    end)
    local windows, windowsTitle = List(330, L.SCAN_WINDOWS, function(id) chosenWindow = id end)
    local noWindows = Text(browser, "", 330, -listTop - 24, 286)
    local function ResetLists()
        chosenAddon, chosenWindow, resetAddons, resetWindows = nil, nil, true, true
    end
    local recentButton
    if not inventoryOnly then
        recentButton = Button(browser, L.SCAN_RECENT, 12, -filterTop - 32, 286, function()
            recentOnly = not recentOnly
            ResetLists()
            Draw()
        end)
    end
    local kindText = Text(browser, "", 12, 0, 628)
    local details = Button(browser, L.SCAN_DETAILS, 12, 0, 180, function()
        showDetails = not showDetails
        Draw()
    end)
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
    local cachedFilter, cachedMatches, cachedIncluded
    Draw = function()
        local mode = self:Mode()
        if recentButton then
            if mode == "off" then
                recentOnly = false
                recentButton:Hide()
            else
                controls.SetChoiceSelected(recentButton, recentOnly)
                recentButton:Show()
            end
        end
        local query = filter:GetText():lower()
        local matches, included, recentNames = {}, {}, {}
        local function AddFolder(folder)
            if included[folder] then return end
            local title = titles[folder] or Words(folder)
            if title:lower():find(query, 1, true) or folder:lower():find(query, 1, true)
                or Words(folder):lower():find(query, 1, true) then
                included[folder] = true
                matches[#matches+1] = {id=folder, label=title}
            end
        end
        if recentOnly then
            for index, entry in ipairs(self:RecentWindows()) do
                recentNames[entry.name] = index
                AddFolder(entry.owner)
            end
        elseif query == cachedFilter then
            matches, included = cachedMatches, cachedIncluded
        else
            for _, folder in ipairs(inventory) do AddFolder(folder) end
            table.sort(matches, function(a,b)
                local first, second = a.label:lower(), b.label:lower()
                if first == second then return a.id < b.id end
                return first < second
            end)
            cachedFilter, cachedMatches, cachedIncluded = query, matches, included
        end
        if not included[chosenAddon] then
            chosenAddon, chosenWindow, resetWindows = matches[1] and matches[1].id, nil, true
        end
        local addon = addons(matches, chosenAddon, resetAddons) and chosenAddon
        local entries, visible = {}, {}
        for _, row in ipairs(addon and self:WindowsFor(addon) or {}) do
            if not recentOnly or recentNames[row.name] then
                entries[#entries+1] = {id=row.name, label=WindowLabel(row)}
                visible[row.name] = row
            end
        end
        if recentOnly then table.sort(entries, function(a,b) return recentNames[a.id] < recentNames[b.id] end) end
        if addon and not visible[chosenWindow] then chosenWindow = entries[1] and entries[1].id end
        selected = windows(entries, chosenWindow, resetWindows) and visible[chosenWindow]
        resetAddons, resetWindows = false, false
        local status, integrated
        if addon then status, integrated = self:AddonStatus(addon) end
        local canRemember = remember and selected and Offhand.AddonWindowSelection:BrowserSelection(selected)
        windowsTitle:SetText(addon and string.format(L.SCAN_WINDOWS_FOR, titles[addon] or Words(addon)) or L.SCAN_WINDOWS)
        local lines = {}
        if status then
            lines[1] = (titles[addon] or Words(addon)) .. "  ·  " .. L["SCAN_" .. status]
                .. (integrated and "  ·  " .. L.SCAN_HAS_BRIDGE or "")
        end
        if selected then
            local label = WindowLabel(selected)
            if not (canRemember and (selected.status == "DECLARED" or selected.status == "REVIEW")) then
                label = label .. "  ·  " .. L["SCAN_" .. selected.status]
            end
            lines[#lines+1] = label
            if selected.problem == "changed" and selected.status ~= "CHANGED" then
                lines[#lines+1] = L.SCAN_CHANGED
            elseif selected.problem == "yielded" and selected.status ~= "YIELDED" then
                lines[#lines+1] = L.SCAN_YIELDED
            elseif selected.problem and selected.problem ~= "changed" and selected.problem ~= "yielded" then
                lines[#lines+1] = L.SCAN_PLACE_HINT
            end
            if selected.bridge and selected.bridge.IsDefaultOnMainhand
                and selected.bridge:IsDefaultOnMainhand(selected.name) then
                lines[#lines+1] = L.SCAN_ON_MAIN
            elseif selected.status == "COVERED" and selected.owner == "BeastTrainingTracker" then
                lines[#lines+1] = L.SCAN_ALERT_DEFAULT
            end
        elseif not chosenAddon then
            lines[1] = recentOnly and query == "" and L.SCAN_RECENT_EMPTY or L.SCAN_NO_ADDONS
        elseif not addon or #entries > 0 then
            lines[#lines+1] = L.SCAN_BROWSE_HELP
        end
        local empty, canDiscover
        if addon and #entries == 0 then
            if inventoryOnly and status == "DISABLED" then empty = L.SCAN_EMPTY_KNOWN
            elseif status == "DISABLED" then empty = L.SCAN_EMPTY_DISABLED
            elseif integrated then
                empty = L.SCAN_EMPTY_INTEGRATED
                for _, bridge in ipairs(Offhand.Bridges:ListForAddon(addon)) do
                    if bridge.bagProvider and bridge.bagProvider.selfAnchored then empty = L.SCAN_EMPTY_BAG; break end
                end
            elseif inventoryOnly then empty = L.SCAN_EMPTY_KNOWN
            else
                canDiscover = mode == "off"
                empty = canDiscover and L.SCAN_EMPTY_OFF or L.SCAN_NO_WINDOWS
            end
        end
        noWindows:SetText(empty or "")
        local emptyHeight = empty and controls.FitCompactParagraph(noWindows, empty, 286) or 0
        local action
        local hasPlacement = selected and (selected.status == "PLACED" or selected.status == "YIELDED")
        local placement = fixed and selected and (selected.status == "FIXED" or hasPlacement
            or selected.status == "COVERED" and selected.file)
        if editing and (not selected or editing.name ~= selected.name or editing.profile ~= Offhand.db) then CancelOutline() end
        if selected and selected.file and not placement and selected.status ~= "IDENTIFY"
            and not self:HasPlacementOwner(selected.owner, selected.name) and selected.status ~= "MANUAL" and selected.status ~= "BRIDGE"
            and selected.status ~= "FULL" and mode ~= "off" then
            action = selected.status == "IGNORED" and L.SCAN_ALLOW or L.SCAN_FORGET
            lines[#lines+1] = selected.status == "IGNORED" and L.SCAN_ALLOW_HELP or L.SCAN_FORGET_HELP
        end
        local enabledActions
        if placement then
            enabledActions = fixed:PlacementOptions(selected)
            enabledActions[4] = hasPlacement
            if selected.side == "MAINHAND" or selected.side == "OFFHAND" then
                lines[#lines+1] = selected.side == "MAINHAND" and L.SCAN_SAVED_MAIN or L.SCAN_SAVED_OFF
            end
            if not (enabledActions[1] or enabledActions[2]) then lines[#lines+1] = L.SCAN_PLACE_HINT end
        end
        if showDetails and addon then
            lines[#lines+1] = string.format(L.SCAN_FOLDER_ID, addon)
            if selected then lines[#lines+1] = string.format(L.SCAN_FRAME_ID, selected.name) end
        end
        local bottom = listTop + math.max(132, 30 + emptyHeight)
        local detail = table.concat(lines, "\n")
        Position(kindText, 12, bottom)
        kindText:SetText(detail)
        bottom = bottom + controls.FitCompactParagraph(kindText, detail, 628) + 6
        if review then
            if canDiscover then
                Position(review, 12, bottom)
                review:Show()
                bottom = bottom + 32
            else review:Hide() end
        end
        if remember then
            if canRemember then
                Position(remember, 12, bottom)
                remember:Show()
                bottom = bottom + 32
            else remember:Hide() end
        end
        if action then
            Position(ignore, 12, bottom)
            ignore:SetText(action)
            ignore:Show()
            bottom = bottom + 32
        else ignore:Hide() end
        for i, button in ipairs(placementButtons) do
            if placement then
                Position(button, 12 + (i-1)%2*316, bottom + math.floor((i-1)/2)*32)
                button:SetEnabled(enabledActions[i] == true)
                button:Show()
            else button:Hide() end
        end
        if placement then bottom = bottom + 64 end
        if addon then
            Position(details, 12, bottom)
            controls.SetChoiceSelected(details, showDetails)
            details:Show()
            bottom = bottom + 32
        else details:Hide() end
        browser:SetHeight(bottom)
        Resize(closedHeight + bottom + 8)
    end
    local function Filter()
        ResetLists()
        Draw()
    end
    ignore = Button(browser, L.SCAN_FORGET, 12, 0, 222, function()
        self:ToggleIgnore(selected)
        Draw()
    end)
    if not inventoryOnly then
        review = Button(browser, L.SCAN_ENABLE_REVIEW, 12, 0, 286, function()
            if self:Mode() == "off" then self:SetMode("review") end
            panel:Refresh()
        end)
        if Offhand.AddonWindowSelection then
            remember = Button(browser, L.SCAN_PICK_POSITION, 12, 0, 286, function()
                if selected then Offhand.AddonWindowSelection:PickBrowserWindow(selected) end
                Draw()
            end)
        end
    end
    if fixed then
        local function Failed(row) Offhand:Print(L.FIXED_FAILED, WindowLabel(row)) end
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
            outline.label:SetText(WindowLabel(row) .. "\n" .. L.FIXED_DRAG_HINT)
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
    if not inventoryOnly then
        local settings = Button(panel, L.SCAN_SETTINGS, 328, -top, 310, function(button)
            if policy:IsShown() then policy:Hide() else policy:Show() end
            controls.SetChoiceSelected(button, policy:IsShown())
            closedHeight = policyTop + (policy:IsShown() and policyHeight or 0) + 2
            browser:ClearAllPoints()
            browser:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -closedHeight)
            if browser:IsShown() then Draw() else Resize(closedHeight) end
        end)
        settings:SetHeight(32)
    end
    panel.OpenInventory = function(_, startReview)
        if startReview and not inventoryOnly and self:Mode() ~= "review" then
            self:SetMode("review")
            panel:Refresh()
        end
        if browser:IsShown() then return end
        titles, cachedFilter = {}, nil
        inventory = self:Inventory(titles)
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
        else
            panel:OpenInventory()
            if panel.onInventoryOpened then panel.onInventoryOpened(closedHeight) end
        end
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
    local function tint(texture, r, g, b, a)
        if texture.SetColorTexture then texture:SetColorTexture(r, g, b, a)
        else texture:SetTexture(r, g, b, a) end
    end
    tint(shade, 0, 0, 0, 0.62)

    local dialog = create("Frame", "OffhandAddonToolsDialog", overlay, not Offhand.isLegacyWrath and "BackdropTemplate" or nil)
    dialog:SetPoint("CENTER")
    dialog:SetWidth(580)
    local title = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -18)
    title:SetText(self.inventoryOnly and L.SCAN_BROWSE or L.ADDON_TOOLS_TITLE)
    dialog.title = title
    controls.StyleSurface(dialog, "window")
    local close = create("Button", nil, dialog, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -12, -12)
    close:SetScript("OnClick", function() overlay:Hide() end)

    local divider = dialog:CreateTexture(nil, "ARTWORK")
    divider:SetWidth(1)
    divider:SetPoint("TOP", dialog, "TOP", 0, -54)
    divider:SetPoint("BOTTOM", dialog, "BOTTOM", 0, 18)
    tint(divider, 1, 1, 1, 0.25)
    local function Option(offset, label, explanation, action)
        local button = create("Button", nil, dialog, "UIPanelButtonTemplate")
        button:SetSize(246, 32)
        button:SetPoint("TOP", dialog, "TOP", offset, -58)
        button:SetText(label)
        if action then
            button:SetScript("OnClick", function()
                overlay:Hide()
                action()
            end)
        else
            button:SetEnabled(false)
        end
        local info = dialog:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        info:SetPoint("TOP", button, "BOTTOM", 0, -10)
        info:SetJustifyH("CENTER")
        if info.SetWordWrap then info:SetWordWrap(true) end
        info:SetText(explanation)
        return controls.FitCompactParagraph(info, explanation, 244)
    end
    local pick = not self.inventoryOnly and function() Offhand.AddonWindowSelection:Toggle(true) end
    local left = Option(-143, L.ADDON_TOOLS_PICK,
        pick and L.ADDON_TOOLS_PICK_HELP or L.ADDON_TOOLS_PICK_UNAVAILABLE, pick)
    local right = Option(143, self.inventoryOnly and L.SCAN_BROWSE or L.ADDON_TOOLS_SCAN,
        self.inventoryOnly and L.SCAN_KNOWN_HELP or L.ADDON_TOOLS_SCAN_HELP, openScanner)
    dialog:SetHeight(122 + math.max(left, right))
    return overlay
end
