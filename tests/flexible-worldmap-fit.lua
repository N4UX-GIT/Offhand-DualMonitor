-- Real configuration/restore paths with synthetic frame geometry. This does
-- not emulate native map providers, protected clicks or client lifecycle.
local cases=0
local function boot(ratio,area,inherited,owner,onDrop)
 local env=setmetatable({},{__index=_G});env._G=env
 local a={isRetail=true,tocVersion=120105,db={enabled=true,persistentWorkspacePanels=true,
  workspaceMapScale=1.1,mainMapScale=1,savedWorkspacePositions={WorldMapFrame={x=18.287,y=1919.048,canvasLeft=0,canvasBottom=0,canvasWidth=1097.143,canvasHeight=1950.476}},savedMainPositions={}},Canvas={}}
 env.InCombatLockdown=function()return env.combat end
 env.GetCVar=function()return '1'end
 env.C_AddOns={IsAddOnLoaded=function(name)return owner and name==owner or false end}
 env.UIParent={GetEffectiveScale=function()return .8 end}
 local m={isSpanned=true,screenWidth=2560*ratio,physicalWidth=2560,gameLeft=512*ratio,gameRight=2048*ratio,gameBottom=0,gameTop=1440*ratio,gameWidth=1536*ratio,gameHeight=1440*ratio,
  workspaceRegions={{id='workspace-a',x=area[1]*ratio,y=area[2]*ratio,width=area[3]*ratio,height=area[4]*ratio}},primaryWorkspaceRegion='workspace-a'}
 a.Viewport={GetMetrics=function()return m end}
 local function load(path)local f=assert(loadfile(path));setfenv(f,env);f('Offhand',a)end
 load('Core/WorkspaceRegions.lua');load('Core/CanvasCompatibility.lua');load('Core/Bridges.lua')
 for _,path in ipairs({'Bridges/ClassicUIForever/Bridge.lua','Bridges/Leatrix/Maps.lua','Bridges/Mapster/Bridge.lua','Bridges/MoveAny/Bridge.lua','Bridges/OneForAll/Bridge.lua','Bridges/OpenMap/Data.lua'})do load(path)end
 load('Core/CanvasPanelRegistry.lua');load('Core/CanvasPersistence.lua');load('Core/CanvasPanelPlacement.lua')
 a.CanvasFrameState={IsEvicting=function()return false end}
 load('Core/CanvasMapPresentation.lua')
 local f={scale=.8,x=200,y=1100,w=1000,h=650,writes=0,scaleWrites={}}
 function f:GetName()return 'WorldMapFrame'end
 function f:GetWidth()return self.w end;function f:GetHeight()return self.h end
 function f:GetScale()return self.scale end
 function f:GetEffectiveScale()return self.scale*.8*inherited end
 function f:SetScale(v)
  self.scale=v;self.writes=self.writes+1;self.scaleWrites[#self.scaleWrites+1]=v
 end
 function f:SetIgnoreParentScale()end
 function f:GetLeft()return self.x end;function f:GetTop()return self.y end
 function f:ClearAllPoints()self.writes=self.writes+1 end
 function f:SetPoint(_,_,_,x,y)self.x=x;self.y=y;self.writes=self.writes+1 end
 function f:SetClampedToScreen()end
 env.WorldMapFrame=f
 local services=setmetatable({WithWorkspace=function(metrics)return metrics end, OnPanelDragStop=onDrop,
  IsWorldMapMaximized=function()return env.maximized end,
  ShouldYieldWorldMap=a.CanvasCompatibility.ShouldYieldWorldMap,
  ShouldYieldFrameToExternalOwner=a.CanvasCompatibility.ShouldYieldFrameToExternalOwner,
  IsFrameOnWorkspace=function(frame)return a.WorkspaceRegions:ContainsFrame(m,frame,false)end,
  RestoreWorkspacePosition=function(frame)return a.Canvas:RestoreWorkspacePosition(frame)end},
  {__index=function()return function()return false end end})
 a.Canvas.ShouldDeferSecondaryChatRestore=function()return false end
 a.Canvas.PlaceForSingleScreenRecovery=function()end
 a.CanvasPanelPlacement.InstallMainhand(a.Canvas,services)
 a.Canvas.RestoreWorkspacePosition=a.CanvasPersistence.InstallRestore(a.Canvas,services)
 a.CanvasMapPresentation.InstallConfiguration(a.Canvas,services)
 a.CanvasMapPresentation.InstallBootstrap(a.Canvas,services)
 a.Canvas.OnPanelDragStop=a.CanvasPersistence.InstallDrag(a.Canvas,services)
 a.Canvas.SetWorkspacePanelOpen=function()end
 return a,f,env,m
end
do
    local drops = 0
    local a, map, env, metrics = boot(1, {0, 0, 1440, 2560}, 1, nil, function(_, stopped)
        assert(stopped, "DragonUI already stopped the map drag")
        drops = drops + 1
    end)
    a.isRetail, a.isLegacyWrath = false, true
    env.CreateFrame = function() return {RegisterEvent = function() end, SetScript = function() end} end
    a.API.RegisterGeometryCallback = function() end
    local layout = assert(loadfile("Bridges/DragonUI/Layout.lua"))
    setfenv(layout, env)
    layout("Offhand", a)
    local hooks = {}
    env.DragonUIWorldMapTitleBar = {HookScript = function(_, event, callback)
        assert(not hooks[event], "reconfiguring the map installed duplicate drag hooks")
        hooks[event] = callback
    end}
    a.Canvas:ConfigureWorldMap()
    a.Canvas:ConfigureWorldMap()
    hooks.OnDragStart()
    hooks.OnDragStop()
    assert(drops == 0)
    hooks.OnDragStart()
    map.y = map.y + 100
    hooks.OnDragStop()
    assert(drops == 1)
    hooks.OnDragStart()
    map.y = map.y + 100
    metrics.isSpanned = false
    hooks.OnDragStop()
    assert(drops == 1, "a Restore during a drag must preserve the workspace position")
end
for _,ratio in ipairs({.5,1,1.0238095})do
 for _,area in ipairs({{0,0,512,1440},{0,720,640,720},{2048,0,512,640}})do
  for _,inherited in ipairs({1,1.25})do
   local a,f,env,m=boot(ratio,area,inherited)
   a.Canvas:RestoreWorkspacePosition(f)
   local x,y,w,h=a.WorkspaceRegions:FrameRect(f)
   local r=m.workspaceRegions[1]
   assert(x>=r.x+12-.01 and x+w<=r.x+r.width-12+.01 and y<=r.y+r.height-12+.01 and y-h>=r.y+12-.01,'Map escaped selected region')
   assert(a.db.workspaceMapScale==1.1,'Fitting changed the saved scale preference')
   assert(a.db.savedWorkspaceRegionLegacyPositions.WorldMapFrame.canvasWidth==1097.143,'Legacy position backup was lost')
   local writes=f.writes;env.combat=true;a.Canvas:ConfigureWorldMap();a.Canvas:RestoreWorkspacePosition(f);assert(f.writes==writes,'Combat guard lost')
   env.combat=false;env.maximized=true;a.Canvas:ConfigureWorldMap();a.Canvas:RestoreWorkspacePosition(f);assert(f.writes==writes,'Maximized native map was changed')
   for _,owner in ipairs({'OpenMap','MoveAny','ClassicUIForever','Leatrix_Maps','Mapster'})do
    local ext,map=boot(ratio,area,inherited,owner);local position=ext.db.savedWorkspacePositions.WorldMapFrame
    ext.Canvas:ConfigureWorldMap();ext.Canvas:RestoreWorkspacePosition(map)
    assert(map.writes==0 and map.scale==.8 and map.x==200 and ext.db.savedWorkspacePositions.WorldMapFrame==position,'External geometry ownership lost: '..owner)
   end
   cases=cases+1
  end
 end
end
print('PASS: '..cases..' centered/stacked/corner World Map fits, inherited scaling, legacy preservation and combat/maximized/external-owner guards')

-- An upper workspace can have ample width and little height. No callback
-- should observe the width-only scale before the map is fitted vertically.
local addon, map = boot(1, {0, 1440, 2500, 520}, 1.25)
addon.isForever, addon.isRetail, addon.tocVersion = true, false, 16001
addon.db.workspaceMapScale = 'AUTO'
local fitted = (520 - 24) / map:GetHeight() / 1.25
addon.Canvas:ConfigureWorldMap()
assert(#map.scaleWrites == 1 and math.abs(map.scaleWrites[1] - fitted) < .00001,
    'Forever keyboard map applied an oversized intermediate scale')
addon.Canvas:ConfigureWorldMap()
assert(#map.scaleWrites == 1 and addon.db.workspaceMapScale == 'AUTO',
    'reconfiguring a fitted map rewrote its scale or its preference')
addon.db.workspaceMapScale = .55
addon.Canvas:ConfigureWorldMap()
assert(#map.scaleWrites == 2 and map.scale == .55, 'the explicit smaller scale was not preserved')
print('PASS: Forever stacked keyboard map applies the fitted scale once')

do
    local a, f = boot(1, {0, 0, 724, 1400}, .8)
    a.db.workspaceMapScale = 'AUTO'
    a.Canvas:ConfigureWorldMap()
    assert(math.abs(f:GetWidth() * f.scale * .8 - 700) < .001,
        'Auto-Fit must use the available screen space with an inherited scale below 100%')
end

-- Release a scaled native map on Mainhand, then transfer from a wide saved
-- workspace to a narrower monitor. Exercise the actual mouse-up persistence.
do
    local a, f, _, m = boot(1, {0, 0, 1400, 1800}, 1.25)
    a.isForever, a.isRetail = true, false
    m.gameLeft, m.gameRight, m.gameWidth = 1400, 3600, 2200
    m.workspaceRegions[2] = {id='narrow', x=3600, y=0, width=700, height=540}
    a.db.workspaceMapScale, a.db.mainMapScale = 'AUTO', .85
    f.scale = .68
    f.x, f.y = 1700 / (.68 * 1.25), 1100 / (.68 * 1.25)
    a.Canvas.OnPanelDragStop(f, true)
    local drop = a.db.savedMainPositions.WorldMapFrame
    assert(f.scale == .85 and math.abs(drop.x-1700)<.001 and math.abs(drop.y-1100)<.001,
        'scaled Mainhand drop lost its preferred scale or hardware release point')
    a.db.savedWorkspacePositions.WorldMapFrame = {x=20,y=1300,regionId='workspace-a'}
    a.db.workspaceMapScale = nil -- an existing unconfigured workspace also fits
    f.x, f.y = 3612 / (.85*1.25), 528 / (.85*1.25)
    a.Canvas.OnPanelDragStop(f, true)
    drop = a.db.savedWorkspacePositions.WorldMapFrame
    local x,y,width,height = a.WorkspaceRegions:FrameRect(f)
    assert(drop and drop.regionId == 'narrow' and not a.db.savedMainPositions.WorldMapFrame)
    assert(x>=3611.99 and x+width<=4288.01 and y-height>=11.99 and y<=528.01,
        'Auto-Fit used the previous workspace or routed the drop to Mainhand')
end

do
    local a, map, env = boot(1, {0,0,1400,1800}, 1, 'OneForAll')
    a.isForever, a.isRetail = true, false
    map.ofaMovable = true
    env.OneForAllDB = {qol = {moveWindows = false, resizeWindows = false}}
    local settings = assert(loadfile('Core/MapScale.lua'))
    setfenv(settings,env)
    a.Canvas.IsFrameOnWorkspace = function() return true end
    settings('Offhand',a)
    for _,move in ipairs({false,true}) do
        for _,resize in ipairs({false,true}) do
            env.OneForAllDB.qol.moveWindows,env.OneForAllDB.qol.resizeWindows = move,resize
            local state = a.MapScale:GetState()
            assert(state.owner == (move and 'OneForAll' or nil))
            assert(state.scaleOwner == (resize and 'OneForAll' or nil))
            assert(state.available == (not move and not resize))
            assert(state.helpKey == ((move or resize) and 'MAP_SCALE_ONEFORALL' or nil))
            local count = #map.scaleWrites
            a.Canvas:ConfigureWorldMap()
            if move or resize then assert(#map.scaleWrites==count, 'OneForAll scale was overwritten') end
        end
    end
    map.ofaMovable = nil
    assert(a.MapScale:GetState().available, 'a loaded mover without hooks claimed the map')
end

do
    local a, f = boot(1, {0, 0, 1100, 1950}, 1)
    a.isForever, a.isRetail = true, false
    a.db.keepMapToggleOpen, a.db.workspaceMapScale = true, 'AUTO'
    f.w, f.h = 1004, 689
    f.minimizedWidth, f.minimizedHeight, f.questLogWidth = 702, 534, 333
    local shown, sidebar = false, true
    function f:IsShown() return shown end
    function f:ShouldBeMinimized() return true end
    function f:ShouldShowQuestLogPanel() return sidebar end
    for _, withLog in ipairs({true, false}) do
        sidebar, shown, f.w, f.h = withLog, false, 1004, 689
        a.Canvas:ConfigureWorldMap()
        local before = f.scale
        shown, f.w, f.h = true, withLog and 1035 or 702, 534
        a.Canvas:ConfigureWorldMap()
        assert(math.abs(f.scale - before) < .00001, 'first native open must retain its prepared scale')
    end
end

-- Use the settings entry point. At 50% the old anchor offsets temporarily
-- put the map on the left workspace, until restore places it on Mainhand.
do
    local a, f, env, metrics = boot(1, {0, 0, 1440, 2560}, 1)
    a.isForever, a.isRetail, a.tocVersion = true, false, 16001
    metrics.gameLeft, metrics.gameRight, metrics.gameWidth = 1440, 4000, 2560
    a.db.savedWorkspacePositions.WorldMapFrame = nil
    a.db.workspaceMapScale = 'AUTO'
    a.Canvas.IsFrameOnWorkspace = function(frame)
        return a.WorkspaceRegions:ContainsFrame(metrics, frame, false)
    end
    local scaleModule = assert(loadfile('Core/MapScale.lua'))
    setfenv(scaleModule, env)
    scaleModule('Offhand', a)
    f.x, f.y, f.scale = 1452, 1428, 1
    assert(a.MapScale:Set(2.5) and f.scale > 2)
    assert(a.MapScale:Set(.5) and a.db.mainMapScale == .5)
    assert(f.scale == .5 and not a.Canvas.IsFrameOnWorkspace(f),
        'unpinned Mainhand restore replaced 50% with the workspace fit')
    assert(a.db.workspaceMapScale == 'AUTO' and not a.db.savedWorkspacePositions.WorldMapFrame
        and not a.db.savedMainPositions.WorldMapFrame, 'scaling pinned the map or changed the other display')
end
