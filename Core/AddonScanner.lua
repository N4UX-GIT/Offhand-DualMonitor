local addonFolder, Offhand = ...
local legacyInventory = Offhand.isLegacyWrath and type(GetNumAddOns) == "function"
    and type(GetAddOnInfo) == "function"
local modernInventory = C_AddOns and type(C_AddOns.GetNumAddOns) == "function"
    and type(C_AddOns.GetAddOnInfo) == "function"
if not (modernInventory or legacyInventory) then return end

local Windows = Offhand.LearnedAddonWindows
local resilience = Offhand.AddonResilience
local Scanner = { inventoryOnly = not (Windows and Windows.supportsPlacement) }
Offhand.AddonScanner = Scanner
local ownFolder = addonFolder:lower()
local MAX_RECORDS, HIDDEN_RECORDS, BATCH = 128, 64, 64
-- A toast often gets its anchor and size only when it first fires, so a hidden
-- frame found unplaceable is looked at again after this many sweeps.
local RECHECK_SWEEPS = 15
local active, seen = {}, {}
local recent, sweep = {}, 0
-- Hidden roots found unplaceable, by the sweep that looked. A mode or profile
-- change rechecks them at once.
local skipped = setmetatable({}, {__mode = "k"})
local observedProfile, children, cursor, nextSweep
local enumerating, lastFrame
local function RestartSweep()
    children, nextSweep, enumerating, lastFrame = nil, nil, nil, nil
    if next(skipped) then skipped = setmetatable({}, {__mode = "k"}) end
end
local function Store()
    if Scanner.inventoryOnly then return end
    local db = Offhand.db
    return db and type(db.addonScanner) == "table" and db.addonScanner or nil
end

local function SyncProfile()
    if observedProfile ~= Offhand.db then
        seen, recent = {}, {}
        RestartSweep()
        observedProfile = Offhand.db
    end
end

function Scanner:Mode()
    local s = Store()
    if s and (s.mode == "review" or s.mode == "mainhand") then return s.mode end
    return "off"
end

function Scanner:SetMode(mode)
    if self.inventoryOnly or not Offhand.db or (mode ~= "off" and mode ~= "review" and mode ~= "mainhand") then return end
    local s = Store() or {}
    Offhand.db.addonScanner = s
    s.mode = mode
    if mode == "off" then
        for _, record in pairs(seen) do record.recovery = nil end
    end
    RestartSweep()
    self:Tick()
end

local function Room(records, name, limit)
    if name ~= nil and records[name] then return true end
    local count = 0
    for _ in pairs(records) do
        count = count + 1
        if count >= (limit or MAX_RECORDS) then return false end
    end
    return true
end

local function Manual(name)
    local records = Offhand.db and Offhand.db.learnedAddonWindows
    return type(records) == "table" and records[name]
end

local function HasBridge(owner, name)
    local registry = Offhand.Bridges
    -- Every bridge covering the folder: the one registered under its name and
    -- those listing it in addons.
    local covering = registry and registry:ListForAddon(owner) or {}
    if name and #covering > 0 then
        -- Each bridge answers for a named window. One that only places its
        -- listed alerts owns those alone; any other owns the folder's windows.
        for _, bridge in ipairs(covering) do
            if not bridge.defaultAnchorsOnly then return true end
            if type(bridge.defaultAnchors) == "table" and bridge.defaultAnchors[name] ~= nil then return true end
        end
        return false
    end
    local shared = Offhand.API.GetBridgeNamespace("Shared")
    if shared.defaultBridgeOwners and shared.defaultBridgeOwners[owner] then return true end
    if #covering > 0 then return true end
    local declared = registry and registry:GetInventoryWindows(owner)
    if declared and (not name or declared[name]) then return true end
    for id, spec in pairs(Offhand.AddonWindowCatalog or {}) do
        if id == owner or (type(spec) == "table" and spec.suitePrefix and owner:lower():sub(1, #spec.suitePrefix) == spec.suitePrefix) then
            return true
        end
    end
    return false
end

function Scanner:HasPlacementOwner(owner, name)
    return HasBridge(owner, name)
end

local function Save(s, name, selection, policy)
    if type(s.rules) ~= "table" then s.rules = {} end
    if not Room(s.rules, name) then return end
    local rule = {owner = selection.owner, file = selection.file, policy = policy}
    s.rules[name] = rule
    return rule
end

local function Release(name)
    local state = active[name]
    if state then
        if _G[name] == state.frame then
            local ok, released = pcall(Windows.ReleaseScanPosition, Windows, state)
            if not ok or not released then return false end
        end
        active[name] = nil
    end
    return true
end

-- Keep the last distinct appearances in memory. Sweeping a window that stays
-- open must not push a short-lived alert down the list every four seconds.
local function RememberAppearance(owner, name)
    for i, entry in ipairs(recent) do
        if entry.owner == owner and entry.name == name then table.remove(recent, i); break end
    end
    table.insert(recent, 1, {owner = owner, name = name})
    recent[25] = nil
end

function Scanner:RecentWindows()
    SyncProfile()
    return recent
end

-- A declared alert can appear between sweeps, even in combat. Record its
-- registered name only. The placement action separately inspects the frame.
function Scanner:AlertShown(owner, name, frame)
    if self:Mode() == "off" or not Offhand.db.enabled or frame ~= _G[name] then return end
    local bridge = Offhand.Bridges:Get(owner)
    if not (bridge and bridge.placementFiles and bridge.placementFiles[name]) then return end
    SyncProfile()
    RememberAppearance(owner, name)
end

local function MarkVisible(last, row, name)
    if not last or not last.sweep or last.sweep < sweep - 1 or last.owner ~= row.owner or last.file ~= row.file then
        RememberAppearance(row.owner, name)
    end
    row.sweep = sweep
end

local function Observe(frame, metrics, s)
    local selection = Windows:DescribeSelection(frame)
    if not selection then
        local fixed = Offhand.FixedAddonWindows
        if not frame or not fixed then return end
        if frame.IsVisible and frame:IsVisible() then
            local info = fixed:Inspect(frame)
            if info and Room(seen, info.name) then
                local last = seen[info.name]
                local row = last or {}
                if last and (last.owner ~= info.owner or last.file ~= info.file) then row = {} end
                row.owner, row.file, row.status = info.owner, info.file, info.current and "FIXED" or "IDENTIFY"
                MarkVisible(last, row, info.name)
                seen[info.name] = row
            end
        -- A hidden alert is listed only when it is placeable, and it never
        -- replaces a row or takes room kept for windows the player opened.
        -- EnumerateFrames also yields every nested frame; only roots can be
        -- fixed windows, and only roots are remembered.
        elseif not (skipped[frame] and sweep - skipped[frame] < RECHECK_SWEEPS) then
            local okParent, parent = pcall(frame.GetParent, frame)
            if not okParent or parent ~= UIParent or not Room(seen, nil, HIDDEN_RECORDS) then return end
            local info = fixed:Inspect(frame)
            if not (info and info.current) then
                skipped[frame] = sweep
            elseif not seen[info.name] then
                seen[info.name] = {owner=info.owner, file=info.file, status="FIXED"}
            end
        end
        return
    end
    local name, owner = selection.name, selection.owner
    local rule = type(s.rules) == "table" and s.rules[name]
    local status
    local last = seen[name]
    local recovery = last and last.recovery
    if recovery and (recovery.frame ~= frame or recovery.store ~= s
        or last.owner ~= owner or last.file ~= selection.file) then recovery = nil end
    local problem
    if Manual(name) then status = "MANUAL"
    elseif HasBridge(owner, name) or Offhand.HUDCompatibility.IsExternallyOwnedHUDFrame(frame, name) then status = "BRIDGE"
    elseif rule and (type(rule) ~= "table" or rule.owner ~= owner or rule.file ~= selection.file) then
        status, problem = "CHANGED", "changed"
    elseif rule and rule.policy == "ignore" then status = "IGNORED"
    else
        local state = active[name]
        if state and (state.frame ~= frame or state.store ~= s or state.rule ~= rule) then
            if not Release(name) then return end
            state = nil
        end
        local eligible = Windows:ScanPosition(selection, metrics, state or recovery, false)
        status = eligible and (rule and rule.policy == "mainhand" and "RULE" or "CENTER") or "REVIEW"
        if eligible and s.mode == "mainhand" then
            rule = rule or Save(s, name, selection, "mainhand")
            if not rule then
                status = "FULL"
            elseif rule.policy == "mainhand" then
                if resilience and not resilience:Ready(rule, frame) then return false, nil, true end
                local ok, newState, reason = Windows:ScanPosition(selection, metrics, state or recovery, true)
                problem = reason
                if newState then
                    newState.store, newState.rule = s, rule
                    newState.left, newState.right = metrics.gameLeft, metrics.gameRight
                    newState.bottom, newState.top = metrics.gameBottom, metrics.gameTop
                    active[name] = newState
                end
                status = ok and "RULE" or "REVIEW"
            end
        end
        if state and not eligible then active[name], problem = nil, "yielded" end
    end
    if resilience and rule then resilience:Observe(rule, frame, problem, problem=="anchor-rejected") end
    if not (last and last.owner == owner and last.file == selection.file and last.status == status) and Room(seen, name) then
        seen[name] = {owner = owner, file = selection.file, status = status}
    end
    local row = seen[name]
    if row then
        MarkVisible(last, row, name)
        if s.mode == "review" and (status == "CENTER" or status == "RULE") then
            row.recovery = recovery
            return false, row
        end
        row.recovery = nil
    end
    return s.mode == "mainhand" and status == "RULE" and active[name] ~= nil, nil,
        problem == "anchor-rejected" or problem == "yielded" or problem == "changed"
end

-- Called before generic popup recovery writes a center or rescues a window.
-- This lets discovery see the vendor anchor even on the first OnShow.
function Scanner:BeforeRescue(frame, metrics)
    local s = Store()
    if not s or self:Mode() == "off" or not Windows:CanScan() then return false end
    SyncProfile()
    local ok, moved, reviewed, blocked = pcall(Observe, frame, metrics, s)
    if ok then return moved, reviewed, s, blocked end
    return false, nil, nil, true
end

-- Record only the anchor written by Offhand's popup recovery. A custom position
-- at discovery time has no such record and stays under the addon's control.
function Scanner:CenterRescuedPopup(frame, metrics, x, y)
    local moved, reviewed, store, blocked = self:BeforeRescue(frame, metrics)
    if moved or blocked then return end
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", x, y)
    if reviewed then
        reviewed.recovery = {
            frame = frame, store = store,
            original = {"CENTER", UIParent, "CENTER", 0, 0},
            applied = {"CENTER", UIParent, "CENTER", x, y},
        }
    end
end

function Scanner:Tick()
    SyncProfile()
    if Offhand.FixedAddonWindows then Offhand.FixedAddonWindows:Refresh() end
    local s = Store()
    local enabled = Offhand.db and Offhand.db.enabled and self:Mode() ~= "off"
    if not enabled and not next(active) then return end
    if not Windows:CanScan() then return end
    local metrics = enabled and Offhand.Viewport:GetMetrics()
    for name, state in pairs(active) do
        if not metrics or not metrics.isSpanned or s.mode ~= "mainhand" or state.store ~= s
            or type(s.rules) ~= "table" or state.rule ~= s.rules[name] or Manual(name)
            or state.frame ~= _G[name] or HasBridge(state.rule.owner, name) then
            Release(name)
        elseif state.left ~= metrics.gameLeft or state.right ~= metrics.gameRight
            or state.top ~= metrics.gameTop or state.bottom ~= metrics.gameBottom then
            pcall(Observe, state.frame, metrics, s)
        end
    end
    if not enabled then RestartSweep(); return end
    if not children and not enumerating then
        local now = GetTime()
        if nextSweep and now < nextSweep then return end
        nextSweep = now + 4
        sweep = sweep + 1
        local ok, roots = pcall(function()
            if UIParent:GetNumChildren() <= 4096 then return {UIParent:GetChildren()} end
        end)
        if ok and roots then
            children, cursor = roots, 1
        elseif type(EnumerateFrames) == "function" then
            -- A single GetChildren call cannot return arbitrarily many values.
            -- Walk the frame list incrementally, applying the same root checks.
            enumerating, lastFrame = true, nil
        else return end
    end
    if enumerating then
        for _ = 1, BATCH do
            local ok, frame = pcall(EnumerateFrames, lastFrame)
            if not ok or not frame then
                enumerating, lastFrame = nil, nil
                break
            end
            lastFrame = frame
            pcall(Observe, frame, metrics, s)
        end
        return
    end
    local last = math.min(cursor + BATCH - 1, #children)
    for i = cursor, last do
        pcall(Observe, children[i], metrics, s)
    end
    cursor = last + 1
    if cursor > #children then children = nil end
end

function Scanner:Inventory(titles)
    local names = {}
    local count = legacyInventory and GetNumAddOns or C_AddOns.GetNumAddOns
    local info = legacyInventory and GetAddOnInfo or C_AddOns.GetAddOnInfo
    for index = 1, count() do
        local name, title = info(index)
        if type(name) == "string" and name:lower() ~= ownFolder then
            names[#names + 1] = name
            if titles and type(title) == "string" then
                title = title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
                title = title:match("^%s*(.-)%s*$")
                if title ~= "" then titles[name] = title end
            end
        end
    end
    table.sort(names)
    return names
end

function Scanner:AddonStatus(name)
    if Offhand.CanvasCompatibility.IsAddonLoaded(name) then return "LOADED", HasBridge(name) end
    local disabled
    if legacyInventory then
        local _, _, _, enabled = GetAddOnInfo(name)
        disabled = not enabled or enabled == 0
    elseif type(C_AddOns.GetAddOnEnableState) == "function" then
        disabled = C_AddOns.GetAddOnEnableState(name, UnitGUID("player")) == 0
    end
    return disabled and "DISABLED" or "UNLOADED", HasBridge(name)
end

function Scanner:WindowsFor(owner)
    local byName, rows = {}, {}
    local function Add(name, record, status)
        if type(record) == "table" and record.owner == owner and type(name) == "string" then
            byName[name] = {name = name, owner = owner, file = record.file, status = status, profile = Offhand.db,
                problem = resilience and resilience:Problem(record, _G[name])}
        end
    end
    local s = Store()
    for name, rule in pairs(s and type(s.rules) == "table" and s.rules or {}) do
        if type(rule) == "table" then Add(name, rule, rule.policy == "ignore" and "IGNORED" or "RULE") end
    end
    if observedProfile == Offhand.db then
        for name, row in pairs(seen) do Add(name, row, row.status) end
    end
    for name in pairs(Offhand.Bridges:GetInventoryWindows(owner) or {}) do
        byName[name] = {name = name, owner = owner, status = "DECLARED"}
    end
    local covering = Offhand.Bridges:ListForAddon(owner)
    for _, bridge in ipairs(covering) do
        for name in pairs(type(bridge.defaultAnchors) == "table" and bridge.defaultAnchors or {}) do
            byName[name] = {name = name, owner = owner, status = "COVERED", bridge = bridge}
        end
    end
    local manual = not self.inventoryOnly and Offhand.db and Offhand.db.learnedAddonWindows
    for name, record in pairs(type(manual) == "table" and manual or {}) do Add(name, record, "MANUAL") end
    if not self.inventoryOnly then
        for name, record in pairs(s and type(s.placements) == "table" and s.placements or {}) do
            Add(name, record, Offhand.FixedAddonWindows:HasYielded(name) and "YIELDED" or "PLACED")
            if type(record) == "table" and record.owner == owner and byName[name] then
                byName[name].side = record.side
            end
        end
        for _, bridge in ipairs(covering) do
            for name, file in pairs(bridge.placementFiles or {}) do
                if byName[name] and byName[name].status == "COVERED" then
                    byName[name].file, byName[name].profile = file, Offhand.db
                end
            end
        end
    end
    for name, row in pairs(byName) do
        if resilience and not row.problem and s and type(s.rules) == "table" and not Manual(name) then
            local rule = s.rules[name]
            if type(rule) == "table" and rule.owner == owner and not row.side then
                row.problem = resilience:Problem(rule, _G[name])
            end
        end
        local state = active[name]
        if row.status == "RULE" and state and state.store == s and s.mode == "mainhand"
            and Offhand.db.enabled and state.frame == _G[name]
            and type(s.rules) == "table" and state.rule == s.rules[name] then
            row.status = "ACTIVE"
        end
        rows[#rows + 1] = row
    end
    table.sort(rows, function(a,b) return a.name < b.name end)
    return rows
end

function Scanner:ToggleIgnore(row)
    local s = Store()
    if not s or not row or row.profile ~= Offhand.db or not row.file or row.status == "MANUAL"
        or row.status == "BRIDGE" or Manual(row.name) or HasBridge(row.owner, row.name) then return end
    if row.status == "IGNORED" then
        if s.rules then s.rules[row.name] = nil end
    elseif not Save(s, row.name, row, "ignore") then return end
    seen[row.name] = nil
    RestartSweep()
    self:Tick()
end
