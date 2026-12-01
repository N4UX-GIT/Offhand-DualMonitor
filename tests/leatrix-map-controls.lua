-- Real registry, provider, geometry fit and explicit map controls. Native map
-- anchor operations are represented in UIParent units on this mixed topology.
local loader=dofile("tests/support/core-bridges.lua")
local build,version,loaded,combat,dragging="71139","1.60.38",true,false,false
function GetBuildInfo() return "1.60.1",build end
C_AddOns={IsAddOnLoaded=function(name) return name=="Leatrix_Maps" and loaded end,
    GetAddOnMetadata=function() return version end}
function InCombatLockdown() return combat end
UIParent={GetEffectiveScale=function() return .8 end}
local saved={enabled=true}
local files={"Bridges/Leatrix/Maps.lua","Bridges/Leatrix/Settings.lua"}
local function reload()
    local o={isForever=true,db=saved,Canvas={},AddonWindowCatalog={}}
    assert(loadfile("Core/CanvasCompatibility.lua"))("Offhand",o)
    loader.Load(o,files)
    return o,o.Bridges:Get("Leatrix"):GetSettingsContributions("map")[1]
end
LeaMapsDB={UnlockMap="Off",ScaleWorldMap="Off",EnableMovement="On",
    MapScale=.65,MaxMapScale=1.95,MapPosX=17,MapPosY=-34}
local o,check=reload()
local function owner() return o.CanvasCompatibility.GetWorldMapExternalOwner() end
local function native()
    assert(owner()=="LeatrixMaps" and o.CanvasCompatibility.HasWorldMapConfigurationOwner())
end
assert(check.shown() and not check.get() and check.owners.LeatrixMaps and check.owners.Blizzard)
native()
check.set(true)
assert(check.get() and saved.useLeatrixWindowControls, "native UI control must persist its own profile key")
native()
o,check=reload()
assert(not owner() and not o.CanvasCompatibility.HasWorldMapConfigurationOwner())
assert(o.Bridges:FirstRoleOwner("map.coordinateFonts")=="LeatrixMaps" and o.Bridges:HasRole("map.fade"))
for _,p in ipairs({{"On","Off"},{"Off","On"},{"On","On"},{"Off","unknown"},{false,"Off"}}) do
    LeaMapsDB.UnlockMap,LeaMapsDB.ScaleWorldMap=p[1] or nil,p[2]
    LeaMapsDB.EnableMovement="Off"
    native()
end
LeaMapsDB.UnlockMap,LeaMapsDB.ScaleWorldMap="Off","Off"
local db=LeaMapsDB
LeaMapsDB=nil; native(); LeaMapsDB=db
version="1.61.0"; o,check=reload(); assert(not check.shown()); native(); version="1.60.38"
build="71140"; o,check=reload(); assert(not check.shown()); native(); build="71139"; o,check=reload()
o.isForever=false; assert(not check.shown()); native(); o.isForever=true
check.set(false); assert(not check.get() and not owner(), "ownership stays stable until reload")
o,check=reload(); native()
check.set(true); o,check=reload()
assert(not owner())
local m={isSpanned=true,gameLeft=1000,gameRight=2840,gameBottom=0,gameTop=1000,gameWidth=1840,gameHeight=1000,
    workspaceLeft=0,workspaceRight=1000,workspaceBottom=0,workspaceTop=1600,workspaceWidth=1000,workspaceHeight=1600}
o.Viewport={GetMetrics=function() return m end}
local map={x=1100,y=950,s=1,shown=true}
WorldMapFrame=map
function map:IsMaximized() return self.maximized end
function map:IsForbidden() return self.forbidden end
function map:IsShown() return self.shown end
function map:GetWidth() return 1100 end
function map:GetHeight() return 650 end
function map:GetScale() return self.s end
function map:SetScale(s) self.s=s end
function map:GetEffectiveScale() return .8*self.s end
function map:GetLeft() return self.x/self.s end
function map:GetTop() return self.y/self.s end
function ShowUIPanel(f) f.shown=true end
for _,file in ipairs({"Core/CanvasFrameState.lua","Core/WorkspaceRegions.lua","Core/CanvasMapPresentation.lua","Core/CanvasPersistence.lua","Core/ExpandedMap.lua","Core/MapScale.lua"}) do
    assert(loadfile(file))("Offhand",o)
end
o.CanvasFrameState={IsDragging=function() return dragging end}
o.CanvasMapPresentation.IsNativeGamepadOwned=function() return false end
o.Canvas.IsFrameOnWorkspace=function() return map.x+map:GetWidth()*map.s/2 < 1000 end
o.Canvas.RestoreWorkspacePosition=function()
    local pos=saved.savedWorkspacePositions and saved.savedWorkspacePositions.WorldMapFrame
    if pos then map.x,map.y=pos.x,pos.y end
end
o.Canvas.ConfigureWorldMap=function()
    o.CanvasMapPresentation.FitWindow(map,m,o.Canvas.IsFrameOnWorkspace(map))
end
function o.Canvas:PlacePanelOnMainhand(f,metrics,position,preserve,recover,anchor,preview)
    if not preview then f.x,f.y=metrics.gameLeft+12,metrics.gameTop-12 end
    return true
end
o.Canvas.OnPanelDragStop=function(f,alreadyStopped)
    assert(alreadyStopped)
    saved.savedMainPositions={WorldMapFrame={x=f.x,y=f.y}}
    saved.savedWorkspacePositions.WorldMapFrame=nil
end
assert(o.MapScale:Set("AUTO") and saved.mainMapScale=="AUTO")
assert(o.ExpandedMap:MoveCompact(true))
assert(map.x>=0 and map.x+1100*map.s<=1000 and map.y-650*map.s>=0 and map.y<=1600)
assert(o.MapScale:GetState().autoFit, "an unconfigured workspace inherits automatic fit")
local small=map.s
map.shown=false
assert(o.ExpandedMap:MoveCompact(false) and map.shown and map.s>small)
assert(map.x>=1000 and map.x+1100*map.s<=2840 and map.y-650*map.s>=0 and map.y<=1000)
assert(LeaMapsDB.MapScale==.65 and LeaMapsDB.MaxMapScale==1.95 and LeaMapsDB.MapPosX==17 and LeaMapsDB.MapPosY==-34)
for _,flag in ipairs({"maximized","forbidden"}) do
    map[flag]=true; assert(not o.ExpandedMap:MoveCompact(true)); map[flag]=false
end
combat=true; assert(not o.ExpandedMap:MoveCompact(true)); combat=false
dragging=true; assert(not o.ExpandedMap:MoveCompact(true)); dragging=false
m.isSpanned=false; assert(not o.ExpandedMap:MoveCompact(true)); m.isSpanned=true
LeaMapsDB.ScaleWorldMap="On"
assert(not o.MapScale:GetState().available and not o.ExpandedMap:MoveCompact(true))
LeaMapsDB.ScaleWorldMap="Off"
-- An established provider can implement only the documented geometry-owner
-- method. Its numerical result, including zero, ends the dispatch.
local independentCalls, legacyCalls, legacyResult=0,0,nil
o.Bridges:Get("Leatrix").mapProvider.RefreshCoordinateFonts=function()
    independentCalls=independentCalls+1; return 3
end
o.Bridges:Register("LegacyFontProvider",{contract=1,
    data={ownership={{role="map.configurationOwner",name="OriginalOwner",order=1}}},
    mapProvider={owner="OriginalOwner",RefreshCoordinateFonts=function()
        legacyCalls=legacyCalls+1; return legacyResult
    end}})
o.CanvasMapPresentation.InstallFonts(o.Canvas,{})
assert(o.Canvas:RefreshExternalMapCoordinateFonts()==3 and legacyCalls==1 and independentCalls==1)
legacyResult=0
assert(o.Canvas:RefreshExternalMapCoordinateFonts()==0 and legacyCalls==2 and independentCalls==1)
legacyResult=2
assert(o.Canvas:RefreshExternalMapCoordinateFonts()==2 and legacyCalls==3 and independentCalls==1)
combat=true; assert(o.Canvas:RefreshExternalMapCoordinateFonts()==0 and legacyCalls==3); combat=false

o.API.RegisterAddonData("OtherMover",{ownership={{role="map.owner",name="OtherMover",order=10}}})
assert(owner()=="OtherMover" and not o.ExpandedMap:MoveCompact(true))
print("PASS: Leatrix default owner, single-reload opt-in/out, native toggles, version gates, independent overlays and guarded two-way fitted compact map")
