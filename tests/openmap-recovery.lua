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
db.windowScale=.6; Refuses("unavailable"); db.windowScale=.5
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
metrics.workspaceBottom = 1160
local workspaceAnchor, before = db.window, writes
local fitted, fitReason = recovery:Run(true)
assert(not fitted and fitReason=="workspace-fit" and db.window==workspaceAnchor and writes==before)
metrics.workspaceBottom, metrics.isSpanned = 0, false
assert(not recovery:Run(true) and db.window==workspaceAnchor and writes==before)
metrics.isSpanned = true
local printed
addon.Print=function(_, text) printed=text end
assert(recovery:RunAndReport(true) and printed=="OPENMAP_WORKSPACE_DONE")
assert(recovery:RunAndReport() and printed=="OPENMAP_RECOVERY_DONE")
combat=true; recovery:RunAndReport(); assert(printed=="OPENMAP_RECOVERY_COMBAT")
combat=false

-- The later reviewed Forever releases maintain the same versioned DB contract
-- for both explicit placement and their own movement fader.
assert(loadfile("Core/CanvasForeverMap.lua"))("Offhand", addon)
local mapAdapter = addon.CanvasForeverMap
C_AddOns = {IsAddOnLoaded = function(name) return name == "OpenMap" end}
local workspace, refreshes = false, 0
addon.Canvas = {IsFrameOnWorkspace=function(frame) return frame==map and workspace end}
module.enabled = true
module.RefreshExtras = function() refreshes=refreshes+1 end
for _, version in ipairs({"v0.8.8", "v0.8.9", "v0.8.10", "v0.8.13", "v0.8.14", "v0.8.15", "v0.9.0"}) do
    OpenMap.version = version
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
Drag({"TOPLEFT", UIParent, "BOTTOMLEFT", 8, 779})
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
