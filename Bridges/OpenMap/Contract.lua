--[[
    Offhand: Multi-Monitor Setup Addon
    Bridges/OpenMap/Contract.lua: OpenMap's reviewed contract and saved window schema

    The OpenMap contract checks of Core/CanvasCompatibility.lua, moved behind
    the bridge contract. Read-only queries inspect the worldmap module and,
    when available, OpenMap's public window ownership state.

    Registered on every client, like the core code it replaces; OpenMap is read
    when asked, so an OpenMap that loads after Offhand is still recognised.
--]]

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.GetBridgeNamespace) ~= "function" then return end

local Contract = {}
API.GetBridgeNamespace("OpenMap").Contract = Contract

local function IsFiniteNumber(value)
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if not ok or secret then return false end
    end
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

-- API 1.7 covers both a fixed rule and a per-profile switch. Require the
-- active module to declare the switch too: saved fields survive downgrades.
local windowModule
local function DeclaresWidthMode(db)
    return windowModule and windowModule.db == db and type(windowModule.defaults) == "table"
        and type(windowModule.defaults.widenForLog) == "boolean"
end

local function ReviewedWidthRule(db)
    if db and DeclaresWidthMode(db) then
        if type(db.widenForLog) == "boolean" then return db.widenForLog and "body" or "outer" end
        return
    end
    -- Legacy builds without the switch. Never extend this list for an
    -- additive release with the same capability.
    local version = _G.OpenMap and _G.OpenMap.version
    if type(version) ~= "string" then return end
    local patch = version:match("^v?0%.8%.(%d+)$")
    local patchNum = patch and tonumber(patch)
    if patchNum and patchNum >= 16 and patchNum <= 18 then return "body" end
    if (patchNum and patchNum <= 15) or version == "v0.7.5-beta" then return "outer" end
end

-- A newly opened quest pane can report the previous outer width until the
-- owner's next-frame refit. For an unfamiliar rule, two separate ticks must
-- see the same interpretation before a write can rely on it.
local observed
local disputedDB, disputedVersion, lastRule
function Contract.NeedsSizingObservation()
    local db = type(_G.OpenMapDB) == "table" and _G.OpenMapDB.worldmap
    return not ReviewedWidthRule(db) or (disputedDB and disputedVersion == _G.OpenMap.version
        and disputedDB == db)
end

function Contract.ClearSizingObservation()
    observed = nil
end

-- Read-only support summary. Avoid sampling a transitioning frame or
-- acquiring a vendor module as a side effect of a diagnostics request.
function Contract.GetSizingStatus(db)
    local version = _G.OpenMap and _G.OpenMap.version
    if observed and observed.db == db and observed.version == version and observed.map == _G.WorldMapFrame then
        return (observed.confirmed and "observed-" or "pending-") .. observed.rule
    end
    if disputedDB == db and disputedVersion == version then return "conflicting" end
    local rule = ReviewedWidthRule(db)
    if DeclaresWidthMode(db) then return rule and "setting-" .. rule or "invalid-setting" end
    return rule and "legacy-" .. rule or "unconfirmed"
end

function Contract.GetWindowSidebarWidth(map, db, tick)
    local reviewed = ReviewedWidthRule(db)
    if lastRule ~= reviewed then
        observed, disputedDB, disputedVersion, lastRule = nil, nil, nil, reviewed
    end
    if DeclaresWidthMode(db) and not reviewed then return end
    if not map or type(map.IsShown) ~= "function" or type(map.IsMaximized) ~= "function"
        or (map.IsForbidden and map:IsForbidden()) or map:IsMaximized() then
        observed = nil
        return
    end
    local size = db.windowSize
    local version = _G.OpenMap.version
    local disputed = disputedDB == db and disputedVersion == version
    local visible = map:IsShown() and (not map.IsVisible or map:IsVisible())
    local log = map.QuestLog
    local pane, layoutWidth = 0, nil
    if log and type(log.IsShown) ~= "function" then observed = nil; return end
    if log and log:IsShown() then
        if IsFiniteNumber(map.questLogWidth) and map.questLogWidth > 0 then layoutWidth = map.questLogWidth end
        pane = type(log.GetWidth) == "function" and log:GetWidth()
        if not IsFiniteNumber(pane) or pane <= 0 then pane = layoutWidth end
        if not pane then observed = nil; return end
    end
    if not visible or not size then
        observed = nil
        if not size and reviewed and not disputed then return reviewed == "body" and (layoutWidth or pane) or 0 end
        return
    end
    local width, height = map:GetWidth(), map:GetHeight()
    if not IsFiniteNumber(width) or width <= 0 or not IsFiniteNumber(height)
        or height <= 0 or math.abs(height - size[2]) > .5 then observed = nil; return end
    local delta = width - size[1]
    local outer = math.abs(delta) <= .5
    -- On Forever 71139 the widget can be 330 while the provider reserves 333.
    -- A stale layout hint must also yield to a matching current widget width.
    if layoutWidth and math.abs(delta - layoutWidth) < math.abs(delta - pane) then pane = layoutWidth end
    local body = math.abs(delta - pane) <= .5
    if pane == 0 then
        if outer and reviewed and not disputed then observed = nil; return 0 end
        -- With the log collapsed both rules look identical. Only a previous
        -- visible observation can distinguish them for an unfamiliar build.
        if outer and log and observed and observed.confirmed and observed.map == map
            and observed.db == db and observed.version == version then
            observed.collapsed = true
            return 0
        end
        observed = nil
        return
    end
    if outer == body then
        if reviewed then disputedDB, disputedVersion = db, version end
        observed = nil
        return
    end
    local rule = outer and "outer" or "body"
    -- A preference change can precede the vendor's resize by several
    -- ticks. Never learn the old width convention over an explicit switch.
    if DeclaresWidthMode(db) and reviewed ~= rule then
        observed = nil
        return
    end
    if reviewed == rule then
        if disputed then disputedDB, disputedVersion = nil, nil end
        observed = nil
        return outer and 0 or pane
    end
    if reviewed then disputedDB, disputedVersion = db, version end
    if not observed or observed.map ~= map or observed.db ~= db or observed.version ~= version
        or observed.collapsed or observed.rule ~= rule or observed.pane ~= pane or (not observed.confirmed and
            (observed.savedWidth ~= size[1] or observed.savedHeight ~= size[2])) then
        observed = nil
        if tick then
            observed = {map=map, db=db, version=version, rule=rule, pane=pane,
                savedWidth=size[1], savedHeight=size[2]}
        end
    elseif tick then
        observed.confirmed = true
    end
    if observed and observed.confirmed then return outer and 0 or pane end
end

-- Return the confirmed width convention ("body" or "outer") when known for the
-- current map/db pair so workspace snapshots survive future unreviewed tags.
function Contract.GetConfirmedWidthRule(map, db)
    if not map or type(db) ~= "table" or not _G.OpenMap then return nil end
    if Contract.GetWindowSidebarWidth(map, db) == nil then return nil end
    local version = _G.OpenMap.version
    if observed and observed.confirmed and observed.map == map
        and observed.db == db and observed.version == version then
        return observed.rule
    end
    local reviewed = ReviewedWidthRule(db)
    if reviewed and not (disputedDB == db and disputedVersion == version) then
        return reviewed
    end
end

function Contract.CanRestoreSnapshotSize(db, snapshot)
    if snapshot.version ~= _G.OpenMap.version then return false end
    if not DeclaresWidthMode(db) then return true end
    local rule = ReviewedWidthRule(db)
    return rule ~= nil and rule == snapshot.widthRule
        and not (disputedDB == db and disputedVersion == snapshot.version)
end

function Contract.GetSidebarWidthForRule(map, rule)
    if (rule ~= "body" and rule ~= "outer") or not map
        or type(map.IsShown) ~= "function" or type(map.IsMaximized) ~= "function"
        or (map.IsForbidden and map:IsForbidden()) or map:IsMaximized() then
        return nil
    end
    if rule == "outer" then return 0 end
    local log = map.QuestLog
    if log and type(log.IsShown) ~= "function" then return nil end
    if not log or not log:IsShown() then return 0 end
    local layoutWidth = IsFiniteNumber(map.questLogWidth) and map.questLogWidth > 0 and map.questLogWidth or nil
    local pane = type(log.GetWidth) == "function" and log:GetWidth()
    if not IsFiniteNumber(pane) or pane <= 0 then pane = layoutWidth end
    return layoutWidth or pane
end

-- OpenMap 0.8.19 uses MIN_W + LogWidth() for both grip modes.
-- Only the width written back to windowSize depends on widenForLog.
function Contract.GetMinimumWindowWidth(map, db, sidebar)
    if DeclaresWidthMode(db) and sidebar == 0 then
        sidebar = Contract.GetSidebarWidthForRule(map, "body") or sidebar
    end
    return 480 + sidebar
end

local function ValidOpenMapWindowSchema(db, requireWindowFields)
    if type(db) ~= "table" then return false end
    if db.windowScale ~= nil or requireWindowFields then
        if not IsFiniteNumber(db.windowScale) or db.windowScale <= 0 then return false end
    end
    local win = db.window
    if win ~= nil and win ~= false then
        if type(win) ~= "table" or type(win[1]) ~= "string" or type(win[2]) ~= "string"
            or not IsFiniteNumber(win[3]) or not IsFiniteNumber(win[4]) then
            return false
        end
    end
    local size = db.windowSize
    if size ~= nil and size ~= false then
        if type(size) ~= "table" or not IsFiniteNumber(size[1]) or not IsFiniteNumber(size[2])
            or size[1] <= 0 or size[2] <= 0 then
            return false
        end
    end
    return true
end

-- Read-only contract check (safe for diagnostics; never calls GetModule).
-- Uses OpenMapAPI.major == 1 (OpenMap's documented semver boundary) and
-- version >= 4 plus runtime OpenMapDB.worldmap schema validation instead of
-- pinning exact patch strings.
function Contract.InspectOpenMapContract()
    local namespace, api = _G.OpenMap, _G.OpenMapAPI
    if type(namespace) ~= "table" or type(namespace.GetModule) ~= "function"
        or type(api) ~= "table" then return "absent" end
    if api.major ~= 1 then return "unsupported-major" end
    if not IsFiniteNumber(api.version) or api.version < 4 then return "unsupported-api" end
    local db = type(_G.OpenMapDB) == "table" and _G.OpenMapDB.worldmap
    if type(db) ~= "table" then return "schema-mismatch" end
    if db.enabled == false then return "disabled" end
    if not ValidOpenMapWindowSchema(db) then return "schema-mismatch" end
    return "ok"
end

function Contract.GetOpenMapWorldMapModule()
    if Contract.InspectOpenMapContract() ~= "ok" then return end
    local namespace = _G.OpenMap
    local ok, module = pcall(namespace.GetModule, namespace, "worldmap")
    local db = ok and type(module) == "table" and module.db
    if type(db) ~= "table" or db.enabled == false or db ~= _G.OpenMapDB.worldmap
        or not ValidOpenMapWindowSchema(db) then return end
    windowModule = module
    return module, db
end

-- In OpenMap API v1.6 multiple addons can hold the compact window. Read the
-- vendor's current aggregate state so one holder cannot release another.
function Contract.IsWindowHeld()
    local api = _G.OpenMapAPI
    if type(api) ~= "table" or type(api.IsWindowHeld) ~= "function" then return false end
    local ok, held = pcall(api.IsWindowHeld)
    return not ok or (issecretvalue and issecretvalue(held)) or held ~= false
end

-- The vendor's window placement is independent of its stitched map camera.
function Contract.GetOpenMapWindowModule()
    if not API.IsForeverClient() then return nil, nil, "unavailable" end
    if API.GetExternalMapOwner() ~= "OpenMap" then return nil, nil, "owner" end
    local module, db = Contract.GetOpenMapWorldMapModule()
    if not module or not ValidOpenMapWindowSchema(db, true) then return nil, nil, "contract" end
    if DeclaresWidthMode(db) and type(db.widenForLog) ~= "boolean" then return nil, nil, "contract" end
    if module.enabled == false then return nil, nil, "disabled" end
    if Contract.IsWindowHeld() then return nil, nil, "owner" end
    if type(module.MoveAnyOn) == "function" and module.MoveAnyOn() then return nil, nil, "owner" end
    -- OpenMap 0.8.15 leaves Blizzard's battleground/arena anchors alone.
    if IsInInstance then
        local inside, kind = IsInInstance()
        if inside and (kind == "pvp" or kind == "arena") then return nil, nil, "blizzard" end
    end
    if type(module.Skipped) == "function" and module.Skipped("WindowPlace") then return nil, nil, "blizzard" end
    return module, db
end
