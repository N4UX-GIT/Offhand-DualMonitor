--[[
    Offhand: Multi-Monitor Setup Addon
    Core/Bridges.lua: registry and public services for bridge modules and addons

    A bridge adapts one third-party addon to Offhand. Core modules stay free of
    bridged addon specifics: a bridge registers through Offhand.API and the core
    calls it at fixed, pcall-isolated points. See docs/BRIDGES.md for the contract.

    Bridge contract originally contributed by Kintrok (@DCtheGeek).
--]]

local _, Offhand = ...

local Bridges = { CONTRACT = 1, errors = {} }
Offhand.Bridges = Bridges
Offhand.API = Offhand.API or {}
Offhand.API.BRIDGE_CONTRACT = Bridges.CONTRACT

local registry, order = {}, {}
local resilience = Offhand.AddonResilience
local function ProtectedCall(id, operation, retryable, handler, ...)
    if resilience then return resilience:Call(id, operation, retryable, handler, ...) end
    return pcall(handler, ...)
end
-- Bridge id to the addon folders it covers besides its id (bridge.addons).
local covers = {}
local namespaces, fallbackStorage = {}, {}
local mapProviders = {}
-- Bag providers (bridge.bagProvider) in (order, registration) order, the
-- keyboard toggle actions they own and the bag roots whose close buttons
-- they find.
local bagProviders, bagToggleActions, bagToggleList, bagCloseNames = {}, {}, {}, {}
-- Bridges' own RefreshBags(services) callbacks run at this bag provider order.
local BRIDGE_BAG_ORDER = 60

local function AddBagProvider(id, provider)
    for _, entry in ipairs(bagProviders) do
        if entry.id == id then return end
    end
    local entry = { id = id, provider = provider, sequence = #bagProviders + 1,
        order = type(provider.order) == "number" and provider.order or math.huge }
    bagProviders[#bagProviders + 1] = entry
    table.sort(bagProviders, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.sequence < b.sequence
    end)
    if type(provider.toggleActions) == "table" then
        for _, action in ipairs(provider.toggleActions) do
            if type(action) == "string" and action ~= "" and not bagToggleActions[action] then
                bagToggleActions[action] = entry
                bagToggleList[#bagToggleList + 1] = action
            end
        end
    end
    if type(provider.closeButtonRoots) == "table" then
        for _, name in ipairs(provider.closeButtonRoots) do
            if type(name) == "string" and name ~= "" and not bagCloseNames[name] then bagCloseNames[name] = entry end
        end
    end
end

-- Returns true, or false and one of "id", "bridge", "contract", "duplicate", "pattern".
-- bridge.data is merged like Offhand.API.RegisterAddonData(id, bridge.data),
-- bridge.mapProvider claims its owner for Bridges:CallMap (first wins),
-- bridge.bagProvider joins the bag providers, and bridge.addons (addon folders,
-- for Bridges:ListForAddon) keeps only its non-empty strings; a malformed
-- field is ignored.
function Bridges:Register(id, bridge)
    if type(id) ~= "string" or id == "" then return false, "id" end
    if type(bridge) ~= "table" then return false, "bridge" end
    if bridge.contract ~= self.CONTRACT then return false, "contract" end
    if registry[id] and registry[id] ~= bridge then return false, "duplicate" end
    if type(bridge.data) == "table" then
        local ok, reason = self:MergeData(id, bridge.data)
        if not ok then return false, reason end
    end
    if not registry[id] then
        registry[id] = bridge
        order[#order + 1] = id
    end
    bridge.id = id
    if resilience then
        resilience:Register(id, "bridge")
        resilience:WatchMethods(bridge)
        resilience:WatchMethods(bridge.bagProvider)
        resilience:WatchMethods(bridge.mapProvider)
    end
    covers[id] = nil
    if type(bridge.addons) == "table" then
        local folders = {}
        for _, folder in ipairs(bridge.addons) do
            if type(folder) == "string" and folder ~= "" then folders[#folders + 1] = folder end
        end
        covers[id] = folders
    end
    if type(bridge.catalog) == "table" and type(Offhand.AddonWindowCatalog) == "table" then
        Offhand.AddonWindowCatalog[id] = bridge.catalog
    end
    local provider = bridge.mapProvider
    if type(provider) == "table" and type(provider.owner) == "string" and provider.owner ~= ""
        and not mapProviders[provider.owner] then
        mapProviders[provider.owner] = { id = id, provider = provider }
    end
    if type(bridge.bagProvider) == "table" then AddBagProvider(id, bridge.bagProvider) end
    return true
end

function Bridges:Get(id)
    return registry[id]
end

function Bridges:List()
    local ids = {}
    for index, id in ipairs(order) do ids[index] = id end
    return ids
end

-- The bridges covering an addon folder: the one registered under that id,
-- then every bridge whose addons lists it, in registration order, each once.
function Bridges:ListForAddon(folder)
    local list, seen = {}, {}
    if type(folder) ~= "string" or folder == "" then return list end
    if registry[folder] then
        list[1] = registry[folder]
        seen[registry[folder]] = true
    end
    for _, id in ipairs(order) do
        local bridge = registry[id]
        if not seen[bridge] then
            for _, name in ipairs(covers[id] or {}) do
                if name == folder then
                    list[#list + 1] = bridge
                    seen[bridge] = true
                    break
                end
            end
        end
    end
    return list
end

-- A failing bridge never breaks Offhand or another bridge. Its latest error is
-- kept for diagnostics and the bridge stays registered.
local function Method(id, prefix, provider, name)
    if resilience then return resilience:Method(id, prefix, provider, name) end
    return provider and provider[name]
end
local function Call(id, method, ...)
    local bridge = registry[id]
    local handler = Method(id, "callback.", bridge, method)
    if type(handler) ~= "function" then return false end
    local operation = method
    if method == "Refresh" then
        local reason = ...
        if reason == "tick" or reason == "load" or reason == "geometry" then operation = "Refresh." .. reason end
    end
    local ok, result = ProtectedCall(id, operation, operation == "Refresh.tick", handler, bridge, ...)
    if ok == nil then return false end
    if not ok then
        Bridges.errors[id] = tostring(result)
        return false
    end
    return true, result
end

-- reason: "layout" (Canvas:UpdateLayout), "map" (Canvas:ConfigureWorldMap) or
-- "tick" (the Forever position ticker, twice a second). Can run in combat.
function Bridges:Refresh(reason)
    for _, id in ipairs(order) do Call(id, "Refresh", reason) end
end

-- Enumerate only reviewed, currently owned text. The viewport records
-- the same objects before a resize and rechecks them after it settles.
function Bridges:VisitResizeFonts(button, font)
    for _, id in ipairs(order) do Call(id, "VisitResizeFonts", button, font) end
end

-- The layout refresh runs with geometry writes suspended. Give deferred
-- providers one opportunity to resume without replaying the full refresh.
-- fontRatio is present only when both reference fonts drifted together.
function Bridges:SavePrimaryChatPosition(disabling)
    for _, id in ipairs(order) do Call(id, "SavePrimaryChatPosition", disabling) end
end

function Bridges:DisplaySettled(fontRatio)
    for _, id in ipairs(order) do Call(id, "DisplaySettled", fontRatio) end
end

local function CallBagProvider(entry, method, ...)
    local handler = Method(entry.id, "bag.", entry.provider, method)
    if type(handler) ~= "function" then return false end
    local ok, result = ProtectedCall(entry.id, "bag." .. method, false, handler, ...)
    if not ok then
        Bridges.errors[entry.id] = tostring(result)
        return false
    end
    return true, result
end

-- services: the bag Escape helpers documented in docs/BRIDGES.md. The bag
-- providers' RefreshEscape(services) run in their order, and the bridges' own
-- RefreshBags(services) callbacks run together at order 60, in registration
-- order, so the Escape registrations keep one fixed sequence.
function Bridges:RefreshBags(services)
    local index = 1
    while bagProviders[index] and bagProviders[index].order < BRIDGE_BAG_ORDER do
        CallBagProvider(bagProviders[index], "RefreshEscape", services)
        index = index + 1
    end
    for _, id in ipairs(order) do Call(id, "RefreshBags", services) end
    while bagProviders[index] do
        CallBagProvider(bagProviders[index], "RefreshEscape", services)
        index = index + 1
    end
end

-- Calls method(...) of every bag provider that has it, in provider order,
-- each in pcall (a bag Escape transaction notice such as "CancelEscape").
function Bridges:NotifyBagProviders(method, ...)
    for _, entry in ipairs(bagProviders) do CallBagProvider(entry, method, ...) end
end

-- The bag providers in their order, as { id, provider } entries. Read only:
-- callers on a polling path call the provider's functions inside their own
-- pcall rather than adding one per provider.
function Bridges:GetBagProviders()
    return bagProviders
end

-- Calls method(...) of one entry of GetBagProviders() in pcall. Returns true
-- and the method's first result, or false when the provider lacks the method
-- or it failed (the error is recorded under the provider's bridge id).
function Bridges:CallBagProvider(entry, method, ...)
    if type(entry) ~= "table" or type(entry.provider) ~= "table" then return false end
    return CallBagProvider(entry, method, ...)
end

-- The keyboard binding actions bag providers own, in registration order.
function Bridges:GetBagToggleActions()
    return bagToggleList
end

-- The window a bag provider's own toggle action opens, from that provider's
-- GetToggleFrame(action); nil for an action no provider owns. Runs inside the
-- caller's pcall.
function Bridges:GetBagToggleFrame(action)
    local entry = action ~= nil and bagToggleActions[action]
    if not entry then return nil end
    local ok, frame = CallBagProvider(entry, "GetToggleFrame", action)
    if ok then return frame end
end

-- Extra close buttons of a bag root the provider listing name finds itself
-- (an array), or nil.
function Bridges:GetBagCloseButtons(frame, name)
    local entry = name ~= nil and bagCloseNames[name]
    if not entry then return nil end
    local ok, buttons = CallBagProvider(entry, "GetCloseButtons", frame, name)
    if ok and type(buttons) == "table" then return buttons end
    return nil
end

-- A snapshot never invokes Refresh, discovery or a free-form debug formatter.
-- Keep a failed inspection separate from the provider's live retry state.
function Bridges:VisitSupport(visit)
    local query=(C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if not query then return end
    local function loaded(name)
        local ok,yes=pcall(query,name)
        return ok and not (issecretvalue and issecretvalue(yes)) and yes
    end
    for _,id in ipairs(order) do
        local bridge=registry[id]
        local fn=rawget(bridge,"CollectSupport")
        if type(fn)=="function" and #id<=48 and id:match("^[!%w_.%-]+$") then
            local active=loaded(id)
            if not active then
                for _,alias in ipairs(covers[id] or {}) do
                    if loaded(alias) then active=true; break end
                end
            end
            if active then visit(id,function(probe) fn(bridge,probe) end) end
        end
    end
end

function Bridges:GetDiagnostics()
    local parts = {}
    for _, id in ipairs(order) do
        local ok, text = Call(id, "GetDiagnostics")
        if ok and type(text) == "string" and text ~= "" then parts[#parts + 1] = text end
        if self.errors[id] then parts[#parts + 1] = "Bridge:" .. id .. "=error" end
    end
    if #parts == 0 then return nil end
    return table.concat(parts, " | ")
end

-- Long per-bridge reports for the debug diagnostics mode only; they never
-- join the compact line above. Each entry is { label = ..., text = ... }. A
-- bridge whose text is an array of strings gives one entry per non-empty
-- string, in its order, under the same label.
function Bridges:GetDebugDiagnostics()
    local reports = {}
    for _, id in ipairs(order) do
        local handler = Method(id, "callback.", registry[id], "GetDebugDiagnostics")
        if type(handler) == "function" then
            local ok, label, text = ProtectedCall(id, "GetDebugDiagnostics", false, handler, registry[id])
            if not ok then
                self.errors[id] = tostring(label)
            elseif type(label) == "string" and label ~= "" then
                if type(text) == "string" and text ~= "" then
                    reports[#reports + 1] = { label = label, text = text }
                elseif type(text) == "table" then
                    for _, line in ipairs(text) do
                        if type(line) == "string" and line ~= "" then
                            reports[#reports + 1] = { label = label, text = line }
                        end
                    end
                end
            end
        end
    end
    return reports
end

-- Conflicts bridges report for CanvasCompatibility.GetOwnershipConflicts, in
-- registration order (core sorts them by their order field). context:
-- { mapOwner, mapLabel, positionsMap, bagOwners, SyncsWorldMapMover() }.
function Bridges:GetOwnershipConflicts(context)
    local conflicts = {}
    for _, id in ipairs(order) do
        local ok, list = Call(id, "GetOwnershipConflicts", context)
        if ok and type(list) == "table" then
            for _, conflict in ipairs(list) do
                if type(conflict) == "table" then conflicts[#conflicts + 1] = conflict end
            end
        end
    end
    return conflicts
end

-- Window mover segments of the full compatibility diagnostics line: the
-- non-empty strings bridges return, in registration order. context:
-- { mapOwner, positionsMap, SyncsWorldMapMover() }.
function Bridges:GetMoverDiagnostics(context)
    local parts = {}
    for _, id in ipairs(order) do
        local ok, text = Call(id, "GetMoverDiagnostics", context)
        if ok and type(text) == "string" and text ~= "" then parts[#parts + 1] = text end
    end
    return parts
end

-- With every popup layout pass and after combat, on Forever: a bridge fits
-- its addon's own options window. getMetrics() returns the options metrics
-- (nil while Offhand is off or not spanned), read once per pass.
function Bridges:RefreshAddonOptions(getMetrics)
    for _, id in ipairs(order) do Call(id, "RefreshAddonOptions", getMetrics) end
end

-- True when a bridge's addon has just restored its own single-screen position
-- for this frame, so generic single-screen recovery must leave it alone.
function Bridges:ShouldPreserveSingleScreenPosition(frame, metrics)
    for _, id in ipairs(order) do
        local ok, keep = Call(id, "ShouldPreserveSingleScreenPosition", frame, metrics)
        if ok and keep == true then return true end
    end
    return false
end

-- onWorkspace(frame) is the caller's own test; bridges only name their frames.
function Bridges:IsBagOnWorkspace(onWorkspace)
    if type(onWorkspace) ~= "function" then return false end
    for _, id in ipairs(order) do
        local ok, frames = Call(id, "GetBagFrames")
        if ok and type(frames) == "table" then
            for _, frame in pairs(frames) do
                if onWorkspace(frame) then return true end
            end
        end
    end
    return false
end

-- True when any registered bridge currently provides a live replacement bag frame.
function Bridges:HasCustomBag()
    for _, id in ipairs(order) do
        local ok, frames = Call(id, "GetBagFrames")
        if ok and type(frames) == "table" then
            for _, frame in pairs(frames) do
                if frame ~= nil then return true, id end
            end
        end
    end
    return false
end

-- True while a bridged addon's own unlock/edit mode is active, so Offhand's
-- generic window selection pauses cleanly just like Blizzard Edit Mode.
function Bridges:IsEditModeActive()
    for _, id in ipairs(order) do
        local ok, active = Call(id, "IsEditModeActive")
        if ok and active == true then return true end
    end
    return false
end

-- Optional bridge opt-in for learned placement of a reviewed standalone window
-- belonging to a cataloged bridge addon.
function Bridges:CanLearnPlacement(frame, name, owner, file)
    local bridge = registry[owner]
    if not bridge or type(bridge.catalog) ~= "table" then return false end
    local ok, role = Call(owner, "IdentifyLearnPlacement", frame, name, file)
    if not ok or type(role) ~= "string" then return false end
    local entry = bridge.catalog[role]
    return type(entry) == "table" and entry.learnPlacementFile == file or false
end

-- Snapshot any bridge-owned workspace open state before reload/logout.
function Bridges:CaptureWorkspaceState()
    for _, id in ipairs(order) do Call(id, "CaptureWorkspaceState") end
end

-- Once per reload or logout teardown, ahead of the workspace capture and
-- whether or not that capture runs: stop sampling open state that the
-- teardown is about to hide.
function Bridges:PrepareTransition()
    for _, id in ipairs(order) do Call(id, "PrepareTransition") end
end

-- Every PLAYER_ENTERING_WORLD (login, reload and zone change), before any
-- workspace restore: resume sampling, and on the first one read saved intent.
function Bridges:BeginSession()
    for _, id in ipairs(order) do Call(id, "BeginSession") end
end

-- Every full layout pass, right after Offhand applies its global UI scale and
-- before the viewport updates: re-sync a vendor's scale-dependent state.
function Bridges:RefreshScale()
    for _, id in ipairs(order) do Call(id, "RefreshScale") end
end

-- Once, when the popup bounds handling initializes: a bridge may start its
-- own observation of an addon's presentation windows.
function Bridges:InitializePopupWindows()
    for _, id in ipairs(order) do Call(id, "InitializePopupWindows") end
end

-- Extra setup advice for one onboarding moment ("before-span": the span
-- step's instructions): the non-empty strings bridges return, in
-- registration order, joined by a blank line, or nil.
function Bridges:GetSetupNotes(context)
    local notes = {}
    for _, id in ipairs(order) do
        local ok, note = Call(id, "GetSetupNotes", context)
        if ok and type(note) == "string" and note ~= "" then notes[#notes + 1] = note end
    end
    if #notes == 0 then return nil end
    return table.concat(notes, "\n\n")
end

-- The id of the first bridge whose OwnsFeature(feature) returns a literal
-- true (its addon handles that feature itself, so Offhand yields), or nil.
-- Features: "chatBubbles".
function Bridges:OwnsFeature(feature)
    for _, id in ipairs(order) do
        local ok, owns = Call(id, "OwnsFeature", feature)
        if ok and owns == true then return id end
    end
    return nil
end

-- With the addon window Escape refresh, before its openers are observed:
-- forget placement records older Offhand passes saved for frames whose addon
-- now owns them. services: HasPlacement(name), IsVendorGameplayFrame(frame,
-- name), ForgetPosition(name), ForgetOpen(name).
function Bridges:RetireStalePlacements(services)
    for _, id in ipairs(order) do Call(id, "RetireStalePlacements", services) end
end

-- Restore bridge-owned workspace open state once the span is active.
function Bridges:RestoreWorkspaceState(mode)
    for _, id in ipairs(order) do Call(id, "RestoreWorkspaceState", mode) end
end

-- Pause/hide bridge-owned workspace windows during single-screen recovery
-- without discarding their workspace open intent.
function Bridges:PrepareSingleScreenRecovery(metrics)
    for _, id in ipairs(order) do Call(id, "PrepareSingleScreenRecovery", metrics) end
end

-- True when a bridge currently parks this native Blizzard panel out of sight
-- under its own holder so Offhand's core must leave its anchor/visibility alone:
-- a bridge's IsParkedNativePanel(frame) answers first, in registration order,
-- then the matchers of frame rule parkedNativePanel. The second result is the
-- reason Offhand reports for it, the parking addon's data.parkedReason (else
-- "bridge-parked").
function Bridges:IsParkedNativePanel(frame)
    if not frame then return false end
    for _, id in ipairs(order) do
        local ok, parked = Call(id, "IsParkedNativePanel", frame)
        if ok and parked == true then return true, self:GetParkedReason(id) end
    end
    local addon = self:MatchParkedPanelRule(frame)
    if addon then return true, self:GetParkedReason(addon) end
    return false
end

-- True when a bridge has placed this vendor HUD root itself, so generic popup
-- rescue and panel movement must leave it alone.
function Bridges:IsExternallyOwnedFrame(frame, name)
    if not frame then return false end
    for _, id in ipairs(order) do
        local ok, owned = Call(id, "IsExternallyOwnedFrame", frame, name)
        if ok and owned == true then return true end
    end
    return false
end

-- Runs with the Mainhand transient passes (popups, alerts, toasts), ahead of
-- core's own frames. phase: "hook" (discovery only) or "position". A separate
-- callback rather than a Refresh reason, so other bridges keep their cadence.
function Bridges:RefreshTransientFrames(phase)
    for _, id in ipairs(order) do Call(id, "RefreshTransientFrames", phase) end
end

-- Optional HUD alignment/reset actions offered by active bridges for Offhand's
-- Settings panel, keeping bridge-specific UI text out of core options code.
function Bridges:GetHUDLayoutActions()
    local actions = {}
    for _, id in ipairs(order) do
        local ok, list = Call(id, "GetHUDLayoutActions")
        if ok and type(list) == "table" then
            for _, entry in ipairs(list) do
                if type(entry) == "table" and type(entry.id) == "string" and entry.id ~= "" then
                    actions[#actions + 1] = entry
                end
            end
        end
    end
    return actions
end

-- Launch only on explicit user input. The optional return callback belongs
-- to the UI that opened the editor, never to the third-party addon.
function Offhand.API.OpenHUDEditor(editor, resume)
    return Offhand.CenterGuide and Offhand.CenterGuide:Edit(editor, resume) or false
end

-- Standalone HUD previews can return to layout selection without saving.
function Offhand.API.OpenHUDSetup()
    if Offhand.Wizard and Offhand.Wizard.OpenHUDSetup then Offhand.Wizard:OpenHUDSetup() end
end

function Offhand.API.HUDEditorActions(editor)
    if not editor.Available() then return end
    local label = string.format(Offhand.L.HUD_EDITOR_OPEN, editor.name)
    local help = string.format(Offhand.L[editor.helpKey or "HUD_EDITOR_HELP"], editor.name)
    return {{
        id = editor.name, title = label, status = help, primaryLabel = label, primaryTooltip = help,
        editor = editor,
        onPrimary = function()
            if Offhand.API.OpenHUDEditor(editor) and Offhand.Options then Offhand.Options:Close() end
        end,
    }}
end

-- Addon names whose versions belong in the map integration diagnostics.
function Bridges:GetMapAddons()
    local names, seen = {}, {}
    for _, id in ipairs(order) do
        local list = registry[id].mapAddons
        if type(list) == "table" then
            for _, name in ipairs(list) do
                if type(name) == "string" and name ~= "" and not seen[name] then
                    seen[name] = true
                    names[#names + 1] = name
                end
            end
        end
    end
    return names
end

-- Settings controls a bridge adds to one Options slot ("map", "alerts",
-- "recovery", "help:EDIT_MODE", "mapScaleTitle", "mapDescription"). Each entry
-- needs a non-empty id; entries come out by their order field (unordered ones
-- last), then in bridge registration order.
function Bridges:GetSettingsContributions(slot)
    local found = {}
    for _, id in ipairs(order) do
        local ok, list = Call(id, "GetSettingsContributions", slot)
        if ok and type(list) == "table" then
            for _, entry in ipairs(list) do
                if type(entry) == "table" and type(entry.id) == "string" and entry.id ~= "" then
                    found[#found + 1] = { entry = entry, index = #found + 1,
                        order = type(entry.order) == "number" and entry.order or math.huge }
                end
            end
        end
    end
    table.sort(found, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.index < b.index
    end)
    local contributions = {}
    for index, item in ipairs(found) do contributions[index] = item.entry end
    return contributions
end

-- Runs a bridge's slashCommands[cmd](arg) for a command core does not handle
-- itself. The first registered bridge naming cmd wins. True when a bridge
-- claimed the command, even if its handler failed (the error is recorded).
function Bridges:RunSlashCommand(cmd, arg)
    if type(cmd) ~= "string" or cmd == "" then return false end
    for _, id in ipairs(order) do
        local commands = registry[id].slashCommands
        local handler = type(commands) == "table" and commands[cmd]
        if type(handler) == "function" then
            local ok, problem = ProtectedCall(id, "slash." .. cmd, false, handler, arg)
            if not ok then self.errors[id] = tostring(problem) end
            return true
        end
    end
    return false
end

local function MapResult(id, ok, ...)
    if ok == nil then return end
    if not ok then
        Bridges.errors[id] = tostring((...))
        return
    end
    return ...
end

-- One call into the map provider of the world map owner the caller already
-- resolved: no loop over bridges. Returns the method's own results, or
-- nothing when that owner has no provider or method, or the method failed.
function Bridges:CallMap(owner, method, ...)
    local entry = owner ~= nil and mapProviders[owner]
    local handler = entry and Method(entry.id, "map.", entry.provider, method)
    if type(handler) ~= "function" then return end
    return MapResult(entry.id, ProtectedCall(entry.id, "map." .. method, method == "UpdateFollow",
        handler, entry.provider, ...))
end

-- ---------------------------------------------------------------------
-- Declarative addon data (Offhand.API.RegisterAddonData and bridge.data)
-- ---------------------------------------------------------------------

-- Facts are merged once into the lookup tables below, so the core consumers
-- that read them cost a table read and a short loop, never a pcall per bridge.
-- Only a detector's active or a matcher's verify function runs in pcall, and
-- only after the declarative part has passed.
local merged, sequence = {}, 0
local roles, rules, settings = {}, {}, {}
-- Declared setting name to the first addon's compiled setting.
local settingKeys = {}
local resetKeys, movableFields, movingFields = {}, {}, {}
-- Addon to the reason Offhand reports for the native panels it parks.
local parkedReasons = {}
local guidance, diagnostics = {}, {}
-- Addon window index (data.windows): name or pattern to the bridge id that
-- identifies it, owner folder to the bridge id that answers for its roots.
local windowSourceless, windowNames, windowPatterns, windowOwners = {}, {}, {}, {}
local windowInventory = {}
local windowHeaderDrag = {}
local openers = { slash = {}, globals = {}, methods = {}, links = {}, linkSet = {} }

local function NonEmpty(value)
    return type(value) == "string" and value ~= ""
end

-- A failing data function counts as false and is recorded under its addon.
local function Guarded(addon, operation, fn, ...)
    if type(fn) ~= "function" then return false end
    local ok, result = ProtectedCall(addon, operation, false, fn, ...)
    if not ok then
        Bridges.errors[addon] = tostring(result)
        return false
    end
    return result == true
end

-- No pcall: these run on per-frame ownership checks, and the checks they
-- replace called the query directly.
local function AddonLoaded(name)
    local query = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if type(query) ~= "function" then return false end
    return query(name) and true or false
end

-- Detector: loaded="Folder", global="Name", present="Name" (loaded or a global
-- of that name), anyOf={Detector, ...}, forever=true, active=function(). Every
-- field given must pass. No detector means always present.
local function Detect(spec, addon)
    if spec == nil then return true end
    if type(spec) ~= "table" then return false end
    if spec.forever and Offhand.isForever ~= true then return false end
    if spec.global ~= nil and _G[spec.global] == nil then return false end
    if spec.loaded ~= nil and not AddonLoaded(spec.loaded) then return false end
    if spec.present ~= nil and not AddonLoaded(spec.present) and _G[spec.present] == nil then
        return false
    end
    if type(spec.anyOf) == "table" then
        local any = false
        for _, option in ipairs(spec.anyOf) do
            if Detect(option, addon) then any = true; break end
        end
        if not any then return false end
    end
    if spec.active ~= nil then return Guarded(addon, "detector", spec.active) end
    return true
end

-- FrameMatcher selectors (any one selects the frame): names, patterns,
-- identity={"Global", ...}, widget={global, key}, index={global, key},
-- field="key", fieldTrue="key". Qualifiers (all must pass): when=Detector,
-- parent="GlobalFrame", then verify=function(frame, name).
local function MatchesPattern(name, pattern, addon)
    local ok, start = pcall(string.find, name, pattern)
    if ok then return start ~= nil end
    Bridges.errors[addon] = tostring(start)
    return false
end

local function Selects(matcher, names, frame, name, addon)
    if type(name) == "string" then
        if names[name] then return true end
        if type(matcher.patterns) == "table" then
            for _, pattern in ipairs(matcher.patterns) do
                if MatchesPattern(name, pattern, addon) then return true end
            end
        end
    end
    if frame == nil then return false end
    if type(matcher.identity) == "table" then
        for _, global in ipairs(matcher.identity) do
            if _G[global] == frame then return true end
        end
    end
    local widget = matcher.widget
    if type(widget) == "table" then
        local holder = _G[widget[1]]
        if type(holder) == "table" and rawget(holder, widget[2]) == frame then return true end
    end
    local index = matcher.index
    if type(index) == "table" and type(name) == "string" and _G[name] == frame then
        local store = _G[index[1]]
        local entry = type(store) == "table" and store[name]
        if type(entry) == "table" and entry[index[2]] == name then return true end
    end
    if type(frame) == "table" then
        if matcher.field ~= nil and frame[matcher.field] ~= nil then return true end
        if matcher.fieldTrue ~= nil and frame[matcher.fieldTrue] == true then return true end
    end
    return false
end

local function Matches(compiled, frame, name)
    local matcher = compiled.matcher
    if not Selects(matcher, compiled.names, frame, name, compiled.addon) then return false end
    if matcher.when ~= nil and not Detect(matcher.when, compiled.addon) then return false end
    if matcher.parent ~= nil and (type(frame) ~= "table" or type(frame.GetParent) ~= "function"
        or frame:GetParent() ~= _G[matcher.parent]) then return false end
    if matcher.verify ~= nil then return Guarded(compiled.addon, "matcher", matcher.verify, frame, name) end
    return true
end

local function Rule(ruleName)
    local rule = rules[ruleName]
    if not rule then
        rule = { set = {}, list = {}, names = {}, listed = {} }
        rules[ruleName] = rule
    end
    return rule
end

local function ListName(rule, name)
    if not rule.listed[name] then
        rule.listed[name] = true
        rule.names[#rule.names + 1] = name
    end
end

-- A plain name, or a matcher with only names, compiles into the rule's name
-- set; every other matcher goes into the rule's short list.
local function CompileMatcher(rule, matcher, addon)
    if NonEmpty(matcher) then
        rule.set[matcher] = true
        ListName(rule, matcher)
        return
    end
    if type(matcher) ~= "table" then return end
    local plain, names = true, {}
    for key in pairs(matcher) do
        if key ~= "names" then plain = false; break end
    end
    if type(matcher.names) == "table" then
        for _, name in ipairs(matcher.names) do
            if NonEmpty(name) then
                names[name] = true
                ListName(rule, name)
            end
        end
    end
    if plain then
        for name in pairs(names) do rule.set[name] = true end
    else
        rule.list[#rule.list + 1] = { matcher = matcher, names = names, addon = addon }
    end
end

local function AddField(list, field)
    if not NonEmpty(field) then return end
    for _, known in ipairs(list) do
        if known == field then return end
    end
    list[#list + 1] = field
end

local function ByOrder(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return a.sequence < b.sequence
end

local function Ordered(list, entry, addon)
    sequence = sequence + 1
    list[#list + 1] = { entry = entry, addon = addon, sequence = sequence,
        order = type(entry.order) == "number" and entry.order or math.huge }
    table.sort(list, ByOrder)
end

local function IndexNames(index, list, addon)
    if type(list) ~= "table" then return end
    for _, name in ipairs(list) do
        if NonEmpty(name) and not index[name] then index[name] = addon end
    end
end

local function AppendNames(target, list)
    if type(list) ~= "table" then return end
    for _, name in ipairs(list) do
        if NonEmpty(name) then target[#target + 1] = name end
    end
end

-- windows: sourceless and names (exact root names; the first addon to list a
-- name keeps it), patterns (tried in registration order), owners (the owner
-- folders its IdentifyWindow returns), headerDrag, and openers (slash,
-- globals, methods = { { get = function, key = "Method" } }, links =
-- { { link = "text", when = detector } }).
local function MergeWindows(addon, windows)
    IndexNames(windowSourceless, windows.sourceless, addon)
    IndexNames(windowNames, windows.names, addon)
    IndexNames(windowOwners, windows.owners, addon)
    -- Browsing declared roots must also work before the addon creates a frame.
    if type(windows.inventory) == "table" then
        for folder, names in pairs(windows.inventory) do
            if NonEmpty(folder) and type(names) == "table" then
                windowInventory[folder] = windowInventory[folder] or {}
                IndexNames(windowInventory[folder], names, addon)
            end
        end
    end
    if type(windows.patterns) == "table" then
        for _, pattern in ipairs(windows.patterns) do
            if NonEmpty(pattern) then windowPatterns[#windowPatterns + 1] = { pattern = pattern, id = addon } end
        end
    end
    if windows.headerDrag == true then windowHeaderDrag[addon] = true end
    local list = windows.openers
    if type(list) ~= "table" then return end
    AppendNames(openers.slash, list.slash)
    AppendNames(openers.globals, list.globals)
    for _, method in ipairs(type(list.methods) == "table" and list.methods or {}) do
        if type(method) == "table" and type(method.get) == "function" and NonEmpty(method.key) then
            openers.methods[#openers.methods + 1] = { get = method.get, key = method.key, addon = addon }
        end
    end
    for _, entry in ipairs(type(list.links) == "table" and list.links or {}) do
        if type(entry) == "table" and NonEmpty(entry.link) then
            openers.links[#openers.links + 1] = { when = entry.when, addon = addon }
            openers.linkSet[entry.link] = true
        end
    end
end

-- Lua checks a pattern lazily. Probe its bracket classes, escapes and captures
-- even when a literal prefix would prevent the matcher from reaching them.
local function ValidPattern(pattern)
    if type(pattern) ~= "string" then return false end
    local i, count, open, closed = 1, 0, {}, {}
    while i <= #pattern do
        local c = pattern:sub(i, i)
        if c == "%" then
            i = i + 1
            c = pattern:sub(i, i)
            if c == "" then return false end
            if c == "b" then
                i = i + 2
                if i > #pattern then return false end
            elseif c == "f" then
                if pattern:sub(i + 1, i + 1) ~= "[" then return false end
            elseif c:match("^%d$") and not closed[tonumber(c)] then
                return false
            end
        elseif c == "[" then
            i = i + 1
            if pattern:sub(i, i) == "^" then i = i + 1 end
            repeat
                if pattern:sub(i, i) == "%" then i = i + 1 end
                i = i + 1
                if i > #pattern then return false end
            until pattern:sub(i, i) == "]"
        elseif c == "(" then
            count = count + 1
            if count > 32 then return false end
            open[#open + 1] = count
        elseif c == ")" then
            if #open == 0 then return false end
            closed[table.remove(open)] = true
        end
        i = i + 1
    end
    return #open == 0
end

local function ValidPatterns(selector)
    if type(selector) ~= "table" or type(selector.patterns) ~= "table" then return true end
    for _, pattern in ipairs(selector.patterns) do
        if not ValidPattern(pattern) then return false end
    end
    return true
end

local function ValidDataPatterns(data)
    if not ValidPatterns(data.windows) then return false end
    for _, matchers in pairs(type(data.frameRules) == "table" and data.frameRules or {}) do
        if type(matchers) == "table" then
            for _, matcher in ipairs(matchers) do
                if not ValidPatterns(matcher) then return false end
            end
        end
    end
    return true
end

-- data: ownership, frameRules, moverFields, catalogs, windows, settings,
-- guidance, diagnostics and parkedReason (see docs/BRIDGES.md). Unknown keys are ignored. A
-- data table merges only once.
-- Returns true, or false and one of "id", "data", "pattern".
function Bridges:MergeData(addon, data)
    if not NonEmpty(addon) then return false, "id" end
    if type(data) ~= "table" then return false, "data" end
    if merged[data] then return true end
    if not ValidDataPatterns(data) then
        self.errors[addon] = "Invalid Lua pattern in bridge data"
        return false, "pattern"
    end
    merged[data] = true
    if resilience then resilience:Register(addon, "data") end
    if type(data.ownership) == "table" then
        for _, entry in ipairs(data.ownership) do
            if type(entry) == "table" and NonEmpty(entry.role) and NonEmpty(entry.name) then
                local list = roles[entry.role] or {}
                roles[entry.role] = list
                Ordered(list, entry, addon)
                if entry.role == "map.fade" then self.fadeRevision = (self.fadeRevision or 0) + 1 end
            end
        end
    end
    if type(data.guidance) == "table" then
        for _, entry in ipairs(data.guidance) do
            if type(entry) == "table" and NonEmpty(entry.id) then Ordered(guidance, entry, addon) end
        end
    end
    if type(data.diagnostics) == "table" then
        for _, entry in ipairs(data.diagnostics) do
            if type(entry) == "table" and NonEmpty(entry.slot) and NonEmpty(entry.label) then
                local list = diagnostics[entry.slot] or {}
                diagnostics[entry.slot] = list
                Ordered(list, entry, addon)
            end
        end
    end
    if type(data.frameRules) == "table" then
        for ruleName, matchers in pairs(data.frameRules) do
            if NonEmpty(ruleName) and type(matchers) == "table" then
                local rule = Rule(ruleName)
                for _, matcher in ipairs(matchers) do CompileMatcher(rule, matcher, addon) end
            end
        end
    end
    local fields = data.moverFields
    if type(fields) == "table" then
        for _, field in ipairs(type(fields.movable) == "table" and fields.movable or {}) do
            AddField(movableFields, field)
        end
        for _, field in ipairs(type(fields.moving) == "table" and fields.moving or {}) do
            AddField(movingFields, field)
        end
    end
    if type(data.catalogs) == "table" and type(Offhand.AddonWindowCatalog) == "table" then
        for folder, catalog in pairs(data.catalogs) do
            if NonEmpty(folder) and type(catalog) == "table" then
                Offhand.AddonWindowCatalog[folder] = catalog
            end
        end
    end
    if type(data.windows) == "table" then MergeWindows(addon, data.windows) end
    if NonEmpty(data.parkedReason) and not parkedReasons[addon] then parkedReasons[addon] = data.parkedReason end
    if type(data.settings) == "table" then
        local own = settings[addon] or {}
        settings[addon] = own
        for key, spec in pairs(data.settings) do
            if NonEmpty(key) and type(spec) == "table" and not own[key] then
                local compiled = {
                    key = NonEmpty(spec.legacyKey) and spec.legacyKey or key,
                    store = spec.store == "character" and "character" or "profile",
                    default = spec.default,
                }
                own[key] = compiled
                if not settingKeys[key] then settingKeys[key] = compiled end
                if compiled.store == "character" and spec.resetOnCharacterChange == true then
                    resetKeys[#resetKeys + 1] = compiled.key
                end
            end
        end
    end
    return true
end

-- Ownership roles: entries come in (order, registration) order, and only
-- entries whose detector passes count. accept(entry), when given, is the
-- caller's own test of a present entry's facts (called directly, no pcall).
function Bridges:HasRole(role, accept)
    local list = roles[role]
    if not list then return false end
    for _, item in ipairs(list) do
        if Detect(item.entry.detect, item.addon) and (not accept or accept(item.entry)) then return true end
    end
    return false
end

-- Returns the names of the present owners of role and their entries.
function Bridges:GetRoleOwners(role, accept)
    local names, entries = {}, {}
    for _, item in ipairs(roles[role] or {}) do
        if Detect(item.entry.detect, item.addon) and (not accept or accept(item.entry)) then
            names[#names + 1] = item.entry.name
            entries[#entries + 1] = item.entry
        end
    end
    return names, entries
end

-- Returns the name and entry of the first present owner of role, or nil.
function Bridges:FirstRoleOwner(role)
    for _, item in ipairs(roles[role] or {}) do
        if Detect(item.entry.detect, item.addon) then return item.entry.name, item.entry end
    end
    return nil
end

-- Resolve a saved signature using the registrations, even when its suite
-- is disabled now. Module changes within one suite keep the same identity.
function Bridges:LayoutSuite(signature)
    if type(signature) ~= "string" then return nil end
    local suite = ""
    local names = {}
    for name in signature:gmatch("[^:]+") do names[name] = true end
    for _, item in ipairs(roles["hud.layoutSignature"] or {}) do
        if item.entry.suitePattern and names[item.entry.name] then
            if suite ~= "" and suite ~= item.addon then return nil end
            suite = item.addon
        end
    end
    return suite
end

-- Every entry of role in order, present or not (for facts about a role's
-- possible owners, such as the layout signature's suite fields).
function Bridges:GetRoleEntries(role)
    local entries = {}
    for index, item in ipairs(roles[role] or {}) do entries[index] = item.entry end
    return entries
end

-- The first entry of role named name, present or not, or nil (for facts about
-- an owner a caller already resolved by name). No detector runs.
function Bridges:GetRoleEntry(role, name)
    for _, item in ipairs(roles[role] or {}) do
        if item.entry.name == name then return item.entry end
    end
    return nil
end

-- Guidance entries in (order, registration) order, and for each one whether
-- its suffixWhen detector passes (a suffix is added only then).
function Bridges:GetGuidanceEntries()
    local entries, suffixes = {}, {}
    for index, item in ipairs(guidance) do
        entries[index] = item.entry
        suffixes[index] = item.entry.suffixWhen ~= nil and Detect(item.entry.suffixWhen, item.addon) or false
    end
    return entries, suffixes
end

-- Diagnostic segments of slot in (order, registration) order, and for each
-- one whether its detect detector passes (false when it has none). The
-- consumer formats them; a segment's value function is its to pcall.
function Bridges:GetDiagnosticSegments(slot)
    local entries, present = {}, {}
    for index, item in ipairs(diagnostics[slot] or {}) do
        entries[index] = item.entry
        present[index] = item.entry.detect ~= nil and Detect(item.entry.detect, item.addon) or false
    end
    return entries, present
end

-- True when a frame rule matches. The name set is one table read; the other
-- matchers of the rule are tried in registration order.
function Bridges:MatchFrame(ruleName, frame, name)
    local rule = rules[ruleName]
    if not rule then return false end
    if type(name) == "string" and rule.set[name] then return true end
    for _, compiled in ipairs(rule.list) do
        if Matches(compiled, frame, name) then return true end
    end
    return false
end

-- The addon whose frame rule parkedNativePanel matches frame (tested without
-- a name), or nil; for Bridges:IsParkedNativePanel.
function Bridges:MatchParkedPanelRule(frame)
    local rule = rules.parkedNativePanel
    if not rule then return nil end
    for _, compiled in ipairs(rule.list) do
        if Matches(compiled, frame, nil) then return compiled.addon end
    end
    return nil
end

-- The reason addon declared for the native panels it parks
-- (data.parkedReason), else "bridge-parked".
function Bridges:GetParkedReason(addon)
    return parkedReasons[addon] or "bridge-parked"
end

-- The same rule tested by name alone: frame selectors and parent never match.
function Bridges:MatchName(ruleName, name)
    return self:MatchFrame(ruleName, nil, name)
end

-- Every literal name the rule's matchers list, in registration order, without
-- evaluating qualifiers.
function Bridges:GetRuleNames(ruleName)
    local copy = {}
    for index, name in ipairs(rules[ruleName] and rules[ruleName].names or {}) do copy[index] = name end
    return copy
end

-- The frame the rule's first resolving widget matcher holds now (an anonymous
-- root reached through a named holder), and that holder's global name, or
-- nil. Qualifiers are not evaluated.
function Bridges:GetRuleWidget(ruleName)
    for _, compiled in ipairs(rules[ruleName] and rules[ruleName].list or {}) do
        local widget = compiled.matcher.widget
        if type(widget) == "table" then
            local holder = _G[widget[1]]
            local frame = type(holder) == "table" and rawget(holder, widget[2]) or nil
            if frame ~= nil then return frame, widget[1] end
        end
    end
end

function Bridges:GetInventoryWindows(folder)
    return windowInventory[folder]
end

local function WindowResult(id, ok, owner, role)
    if not ok then
        Bridges.errors[id] = tostring(owner)
        return nil
    end
    if owner == nil then return nil end
    return owner, role
end

local function CallWindow(id, frame, name, source)
    local bridge = registry[id]
    local handler = Method(id, "callback.", bridge, "IdentifyWindow")
    if type(handler) ~= "function" then return nil end
    return WindowResult(id, ProtectedCall(id, "IdentifyWindow", false, handler, bridge, frame, name, source))
end

-- Identifies an addon window root: returns the owner folder and window role
-- of the one bridge whose window index lists the name, or nil. A sourceless
-- name is answered before the source is read; any other listed name or
-- matching pattern needs readSource(frame) to return the source location
-- first. An exact name decides alone; patterns are tried in registration
-- order until one bridge answers. No other bridge is called.
function Bridges:IdentifyWindow(frame, name, readSource)
    if type(name) ~= "string" then return nil end
    local id = windowSourceless[name]
    if id then return CallWindow(id, frame, name, nil) end
    local source
    id = windowNames[name]
    if id then
        source = readSource(frame)
        if not source then return nil end
        return CallWindow(id, frame, name, source)
    end
    for _, entry in ipairs(windowPatterns) do
        if MatchesPattern(name, entry.pattern, entry.id) then
            if source == nil then
                source = readSource(frame)
                if not source then return nil end
            end
            local owner, role = CallWindow(entry.id, frame, name, source)
            if owner ~= nil then return owner, role end
        end
    end
    return nil
end

-- The close buttons of a root identified for owner, from the bridge listing
-- that owner; nil when none answers with a table.
function Bridges:GetWindowCloseButtons(frame, owner, name)
    local id = owner ~= nil and windowOwners[owner]
    if not id then return nil end
    local ok, buttons = Call(id, "GetWindowCloseButtons", frame, owner, name)
    if ok and type(buttons) == "table" then return buttons end
    return nil
end

-- True when the bridge listing owner asks for its roots' header drags to be
-- observed as well.
function Bridges:WindowUsesHeaderDrag(owner)
    local id = owner ~= nil and windowOwners[owner]
    return id and windowHeaderDrag[id] or false
end

-- Calls observe(owner, key) for every opener of kind in registration order:
-- "slash" (SlashCmdList keys), "globals" (_G keys) or "methods" (the table
-- each get() returns, read in pcall).
function Bridges:ObserveWindowOpeners(kind, observe)
    if kind == "slash" then
        for _, key in ipairs(openers.slash) do observe(SlashCmdList, key) end
    elseif kind == "globals" then
        for _, key in ipairs(openers.globals) do observe(_G, key) end
    elseif kind == "methods" then
        for _, method in ipairs(openers.methods) do
            local ok, owner = ProtectedCall(method.addon, "opener." .. method.key, false, method.get)
            if ok then
                observe(owner, method.key)
            else
                self.errors[method.addon] = tostring(owner)
            end
        end
    end
end

-- True when an opener link's detector passes, so a settings link observer
-- is worth installing; IsWindowOpenerLink tells such links apart.
function Bridges:HasWindowOpenerLinks()
    for _, entry in ipairs(openers.links) do
        if Detect(entry.when, entry.addon) then return true end
    end
    return false
end

function Bridges:IsWindowOpenerLink(link)
    return type(link) == "string" and openers.linkSet[link] == true
end

-- True when an external mover marks the frame movable (a field equal to
-- true) or moving (a set field). Plain field reads, no pcall: hot path.
function Bridges.IsExternallyMovable(frame)
    if not frame then return false end
    for index = 1, #movableFields do
        if frame[movableFields[index]] == true then return true end
    end
    return false
end

-- The looser form some callers have always used: the movable mark is set to
-- anything truthy.
function Bridges.HasExternalMoverMark(frame)
    if not frame then return false end
    for index = 1, #movableFields do
        if frame[movableFields[index]] then return true end
    end
    return false
end

function Bridges.IsExternallyMoving(frame)
    if not frame then return false end
    for index = 1, #movingFields do
        if frame[movingFields[index]] then return true end
    end
    return false
end

-- Stored keys of character settings that a character change clears.
function Bridges:GetCharacterResetKeys()
    local copy = {}
    for index, key in ipairs(resetKeys) do copy[index] = key end
    return copy
end

-- Stored key to declared default for every profile setting with a default.
function Bridges:GetSettingDefaults()
    local defaults = {}
    for _, own in pairs(settings) do
        for _, spec in pairs(own) do
            if spec.store == "profile" and spec.default ~= nil then defaults[spec.key] = spec.default end
        end
    end
    return defaults
end

-- The stored profile key of the setting the first registered addon declared
-- under key, or nil: core reads a record an addon names (such as the custom
-- bag workspace record) by its declared name.
function Bridges:GetSettingKey(key)
    local spec = settingKeys[key]
    return spec and spec.store == "profile" and spec.key or nil
end

local function SettingSpec(id, key, store)
    local own = settings[id]
    local spec = own and own[key]
    if spec and spec.store == store then return spec end
end

local function ReadSetting(spec, store)
    if not spec then return nil end
    local value
    if type(store) == "table" then value = store[spec.key] end
    if value == nil then return spec.default end
    return value
end

local function WriteSetting(spec, store, value)
    if not spec or type(store) ~= "table" then return false end
    store[spec.key] = value
    return true
end

-- ---------------------------------------------------------------------
-- Public services for bridges (Offhand.API)
-- ---------------------------------------------------------------------

function Offhand.API.RegisterBridge(id, bridge)
    return Bridges:Register(id, bridge)
end

-- Keep load and geometry callbacks under the same isolation as normal
-- dispatch. Never fan out a single addon's callback to every integration.
function Offhand.API.RefreshBridge(id, reason)
    return Call(id, "Refresh", reason)
end

-- For a bridge's own hooks and independently refreshed components. Match
-- pcall's result shape, including nil holes, and leave retry policy to core.
function Offhand.API.CallBridgeFeature(id, feature, callback, ...)
    if not NonEmpty(id) or not NonEmpty(feature) or type(callback) ~= "function" then return false end
    return ProtectedCall(id, "feature." .. feature, false, callback, ...)
end

-- Facts about an addon without a bridge object: it never appears in
-- Bridges:List() and needs no Refresh. Returns true, or false and one of
-- "id", "data".
function Offhand.API.RegisterAddonData(addon, data)
    return Bridges:MergeData(addon, data)
end

-- Check only the methods needed by the current feature. The caller still
-- checks ownership, schema and live geometry before permitting a write.
function Offhand.API.HasBridgeMethods(id, feature, provider, ...)
    if not NonEmpty(id) or not NonEmpty(feature) or select("#", ...) == 0 then return false end
    local missing
    for i = 1, select("#", ...) do
        local method = select(i, ...)
        if not NonEmpty(method) then return false end
        if type(provider) ~= "table" or type(provider[method]) ~= "function" then
            missing = method
            break
        end
    end
    if resilience then resilience:Capability(id, feature, missing) end
    return missing == nil
end

-- Call after the adapter has established ownership and the default anchor.
-- Snapshot the one or two original points just before the guarded write.
local anchorNames = {CENTER=true, TOP=true, BOTTOM=true, LEFT=true, RIGHT=true,
    TOPLEFT=true, TOPRIGHT=true, BOTTOMLEFT=true, BOTTOMRIGHT=true}
local function ValidAnchor(point)
    if type(point) ~= "table" then return false end
    for i = 1, 5 do
        if issecretvalue and issecretvalue(point[i]) then return false end
    end
    return anchorNames[point[1]] and anchorNames[point[3]]
        and (point[2] == nil or type(point[2]) == "table")
        and type(point[4]) == "number" and math.abs(point[4]) < math.huge
        and type(point[5]) == "number" and math.abs(point[5]) < math.huge
end

local function PlaceBridgeWindow(id, feature, frame, target, second, inPlace)
    if not ValidAnchor(target) or (second ~= nil and not ValidAnchor(second)) then return false end
    if frame.IsForbidden and frame:IsForbidden() then return false end
    if frame.IsProtected and frame:IsProtected() and (not InCombatLockdown or InCombatLockdown()) then return false end
    if inPlace then
        if not Offhand.API.HasBridgeMethods(id, feature, frame, "GetNumPoints", "GetPoint", "SetPoint") then return false end
    elseif not Offhand.API.HasBridgeMethods(id, feature, frame, "GetNumPoints", "GetPoint",
        "ClearAllPoints", "SetPoint") then return false end
    local count = frame:GetNumPoints()
    if issecretvalue and issecretvalue(count) then return false end
    if count ~= 1 and count ~= 2 then return false end
    local original = {frame:GetPoint(1)}
    local other = count == 2 and {frame:GetPoint(2)} or nil
    if not ValidAnchor(original) or (other and not ValidAnchor(other)) then return false end
    if inPlace and (other or original[1] ~= target[1]) then return false end
    return resilience:ApplyDefault(id, feature, frame, target, original, second, other, inPlace, .01)
end

local function GuardPlacement(id, feature, frame, target, second, inPlace)
    if not resilience or not NonEmpty(id) or not NonEmpty(feature) or type(frame) ~= "table"
        or (issecretvalue and (issecretvalue(frame) or issecretvalue(target) or issecretvalue(second))) then return false end
    local ok, placed = ProtectedCall(id, "placement." .. feature, false, PlaceBridgeWindow,
        id, feature, frame, target, second, inPlace)
    return ok and placed == true
end

function Offhand.API.PlaceBridgeWindow(id, feature, frame, target, second)
    return GuardPlacement(id, feature, frame, target, second, false)
end

-- A single same-point replacement preserves the prior anchor if SetPoint
-- rejects the change. Never clear a secure bar to change its offset.
function Offhand.API.UpdateBridgePoint(id, feature, frame, target)
    return GuardPlacement(id, feature, frame, target, nil, true)
end

-- Legacy single-provider registrations still reject accidental replacements.
-- Built-in suites opt into a selector that implements the same UI contract.
function Offhand.API.RegisterHUDTransfer(provider, selector)
    if type(provider) ~= "table" or not NonEmpty(provider.id) then return false, "provider" end
    local prior = Offhand.HUDTransfer
    if not prior or prior == provider then
        Offhand.HUDTransfer = provider
        return true
    end
    if not selector or type(selector.Add) ~= "function" then return false, "duplicate" end
    if prior ~= selector and not selector:Add(prior) then return false, "duplicate" end
    if not selector:Add(provider) then return false, "duplicate" end
    Offhand.HUDTransfer = selector
    return true
end

function Offhand.API.IsHUDEditing()
    return Bridges:IsEditModeActive()
end

-- The Mainhand Edit Mode layout a HUD transfer reads (read only): with
-- geometryOnly just { rect, controller }, else the source and generated
-- layouts, the projected transfer layout and the review state, or nil when
-- there is no layout to transfer. targetSizes: replacement bar sizes by
-- action bar system index.
function Offhand.API.GetHUDTransferSource(geometryOnly, targetSizes)
    local mainhand = Offhand.Mainhand
    if not mainhand or type(mainhand.GetHUDTransferSource) ~= "function" then return nil end
    return mainhand:GetHUDTransferSource(geometryOnly, targetSizes)
end

-- Saves the rows' native anchors as a separate, inactive Edit Mode layout
-- (Offhand HUD - Blizzard). Returns true and the layout name, or false and a
-- reason (see GetLayoutFailureText).
function Offhand.API.SaveHUDTransferFallback(context, rows)
    local mainhand = Offhand.Mainhand
    if not mainhand or type(mainhand.SaveHUDTransferFallback) ~= "function" then return false, "unavailable" end
    return mainhand:SaveHUDTransferFallback(context, rows)
end

-- Settings a bridge declared in data.settings, read from and written to the
-- same profile (Offhand's settings) or character (OffhandCharDB) key as
-- before, so nothing migrates. A read of an unset key gives the declared
-- default; an undeclared key or a key of the other store reads nil and does
-- not write. A write returns true when it was stored.
function Offhand.API.GetBridgeSetting(id, key)
    return ReadSetting(SettingSpec(id, key, "profile"), Offhand.db)
end

function Offhand.API.SetBridgeSetting(id, key, value)
    return WriteSetting(SettingSpec(id, key, "profile"), Offhand.db, value)
end

function Offhand.API.GetBridgeCharacterSetting(id, key)
    return ReadSetting(SettingSpec(id, key, "character"), _G.OffhandCharDB)
end

function Offhand.API.SetBridgeCharacterSetting(id, key, value)
    return WriteSetting(SettingSpec(id, key, "character"), _G.OffhandCharDB, value)
end

-- Core state a bridge needs, each read the way core itself reads it.
function Offhand.API.IsEnabled()
    local db = Offhand.db
    return type(db) == "table" and db.enabled and true or false
end

function Offhand.API.IsLegacyWrathClient()
    return Offhand.isLegacyWrath == true
end

function Offhand.API.IsCoAClient()
    if not Offhand.isLegacyWrath or Offhand.clientBuild ~= "12340" then return false end
    local mode = Enum and Enum.RealmGameMode and Enum.RealmGameMode.ConquestOfAzeroth
    if not mode or not C_GameMode or type(C_GameMode.IsGameModeActive) ~= "function" then return false end
    local ok, active = pcall(C_GameMode.IsGameModeActive, C_GameMode, mode)
    if ok and active == true then return true end
    -- Pale Reach reports Freepick even on a CoA Tinker. The active CoA class
    -- distinguishes that character from an Ascension classless Hero.
    local classes = Enum.Class
    if not classes or type(classes.CustomStart) ~= "number" or not C_Player
        or type(C_Player.IsCustomClass) ~= "function" or not UnitClass then return false end
    local _, token = UnitClass("player")
    local id = token and classes[token]
    if type(id) ~= "number" or id < classes.CustomStart or token == "HERO" then return false end
    local read, custom = pcall(C_Player.IsCustomClass)
    return read and custom == true
end

-- True when the current Companion observation agrees with the requested Wrath window state.
function Offhand.API.IsWrathWindowObserved(spanned)
    local layout, viewport = _G.OffhandCompanionTopology, Offhand.Viewport
    if not layout or not viewport then return false end
    if spanned then return viewport.observedWrathTopology == layout end
    return viewport.observedWrathRestore == layout
end

function Offhand.API.IsForeverClient()
    return Offhand.isForever == true
end

-- Blizzard owns keyboard input (cinematic, movie or lost player control).
function Offhand.API.IsInputReserved()
    return Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved() or false
end

function Offhand.API.IsGamepadUIEnabled()
    return type(Offhand.IsGamepadUIEnabled) == "function" and Offhand:IsGamepadUIEnabled() or false
end

-- An external controller addon owns the controller HUD (an owner of the
-- "hud.controller" role is present), the same test core's controller sites use.
function Offhand.API.IsControllerOwned()
    return Bridges:HasRole("hud.controller")
end

function Offhand.API.IsNativeGamepadInterface()
    local compatibility = Offhand.MainhandCompatibility
    return compatibility and type(compatibility.IsNativeGamepadInterface) == "function"
        and compatibility.IsNativeGamepadInterface() and true or false
end

-- True while Offhand is switching between a single window and a span.
function Offhand.API.IsGeometryTransitionActive()
    return Offhand._displayGeometryTransitionActive and true or false
end

function Offhand.API.IsLoggingOut()
    return Offhand._loggingOut and true or false
end

-- Offhand's own chat line, with its prefix and safe formatting.
function Offhand.API.Print(fmt, ...)
    if type(Offhand.Print) == "function" then Offhand:Print(fmt, ...) end
end

-- Offhand's localized text for key (the locale table's own fallback applies).
function Offhand.API.GetText(key)
    local L = Offhand.L
    if type(L) == "table" then return L[key] end
end

-- Shows one of Offhand's own popups: ShowPopup(popupKey, textArg1, textArg2, data).
function Offhand.API.ShowPopup(...)
    if type(Offhand.ShowPopup) == "function" then return Offhand:ShowPopup(...) end
end

-- Offhand's full layout pass; preserveScale keeps the player's UI scale.
-- True when the request reached the layout code.
function Offhand.API.RequestFullLayout(preserveScale)
    if type(Offhand.ApplyFullLayout) ~= "function" then return false end
    Offhand:ApplyFullLayout(preserveScale)
    return true
end

-- Re-applies workspace close and map maximize button hiding now.
function Offhand.API.RefreshWorkspaceChrome()
    local chrome = Offhand.WorkspaceChrome
    if not chrome or type(chrome.Refresh) ~= "function" then return false end
    chrome:Refresh()
    return true
end

-- Adds a named addon window to the workspace close button handling.
function Offhand.API.RegisterDynamicChromeFrame(name)
    local chrome = Offhand.WorkspaceChrome
    if not chrome or type(chrome.RegisterDynamicFrame) ~= "function" then return false end
    chrome:RegisterDynamicFrame(name)
    return true
end

-- The addon that owns world map geometry, or nil when Offhand does.
function Offhand.API.GetExternalMapOwner()
    local compatibility = Offhand.CanvasCompatibility
    if compatibility and type(compatibility.GetWorldMapExternalOwner) == "function" then
        return compatibility.GetWorldMapExternalOwner()
    end
end

function Offhand.API.IsHUDSetupOpen()
    return (Offhand.Onboarding and Offhand.Onboarding.IsOpen and Offhand.Onboarding:IsOpen())
        or (Offhand.Wizard and Offhand.Wizard.IsOpen and Offhand.Wizard:IsOpen()) or false
end

-- The reload function to call from a live click, or nil where a reload must
-- be done by hand (Forever controller UI, or no reload API).
function Offhand.API.GetReloadFunction()
    if type(Offhand.GetReloadUIFunction) == "function" then return Offhand:GetReloadUIFunction() end
end

-- Offhand's UI control factory (UI/Controls.lua), or nil before it loads.
function Offhand.API.GetControls()
    return Offhand.UIControls
end

-- The geometry signature Offhand stores for a game rectangle, or nil before
-- the geometry module loads.
function Offhand.API.GetGeometrySignature(rect)
    local geometry = Offhand.MainhandGeometry
    if not geometry or type(geometry.Signature) ~= "function" then return nil end
    return geometry.Signature(rect)
end

-- Offhand's own text for a Mainhand layout failure reason, or nil before the
-- options load.
function Offhand.API.GetLayoutFailureText(reason)
    local options = Offhand.Options
    if not options or type(options.GetMainhandLayoutFailureText) ~= "function" then return nil end
    return options:GetMainhandLayoutFailureText(reason)
end

-- An independent window resizer may own the scale even while another addon
-- places the window.
function Offhand.API.GetMapScaleOwner()
    return Bridges:FirstRoleOwner("map.scaleOwner")
end

-- A passive window restore must also yield to movers which coexist with the
-- selected map provider and may still be applying their own saved point.
function Offhand.API.HasOtherMapPositionOwner(owner)
    return Bridges:HasRole("map.owner", function(entry) return entry.name ~= owner and entry.positionsMap end)
end

-- External map owners refit on monitor transfer by default ("AUTO") or when
-- enabled for the active owner; choosing a fixed percentage sets false.
function Offhand.API.AutoFitsMapOnTransfer(owner)
    local db = Offhand.db
    return type(owner) == "string" and db ~= nil and db.enabled == true
        and (db.externalMapAutoFitOwner == owner or db.externalMapAutoFitOwner == "AUTO")
        and Offhand.API.GetExternalMapOwner() == owner and not Offhand.API.GetMapScaleOwner()
end

-- The current viewport metrics (game rectangle, workspace and spanned state
-- in UIParent units), whether or not Offhand is enabled, or nil before the
-- viewport loads.
function Offhand.API.GetViewportMetrics()
    local viewport = Offhand.Viewport
    return viewport and viewport:GetMetrics() or nil
end

-- Read the span's intended root scale without applying it.
function Offhand.API.GetTargetHUDScale(metrics)
    local viewport = Offhand.Viewport
    if viewport and viewport.GetTargetHUDScale then return viewport:GetTargetHUDScale(metrics) end
end

-- The workspace region metrics resolve to (x, y, width, height in UIParent
-- units), or nil without workspace regions.
function Offhand.API.GetWorkspaceRegion(metrics)
    local regions = Offhand.WorkspaceRegions
    return regions and regions:Get(metrics) or nil
end

-- The player's Escape persistence preference for workspace panels on its
-- own, as the map follow reads it: false only when they chose to close them.
function Offhand.API.KeepsWorkspacePanelsOpen()
    local db = Offhand.db
    return not (type(db) == "table" and db.persistentWorkspacePanels == false)
end

-- Viewport metrics while Offhand is enabled and spanned, else nil; the same
-- table addon options windows are fitted with.
function Offhand.API.GetOptionsMetrics()
    local viewport = Offhand.Viewport
    local metrics = Offhand.db and Offhand.db.enabled and viewport and viewport:GetMetrics()
    return metrics and metrics.isSpanned and metrics or nil
end

-- A provider wizard can select the very preset from which we projected
-- Mainhand. Only undo that exact switch, synchronously within that apply.
local function WizardMainhand()
    local record = OffhandCharDB and OffhandCharDB.mainhandLayout
    local manager, main, hud = _G.EditModeManagerFrame, Offhand.Mainhand, Offhand.HUD
    if not Offhand.isForever or not Offhand.API.GetOptionsMetrics()
        or Offhand.API.IsGeometryTransitionActive() or Offhand.API.IsLoggingOut()
        or Offhand.API.IsNativeGamepadInterface() or Offhand.API.IsControllerOwned()
        or not InCombatLockdown or InCombatLockdown() or (UnitAffectingCombat and UnitAffectingCombat("player"))
        or not manager or not manager.IsShown or not manager.HasActiveChanges
        or manager:IsShown() or manager:HasActiveChanges()
        or not main or not main.GetGeometrySignature or not hud or not hud.GetForeverEditModeLayoutStatus
        or type(record) ~= "table" or record.controllerLayout or record.activationPending
        or not record.sourcePreset or record.sourceID ~= 1 or not record.modernProjection
        or not record.ownerGUID or record.ownerGUID ~= UnitGUID("player")
        or not record.geometrySignature or record.geometrySignature ~= main:GetGeometrySignature() then return end
    local status = hud:GetForeverEditModeLayoutStatus()
    if status.recoveryPending or not status.preferredAvailable
        or status.preferredID ~= record.generatedID or status.preferredName ~= record.generatedName then return end
    return record, status.activeID
end

function Offhand.API.CaptureWizardMainhand()
    local record, active = WizardMainhand()
    if not record or active ~= record.generatedID or not C_EditMode or not C_EditMode.SetActiveLayout then return end
    local id, name, signature = active, record.generatedName, record.geometrySignature
    local consumed = false
    return function()
        if consumed then return false end
        consumed = true
        local current, now = WizardMainhand()
        if current ~= record or now ~= record.sourceID or record.generatedID ~= id
            or record.generatedName ~= name or record.geometrySignature ~= signature then return false end
        return pcall(C_EditMode.SetActiveLayout, id)
            and Offhand.HUD:GetForeverEditModeLayoutStatus().activeID == id
    end
end

-- The addon options window fitting helpers of Core/PopupBounds.lua (read
-- only), or nil before it loads: CanLayoutAddonOptions(frame),
-- ReadWindowPoint(frame), SetWindowPoint(frame, point, owner), OwnsOptionsPoint(frame,
-- state), FitAddonOptions(frame, state, metrics, owner), GetOptionsBounds(frame,
-- metrics), FrameBounds(frame), Fits(left, right, top, bottom, minLeft,
-- maxRight, maxTop, minBottom) and PublicNumber(value).
function Offhand.API.GetOptionsWindowHelpers()
    local bounds = Offhand.PopupBounds
    return bounds and bounds.optionsWindowHelpers or nil
end

-- Private shared namespace for multi-file built-in bridges hosted inside
-- Offhand's own addon folder so they do not pollute Offhand's root table.
function Offhand.API.GetBridgeNamespace(id)
    if type(id) ~= "string" or id == "" then return {} end
    if not namespaces[id] then namespaces[id] = {} end
    return namespaces[id]
end

if resilience then
    Offhand.API.GetBridgeNamespace("Shared").ApplyAnchor = function(id, ...)
        return resilience:ApplyDefault(id or "Shared", ...)
    end
end

-- Account-wide persistent storage for built-in bridges under OffhandDB.bridges,
-- avoiding separate SavedVariables files.
function Offhand.API.GetBridgeStorage(id)
    if type(id) ~= "string" or id == "" then return {} end
    local account = _G.OffhandDB
    if type(account) == "table" then
        if type(account.bridges) ~= "table" then account.bridges = {} end
        if type(account.bridges[id]) ~= "table" then
            account.bridges[id] = fallbackStorage[id] or {}
        end
        fallbackStorage[id] = account.bridges[id]
        return account.bridges[id]
    end
    if not fallbackStorage[id] then fallbackStorage[id] = {} end
    return fallbackStorage[id]
end

function Offhand.API.FlushBridgeStorage()
    local persistence = Offhand.ForeverPersistence
    if persistence and type(persistence.SaveProfileSnapshot) == "function" then
        pcall(persistence.SaveProfileSnapshot, persistence, true)
    end
end

-- The game rectangle as it is now, in UIParent units from its bottom-left
-- corner: left, bottom, right, top, width, height, screenWidth, screenHeight,
-- isSpanned. The whole screen when Offhand is off or WoW is not spanned.
-- Unlike GetMainhandRect this is never a cached value.
function Offhand.API.GetGameRect()
    local geometry = Offhand.MainhandGeometry
    if geometry and geometry.GetCurrentRect then
        local ok, rect = pcall(geometry.GetCurrentRect)
        if ok and type(rect) == "table" then return rect end
    end
    local width = UIParent and UIParent.GetWidth and UIParent:GetWidth() or 0
    local height = UIParent and UIParent.GetHeight and UIParent:GetHeight() or 0
    return {
        left = 0, bottom = 0, right = width, top = height,
        width = width, height = height,
        screenWidth = width, screenHeight = height,
        isSpanned = false,
    }
end

-- Translate a UIParent anchor onto Mainhand. A saved placement already
-- wholly on Mainhand keeps its offsets. Its bounds are UIParent units from
-- bottom-left; omit them for a stock anchor.
function Offhand.API.GetGameAnchorDelta(point, savedBounds)
    local rect = Offhand.API.GetGameRect()
    if not rect.isSpanned or type(point) ~= "string"
        or type(rect.left) ~= "number" or type(rect.right) ~= "number" or rect.right <= rect.left
        or type(rect.bottom) ~= "number" or type(rect.top) ~= "number" or rect.top <= rect.bottom then return 0, 0 end
    if type(savedBounds) == "table" then
        local left, bottom, width, height = savedBounds.left, savedBounds.bottom, savedBounds.width, savedBounds.height
        if type(left) == "number" and type(bottom) == "number"
            and type(width) == "number" and width > 0 and type(height) == "number" and height > 0
            and left >= rect.left and left + width <= rect.right
            and bottom >= rect.bottom and bottom + height <= rect.top then return 0, 0 end
    end
    local sw = type(rect.screenWidth) == "number" and rect.screenWidth or UIParent:GetWidth()
    local sh = type(rect.screenHeight) == "number" and rect.screenHeight or UIParent:GetHeight()
    local dx, dy
    if point:find("LEFT", 1, true) then dx = rect.left
    elseif point:find("RIGHT", 1, true) then dx = rect.right - sw
    else dx = (rect.left + rect.right - sw) / 2 end
    if point:find("BOTTOM", 1, true) then dy = rect.bottom
    elseif point:find("TOP", 1, true) then dy = rect.top - sh
    else dy = (rect.bottom + rect.top - sh) / 2 end
    return math.floor(dx * 10 + 0.5) / 10, math.floor(dy * 10 + 0.5) / 10
end

-- True when (x, y) in UIParent units from bottom-left lands inside Mainhand
-- or any active Offhand workspace region (false inside L/T-shaped dead voids).
function Offhand.API.IsPointVisible(x, y)
    if type(x) ~= "number" or type(y) ~= "number"
        or x ~= x or y ~= y or math.abs(x) == math.huge or math.abs(y) == math.huge then
        return false
    end
    local rect = Offhand.API.GetGameRect()
    if x >= rect.left and x <= rect.right and y >= rect.bottom and y <= rect.top then
        return true
    end
    local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
    if type(metrics) ~= "table" or not metrics.isSpanned then return false end
    if type(metrics.workspaceRegions) == "table" then
        for _, r in ipairs(metrics.workspaceRegions) do
            if type(r) == "table" and type(r.x) == "number" and type(r.y) == "number"
                and type(r.width) == "number" and type(r.height) == "number"
                and x >= r.x and x <= r.x + r.width and y >= r.y and y <= r.y + r.height then
                return true
            end
        end
        return false
    end
    return type(metrics.workspaceLeft) == "number" and type(metrics.workspaceRight) == "number"
        and type(metrics.workspaceBottom) == "number" and type(metrics.workspaceTop) == "number"
        and x >= metrics.workspaceLeft and x <= metrics.workspaceRight
        and y >= metrics.workspaceBottom and y <= metrics.workspaceTop
end

-- Whether Offhand is placing the compact world map itself right now: it is
-- enabled and spanned, may manage panels, has a saved map position, and no
-- other map addon owns the geometry. A bridge for an addon with its own map
-- mover stands that mover aside while this is true.
function Offhand.API.OwnsWorldMapPlacement()
    local db, map = Offhand.db, _G.WorldMapFrame
    if not db or not db.enabled or not map or type(map.GetScale) ~= "function"
        or (map.IsForbidden and map:IsForbidden()) then return false end
    if map.IsMaximized and map:IsMaximized() then return false end
    local canvas = Offhand.Canvas
    if not canvas or not canvas.CanManagePanelsFromAddon
        or not canvas.CanManagePanelsFromAddon() then return false end
    local compatibility = Offhand.CanvasCompatibility
    if compatibility and compatibility.GetWorldMapExternalOwner() then return false end
    local persistence = Offhand.CanvasPersistence
    if not persistence or not (persistence.IsPosition(db.savedWorkspacePositions
        and db.savedWorkspacePositions.WorldMapFrame)
        or persistence.IsPosition(db.savedMainPositions and db.savedMainPositions.WorldMapFrame)) then
        return false
    end
    local metrics = Offhand.Viewport and Offhand.Viewport:GetMetrics()
    if not metrics or not metrics.isSpanned then return false end
    return true
end

-- True when Offhand is enabled and its popup and alert redirection is on. A
-- bridge that re-anchors a vendor's alerts releases them when this is false.
function Offhand.API.IsPopupRedirectEnabled()
    local db = Offhand.db
    return type(db) == "table" and db.enabled and db.seamRedirect and true or false
end

-- Mainhand's share of the physical window height (game pixel height over
-- physical height) while WoW is spanned, else 1. A bridge multiplies a
-- vendor's native frame scale by it to keep the frame's on-screen size.
function Offhand.API.GetMainhandPixelHeightRatio()
    local viewport = Offhand.Viewport
    if not viewport or not viewport.GetMetrics then return 1 end
    local ok, metrics = pcall(viewport.GetMetrics, viewport)
    if not ok or not metrics or metrics.isSpanned ~= true then return 1 end
    local canvasHeight = tonumber(metrics.physicalHeight)
    local gameHeight = tonumber(metrics.gamePixelHeight)
    if not canvasHeight or canvasHeight <= 0 or not gameHeight or gameHeight <= 0 then
        return 1
    end
    return gameHeight / canvasHeight
end

-- Queue a tooltip-like frame for Offhand's popup bounds pass, which fits it
-- inside the game rectangle on the next frame while popup redirection is on.
-- An optional callback returns a visible attached frame to include in the fit.
-- fitScale(frame, maxLocalScale) may resize the root and return true to remeasure.
-- With spillOnly the frame moves only when the pointer is on the game monitor
-- and the frame crosses an edge of the game rectangle. True when it was queued.
function Offhand.API.QueuePopupBounds(frame, getAttachedFrame, fitScale, spillOnly)
    local bounds = Offhand.PopupBounds
    if not frame or not bounds or type(bounds.Queue) ~= "function" then return false end
    return pcall(bounds.Queue, bounds, frame, getAttachedFrame, fitScale, spillOnly) == true
end

-- Where Offhand puts group loot roll pop-ups: the centre of a slot of the
-- given height, in UIParent units from its bottom-left corner. The player's
-- own Group Loot Rolls position if one was saved, else the middle of the game
-- rectangle, 190 HUD units up. Nil when the game rectangle is the whole screen.
function Offhand.API.GetGroupLootSpot(height)
    local rect = Offhand.API.GetGameRect()
    if rect.left <= 0 and rect.right >= rect.screenWidth
        and rect.bottom <= 0 and rect.top >= rect.screenHeight then return nil end
    local db = type(Offhand.db) == "table" and Offhand.db or nil
    local position = db and db.groupLootPosition
    local x = type(position) == "table" and tonumber(position.x) or nil
    local y = type(position) == "table" and tonumber(position.y) or nil
    if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
        return rect.left + (rect.right - rect.left) * x, rect.bottom + (rect.top - rect.bottom) * y
    end
    local hud = 1
    if db and Offhand.Viewport and Offhand.Viewport.GetMetrics then
        local ok, metrics = pcall(Offhand.Viewport.GetMetrics, Offhand.Viewport)
        if ok and type(metrics) == "table" and type(metrics.hudScale) == "number"
            and metrics.hudScale > 0 then hud = metrics.hudScale end
    end
    return (rect.left + rect.right) / 2,
        rect.bottom + 190 * hud + (type(height) == "number" and height or 100) / 2
end

-- Active Offhand workspace monitor rectangles in UIParent units from
-- bottom-left. Empty when Offhand is disabled or the client is not spanned.
local function WorkspaceRects(metrics)
    local rects = {}
    if not Offhand.db or not Offhand.db.enabled then return rects end
    if type(metrics) ~= "table" or not metrics.isSpanned then return rects end
    if type(metrics.workspaceRegions) == "table" and #metrics.workspaceRegions > 0 then
        for _, r in ipairs(metrics.workspaceRegions) do
            if type(r) == "table" and type(r.x) == "number" and type(r.y) == "number"
                and type(r.width) == "number" and type(r.height) == "number"
                and r.width > 0 and r.height > 0 then
                rects[#rects + 1] = {
                    id = r.id,
                    isPrimary = r.id == metrics.primaryWorkspaceRegion,
                    left = r.x, bottom = r.y,
                    right = r.x + r.width, top = r.y + r.height,
                    width = r.width, height = r.height,
                }
            end
        end
        return rects
    end
    if type(metrics.workspaceLeft) == "number" and type(metrics.workspaceRight) == "number"
        and type(metrics.workspaceBottom) == "number" and type(metrics.workspaceTop) == "number"
        and metrics.workspaceRight > metrics.workspaceLeft and metrics.workspaceTop > metrics.workspaceBottom then
        rects[1] = {
            id = "WORKSPACE",
            isPrimary = true,
            left = metrics.workspaceLeft, bottom = metrics.workspaceBottom,
            right = metrics.workspaceRight, top = metrics.workspaceTop,
            width = metrics.workspaceRight - metrics.workspaceLeft,
            height = metrics.workspaceTop - metrics.workspaceBottom,
        }
    end
    return rects
end

function Offhand.API.GetWorkspaceRects()
    if not Offhand.db or not Offhand.db.enabled then return {} end
    return WorkspaceRects(Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics())
end

local workspaceCallbacks = {}
local lastWorkspaceRects
local workspaceRevision = 0

local function SameWorkspaces(a, b)
    if not a or #a ~= #b then return false end
    for index, rect in ipairs(a) do
        local other = b[index]
        if rect.id ~= other.id or rect.isPrimary ~= other.isPrimary
            or rect.left ~= other.left or rect.bottom ~= other.bottom
            or rect.right ~= other.right or rect.top ~= other.top then return false end
    end
    return true
end

function Bridges:WorkspaceGeometryChanged(metrics)
    return not SameWorkspaces(lastWorkspaceRects, WorkspaceRects(metrics))
end

function Bridges:UpdateWorkspaceGeometry(metrics, reason)
    local rects = WorkspaceRects(metrics)
    if SameWorkspaces(lastWorkspaceRects, rects) then return end
    lastWorkspaceRects = rects
    workspaceRevision = workspaceRevision + 1
    local revision = workspaceRevision
    for owner, callback in pairs(workspaceCallbacks) do
        if workspaceRevision ~= revision then break end
        local copy = {}
        for index, rect in ipairs(rects) do copy[index] = Offhand.MainhandGeometry.CopyRect(rect) end
        local ok, keep = pcall(callback, copy, reason or "update", revision)
        if (not ok or keep == false) and workspaceCallbacks[owner] == callback then workspaceCallbacks[owner] = nil end
    end
end

function Offhand.API.GetWorkspaceGeometryRevision()
    return workspaceRevision
end

function Offhand.API.RegisterWorkspaceGeometryCallback(owner, callback)
    if owner == nil or type(callback) ~= "function" then return false end
    workspaceCallbacks[owner] = callback
    return true
end

function Offhand.API.UnregisterWorkspaceGeometryCallback(owner)
    workspaceCallbacks[owner] = nil
end

-- True when a frame rule the bridges declared (data.frameRules, "preservePopup"
-- and so on) matches this frame: a bridge that moves windows by a general rule
-- asks before it moves one another bridge said to leave alone.
function Offhand.API.MatchesFrameRule(rule, frame)
    if type(rule) ~= "string" or type(frame) ~= "table" then return false end
    local name
    if type(frame.GetName) == "function" then
        local ok, got = pcall(frame.GetName, frame)
        name = ok and type(got) == "string" and got or nil
    end
    local ok, matched = pcall(Bridges.MatchFrame, Bridges, rule, frame, name)
    return ok and matched == true
end

-- True when frame's current center sits on an active Offhand workspace monitor.
function Offhand.API.IsFrameOnWorkspace(frame)
    if not frame or type(frame) ~= "table" then return false end
    if Offhand.Canvas and type(Offhand.Canvas.IsFrameOnWorkspace) == "function" then
        local ok, onWorkspace = pcall(Offhand.Canvas.IsFrameOnWorkspace, frame)
        if ok then return onWorkspace == true end
    end
    local rects = Offhand.API.GetWorkspaceRects()
    if #rects == 0 then return false end
    local ok, cx, cy = pcall(function()
        if frame.IsForbidden and frame:IsForbidden() then return nil end
        local left, bottom = frame.GetLeft and frame:GetLeft(), frame.GetBottom and frame:GetBottom()
        local w, h = frame.GetWidth and frame:GetWidth(), frame.GetHeight and frame:GetHeight()
        if type(left) ~= "number" or type(bottom) ~= "number" or type(w) ~= "number" or type(h) ~= "number" then
            return nil
        end
        local fs = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or 1
        local ps = (UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
        if fs <= 0 or ps <= 0 then return nil end
        local k = fs / ps
        return (left + w / 2) * k, (bottom + h / 2) * k
    end)
    if not ok or type(cx) ~= "number" or type(cy) ~= "number" then return false end
    for _, r in ipairs(rects) do
        if cx >= r.left and cx <= r.right and cy >= r.bottom and cy <= r.top then return true end
    end
    return false
end

-- True when Offhand is configured to keep Offhand workspace panels open on Escape.
function Offhand.API.IsEscapeProtectionEnabled()
    local db = Offhand.db
    return type(db) == "table" and db.enabled == true
        and db.persistentWorkspacePanels ~= false
end

-- True when Offhand is configured to keep and restore Offhand workspace panels
-- across Escape and UI reloads.
function Offhand.API.IsWorkspacePersistenceEnabled()
    local db = Offhand.db
    return type(db) == "table" and db.enabled == true
        and db.persistentWorkspacePanels ~= false
        and db.restoreWorkspaceOnReload ~= false
end

-- Notify Offhand after a bridged addon's drag bar moves a standard Blizzard
-- panel so Offhand records workspace/Mainhand ownership and reload open state.
function Offhand.API.NotifyExternalPanelMoved(frame)
    local canvas = Offhand.Canvas
    if not canvas or type(canvas.RecordExternalPanelDrag) ~= "function" then return false end
    local ok, recorded = pcall(canvas.RecordExternalPanelDrag, canvas, frame)
    return ok and recorded == true
end

-- Clear Offhand's workspace ownership for a standard Blizzard panel when a
-- bridged addon resets that panel back to Blizzard's default anchor.
function Offhand.API.ForgetExternalWorkspacePanel(name)
    local canvas = Offhand.Canvas
    if not canvas or type(canvas.ForgetExternalWorkspacePanel) ~= "function" then return false end
    local ok, cleared = pcall(canvas.ForgetExternalWorkspacePanel, canvas, name)
    return ok and cleared == true
end
