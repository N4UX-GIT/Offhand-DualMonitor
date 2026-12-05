-- Exercise the packaged addon's load order with a bridge generated from synthetic Mac test saves.
local bridge = assert(arg[1], "expected generated synthetic ForeverState.lua")
local config = assert(arg[2], "expected pinned addon Core/Config.lua")
local cvars, guid, interface = {}, nil, 16001
RegisterCVar = function(k, v) if cvars[k] == nil then cvars[k] = v end end
SetCVar = function(k, v) cvars[k] = tostring(v) end
GetCVar = function(k) return cvars[k] end
GetBuildInfo = function() return "1.60.1", "71139", "", interface end
UnitGUID = function() return guid end
UnitName = function() return "MacTester" end

local alpha, beta = "Player-TEST-ALPHA", "Player-TEST-BETA"
local function loadUI(firstGuid, loginGuid, diskRevision, diskMarker)
    local account = {foreverPersistenceRevision = diskRevision, profiles = {Default = {marker = diskMarker}}}
    local character = {activeProfile = "Default", marker = "disk-character"}
    OffhandDB, OffhandCharDB = account, character
    OffhandForeverStateBridgeVersion, OffhandForeverCharacterRecovery = nil, nil
    Offhand = {isForever = interface == 16001, foreverDiskSavedVariables = {account = account, character = character}}
    guid = firstGuid
    assert(loadfile(bridge))()
    guid = loginGuid
    assert(loadfile(config))("Offhand", Offhand)
    Offhand:InitializeConfig()
    return Offhand, character
end

for _, scenario in ipairs({
    {alpha, alpha, "alpha"}, {beta, beta, "beta"}, {false, beta, "beta"},
    {"Player-UNKNOWN", "Player-UNKNOWN", "disk-character"}, {false, false, "disk-character"}
}) do
    cvars = {}
    local app, disk = loadUI(scenario[1] or nil, scenario[2] or nil, 0, "old")
    assert(app.db.marker == "mac-account", "account snapshot was not loaded")
    assert(OffhandCharDB.marker == scenario[3], "character identity mismatch")
    if scenario[3] == "disk-character" then assert(OffhandCharDB == disk) end
    assert(OffhandForeverCharacterRecovery == nil and cvars.offhandForeverRecoveryVersion == OffhandForeverStateBridgeVersion)
end
cvars = {}
local app = loadUI(alpha, alpha, 42, "newer-disk")
assert(app.db.marker == "newer-disk" and OffhandCharDB.marker == "disk-character", "newer saved layout must win")
cvars = {}
app = loadUI(alpha, alpha, 0, "old")
app.db.enabled = false
app.ForeverPersistence:SaveProfileSnapshot(true)
app = loadUI(alpha, alpha, 0, "old")
assert(app.db.enabled == false, "consumed snapshot replaced a later session edit")
interface, cvars = 120000, {}
app = loadUI(alpha, alpha, 42, "retail")
assert(OffhandForeverStateBridgeVersion == nil and app.db.marker == "retail" and OffhandCharDB.marker == "disk-character")
print("PASS: generated Forever bridge with Beta 44 account and character recovery, late/unknown GUID, newer disk, reload and Retail")
