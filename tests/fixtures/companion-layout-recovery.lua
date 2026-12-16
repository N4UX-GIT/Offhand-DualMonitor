-- Execute the actual generated snapshot and the specified addon's reader in
-- a fresh environment for each login. No real SavedVariables are accessed.
local bridge, config, scenario = ...
local function login(name, mode, expected)
    local guid = "Player-" .. name
    local disk = {}
    if mode == "empty" then disk.layouts = {} end
    if mode == "existing" then disk.layouts = { guid = guid, marker = "disk" } end
    if mode == "character" then disk.character = { characterGUID = guid } end
    if mode == "stale" then disk.account = { foreverPersistenceRevision = 10, profiles = { Default = {} } } end
    local addon = { isForever = true, foreverDiskSavedVariables = disk }
    local env = setmetatable({ Offhand = addon, OffhandDB = disk.account, OffhandCharDB = disk.character,
        OffhandLayoutDB = disk.layouts }, { __index = _G })
    env._G = env
    local vars = {}
    function env.RegisterCVar(k, v) if vars[k] == nil then vars[k] = v end end
    function env.SetCVar(k, v) vars[k] = tostring(v) end
    function env.GetCVar(k)
        if mode == "consumed" and k == "offhandForeverRecoveryVersion" then return env.OffhandForeverStateBridgeVersion end
        return vars[k]
    end
    function env.GetBuildInfo() return "1.60.1", "71427", "", 16001 end
    local identified = mode ~= "unknown" and mode ~= "late"
    function env.UnitGUID() if identified then return guid end end
    function env.UnitName() return name end
    local function load(path)
        if setfenv then return setfenv(assert(loadfile(path)), env) end
        return assert(loadfile(path, "t", env))
    end
    load(bridge)()
    local recovery = env.OffhandForeverCharacterRecovery
    if mode == "late" then
        assert(recovery.layouts[guid].marker == name and env.OffhandLayoutDB == nil)
        -- Beta 51 can select the character later but only sees a library
        -- when the player's identity was available during snapshot load.
        identified = true
    end
    if mode == "consumed" then assert(recovery == nil) end
    if recovery then
        assert(recovery.schema == 1)
        for _, record in ipairs(recovery.characters) do
            assert(record.layouts == nil and record.library == nil)
        end
    end
    load(config)("Offhand", addon)
    addon:InitializeConfig()
    local library = env.OffhandLayoutDB
    if expected then
        assert(library and library.guid == guid and library.marker == name, name .. " missing library")
    else
        assert(library == disk.layouts, mode .. " replaced disk state for " .. name)
    end
    if mode == "late" then assert(env.OffhandCharDB.characterGUID == guid) end
    assert(env.OffhandForeverCharacterRecovery == nil)
end

local paired = scenario == "forward" or scenario == "reverse"
login("Moon", "fresh", paired)
login("Naux", "fresh", scenario ~= "duplicate")
if paired then
    for _, mode in ipairs({"empty", "existing", "character", "stale", "consumed", "unknown", "late"}) do
        login("Moon", mode, false)
    end
    login("Other", "fresh", false)
end
print("PASS: layout recovery " .. scenario)
