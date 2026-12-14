-- DefaultUI++ v0.8.2 (Forever). OptionsAPI exposes module snapshots and
-- Move Frames events. The suite keeps its layouts, presets and linked anchors.
local _, Offhand = ...
local API = Offhand.API
if not API or API.BRIDGE_CONTRACT ~= 1 or not API.IsForeverClient() then return end

local options, moving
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
    api:On("MOVER_TOGGLED", function(active) moving = active == true end)
    options = api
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
    Refresh = function() if not options then Connect() end end,
    IsEditModeActive = editor.IsActive,
    GetHUDLayoutActions = function() return API.HUDEditorActions(editor) end,
    slashCommands = {dpp = function(arg)
        local provider = API.GetBridgeNamespace("DefaultUIPlusPlus").Transfer
        if (arg or ""):match("^%s*preview%s*$") and provider then
            provider:PreviewFromCommand()
        else
            API.OpenHUDEditor(editor)
        end
    end},
})
