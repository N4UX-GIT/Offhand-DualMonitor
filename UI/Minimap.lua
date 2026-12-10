local _, Offhand = ...

local icon = CreateFrame("Button", "OffhandMinimapIcon", Minimap)
icon:SetSize(31, 31)
icon:SetFrameStrata("MEDIUM")
icon:SetFrameLevel(8)

local bg = icon:CreateTexture(nil, "BACKGROUND")
bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
bg:SetSize(25, 25)
bg:SetPoint("CENTER", 1, 1)

local texture = icon:CreateTexture(nil, "ARTWORK")
texture:SetTexture("Interface\\AddOns\\Offhand\\Media\\OffhandLogo64x64.blp")
texture:SetSize(20, 20)
texture:SetPoint("CENTER", 1, 1)

local border = icon:CreateTexture(nil, "OVERLAY")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
border:SetSize(54, 54)
border:SetPoint("TOPLEFT")

icon:RegisterForClicks("LeftButtonUp", "RightButtonUp")
icon:RegisterForDrag("LeftButton")
icon:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local isDragging = false
icon:SetScript("OnDragStart", function(self)
    self:LockHighlight()
    isDragging = true
    self:SetScript("OnUpdate", function(self)
        local mx, my = Minimap:GetCenter()
        local px, py = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        px, py = px / scale, py / scale
        local dx, dy = px - mx, py - my
        local angle = math.atan2(dy, dx)
        local radius = (Minimap:GetWidth() / 2) + 5
        self:ClearAllPoints()
        self:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
        
        if Offhand.db then Offhand.db.minimapAngle = angle end
    end)
end)

icon:SetScript("OnDragStop", function(self)
    self:UnlockHighlight()
    isDragging = false
    self:SetScript("OnUpdate", nil)
end)

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
initFrame:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    local angle = (Offhand.db and Offhand.db.minimapAngle) or 225
    local radius = (Minimap:GetWidth() / 2) + 5
    icon:ClearAllPoints()
    icon:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
    Offhand:UpdateMinimapIcon()
end)

function Offhand:UpdateMinimapIcon()
    if Offhand.db and Offhand.db.showMinimapIcon == false then
        icon:Hide()
    else
        icon:Show()
    end
end

local menuFrame = CreateFrame("Frame", "OffhandMinimapMenu", UIParent, "UIDropDownMenuTemplate")

local function GatherOffScreenUI()
    if Offhand.GatherOffScreenUI then Offhand:GatherOffScreenUI() end
end

local function OpenSetupWizard()
    if Offhand.IsSetupComplete and not Offhand:IsSetupComplete()
        and Offhand.Onboarding and Offhand.Onboarding.Open then
        Offhand.Onboarding:Open()
    elseif Offhand.Wizard and Offhand.Wizard.Open then
        Offhand.Wizard:Open()
    end
end

local function OpenWindowSetup()
    if Offhand.Onboarding and Offhand.Onboarding.Open then
        Offhand.Onboarding:Open("GUIDE")
    end
end

local function OpenDisplayCheck()
    if Offhand.DisplayCheck and Offhand.DisplayCheck.Open then
        Offhand.DisplayCheck:Open()
    end
end

local function OpenWhatsNew()
    if Offhand.WhatsNew and Offhand.WhatsNew.Open then
        Offhand.WhatsNew:Open(Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics())
    end
end

local function ToggleOffhandEnabled()
    local enabled = Offhand.db and Offhand.db.enabled
    if Offhand.SetEnabled then
        Offhand:SetEnabled(not enabled)
    elseif Offhand.db then
        Offhand.db.enabled = not enabled
    end
end

icon:SetScript("OnClick", function(self, button)
    if isDragging then return end
    local L = Offhand.L or {}
    if button == "LeftButton" then
        if Offhand.Options then Offhand.Options:Open() end
    elseif button == "RightButton" then
        local title = L["MINIMAP_MENU_TITLE"]
        local openSettings = L["MINIMAP_MENU_SETTINGS"]
        local windowSetup = L["MINIMAP_WINDOW_SETUP"] or L["POPUP_BTN_SETUP_GUIDE"]
        local runWizard = L["MINIMAP_MENU_WIZARD"]
        local displayCheck = L["MINIMAP_DISPLAY_CHECK"] or L["DISPLAY_CHECK_TITLE"]
        local gatherUI = L["GATHER_MAINHAND_UI"] or L["GATHER_UI"]
        local whatsNew = L["MINIMAP_WHATS_NEW"]
        local toggleLabel = (Offhand.db and Offhand.db.enabled)
            and L["MINIMAP_TOGGLE_OFF"] or L["MINIMAP_TOGGLE_ON"]

        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(owner, rootDescription)
                rootDescription:CreateTitle(title)
                rootDescription:CreateButton(openSettings, function()
                    if Offhand.Options then Offhand.Options:Open() end
                end)
                rootDescription:CreateButton(windowSetup, OpenWindowSetup)
                rootDescription:CreateButton(runWizard, OpenSetupWizard)
                rootDescription:CreateButton(displayCheck, OpenDisplayCheck)
                rootDescription:CreateDivider()
                rootDescription:CreateButton(gatherUI, GatherOffScreenUI)
                if whatsNew then rootDescription:CreateButton(whatsNew, OpenWhatsNew) end
                if toggleLabel then rootDescription:CreateButton(toggleLabel, ToggleOffhandEnabled) end
            end)
        else
            -- Fallback for older clients without MenuUtil
            local menuList = {
                { text = title, isTitle = true, notCheckable = true },
                { text = openSettings, notCheckable = true, func = function() if Offhand.Options then Offhand.Options:Open() end end },
                { text = windowSetup, notCheckable = true, func = OpenWindowSetup },
                { text = runWizard, notCheckable = true, func = OpenSetupWizard },
                { text = displayCheck, notCheckable = true, func = OpenDisplayCheck },
                { text = "", isTitle = true, notCheckable = true },
                { text = gatherUI, notCheckable = true, func = GatherOffScreenUI },
            }
            if whatsNew then menuList[#menuList + 1] = { text = whatsNew, notCheckable = true, func = OpenWhatsNew } end
            if toggleLabel then menuList[#menuList + 1] = { text = toggleLabel, notCheckable = true, func = ToggleOffhandEnabled } end
            EasyMenu(menuList, menuFrame, "cursor", 0, 0, "MENU")
        end
    end
end)

icon:SetScript("OnEnter", function(self)
    local L = Offhand.L or {}
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(L["MINIMAP_MENU_TITLE"])
    GameTooltip:AddLine(L["MINIMAP_TIP_LEFT"], 1, 1, 1)
    GameTooltip:AddLine(L["MINIMAP_TIP_RIGHT"], 1, 1, 1)
    GameTooltip:AddLine(L["MINIMAP_TIP_DRAG"], 1, 1, 1)
    GameTooltip:Show()
end)
icon:SetScript("OnLeave", function(self)
    GameTooltip:Hide()
end)


