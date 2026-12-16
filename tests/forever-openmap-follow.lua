local base = arg[1] or "."
local combat, mouse, onWorkspace = false, false, true
local px, py, cx, cy, zoom = 0.5, 0.4, 0.5, 0.4, 20
local moves, version, owner = 0, "v0.8.13", "OpenMap"
local zone, positionReads, playerReads = 1455, 0, 0
local glide
local function advanceCamera(elapsed)
    if not glide then return end
    glide.elapsed = glide.elapsed + elapsed
    if glide.elapsed >= 0.4 then
        cx, cy = glide.u, glide.v
        glide = nil
    else
        local fraction = glide.elapsed / 0.4
        cx = glide.x + fraction * (glide.u - glide.x)
        cy = glide.y + fraction * (glide.v - glide.y)
    end
end
C_AddOns = {GetAddOnMetadata = function() return version end}
InCombatLockdown = function() return combat end
IsInInstance = function() return false end
IsMouseButtonDown = function() return mouse end
C_Map = {
    GetBestMapForUnit = function() positionReads = positionReads + 1; return zone end,
    GetPlayerMapPosition = function()
        playerReads = playerReads + 1
        positionReads = positionReads + 1
        return {GetXY = function() return px, py end}
    end,
}
OpenMapAPI = {
    major = 1, IsStitched = function() return true end,
    GetView = function() return cx, cy, zoom end,
    WorldFromMap = function(id, x, y) assert(id == zone); return x, y end,
    ShowWorld = function(u, v, ...)
        assert(select("#", ...) == 0, "follow must retain the wheel zoom")
        glide = {x = cx, y = cy, u = u, v = v, elapsed = 0}
        moves = moves + 1
        return true
    end,
}
local addon = {isForever = true, db = {}, CanvasCompatibility = {GetWorldMapExternalOwner = function() return owner end},
    Viewport = {GetMetrics = function() return {isSpanned = true} end},
    Canvas = {IsFrameOnWorkspace = function() return onWorkspace end}}
assert(loadfile(base .. "/Core/CanvasForeverMap.lua"))("Offhand", addon)
dofile(base .. "/tests/support/core-bridges.lua").Load(addon, {"Bridges/OpenMap/Data.lua", "Bridges/OpenMap/Contract.lua", "Bridges/OpenMap/Recovery.lua", "Bridges/OpenMap/Map.lua", "Bridges/OpenMap/Init.lua"})
local map = {IsMouseOver = function() return true end}
local state = {}
local function sample() addon.CanvasForeverMap.UpdateExternalMapFollow(map, state) end
local function tick()
    sample()
    advanceCamera(0.5)
end
tick()
assert(state.u == nil and positionReads == 0, "a missing preference must leave camera follow off")
addon.db.followPlayerWithOpenMap = true
tick()
zone, px = 1426, 0.53
tick()
assert(moves == 1 and cx == px)
zoom, px = 40, 0.54
tick(); tick(); tick()
assert(moves == 2 and cx == px and zoom == 40)
cx = 0.75
tick()
assert(moves == 2, "leave a browsed-away view alone")
cx = px
tick()
mouse, px = true, 0.56
tick()
mouse = false
tick()
assert(moves == 2)
cx = px
tick()
combat, px = true, 0.57
local readsBeforeCombat = positionReads
tick()
assert(positionReads == readsBeforeCombat and moves == 2, "combat suspends camera writes and player reads")
combat, onWorkspace = false, false
cx = px
tick()
assert(state.u == nil)
onWorkspace, version = true, "v0.8.14"
tick()
assert(state.u == px, "future OpenMap patch versions on OpenMapAPI major 1 must keep following")
OpenMapAPI.major = 2
tick()
assert(state.u == nil, "breaking OpenMapAPI major version must stand down follow")
OpenMapAPI.major, owner = 1, "MoveAny"
tick()
assert(state.u == nil)
owner = "OpenMap"
tick()
assert(state.u == px, "recenter resumes following")
addon.db.followPlayerWithOpenMap = false
local readsBeforeDisable = positionReads
tick()
assert(state.u == nil and positionReads == readsBeforeDisable and moves == 2,
    "disabling follow clears its tracking state without touching OpenMap or player coordinates")
addon.db.followPlayerWithOpenMap = true
issecretvalue = function(value) return value == zone end
tick()
assert(state.u == nil and moves == 2, "skip restricted positions")

-- Use the checkbox contributed to the Forever map card. A preference loaded
-- from disk and a fresh click are different when the camera is off-center.
issecretvalue = nil
local follow = addon.Bridges:Get("OpenMap"):GetSettingsContributions("map")[3]
assert(follow.id == "openmap.follow" and follow.shown())
follow.set(false)
tick()
cx, cy = 0.15, 0.3
combat = true
local movesBeforeEnable, readsBeforeEnable = moves, positionReads
follow.set(true)
assert(follow.get(), "checking the map card must store the preference")
tick()
assert(moves == movesBeforeEnable and positionReads == readsBeforeEnable,
    "wait for an eligible sample when the checkbox is enabled in combat")
follow.set(false)
combat = false
tick()
assert(moves == movesBeforeEnable and positionReads == readsBeforeEnable,
    "unchecking a pending activation must cancel the recenter")

combat = true
follow.set(true)
tick()
assert(positionReads == readsBeforeEnable and moves == movesBeforeEnable)
combat = false
px, py = 0, 0
tick()
assert(moves == movesBeforeEnable, "wait for a valid player position before centering")
px, py = 0.6, 0.4
sample()
assert(moves == movesBeforeEnable + 1 and cx == 0.15 and cy == 0.3,
    "the first eligible sample must request an off-center glide")
advanceCamera(0.2)
assert(cx > 0.15 and cx < px, "the vendor camera moves between Offhand samples")
advanceCamera(0.3)
tick()
assert(cx == px and cy == py and zoom == 40 and moves == movesBeforeEnable + 1,
    "a settled recenter must retain zoom and avoid repeat camera writes")
cx = 0.78
tick(); tick()
assert(cx == 0.78 and moves == movesBeforeEnable + 1, "panning away must still pause following")
follow.set(false)
follow.set(true)
tick()
assert(cx == px and moves == movesBeforeEnable + 2,
    "turning follow off and back on between samples explicitly recenters a browsed view")

combat = true
local movesBeforeCombat, readsBeforeMovement = moves, positionReads
px = px + 0.05
tick(); tick()
assert(positionReads == readsBeforeMovement and moves == movesBeforeCombat,
    "tracking does not read the player or request camera movement during combat")
combat = false
tick()
assert(cx == px and moves == movesBeforeCombat + 1,
    "when the camera stayed put, resume following the player who moved during combat")
combat = true
cx, px = 0.18, px + 0.05
zoom = zoom / 2
tick()
combat = false
tick(); tick()
assert(cx == 0.18 and moves == movesBeforeCombat + 1, "preserve a view panned and zoomed during combat")

-- Start an explicit recenter just before a dungeon transition. Exercise
-- both sides of each pull, even while the map remains visible on Offhand.
local inParty = true
IsInInstance = function() return inParty, inParty and "party" or "none" end
for _, patch in ipairs({"v0.8.17", "v0.8.18", "v0.8.19"}) do
    version = patch
    follow.set(false)
    follow.set(true)
    local beforeReads, beforeMoves = positionReads, moves
    for pull = 1, 10 do
        for _, fighting in ipairs({false, true, false}) do
            combat = fighting
            px = px + .001
            tick()
        end
    end
    assert(positionReads == beforeReads and moves == beforeMoves,
        "Offhand follow sampled player position or requested a camera move in a dungeon")
    local reads, requests, enabled = addon.Bridges:CallMap(owner, "GetFollowDiagnostics")
    assert(enabled and reads == playerReads and requests == moves, "follow counters drifted from actual calls")
    inParty = false
    tick()
    assert(moves == beforeMoves + 1 and positionReads > beforeReads,
        "positive control: pending recenter must run when outdoor tracking becomes eligible")
    inParty = true
end
print("PASS: Offhand follow makes no player position reads or glide requests in simulated party instances")
print("PASS: OpenMap checkbox, camera glide, combat resumption, zone transition, wheel zoom, browsing and ownership")
