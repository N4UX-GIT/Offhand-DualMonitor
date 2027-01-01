-- Refresh rasterized text after UIParent changes scale. Never resize shared
-- Font objects or derive a new point size from the previous span.
local _, Offhand = ...
if not Offhand.isForever then return end
local Fonts = {}
Offhand.SpanFonts = Fonts

local function Safe(frame)
    return frame and not (frame.IsForbidden and frame:IsForbidden())
        and not (frame.IsProtected and frame:IsProtected())
end

local function RefreshLabel(label, template, configuredHeight)
    if not Safe(label) or not label.GetObjectType or label:GetObjectType() ~= "FontString"
        or not label.GetFont or not label.SetFont then return end
    local file, height, flags = label:GetFont()
    if not file or not height then return end
    -- Forever can report a resized point height here (10 became 5 when
    -- going from 716 to 2560 pixels). Preserve the owner's explicit setting.
    if type(configuredHeight) == "number" and configuredHeight > 0 then
        label:SetFont(file, configuredHeight, flags or "")
        return
    end
    local base = template or (label.GetFontObject and label:GetFontObject())
    -- A label may inherit its colour but override its font (DeSync).
    -- Rebinding the template in that case would discard the user's size.
    if base and base.GetFont and label.SetFontObject then
        local path, size, style = base:GetFont()
        if template and path and size then
            label:SetFont(path, size, style or "")
            label:SetFontObject(base)
            return
        end
        if file == path and height == size and (flags or "") == (style or "") then
            -- Match the existing coordinate refresh. Rebinding the same
            -- template alone may be a no-op when the font is already cached.
            label:SetFont(file, height, flags or "")
            label:SetFontObject(base)
            return
        end
    end
    label:SetFont(file, height, flags or "")
end

local function Ready()
    return not Offhand._loggingOut and Offhand.db and Offhand.db.enabled
        and not InCombatLockdown()
end

local function IndicatorSize()
    local db = _G.DeSync and _G.DeSync.db
    return db and db.profile and db.profile.indicatorTextSize
end

-- A new Companion topology is unavailable until reload. During that gap
-- even a real span can look windowed. Repair just the latency label when
-- the client resizes it, independently of viewport classification.
local function RepairIndicator()
    if not Ready() then return end
    local frame = _G.DeSyncIndicator
    if not Safe(frame) then return end
    local label, size = frame.text, IndicatorSize()
    if type(size) ~= "number" or size <= 0 or not Safe(label) or not label.GetFont then return end
    local _, actual = label:GetFont()
    if actual and math.abs(actual - size) > 0.01 then
        RefreshLabel(label, nil, size)
    end
end

function Fonts:OnDisplayChanged(settled, metrics)
    if not Ready() then return end
    -- During a topology handoff the viewport may never become spanned
    -- before reload. Refresh these labels once after native scale changes.
    if settled and metrics and not metrics.isSpanned and not self.active then
        self.active = true
        self:RefreshWindow(_G.MoonweaverOptionsFrame)
        self:RefreshMap(_G.WorldMapFrame)
        self.active = nil
    end
    if not _G.DeSyncIndicator then return end
    pcall(RepairIndicator)
    -- Some clients finish rebuilding FontStrings after the size event.
    if settled or self.indicatorPending then return end
    self.indicatorPending = true
    C_Timer.After(0, function()
        self.indicatorPending = nil
        pcall(RepairIndicator)
    end)
end

-- Only known addon windows and validated learned windows. Include hidden
-- option tabs created before the span. Do not enumerate UIParent.
function Fonts:RefreshWindow(root)
    if not self.active or not Ready() or not root or root == UIParent then return end
    local remaining = 512
    local function Visit(frame, depth)
        if remaining <= 0 or depth > 8 or not Safe(frame) then return end
        remaining = remaining - 1
        -- Moonweaver assigns the tab FontString to the button. A button's
        -- current font is not necessarily exposed by GetRegions.
        local buttonText = root == _G.MoonweaverOptionsFrame and frame.GetFontString and frame:GetFontString()
        if buttonText then pcall(RefreshLabel, buttonText, _G.GameFontNormal) end
        if frame.GetRegions then
            for _, region in ipairs({frame:GetRegions()}) do
                if region ~= buttonText then
                    local size
                    if root == _G.DeSyncIndicator and region == root.text then
                        size = IndicatorSize()
                    end
                    -- Moonweaver builds its option labels from Blizzard
                    -- templates. The region can still report the previous
                    -- pixel height when returning to a shorter window.
                    local template = root == _G.MoonweaverOptionsFrame and region.GetFontObject
                        and region:GetFontObject()
                    pcall(RefreshLabel, region, template, size)
                end
            end
        end
        if frame.GetChildren then
            for _, child in ipairs({frame:GetChildren()}) do
                if remaining <= 0 then break end
                Visit(child, depth + 1)
            end
        end
    end
    pcall(Visit, root, 0)
end

-- Native coordinates also exist with no map addon. Restrict access to the
-- three Blizzard overlay fields, leaving provider-owned labels to the bridge.
function Fonts:RefreshMap(map)
    if not self.active or not Ready() or not map or not Safe(map)
        or (Offhand.IsGamepadUIEnabled and Offhand:IsGamepadUIEnabled())
        or type(map.overlayFrames) ~= "table" then return end
    local bridges = Offhand.Bridges
    if bridges and bridges.HasRole and bridges:HasRole("map.coordinateFonts") then return end
    for _, overlay in ipairs(map.overlayFrames) do
        for _, key in ipairs({"PlayerCoords", "CursorCoords", "CrosshairCoords"}) do
            local frame = overlay[key]
            if frame and Safe(frame) then pcall(RefreshLabel, frame.Label, _G.GameFontHighlightSmall) end
        end
    end
end

function Fonts:Update(metrics)
    if not Ready() or not metrics or (not metrics.isSpanned and not self.active) then
        self.active, self.signature = nil, nil
        return
    end
    local signature = table.concat({metrics.physicalWidth or 0, metrics.physicalHeight or 0,
        UIParent:GetEffectiveScale(), Offhand._displayGeometryGeneration or 0}, "/")
    if signature == self.signature and self.indicator == _G.DeSyncIndicator
        and self.options == _G.MoonweaverOptionsFrame and self.map == _G.WorldMapFrame then return end
    self.returning = not metrics.isSpanned
    self.active, self.signature = true, signature
    self.indicator, self.options, self.map = _G.DeSyncIndicator, _G.MoonweaverOptionsFrame, _G.WorldMapFrame
    if self.pending then return end
    self.pending = true
    C_Timer.After(0, function()
        self.pending = nil
        if not self.active or not Ready() then
            self.signature = nil
            if self.active and not Offhand._loggingOut and InCombatLockdown() and Offhand.RunOrQueueCombat then
                Offhand:RunOrQueueCombat(function()
                    if Ready() then self:Update(Offhand.Viewport:GetMetrics()) end
                end)
            end
            return
        end
        self:RefreshWindow(self.indicator)
        self:RefreshWindow(self.options)
        self:RefreshMap(self.map)
        if self.returning then self.active, self.signature = nil, nil end
    end)
end
