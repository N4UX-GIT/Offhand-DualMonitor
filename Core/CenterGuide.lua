-- Addon-owned alignment marks in the Mainhand viewport.
local _, Offhand = ...
local Guide = {}
Offhand.CenterGuide = Guide

local function CreateLine(frame, r, g, b, a)
    local line = frame:CreateTexture(nil, "OVERLAY")
    if line.SetColorTexture then line:SetColorTexture(r, g, b, a)
    else line:SetTexture(r, g, b, a) end
    return line
end

local function CreateGuide(self)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetFrameStrata("TOOLTIP")
    frame:EnableMouse(false)
    frame:Hide()
    self.vertical = CreateLine(frame, 1, 0.82, 0, 0.9)
    self.horizontal = CreateLine(frame, 1, 0.82, 0, 0.9)
    self.quarters = {
        CreateLine(frame, 1, 1, 1, 0.35), CreateLine(frame, 1, 1, 1, 0.35),
        CreateLine(frame, 1, 1, 1, 0.35), CreateLine(frame, 1, 1, 1, 0.35),
    }
    self.frame = frame
end

local function SetVertical(frame, line, x, width)
    line:ClearAllPoints()
    line:SetPoint("TOP", frame, "TOPLEFT", x, 0)
    line:SetPoint("BOTTOM", frame, "BOTTOMLEFT", x, 0)
    line:SetWidth(width)
end

local function SetHorizontal(frame, line, y, height)
    line:ClearAllPoints()
    line:SetPoint("LEFT", frame, "BOTTOMLEFT", 0, y)
    line:SetPoint("RIGHT", frame, "BOTTOMRIGHT", 0, y)
    line:SetHeight(height)
end

local function CanShow(metrics)
    return Offhand.db and Offhand.db.enabled and metrics and metrics.isSpanned
        and (metrics.physicalHeight or 0) > 0 and (metrics.screenHeight or 0) > 0
        and metrics.gameRight > metrics.gameLeft and metrics.gameTop > metrics.gameBottom
end

local function Layout(self, metrics)
    local frame = self.frame
    local width = metrics.gameRight - metrics.gameLeft
    local height = metrics.gameTop - metrics.gameBottom
    local pixel = metrics.screenHeight / metrics.physicalHeight
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", metrics.gameLeft, metrics.gameBottom)
    frame:SetSize(width, height)

    if self.edges then
        SetVertical(frame, self.edges[1], pixel, 2 * pixel)
        SetVertical(frame, self.edges[2], width - pixel, 2 * pixel)
        SetHorizontal(frame, self.edges[3], pixel, 2 * pixel)
        SetHorizontal(frame, self.edges[4], height - pixel, 2 * pixel)
    end
    SetVertical(frame, self.vertical, width / 2, 2 * pixel)
    SetHorizontal(frame, self.horizontal, height / 2, 2 * pixel)
    SetVertical(frame, self.quarters[1], width / 4, pixel)
    SetVertical(frame, self.quarters[2], width * 3 / 4, pixel)
    SetHorizontal(frame, self.quarters[3], height / 4, pixel)
    SetHorizontal(frame, self.quarters[4], height * 3 / 4, pixel)
end

function Guide:Refresh(metrics)
    if not self.frame or not self.frame:IsShown() then return end
    if CanShow(metrics) then Layout(self, metrics)
    else self.frame:Hide(); self.borrowed = nil end
end

function Guide:Toggle()
    self.borrowed = nil
    if self.frame and self.frame:IsShown() then
        self.frame:Hide()
        return true
    end
    local metrics = Offhand.db and Offhand.Viewport and Offhand.Viewport:GetMetrics()
    if not CanShow(metrics) then return false end
    if not self.frame then CreateGuide(self) end
    Layout(self, metrics)
    self.frame:Show()
    return true
end

-- A suite editor borrows only the guide it opened. A manual toggle during
-- editing takes precedence, including a hide followed by a second show.
local function Busy()
    local manager = EditModeManagerFrame
    return (InCombatLockdown and InCombatLockdown())
        or (manager and manager.IsEditModeActive and manager:IsEditModeActive())
        or Offhand.API.IsInputReserved() or Offhand.API.IsGeometryTransitionActive()
        or Offhand.API.IsLoggingOut()
end

local function Finish(self, resume)
    local session = self.session
    self.session = nil
    self.watcher:SetScript("OnUpdate", nil)
    self.watcher:Hide()
    for _, edge in ipairs(self.edges) do edge:Hide() end
    if self.borrowed then self.frame:Hide(); self.borrowed = nil end
    if session.editor.Finish then pcall(session.editor.Finish) end
    if session.resume then session.resume(resume) end
end

local function CheckEditor(_, elapsed)
    local session = Guide.session
    session.elapsed = session.elapsed + elapsed
    if session.elapsed < 0.08 then return end
    session.elapsed = 0
    local editor = session.editor
    local ok, active = pcall(editor.IsActive)
    local available = not Busy() and CanShow(Offhand.API.GetOptionsMetrics())
    if not ok or not active or not available then
        Finish(Guide, ok and available or false)
    elseif editor.Update and not pcall(editor.Update) then
        Finish(Guide, false)
    end
end

function Guide:Edit(editor, resume)
    local metrics = Offhand.API.GetOptionsMetrics()
    if not CanShow(metrics) then
        Offhand:Print(Offhand.L.MSG_CENTER_GUIDE_REQUIRES_SPAN)
        return false
    end
    if type(editor) == "table" and not self.session and not Busy() and not Offhand.Bridges:IsEditModeActive() then
        local ok, active = pcall(function() return editor.Open() and editor.IsActive() end)
        if ok and active then
            if not self.frame then CreateGuide(self) end
            if not self.edges then
                self.edges = {}
                for i = 1, 4 do self.edges[i] = CreateLine(self.frame, .2, .95, .85, .9) end
                self.watcher = CreateFrame("Frame", nil, UIParent)
            end
            self.session = {editor = editor, resume = resume, elapsed = 0}
            self.borrowed = not self.frame:IsShown()
            for _, edge in ipairs(self.edges) do edge:Show() end
            Layout(self, metrics)
            self.frame:Show()
            self.watcher:SetScript("OnUpdate", CheckEditor)
            self.watcher:Show()
            return true
        end
    end
    Offhand:Print(Offhand.L.HUD_EDITOR_BUSY)
    return false
end
