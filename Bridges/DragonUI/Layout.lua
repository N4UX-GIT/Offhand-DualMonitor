local _, Offhand = ...
local API = Offhand and Offhand.API
if not API or not API.IsLegacyWrathClient or not API.IsLegacyWrathClient() then return end

local Bridge = {contract = 1, helpKey = "DRAGONUI_LAYOUT_HELP"}

local function moduleEnabled(name)
    local ui = _G.DragonUI
    return ui and ui.db and ui.IsModuleEnabled and ui:IsModuleEnabled(name) == true
end

local units = {PlayerFrame = "player", TargetFrame = "target", PartyMemberFrame1 = "party"}
local modules = {MinimapCluster = "minimap", BuffFrame = "buffs", WatchFrame = "questtracker"}

function Bridge:IsExternallyOwnedFrame(frame, name)
    local ui = _G.DragonUI
    if not ui or not ui.db then return false end
    name = name or (frame and frame.GetName and frame:GetName())
    if type(name) ~= "string" then return false end
    if name:match("^DragonUI") and frame then
        for _, entry in pairs(ui.EditableFrames or {}) do
            if entry.frame == frame then return true end
        end
    end
    local unit = units[name]
    if unit and ui.UF and ui.UF.IsEnabled then return ui.UF.IsEnabled(unit) end
    return modules[name] and moduleEnabled(modules[name]) or false
end

function Bridge:GetProvider()
    local ui = _G.DragonUI
    local presets = ui and ui.PositionPresets
    if ui and ui.db and ui.db.profile and ui.db.GetCurrentProfile and presets
        and presets.Snapshot and presets.Restore and presets.Apply and presets.Load
        and presets.UniqueName and presets.GetStore and presets.RefreshPanel then
        return presets, ui
    end
end

local mainBars = {active = function() return moduleEnabled("mainbars") end}
Bridge.data = {
    windows = {inventory = {
        -- DragonUI 3.0 installs the opener on the stock Escape menu at login.
        -- CoA build 12340 has no such frame. Its options windows load separately.
        DragonUI = (GameMenuFrame or DragonUI_AddonList) and {"DragonUI_AddonList"} or nil,
        DragonUI_Options = {"DragonUIOptionsPanel", "DragonUI_ImportExportFrame"},
    }},
    ownership = {
        {role = "hud.layoutProvider", name = "DragonUI", provider = Bridge,
            detect = {active = function() return Bridge:GetProvider() ~= nil end}},
        {role = "hud.actionBars", name = "DragonUI", detect = mainBars},
        {role = "hud.statusBars", name = "DragonUI", detect = mainBars},
        {role = "hud.minimap", name = "DragonUI", detect = {active = function() return moduleEnabled("minimap") end}},
        {role = "hud.bags", name = "DragonUI", detect = {active = function() return moduleEnabled("bagster") end}},
        {role = "map.dragHandle", name = "DragonUIWorldMapTitleBar", detect = {global = "DragonUIWorldMapTitleBar"}},
    },
    settings = {layout = {store = "character", legacyKey = "dragonUILayout"}},
}
if not API.RegisterBridge("DragonUI", Bridge) then return end

function Bridge:GetSettingsContributions(slot)
    local ui = _G.DragonUI
    if slot ~= "addonTools" or not API.IsCoAClient() or _G.GameMenuFrame
        or not ui or type(ui.ToggleOptionsUI) ~= "function" then return end
    return {{id = "dragonUIModules", label = "DRAGONUI_MODULES", help = "DRAGONUI_MODULES_HELP",
        open = function()
            -- DragonUI handles missing options and combat with its own messages.
            if not InCombatLockdown() and ui.OptionsPanel and ui.OptionsPanel.Open then
                ui.OptionsPanel:Open("modules")
            else
                ui:ToggleOptionsUI("modules")
            end
            return not InCombatLockdown() and ui.OptionsPanel and ui.OptionsPanel.IsOpen
                and ui.OptionsPanel:IsOpen()
        end}}
end

local function recordFor(ui)
    local record = API.GetBridgeCharacterSetting("DragonUI", "layout")
    if record and record.profile == ui.db:GetCurrentProfile() then return record end
end

function Bridge:GetStatus()
    local presets, ui = self:GetProvider()
    local record = presets and recordFor(ui)
    if not record or not presets:GetStore()[record.name] then return {configured = false} end
    return {configured = true, generatedName = record.name, movedSystems = record.count,
        currentGeometry = record.geometry == API.GetGeometrySignature(API.GetMainhandRect())}
end

-- Native positions are offsets from a point on UIParent in the widget's units.
-- Preserve that offset from the corresponding point on the Mainhand rectangle.
local function translate(cfg, point, x, y, rect, frame)
    if not cfg or type(point) ~= "string" or type(cfg[x]) ~= "number" or type(cfg[y]) ~= "number" then return 0 end
    local horizontal = point:find("LEFT") and 0 or (point:find("RIGHT") and 1 or 0.5)
    local vertical = point:find("BOTTOM") and 0 or (point:find("TOP") and 1 or 0.5)
    local scale = frame and UIParent:GetEffectiveScale() / frame:GetEffectiveScale() or 1
    cfg[x] = cfg[x] + scale * (rect.left + horizontal * (rect.width - rect.screenWidth))
    cfg[y] = cfg[y] + scale * (rect.bottom + vertical * (rect.height - rect.screenHeight))
    return 1
end

local attachedWidgets = {debuffs = true, weapon_enchants = true, gcd = true}

local function project(snapshot, rect, ui)
    local layout = CopyTable(snapshot)
    local count = 0
    local frames = {}
    for name, entry in pairs(ui.EditableFrames or {}) do
        local path = entry.configPath
        local key = path and path[1] == "widgets" and path[2] or name
        frames[key] = entry.frame
    end
    for key, cfg in pairs(layout.widgets) do
        local separateEnchants = key == "weapon_enchants" and ui.db.profile.buffs
            and ui.db.profile.buffs.separate_weapon_enchants
        if key == "buffs" or separateEnchants then
            -- DragonUI otherwise ignores the saved offsets and uses UIParent's
            -- top-right. Its own wrappers still control all the individual icons.
            cfg.custom_position = true
        end
        if not attachedWidgets[key] or cfg.custom_position then
            count = count + translate(cfg, cfg.anchor, "posX", "posY", rect, frames[key])
        end
    end
    for _, key in ipairs({"questtracker", "lootroll"}) do
        local cfg = layout[key]
        count = count + translate(cfg, cfg and cfg.anchor, "x", "y", rect)
    end
    for _, cfg in pairs(layout.additional or {}) do
        count = count + translate(cfg, "BOTTOM", "x_position", "y_offset", rect)
    end
    return layout, count
end

local function difference(rect, previous)
    local delta = {}
    for _, key in ipairs({"left", "bottom", "width", "height", "screenWidth", "screenHeight"}) do
        delta[key] = rect[key] - previous[key]
    end
    return delta
end

local function applySnapshot(presets, nextLayout, fallback)
    local function apply(layout)
        return presets:Restore(layout) and presets:Apply()
    end
    local ok, applied = pcall(apply, nextLayout)
    if ok and applied then return true end
    if fallback then pcall(apply, fallback) end
    return false
end

function Bridge:Generate(rect)
    local presets, ui = self:GetProvider()
    if not presets or not OffhandCharDB then return false, "unavailable" end
    if ui.EditorMode and ui.EditorMode:IsActive() then return false, "open" end
    local store = presets:GetStore()
    local previous = recordFor(ui)
    local signature = API.GetGeometrySignature(API.GetMainhandRect())
    if previous and previous.applied and store[previous.name]
        and (not presets.currentName or presets.currentName == previous.name) then
        if previous.geometry ~= signature then self:Update(rect) end
        if previous.geometry == signature then return true, previous.name, previous.count, "applied" end
        return false, "state"
    end

    local original = presets:Snapshot()
    if not original or original.version ~= 1 or type(original.widgets) ~= "table" then return false, "source" end
    local layout, count = project(original, rect, ui)
    if count == 0 then return false, "source" end

    local name = presets:UniqueName("Offhand Mainhand")
    local priorName = presets.currentName
    store[name] = {data = layout, date = date("%Y-%m-%d %H:%M")}
    local ok, applied = pcall(presets.Load, presets, name)
    if not ok or not applied then
        store[name] = nil
        presets:Restore(original)
        presets:Apply()
        presets.currentName = priorName
        presets:RefreshPanel()
        return false, "save"
    end
    API.SetBridgeCharacterSetting("DragonUI", "layout", {profile = ui.db:GetCurrentProfile(), name = name,
        original = original, originalName = priorName, geometry = signature, rect = CopyTable(rect), applied = true, count = count})
    return true, name, count, "applied"
end

-- Restore a snapshot of the working positions, including unsaved editor changes
-- from before generation. A subsequent native preset selection wins.
function Bridge:Update(rect)
    local presets, ui = self:GetProvider()
    local record = presets and recordFor(ui)
    if not record or InCombatLockdown() or (ui.EditorMode and ui.EditorMode:IsActive()) then return end
    if record.applied and presets.currentName and presets.currentName ~= record.name then
        record.applied, record.resume = false, false
        return
    end
    if not rect.isSpanned then
        if record.applied then
            local working = presets:Snapshot()
            if working and applySnapshot(presets, record.original, working) then
                record.working = working
                record.applied, record.resume = false, true
                presets.currentName = record.originalName
                presets:RefreshPanel()
            end
        end
        return
    end
    local entry = presets:GetStore()[record.name]
    if not entry or not entry.data or not (record.applied or record.resume) then return end
    if record.resume and presets.currentName and presets.currentName ~= record.originalName then return end
    local signature = API.GetGeometrySignature(API.GetMainhandRect())
    if record.resume or signature ~= record.geometry then
        local before = presets:Snapshot()
        if not before then return end
        local working = record.resume and (record.working or entry.data) or before
        local saved = entry.data
        if signature ~= record.geometry then
            if not record.rect then return end
            local delta = difference(rect, record.rect)
            working = project(working, delta, ui)
            saved = project(saved, delta, ui)
        end
        if not applySnapshot(presets, working, before) then return end
        if record.resume then record.original = before end
        record.rect, record.geometry = CopyTable(rect), signature
        record.applied, record.resume, record.working = true, false, nil
        entry.data = saved
    end
    if presets.currentName ~= record.name then
        presets.currentName = record.name
        presets:RefreshPanel()
    end
end

-- Login can briefly report a single display while Companion topology settles.
local ready, timer, hooked
local optionsPanelHook, centeredOn, centeredX, centeredY
local function centerOptions()
    local frame = _G.DragonUIOptionsPanel
    if not frame or not frame:IsShown() or InCombatLockdown() or not API.IsCoAClient()
        or frame:IsProtected() or frame:GetNumPoints() ~= 1 then return end
    local point, relative, relativePoint, x, y = frame:GetPoint()
    if point ~= "CENTER" then return end
    local cx, cy = frame:GetCenter()
    if not cx or not cy then return end
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    cx, cy = cx * scale, cy * scale
    local absolute = not relative or relative == UIParent
    local ours = centeredOn and ((relative == centeredOn and relativePoint == "CENTER" and x == 0 and y == 0)
        or (absolute and math.abs(cx - centeredX) <= 1 and math.abs(cy - centeredY) <= 1))
    local spanned = API.IsEnabled() and API.GetMainhandRect().isSpanned
    if ours and not spanned then
        if not API.PlaceBridgeWindow("DragonUI", "options", frame,
            {"CENTER", UIParent, "CENTER", 0, 0}) then return end
        centeredOn, centeredX, centeredY = nil, nil, nil
    elseif spanned and absolute then
        -- DragonUI's scale helper expresses the default center as an absolute
        -- offset from BOTTOMLEFT. Preserve windows the player has dragged.
        if not ours and (math.abs(cx - UIParent:GetWidth()/2) > 1
            or math.abs(cy - UIParent:GetHeight()/2) > 1) then
            centeredOn, centeredX, centeredY = nil, nil, nil
            return
        end
        local center = API.GetMainhandFrame()
        if center and API.PlaceBridgeWindow("DragonUI", "options", frame,
            {"CENTER", center, "CENTER", 0, 0}) then
            centeredOn = center
            local rect = API.GetMainhandRect()
            centeredX, centeredY = rect.left + rect.width/2, rect.bottom + rect.height/2
        end
    elseif ours then
        centeredX, centeredY = cx, cy
    end
end

local function watchOptions()
    local panel = _G.DragonUI and _G.DragonUI.OptionsPanel
    if panel and panel ~= optionsPanelHook and type(panel.Open) == "function" and API.IsCoAClient() then
        hooksecurefunc(panel, "Open", centerOptions)
        optionsPanelHook = panel
    end
end
local function schedule()
    if not ready then return end
    if timer then timer:Cancel() end
    timer = C_Timer.NewTimer(0.5, function()
        timer = nil
        API.CallBridgeFeature("DragonUI", "layout", Bridge.Update, Bridge, API.GetMainhandRect())
        API.CallBridgeFeature("DragonUI", "centerOptions", centerOptions)
    end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name == "DragonUI_Options" then watchOptions() end
        return
    end
    watchOptions()
    local firstEntry = not ready and event == "PLAYER_ENTERING_WORLD"
    ready = true
    local presets, ui = Bridge:GetProvider()
    if presets and hooked ~= presets then
        local function selected()
            local record = recordFor(ui)
            if not record or not presets.currentName then return end
            if presets.currentName == record.name then
                record.applied, record.resume = true, false
            else
                record.applied, record.resume = false, false
            end
        end
        hooksecurefunc(presets, "Load", selected)
        if presets.Save then hooksecurefunc(presets, "Save", selected) end
        if ui.EditorMode and ui.EditorMode.Hide then hooksecurefunc(ui.EditorMode, "Hide", schedule) end
        hooked = presets
    end
    -- DragonUI initializes its widgets on world entry. Apply the matching
    -- preset now when Companion has confirmed this exact span or Restore.
    if firstEntry and presets and API.IsEnabled() then
        local rect = API.GetMainhandRect()
        if API.IsWrathWindowObserved(rect.isSpanned) then Bridge:Update(rect) end
    end
    schedule()
end)
API.RegisterGeometryCallback(Bridge, function()
    API.CallBridgeFeature("DragonUI", "geometry", schedule)
end)
