-- DefaultUI++ v0.8.2 (Forever). OptionsAPI exposes module snapshots and
-- Move Frames events. The suite keeps its layouts, presets and linked anchors.
local _, Offhand = ...
local API = Offhand.API
if not API or API.BRIDGE_CONTRACT ~= 1 or not API.IsForeverClient() then return end

local options, moving
local pending, queued, settling
local function RefreshPreset()
    if InCombatLockdown() then pending = true; return end
    local provider = API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
    pending = provider and provider.RefreshPreset and not provider:RefreshPreset(moving)
end
local function Schedule()
    pending = true
    if queued or not C_Timer or not C_Timer.After or InCombatLockdown() then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        RefreshPreset()
    end)
end
-- The grid and band can finish their own deferred placement after
-- LAYOUT_CHANGED. Coalesce rapid previews and check the latest solve once.
local function PresetChanged()
    Schedule()
    if not C_Timer or not C_Timer.After or InCombatLockdown() then return end
    if settling then settling:Cancel() end
    if C_Timer.NewTimer then
        settling = C_Timer.NewTimer(.2, function()
            settling = nil
            RefreshPreset()
        end)
    end
end
local running = {}
local function StateChanged(key, state)
    -- A pending profile switch can mean either enabling or disabling at
    -- reload. Keep the last observed running state until it resolves.
    if state ~= "pendingReload" then running[key] = state == "enabled" end
end

local function Connect()
    local suite = _G.DefaultUIPlusPlus
    if type(suite) ~= "table" or type(suite.OptionsAPI) ~= "function" then return end
    if options then return options end
    local api = suite:OptionsAPI()
    if not api or type(api.Modules) ~= "function" or type(api.On) ~= "function" then return end
    local modules = api:Modules()
    if type(modules) ~= "table" then return end
    for _, row in ipairs(modules) do StateChanged(row.key, row.state) end
    api:On("MODULE_STATE_CHANGED", StateChanged)
    api:On("MOVER_TOGGLED", function(active) moving = active == true; Schedule() end)
    api:On("LAYOUT_CHANGED", PresetChanged)
    api:On("LAYOUT_STORED", Schedule)
    api:On("PROFILE_CHANGED", Schedule)
    options = api
    Schedule()
    return api
end

local editor = {name = "DefaultUI++"}
function editor.Available()
    local api = Connect()
    return api and type(api.OpenMover) == "function" and type(api.CanOpenMover) == "function"
        and api:CanOpenMover()
end
function editor.Open()
    if not editor.Available() or (options.Trying and options:Trying())
        or (options.Unsaved and options:Unsaved()) then return false end
    return options:OpenMover()
end
function editor.IsActive()
    return moving == true
end

-- DPP 0.8.5 computes mover hit boxes from its saved placements and the
-- full UIParent. Moving only the artwork would detach it from those boxes.
-- Use the measured Fit preview wherever profile review is supported.
local function AlignmentActions()
    local provider = API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
    if not provider or not provider:IsAvailable() then return API.HUDEditorActions(editor) end
    local label = string.format(API.GetText("HUD_EDITOR_OPEN"), editor.name)
    local help = API.GetText("HUD_PROFILE_HELP")
    return {{id = editor.name, title = label, primaryLabel = label, status = help,
        primaryTooltip = help, preview = provider,
        onPrimary = function() provider:PreviewFromCommand() end}}
end

local ownership = {}
local function Module(key, folder, roles, report)
    local detect = {global = "DefaultUIPlusPlus", active = function()
        return Connect() and running[key] == true
    end}
    local name = "DefaultUIPlusPlus_" .. folder
    ownership[#ownership + 1] = {role = "hud.layoutSignature", name = name,
        -- Permit review of an active character layout when this suite
        -- takes over. Limit the match to each registered module name.
        suitePattern = "^" .. name .. "$", order = 150 + #ownership, detect = detect, statusOwner = key == "statusbars"}
    for _, role in ipairs(roles) do
        ownership[#ownership + 1] = {role = "hud." .. role, name = name, order = 150, detect = detect}
    end
    if report then
        ownership[#ownership + 1] = {role = "report." .. report, name = name, order = 150, detect = detect}
    end
end
Module("actionbars", "ActionBars", {"actionBars"}, "actionBars")
Module("statusbars", "StatusBars", {"statusBars"})
Module("unitframes", "UnitFrames", {"unitFrames"}, "unitFrames")
Module("groupframes", "GroupFrames", {"groupFrames", "partyFrames"})
Module("minimap", "Minimap", {"minimap"}, "minimap")
Module("chat", "Chat", {"chat"})
Module("windows", "Windows", {"objectiveTracker"})

API.RegisterBridge("DefaultUIPlusPlus", {
    contract = 1,
    data = {
        ownership = ownership,
        catalogs = {DefaultUIPlusPlus = {
            suitePrefix = "defaultuiplusplus", hud = {position = "addon", close = "native"},
        }},
    },
    Refresh = function(_, reason)
        if not options then Connect() end
        if options and (pending or reason == "geometry" or reason == "layout") then Schedule() end
    end,
    IsEditModeActive = editor.IsActive,
    GetHUDLayoutActions = AlignmentActions,
    slashCommands = {dpp = function(arg)
        local provider = API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
        if provider and ((arg or ""):match("^%s*preview%s*$") or provider:IsAvailable()) then
            provider:PreviewFromCommand()
        else
            API.OpenHUDEditor(editor)
        end
    end},
})
