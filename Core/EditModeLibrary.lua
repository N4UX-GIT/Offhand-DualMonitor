-- Forever keeps only a few native layouts. Keep named exports independent of
-- setup, account fallbacks and the size-limited Companion recovery snapshot.
local _, Offhand = ...
if not Offhand.isForever then return end

local Mainhand, Geometry = Offhand.Mainhand, Offhand.MainhandGeometry
local native = Mainhand.LibraryNative
local Library = {}
Offhand.EditModeLibrary = Library

local function ValidName(name)
    return type(name) == "string" and #name <= 64 and name:find("%S") and not name:find("[%c|]")
end

local function Compatible(row, pad)
    local styles = Enum.InputDeviceInterfaceType
    return type(row) == "table" and (pad and row.interfaceStyle == styles.Gamepad
        or not pad and (row.interfaceStyle == nil or row.interfaceStyle == styles.Mkb))
end

local function Decode(text, pad)
    if type(text) ~= "string" or #text == 0 or #text > 32768 then return end
    local ok, row = pcall(C_EditMode.ConvertStringToLayoutInfo, text)
    if ok and type(row) == "table" and type(row.systems) == "table" and #row.systems > 0
        and Compatible(row, pad) and native.encode(row) == text then return row end
end

-- A same-named row alone never grants write access. The last verified
-- export, character, type and input style must still identify this slot.
local function Locate(context, slot)
    if not slot then return end
    if type(slot) ~= "table" or not ValidName(slot.name) then return nil, "conflict" end
    local found
    for index, row in ipairs(context.data.layouts) do
        if type(row.layoutName) ~= "string" then return nil, "conflict" end
        if row.layoutName:lower() == slot.name:lower() then
            if found or row.layoutName ~= slot.name or row.layoutType ~= Enum.EditModeLayoutType.Character
                or not Compatible(row, context.pad) then return nil, "conflict" end
            found = index
        end
    end
    return found
end

function Library:Available()
    return C_EditMode and type(C_EditMode.GetLayouts) == "function"
        and type(C_EditMode.SaveLayouts) == "function" and type(C_EditMode.OnLayoutAdded) == "function"
        and type(C_EditMode.SetActiveLayout) == "function"
        and type(C_EditMode.ConvertLayoutInfoToString) == "function"
        and type(C_EditMode.ConvertStringToLayoutInfo) == "function"
        and Enum and Enum.EditModeLayoutType and Enum.EditModeLayoutType.Character
        and Enum.InputDeviceInterfaceType and Enum.InputDeviceInterfaceType.Gamepad ~= nil
end

local function Context()
    if not Library:Available() or not Offhand.db or not Offhand.db.enabled
        or Offhand._displayGeometryTransitionActive or Offhand:IsBlizzardInputReserved()
        or Offhand.Bridges:HasRole("hud.controller") or Offhand.GetHUDLayoutProvider() then
        return nil, "unavailable"
    end
    if Geometry.IsPlayerCombatRestricted() then return nil, "combat" end
    local manager = EditModeManagerFrame
    if not manager or not manager.layoutInfo or manager.overrideLayoutInfo or manager.layoutApplyInProgress
        or type(manager.HasActiveChanges) ~= "function" or type(manager.GetActiveLayoutInfo) ~= "function" then
        return nil, "unavailable"
    end
    if manager:HasActiveChanges() then return nil, "dirty" end
    local guid = UnitGUID("player")
    local db = OffhandLayoutDB
    if not guid or (db ~= nil and (type(db) ~= "table" or db.version ~= 1 or db.guid ~= guid
        or type(db.entries) ~= "table" or type(db.slots) ~= "table"
        or (db.links ~= nil and type(db.links) ~= "table"))) then return nil, "conflict" end
    local data, presets = native.read(), native.presets()
    if not data or #presets ~= 3 then return nil, "unavailable" end
    for _, row in ipairs(data.layouts) do
        if type(row) ~= "table" or type(row.layoutName) ~= "string" then return nil, "unavailable" end
    end
    local active, id = native.active(data, presets)
    local pad = Mainhand:IsNativeGamepadInterface() == true
    if not Compatible(active, pad) or manager.layoutInfo.activeLayout ~= id then return nil, "unavailable" end
    local shown = manager:GetActiveLayoutInfo()
    if not shown or shown.layoutName ~= active.layoutName then return nil, "unavailable" end
    local style = pad and "gamepad" or "keyboard"
    local c = {guid = guid, data = data, offset = #presets, active = active, id = id,
        geometry = Mainhand:GetGeometrySignature(), owners = native.owners(), pad = pad, style = style,
        db = db or {version = 1, guid = guid, entries = {}, slots = {}}}
    c.slot = c.db.slots[style]
    local metrics = Offhand.Viewport and Offhand.Viewport:GetMetrics()
    if metrics and type(metrics.isSpanned) == "boolean" then
        c.mode = metrics.isSpanned and "span" or "single"
        c.key = style .. "-" .. c.mode
        c.profile = OffhandCharDB and OffhandCharDB.activeProfile or "Default"
        c.link = c.db.links and c.db.links[c.key]
        if c.link ~= nil and (type(c.link) ~= "table" or not ValidName(c.link.name)
            or type(c.link.profile) ~= "string" or (c.link.panel ~= nil and type(c.link.panel) ~= "string")) then
            return nil, "conflict"
        end
    end
    c.index, c.problem = Locate(c, c.slot)
    if c.index and (type(c.slot.text) ~= "string" or native.encode(data.layouts[c.index]) ~= c.slot.text) then
        c.problem = "conflict"
    end
    return c
end

local function Matches(entry, c)
    return type(entry) == "table" and entry.style == c.style and entry.owners == c.owners
        and Geometry.SignaturesMatch(entry.geometry, c.geometry)
end

local function Linked(c, name)
    return c.link and c.link.name == name and c.link.profile == c.profile
end

local function Panel(id)
    if not id or not Offhand.WorkspaceProfiles then return end
    local panels, active = Offhand.WorkspaceProfiles:DisplayPanels()
    for _, item in ipairs(panels) do
        if item.id == id then return item.name, active end
    end
end

function Library:List()
    local c, why = Context()
    if not c then return nil, why end
    local rows = {}
    for name, entry in pairs(c.db.entries) do
        if ValidName(name) and type(entry) == "table" then
            local active = not c.problem and c.index and c.id == c.index + c.offset
                and c.slot.entry == name and c.slot.text == entry.text
            rows[#rows + 1] = {name = name, active = active, matches = Matches(entry, c),
                mode = c.mode, linked = Linked(c, name)}
        end
    end
    table.sort(rows, function(a,b) return a.name:lower() < b.name:lower() end)
    -- Offer recovery only for the last verified copy, never on login.
    local slot = c.slot
    if slot and not c.index and not c.problem and ValidName(slot.entry) then
        local entry = c.db.entries[slot.entry]
        if Matches(entry, c) and entry.text == slot.text and Decode(entry.text, c.pad) then
            return rows, nil, slot.entry
        end
    end
    return rows
end

local function ImportName(used, base)
    local name, suffix = base, 2
    while used[name:lower()] do
        local tail = " (" .. suffix .. ")"
        -- Shorten at a UTF-8 boundary when a suffix would exceed the byte limit.
        local cut = 65 - #tail
        while cut > 1 and base:sub(cut, cut):match("[\128-\191]") do cut = cut - 1 end
        name, suffix = base:sub(1, cut - 1) .. tail, suffix + 1
    end
    used[name:lower()] = true
    return name
end

-- Compare exported systems, independent of the native name and layout ID.
-- Only scan and decode the custom rows on an explicit import request.
local function ImportPlan(c)
    local plan, used, seen = {}, {}, {}
    for name, entry in pairs(c.db.entries) do
        if type(name) == "string" then used[name:lower()] = true end
        if Matches(entry, c) and type(entry.text) == "string" then seen[entry.text] = true end
    end
    local kind = Enum.EditModeLayoutType
    for index, row in ipairs(c.data.layouts) do
        local base = row.layoutName:match("^%s*(.-)%s*$")
        if index ~= c.index and (row.layoutType == kind.Character or row.layoutType == kind.Account)
            and Compatible(row, c.pad) and ValidName(base) then
            local text = native.encode(row)
            if text and not seen[text] and Decode(text, c.pad) then
                plan[#plan + 1] = {name = ImportName(used, base), text = text}
                seen[text] = true
            end
        end
    end
    return plan
end

local function Import(c, request)
    if c.problem then return false, c.problem end
    local plan = ImportPlan(c)
    if type(request.plan) ~= "table" or #plan == 0 or #plan ~= #request.plan then return false, "changed" end
    for i, item in ipairs(plan) do
        local approved = request.plan[i]
        if type(approved) ~= "table" or item.name ~= approved.name or item.text ~= approved.text then
            return false, "changed"
        end
    end
    for _, item in ipairs(plan) do
        c.db.entries[item.name] = {style = c.style, geometry = c.geometry, owners = c.owners, text = item.text}
    end
    OffhandLayoutDB = c.db
    return true, "saved"
end

-- Popup callbacks may run after a layout, character or display change.
local actions = {create = true, import = true, rename = true, delete = true, load = true,
    link = true, unlink = true}
local function AddsCopies(action)
    return action == "create" or action == "import"
end

local function Prepare(c, action, name, panelID)
    local entry = name and c.db.entries[name]
    if not AddsCopies(action) and (not ValidName(name) or type(entry) ~= "table") then return nil, "changed" end
    local plan, panelName, activePanel
    if action == "import" then
        if c.problem then return nil, c.problem end
        plan = ImportPlan(c)
        if #plan == 0 then return nil, "empty" end
    elseif action == "unlink" then
        if not Linked(c, name) then return nil, "changed" end
    elseif action == "load" or action == "link" then
        if c.problem then return nil, c.problem end
        if not Matches(entry, c) then return nil, "mismatch" end
        if action == "link" and not c.key then return nil, "unavailable" end
        if action == "load" then panelID = Linked(c, name) and c.link.panel or nil end
        if panelID then
            panelName, activePanel = Panel(panelID)
            if not panelName then return nil, "panel_missing" end
        end
    end
    local text = native.encode(c.active)
    if not text then return nil, "unavailable" end
    return {action = action, name = name, entry = entry, original = entry and entry.text, plan = plan,
        key = c.key, link = c.link, profile = c.profile, mode = c.mode, generation = Offhand._displayGeometryGeneration,
        panel = panelID, panelName = panelName, activePanel = activePanel, settings = Offhand.db,
        guid = c.guid, style = c.style, owners = c.owners, geometry = c.geometry,
        active = text, id = c.id, source = c.active.layoutName, slot = c.slot, index = c.index}
end

function Library:Prepare(action, name, panelID)
    if not actions[action] or (AddsCopies(action) and name ~= nil) then return nil, "changed" end
    local c, why = Context()
    if not c then return nil, why end
    return Prepare(c, action, name, panelID)
end

local function Store(c, request, name)
    local entries, old = c.db.entries, request.name
    if request.action == "delete" then
        name = nil
        entries[old] = nil
    else
        name = type(name) == "string" and name:match("^%s*(.-)%s*$")
        if not ValidName(name) then return false, "name" end
        for key in pairs(entries) do
            if key ~= old and type(key) == "string" and key:lower() == name:lower() then return false, "name" end
        end
        if request.action == "create" then
            if not Decode(request.active, c.pad) then return false, "unavailable" end
            entries[name] = {style = c.style, geometry = c.geometry, owners = c.owners, text = request.active}
        else
            entries[old] = nil
            entries[name] = request.entry
        end
    end
    if old then
        for _, slot in pairs(c.db.slots) do
            if type(slot) == "table" and slot.entry == old then slot.entry = name end
        end
        for key, link in pairs(c.db.links or {}) do
            if type(link) == "table" and link.name == old then
                if name then link.name = name else c.db.links[key] = nil end
            end
        end
    end
    OffhandLayoutDB = c.db
    return true, "saved"
end

local function NewSlotName(c)
    local base = c.pad and "Offhand Library Pad" or "Offhand Library"
    local used = {}
    for _, row in ipairs(c.data.layouts) do used[row.layoutName:lower()] = true end
    local name, suffix = base, 2
    while used[name:lower()] do
        name, suffix = base .. " " .. suffix, suffix + 1
    end
    return name
end

local function ReadBack(c, slot)
    local data = native.read()
    if not data then return end
    local index = Locate({data = data, pad = c.pad}, slot)
    if index and native.encode(data.layouts[index]) == slot.text then
        local id = index + c.offset
        return id, data.activeLayout == id
    end
end

local function FreeCharacterIndex(c)
    local limit = Constants and Constants.EditModeConsts and Constants.EditModeConsts.EditModeMaxLayoutsPerType
    if type(limit) ~= "number" then return nil, "unavailable" end
    local kind = Enum.EditModeLayoutType
    local index = native.insertIndex(c.data.layouts, kind.Character, kind.Account, limit)
    if not index then return nil, "full" end
    return index
end

local function Apply(c, request)
    if EditModeManagerFrame:IsShown() or EditModeManagerFrame.editModeActive then return false, "dirty" end
    if c.problem then return false, c.problem end
    if not Matches(request.entry, c) then return false, "mismatch" end
    local row = Decode(request.original, c.pad)
    if not row then return false, "unavailable" end
    local kind = Enum.EditModeLayoutType.Character
    local index = c.index
    if not index then
        local reason
        index, reason = FreeCharacterIndex(c)
        if not index then return false, reason end
    end
    local slot = {name = c.slot and c.slot.name or NewSlotName(c), text = request.original, entry = request.name}
    row.layoutType, row.layoutName, row.layoutIndex = kind, slot.name, nil
    if native.encode(row) ~= slot.text then return false, "unavailable" end
    local changed = not c.index or c.slot.text ~= slot.text
    if changed then
        local data = native.copy(c.data)
        if c.index then
            data.layouts[index] = row
        else
            native.insert(data, index, index + c.offset, row)
        end
        local ok, result = pcall(C_EditMode.SaveLayouts, data)
        if not ok or result == false then return false, "failed" end
    end
    local id, active = ReadBack(c, slot)
    if not id then return false, "failed" end
    -- Persist the verified binding even if native activation is declined.
    -- A retry can select the saved row without allocating another one.
    c.db.slots[c.style] = slot
    if not c.index then
        local ok, result = pcall(C_EditMode.OnLayoutAdded, id, true, false)
        if not ok or result == false then return false, "failed" end
    elseif changed or not active then
        local ok, result = pcall(C_EditMode.SetActiveLayout, id)
        if not ok or result == false then return false, "failed" end
    end
    local confirmed, selected = ReadBack(c, slot)
    if not selected or id ~= confirmed then return false, "failed" end
    return true, changed and "reload" or "loaded"
end

function Library:Commit(request, name)
    if type(request) ~= "table" or not actions[request.action]
        or (AddsCopies(request.action) and request.name ~= nil)
        or (not AddsCopies(request.action) and (not ValidName(request.name) or type(request.entry) ~= "table")) then
        return false, "changed"
    end
    local c, why = Context()
    if not c then return false, why end
    if request.guid ~= c.guid or request.style ~= c.style or request.owners ~= c.owners
        or request.key ~= c.key or request.link ~= c.link or request.profile ~= c.profile
        or request.settings ~= Offhand.db or request.generation ~= Offhand._displayGeometryGeneration
        or request.geometry ~= c.geometry or request.id ~= c.id or request.source ~= c.active.layoutName
        or request.active ~= native.encode(c.active) or request.slot ~= c.slot or request.index ~= c.index
        or (request.name and (request.entry ~= c.db.entries[request.name] or request.original ~= request.entry.text)) then
        return false, "changed"
    end
    if request.panel then
        local label, active = Panel(request.panel)
        if not label then return false, "panel_missing" end
        if label ~= request.panelName or active ~= request.activePanel then return false, "changed" end
    end
    if request.action == "link" then
        if not c.key or c.problem or not Matches(request.entry, c) then return false, "changed" end
        c.db.links = c.db.links or {}
        c.db.links[c.key] = {name = request.name, profile = c.profile, panel = request.panel}
        return true, "saved"
    end
    if request.action == "unlink" then
        if not Linked(c, request.name) then return false, "changed" end
        c.db.links[c.key] = nil
        return true, "saved"
    end
    if request.action == "load" then
        local ok, code = Apply(c, request)
        -- Panel state only follows a verified native selection.
        if ok and request.panel and request.panel ~= request.activePanel then
            if not Offhand.WorkspaceProfiles:Activate(request.panel) then return false, "panel_failed" end
        end
        return ok, code
    end
    if request.action == "import" then return Import(c, request) end
    return Store(c, request, name)
end

-- Recovery can offer a switch. Only the popup's Accept handler can apply it.
function Library:DisplayRequest()
    if not self:HasLinks() then return end
    local c = Context()
    if not c or not c.link or c.problem or c.link.profile ~= c.profile then return end
    if not c.index and not FreeCharacterIndex(c) then return end
    local name = c.link.name
    local entry = c.db.entries[name]
    if not Matches(entry, c) then return end
    local request = Prepare(c, "load", name)
    if not request then return end
    local active = c.index and c.id == c.index + c.offset and c.slot.entry == name
        and c.slot.text == entry.text and (not request.panel or request.panel == request.activePanel)
    return request, active
end

function Library:HasLinks()
    local db = OffhandLayoutDB
    return type(db) == "table" and db.version == 1 and type(db.links) == "table" and next(db.links) ~= nil
end

function Library:SingleLink()
    if not self:HasLinks() or OffhandLayoutDB.guid ~= UnitGUID("player") then return end
    local key = Mainhand:IsNativeGamepadInterface() and "gamepad-single" or "keyboard-single"
    local link = OffhandLayoutDB.links[key]
    if type(link) == "table" and link.profile == (OffhandCharDB and OffhandCharDB.activeProfile or "Default")
        and ValidName(link.name) and type(OffhandLayoutDB.entries) == "table" then
        local entry = OffhandLayoutDB.entries[link.name]
        if type(entry) == "table" then return entry end
    end
end

-- Offhand's panel drag hooks may still be attached after Restore Window.
-- Never route a single-window drop into the spanned workspace snapshot.
function Library:SinglePanelPositions(create, frameName)
    local linked = self:SingleLink()
    if not linked or not create and (type(linked.panels) ~= "table"
        or frameName and not linked.panels[frameName]) then return end
    local c = Context()
    if not c or c.mode ~= "single" or c.problem or not c.index or c.id ~= c.index + c.offset
        or not Linked(c, c.slot.entry) then return end
    local entry = c.db.entries[c.slot.entry]
    if not Matches(entry, c) or c.slot.text ~= entry.text then return end
    if c.link.panel and select(2, Panel(c.link.panel)) ~= c.link.panel then return end
    if create and entry.panels == nil then entry.panels = {} end
    if type(entry.panels) == "table" then return entry.panels end
end

-- Only follow a save if this exact exported row was observed on entering
-- the editor. A login, spec change or an older server download cannot save
-- over a library copy just because a layout with the same name is active.
local editing
function Library:BeginEdit()
    editing = nil
    if not OffhandLayoutDB then return end
    local c = Context()
    if not c or c.problem or not c.index or c.id ~= c.index + c.offset then return end
    local entry = c.db.entries[c.slot.entry]
    if Matches(entry, c) and entry.text == c.slot.text then
        editing = {slot = c.slot, guid = c.guid, style = c.style, entry = entry}
    end
end

function Library:Saved()
    if not editing then return end
    local c = Context()
    if not c or c.guid ~= editing.guid or c.style ~= editing.style or c.slot ~= editing.slot
        or not c.index or c.id ~= c.index + c.offset or not EditModeManagerFrame.editModeActive then return end
    local entry = c.db.entries[c.slot.entry]
    if entry ~= editing.entry or not Matches(entry, c) or entry.text ~= c.slot.text then return end
    local text = native.encode(c.active)
    if text ~= entry.text and text == native.encode(EditModeManagerFrame:GetActiveLayoutInfo())
        and Decode(text, c.pad) then
        entry.text, c.slot.text = text, text
    end
end

function Library:EndEdit()
    editing = nil
end
