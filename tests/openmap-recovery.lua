-- One-shot owner-coordinated recovery, including mixed-height physical voids.
local addon = {isForever=true, db={enabled=true}, L=setmetatable({}, {__index=function(_, key) return key end})}
local owner, combat, gamepad, held = "OpenMap", false, false, false
assert(loadfile("Core/CanvasCompatibility.lua"))("Offhand", addon)
addon.CanvasCompatibility.GetWorldMapExternalOwner=function() return owner end
addon.IsGamepadUIEnabled = function() return gamepad end
InCombatLockdown = function() return combat end
IsMouseButtonDown = function() return held end
CreateFrame = function() error("recovery must not install frames or hooks") end
C_Timer = setmetatable({}, {__index=function() error("recovery must not schedule work") end})
UIParent = {GetEffectiveScale=function() return .8 end, GetWidth=function() return 3000 end,
    GetHeight=function() return 2200 end}
local metrics = {isSpanned=true, gameLeft=1500, gameRight=3000, gameBottom=800, gameTop=2200}
addon.Viewport = {GetMetrics=function() return metrics end}
local db = {enabled=true, windowScale=.5, windowSize={1100,700}, window={"TOPLEFT","TOPLEFT",120,60}, unrelated=true}
local module = {db=db}
OpenMapDB = {worldmap=db}
OpenMap = {version="v0.7.5-beta", GetModule=function(_, name) assert(name=="worldmap"); return module end}
OpenMapAPI = {major=1,version=4,IsStitched=function() return true end}
local writes, fail = 0, false
local map = {point={"TOPLEFT", UIParent, "TOPLEFT",120,60}, shown=true, maximized=false, forbidden=false,
    scale=.5, width=1100, height=700}
WorldMapFrame = map
function map:IsShown() return self.shown end
function map:IsVisible() return self.shown end
function map:IsMaximized() return self.maximized end
function map:IsForbidden() return self.forbidden end
function map:GetEffectiveScale() return self.scale * UIParent:GetEffectiveScale() end
function map:GetScale() return self.scale end
function map:SetScale(value) self.scale=value end
function map:SetSize(w,h) self.width,self.height=w,h end
function map:GetWidth() return self.width end
function map:GetHeight() return self.height end
function map:GetNumPoints() return self.point and 1 or 0 end
function map:GetPoint() return unpack(self.point) end
function map:GetTop() return self.point[3]=="BOTTOMLEFT" and self.point[5] or 4460 end
function map:GetLeft() return self.point[1]=="TOP" and self.point[4]-self.width/2 or self.point[4] end
function map:ClearAllPoints() writes=writes+1; self.point=nil end
function map:SetPoint(point, relative, relativePoint, x, y)
    writes=writes+1
    if fail then fail=false; error("simulated root writer rejection") end
    self.point={point, relative, relativePoint, x, y}
    -- Model OpenMap's post-hook: a foreign root write loses to the owner's save.
    local saved=not self.vendorDragging and db.window
    if saved then self.point={saved[1], UIParent, saved[2], saved[3], saved[4]} end
end
dofile("tests/support/core-bridges.lua").Load(addon, {"Bridges/OpenMap/Data.lua", "Bridges/OpenMap/Contract.lua", "Bridges/OpenMap/Recovery.lua", "Bridges/OpenMap/Map.lua", "Bridges/OpenMap/Init.lua"})
assert(writes==0, "loading recovery changed the map")
local recovery=addon.API.GetBridgeNamespace("OpenMap").Recovery
local oldSize, oldScale = db.windowSize, db.windowScale
assert(recovery:Run())
assert(db.window[1]=="TOP" and db.window[2]=="BOTTOMLEFT"
    and db.window[3]==4500 and db.window[4]==4352, "scaled Mainhand anchor is wrong")
assert(map:GetTop()*.5==2176 and (map:GetLeft()+550)*.5==2250,
    "title was put in the physical void instead of Mainhand")
assert(db.windowSize==oldSize and db.windowScale==oldScale and db.unrelated,
    "recovery reset unrelated vendor settings")
map:SetPoint("CENTER",UIParent,"CENTER",0,0)
assert(map.point[4]==4500, "the owner's ordinary reopen/restore must keep the recovered save")

local function Refuses(reason)
    local prior, count=db.window, writes
    local ok, why=recovery:Run()
    assert(not ok and why==reason)
    assert(db.window==prior and writes==count, "ineligible recovery mutated state")
end
combat=true; Refuses("combat"); combat=false
gamepad=true; Refuses("gamepad"); gamepad=false
held=true; Refuses("busy"); held=false
addon.isForever=false; Refuses("unavailable"); addon.isForever=true
addon.db.enabled=false; Refuses("disabled"); addon.db.enabled=true
for _, value in ipairs({"MoveAny", "ClassicUIForever", "LeatrixMaps"}) do owner=value; Refuses("owner") end
owner="OpenMap"
OpenMapAPI.major=2; Refuses("contract"); OpenMapAPI.major=1
OpenMapAPI.version=3; Refuses("contract"); OpenMapAPI.version=4
OpenMapAPI.version=0/0; Refuses("contract"); OpenMapAPI.version=4
OpenMapAPI.IsStitched=function() return false end; assert(recovery:Run())
OpenMapAPI.IsStitched=function() return true end
OpenMapDB.worldmap={}; Refuses("contract"); OpenMapDB.worldmap=db
map.shown=false; Refuses("hidden"); map.shown=true
map.forbidden=true; Refuses("unavailable"); map.forbidden=false
map.maximized=true; Refuses("maximized"); map.maximized=false
db.windowScale=.6; Refuses("scale-mismatch"); db.windowScale=.5
db.windowSize={800,700}; Refuses("unavailable"); db.windowSize=oldSize
local valid=db.window; db.window={}; Refuses("contract"); db.window=valid
IsInInstance=function() return true, "arena" end; Refuses("blizzard")
IsInInstance=function() return true, "pvp" end; Refuses("blizzard")
IsInInstance=function() return true, "party" end; assert(recovery:Run()); IsInInstance=nil
module.Skipped=function(key) return key=="WindowPlace" end; Refuses("blizzard"); module.Skipped=nil
metrics.gameTop=700; Refuses("unavailable"); metrics.gameTop=2200
metrics.gameRight=0/0; Refuses("unavailable"); metrics.gameRight=3000
issecretvalue=function(value) return value==1500 end; Refuses("unavailable"); issecretvalue=nil
local getTop=map.GetTop
map.GetTop=function() error("unavailable geometry after root write") end
local prior=db.window; local priorPoint={unpack(map.point)}
assert(not recovery:Run() and db.window==prior, "failed recovery did not restore the owner's save")
map.GetTop=getTop
assert(map.point[1]==priorPoint[1] and map.point[4]==priorPoint[4], "failed recovery lost the old anchor")
fail=true; assert(not recovery:Run() and db.window==prior, "root write failure lost saved state")

-- Restored single-screen recovery and upper/left Mainhand use the live rectangle too.
metrics={isSpanned=false, gameLeft=0,gameRight=3000,gameBottom=0,gameTop=2200}
assert(recovery:Run() and db.window[3]==3000)
metrics={isSpanned=true, gameLeft=0,gameRight=1200,gameBottom=900,gameTop=2200}
assert(recovery:Run() and db.window[3]==1200)
OpenMap.version="v0.8.6"
metrics.workspaceLeft, metrics.workspaceRight = 1200, 3000
metrics.workspaceBottom, metrics.workspaceTop = 0, 1300
assert(recovery:Run(true))
assert(db.window[3]==4200 and db.window[4]==2552 and db.windowSize==oldSize and db.windowScale==oldScale)
map:SetPoint("CENTER",UIParent,"CENTER",0,0)
assert(map.point[4]==4200 and map.point[5]==2552,
    "OpenMap 0.8.6 must retain the saved Offhand anchor when it reapplies its position")
OpenMap.version="v0.8.7"
local transfers = 0
addon.Canvas = {RecordExternalPanelDrag=function(_, frame)
    if frame == map then transfers = transfers + 1 end
    return true
end}
metrics.workspaceBottom = 1160
local workspaceAnchor, before = db.window, writes
local fitted, fitReason = recovery:Run(true)
assert(not fitted and fitReason=="workspace-fit" and db.window==workspaceAnchor and writes==before)
metrics.workspaceBottom, metrics.isSpanned = 0, false
assert(not recovery:Run(true) and db.window==workspaceAnchor and writes==before)
assert(transfers == 0, "failed recovery must leave prior ownership intact")
metrics.isSpanned = true
local printed
addon.Print=function(_, text) printed=text end
assert(recovery:RunAndReport(true) and printed=="OPENMAP_WORKSPACE_DONE")
assert(transfers == 1, "successful workspace recovery must notify Canvas")
assert(recovery:RunAndReport() and printed=="OPENMAP_RECOVERY_DONE")
assert(transfers == 2, "successful Mainhand recovery must notify Canvas")
combat=true; recovery:RunAndReport(); assert(printed=="OPENMAP_RECOVERY_COMBAT")
combat=false

-- The later reviewed Forever releases maintain the same versioned DB contract
-- for both explicit placement and their own movement fader.
assert(loadfile("Core/CanvasForeverMap.lua"))("Offhand", addon)
local mapAdapter = addon.CanvasForeverMap
C_AddOns = {IsAddOnLoaded = function(name) return name == "OpenMap" end}
local workspace, refreshes = false, 0
addon.Canvas.IsFrameOnWorkspace=function(frame) return frame==map and workspace end
module.enabled = true
module.RefreshExtras = function() refreshes=refreshes+1 end
for _, version in ipairs({"v0.8.8", "v0.8.9", "v0.8.10", "v0.8.13", "v0.8.14", "v0.8.15", "v0.9.0"}) do
    OpenMap.version = version
    if version=="v0.9.0" then
        map.QuestLog = {IsShown=function() return true end, GetWidth=function() return 333 end}
        for i=1,2 do addon.Bridges:Refresh("tick") end
    end
    assert(recovery:Run(true), "compatible OpenMap version cannot move to Offhand: "..version)
    map:SetPoint("CENTER",UIParent,"CENTER",0,0)
    assert(map.point[4]==4200 and map.point[5]==2552
        and db.windowSize==oldSize and db.windowScale==oldScale,
        "the owner's placement must survive a vendor reapply: "..version)

    workspace, db.moveFade = true, .5
    local before = refreshes
    mapAdapter.UpdateMovementFade(map, true)
    assert(db.moveFade==0, "compatible OpenMap version kept its movement fade: "..version)
    workspace = false
    mapAdapter.UpdateMovementFade(map, true)
    assert(db.moveFade==.5 and refreshes==before+1,
        "leaving Offhand must restore the owner's fade: "..version)
end
-- Additive OpenMapAPI.version bump within major 1 stays compatible; major 2 stands down
OpenMapAPI.version = 5
assert(recovery:Run(true), "additive OpenMapAPI v1.5 bump must remain supported when schema matches")
OpenMapAPI.major = 2
Refuses("contract")
workspace = true
mapAdapter.UpdateMovementFade(map, true)
assert(db.moveFade==.5, "a breaking OpenMap major version must keep its movement fade")
OpenMapAPI.major, OpenMapAPI.version = 1, 4
map.QuestLog = nil

-- Native movement can be driven by another title surface, bypassing OpenMap's
-- Save callback. The next vendor panel pass must retain the released point.
local installedHooks = 0
hooksecurefunc = function(frame, method, callback)
    local original = frame[method]
    frame[method] = function(self, ...)
        original(self, ...)
        callback(self, ...)
    end
    installedHooks = installedHooks + 1
end
function map:StartMoving() end
function map:StopMovingOrSizing()
    if self.drop then self.point = self.drop end
end
OpenMap.version = "v0.8.13"
recovery:ObserveUserDrag(map)
recovery:ObserveUserDrag(map)
assert(installedHooks == 2, "drag observation must be installed once")
OpenMapAPI.IsStitched = function() return false end
IsMouseButtonDown = function() error("this script has no limited input access") end
local function Drag(drop)
    map:StartMoving()
    map.drop = drop
    map:StopMovingOrSizing()
end
local oldWrites = writes
metrics = {isSpanned=true, gameLeft=650, gameRight=3000, gameBottom=0, gameTop=2200,
    workspaceLeft=0, workspaceRight=650, workspaceBottom=0, workspaceTop=2200}
transfers = 0
assert(not recovery:IsDragging(map), "map must not report dragging before StartMoving")
map:StartMoving()
assert(recovery:IsDragging(map), "StartMoving must record active OpenMap drag")
map.drop = {"TOPLEFT", UIParent, "BOTTOMLEFT", 8, 779}
map:StopMovingOrSizing()
assert(not recovery:IsDragging(map), "StopMovingOrSizing must clear active OpenMap drag")
assert(db.window[1]=="TOPLEFT" and db.window[2]=="BOTTOMLEFT" and db.window[3]==8 and db.window[4]==779,
    "OpenMap v0.8.13 drag observation must sync third-party StartMoving/StopMoving drops into db.window")
assert(writes==oldWrites, "saving a drag must not reposition the native map")
map:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",19,1920)
assert(map.point[1]=="TOPLEFT" and map.point[3]=="BOTTOMLEFT" and map.point[4]==8 and map.point[5]==779,
    "an OpenMap reflow after Escape/M must keep the dropped anchor")
-- Also verify moving into Mainhand survives a reflow
Drag({"LEFT", nil, "LEFT", 1800, 312})
assert(db.window[1]=="LEFT" and db.window[2]=="LEFT" and db.window[3]==1800 and db.window[4]==312)
map:SetPoint("TOPLEFT",UIParent,"TOPLEFT",45,-50)
assert(map.point[1]=="LEFT" and map.point[3]=="LEFT" and map.point[4]==1800 and map.point[5]==312,
    "a Mainhand drop must also survive an OpenMap reflow")
local savedDrag = db.window
map.drop = {"LEFT", nil, "LEFT", 200, 312}
map:StopMovingOrSizing()
assert(db.window == savedDrag, "a native stop without a drag must not save")
owner = "MoveAny"
Drag({"LEFT", nil, "LEFT", 250, 312})
assert(db.window == savedDrag, "must yield to another map owner")
assert(transfers == 2, "only paired, completed OpenMap drops may report a transfer")
assert(db.windowSize==oldSize and db.windowScale==oldScale, "saving a drag must preserve scale and size")

-- Exercise the two vendor release sequences. OpenMap's own title suppresses
-- its Hold hook until after Save(). OneForAll records GetLeft/GetTop as soon
-- as StopMovingOrSizing returns. Both must save the final fitted geometry.
owner = "OpenMap"
OpenMap.version, OpenMapAPI.version = "v0.8.15", 5
metrics = {isSpanned=true, gameLeft=0, gameRight=1800, gameBottom=0, gameTop=1400,
    workspaceLeft=1800, workspaceRight=2500, workspaceBottom=300, workspaceTop=1300}
local function Position(left, top)
    local sc = map:GetScale()
    return {"TOPLEFT", UIParent, "BOTTOMLEFT", left / sc, top / sc}
end
local function BeginMainhand()
    map.scale, map.width, map.height = 1, 1100, 700
    db.windowScale, db.windowSize = 1, false
    map.point = Position(0, 1300)
    db.window = {"TOPLEFT", "BOTTOMLEFT", map.point[4], map.point[5]}
end
local function VendorDrag(mover, x, y)
    if mover == "OpenMap" then map.vendorDragging = true else map.ofaMoving = true end
    map:StartMoving()
    map.drop = Position(x, y)
    map.ofaMoving = nil
    map:StopMovingOrSizing()
    if mover == "OpenMap" then
        local p, _, r, dx, dy = map:GetPoint(1)
        db.window = {p,r,dx,dy}
        map.vendorDragging = nil
    else
        map.ofaSaved = {math.floor(map:GetLeft()+.5), math.floor(map:GetTop()+.5)}
    end
    -- Mimic later panel reflow with a foreign point, as on reopen.
    map:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",9999,9999)
    if mover == "OneForAll" then
        assert(math.abs(map:GetLeft()-map.ofaSaved[1])<=.5 and math.abs(map:GetTop()-map.ofaSaved[2])<=.5)
    end
end
for _, mover in ipairs({"OpenMap", "OneForAll"}) do
    BeginMainhand()
    addon.db.externalMapAutoFitOwner = false
    VendorDrag(mover,1800,1300)
    assert(map:GetScale()==1 and map:GetWidth()==1100 and map:GetLeft()==1800, "Auto Fit off must keep the release")
    VendorDrag(mover,0,1300)
    addon.db.externalMapAutoFitOwner = "OpenMap"
    VendorDrag(mover,1800,1300)
    local fit = (700-24)/1100
    assert(math.abs(map:GetScale()-fit)<.0001 and map:GetWidth()==1100 and db.windowSize==false)
    assert(map:GetLeft()*fit>=1800-.1 and (map:GetLeft()+1100)*fit<=2500+.1)
    VendorDrag(mover,1804,1296)
    assert(math.abs(map:GetLeft()*fit-1800)<1 and math.abs(map:GetTop()*fit-1300)<1,
        "an Auto-Fit drop near the workspace corner should snap and survive reopen")
    VendorDrag(mover,1812,1275)
    assert(math.abs(map:GetLeft()*fit-1812)<1 and math.abs(map:GetTop()*fit-1275)<1,
        "a deliberate gap should survive reopen")
    VendorDrag(mover,0,1300)
    assert(map:GetScale()==1 and map:GetWidth()==1100 and db.windowSize==false, "unchanged round trip must restore Mainhand size")
end
-- A user resize after the workspace fit replaces that geometry. Moving back
-- must never reinstate the previous Mainhand dimensions over a custom size.
VendorDrag("OneForAll",1800,1300)
db.windowSize={800,450}
map:SetSize(800,450)
VendorDrag("OneForAll",0,1300)
assert(map:GetWidth()==800 and map:GetHeight()==450 and db.windowSize[1]==800)

-- Explicit Move also fits an oversized map with Auto off. A failed root size
-- write must put the initial default-size marker and all geometry back.
addon.db.externalMapAutoFitOwner = false
BeginMainhand()
local setter = map.SetSize
map.SetSize=function() error("write rejected") end
local original = db.window
assert(not recovery:Run(true) and db.window==original and db.windowSize==false and map:GetWidth()==1100)
map.SetSize = setter
assert(recovery:Run(true) and map:GetScale()==1 and db.windowSize[1]==700 and map:GetWidth()==700)
assert(recovery:Run() and db.windowSize==false and map:GetWidth()==1100 and map:GetScale()==1)
-- Missing vendor default keys are equivalent to the explicit 'false' marker.
db.window, db.windowSize = nil, nil
assert(recovery:Run(true))
-- A region that only fits below the normal text scale uses the grip minima.
metrics.workspaceRight = 2100
assert(recovery:Run(true) and map:GetWidth()==480 and math.abs(map:GetScale()-.625)<.001)
local save, scale, size = db.window, db.windowScale, db.windowSize
metrics.workspaceRight = 2020
local ok, why = recovery:Run(true)
assert(not ok and why=="workspace-fit" and db.window==save and db.windowScale==scale and db.windowSize==size)

-- November 30, OpenMap 0.8.13 on Forever 71139. The old Auto-Fit button
-- scaled the UIParent-relative anchor as well as the map and moved its
-- title into the void above Mainhand. Match the observed drop and monitors.
OpenMap.version, OpenMapAPI.version = "v0.8.13", 4
UIParent.GetWidth=function() return 3047.62 end
metrics = {isSpanned=true,gameLeft=1097.14,gameRight=3047.62,gameBottom=4.57,gameTop=1101.71,
    workspaceLeft=0,workspaceRight=1097.14,workspaceBottom=0,workspaceTop=1950.48}
map:SetSize(1202,720)
map:SetScale(1)
db.windowSize,db.windowScale={1202,720},1
map.point=Position(11.22,1196.64)
db.window={"TOPLEFT","BOTTOMLEFT",11.22,1196.64}
VendorDrag("OpenMap",1388.74,304.45+720)
local provider=addon.API.GetBridgeNamespace("OpenMap").Provider
assert(provider:FitCurrentWindow(), "the Auto-Fit button must anchor the newly scaled window")
local function Inside(l,r,b,t)
    local sc=map:GetScale()
    return map:GetLeft()*sc>=l-.01 and (map:GetLeft()+map:GetWidth())*sc<=r+.01
        and map:GetTop()*sc<=t+.01 and (map:GetTop()-map:GetHeight())*sc>=b-.01
end
assert(math.abs(map:GetScale()-1.49047)<.0001 and Inside(1097.14,3047.62,4.57,1101.71))
-- OnShow, OneForAll reapplies its integer-rounded anchor; OpenMap's Hold
-- accepts writes within half a frame unit. The rounded point must still fit.
local savedPoint = map.point
map.point={"TOPLEFT",UIParent,"BOTTOMLEFT",math.floor(map:GetLeft()+.5),math.floor(map:GetTop()+.5)}
assert(Inside(1097.14,3047.62,4.57,1101.71), "OneForAll's integer reopen crossed a fractional monitor edge")
map.point=savedPoint
map:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",575.10,453.77)
assert(Inside(1097.14,3047.62,4.57,1101.71), "reopen must retain the full Mainhand fit")
addon.db.externalMapAutoFitOwner = "OpenMap"
VendorDrag("OpenMap",1250,1000)
assert(Inside(1097.14,3047.62,4.57,1101.71), "a Mainhand drop below its bottom edge also needs fitting")
assert(recovery:Run() and recovery:Run(true) and Inside(0,1097.14,0,1950.48))

-- Forever 71346: a reachable title still left the bottom 80px off Mainhand.
do
    local previous = metrics
    local oldPoint,oldScale,oldSize=db.window,db.windowScale,db.windowSize
    local oldAnchor,oldW,oldH=map.point,map.width,map.height
    metrics={isSpanned=true,gameLeft=1181.54,gameRight=3282.05,gameBottom=4.92,gameTop=1186.46}
    UIParent.GetWidth=function() return 3282.05 end
    addon.db.externalMapAutoFitOwner=false
    local custom={1149,1568}
    map:SetSize(unpack(custom))
    map:SetScale(.78)
    db.windowSize,db.windowScale=custom,.78
    assert(recovery:Run() and Inside(1181.54,3282.05,4.92,1186.46), "Mainhand clipped a tall custom map")
    assert(db.windowScale<.78 and db.windowSize==custom and addon.db.externalMapAutoFitOwner==false)
    map:SetScale(.75)
    db.windowScale=.75
    assert(recovery:Run() and Inside(1181.54,3282.05,4.92,1186.46) and db.windowScale==.75,
        "reduce the title inset before changing a scale that already fits")
    metrics.gameTop=149
    Refuses("workspace-fit")
    map.point,map.width,map.height,map.scale=oldAnchor,oldW,oldH,oldScale
    db.window,db.windowScale,db.windowSize=oldPoint,oldScale,oldSize
    metrics=previous
    UIParent.GetWidth=function() return 3047.62 end
    addon.db.externalMapAutoFitOwner="OpenMap"
end

-- Opting in, then logging in with that preference, cannot depend on the
-- Escape observer or which addon loaded the map root first.
local function FreshMap() return setmetatable({}, {__index=map}) end
local beforeHooks = installedHooks
WorldMapFrame = nil
addon.Bridges:Refresh("map")
assert(installedHooks==beforeHooks)
WorldMapFrame = FreshMap()
addon.Bridges:Refresh("map")
addon.Bridges:Refresh("tick")
assert(installedHooks==beforeHooks+2, "persisted preference must attach to a late map once")
addon.db.externalMapAutoFitOwner=false
WorldMapFrame = FreshMap()
assert(provider:FitCurrentWindow() and installedHooks==beforeHooks+4, "the Auto-Fit action must install drag observation")

-- OpenMap 0.8.16 reuses the old save key for the map body. Its Hold/OnShow
-- adds the displayed quest log, even when the save was written by 0.8.15.
do
    local oldMetrics, oldMap, oldVersion = metrics, WorldMapFrame, OpenMap.version
    local oldWindow, oldSize, oldScale = db.window, db.windowSize, db.windowScale
    local m = FreshMap()
    WorldMapFrame, OpenMap.version = m, "v0.8.16"
    metrics = {isSpanned=true, gameLeft=1181.5, gameRight=3000, gameBottom=0, gameTop=1181.5,
        workspaceLeft=0, workspaceRight=1181.5, workspaceBottom=0, workspaceTop=2101}
    m.QuestLog = {shown=true, IsShown=function(self) return self.shown end, GetWidth=function() return 333 end}
    m.questLogWidth = 333
    m.width, m.height, m.scale = 1485, 1547, 1
    db.windowScale, db.windowSize = 1, {1152,1547}
    db.window = {"TOPLEFT","BOTTOMLEFT",15.179,2078.872}
    function m:SetPoint(...)
        map.SetPoint(self, ...)
        local pane = OpenMap.version=="v0.8.16" and self.QuestLog.shown and 333 or 0
        self:SetSize(db.windowSize[1] + pane, db.windowSize[2])
    end
    m:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",15.179,2078.872)
    addon.Bridges:Refresh("tick")
    assert(m.width==1485 and db.windowSize[1]==1152, "keep the owner's fixed custom width until an explicit move")
    assert(recovery:Run(true), "move the 0.8.16 window to Offhand with its quest log open")
    assert(m.scale==1 and m.width==1181 and m.height==1547 and db.windowSize[1]==848 and db.windowSize[2]==1547)
    local function VendorReapply()
        m:SetPoint("CENTER",UIParent,"CENTER",0,0)
        return m.width
    end
    assert(VendorReapply()==1181 and m:GetLeft()>=0 and m:GetLeft()+m.width<=metrics.workspaceRight)
    m.QuestLog.shown=false
    assert(VendorReapply()==848)
    m.QuestLog.shown=true
    assert(VendorReapply()==1181, "toggling the quest log must add its width exactly once")

    -- Late span can precede OnShow. Use the same full dimensions when
    -- resolving Offhand's saved position, including at a fixed owner scale.
    local readOption, previousMouse=provider.ReadScaleOption, IsMouseButtonDown
    provider.ReadScaleOption=function() return {set=VendorReapply},db,1 end
    IsMouseButtonDown=function() return false end
    local function ReopenWidth()
        m.shown, db.window = false, false
        local outerWidth
        provider:PrepareWorkspaceReopen(m, {}, function(_,_,w,h)
            assert(h==1547)
            outerWidth=w
            return 15,2078
        end)
        assert(not outerWidth and db.window==false, "a hidden custom size must wait for the owner's OnShow")
        m.shown=true
        m:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",1350,1100)
        for i=1,3 do addon.Bridges:Refresh("tick") end
        return outerWidth
    end
    m.questLogWidth=0
    assert(ReopenWidth()==1181, "read the log's actual width when its cached width is empty")
    m.QuestLog.shown=false
    assert(ReopenWidth()==848)
    m.QuestLog.shown=true
    OpenMap.version="v0.8.15"
    assert(ReopenWidth()==848, "old vendor saves already include the open log")
    provider.ReadScaleOption, IsMouseButtonDown=readOption, previousMouse
    metrics, WorldMapFrame, OpenMap.version = oldMetrics, oldMap, oldVersion
    db.window, db.windowSize, db.windowScale = oldWindow, oldSize, oldScale
end

-- Simulated providers keep the same API and saved-field types while changing
-- what windowSize[1] means. SetPoint replays the vendor's rule so a bad save
-- also surfaces when the player reopens the map or toggles the quest pane.
do
    local previousMetrics, previousMap, previousVersion = metrics, WorldMapFrame, OpenMap.version
    local oldWindow, oldSize, oldScale = db.window, db.windowSize, db.windowScale
    local oldOption, oldAuto, oldMouse = module.WindowOptions, addon.db.externalMapAutoFitOwner, IsMouseButtonDown
    metrics = {isSpanned=true, gameLeft=1000, gameRight=3000, gameBottom=0, gameTop=1200,
        workspaceLeft=0, workspaceRight=1000, workspaceBottom=0, workspaceTop=1700}
    addon.db.externalMapAutoFitOwner=false
    IsMouseButtonDown=function() return false end
    function module:WindowOptions(options, get, set, off)
        options.windowScale = {min=.5, max=1.6, step=.05, disabled=off,
            set=function(info, value)
                set(info, value)
                WorldMapFrame:SetScale(value)
                WorldMapFrame:ApplySavedWindow()
            end}
    end
    local function ProviderWindow(version, paneFraction)
        local m = FreshMap()
        WorldMapFrame, OpenMap.version = m, version
        db.window, db.windowSize, db.windowScale = {"TOPLEFT","BOTTOMLEFT",1100,1000}, {1400,800}, 1
        m.shown, m.scale, m.paneFraction, m.questLogWidth = true, 1, paneFraction, 333
        m.QuestLog = {shown=true, width=300, IsShown=function(log) return log.shown end,
            GetWidth=function(log) return log.width end}
        function m:ApplySavedWindow()
            local pane = self.QuestLog.shown and (self.QuestLog.width + (self.panePadding or 0)) or 0
            self:SetSize(db.windowSize[1] + pane*self.paneFraction, db.windowSize[2])
            local anchor = db.window
            if anchor then self.point = {anchor[1],UIParent,anchor[2],anchor[3],anchor[4]} end
        end
        function m:SetPoint(...)
            map.SetPoint(self, ...)
            self:ApplySavedWindow()
        end
        m:ApplySavedWindow()
        return m
    end
    local function SettleSizing()
        for i=1,2 do
            addon.Bridges:Refresh("tick")
            assert(not next(addon.Bridges.errors), next(addon.Bridges.errors))
        end
    end
    local function CheckFit(m, savedWidth)
        SettleSizing()
        assert(provider:Recover(true), "recovery rejected the observed width rule for "..OpenMap.version)
        assert(db.windowSize[1]==savedWidth and db.windowSize[2]==800 and db.windowScale==1,
            "Offhand saved the wrong units for the provider")
        m:ApplySavedWindow()
        assert(m:GetWidth()==1000 and m:GetLeft()>=0 and m:GetLeft()+m:GetWidth()<=1000,
            "the provider's reopened map must fit the selected monitor")
    end
    -- 0.8.19: the minimum includes the log even when its width is
    -- already part of the saved window. Shrink scale before squeezing it.
    do
        local fixed = ProviderWindow("v0.8.19", 0)
        local defaults = module.defaults
        module.defaults = {widenForLog=false}
        db.widenForLog = false
        metrics.workspaceRight = 720
        assert(provider:Recover(true))
        assert(fixed:GetWidth() == 813 and math.abs(db.windowScale - 720/813) < .001)
        assert(db.windowSize[1] == 813, "fixed-width mode double-counted the log")
        metrics.workspaceRight, db.widenForLog, module.defaults = 1000, nil, defaults
    end
    -- A future tag with the declared switch works before the log is ever
    -- opened. A leftover preference alone must never authorize a write.
    do
        local future = ProviderWindow("v0.12.0-test", 0)
        future.QuestLog.shown=false
        future:ApplySavedWindow()
        local defaults = module.defaults
        db.widenForLog = false
        assert(not provider:ReadScaleOption() and not provider:Recover(true))
        module.defaults = {widenForLog=false}
        for _, mode in ipairs({false,true}) do
            db.widenForLog = mode
            assert(provider:ReadScaleOption() and provider:Recover(true))
        end
        db.widenForLog = "false"
        assert(not provider:ReadScaleOption() and not provider:Recover(true))
        db.widenForLog = true
        future.QuestLog.shown=true
        future.paneFraction=.5
        future:ApplySavedWindow()
        local oldSize, oldPoint = db.windowSize, db.window
        SettleSizing()
        assert(not provider:ReadScaleOption() and not provider:Recover(true))
        assert(db.windowSize==oldSize and db.window==oldPoint)
        module.defaults, db.widenForLog = defaults, nil
    end
    -- A repacked build can still report the reviewed tag. Its idle hidden
    -- frame even retains the old body-plus-pane width from before login.
    local cold = ProviderWindow("v0.8.16", 0)
    db.windowSize, db.window = {600,800}, false
    cold.shown, cold.width = false, 933
    local footprint
    provider:PrepareWorkspaceReopen(cold, {}, function(_, _, width)
        footprint=width
        return 50,1600
    end)
    assert(db.window==false and not footprint, "a release number cannot confirm a hidden custom width")
    cold.shown=true
    cold:ApplySavedWindow()
    for i=1,4 do addon.Bridges:Refresh("tick") end
    assert(footprint==600 and db.window and db.window[3]==50,
        "a same-tag repack must restore against its observed inclusive width")
    for _, version in ipairs({"v0.8.16","v0.9.0-test"}) do
        local m = ProviderWindow(version, 0)
        local before, count=db.window, writes
        assert(not provider:Recover(true) and db.window==before and writes==count,
            "an unfamiliar or contradictory width must wait for settled observations")
        CheckFit(m, 1000)
        m.QuestLog.shown=false; m:ApplySavedWindow()
        assert(m:GetWidth()==1000, "an inclusive-width provider keeps its size with the pane closed")
        m.QuestLog.shown=true; m:ApplySavedWindow()
        SettleSizing()
        m.shown=false
        db.window=false
        provider:PrepareWorkspaceReopen(m, {}, function(_, _, width)
            assert(width==1000, "a hidden reopen must not revert to a version-based pane width")
            return 0, 1500
        end)
    end
    local m = ProviderWindow("v0.9.0-test", 1)
    -- OpenMap's own pane toggle may apply its new outer size on the next
    -- frame. The first reading alone looks exactly like an inclusive save.
    m.QuestLog.shown=false; m:ApplySavedWindow()
    local oldAnchor, oldDimensions, oldWrites = db.window, db.windowSize, writes
    SettleSizing()
    assert(not provider:Recover(true) and not provider:ReadScaleOption()
        and db.window==oldAnchor and db.windowSize==oldDimensions and db.windowScale==1 and writes==oldWrites,
        "identical widths with the pane closed cannot establish a new provider's convention")
    local pane=m.QuestLog
    m.QuestLog=nil
    SettleSizing()
    assert(not provider:Recover(true) and db.window==oldAnchor and db.windowSize==oldDimensions and writes==oldWrites,
        "a missing quest pane cannot establish the width convention either")
    m.QuestLog=pane
    m.QuestLog.shown=true
    addon.Bridges:Refresh("tick")
    assert(not provider:Recover(true) and db.window==oldAnchor and db.windowSize==oldDimensions,
        "recovery guessed an inclusive width before the owner's pending pane reflow")
    m:ApplySavedWindow()
    CheckFit(m, 700)
    -- The owner changes the actual pane from 300 to 375 while its old
    -- questLogWidth hint still says 333. A previous measurement is now stale.
    m.QuestLog.width=375; m:ApplySavedWindow()
    CheckFit(m, 625)
    m.QuestLog.shown=false; m:ApplySavedWindow()
    assert(m:GetWidth()==625)
    m.QuestLog.shown=true; m:ApplySavedWindow()
    assert(m:GetWidth()==1000)

    -- A future provider can retain the Forever layout allowance or stop
    -- using it. The visible width delta decides which measurement applies.
    m = ProviderWindow("v0.9.0-test", 1)
    m.QuestLog.width, m.panePadding = 330,3
    m:ApplySavedWindow()
    CheckFit(m, 667) -- 333 units reserved for a 330-unit pane
    db.windowSize={1400,800}
    m.panePadding=0
    m:ApplySavedWindow()
    CheckFit(m, 670) -- plain 330-unit pane despite the unchanged 333 hint
    local previousSave = db.windowSize
    local previousPoint, writeCount = db.window, writes
    m.panePadding=1.5
    m:ApplySavedWindow()
    SettleSizing()
    assert(not provider:Recover(true) and not provider:ReadScaleOption(),
        "a 331.5-unit delta matches neither the 330-unit pane nor the 333-unit layout allowance")
    assert(db.windowSize==previousSave and previousSave[1]==670 and db.window==previousPoint
        and db.windowScale==1 and writes==writeCount, "a conflicting measurement overwrote the previous layout")

    m = ProviderWindow("v0.9.0-test", 1)
    CheckFit(m, 700)
    -- At the same fitted dimensions the owner now saves the OUTER width.
    -- Returning to Mainhand must never replay the earlier 1400-unit body
    -- save as if it still described the same width.
    m.paneFraction=0
    db.windowSize={1000,800}
    m:ApplySavedWindow()
    SettleSizing()
    assert(provider:Recover(false), "a changed supported sizing rule should still permit Mainhand recovery")
    local returnedWidth=m:GetWidth()
    m:ApplySavedWindow()
    assert(m:GetWidth()==returnedWidth and m:GetWidth()==db.windowSize[1],
        "returning to Mainhand revived a save in units the provider no longer uses")

    m = ProviderWindow("v0.9.0-test", .5)
    local anchor, size, count = db.window, db.windowSize, writes
    SettleSizing()
    assert(not provider:Recover(true) and not provider:FitCurrentWindow(),
        "a provider adding half a quest pane must retain placement ownership")
    assert(db.window==anchor and db.windowSize==size and size[1]==1400 and db.windowScale==1
        and writes==count and m:GetLeft()==1100 and m:GetWidth()==1550,
        "an unexplained width changed the saved or visible layout")

    -- Begin a valid third-party drag, then let the vendor change its sizing
    -- before mouse-up. The drop hook must recheck before writing the anchor.
    m.paneFraction=1; m:ApplySavedWindow()
    SettleSizing()
    function m:StartMoving() end
    function m:StopMovingOrSizing() self.point={"TOPLEFT",UIParent,"BOTTOMLEFT",30,1450} end
    provider:ObserveUserDrag(m)
    m:StartMoving()
    m.paneFraction=.5; m:ApplySavedWindow()
    m:StopMovingOrSizing()
    assert(db.window==anchor and anchor[3]==1100 and db.windowSize==size and db.windowScale==1,
        "a drag completed with unknown sizing must leave the vendor save alone")

    m = ProviderWindow("v0.9.0-test", 1)
    db.windowSize={600,800}
    m:ApplySavedWindow()
    m.shown=false
    db.window=false
    local resolved = 0
    provider:PrepareWorkspaceReopen(m, {}, function(_, _, width)
        resolved=resolved+1
        assert(m.shown and width==900, "reopened footprint must use settled visible dimensions")
        return 50,1600
    end)
    assert(resolved==0 and db.window==false, "late span seeded a cold hidden future provider")
    m.shown=true
    for i=1,3 do addon.Bridges:Refresh("tick") end
    assert(resolved==1 and db.window[3]==50 and db.window[4]==1600 and m:GetLeft()==50,
        "after opening and settling, late span must use the pending workspace position")
    for i=1,3 do addon.Bridges:Refresh("tick") end
    assert(resolved==1, "a pending restore must complete only once")
    db.window=false
    db.windowSize=false
    assert(not provider:Recover(true) and db.window==false and db.windowSize==false and db.windowScale==1,
        "a future provider without a saved size has supplied no sizing evidence")
    m = ProviderWindow("v0.9.0-test", 1)
    m.shown, db.window = false, false
    provider:PrepareWorkspaceReopen(m, {}, function()
        error("a newer vendor anchor must cancel a deferred workspace restore")
    end)
    local vendorAnchor={"TOPLEFT","BOTTOMLEFT",1220,1010}
    m.shown, db.window = true,vendorAnchor
    m:ApplySavedWindow()
    SettleSizing()
    assert(db.window==vendorAnchor and m:GetLeft()==1220)
    module.WindowOptions, addon.db.externalMapAutoFitOwner, IsMouseButtonDown = oldOption, oldAuto, oldMouse
    metrics, WorldMapFrame, OpenMap.version = previousMetrics, previousMap, previousVersion
    db.window, db.windowSize, db.windowScale = oldWindow, oldSize, oldScale
end

-- Portrait Offhand geometry, scale, and custom size must survive OpenMap's
-- unspanned OffScreen() ResetWindow() as well as taller-to-shorter span shifts.
do
    local namespace = addon.API.GetBridgeNamespace("OpenMap")
    local provider = namespace.Provider
    local oldMetrics, oldMap, oldVersion = metrics, WorldMapFrame, OpenMap.version
    local oldWindow, oldSize, oldScale = db.window, db.windowSize, db.windowScale
    local oldOption, oldAuto, oldMouse = module.WindowOptions, addon.db.externalMapAutoFitOwner, IsMouseButtonDown
    local oldUiHeight = UIParent.GetHeight
    assert(loadfile("Core/CanvasPersistence.lua"))("Offhand", addon)
    local resolve = assert(addon.CanvasPersistence.ResolveWorkspacePosition)

    UIParent.GetHeight = function() return 2101 end
    metrics = {isSpanned=true, gameLeft=1181.5, gameRight=3282, gameBottom=0, gameTop=1181.5,
        workspaceLeft=0, workspaceRight=1181.5, workspaceBottom=0, workspaceTop=2101,
        workspaceWidth=1181.5, workspaceHeight=2101}
    OpenMap.version = "v0.8.16"
    addon.db.externalMapAutoFitOwner = false
    IsMouseButtonDown = function() return false end

    local m = FreshMap()
    WorldMapFrame = m
    m.shown, m.scale, m.width, m.height = true, .85, 1133, 1200
    m.QuestLog = {shown=true, width=330, IsShown=function(self) return self.shown end,
        GetWidth=function(self) return self.width end}
    m.questLogWidth = 333
    db.windowSize, db.windowScale = {800, 1200}, .85
    db.window = {"TOPLEFT", "BOTTOMLEFT", 20 / .85, 1950 / .85}
    function m:ApplySaved()
        local pane = self.QuestLog.shown and 333 or 0
        if db.windowSize then self:SetSize(db.windowSize[1] + pane, db.windowSize[2]) end
        self:SetScale(db.windowScale)
        if db.window then self.point = {db.window[1], UIParent, db.window[2], db.window[3], db.window[4]} end
    end
    function m:SetPoint(...) map.SetPoint(self, ...); self:ApplySaved() end
    function m:GetTop()
        local p = self.point
        return p[3] == "BOTTOMLEFT" and p[5] or (UIParent:GetHeight() / self.scale + p[5])
    end
    function module:WindowOptions(options, get, set, off)
        options.windowScale = {min=.5, max=1.6, step=.05, disabled=off,
            set=function(info, value) set(info, value); m:ApplySaved() end}
    end
    m:ApplySaved()

    -- Tick captures the settled Offhand position, scale, and custom size even when Auto-Fit is off.
    addon.Bridges:Refresh("tick")
    local snap = assert(namespace.GetWorkspaceSnapshot())
    assert(math.abs(snap.x - 20) < .01 and math.abs(snap.y - 1950) < .01)
    assert(snap.windowScale == .85 and snap.windowSize[1] == 800 and snap.windowSize[2] == 1200)

    -- Unspanned launch triggers OpenMap ResetWindow(); stale Core saved entry sits at mid-height.
    UIParent.GetHeight = function() return 1181.5 end
    metrics.isSpanned = false
    db.window, db.windowScale, db.windowSize = false, 1, false
    m.scale, m.width, m.height = 1, 1202, 720
    m.point = {"TOPLEFT", UIParent, "BOTTOMLEFT", 1400, 900}
    local staleSaved = {x=12, y=1046, width=702, height=534, canvasLeft=0, canvasBottom=0,
        canvasWidth=1097.14, canvasHeight=1950.48}

    -- Re-applying Companion span with map hidden and saved=nil restores snapshot geometry.
    UIParent.GetHeight = function() return 2101 end
    metrics.isSpanned = true
    m.shown = false
    provider:PrepareWorkspaceReopen(m, nil, resolve)
    assert(db.windowScale == .85 and type(db.windowSize) == "table"
        and db.windowSize[1] == 800 and db.windowSize[2] == 1200,
        "hidden PrepareWorkspaceReopen must restore saved OpenMap scale and custom size")
    assert(type(db.window) == "table" and math.abs(db.window[4] * .85 - 1950) < .5,
        "hidden PrepareWorkspaceReopen must restore the snapshot y position")

    -- Reset again, then re-apply span while map is already shown on Mainhand with stale Core saved.
    db.window, db.windowScale, db.windowSize = false, 1, false
    m.shown, m.scale, m.width, m.height = true, 1, 1202, 720
    m.point = {"TOPLEFT", UIParent, "BOTTOMLEFT", 1400, 900}
    provider:PrepareWorkspaceReopen(m, staleSaved, resolve)
    assert(db.windowScale == .85 and type(db.windowSize) == "table"
        and db.windowSize[1] == 800 and db.windowSize[2] == 1200,
        "shown PrepareWorkspaceReopen must restore saved OpenMap scale and custom size")
    assert(math.abs(m:GetTop() * m:GetScale() - 1950) < .5 and math.abs(m:GetLeft() * m:GetScale() - 20) < .5,
        "shown PrepareWorkspaceReopen must prefer the OpenMap snapshot over stale Core workspace positions")

    -- Explicit move back to Mainhand clears the workspace snapshot.
    assert(recovery:Run(false))
    assert(namespace.GetWorkspaceSnapshot() == nil, "explicit move to Mainhand must clear the OpenMap snapshot")

    -- Taller Companion span (2078) followed by shorter Manual span (1950) before ResetWindow() fires
    -- must re-clamp db.window inside the shorter workspace while keeping non-default scale and size.
    UIParent.GetHeight = function() return 1950 end
    metrics.workspaceTop, metrics.workspaceHeight = 1950, 1950
    local customSize = {800, 1200}
    db.windowSize, db.windowScale = customSize, .85
    db.window = {"TOPLEFT", "BOTTOMLEFT", 20 / .85, 2078 / .85}
    namespace.SaveWorkspaceSnapshot(m, db, {id="WORKSPACE", left=0, right=1181.5, bottom=0, top=2101})
    m.shown, m.scale, m.width, m.height = true, .85, 1133, 1200
    m.point = {"TOPLEFT", UIParent, "BOTTOMLEFT", 20 / .85, 2078 / .85}
    provider:PrepareWorkspaceReopen(m, nil, resolve)
    assert(db.windowScale == .85 and db.windowSize == customSize,
        "offscreen re-clamp must preserve existing OpenMap scale and size")
    assert(m:GetTop() * m:GetScale() <= 1950 - 12 + .5 and m:GetLeft() * m:GetScale() < 1181.5,
        "taller-to-shorter span shift must pull OpenMap below the shorter workspace top")

    -- Reviewed versions must restore a saved Offhand snapshot (even an older save without widthRule)
    -- after OpenMap's ResetWindow(), both when hidden and when already shown.
    UIParent.GetHeight = function() return 2101 end
    metrics.workspaceTop, metrics.workspaceHeight = 2101, 2101
    local storage = addon.API.GetBridgeStorage("OpenMap")
    for _, reviewed in ipairs({"v0.8.17", "v0.8.18"}) do
        OpenMap.version = reviewed
        storage.workspaceSnapshot = {
            x = 14.974, y = 2080.775, width = 1151.946, height = 1503.122,
            canvasLeft = 0, canvasBottom = 0, canvasWidth = 1181.5, canvasHeight = 2101,
            windowScale = 1.118, windowSize = {697, 1344}, version = reviewed,
        }
        for _, shownNow in ipairs({false, true}) do
            db.window, db.windowScale, db.windowSize = false, 1, false
            m.shown, m.scale, m.width, m.height = shownNow, 1, 1202, 720
            m.point = {"TOPLEFT", UIParent, "BOTTOMLEFT", 1400, 900}
            provider:PrepareWorkspaceReopen(m, nil, resolve)
            assert(type(db.window) == "table" and math.abs(db.window[4] * 1.118 - 2080.775) < .5,
                reviewed .. " must restore saved Offhand position even without widthRule")
            assert(math.abs(db.windowScale - 1.118) < .001 and type(db.windowSize) == "table"
                and db.windowSize[1] == 697 and db.windowSize[2] == 1344,
                reviewed .. " must restore saved Offhand scale and custom size")
        end
    end

    local oldDefaults = module.defaults
    module.defaults = {widenForLog=false}
    -- Switching the 0.8.19 option between logins keeps anchor and scale,
    -- but a snapshot in the other width convention cannot seed custom size.
    OpenMap.version = "v0.8.19"
    for _, widen in ipairs({false,true}) do
        db.widenForLog = widen
        for _, same in ipairs({false,true}) do
            storage.workspaceSnapshot = {
                x=14, y=2080, width=1000, height=1500, canvasLeft=0, canvasBottom=0,
                canvasWidth=1181.5, canvasHeight=2101, windowScale=.85, windowSize={800,1200},
                version=OpenMap.version, widthRule=(widen == same) and "body" or "outer",
            }
            db.window, db.windowScale, db.windowSize = false, 1, false
            m.shown, m.scale, m.width, m.height = false, 1, 1337, 689
            provider:PrepareWorkspaceReopen(m, nil, resolve)
            assert(db.window and db.windowScale == .85 and (not not db.windowSize) == same,
                "size snapshot must match the current widening option")
        end
    end
    db.widenForLog, module.defaults = nil, oldDefaults

    -- An unreviewed future update right after upgrading from v0.8.17 has no matching
    -- version size rule after ResetWindow(), but must still restore Offhand position and scale
    -- using live native dimensions without inventing db.windowSize.
    OpenMap.version = "v0.8.99"
    storage.workspaceSnapshot = {
        x = 20, y = 1950, width = 1020, height = 612,
        canvasLeft = 0, canvasBottom = 0, canvasWidth = 1181.5, canvasHeight = 2101,
        windowScale = .85, windowSize = {697, 1344}, version = "v0.8.17", widthRule = "body",
    }
    db.window, db.windowScale, db.windowSize = false, 1, false
    m.shown, m.scale, m.width, m.height = true, 1, 1202, 720
    m.point = {"TOPLEFT", UIParent, "BOTTOMLEFT", 1400, 900}
    provider:PrepareWorkspaceReopen(m, nil, resolve)
    assert(db.windowSize == false, "upgraded unreviewed build must not write unconfirmed windowSize")
    assert(math.abs(db.windowScale - .85) < .001
        and math.abs(m:GetTop() * m:GetScale() - 1950) < .5
        and math.abs(m:GetLeft() * m:GetScale() - 20) < .5,
        "upgraded unreviewed build must still restore Offhand position and scale from snapshot")

    -- Once two settled ticks on the future release confirm the body width rule, the snapshot records
    -- widthRule = "body" so a later ResetWindow() also restores custom size.
    local Contract = namespace.Contract
    Contract.ClearSizingObservation()
    db.windowSize, db.windowScale = {800, 1200}, .85
    db.window = {"TOPLEFT", "BOTTOMLEFT", 20 / .85, 1950 / .85}
    m.shown = true
    m:ApplySaved()
    for i = 1, 2 do addon.Bridges:Refresh("tick") end
    local updatedSnap = assert(namespace.GetWorkspaceSnapshot())
    assert(updatedSnap.version == OpenMap.version and updatedSnap.widthRule == "body",
        "settled snapshot on unreviewed build must record confirmed widthRule")
    db.window, db.windowScale, db.windowSize = false, 1, false
    m.shown, m.scale, m.width, m.height = false, 1, 1202, 720
    m.point = {"TOPLEFT", UIParent, "BOTTOMLEFT", 1400, 900}
    provider:PrepareWorkspaceReopen(m, nil, resolve)
    assert(type(db.window) == "table" and math.abs(db.windowScale - .85) < .001
        and type(db.windowSize) == "table" and db.windowSize[1] == 800 and db.windowSize[2] == 1200,
        "confirmed widthRule in snapshot must restore custom size after ResetWindow() on future builds")

    namespace.ClearWorkspaceSnapshot()
    UIParent.GetHeight = oldUiHeight
    module.WindowOptions, addon.db.externalMapAutoFitOwner, IsMouseButtonDown = oldOption, oldAuto, oldMouse
    metrics, WorldMapFrame, OpenMap.version = oldMetrics, oldMap, oldVersion
    db.window, db.windowSize, db.windowScale = oldWindow, oldSize, oldScale
end

-- Fresh 71139 session, OpenMap 0.8.15. Vendor OnShow restored a 1202x720
-- map at scale 1 into the 1097.14-unit portrait. No drag or button occurred.
do
    OpenMap.version="v0.8.15"
    UIParent.GetHeight=function() return 1950.48 end
    local m=FreshMap()
    WorldMapFrame=m
    function m:HookScript() error("never attach an Offhand script to the protected map tree") end
    ShowUIPanel=function(frame) frame.shown=true end
    local hook=hooksecurefunc
    hooksecurefunc=function(target,method,callback)
        if target~="ShowUIPanel" then return hook(target,method,callback) end
        local show=ShowUIPanel
        ShowUIPanel=function(frame) show(frame);method(frame) end
    end
    function m:GetTop()
        local p=self.point
        return (p[3]=="TOPLEFT" and UIParent:GetHeight()/self.scale or 0)+p[5]
    end
    local function VendorRestore(width)
        m.width,m.height,m.scale=width,720,1
        db.windowScale,db.windowSize=1,{width,720}
        db.window={"TOPLEFT","TOPLEFT",11.2185,-33.8396}
        m.point={db.window[1],UIParent,db.window[2],db.window[3],db.window[4]}
        ShowUIPanel(m)
    end
    local function Tick() addon.Bridges:Refresh("tick"); assert(not next(addon.Bridges.errors)) end
    addon.db.externalMapAutoFitOwner="OpenMap"
    VendorRestore(1202)
    metrics.isSpanned=false
    Tick()
    assert(m.scale==1,"single-monitor login must not change vendor geometry")
    metrics.isSpanned=true
    Tick()
    assert(m.scale<.9 and (m:GetLeft()+m.width)*m.scale<=metrics.workspaceRight+.01,
        "late span must fit the actual 152-pixel overflow without any input")
    local previous,count=db.window,writes
    ShowUIPanel(m)
    Tick();Tick()
    assert(db.window==previous and writes==count,"contained vendor reopen must not rewrite or enlarge the window")
    VendorRestore(1064)
    count=writes;Tick()
    assert(m.scale==1 and writes==count,"smaller eligible vendor window keeps its exact scale and point")
    VendorRestore(1202)
    addon._displayGeometryTransitionActive=true
    Tick()
    assert(m.scale==1,"do not fit transitional metrics")
    addon._displayGeometryTransitionActive=false
    m.width=1190
    Tick()
    assert(m.scale==1,"allow the owner's pending size to settle before fitting")
    m.width=1202
    Tick()
    assert(m.scale<.9,"later vendor reopen with the larger saved window must also recover")
    VendorRestore(1202)
    m.width=1190
    for i=1,6 do Tick() end
    m.width=1202
    count=writes;Tick()
    assert(writes==count and m.scale==1,"a permanently different owner size must end the pending fit")
    m.shown=false;Tick();m.shown=true;Tick()
    assert(m.scale<.9,"a direct native Show observed after Hide should rearm the fit")
    addon.db.externalMapAutoFitOwner=false
    VendorRestore(1202)
    Tick()
    assert(m.scale==1,"numeric or unselected Auto-Fit must leave the vendor window unchanged")
    addon.db.externalMapAutoFitOwner="AUTO"
    VendorRestore(1202)
    Tick()
    assert(m.scale<.9,"default AUTO transfer fitting must refit OpenMap across displays")
    addon.db.externalMapAutoFitOwner="OpenMap"
    VendorRestore(1202)
    m.point={"TOPLEFT",UIParent,"TOPLEFT",66,-133}
    count=writes;Tick()
    assert(writes==count and m.scale==1,"a different owner's point must not be overwritten")
    VendorRestore(1202)
    local role={contract=1,data={ownership={{role="map.owner",name="OtherMover",order=90,positionsMap=true}}}}
    assert(addon.API.RegisterBridge("OtherMover",role))
    Tick()
    assert(m.scale==1,"a second active position owner must keep its restored dimensions")
end

print("PASS: OpenMap explicit recovery, ownership, scale/void geometry, guards, rollback and reporting")
