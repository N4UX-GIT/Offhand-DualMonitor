-- Synthetic ownership/settings regression. Native rendering and taint need live QA.
local owner, combat, gamepad, stitched, disabled = nil, false, false, true, false
local map = {scale=1, workspace=true}
function map:GetScale() return self.scale end
function map:GetEffectiveScale() return self.scale * .8 end
function map:GetWidth() return 1000 end
function map:GetHeight() return 800 end
function map:IsMaximized() return self.maximized end
function map:IsForbidden() return self.forbidden end
function map:IsShown() return true end
function map:IsVisible() return true end
function map:GetLeft() return self.point and self.point[4] or (self.workspace and 0 or 1100) / self.scale end
function map:GetTop() return self.point and self.point[5] or 900 / self.scale end
function map:GetPoint() return "TOPLEFT",UIParent,"BOTTOMLEFT",self:GetLeft(),self:GetTop() end
function map:GetNumPoints() return 1 end
function map:ClearAllPoints() self.point=nil end
function map:SetPoint(...) self.point={...} end
function map:SetScale(value) self.scale=value end
WorldMapFrame = map
UIParent = {GetEffectiveScale=function() return .8 end,GetWidth=function() return 3048 end,GetHeight=function() return 1800 end}
InCombatLockdown = function() return combat end
local metrics = {isSpanned=true,workspaceLeft=0,workspaceRight=1024,workspaceBottom=0,workspaceTop=1000,
    workspaceWidth=1024,workspaceHeight=1000,gameLeft=1024,gameRight=3048,gameBottom=0,
    gameTop=1800,gameWidth=2024,gameHeight=1800}
local addon = {isForever=true, db={enabled=true,workspaceMapScale=1,mainMapScale=1},
    CanvasCompatibility={GetWorldMapExternalOwner=function() return owner end},
    IsGamepadUIEnabled=function() return gamepad end,
    Viewport={GetMetrics=function() return metrics end},
    Canvas={IsFrameOnWorkspace=function() return map.workspace end}}
local applies = 0
assert(loadfile("Core/CanvasCompatibility.lua"))("Offhand", addon)
dofile("tests/support/core-bridges.lua").Load(addon, {"Bridges/OpenMap/Data.lua", "Bridges/OpenMap/Contract.lua", "Bridges/OpenMap/Recovery.lua", "Bridges/OpenMap/Map.lua", "Bridges/OpenMap/Init.lua"})
addon.CanvasCompatibility.GetWorldMapExternalOwner = function() return owner end
function addon.Canvas:ConfigureWorldMap()
    applies = applies + 1
    map.scale = addon.db[map.workspace and "workspaceMapScale" or "mainMapScale"]
end
assert(loadfile("Core/MapScale.lua"))("Offhand", addon)
local scale = addon.MapScale
assert(scale:Set(.75) and addon.db.workspaceMapScale==.75 and applies==1)
map.workspace=false
assert(scale:Set(1.25) and addon.db.mainMapScale==1.25 and addon.db.workspaceMapScale==.75)
assert(not scale:Set(0/0) and not scale:Set(math.huge) and not scale:Set("1.5"))

local ownerDB = {enabled=true,windowScale=1,window={"TOPLEFT","TOPLEFT",100,-100},windowSize={1000,800}}
local ownerApplies = 0
local module = {db=ownerDB, Refresh=function() error("scale must not rebuild data providers") end}
function module:WindowOptions(options, get, set, off)
    options.windowScale = {min=.5,max=1.6,step=.05,
        disabled=function() return off() or disabled end,
        set=function(info, value)
            assert(info[1]=="windowScale")
            set(info,value)
            map.scale=ownerDB.windowScale
            ownerApplies=ownerApplies+1
        end}
end
OpenMap = {version="v0.7.5-beta",GetModule=function(_, name) assert(name=="worldmap"); return module end}
OpenMapDB = {worldmap=ownerDB}
OpenMapAPI = {major=1,version=4,IsStitched=function() return stitched end}
owner="OpenMap"
map.workspace=true
-- Stale native positions cannot choose the side for an externally owned map.
addon.db.savedMainPositions={WorldMapFrame={}}
local anchor, size = ownerDB.window, ownerDB.windowSize
assert(scale:GetState().max==1.6 and scale:Set(1.5))
assert(not scale:GetState().sideTitleKey, "OpenMap has its own scale setting")
assert(map.scale==1.5 and ownerDB.windowScale==1.5 and applies==2)
assert(ownerDB.window==anchor and ownerDB.windowSize==size)
assert(scale:Set(2.5) and ownerDB.windowScale==1.6)
assert(scale:Set("AUTO") and math.abs(ownerDB.windowScale-1)<.0001 and math.abs(map.scale-1)<.0001)
assert(scale:GetState().autoFit and addon.API.AutoFitsMapOnTransfer("OpenMap"))
assert(not addon.API.AutoFitsMapOnTransfer("Mapster"))
map.workspace=false
assert(scale:GetState().autoFit, "OpenMap transfer mode should cover both displays")
map.workspace=true
assert(addon.db.workspaceMapScale==.75 and addon.db.mainMapScale==1.25,
    "OpenMap action changed an inactive native preference")

local function Refuses()
    local oldScale, count = ownerDB.windowScale, ownerApplies
    assert(not scale:GetState().available and not scale:Set(1.2))
    assert(ownerDB.windowScale==oldScale and ownerApplies==count)
end
combat=true; Refuses(); combat=false
gamepad=true; Refuses(); gamepad=false
map.maximized=true; Refuses(); map.maximized=false
map.forbidden=true; Refuses(); map.forbidden=false
disabled=true; Refuses(); disabled=false
-- OpenMap's windowScale applies on non-stitched windowed maps too (e.g. Forever map 2521).
stitched=false
assert(scale:GetState().available and scale:Set(1.15) and ownerDB.windowScale==1.15 and map.scale==1.15,
    "OpenMap windowScale must stay available on non-stitched windowed maps")
stitched=true
ownerDB.enabled=false; Refuses(); ownerDB.enabled=true
addon.db.enabled=false; Refuses(); addon.db.enabled=true
OpenMapAPI.major=2; Refuses(); OpenMapAPI.major=1
module.MoveAnyOn=function() return true end; Refuses(); module.MoveAnyOn=nil
OpenMapAPI.version=3; Refuses(); OpenMapAPI.version=4
OpenMapDB.worldmap={}; Refuses(); OpenMapDB.worldmap=ownerDB
-- 0.8.19 can reset to Blizzard dimensions on a restored-window login.
-- Both the scale slider and Auto-Fit must work without a saved width.
do
    local priorDefaults, priorAPI = module.defaults, OpenMapAPI.version
    module.defaults = {widenForLog=false}
    local oldScale, oldAuto = ownerDB.windowScale, addon.db.externalMapAutoFitOwner
    OpenMap.version, OpenMapAPI.version = "v0.8.19", 7
    map.QuestLog = {shown=true, IsShown=function(self) return self.shown end, GetWidth=function() return 330 end}
    map.questLogWidth = 333
    for _, widen in ipairs({false,true}) do
        ownerDB.widenForLog, ownerDB.windowSize = widen, false
        assert(scale:GetState().available and scale:Set(.85) and ownerDB.windowScale == .85)
        assert(scale:Set("AUTO") and scale:GetState().autoFit and ownerDB.windowSize == false)
        ownerDB.windowSize = {widen and 667 or 1000,800}
        assert(scale:GetState().available)
        ownerDB.widenForLog = not widen
        for i=1,3 do addon.Bridges:Refresh("tick") end
        Refuses() -- stale dimensions from the previous mode cannot override the switch
        map.QuestLog.shown = false
        ownerDB.windowSize = {1000,800}
        assert(scale:GetState().available)
        map.QuestLog.shown = true
    end
    ownerDB.widenForLog = "false"
    Refuses()
    map.QuestLog, map.questLogWidth, ownerDB.widenForLog = nil, nil, nil
    ownerDB.window, ownerDB.windowSize, ownerDB.windowScale = anchor, size, oldScale
    map.scale, addon.db.externalMapAutoFitOwner = oldScale, oldAuto
    module.defaults, OpenMapAPI.version = priorDefaults, priorAPI
end
-- An unknown provider uses a partial-width quest pane. Even a numeric
-- setting invokes the owner's Apply, so it must pass the sizing guard.
OpenMap.version="v0.9.0-test"
ownerDB.windowSize={840,800}
map.QuestLog={IsShown=function() return true end, GetWidth=function() return 320 end}
local savedAnchor, savedSize = ownerDB.window, ownerDB.windowSize
for i=1,2 do addon.Bridges:Refresh("tick") end
Refuses()
assert(ownerDB.window==savedAnchor and ownerDB.windowSize==savedSize
    and savedSize[1]==840 and savedSize[2]==800)
map.QuestLog, ownerDB.windowSize = nil, size
-- Future patch & additive API version within major 1 continue working
OpenMap.version="v0.8.14"; OpenMapAPI.version=5
addon.db.externalMapAutoFitOwner = "AUTO"
assert(scale:GetState().autoFit and addon.API.AutoFitsMapOnTransfer("OpenMap"),
    "default AUTO transfer fitting must apply to the active external map owner")
assert(not addon.API.AutoFitsMapOnTransfer("Mapster"))
assert(scale:Set(1.1) and ownerDB.windowScale==1.1)
assert(addon.db.externalMapAutoFitOwner == false and not scale:GetState().autoFit and not addon.API.AutoFitsMapOnTransfer("OpenMap"),
    "choosing a numeric scale must cancel OpenMap transfer fitting")
OpenMap.version="v0.7.5-beta"; OpenMapAPI.version=4
for _, name in ipairs({"MoveAny","LeatrixMaps","ClassicUIForever"}) do owner=name; Refuses() end
owner="OpenMap"
map.workspace=false
map.point=nil
OpenMap.version="v0.8.6"
assert(scale:Set(1.2) and ownerDB.windowScale==1.2)
OpenMap.version="v0.8.7"
assert(scale:Set("AUTO") and ownerDB.windowScale==1.6,
    "Mainhand auto fit did not use the current owner's side and range")
OpenMap.version="v0.8.10"
assert(scale:Set(1.25) and ownerDB.windowScale==1.25 and map:GetScale()==1.25)
owner="ClassicUIForever"; Refuses(); owner="OpenMap"
ownerDB.mapFpsCap = 24
GetCVar = function(name) assert(name == "maxFPS"); return "24" end
local diagnostics = addon.CanvasCompatibility.GetDiagnostics(false)
assert(diagnostics:find("OpenMap=v0.8.10 | MapFPSCap=24 | maxFPS=24 | OpenMapWindow=saved", 1, true))
assert(not addon.CanvasCompatibility.GetDiagnostics(true):find("MapFPSCap=", 1, true),
    "map performance settings belong in detailed diagnostics")
local callbacks, timers, observed = {}, {}, {}
local card = {visible=false, IsVisible=function(self) return self.visible end}
EventRegistry = {RegisterCallback=function(_, event, callback, listener)
    assert(listener == card)
    callbacks[event] = callback
end}
C_Timer = {After=function(delay, callback)
    assert(delay == 0)
    table.insert(timers, callback)
end}
scale:ObserveMapChanges(card, function() table.insert(observed, scale:GetState().available) end)
scale:OnMapDrop()
callbacks.WorldMapOnShow()
assert(#timers == 0)
card.visible = true
stitched = false
callbacks["MapCanvas.MapSet"]()
scale:OnMapDrop()
callbacks.WorldMapMinimized()
assert(#timers == 1)
stitched = true
table.remove(timers, 1)()
assert(observed[1] == true)
callbacks.WorldMapMaximized()
card.visible = false
table.remove(timers, 1)()
assert(#observed == 1)
card.visible = true
callbacks.WorldMapOnHide()
map.maximized = true
table.remove(timers, 1)()
assert(observed[2] == false)
map.maximized = false

-- Forever Gamepad MapScale delegation: allows scaling when Mainhand approves (stock or gamepadNative OpenMap),
-- and refuses cleanly when OpenMap is not yielding or MapScale is locked in combat.
do
    local gpCalls = {}
    local gpScale, gpAuto, gpCan = 1.0, false, true
    addon.Mainhand = {
        CanScaleForeverGamepadWorldMap = function() return gpCan end,
        GetForeverGamepadWorldMapScaleState = function()
            return { value = gpScale, autoFit = gpAuto, workspace = true, min = 0.50, max = 2.50, step = 0.01 }
        end,
        SetForeverGamepadWorldMapScale = function(_, value)
            gpCalls[#gpCalls + 1] = value
            if value == "AUTO" then
                gpAuto = true
                gpScale = 1.42
            else
                gpAuto = false
                gpScale = value
            end
            return true
        end,
    }
    gamepad = true
    owner = nil
    local st = scale:GetState()
    assert(st.available and st.owner == nil and st.gamepad and st.max == 2.50 and st.value == 1.0)
    assert(not st.sideTitleKey, "Gamepad uses one shared scale")
    local prevOwnerScale = ownerDB.windowScale
    assert(scale:Set(1.35) and gpCalls[1] == 1.35 and not scale:GetState().autoFit and scale:GetState().value == 1.35)
    assert(scale:Set("AUTO") and gpCalls[2] == "AUTO" and scale:GetState().autoFit and scale:GetState().value == 1.42)
    assert(ownerDB.windowScale == prevOwnerScale and addon.db.workspaceMapScale == .75 and addon.db.mainMapScale == 1.25,
        "Gamepad MapScale delegation must not overwrite OpenMap or keyboard map scales")
    gpCan = false
    assert(not scale:GetState().available and not scale:Set(1.10))
    gamepad = false
    addon.Mainhand = nil
end

print("PASS: map settings route by active side/owner, refresh on map transitions and enforce scale guards")
