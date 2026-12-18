local _, Offhand = ...
local API = Offhand.API
if not API or API.BRIDGE_CONTRACT ~= 1 or not API.IsForeverClient() then return end
local HUD = API.GetBridgeNamespace("HUD")

-- A single available suite retains its own labels and workflow. Resolve on
-- demand because the optional addons may initialize well after this file.
local text = {
    title = "HUD_PROFILE_TITLE", stage = "HUD_PROFILE_TITLE",
    wizardIntro = "HUD_PROFILE_HELP", wizardBody = "HUD_PROFILE_HELP",
    wizardSelect = "ELLESMERE_HUD_WIZARD_SELECT", wizardReload = "HUD_PROFILE_RELOAD",
    wizardSelectManual = "HUD_PROFILE_MANUAL", wizardExisting = "HUD_PROFILE_HELP",
    setupDesc = "HUD_PROFILE_HELP", finishCurrent = "ELLESMERE_HUD_FINISH_CURRENT",
    finishReload = "ELLESMERE_HUD_FINISH_RELOAD", busy = "HUD_EDITOR_BUSY",
    previewDesc = "HUD_PROFILE_HELP", helpBody = "HUD_PROFILE_HELP", characterReview = "HUD_PROFILE_TITLE",
}
local selector = {id = "HUD", providers = {}, addons = {}, copyDirection = "copy"}
function selector:Add(provider)
    for _, other in ipairs(self.providers) do
        if other.id == provider.id then return other == provider end
    end
    if provider.reloadPopup then self.reloadPopup = provider.reloadPopup end
    if not provider.addon then return false end
    self.addons[provider.addon] = true
    self.providers[#self.providers + 1] = provider
    return true
end

local function Available()
    local list = {}
    for _, p in ipairs(selector.providers) do
        local ok, ready = pcall(p.IsAvailable, p)
        if ok and ready and p.ShowPreview then list[#list + 1] = p end
    end
    return list
end

setmetatable(selector, {__index = function(_, key)
    if key == "text" or key == "addon" or key == "name" then
        local list = Available()
        if key == "name" then
            if #list == 1 then return list[1].name or list[1].id end
            return nil
        end
        if key == "text" then return #list == 1 and list[1].text or text end
        return list[1] and list[1].addon
    end
end})

-- A disabled transfer can still offer a manual route on the Blizzard step.
function selector:ManualHelp()
    for _, p in ipairs(self.providers) do
        if p.ManualHelp then
            local ok, key = pcall(p.ManualHelp, p)
            if ok and key then return key end
        end
    end
end

function selector:IsAvailable() return #Available() > 0 end
function selector:HasPendingReload()
    for _, p in ipairs(self.providers) do
        if p.HasPendingReload and p:HasPendingReload() then return true end
    end
    return false
end
function selector:PromptImportReload()
    for _, p in ipairs(self.providers) do
        if p.HasPendingReload and p:HasPendingReload() then return p:PromptImportReload() end
    end
end

local chooser
local function Choose(list, open, dismiss)
    local controls = API.GetControls()
    if not chooser then
        chooser = CreateFrame("Frame", "OffhandHUDProviderChoice", UIParent, "BackdropTemplate")
        chooser:Hide()
        chooser:SetFrameStrata("FULLSCREEN_DIALOG")
        chooser:EnableMouse(true)
        chooser.uiSettingsBorder = true
        controls.StyleSurface(chooser, "window")
        chooser.buttons = {}
        chooser:SetScript("OnHide", function(self)
            local callback = self.dismiss
            self.dismiss = nil
            if callback then C_Timer.After(0, callback) end
        end)
        if UISpecialFrames then table.insert(UISpecialFrames, chooser:GetName()) end
        local title = chooser:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOP", 0, -18)
        title:SetText(API.GetText("HUD_PROFILE_TITLE"))
    end
    if chooser:IsShown() then return false end
    chooser.dismiss = dismiss
    for _, b in ipairs(chooser.buttons) do b:Hide() end
    for i = 1, #list + 1 do
        local provider = list[i]
        local b = chooser.buttons[i] or controls.CreateFrame("Button", nil, chooser, "UIPanelButtonTemplate")
        chooser.buttons[i] = b
        b:SetSize(280, 26)
        b:SetPoint("TOP", 0, -48 - (i - 1) * 34)
        b:SetText(provider and (provider.name or provider.id) or API.GetText("BTN_CLOSE"))
        b:SetScript("OnClick", function()
            if provider then chooser.dismiss = nil end
            chooser:Hide()
            if provider and not open(provider) and dismiss then dismiss() end
        end)
        b:Show()
    end
    chooser:SetSize(328, 98 + #list * 34)
    local m = API.GetViewportMetrics()
    local scale = controls.FitDialog(chooser, m)
    chooser:ClearAllPoints()
    if m and m.isSpanned then
        chooser:SetPoint("CENTER", UIParent, "BOTTOMLEFT", (m.gameLeft + m.gameRight) / (2 * scale),
            (m.gameBottom + m.gameTop) / (2 * scale))
    else
        chooser:SetPoint("CENTER")
    end
    chooser:Show()
    return true
end

-- A combined installation must choose a provider before any recommendation.
function selector:GetWizardFit()
    local list = Available()
    if #list == 1 and list[1].GetWizardFit then return list[1]:GetWizardFit() end
end

function selector:ShowPreview(direction, dismiss, preferFit)
    local list = Available()
    local function Open(p)
        return p:ShowPreview(direction == "copy" and p.copyDirection or direction, dismiss, preferFit)
    end
    if #list == 1 then return Open(list[1]) end
    if #list > 1 then return Choose(list, Open, dismiss) end
end

local function Same(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
HUD.Same = Same

local function Busy()
    local manager = _G.EditModeManagerFrame
    return InCombatLockdown() or API.IsLoggingOut() or API.IsGeometryTransitionActive()
        or API.IsInputReserved() or API.IsHUDEditing()
        or (manager and (manager.editModeActive or (manager.IsShown and manager:IsShown())))
end

function HUD.Bounds(frame, visible)
    if not frame or (frame.IsForbidden and frame:IsForbidden())
        or (visible and not frame:IsVisible()) then return end
    local scale = HUD.Scale(UIParent)
    return scale and HUD.FrameBounds(frame, scale)
end

function HUD.Union(a, b)
    local x, y = math.min(a.left, b.left), math.min(a.bottom, b.bottom)
    return {left = x, bottom = y, width = math.max(a.left + a.width, b.left + b.width) - x,
        height = math.max(a.bottom + a.height, b.bottom + b.height) - y}
end

function HUD.Unit(key, unit)
    return {key = key, system = "UnitFrame", index = unit, indices = "EditModeUnitFrameSystemIndices",
        label = "ELLESMERE_HUD_" .. unit:upper()}
end

-- Use the group's free travel on each axis. A frame at an edge stays at
-- that edge. A frame already fully inside Mainhand stays put on that axis.
local function Fit(low, high, whole, origin, size)
    if origin >= low and origin + size <= high then return origin end
    local relative = whole > size and origin / (whole - size) or .5
    return low + relative * (high - low - size)
end

local function Project(p, row, context, direction)
    local b, map, rect = row.current, row.map, context.rect
    local g = row.groupCurrent or b
    if context.controller and map.system == "ActionBar" then return "ELLESMERE_HUD_NATIVE_PAD" end
    if direction ~= "fit" and map.index == false then return "ELLESMERE_HUD_NO_ANCHOR" end
    if context.controller and map.system == "Minimap" then return "ELLESMERE_HUD_NO_ANCHOR" end
    if not b then return "ELLESMERE_HUD_BOUNDS" end
    if direction == "blizzard" then
        HUD.Fallback(row, context, b)
        if not row.anchor then return "ELLESMERE_HUD_NO_ANCHOR" end
        return
    end
    -- Pixel-snapped DPP artwork can read back a fraction below the edge.
    -- Only tolerate that on existing positions. New targets must fit exactly.
    if direction == "fit" and not row.fit and g.width <= rect.width and g.height <= rect.height
        and HUD.Fits(g, rect, context.state.copyTolerance) then return "ELLESMERE_HUD_KEEP" end
    if g.width > rect.width or g.height > rect.height then return "ELLESMERE_HUD_GROUP_TOO_LARGE" end
    -- Compute the insets first. Adding a full screen coordinate and
    -- subtracting it again can put a flush target just outside the edge.
    local insetX, insetY = b.left - g.left, b.bottom - g.bottom
    local x, y
    if direction == "fit" and row.fit then
        x, y = row.fit.left, row.fit.bottom
    elseif direction == "fit" then
        x = Fit(rect.left, rect.right, rect.screenWidth, g.left, g.width) + insetX
        y = Fit(rect.bottom, rect.top, rect.screenHeight, g.bottom, g.height) + insetY
    else
        local pos, px, py = HUD.Position(context, map, row.frame)
        if not pos then return "ELLESMERE_HUD_NO_ANCHOR" end
        local dx, dy = HUD.PointOrigin(pos.point, 0, 0, b.width, b.height)
        x, y = px - dx, py - dy
        if p.CopyPosition then x, y = p:CopyPosition(context, row, x, y) end
    end
    local left, bottom = rect.left + insetX, rect.bottom + insetY
    local right, top = rect.right - g.width + insetX, rect.top - g.height + insetY
    local position, tx, ty = p:Encode(row, math.max(left, math.min(right, x)),
        math.max(bottom, math.min(top, y)), left, bottom, right, top)
    if not position then return "ELLESMERE_HUD_NO_ANCHOR" end
    local group = {left = tx - insetX, bottom = ty - insetY, width = g.width, height = g.height}
    if not HUD.Fits(group, rect) then return "ELLESMERE_HUD_GROUP_TOO_LARGE" end
    local tolerance = (direction == "copy" or row.fit) and context.state.copyTolerance or .01
    if math.abs(tx - b.left) < tolerance and math.abs(ty - b.bottom) < tolerance and HUD.Fits(g, rect) then
        return "ELLESMERE_HUD_KEEP"
    end
    row.position = position
    row.proposed = {left = tx, bottom = ty, width = b.width, height = b.height}
    if row.groupCurrent then row.groupProposed = group end
end
HUD.Project = Project

local function Preview(self, direction)
    if not self:IsAvailable() then return nil, "HUD_PROFILE_UNAVAILABLE" end
    if Busy() then return nil, "HUD_EDITOR_BUSY" end
    direction = direction or "fit"
    local state, reason = self:Inspect(direction)
    if not state then return nil, reason or "HUD_PROFILE_UNAVAILABLE" end
    local sizes = {}
    for _, row in ipairs(state.rows) do
        local indices = row.map.system == "ActionBar" and Enum.EditModeActionBarSystemIndices
        local index = indices and indices[row.map.index]
        if index and row.current then sizes[index] = {width = row.current.width, height = row.current.height} end
    end
    local context = API.GetHUDTransferSource(direction == "fit", sizes)
    if not context and direction ~= "fit" then context = API.GetHUDTransferSource(true) end
    if not context then return nil, "ELLESMERE_HUD_NO_LAYOUT" end
    context.workspace, context.profileName = HUD.GetWorkspaceRect(), state.profile
    context.identity, context.state = state.identity, state
    context.block = direction ~= "blizzard" and state.block or nil
    if direction ~= "fit" and not context.generated and not context.block then
        context.block = "ELLESMERE_HUD_NEED_NATIVE"
    end
    if direction == "fit" and self.PlanFit and not context.block and not context.controller then
        local problem = self:PlanFit(context)
        if problem then return nil, problem end
    end
    for _, row in ipairs(state.rows) do
        if not row.reason then
            if not context.block then
                row.reason = Project(self, row, context, direction)
            elseif not row.current then
                row.reason = "ELLESMERE_HUD_BOUNDS"
            else
                row.reason = context.block == "ELLESMERE_HUD_NEED_NATIVE"
                    and "ELLESMERE_HUD_NO_ANCHOR" or "FOREVER_EDIT_MODE_LAYOUT_UNSET"
            end
        end
    end
    return state.rows, context.generated and context.generated.layoutName, context
end

-- The second click rebuilds both the geometry and the vendor payload.
-- Never keep an importer closure bound to a previously active database.
local function Review(self, dialog, plan, rows, previous)
    local ok, job, reason = pcall(self.Prepare, self, plan.context.state, rows)
    local L = API.GetText
    if not ok or not job then
        dialog.status:SetText(L(ok and reason or "HUD_PROFILE_UNAVAILABLE"))
        return
    end
    if not previous or not Same(previous, job.snapshot) then
        dialog.review = job.snapshot
        dialog.apply:SetText(L("HUD_PROFILE_ACTIVATE"))
        dialog:ShowReview(rows, string.format(L("HUD_PROFILE_CONFIRM"), job.name, plan.context.profileName))
        dialog.status:SetText(job.warning or "")
        return
    end
    if Busy() or not self:IsAvailable() then dialog.status:SetText(L("HUD_EDITOR_BUSY")); return end
    dialog.plan = nil
    dialog.apply:Disable()
    local called, applied = pcall(job.apply)
    local message = string.format(L(called and applied and "HUD_PROFILE_APPLIED" or "HUD_PROFILE_FAILED"),
        job.name, plan.context.profileName)
    dialog.status:SetText(message)
    -- Only a verified activation can advance the wizard. Standalone previews
    -- keep the result visible, as do imports that failed readback.
    if called and applied and dialog.onDismiss then
        dialog:ReturnToWizard("applied", message)
    end
end

-- The slash command can be used before the suite loads. Ask the loader
-- for this character's state, without changing which addons are enabled.
local function PreviewFromCommand(self)
    if self:ShowPreview() then return end
    local key = "HUD_PROFILE_UNAVAILABLE"
    local api = C_AddOns
    if not API.IsEnabled() then
        key = "HUD_FAILURE_DISABLED"
    elseif api and api.GetAddOnInfo then
        local installed, _, _, _, reason = api.GetAddOnInfo(self.addon)
        if not installed then
            key = "ELLESMERE_HUD_INSTALL_MODULE"
        elseif reason == "DISABLED" or (api.GetAddOnEnableState and api.GetAddOnEnableState(self.addon) == 0) then
            key = "ELLESMERE_HUD_ENABLE_MODULE"
        elseif api.IsAddOnLoaded and not api.IsAddOnLoaded(self.addon) and not reason then
            key = "ELLESMERE_HUD_RELOAD_MODULE"
        end
    end
    if key == "HUD_PROFILE_UNAVAILABLE" and self.ManualHelp then
        local ok, help = pcall(self.ManualHelp, self)
        if ok and help then key = help end
    end
    API.Print("%s", string.format(API.GetText(key), self.name))
end

function HUD.Register(p)
    p.text, p.copyDirection, p.frameName = text, "copy", "Offhand" .. p.id .. "PreviewFrame"
    p.labels = {
        ELLESMERE_HUD_VISUAL_SOURCE = "HUD_PROFILE_SOURCE",
        ELLESMERE_HUD_CURRENT = "HUD_PROFILE_CURRENT", ELLESMERE_HUD_COPY = "HUD_PROFILE_COPY",
        ELLESMERE_HUD_GUIDE_COPY = "HUD_PROFILE_HELP", ELLESMERE_HUD_GUIDE_FALLBACK = "HUD_PROFILE_FALLBACK",
        ELLESMERE_HUD_NEW_PROFILE_NAME = "HUD_PROFILE_HELP", ELLESMERE_HUD_UNAVAILABLE = "HUD_PROFILE_UNAVAILABLE",
        ELLESMERE_HUD_BLOCKED_ROWS = "HUD_PROFILE_BLOCKED", ELLESMERE_HUD_BOUNDS_HELP = "HUD_PROFILE_UNAVAILABLE",
        ELLESMERE_HUD_MODULE_GUIDANCE = "HUD_PROFILE_UNAVAILABLE",
        ELLESMERE_HUD_MODULE_MISSING = "HUD_PROFILE_UNAVAILABLE",
        ELLESMERE_HUD_SCREEN_EDGE_HELP = "HUD_PROFILE_UNAVAILABLE",
        ELLESMERE_HUD_GROUP_TOO_LARGE_HELP = "ELLESMERE_HUD_GROUP_TOO_LARGE",
        ELLESMERE_HUD_LINK_HELP = "ELLESMERE_HUD_LINKED", ELLESMERE_HUD_ANCHOR_GRAPH_HELP = "ELLESMERE_HUD_LINKED",
    }
    p.Preview, p.ReviewImport, p.PreviewFromCommand = Preview, Review, PreviewFromCommand
    function p:IsAvailable()
        if not API.IsEnabled() or not C_AddOns or not C_AddOns.GetAddOnMetadata then return false end
        local version = C_AddOns.GetAddOnMetadata(self.addon, "Version")
        local supported = version == self.version or version == "v" .. self.version
        if not supported and self.previousVersions and type(version) == "string" then
            supported = self.previousVersions[version:gsub("^v", "")] == true
        end
        return supported and self:Ready()
    end
    HUD.AttachPreview(p)
    if API.RegisterHUDTransfer(p, selector) then API.GetBridgeNamespace(p.id).Transfer = p end
end
