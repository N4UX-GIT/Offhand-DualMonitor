local a={db={enabled=true,workspaceMapScale='AUTO',savedWorkspacePositions={},savedMainPositions={},
    persistentWorkspacePanels=false},Canvas={},CanvasFrameState={IsEvicting=function()return false end}}
InCombatLockdown=function()return false end
GetCVar=function()return '1'end
C_AddOns={IsAddOnLoaded=function()return false end}
UIParent={GetEffectiveScale=function()return 1 end}
assert(loadfile('Core/WorkspaceRegions.lua'))('Offhand',a)
assert(loadfile('Core/WorkspaceScale.lua'))('Offhand',a)
assert(loadfile('Core/CanvasCompatibility.lua'))('Offhand',a)
assert(loadfile('Core/CanvasPanelRegistry.lua'))('Offhand',a)
assert(loadfile('Core/CanvasPersistence.lua'))('Offhand',a)
assert(loadfile('Core/CanvasMapPresentation.lua'))('Offhand',a)
local m={isSpanned=true,workspaceScaleLayout='map-desktop',screenWidth=3000,physicalWidth=3000,
    gameLeft=0,gameRight=1000,gameBottom=0,gameTop=1000,gameWidth=1000,gameHeight=1000,
    primaryWorkspaceRegion='a',workspaceRegions={{id='a',x=1000,y=0,width=1000,height=1000},
        {id='b',x=2000,y=0,width=1000,height=1000}},
    workspaceLeft=1000,workspaceRight=2000,workspaceBottom=0,workspaceTop=1000,workspaceWidth=1000,workspaceHeight=1000}
a.Viewport={GetMetrics=function()return m end}
local map={scale=1,w=600,h=300}
function map:GetName()return 'WorldMapFrame'end
function map:GetWidth()return self.w end;function map:GetHeight()return self.h end
function map:GetScale()return self.scale end;function map:GetEffectiveScale()return self.scale end
function map:SetScale(v)self.scale=v end
function map:IsShown()return true end
function map:SetIgnoreParentScale()end
function map:GetLeft()return 1100/self.scale end;function map:GetTop()return 900/self.scale end
WorldMapFrame=map
local owner=true
function a.Canvas:CanScaleWorkspacePanel()return owner end
function a.Canvas:RestoreWorkspacePosition(f)self:ConfigureWorldMap()end
local services=setmetatable({WithWorkspace=function(x)return x end,IsFrameOnWorkspace=function()return true end},
    {__index=function()return function()return false end end})
a.CanvasMapPresentation.InstallConfiguration(a.Canvas,services)
local S=a.WorkspaceScale
local base=(1000-24)/600
a.Canvas:ConfigureWorldMap();assert(math.abs(map.scale-base)<.0001)
assert(S:SetSetting(m,'a',.5)) -- unsaved, visible workspace map refreshes too
assert(math.abs(map.scale-base*.5)<.0001,'Visible Auto map did not refresh from settings')
assert(S:SetSetting(m,'b',.8));assert(math.abs(map.scale-base*.5)<.0001,'Another region changed this map')
a.db.savedWorkspacePositions.WorldMapFrame={x=2100,y=900,regionId='b'}
a.Canvas:ConfigureWorldMap();assert(math.abs(map.scale-base*.8)<.0001)
assert(S:SetSetting(m,'b',1.5));assert(map.scale*map.w<=976.001,'Auto map enlargement escaped width fit')
map.h=900;assert(S:SetSetting(m,'b',1.4));assert(map.scale*map.h<=976.001,'Auto map escaped height fit')
map.h=300;a.db.workspaceMapScale=1.1
S:Refresh();assert(map.scale==1.1 and not S.maps[map],'Explicit map size was overridden or retained stale ownership')
a.db.workspaceMapScale='AUTO';map.h=300
assert(S:SetSetting(m,'b',.5));assert(S.maps[map])
owner=false;a.db.enabled=false;local old=map.scale;S:RestoreAll();assert(map.scale==old,'Disable wrote over an external map owner')
owner=true;a.db.enabled=true
assert(S:SetSetting(m,'b',.6));a.db.enabled=false;S:RestoreAll()
assert(math.abs(map.scale-base)<.0001,'Disable did not release the Auto map multiplier')
print('PASS: settings refresh routes through the map owner, per-region Auto fitting, explicit sizes and conditional release')

-- Forever's windowed native map can remain hidden for the full display change.
-- An explicit destination scale should last only as long as the span.
a.isForever=true
a.db.enabled=true
a.db.mainMapScale=1
a.db.workspaceMapScale=2.03
a.db.savedWorkspacePositions.WorldMapFrame={x=2200,y=900}
m={isSpanned=true,gameWidth=2133,gameHeight=1200,workspaceWidth=2133,workspaceHeight=1200}
map.scale,map.w,map.h=1.2,1035,534
function UIParent:GetEffectiveScale()return .64 end
function map:GetEffectiveScale()return self.scale*.64 end
function map:IsShown()return false end
function map:IsMaximized()return self.fullscreen end
function map:ClearAllPoints()self.reanchored=true end
function map:SetPoint()self.reanchored=true end
local function span()
    m.isSpanned=true
    a.Canvas:ConfigureWorldMap()
    a.Canvas:ConfigureWorldMap()
    assert(map.scale==2.03,'Repeated workspace fit changed the explicit scale')
end
span()
m.isSpanned=false
S:Refresh()
assert(math.abs(map:GetEffectiveScale()-.768)<.0001 and not S.maps[map] and not map.reanchored,
    'Hidden map retained its workspace scale or was reanchored on unspan')
span()
a.Canvas:ConfigureWorldMap('MAINHAND')
assert(map.scale==1)
a.Canvas:ConfigureWorldMap('WORKSPACE')
assert(map.scale==2.03)
m.isSpanned=false
assert(S:Apply(map,false,m) and map.scale==1.2,'Placement measured the map before releasing the span')
assert(a.db.workspaceMapScale==2.03 and a.db.mainMapScale==1 and a.db.savedWorkspacePositions.WorldMapFrame)
m.isSpanned=true
a.Canvas:ConfigureWorldMap('MAINHAND')
a.db.enabled=false
S:RestoreAll()
assert(map.scale==1.2,'Disabling on Mainhand did not restore the original native scale')
a.db.enabled=true
a.db.workspaceMapScale='AUTO'
a.Canvas:ConfigureWorldMap()
assert(map.scale>2)
m.isSpanned=false
S:Refresh()
assert(map.scale==1.2,'Automatic workspace fit leaked into the single window')
a.db.workspaceMapScale=2.03
span()
map.scale=1.37
m.isSpanned=false
S:Refresh()
assert(map.scale==1.37 and not S.maps[map],'Overwrote a newer map scale')
-- DPP applies its modifier again to a new base on the next manager pass.
-- A 120% window must not grow to 144% on the second unspan.
for pass=1,2 do
    map.scale=1.2
    span()
    a.Bridges={HasRole=function(_,name,accept)
        return name=='map.nativeScaleMultiplier' and accept({matches=function(value)return value==1.2 end})
    end}
    m.isSpanned=false
    S:Refresh()
    map.scale=map.scale*1.2
    assert(map.scale==1.2,'Restored map included the suite size twice')
    a.Bridges=nil
end
for _,role in ipairs({'map.scaleOwner','map.configurationOwner','fullscreen','unavailable'}) do
    map.scale=1.2
    span()
    a.Bridges={HasRole=function(_,name)return role==name end}
    owner=role~='unavailable'
    map.fullscreen=role=='fullscreen'
    m.isSpanned=false
    S:Refresh()
    assert(map.scale==2.03 and not S.maps[map],'Overrode '..role..' at single-screen release')
    a.Bridges,owner,map.fullscreen=nil,true,nil
end
print('PASS: Forever restores the native map scale across display changes and respects later ownership')
