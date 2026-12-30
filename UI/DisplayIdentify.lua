-- Temporary addon-owned labels. Never enumerate or draw outside the WoW canvas.
local _, Offhand = ...
local L = Offhand.L
local Identify = {}
Offhand.DisplayIdentify = Identify
local cards = {}
local controller

function Identify:Hide()
    for _, card in ipairs(cards) do card:Hide() end
    if controller then controller:SetScript("OnUpdate", nil) end
end

local function Positive(value)
    return type(value) == "number" and value == value and value > 0 and value < math.huge
end

function Identify:GetSetupSizeText(estimate)
    local w, h, displays
    if estimate then
        w, h, displays = estimate.width, estimate.height, estimate.displays
    elseif Offhand.Viewport and Offhand.Viewport.GetSetupDisplaySizes then
        w, h, displays = Offhand.Viewport:GetSetupDisplaySizes()
    else
        return
    end
    local lines, sizes = {}, {}
    if w then lines[1] = string.format(L["DISPLAY_CHECK_WINDOW_SIZE"], string.format("%d×%d", w, h)) end
    for _, display in ipairs(displays or {}) do
        sizes[#sizes + 1] = string.format("#%d %d×%d", display.index, display.width, display.height)
    end
    if #sizes > 0 then lines[#lines + 1] = string.format(L["SETUP_DISPLAY_DEFAULTS"], table.concat(sizes, "   ")) end
    if estimate and estimate.guessWidth then
        local key = estimate.arrangement == "STACKED" and "SETUP_SPAN_STACKED" or "SETUP_SPAN_SIDE_BY_SIDE"
        lines[#lines + 1] = string.format(L[key], estimate.mainIndex, estimate.offIndex, estimate.guessWidth, estimate.guessHeight)
    end
    if #lines > 0 then return table.concat(lines, "\n") end
end

-- Use physical rectangles for both axes, including unequal display heights.
function Identify:GetRegions(m, guide)
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    if not m or not m.isSpanned or not Positive(m.physicalWidth)
        or not Positive(m.physicalHeight) then
        local method = Offhand.GetOnboardingSetupMethod and Offhand:GetOnboardingSetupMethod()
        local isMac = Offhand.IsMacClient and Offhand:IsMacClient()
        local detail = isMac and "IDENTIFY_UNSPANNED_MAC"
            or (method == "COMPANION" and "IDENTIFY_UNSPANNED_COMPANION" or "IDENTIFY_UNSPANNED")
        local bounds = guide and guide.GetPendingDialogBounds and guide:GetPendingDialogBounds()
        return {{ x = bounds and bounds.gameLeft or 0, y = bounds and bounds.gameBottom or 0,
            width = bounds and bounds.gameWidth or sw, height = bounds and bounds.gameHeight or sh, unspanned = true,
            title = L["IDENTIFY_WINDOW"], detail = L[detail] }}
    end
    local result = {}
    local function Add(title, x, y, w, h)
        if type(x) == "number" and type(y) == "number" and x >= 0 and y >= 0
            and Positive(w) and Positive(h) and x + w <= m.physicalWidth + 2
            and y + h <= m.physicalHeight + 2 then
            result[#result + 1] = {x = x * sw / m.physicalWidth,
                y = y * sh / m.physicalHeight, width = w * sw / m.physicalWidth,
                height = h * sh / m.physicalHeight, title = title,
                detail = L[m.companionTopology and "IDENTIFY_EXACT" or "IDENTIFY_CONFIGURED"],
                pixelWidth = w, pixelHeight = h}
        end
    end
    Add(L.IDENTIFY_MAINHAND, m.gamePixelLeft, m.gamePixelBottom, m.gamePixelWidth, m.gamePixelHeight)
    local regions = m.workspaceRegions
    local count = 1
    if regions then
        count = #regions
        if count < 1 or count > 3 then return self:GetRegions(nil) end
        -- Match the order in Where panels open, including non-primary displays.
        for i, r in ipairs(regions) do
            if type(r) ~= "table" then return self:GetRegions(nil) end
            Add(string.format(L.WORKSPACE_REGION_NUMBER, i), r.pixelX, r.pixelY, r.pixelWidth, r.pixelHeight)
        end
    else
        Add(L.IDENTIFY_OFFHAND, m.workspacePixelLeft, m.workspacePixelBottom, m.workspacePixelWidth, m.workspacePixelHeight)
    end
    if #result ~= count + 1 then
        return self:GetRegions(nil)
    end
    return result
end

local function Card(index)
    if cards[index] then return cards[index] end
    local f = CreateFrame("Frame", nil, UIParent,
        not Offhand.isLegacyWrath and "BackdropTemplate" or nil)
    f:SetSize(360, 180)
    f:SetFrameStrata("TOOLTIP")
    f:EnableMouse(false)
    Offhand.UIControls.StyleSurface(f, "card")
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetPoint("TOPRIGHT", -16, -16)
    title:SetWordWrap(true)
    f.title = title
    local detail = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    detail:SetPoint("TOPLEFT", 16, -52)
    detail:SetPoint("TOPRIGHT", -16, -52)
    detail:SetWordWrap(true)
    f.detail = detail
    local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    close:SetSize(150, 26)
    close:SetPoint("BOTTOM", 0, 12)
    close:SetText(L["IDENTIFY_CLOSE"])
    close:SetScript("OnClick", function() Identify:Hide() end)
    f.closeButton = close
    cards[index] = f
    return f
end

function Identify:Show(guide)
    self:Hide()
    if InCombatLockdown and InCombatLockdown() then
        Offhand:Print(L["IDENTIFY_COMBAT"])
        return false
    end
    local m = Offhand.Viewport and Offhand.Viewport:GetMetrics()
    if Offhand._displayGeometryTransitionActive then m = nil end
    local regions = self:GetRegions(m, guide)
    for index, region in ipairs(regions) do
        local card = Card(index)
        card.title:SetText(region.title)
        local size = region.unspanned and self:GetSetupSizeText()
        if region.pixelWidth then size = string.format("%d×%d px", region.pixelWidth, region.pixelHeight) end
        local detail = size and (size .. "\n\n" .. region.detail) or region.detail
        card.detail:SetText(detail)
        local backToSetup = region.unspanned
            and ((Offhand.Onboarding and Offhand.Onboarding.IsOpen and Offhand.Onboarding:IsOpen())
                or not (Offhand.IsSetupComplete and Offhand:IsSetupComplete()))
        card.closeButton:SetText(L[backToSetup and "IDENTIFY_BACK_TO_SETUP" or "IDENTIFY_CLOSE"])
        local height = 180
        if Offhand.UIControls.MeasurePopupText then
            if card.detail.SetHeight then card.detail:SetHeight(0) end
            local detailHeight = Offhand.UIControls.MeasurePopupText(card.detail, detail, 328)
            if card.detail.SetHeight then card.detail:SetHeight(detailHeight) end
            height = math.max(height, 52 + detailHeight + 56)
        end
        card:SetSize(360, height)
        local scale = math.min(1, (region.width - 12) / 360, (region.height - 12) / height)
        if scale > 0 then
            card:SetScale(scale)
            card:ClearAllPoints()
            card:SetPoint("CENTER", UIParent, "BOTTOMLEFT",
                (region.x + region.width / 2) / scale,
                (region.y + region.height / 2) / scale)
            card:Show()
        end
    end
    if not controller then
        controller = CreateFrame("Frame")
        for _, event in ipairs({"DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_LEAVING_WORLD"}) do
            controller:RegisterEvent(event)
        end
        controller:SetScript("OnEvent", function() Identify:Hide() end)
    end
    -- Instructions need reading time. Actual region labels still expire after
    -- twelve seconds; unconfirmed placement stays until closed or invalidated.
    if #regions == 1 and regions[1].unspanned then return true end
    local elapsed = 0
    controller:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        if elapsed >= 12 then Identify:Hide() end
    end)
    return true
end
