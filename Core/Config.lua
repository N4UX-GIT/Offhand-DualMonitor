--[[
    Offhand: Multi-Monitor Workspace Addon
    Core/Config.lua: SavedVariables management and defaults
--]]

local _, Offhand = ...
_G.Offhand = Offhand

local defaultSettings = {
    -- Keep the viewport inert until the user confirms placement and applies
    -- calibration. First-launch guidance is independent of this switch.
    enabled = false,
    layoutPreset = "PORTRAIT_LEFT_LANDSCAPE_RIGHT",
    primaryPosition = "RIGHT",      -- Mainhand is LEFT, RIGHT, TOP or BOTTOM. Offhand occupies the opposite side.
    primaryWidthMode = "AUTO",      -- "AUTO", "CUSTOM"
    customPrimaryWidth = 2560,      -- 16:9 width
    deckWidthRatio = 0.36,          -- 1440 / 4000; saved manual calibration takes precedence
    gameHeightRatio = 0.5625,       -- 1440 / 2560 for the default portrait/landscape canvas
    gameBottomPixels = 0,          -- Primary monitor bottom inset within the spanned client
    bezelGap = 0,                   -- Pixels gap between monitors
    theme = "CLASSIC",              -- "CLASSIC", "BLIZZARD_SLATE", "OBSIDIAN", "PITCH_BLACK"
    trimColor = "GOLD",             -- Trim palette key or "CUSTOM"
    customTrimColor = { r = 1.0, g = 0.82, b = 0.0 }, -- User-selected custom accent
    canvasColor = "CHARCOAL",       -- "CHARCOAL", "WARM_NIGHT", "PURE_BLACK", "DEEP_BLUE", "CUSTOM"
    customCanvasColor = { r = 0.12, g = 0.22, b = 0.35 }, -- User-selected custom workspace background
    canvasAlpha = 0.95,             -- Alpha of the secondary monitor background
    userMediaEnabled = false,       -- Optional Offhand_UserMedia background, explicitly enabled by the player
    userMediaFitMode = "PACKAGE",  -- "PACKAGE", "FILL", "FIT", or "STRETCH"
    workspaceMapScale = "AUTO",     -- Fits the workspace unless an explicit scale is selected
    mainMapScale = 1.0,             -- Map scale when placed on the main gaming monitor
    externalMapAutoFitOwner = "AUTO", -- Map provider Auto-Fit on transfer ("AUTO" by default, or false when fixed)
    showMinimapIcon = true,
    rawMouseInput = true,           -- Prevent hidden cursor exhaustion during camera look across shaped spans
    debugMode = false,
    forceDualOnSingle = false,      -- For testing
    autoRecoverEditModeControls = true, -- Rescue only unreachable, unprotected Edit Mode controls
    hudScale = 0.70,                -- Global UI size multiplier relative to the game viewport (default 70%)
    worldTextCompensation = true,   -- Correct engine-owned combat/XP text on mixed-height spans
    worldTextScale = 1.00,          -- Fine tuning applied after the automatic topology correction
    speechBubbleCompensation = true, -- Normalize enlarged bubbles on affected mixed-height spans
    speechBubbleScale = 1.00,       -- Fine tuning for outdoor bubbles and native party-dungeon text
    groupLootPosition = {},         -- Optional normalized Mainhand position for the first group-loot roll
    leaderToolsPosition = {},       -- Expanded drawer's top-left within the available Mainhand area
    groupLootStackDirection = "UP", -- Preserve Blizzard's upward stack unless the user selects downward
    antiShimmer = false,            -- Stabilize ground textures by disabling FSR edge sharpening and using bicubic resampling
    chatPosition = "GAME",          -- "GAME" (bottom-left of 3D curved monitor) or "DECK" (bottom bay of vertical monitor)
    dockChat = true,                -- Enable managed chat positioning

    -- Feature toggles
    seamRedirect = true,            -- Redirect popups and errors away from center bezel
    preventMapCloseOnMove = true,   -- Keep WorldMap open while running/walking
    independentWorkspacePanels = true, -- Panels placed on the secondary workspace stay open independently
    persistentWorkspacePanels = true,  -- Keep workspace panels and maps open when pressing Escape
    hideWorkspaceCloseButtons = false, -- Hide supported X buttons only while their windows are on the workspace
    hideWorkspaceMapMaximizeButton = false, -- Hide the windowed World Map enlarge button on the workspace
    showGamepadPanelDragHandles = true, -- Show addon-owned mouse movers for supported Forever Gamepad panels
    lockWorkspaceWindows = false, -- Keep selected supported workspace windows open until this is disabled
    lockedWorkspaceWindowTypes = { map = true, bags = true, character = true },
    workspaceRegionScales = {version=1,layouts={}}, -- Explicit choices only; upgrades stay at native size
    characterWorkspaceScale = 1.00, -- Multiplier relative to Blizzard's native CharacterFrame scale
    savedWorkspacePositions = {},   -- Persisted coordinates for frames placed on the secondary workspace
    savedMainPositions = {},        -- Persisted coordinates for movable frames on the main screen
    workspacePanelLoadAddons = {},  -- Learned Blizzard load-on-demand owner for persistent panels
}

-- New Forever profiles follow the native scale. A saved pre-54 percentage
-- was always fixed while spanned, including an untouched 70% default.
if Offhand.isForever then
    defaultSettings.hudScaleExplicit = false
    -- New and reset profiles deliberately start on automatic sizing.
    defaultSettings.reviewBeta54Scale = false
end

local function CopyDefaults(src, dst)
    if type(src) ~= "table" then return {} end
    if type(dst) ~= "table" then dst = {} end
    for k, v in pairs(src) do
        if type(v) == "table" then
            dst[k] = CopyDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

function Offhand:HasDefaultManualCalibration()
    local db = self.db
    if not db or db.enabled or db.manualLayoutSize then return false end
    for _, key in ipairs({"layoutPreset", "primaryPosition", "deckWidthRatio", "gameHeightRatio",
        "bezelGap", "gameBottomPixels", "gameLeftPixels", "aspectRatioMode", "primaryWidthMode"}) do
        if db[key] ~= nil and db[key] ~= defaultSettings[key] then return false end
    end
    return true
end

-- Profile settings that bridges declare (data.settings) join the defaults
-- under their stored key, so profiles keep holding them as before. Bridges
-- register at file load, before the configuration is initialized.
local function MergeBridgeDefaults()
    local bridges = Offhand.Bridges
    if not bridges or type(bridges.GetSettingDefaults) ~= "function" then return end
    for key, value in pairs(bridges:GetSettingDefaults()) do
        if defaultSettings[key] == nil then defaultSettings[key] = value end
    end
end

local FOREVER_EDIT_MODE_MIGRATION_VERSION = 1
local FOREVER_PROFESSIONS_MOVEMENT_MIGRATION_VERSION = 1

local function StageForeverEditModeMigration()
    if not Offhand.isForever or type(OffhandCharDB) ~= "table"
        or (tonumber(OffhandCharDB.foreverEditModeMigrationVersion) or 0)
            >= FOREVER_EDIT_MODE_MIGRATION_VERSION then return false end

    -- The former recovery transaction lived inside an account-wide settings
    -- profile even though Blizzard Edit Mode selection belongs to a character.
    -- Stage only the current profile's record for later API validation, then
    -- scrub every profile so another character cannot inherit stale IDs.
    local legacy = Offhand.db and Offhand.db.foreverEditModeRecovery
    if type(legacy) == "table" then
        OffhandCharDB.foreverEditModeLegacyRecovery = CopyDefaults(legacy, {})
    end
    for _, profile in pairs(OffhandDB.profiles or {}) do
        if type(profile) == "table" then profile.foreverEditModeRecovery = nil end
    end
    OffhandCharDB.foreverEditModeMigrationVersion = FOREVER_EDIT_MODE_MIGRATION_VERSION
    return true
end

local function CurrentClientBuildKey()
    if not GetBuildInfo then return nil end
    local ok, version, build, _, interfaceVersion = pcall(GetBuildInfo)
    if not ok then return nil end
    build = tostring(build or "")
    version = tostring(version or "")
    interfaceVersion = tostring(interfaceVersion or "")
    if build == "" and version == "" and interfaceVersion == "" then return nil end
    return version .. ":" .. build .. ":" .. interfaceVersion
end

local function EnsureCompatibilitySettings()
    if type(OffhandDB) ~= "table" then OffhandDB = {} end
    if type(OffhandDB.compatibility) ~= "table" then OffhandDB.compatibility = {} end
    return OffhandDB.compatibility
end

-- This compatibility policy is deliberately account-wide rather than
-- profile-scoped. It is a client-safety override, not part of a monitor layout,
-- and therefore must not change accidentally when profiles are copied.
function Offhand:IsExperimentalForeverProfessionsMovementEnabled()
    if not self.isForever or type(OffhandDB) ~= "table"
        or type(OffhandDB.compatibility) ~= "table" then return false end
    local compatibility = OffhandDB.compatibility
    local buildKey = CurrentClientBuildKey()
    return buildKey ~= nil and compatibility.foreverProfessionsMovement == true
end

function Offhand:SetExperimentalForeverProfessionsMovement(enabled)
    if not self.isForever then return false end
    local compatibility = EnsureCompatibilitySettings()
    if enabled == true then
        local buildKey = CurrentClientBuildKey()
        if not buildKey then return false end
        compatibility.foreverProfessionsMovement = true
        compatibility.foreverProfessionsMovementBuild = buildKey
        if self.Canvas and self.Canvas.EnableExperimentalForeverProfessionsMovement then
            self.Canvas:EnableExperimentalForeverProfessionsMovement()
        end
    else
        compatibility.foreverProfessionsMovement = false
        compatibility.foreverProfessionsMovementBuild = nil
        if self.Canvas and self.Canvas.DisableExperimentalForeverProfessionsMovement then
            self.Canvas:DisableExperimentalForeverProfessionsMovement()
        end
    end
    return self:IsExperimentalForeverProfessionsMovementEnabled()
end

local RawMouse = {}
Offhand.RawMouse = RawMouse

local function ReadRawMouse()
    local getter = GetCVar or (C_CVar and C_CVar.GetCVar)
    if not getter then return nil end
    local ok, value = pcall(getter, "rawMouseEnable")
    if not ok or value == nil then return nil end
    return tostring(value)
end

local function WriteRawMouse(value)
    local setter = SetCVar or (C_CVar and C_CVar.SetCVar)
    if not setter then return false end
    return pcall(setter, "rawMouseEnable", tostring(value))
end

local function ShouldManageRawMouse(metrics)
    local db = Offhand.db
    return db and db.enabled and db.rawMouseInput ~= false
        and metrics and metrics.isSpanned or false
end

function RawMouse:Restore()
    self.refreshGeneration = (self.refreshGeneration or 0) + 1
    local db = Offhand.db
    if not db or not db.rawMouseManaged then return end
    local original = db.originalRawMouseEnable
    if original ~= nil and ReadRawMouse() ~= tostring(original) then
        WriteRawMouse(original)
    end
    db.rawMouseManaged = nil
    db.originalRawMouseEnable = nil
end

function RawMouse:Update(metrics)
    local db = Offhand.db
    if not db then return end
    if not ShouldManageRawMouse(metrics) then
        self:Restore()
        return
    end

    local current = ReadRawMouse()
    if current == nil then return end
    if not db.rawMouseManaged then
        db.originalRawMouseEnable = current
        db.rawMouseManaged = true
    end
    if current ~= "1" then WriteRawMouse("1") end
end

-- Retail can retain rawMouseEnable=1 while its native raw-input registration
-- becomes stale after window or full-screen UI transitions. A real 0 -> 1
-- transition refreshes that backend. Split the writes across frames so the
-- client cannot coalesce them, and invalidate the pending enable if Offhand is
-- disabled or leaves its spanned topology in the meantime.
function RawMouse:Refresh(metrics)
    self:Update(metrics)
    if not ShouldManageRawMouse(metrics) then return false end

    self.refreshGeneration = (self.refreshGeneration or 0) + 1
    local generation = self.refreshGeneration
    WriteRawMouse("0")

    local function EnableAgain()
        if generation ~= RawMouse.refreshGeneration then return end
        local currentMetrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
            and Offhand.Viewport:GetMetrics() or metrics
        if ShouldManageRawMouse(currentMetrics) then
            WriteRawMouse("1")
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0, EnableAgain)
    else
        EnableAgain()
    end
    return true
end

-- Some Forever Beta transitions fail to reload normal SavedVariables. Custom
-- CVars survive relog/reload within the running client, so mirror movable frame
-- state there as a narrowly scoped, Forever-only session fallback. They do not
-- survive closing the executable; a cold launch must retain any SavedVariables
-- the client successfully loaded instead of replacing them with empty CVars.
-- Other clients never register, read, or write these CVars.
local ForeverPersistence = {}
Offhand.ForeverPersistence = ForeverPersistence

local FOREVER_INDEX_CVAR = "offhandForeverPositionIndex"
local FOREVER_POSITION_PREFIX = "offhandForeverPosition_"
local FOREVER_OPEN_PANELS_CVAR = "offhandForeverOpenPanels"
local FOREVER_RECOVERY_VERSION_CVAR = "offhandForeverRecoveryVersion"
local FOREVER_ONBOARDING_CVAR = "offhandForeverOnboarding"
local FOREVER_DISPLAY_FLAGS_CVAR = "offhandForeverDisplayFlags"
local FOREVER_PROFILE_MANIFEST_CVAR = "offhandForeverProfileManifest"
local FOREVER_PROFILE_CHUNK_PREFIX = "offhandForeverProfileChunk_"
local FOREVER_PROFILE_CHUNK_BYTES = 180
local FOREVER_PROFILE_MAX_BYTES = 128 * 1024
local FOREVER_PROFILE_MAX_CHUNKS = math.ceil(FOREVER_PROFILE_MAX_BYTES / FOREVER_PROFILE_CHUNK_BYTES)

local function RegisterPersistentCVar(name)
    local register = RegisterCVar or (C_CVar and C_CVar.RegisterCVar)
    if not register then return false end
    return pcall(register, name, "")
end

local function ReadPersistentCVar(name)
    local getter = GetCVar or (C_CVar and C_CVar.GetCVar)
    if not getter then return nil end
    local ok, value = pcall(getter, name)
    if not ok then return nil end
    return value
end

local function WritePersistentCVar(name, value)
    local setter = SetCVar or (C_CVar and C_CVar.SetCVar)
    if not setter then return false end
    RegisterPersistentCVar(name)
    value = value or ""
    if tostring(ReadPersistentCVar(name) or "") == tostring(value) then return true end
    return pcall(setter, name, value)
end

local SNAPSHOT_INVALID = {}
local SNAPSHOT_TRANSIENT_KEYS = {
    rawMouseManaged = true,
    originalRawMouseEnable = true,
    originalUiScale = true,
    originalUseUiScale = true,
    originalWorldTextScale = true,
    originalWorldTextScaleCVar = true,
    originalNameplateSize = true,
    originalFriendlyPlayerName = true,
    lastGeometryCheck = true,
}

local function SnapshotCopy(value, depth, budget, topLevel)
    local valueType = type(value)
    if valueType == "boolean" or valueType == "number" or valueType == "string" then
        if valueType == "string" and #value > 8192 then return SNAPSHOT_INVALID end
        return value
    end
    if valueType ~= "table" or depth > 12 then return SNAPSHOT_INVALID end
    if budget.tables[value] then return SNAPSHOT_INVALID end
    budget.tables[value] = true
    local copy = {}
    for key, child in pairs(value) do
        local keyType = type(key)
        if (keyType == "string" or keyType == "number")
            and not (topLevel and SNAPSHOT_TRANSIENT_KEYS[key]) then
            budget.entries = budget.entries + 1
            if budget.entries > 5000 then
                budget.tables[value] = nil
                return SNAPSHOT_INVALID
            end
            local childCopy = SnapshotCopy(child, depth + 1, budget, false)
            if childCopy ~= SNAPSHOT_INVALID then copy[key] = childCopy end
        end
    end
    budget.tables[value] = nil
    return copy
end

local function SnapshotAccountState(accountDB)
    local budget = { entries = 0, tables = {} }
    local copy = {}
    for key, value in pairs(accountDB) do
        if key == "profiles" and type(value) == "table" then
            local profiles = {}
            for profileName, profile in pairs(value) do
                if type(profileName) == "string" and type(profile) == "table" then
                    local profileCopy = SnapshotCopy(profile, 0, budget, true)
                    if profileCopy == SNAPSHOT_INVALID then return SNAPSHOT_INVALID end
                    profiles[profileName] = profileCopy
                end
            end
            copy.profiles = profiles
        else
            local childCopy = SnapshotCopy(value, 0, budget, false)
            if childCopy ~= SNAPSHOT_INVALID then copy[key] = childCopy end
        end
    end
    return copy
end

-- Forever's custom CVars are account-global, while OffhandCharDB is scoped to
-- one character. Tag complete snapshots with a stable character identity so a
-- newer /reload fallback written by one character cannot replace another
-- character's Edit Mode preferences. The account portion is still safe to
-- recover across characters.
local function CurrentCharacterSnapshotKey()
    local name, realm
    if UnitFullName then
        local ok, fullName, fullRealm = pcall(UnitFullName, "player")
        if ok then name, realm = fullName, fullRealm end
    end
    if (type(name) ~= "string" or name == "") and UnitName then
        local ok, unitName = pcall(UnitName, "player")
        if ok then name = unitName end
    end
    if (type(realm) ~= "string" or realm == "") and GetNormalizedRealmName then
        local ok, normalizedRealm = pcall(GetNormalizedRealmName)
        if ok then realm = normalizedRealm end
    end
    if type(name) ~= "string" or name == "" then return nil end
    name = string.lower(name)
    realm = type(realm) == "string" and string.lower(realm) or ""
    return realm ~= "" and (name .. "@" .. realm) or name
end

local function EncodeLengthValue(tag, value)
    value = tostring(value)
    return tag .. tostring(#value) .. ":" .. value
end

local function EncodeSnapshotValue(value)
    local valueType = type(value)
    if valueType == "boolean" then return value and "B1" or "B0" end
    if valueType == "number" then return EncodeLengthValue("N", value) end
    if valueType == "string" then return EncodeLengthValue("S", value) end
    if valueType ~= "table" then return nil end

    local keys = {}
    for key in pairs(value) do table.insert(keys, key) end
    table.sort(keys, function(a, b)
        local ta, tb = type(a), type(b)
        if ta ~= tb then return ta < tb end
        if ta == "number" then return a < b end
        return tostring(a) < tostring(b)
    end)
    local parts = { "T", tostring(#keys), ":" }
    for _, key in ipairs(keys) do
        local encodedKey = EncodeSnapshotValue(key)
        local encodedValue = EncodeSnapshotValue(value[key])
        if not encodedKey or not encodedValue then return nil end
        table.insert(parts, encodedKey)
        table.insert(parts, encodedValue)
    end
    return table.concat(parts)
end

local function ReadLength(encoded, index)
    local colon = encoded:find(":", index, true)
    if not colon then return nil end
    local length = tonumber(encoded:sub(index, colon - 1))
    if not length or length < 0 or length > FOREVER_PROFILE_MAX_BYTES then return nil end
    return length, colon + 1
end

local function DecodeSnapshotValue(encoded, index, depth, budget)
    if depth > 12 or index > #encoded then return nil end
    local tag = encoded:sub(index, index)
    if tag == "B" then
        local flag = encoded:sub(index + 1, index + 1)
        if flag ~= "0" and flag ~= "1" then return nil end
        return flag == "1", index + 2
    end
    if tag == "N" or tag == "S" then
        local length, startIndex = ReadLength(encoded, index + 1)
        if not length then return nil end
        local endIndex = startIndex + length - 1
        if endIndex > #encoded then return nil end
        local raw = encoded:sub(startIndex, endIndex)
        if tag == "N" then
            raw = tonumber(raw)
            if not raw then return nil end
        end
        return raw, endIndex + 1
    end
    if tag ~= "T" then return nil end
    local count, childIndex = ReadLength(encoded, index + 1)
    if not count or count > 5000 then return nil end
    local result = {}
    for _ = 1, count do
        budget.entries = budget.entries + 1
        if budget.entries > 5000 then return nil end
        local key, nextIndex = DecodeSnapshotValue(encoded, childIndex, depth + 1, budget)
        if key == nil then return nil end
        local child
        child, childIndex = DecodeSnapshotValue(encoded, nextIndex, depth + 1, budget)
        if child == nil then return nil end
        if type(key) ~= "string" and type(key) ~= "number" then return nil end
        result[key] = child
    end
    return result, childIndex
end

local function SnapshotChecksum(value)
    local a, b = 1, 0
    for index = 1, #value do
        a = (a + value:byte(index)) % 65521
        b = (b + a) % 65521
    end
    return tostring(a) .. "-" .. tostring(b)
end

function ForeverPersistence:SaveProfileSnapshot(incrementRevision)
    if not Offhand.isForever or not Offhand.db or type(OffhandDB) ~= "table" then return false end
    local revision = (tonumber(OffhandDB.foreverPersistenceRevision) or 0) + (incrementRevision and 1 or 0)
    -- The disk profile changed even if its bounded CVar backup cannot fit.
    if incrementRevision then OffhandDB.foreverPersistenceRevision = revision end
    if not self:IsAvailable() then return false end
    local account = SnapshotAccountState(OffhandDB)
    local character = SnapshotCopy(OffhandCharDB, 0, { entries = 0, tables = {} }, false)
    if account == SNAPSHOT_INVALID or character == SNAPSHOT_INVALID then return false end
    account.foreverPersistenceRevision = revision
    local encoded = EncodeSnapshotValue({
        revision = revision,
        account = account,
        character = character,
        characterKey = CurrentCharacterSnapshotKey(),
    })
    if not encoded or #encoded > FOREVER_PROFILE_MAX_BYTES then return false end

    local count = math.max(1, math.ceil(#encoded / FOREVER_PROFILE_CHUNK_BYTES))
    local oldCount = tonumber(tostring(ReadPersistentCVar(FOREVER_PROFILE_MANIFEST_CVAR) or ""):match(
        "^V1|%d+|(%d+)|%d+|[%d%-]+$")) or 0
    for index = 1, count do
        local first = ((index - 1) * FOREVER_PROFILE_CHUNK_BYTES) + 1
        WritePersistentCVar(FOREVER_PROFILE_CHUNK_PREFIX .. index,
            encoded:sub(first, first + FOREVER_PROFILE_CHUNK_BYTES - 1))
    end
    for index = count + 1, math.min(oldCount, FOREVER_PROFILE_MAX_CHUNKS) do
        WritePersistentCVar(FOREVER_PROFILE_CHUNK_PREFIX .. index, "")
    end
    WritePersistentCVar(FOREVER_PROFILE_MANIFEST_CVAR, table.concat({
        "V1", tostring(revision), tostring(count), tostring(#encoded), SnapshotChecksum(encoded),
    }, "|"))
    return true
end

function ForeverPersistence:RestoreProfileSnapshot(accountDB, characterDB)
    if not self:IsAvailable() or type(accountDB) ~= "table" or type(characterDB) ~= "table" then return "none" end
    RegisterPersistentCVar(FOREVER_PROFILE_MANIFEST_CVAR)
    local revision, count, length, checksum = tostring(ReadPersistentCVar(FOREVER_PROFILE_MANIFEST_CVAR) or ""):match(
        "^V1|(%d+)|(%d+)|(%d+)|([%d%-]+)$")
    revision, count, length = tonumber(revision), tonumber(count), tonumber(length)
    if not revision or not count or not length or count < 1 or count > FOREVER_PROFILE_MAX_CHUNKS
        or length > FOREVER_PROFILE_MAX_BYTES then return "none" end

    local parts = {}
    for index = 1, count do
        RegisterPersistentCVar(FOREVER_PROFILE_CHUNK_PREFIX .. index)
        local chunk = tostring(ReadPersistentCVar(FOREVER_PROFILE_CHUNK_PREFIX .. index) or "")
        if chunk == "" then return "none" end
        table.insert(parts, chunk)
    end
    local encoded = table.concat(parts)
    if #encoded ~= length or SnapshotChecksum(encoded) ~= checksum then return "none" end
    local snapshot, nextIndex = DecodeSnapshotValue(encoded, 1, 0, { entries = 0 })
    if type(snapshot) ~= "table" or nextIndex ~= #encoded + 1
        or tonumber(snapshot.revision) ~= revision
        or type(snapshot.account) ~= "table" or type(snapshot.account.profiles) ~= "table"
        or type(snapshot.character) ~= "table" then return "none" end

    local standardRevision = tonumber(accountDB.foreverPersistenceRevision) or 0
    if standardRevision >= revision then return "standard" end
    for key in pairs(accountDB) do accountDB[key] = nil end
    for key, value in pairs(snapshot.account) do accountDB[key] = value end
    local snapshotCharacterKey = type(snapshot.characterKey) == "string"
        and snapshot.characterKey or nil
    local currentCharacterKey = CurrentCharacterSnapshotKey()
    -- Tests and very early loading environments can lack a resolvable player;
    -- retain legacy same-session recovery only when neither side has identity.
    -- A legacy untagged snapshot must never overwrite an identified character.
    local restoreCharacter = snapshotCharacterKey ~= nil and currentCharacterKey ~= nil
        and snapshotCharacterKey == currentCharacterKey
        or snapshotCharacterKey == nil and currentCharacterKey == nil
    if restoreCharacter then
        for key in pairs(characterDB) do characterDB[key] = nil end
        for key, value in pairs(snapshot.character) do characterDB[key] = value end
    end
    return "fallback"
end

-- Frames whose addon saves its own placement (frame rule unsavedPosition)
-- never get a Forever position record.
local function IsSafeFrameName(name)
    local bridges = Offhand.Bridges
    return type(name) == "string" and name ~= "" and name:match("^[%w_]+$") ~= nil
        and not (bridges and bridges:MatchName("unsavedPosition", name))
end

local function PositionCVar(name)
    return FOREVER_POSITION_PREFIX .. name
end

function ForeverPersistence:IsAvailable()
    return Offhand.isForever and (RegisterCVar or (C_CVar and C_CVar.RegisterCVar))
        and (GetCVar or (C_CVar and C_CVar.GetCVar))
        and (SetCVar or (C_CVar and C_CVar.SetCVar))
end

function ForeverPersistence:GetIndex()
    if not self:IsAvailable() then return {}, {} end
    RegisterPersistentCVar(FOREVER_INDEX_CVAR)
    local names, seen = {}, {}
    for name in tostring(ReadPersistentCVar(FOREVER_INDEX_CVAR) or ""):gmatch("[^,]+") do
        if IsSafeFrameName(name) and not seen[name] then
            seen[name] = true
            table.insert(names, name)
        end
    end
    return names, seen
end

function ForeverPersistence:RememberFrame(name)
    if not self:IsAvailable() or not IsSafeFrameName(name) then return end
    local names, seen = self:GetIndex()
    if seen[name] then return end
    table.insert(names, name)
    WritePersistentCVar(FOREVER_INDEX_CVAR, table.concat(names, ","))
end

function ForeverPersistence:SaveWorkspacePosition(name, position, width, height)
    if not self:IsAvailable() or not IsSafeFrameName(name) or type(position) ~= "table" then return end
    local x, y = tonumber(position.x), tonumber(position.y)
    if not x or not y then return end
    self:RememberFrame(name)
    local canvasWidth = tonumber(position.canvasWidth) or 0
    local canvasHeight = tonumber(position.canvasHeight) or 0
    local canvasLeft = tonumber(position.canvasLeft) or 0
    local canvasBottom = tonumber(position.canvasBottom) or 0
    local value = table.concat({ "W4", tostring(x), tostring(y), tostring(tonumber(width) or 0),
        tostring(tonumber(height) or 0), tostring(canvasWidth), tostring(canvasHeight),
        tostring(canvasLeft), tostring(canvasBottom) }, "|")
    if type(position.regionId)=="string" then
        if #position.regionId<1 or #position.regionId>32 or not position.regionId:match("^[%w_-]+$") then return false end
        value="W5"..value:sub(3).."|"..position.regionId
        -- A bounded persistence format; this is not an assumed client CVar limit.
        if #value>240 then return false end
    end
    WritePersistentCVar(PositionCVar(name), value)
end

function ForeverPersistence:ClearPosition(name)
    if not self:IsAvailable() or not IsSafeFrameName(name) then return end
    self:RememberFrame(name)
    WritePersistentCVar(PositionCVar(name), "")
end

function ForeverPersistence:RestorePositions()
    if not self:IsAvailable() or not Offhand.db then return end
    Offhand.db.savedWorkspacePositions = Offhand.db.savedWorkspacePositions or {}
    local names = self:GetIndex()
    for _, name in ipairs(names) do
        RegisterPersistentCVar(PositionCVar(name))
        local value = ReadPersistentCVar(PositionCVar(name))
        local kind, x, y, width, height, canvasWidth, canvasHeight, canvasLeft, canvasBottom,regionId = tostring(value or ""):match(
            "^(W5)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%w_-]+)$")
        if regionId and #regionId>32 then kind=nil end
        if not kind then
            kind, x, y, width, height, canvasWidth, canvasHeight, canvasLeft, canvasBottom = tostring(value or ""):match(
            "^(W4)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)$")
        end
        if not kind then
            kind, x, y, width, height, canvasHeight, canvasBottom = tostring(value or ""):match(
            "^(W3)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)$")
        end
        if not kind then
            kind, x, y, width, height, canvasHeight = tostring(value or ""):match(
            "^(W2)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)$")
        end
        if not kind then
            kind, x, y, width, height = tostring(value or ""):match(
                "^(W)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)|([%+%-%.%d]+)$")
        end
        x, y, width, height = tonumber(x), tonumber(y), tonumber(width), tonumber(height)
        canvasWidth, canvasHeight = tonumber(canvasWidth), tonumber(canvasHeight)
        canvasLeft, canvasBottom = tonumber(canvasLeft), tonumber(canvasBottom)
        local mainPosition = Offhand.db.savedMainPositions
            and Offhand.db.savedMainPositions[name]
        if type(mainPosition) == "table" and mainPosition.x and mainPosition.y then
            -- Field-specific workspace CVars are only an older emergency
            -- fallback. A durable Mainhand record is an explicit, mutually
            -- exclusive owner and must not be combined with a stale W* value.
            Offhand.db.savedWorkspacePositions[name] = nil
        elseif (kind == "W" or kind == "W2" or kind == "W3" or kind == "W4" or kind=="W5") and x and y then
            -- The legacy CVar stores coordinates only. Retain an intentional
            -- Social/Character overlap when it restores the same disk anchor.
            local existing = Offhand.db.savedWorkspacePositions[name]
            local overlapPeerAnchor
            if (name == "SocialUIFrame" or name == "CharacterFrame") and type(existing) == "table"
                and existing.regionId == regionId and tonumber(existing.x) and tonumber(existing.y)
                and math.abs(existing.x - x) < 0.01 and math.abs(existing.y - y) < 0.01 then
                overlapPeerAnchor = existing.overlapPeerAnchor
            end
            Offhand.db.savedWorkspacePositions[name] = {
                overlapPeerAnchor = overlapPeerAnchor,
                regionId=kind=="W5" and regionId or nil,
                x = x,
                y = y,
                width = width and width > 0 and width or nil,
                height = height and height > 0 and height or nil,
                canvasWidth = canvasWidth and canvasWidth > 0 and canvasWidth or nil,
                canvasHeight = canvasHeight and canvasHeight > 0 and canvasHeight or nil,
                canvasLeft = canvasLeft,
                canvasBottom = canvasBottom,
            }
        end
    end
end

function ForeverPersistence:SaveOpenPanels(openPanels)
    if not self:IsAvailable() then return end
    local names = {}
    for name, isOpen in pairs(type(openPanels) == "table" and openPanels or {}) do
        if isOpen and IsSafeFrameName(name) then table.insert(names, name) end
    end
    table.sort(names)
    -- The marker distinguishes an intentionally empty snapshot ("V1|") from
    -- an uninitialized CVar after a cold client launch ("").
    WritePersistentCVar(FOREVER_OPEN_PANELS_CVAR, "V1|" .. table.concat(names, ","))
end

function ForeverPersistence:RestoreOpenPanels()
    if not self:IsAvailable() or not Offhand.db then return end
    RegisterPersistentCVar(FOREVER_OPEN_PANELS_CVAR)
    local value = tostring(ReadPersistentCVar(FOREVER_OPEN_PANELS_CVAR) or "")
    local payload = value:match("^V1|(.*)$")
    if payload == nil then
        -- Backward compatibility for earlier non-empty session snapshots. An
        -- empty value means this is a cold launch, so preserve disk-loaded data.
        if value == "" then return end
        payload = value
    end
    local openPanels = {}
    for name in payload:gmatch("[^,]+") do
        local mainPosition = Offhand.db.savedMainPositions
            and Offhand.db.savedMainPositions[name]
        if IsSafeFrameName(name)
            and not (type(mainPosition) == "table" and mainPosition.x and mainPosition.y) then
            openPanels[name] = true
        end
    end
    Offhand.db.openWorkspacePanels = openPanels
end

function ForeverPersistence:SaveOnboarding(onboarding)
    if not self:IsAvailable() or type(onboarding) ~= "table" then return end
    local function Flag(value) return value and "1" or "0" end
    local method = onboarding.setupMethod == "COMPANION" and "C"
        or (onboarding.setupMethod == "FANCYZONES" and "F"
        or (onboarding.setupMethod == "MANUAL" and "M" or "0"))
    WritePersistentCVar(FOREVER_ONBOARDING_CVAR, table.concat({
        "V3", Flag(onboarding.welcomeDismissed), Flag(onboarding.setupComplete),
        Flag(onboarding.suppressCompanionWarning),
        tostring(math.max(0, math.min(6, tonumber(onboarding.resumeStep) or 0))),
        method,
    }, "|"))
end

function ForeverPersistence:SaveDisplayFlags(db)
    if not self:IsAvailable() or type(db) ~= "table" then return end
    local function Flag(value) return value and "1" or "0" end
    WritePersistentCVar(FOREVER_DISPLAY_FLAGS_CVAR, table.concat({
        "V2", Flag(db.enabled), Flag(db.rawMouseInput ~= false),
        Flag(db.automaticSetupSuppressed == true),
    }, "|"))
end

function ForeverPersistence:RestoreDisplayFlags(db)
    if not self:IsAvailable() or type(db) ~= "table" then return false end
    RegisterPersistentCVar(FOREVER_DISPLAY_FLAGS_CVAR)
    local value = tostring(ReadPersistentCVar(FOREVER_DISPLAY_FLAGS_CVAR) or "")
    local enabled, rawMouse, suppressed = value:match("^V2|([01])|([01])|([01])$")
    if not enabled then enabled, rawMouse = value:match("^V1|([01])|([01])$") end
    if not enabled then return false end
    db.enabled = enabled == "1"
    db.rawMouseInput = rawMouse == "1"
    -- Older records carry no setup intent. Preserve any durable opt-out rather
    -- than inferring it from the inactive first-launch viewport default.
    if suppressed then db.automaticSetupSuppressed = suppressed == "1" end
    return true
end

function ForeverPersistence:RestoreOnboarding(onboarding)
    if not self:IsAvailable() or type(onboarding) ~= "table" then return false end
    RegisterPersistentCVar(FOREVER_ONBOARDING_CVAR)
    local value = tostring(ReadPersistentCVar(FOREVER_ONBOARDING_CVAR) or "")
    local welcome, setup, suppress, resume, method = value:match(
        "^V3|([01])|([01])|([01])|([0-6])|([CFM0])$")
    if not welcome then
        welcome, setup, suppress, resume = value:match(
            "^V2|([01])|([01])|([01])|([0-6])$")
    end
    if not welcome then
        welcome, setup, suppress = value:match("^V1|([01])|([01])|([01])$")
    end
    if not welcome then return false end
    onboarding.welcomeDismissed = welcome == "1"
    onboarding.setupComplete = setup == "1"
    onboarding.suppressCompanionWarning = suppress == "1"
    local resumeStep = tonumber(resume)
    onboarding.resumeStep = resumeStep and resumeStep > 0 and resumeStep or nil
    -- V3 records an explicit unset method. V1/V2 did not record a method.
    if method then
        onboarding.setupMethod = ({C = "COMPANION", F = "FANCYZONES", M = "MANUAL"})[method]
    end
    return true
end

function ForeverPersistence:BeginRecoverySnapshot()
    if not self:IsAvailable() then return false end
    local version = type(_G.OffhandForeverStateBridgeVersion) == "string"
        and _G.OffhandForeverStateBridgeVersion or ""
    if version == "" then return false end

    RegisterPersistentCVar(FOREVER_RECOVERY_VERSION_CVAR)
    if tostring(ReadPersistentCVar(FOREVER_RECOVERY_VERSION_CVAR) or "") == version then
        return false
    end

    -- A bridge snapshot is the durable cold-start source. Mark it consumed for
    -- this client session, then seed the session CVars from it below. This lets
    -- later /reload changes win without allowing stale empty CVars from startup
    -- to erase the recovered layout.
    WritePersistentCVar(FOREVER_RECOVERY_VERSION_CVAR, version)
    return true
end

function ForeverPersistence:SeedSessionFallback()
    if not self:IsAvailable() or not Offhand.db then return end
    self:SaveProfileSnapshot(false)
    for name, position in pairs(Offhand.db.savedMainPositions or {}) do
        if type(position) == "table" and position.x and position.y then
            self:ClearPosition(name)
        end
    end
    for name, position in pairs(Offhand.db.savedWorkspacePositions or {}) do
        self:SaveWorkspacePosition(name, position, position.width, position.height)
    end
    self:SaveOpenPanels(Offhand.db.openWorkspacePanels)
    self:SaveOnboarding(OffhandDB and OffhandDB.onboarding)
    self:SaveDisplayFlags(Offhand.db)
end

local function BeforeEnablementChange(enabled)
    if enabled ~= true and Offhand.db and Offhand.db.enabled and Offhand.RestoreLayoutBeforeDisable then
        Offhand:RestoreLayoutBeforeDisable()
    end
end

function Offhand:SetEnabled(enabled)
    if enabled~=true and Offhand.WorkspaceScale then Offhand.WorkspaceScale:RestoreAll() end
    if not Offhand.db then return end
    BeforeEnablementChange(enabled)
    Offhand.db.enabled = enabled == true
    -- Only an explicit disable is an opt-out, not the fresh profile default.
    Offhand.db.automaticSetupSuppressed = enabled ~= true
    ForeverPersistence:SaveDisplayFlags(Offhand.db)
end

function Offhand:SetAutomaticSetupSuppressed(suppressed)
    if not Offhand.db then return end
    Offhand.db.automaticSetupSuppressed = suppressed == true
    ForeverPersistence:SaveDisplayFlags(Offhand.db)
end

function Offhand:SetRawMouseInput(enabled)
    if not Offhand.db then return end
    Offhand.db.rawMouseInput = enabled == true
    ForeverPersistence:SaveDisplayFlags(Offhand.db)
    if enabled and RawMouse and RawMouse.Refresh then
        local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics
            and Offhand.Viewport:GetMetrics() or nil
        RawMouse:Refresh(metrics)
    elseif not enabled and RawMouse and RawMouse.Restore then
        RawMouse:Restore()
    end
end

function Offhand:IsAntiShimmerEnabled()
    return Offhand.db and Offhand.db.antiShimmer == true or false
end

function Offhand:SetAntiShimmer(enabled)
    if not Offhand.db then return end
    enabled = enabled == true
    local get = GetCVar or (C_CVar and C_CVar.GetCVar)
    local set = SetCVar or (C_CVar and C_CVar.SetCVar)
    if enabled then
        if not Offhand.db.originalAntiShimmerSettings then
            local alwaysSharpen = get and get("ResampleAlwaysSharpen") or "1"
            local sharpness = get and get("ResampleSharpness") or "0.2"
            local quality = get and get("ResampleQuality") or "3"
            Offhand.db.originalAntiShimmerSettings = {
                alwaysSharpen = tostring(alwaysSharpen),
                sharpness = tostring(sharpness),
                quality = tostring(quality),
            }
        end
        if set then
            pcall(set, "ResampleAlwaysSharpen", "0")
            pcall(set, "ResampleSharpness", "0")
            pcall(set, "ResampleQuality", "2")
        end
        Offhand.db.antiShimmer = true
    else
        if Offhand.db.originalAntiShimmerSettings then
            local s = Offhand.db.originalAntiShimmerSettings
            if set then
                if s.alwaysSharpen then pcall(set, "ResampleAlwaysSharpen", tostring(s.alwaysSharpen)) end
                if s.sharpness then pcall(set, "ResampleSharpness", tostring(s.sharpness)) end
                if s.quality then pcall(set, "ResampleQuality", tostring(s.quality)) end
            end
            Offhand.db.originalAntiShimmerSettings = nil
        else
            if set then
                pcall(set, "ResampleAlwaysSharpen", "1")
                pcall(set, "ResampleSharpness", "0.2")
                pcall(set, "ResampleQuality", "3")
            end
        end
        Offhand.db.antiShimmer = false
    end
end

local function EnsureOnboarding()
    if type(OffhandDB) ~= "table" then OffhandDB = {} end
    if type(OffhandDB.onboarding) ~= "table" then OffhandDB.onboarding = {} end
    return OffhandDB.onboarding
end

local function SyncLegacyOnboarding()
    local onboarding = EnsureOnboarding()
    if Offhand.db then
        Offhand.db.firstRunComplete = onboarding.setupComplete == true
        Offhand.db.suppressCompanionWarning = onboarding.suppressCompanionWarning == true
    end
    return onboarding
end

local function SaveOnboarding()
    local onboarding = SyncLegacyOnboarding()
    ForeverPersistence:SaveOnboarding(onboarding)
end

function Offhand:IsWelcomeDismissed()
    return EnsureOnboarding().welcomeDismissed == true
end

function Offhand:IsSetupComplete()
    return EnsureOnboarding().setupComplete == true
end

function Offhand:IsCompanionWarningSuppressed()
    return EnsureOnboarding().suppressCompanionWarning == true
end

function Offhand:MarkWelcomeDismissed()
    EnsureOnboarding().welcomeDismissed = true
    SaveOnboarding()
end

function Offhand:MarkSetupComplete()
    local onboarding = EnsureOnboarding()
    onboarding.welcomeDismissed = true
    onboarding.setupComplete = true
    onboarding.resumeStep = nil
    if type(OffhandCharDB) == "table" then OffhandCharDB.guideRestartPage = nil end
    SaveOnboarding()
end

function Offhand:GetOnboardingSetupMethod(readOnly)
    local onboarding = type(OffhandDB) == "table" and OffhandDB.onboarding
    if not readOnly then onboarding = EnsureOnboarding() end
    local method = type(onboarding) == "table" and onboarding.setupMethod
    if method == "COMPANION" or method == "FANCYZONES" or method == "MANUAL" then
        return method
    end
    return nil
end

-- Character SavedVariables plus Forever's established CVar fallback. This
-- checkpoint contains workflow, canvas and Companion rectangle identity.
function Offhand:GetPlacementCheckpoint()
    local value
    if type(OffhandCharDB) == "table" then value = OffhandCharDB.placementCheckpoint end
    if value ~= nil then return value end
    if ForeverPersistence:IsAvailable() then
        RegisterPersistentCVar("offhandPlacementCheckpoint")
        return ReadPersistentCVar("offhandPlacementCheckpoint")
    end
end

function Offhand:SetPlacementCheckpoint(value)
    value = type(value) == "string" and value or ""
    if type(OffhandCharDB) ~= "table" then OffhandCharDB = {} end
    OffhandCharDB.placementCheckpoint = value
    if ForeverPersistence:IsAvailable() then WritePersistentCVar("offhandPlacementCheckpoint", value) end
end

function Offhand:SetOnboardingSetupMethod(method)
    if method ~= "COMPANION" and method ~= "FANCYZONES" and method ~= "MANUAL" then
        return false
    end
    EnsureOnboarding().setupMethod = method
    SaveOnboarding()
    return true
end

function Offhand:RestartGuideProgress()
    local onboarding = EnsureOnboarding()
    onboarding.setupMethod = nil
    onboarding.resumeStep = nil
    SaveOnboarding()
    self.SetupPlacement:Reset()
    self.Wizard:ClearSetupNavigation()
    -- A completed account can replay the guide without reopening it for alts.
    -- Even after a reload, let this character choose the next placement method.
    OffhandCharDB.guideRestartPage = 1
end

function Offhand:SetOnboardingResumeStep(step)
    local onboarding = EnsureOnboarding()
    step = tonumber(step)
    onboarding.resumeStep = step and math.max(1, math.min(6, math.floor(step))) or nil
    SaveOnboarding()
end

function Offhand:GetOnboardingResumeStep()
    local step = tonumber(EnsureOnboarding().resumeStep)
    if not step or step < 1 or step > 6 then return nil end
    return math.floor(step)
end

function Offhand:ConsumeOnboardingResumeStep()
    local onboarding = EnsureOnboarding()
    local step = tonumber(onboarding.resumeStep)
    onboarding.resumeStep = nil
    SaveOnboarding()
    return step
end

function Offhand:SetCompanionWarningSuppressed(suppressed)
    EnsureOnboarding().suppressCompanionWarning = suppressed == true
    SaveOnboarding()
end

function Offhand:EnsureCharacterIdentity()
    if type(OffhandCharDB) ~= "table" or not UnitGUID then return false end
    local guid = UnitGUID("player")
    if type(guid) ~= "string" or guid == "" then return false end
    local previous = OffhandCharDB.characterGUID
    local record = OffhandCharDB.mainhandLayout
    local player = UnitName and UnitName("player")
    local stale = (previous and previous ~= guid)
        or (type(record) == "table" and record.ownerGUID and record.ownerGUID ~= guid)
        or (type(record) == "table" and record.ownerName and player and record.ownerName ~= player)
    if stale then
        -- Retain the old HUD provenance for recovery. Account profiles, physical
        -- calibration and native Edit Mode layouts are not character identity.
        OffhandCharDB.previousHUDIdentity = {
            characterGUID = previous, mainhandLayout = record,
            editModeLayoutName = OffhandCharDB.editModeLayoutName,
        }
        for _, key in ipairs({"temporaryHUD", "originalLayout", "mainhandLayout", "mainhandLayoutsByMode", "editModeLayoutName", "mainhandWindowedLayout",
            "mainhandWindowedManualLayout", "foreverEditModeLayoutName", "foreverEditModeLayoutID",
            "foreverEditModeLayoutNameGamepad", "foreverEditModeLayoutIDGamepad",
            "foreverEditModeLegacyRecovery", "foreverEditModeRecovery", "mainhandLayoutDeferred",
            "hudSetupReminderDeclined", "hudSpanNoticeDismissed", "characterSetup"}) do OffhandCharDB[key] = nil end
        -- Character settings bridges declare with resetOnCharacterChange.
        for _, key in ipairs(Offhand.Bridges and Offhand.Bridges:GetCharacterResetKeys() or {}) do
            OffhandCharDB[key] = nil
        end
    end
    OffhandCharDB.characterGUID = guid
    if not self.isLegacyWrath and (stale or (not previous and not OffhandCharDB.mainhandLayout)) then
        OffhandCharDB.hudSetupReminder = true
        OffhandCharDB.hudSetupReminderDeclined = nil
    end
    local mainhand = self.Mainhand
    if mainhand and mainhand.IsCharacterEditModeLayoutAllowed
        and not mainhand:IsCharacterEditModeLayoutAllowed(OffhandCharDB.editModeLayoutName) then
        local current = OffhandCharDB.mainhandLayout
        OffhandCharDB.editModeLayoutName = type(current) == "table"
            and mainhand:IsCharacterEditModeLayoutAllowed(current.generatedName) and current.generatedName or nil
        if not OffhandCharDB.editModeLayoutName then OffhandCharDB.hudSetupReminder = true end
    end
    return stale and true or false
end

local function HasSavedProfiles(account)
    local profiles = account.profiles
    if type(profiles) ~= "table" or not next(profiles) then return false end
    for name, profile in pairs(profiles) do
        if type(name) ~= "string" or type(profile) ~= "table" then return false end
    end
    return true
end

local function IsCurrentRecoveryCharacter(character)
    local guid = UnitGUID and UnitGUID("player")
    if type(guid) ~= "string" or guid == "" or type(character) ~= "table" then return false end
    local owner = character.characterGUID
    if not owner and type(character.mainhandLayout) == "table" then
        owner = character.mainhandLayout.ownerGUID
    end
    return owner == guid
end

local function BridgeRecoveryCharacter()
    local payload = _G.OffhandForeverCharacterRecovery
    if payload ~= nil then
        if type(payload) ~= "table" or payload.schema ~= 1 or type(payload.characters) ~= "table" then
            return nil
        end
        for _, character in ipairs(payload.characters) do
            if IsCurrentRecoveryCharacter(character) then return character end
        end
        return nil
    end
    -- Older Store Companions assign one last-played character globally. Never
    -- let account recovery authorize borrowing that character's preferences.
    if IsCurrentRecoveryCharacter(OffhandCharDB) then return OffhandCharDB end
end

local function HasCompletePlacement(profile)
    return type(profile) == "table" and type(profile.enabled) == "boolean"
        and type(profile.savedWorkspacePositions) == "table"
        and type(profile.savedMainPositions) == "table" and type(profile.openWorkspacePanels) == "table"
end

local function HasCompleteDiskPlacementProfile(account, character)
    return IsCurrentRecoveryCharacter(character) and type(character.activeProfile) == "string"
        and HasCompletePlacement(account.profiles[character.activeProfile])
end

-- Keep only labels and step numbers. The absence of a loaded table does
-- not tell Lua whether a file is missing, belongs to another login, or failed to load.
local function WrathSavedSetupAtLoad(account, character)
    local function presence(value)
        if value == nil then return "absent" end
        if type(value) ~= "table" then return "invalid" end
        return next(value) and "present" or "empty"
    end
    local function cursor(value)
        local step = tonumber(value)
        return step and step >= 1 and step <= 6 and step == math.floor(step) and tostring(step) or "none"
    end
    local player = type(character) == "table" and character or {}
    local profiles = type(account) == "table" and account.profiles
    local legacyFlat = type(account) == "table" and not profiles and account.firstRunComplete ~= nil
    local profile = type(profiles) == "table" and profiles[player.activeProfile or "Default"] or nil
    local onboarding = type(account) == "table" and account.onboarding
    local setup = "unrecorded"
    if type(onboarding) == "table" and onboarding.setupComplete == true then
        setup = "complete"
    elseif (type(profile) == "table" and profile.firstRunComplete == true) or (legacyFlat and account.firstRunComplete == true) then
        setup = "legacy complete"
    elseif type(onboarding) == "table" or legacyFlat then
        setup = "incomplete"
    end
    return string.format("Account=%s | Character=%s | Selected profile=%s | Setup=%s | Guide=%s | Calibration=%s",
        presence(account), presence(character), legacyFlat and "legacy flat" or presence(profile), setup,
        cursor(type(onboarding) == "table" and onboarding.resumeStep), cursor(player.wizardRecoveryStep or player.wizardProgressStep))
end

function Offhand:InitializeConfig()
    if self.isLegacyWrath and self.clientBuild == "12340" and not self.wrathSetupAtLoad then
        self.wrathSetupAtLoad = WrathSavedSetupAtLoad(OffhandDB, OffhandCharDB)
    end
    MergeBridgeDefaults()
    -- ForeverState.lua loads before this module. A fresh bridge can recover
    -- missing or older SavedVariables. Earlier clients could leave the disk
    -- revision unchanged when the CVar snapshot was too large. In that tie,
    -- prefer the current character's complete, natively loaded placement
    -- profile, including empty tables from a deliberate redock or deletion.
    local bridgeVersion = type(_G.OffhandForeverStateBridgeVersion) == "string"
        and _G.OffhandForeverStateBridgeVersion or ""
    local freshForeverBridge = ForeverPersistence:BeginRecoverySnapshot()
    local diskState = Offhand.foreverDiskSavedVariables
    local hasDiskCapture = Offhand.isForever and type(diskState) == "table"
    local initialAccount = OffhandDB
    if hasDiskCapture then initialAccount = diskState.account end
    local diskHadState = type(initialAccount) == "table" and next(initialAccount) ~= nil
    local isFreshAccount = (not diskHadState) and (type(OffhandDB) ~= "table" or next(OffhandDB) == nil)
        and not useForeverBridge
    local diskRevision = type(initialAccount) == "table"
        and tonumber(initialAccount.foreverPersistenceRevision) or nil
    local bridgeRevision = type(OffhandDB) == "table" and tonumber(OffhandDB.foreverPersistenceRevision) or 0
    local validDisk = freshForeverBridge and hasDiskCapture and diskRevision and HasSavedProfiles(initialAccount)
    local staleForeverBridge = validDisk and diskRevision > bridgeRevision
    local equalDisk = validDisk and diskRevision > 0 and diskRevision == bridgeRevision
        and HasCompleteDiskPlacementProfile(initialAccount, diskState.character)
    local useForeverBridge = freshForeverBridge and not staleForeverBridge and not equalDisk
    -- Companion can embed multiple character files in ForeverState.lua.
    -- Older snapshots scope OffhandCharDB but assign OffhandLayoutDB globally.
    -- Preserve even an empty local library. Only recover a snapshot when
    -- the character file was missing and the library identifies this player.
    if hasDiskCapture and bridgeVersion ~= "" then
        local guid = UnitGUID and UnitGUID("player")
        if diskState.layouts ~= nil or diskState.character ~= nil or not useForeverBridge
            or type(guid) ~= "string" or guid == ""
            or type(OffhandLayoutDB) ~= "table" or OffhandLayoutDB.guid ~= guid then
            OffhandLayoutDB = diskState.layouts
        end
    end
    if hasDiskCapture and not useForeverBridge then
        if type(diskState.account) == "table" then OffhandDB = diskState.account end
        if type(diskState.character) == "table" or staleForeverBridge or bridgeVersion ~= "" then
            OffhandCharDB = diskState.character
        end
    end

    local bridgeCharacter = "not-used"
    if useForeverBridge then
        local character = BridgeRecoveryCharacter()
        if character then
            OffhandCharDB = character
            bridgeCharacter = "used"
        else
            OffhandCharDB = hasDiskCapture and diskState.character or nil
            bridgeCharacter = "unmatched"
        end
    end
    -- Keep the selected record, not every other character's HUD backups, alive
    -- for the session. Reloads use disk/session state after version consumption.
    if Offhand.isForever then _G.OffhandForeverCharacterRecovery = nil end

    if type(OffhandDB) ~= "table" then OffhandDB = {} end
    if type(OffhandCharDB) ~= "table" then OffhandCharDB = {} end

    -- Migrate legacy flat config to Profiles
    if type(OffhandDB.profiles) ~= "table" then
        OffhandDB.profiles = {}
        OffhandDB.profiles["Default"] = {}
        for k, v in pairs(OffhandDB) do
            if k ~= "profiles" and k ~= "onboarding" and k ~= "compatibility" and k ~= "lastSeenRelease"
                and k ~= "lastSeenCoARelease" and k ~= "lastWindowsSpanVersion" and k ~= "bridges" then
                OffhandDB.profiles["Default"][k] = v
                OffhandDB[k] = nil
            end
        end
    end

    local compatibility = EnsureCompatibilitySettings()
    local currentBuildKey = CurrentClientBuildKey()
    if Offhand.isForever then
        -- Professions movement has been stable across the current Forever beta
        -- cycle. The former Advanced Compatibility card is no longer visible,
        -- so migrate every existing installation once instead of leaving an
        -- old explicit false value with no in-game way to enable the adapter.
        -- Later API-level opt-outs remain sticky because the migration marker
        -- is written before normal configuration continues.
        local professionsMigration = tonumber(
            compatibility.foreverProfessionsMovementMigrationVersion) or 0
        if professionsMigration < FOREVER_PROFESSIONS_MOVEMENT_MIGRATION_VERSION then
            compatibility.foreverProfessionsMovement = true
            compatibility.foreverProfessionsMovementMigrationVersion =
                FOREVER_PROFESSIONS_MOVEMENT_MIGRATION_VERSION
        end
        if compatibility.foreverProfessionsMovement == true then
            compatibility.foreverProfessionsMovementBuild = currentBuildKey
        end
    end

    local profileSnapshotState = "none"
    if Offhand.isForever then
        -- A newly generated Companion bridge can legitimately lag the newest
        -- in-client snapshot by one shutdown (for example when Forever rotates
        -- the SavedVariables .bak file during exit). Compare revisions even for
        -- a fresh bridge so the newest complete state wins before seeding the
        -- field-specific session fallbacks.
        profileSnapshotState = ForeverPersistence:RestoreProfileSnapshot(OffhandDB, OffhandCharDB)
    end

    if Offhand.isForever then
        local source = "defaults-or-legacy"
        if profileSnapshotState == "fallback" then
            source = "session-fallback"
        elseif useForeverBridge then
            source = "companion-bridge"
        elseif profileSnapshotState == "standard" or diskHadState then
            source = "savedvariables"
        end
        Offhand.foreverPersistenceDiagnostics = {
            source = source,
            bridge = staleForeverBridge and "present-stale" or equalDisk and "present-equal" or useForeverBridge and "used"
                or (bridgeVersion ~= "" and "present-consumed" or "absent"),
            sessionFallback = profileSnapshotState,
            diskRevision = diskRevision,
            activeRevision = tonumber(OffhandDB.foreverPersistenceRevision),
            bridgeCharacter = bridgeCharacter,
        }
    end

    -- Earlier Gather passes recorded guide coordinates in the active profile.
    -- Scrub inactive profiles as well, after selecting the disk or bridge snapshot.
    for profileName, profileData in pairs(OffhandDB.profiles) do
        -- Do this after snapshot selection and before filling defaults, including
        -- profiles only used by alts. Beta 54 also saved false for an intentional
        -- native reset. Those records must stay opt-in for the 70% recovery.
        if Offhand.isForever and profileData.reviewBeta54Scale == nil then
            local scale = tonumber(profileData.hudScale)
            if scale and scale >= 0.25 and scale <= 1.25 then
                if profileData.hudScaleExplicit == nil then profileData.hudScaleExplicit = true end
                -- Beta 53 ignores, but can retain, a Beta 54 automatic flag
                -- after rollback. A different percentage is still fixed.
                profileData.reviewBeta54Scale = profileData.hudScaleExplicit == false
                    and math.abs(scale - 0.70) <= 0.00001
            end
        end
        if Offhand.Bridges then
            for _, name in ipairs(Offhand.Bridges:GetRuleNames("unsavedPosition")) do
                if type(profileData.savedWorkspacePositions) == "table" then profileData.savedWorkspacePositions[name] = nil end
                if type(profileData.savedMainPositions) == "table" then profileData.savedMainPositions[name] = nil end
                if type(profileData.openWorkspacePanels) == "table" then profileData.openWorkspacePanels[name] = nil end
            end
        end
        if type(profileData.savedWorkspacePositions) == "table" then
            profileData.savedWorkspacePositions["FocusedRosterFrame"] = nil
        end
        if type(profileData.savedMainPositions) == "table" then
            profileData.savedMainPositions["FocusedRosterFrame"] = nil
        end
    end

    self:EnsureCharacterIdentity()
    local current = OffhandCharDB.activeProfile or "Default"
    if not OffhandDB.profiles[current] then
        OffhandDB.profiles[current] = {}
        OffhandCharDB.activeProfile = current
    end

    Offhand.db = OffhandDB.profiles[current]
    StageForeverEditModeMigration()

    local onboarding = EnsureOnboarding()
    -- Migrate the former profile-scoped flags into account-wide onboarding.
    -- A completed setup always implies that the welcome guide was acknowledged.
    if Offhand.db.firstRunComplete then
        onboarding.setupComplete = true
        onboarding.welcomeDismissed = true
    end
    if Offhand.db.suppressCompanionWarning then
        onboarding.suppressCompanionWarning = true
    end

    -- Auto-migrate to vertical portrait setup if preset is unset or old default
    if not Offhand.db.layoutPreset or Offhand.db.layoutPreset == "AUTO" then
        Offhand.db.layoutPreset = "PORTRAIT_LEFT_LANDSCAPE_RIGHT"
        Offhand.db.primaryPosition = Offhand.db.primaryPosition or "RIGHT"
    end
    -- Fill missing settings without overwriting a player's calibration.
    if not Offhand.db.chatPosition then
        Offhand.db.chatPosition = "GAME"
    end
    -- Purge legacy panelPositions from earlier docking modules
    if Offhand.db.panelPositions then
        Offhand.db.panelPositions = nil
    end

    -- Check before defaults fill missing tables. A valid selection can be
    -- implicit (Default), even without a character-specific profile name.
    local diskPlacement = Offhand.isForever and OffhandDB == initialAccount
        and diskRevision and diskRevision > 0 and HasCompletePlacement(Offhand.db)
    CopyDefaults(defaultSettings, Offhand.db)
    if freshForeverBridge then
        -- Refresh the session fields from the selected state, including when
        -- a newer disk revision won, so stale fields cannot win on reload.
        ForeverPersistence:SeedSessionFallback()
    else
        -- The older field-specific CVars remain an upgrade path only. A complete
        -- profile fallback already contains these values, while a standard table
        -- with an equal/newer revision must remain authoritative after Blizzard
        -- repairs SavedVariables loading.
        if profileSnapshotState == "none" then
            ForeverPersistence:RestoreDisplayFlags(Offhand.db)
            -- A large account may not fit the complete session snapshot.
            -- Legacy frame CVars belong to no particular preset, so they can
            -- resurrect a position or open flag removed by a workspace switch.
            if not diskPlacement then
                ForeverPersistence:RestorePositions()
                ForeverPersistence:RestoreOpenPanels()
            end
            ForeverPersistence:RestoreOnboarding(onboarding)
        elseif profileSnapshotState == "fallback" then
            -- Account-wide onboarding is intentionally outside the profile.
            ForeverPersistence:RestoreOnboarding(onboarding)
        end
    end
    SyncLegacyOnboarding()
    -- Brand-new installs should land in first-run setup instead of release notes.
    if isFreshAccount and profileSnapshotState == "none"
        and not onboarding.setupComplete and not onboarding.welcomeDismissed
        and not onboarding.resumeStep
        and type(Offhand.fullVersion) == "string" and Offhand.fullVersion ~= ""
        and OffhandDB.lastSeenRelease == nil then
        OffhandDB.lastSeenRelease = Offhand.fullVersion
        if Offhand.isLegacyWrath and OffhandDB.lastSeenCoARelease == nil then
            OffhandDB.lastSeenCoARelease = Offhand.fullVersion
        end
    end
end

function Offhand:GetProfiles()
    local list = {}
    if OffhandDB and OffhandDB.profiles then
        for k in pairs(OffhandDB.profiles) do
            table.insert(list, k)
        end
        table.sort(list)
    end
    return list
end

function Offhand:SetProfile(name)
    if not OffhandDB.profiles[name] then
        OffhandDB.profiles[name] = CopyDefaults(defaultSettings, {})
    end
    OffhandCharDB.activeProfile = name
    BeforeEnablementChange(OffhandDB.profiles[name].enabled)
    Offhand.db = OffhandDB.profiles[name]
    CopyDefaults(defaultSettings, Offhand.db)
    ForeverPersistence:SaveDisplayFlags(Offhand.db)
    
    local L = Offhand.L or setmetatable({}, { __index = function(t, k) return k end })
    Offhand:ApplyFullLayout()
    if self.Options and self.Options.RefreshPanel then self.Options:RefreshPanel() end
    Offhand:Print(L["MSG_PROFILE_LOADED"]:format(name))
end

function Offhand:CreateProfile(name, fromDefaults)
    local L = Offhand.L or setmetatable({}, { __index = function(t, k) return k end })
    if not name or strtrim(name) == "" then return false, L["PROFILES_WARN_EMPTY_NAME"] end
    name = strtrim(name)
    if OffhandDB.profiles[name] then return false, L["PROFILES_WARN_EXISTS"] end
    
    OffhandDB.profiles[name] = CopyDefaults(fromDefaults and defaultSettings or Offhand.db, {})
    self:SetProfile(name)
    Offhand:Print(L["MSG_PROFILE_CREATED"]:format(name))
    return true
end

function Offhand:DeleteProfile(name)
    local L = Offhand.L or setmetatable({}, { __index = function(t, k) return k end })
    if name == "Default" then return false, L["PROFILES_WARN_DEFAULT"] end
    if name == OffhandCharDB.activeProfile then return false, L["PROFILES_WARN_DELETE_ACTIVE"] end
    
    OffhandDB.profiles[name] = nil
    if self.Options and self.Options.RefreshPanel then self.Options:RefreshPanel() end
    Offhand:Print(L["MSG_PROFILE_DELETED"]:format(name))
    return true
end

function Offhand:CopyProfile(sourceName)
    local L = Offhand.L or setmetatable({}, { __index = function(t, k) return k end })
    if not OffhandDB.profiles[sourceName] then return false end
    
    local dest = OffhandCharDB.activeProfile or "Default"
    if dest == sourceName then return false end
    OffhandDB.profiles[dest] = {}
    for k, v in pairs(OffhandDB.profiles[sourceName]) do
        if type(v) == "table" then
            OffhandDB.profiles[dest][k] = CopyDefaults(v, {})
        else
            OffhandDB.profiles[dest][k] = v
        end
    end
    
    BeforeEnablementChange(OffhandDB.profiles[dest].enabled)
    Offhand.db = OffhandDB.profiles[dest]
    CopyDefaults(defaultSettings, Offhand.db)
    ForeverPersistence:SaveDisplayFlags(Offhand.db)
    Offhand:ApplyFullLayout()
    if self.Options and self.Options.RefreshPanel then self.Options:RefreshPanel() end
    Offhand:Print(L["MSG_PROFILE_COPIED"]:format(sourceName))
    return true
end

function Offhand:ResetConfig()
    local L = Offhand.L or setmetatable({}, { __index = function(t, k) return k end })
    local current = (OffhandCharDB and OffhandCharDB.activeProfile) or "Default"
    BeforeEnablementChange(defaultSettings.enabled)
    OffhandDB.profiles[current] = CopyDefaults(defaultSettings, {})
    Offhand.db = OffhandDB.profiles[current]
    ForeverPersistence:SaveDisplayFlags(Offhand.db)
    
    Offhand:ApplyFullLayout()
    if self.Options and self.Options.RefreshPanel then self.Options:RefreshPanel() end
    Offhand:Print(L["MSG_PROFILE_RESET"])
end


