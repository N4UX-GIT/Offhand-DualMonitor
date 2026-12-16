-- Forever, ElvUI 16.04. Keep the vendor's /moveui selection, save path and
-- profile ownership. No mover hooks or writes to ElvUI's frames or database.
local _, Offhand = ...
local API = Offhand.API
if not API or API.BRIDGE_CONTRACT ~= 1 or not API.IsForeverClient() then return end

local editor = {name = "ElvUI", helpKey = "HUD_EDITOR_NUDGE_HELP"}
local function Engine()
    return type(_G.ElvUI) == "table" and _G.ElvUI[1]
end
function editor.Available()
    local e = Engine()
    return e and type(e.ToggleMoveMode) == "function" and type(e.CreatedMovers) == "table"
end
function editor.IsActive()
    local e = Engine()
    return e and e.ConfigurationMode == true
end
function editor.Open()
    if not editor.Available() or editor.IsActive() then return false end
    Engine():ToggleMoveMode("all")
    return editor.IsActive()
end

-- ElvUI calculates its offsets against UIParent but applies them to
-- ElvUIParent, which can be narrower in ultrawide mode. Resolve the target
-- against the actual parent before handing the delta to NudgeMover.
local function Axis(start, size, low, high, screen, parentLow, parentHigh, side)
    local offset = side == -1 and low or side == 1 and high - screen or (low + high - screen) / 2
    if start >= low and start + size <= high then offset = 0 end
    local target = math.max(low + 1, math.min(high - size - 1, start + offset))
    local origin = side == -1 and parentLow or side == 1 and parentHigh - size
        or (parentLow + parentHigh - size) / 2
    local saved = math.floor(target - origin + .5)
    return origin + saved, saved
end

-- ElvUIParent can be protected through its children. We only read its
-- geometry. ElvUI handles the nudge on the selected, unprotected mover.
local function CanMeasure(frame)
    return frame and not (frame.IsForbidden and frame:IsForbidden()) and frame:IsShown()
        and frame:GetEffectiveScale() == UIParent:GetEffectiveScale()
end

local function Usable(frame)
    return CanMeasure(frame) and not (frame.IsProtected and frame:IsProtected())
end

local function Plan()
    local e = Engine()
    if not editor.IsActive() or InCombatLockdown() or API.IsInputReserved()
        or (EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive and EditModeManagerFrame:IsEditModeActive())
        or API.IsGeometryTransitionActive() or API.IsLoggingOut() or not API.IsEnabled()
        or type(e.NudgeMover) ~= "function" or type(e.CalculateMoverPoints) ~= "function"
        or not e.db or not Usable(e.MoverNudgeFrame) or not CanMeasure(e.UIParent) then return end
    local mover = e.MoverNudgeFrame.child
    if not Usable(mover) or not e.CreatedMovers[mover.name] or e.CreatedMovers[mover.name].mover ~= mover
        or mover:GetNumPoints() ~= 1 or (e.ConnectedMovers and next(e.ConnectedMovers)) then return end
    local _, relative = mover:GetPoint()
    if relative ~= UIParent and relative ~= e.UIParent then return end
    local rect = API.GetGameRect()
    if not rect.isSpanned then return end
    local left, bottom, w, h = mover:GetRect()
    local pl, pb, pw, ph = e.UIParent:GetRect()
    if not left or not pl or w <= 0 or h <= 0 or w + 2 > rect.width or h + 2 > rect.height
        or (left >= rect.left and left + w <= rect.right and bottom >= rect.bottom and bottom + h <= rect.top) then return end
    local x, y, point = e:CalculateMoverPoints(mover)
    local horizontal = point:find("LEFT") and -1 or point:find("RIGHT") and 1 or 0
    local vertical = point:find("TOP") and 1 or -1
    local tx, sx = Axis(left, w, rect.left, rect.right, rect.screenWidth, pl, pl + pw, horizontal)
    local ty, sy = Axis(bottom, h, rect.bottom, rect.top, rect.screenHeight, pb, pb + ph, vertical)
    return {mover = mover, profile = e.db, geometry = API.GetGeometrySignature(rect),
        x = tx, y = ty, width = w, height = h,
        dx = sx - x, dy = sy - y}
end

local button, ghost, preview
local function Clear()
    preview = nil
    if ghost then ghost:Hide() end
end
local function Same(a, b)
    return a and b and a.mover == b.mover and a.profile == b.profile and a.geometry == b.geometry
        and a.x == b.x and a.y == b.y and a.width == b.width and a.height == b.height
        and a.dx == b.dx and a.dy == b.dy
end

local function Create()
    ghost = CreateFrame("Frame", nil, UIParent)
    ghost:SetFrameStrata("TOOLTIP")
    ghost:EnableMouse(false)
    local fill = ghost:CreateTexture(nil, "OVERLAY")
    fill:SetAllPoints()
    fill:SetColorTexture(.2, .95, .85, .45)
    ghost:Hide()
    button = CreateFrame("Button", nil, UIParent, "UIPanelButtonTemplate")
    button:SetFrameStrata("FULLSCREEN_DIALOG")
    button:SetSize(210, 26)
    button:SetText(API.GetText("HUD_EDITOR_FIT"))
    button:SetClampedToScreen(true)
    button:SetScript("OnEnter", function()
        local ok, plan = pcall(Plan)
        if not ok or not plan then return end
        preview = plan
        ghost:ClearAllPoints()
        ghost:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", plan.x, plan.y)
        ghost:SetSize(plan.width, plan.height)
        ghost:Show()
    end)
    button:SetScript("OnLeave", Clear)
    button:SetScript("OnClick", function()
        local ok, current = pcall(Plan)
        local apply = ok and Same(preview, current)
        Clear()
        if apply then
            local e = Engine()
            local success = pcall(e.NudgeMover, e, current.dx, current.dy)
            if not success then API.Print(API.GetText("HUD_EDITOR_BUSY")) end
        end
    end)
end

function editor.Finish()
    Clear()
    if button then button:Hide() end
end

function editor.Update()
    local plan = Plan()
    if not plan then return editor.Finish() end
    if not button then Create() end
    if preview and not Same(preview, plan) then Clear() end
    local panel = Engine().MoverNudgeFrame
    local x, y = panel:GetCenter(), panel:GetBottom()
    if not x or not y then return editor.Finish() end
    -- Keep a bottom-clamped nudge panel's controls usable.
    if y < 30 then y = y + panel:GetHeight() + 30 end
    if x ~= button.x or y ~= button.y then
        button.x, button.y = x, y
        button:ClearAllPoints()
        button:SetPoint("TOP", UIParent, "BOTTOMLEFT", x, y - 2)
    end
    if not button:IsShown() then button:Show() end
end

API.GetBridgeNamespace("ElvUI").editorBridge = {
    GetHUDLayoutActions = function() return API.HUDEditorActions(editor) end,
    IsEditModeActive = editor.IsActive,
    slashCommands = {elvui = function(arg)
        local provider = API.GetBridgeNamespace("ElvUI").Transfer
        if (arg or ""):match("^%s*preview%s*$") and provider then
            provider:PreviewFromCommand()
        else
            API.OpenHUDEditor(editor)
        end
    end},
}
