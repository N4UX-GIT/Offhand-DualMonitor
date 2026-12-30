local addon = {db={enabled=true,savedWorkspacePositions={},savedMainPositions={},openWorkspacePanels={}},
    UIControls={CreateFrame=function() end}, isRetail=true}
local combat = false
InCombatLockdown = function() return combat end
UIParent = {GetEffectiveScale=function() return .5 end}
local metrics = {isSpanned=true,gameLeft=1000,gameRight=2000,gameBottom=0,gameTop=800,
    workspaceLeft=0,workspaceRight=1000,workspaceBottom=0,workspaceTop=1200}
addon.Viewport = {GetMetrics=function() return metrics end}
assert(loadfile('Core/HUDCompatibility.lua'))('Offhand',addon)
dofile("tests/support/core-bridges.lua").Load(addon, { "Bridges/RestedXP/Bridge.lua" })
assert(loadfile('Core/Recovery.lua'))('Offhand',addon)
assert(loadfile('Core/CanvasPanelRegistry.lua'))('Offhand',addon)
local function frame(name,x,y,w,h,shown)
    return {name=name,x=x,y=y,w=w or 100,h=h or 100,shown=shown~=false,
        GetName=function(self) return self.name end,
        GetEffectiveScale=function() return .5 end,
        IsShown=function(self) return self.shown end,
        IsVisible=function(self) return self.shown end,
        GetEffectiveAlpha=function() return 1 end,
        GetLeft=function(self) return self.x end,
        GetBottom=function(self) return self.y end,
        GetTop=function(self) return self.y and self.y+self.h end,
        GetWidth=function(self) return self.w end,GetHeight=function(self) return self.h end,
        SetClampedToScreen=function() end, ClearAllPoints=function() end,
        SetPoint=function(self,_,_,_,x,y) self.x=x; self.y=y-self.h end}
end
local inspect = addon.Recovery.Inspect
assert(inspect(frame('partial',995,50),metrics)=='visible','partial overlap must stay put')
assert(inspect(frame('workspace',20,1000),metrics)=='visible')
assert(inspect(frame('void',1100,900),metrics)=='missing')
assert(inspect(frame('unresolved',nil,nil),metrics)=='missing')
assert(inspect(frame('dormant',10,10,100,100,false),metrics)=='hidden')
local forbidden = {IsForbidden=function() return true end,IsShown=function() error('forbidden inspected') end}
assert(inspect(forbidden,metrics)=='forbidden')
local canvas = {}
addon.Canvas = canvas
assert(loadfile('Core/CanvasPanelPlacement.lua'))('Offhand',addon)
local function no() return false end
local nativeGamepad, externalMap = false, false
canvas.CanManagePanelsFromAddon = function() return not nativeGamepad end
addon.CanvasPanelPlacement.InstallMainhand(canvas,{
    ShouldYieldFrameToExternalOwner=no,ShouldYieldWorldMap=function(name) return externalMap and name=='WorldMapFrame' end,
    IsForeverProfessionsPanel=no,IsForeverEditModeFrame=function(f) return f.hud end,
    IsWorldMapMaximized=function(f) return f==WorldMapFrame and f.maximized end,WithWorkspace=function(m) return m end,
    IsForeverSocialPositionRoot=no,IsUnsafeForPanelMutation=function(f) return f.protected end,RegisterSpecialFrame=function() end,
    SaveOpenWorkspacePanels=function() end,SaveForeverPanelOwnership=function() end,
    IsBackpackRoot=no,ClearOtherBackpackRootState=function() end,IsFrameOnWorkspace=function(f) return f.x and f.x<1000 end,
    GetNonMovablePanels=function() return {} end,
})
do
    local secret = {}
    CharacterFrame=frame('CharacterFrame',-80,120,400,500)
    CharacterFrame.GetParent=function() return UIParent end
    CharacterFrame.GetRect=function(self) return self.x,self.y,self.w,self.h end
    CharacterFrame.GetEffectiveScale=function() return .75 end
    CharacterFrame.GetPoint=function() return 'TOPLEFT',UIParent,'BOTTOMLEFT',-80,620 end
    CharacterFrame.SetPoint=function() error('diagnostic moved a panel') end
    addon.db.savedWorkspacePositions.CharacterFrame={x=120,y=620}
    ProfessionsFrame=frame('ProfessionsFrame',0,120)
    ProfessionsFrame.GetParent=CharacterFrame.GetParent
    ProfessionsFrame.GetRect=function() return secret,120,100,100 end
    ProfessionsFrame.GetPoint=function() return secret,UIParent,'BOTTOMLEFT',0,220 end
    SkillFrame={IsForbidden=function() return true end,IsShown=function() error('diagnostic inspected a forbidden panel') end}
    issecretvalue=function(value) return value==secret end
    combat=true
    local report=table.concat(canvas:GetPanelPlacementDiagnostics(),'\n')
    assert(report:find('CharacterFrame | parent=UIParent | rectUI=-120.0/180.0/600.0/750.0',1,true)
        and report:find('anchor=TOPLEFT/UIParent/BOTTOMLEFT/-80.0/620.0 | effScale=0.750 | saved=workspace',1,true))
    assert(report:find('ProfessionsFrame | parent=UIParent | rectUI=unavailable | anchor=unavailable',1,true)
        and report:find('SkillFrame | forbidden',1,true),'diagnostics must withhold restricted geometry in combat')
    assert(addon.db.savedWorkspacePositions.CharacterFrame.x==120)
    combat,issecretvalue=false,nil
    CharacterFrame,ProfessionsFrame,SkillFrame=nil,nil,nil
    addon.db.savedWorkspacePositions.CharacterFrame=nil
end
do
    local previousMap, previousTab, previousZone, previousAPI = WorldMapFrame, BattlefieldMapTab, BattlefieldMapFrame, C_Map
    local previousSecret, sentinel = issecretvalue, {}
    local function mapFrame(name,x,y,w,h)
        local f = frame(name,x,y,w,h)
        f.GetParent = function() return UIParent end
        f.GetRect = function(self) return self.x,self.y,self.w,self.h end
        f.GetPoint = function() return "TOPLEFT",UIParent,"BOTTOMLEFT",x,y+h end
        return f
    end
    local function report() return table.concat(canvas:GetPanelPlacementDiagnostics(),"\n") end
    do
        local previousSlot, previousFocus = GetUIPanel, GetMouseFoci
        InspectFrame = frame("InspectFrame", 80, 100)
        InspectFrame.CloseButton = {
            GetName = function() return "InspectFrameCloseButton" end,
            IsVisible = function() return true end,
            IsEnabled = function() return true end,
            IsMouseClickEnabled = function() return false end,
        }
        GetUIPanel = function(area) if area == "left" then return InspectFrame end end
        GetMouseFoci = function() return {InspectFrame.CloseButton} end
        local snapshot = report()
        assert(snapshot:find("left=InspectFrame | center=none | closeVisible=true | closeEnabled=true | closeMouse=false | mouseFocus=InspectFrameCloseButton", 1, true))
        InspectFrame.shown = false
        assert(not report():find("Inspect interaction", 1, true), "omit Inspect interaction fields when closed")
        GetUIPanel, GetMouseFoci, InspectFrame = previousSlot, previousFocus, nil
    end
    issecretvalue = function(value) return rawequal(value,sentinel) end
    WorldMapFrame = mapFrame("WorldMapFrame",10,20,400,200)
    WorldMapFrame.GetMapID = function() return 37 end
    WorldMapFrame.GetCanvasZoomPercent = function() return .375 end
    C_Map = {GetBestMapForUnit=function(unit) assert(unit=="player"); return 84 end}
    BattlefieldMapFrame = mapFrame("BattlefieldMapFrame",55,60,320,160)
    BattlefieldMapTab = mapFrame("BattlefieldMapTab",65,220,80,20)
    local text = report()
    assert(text:find("BattlefieldMapFrame | parent=UIParent | rectUI=55.0/60.0/320.0/160.0",1,true)
        and text:find("BattlefieldMapTab | parent=UIParent | rectUI=65.0/220.0/80.0/20.0",1,true))
    assert(text:find("World Map view | mapID=37 | nativeZoom=37.5% | playerMapID=84",1,true))
    do
        local oldClient, oldSlot, oldSpecial, oldBinding = addon.isForever, GetUIPanel, UISpecialFrames, GetBindingAction
        addon.isForever = true
        WorldMapFrame.IsMaximized = function() return false end
        GetUIPanel = function(area) if area == "fullscreen" then return WorldMapFrame end end
        UISpecialFrames = {"WorldMapFrame"}
        GetBindingAction = function(key, overrides)
            assert(key == "ESCAPE" and overrides == true)
            return "TOGGLEGAMEMENU"
        end
        local function mapEscape() return table.concat(canvas:GetPanelPlacementDiagnostics(true), "\n") end
        canvas.DescribeForeverMapFollow = function() return "entry world/1453 -> pvp/1460" end
        assert(mapEscape():find("World Map follow | entry world/1453 -> pvp/1460",1,true))
        assert(not report():find("World Map follow",1,true))
        canvas.DescribeForeverMapFollow = nil
        assert(not report():find("World Map Escape", 1, true))
        assert(mapEscape():find("shown=yes | onOffhand=yes | maximized=no | persistence=yes | slot=fullscreen | specialFrame=yes | binding=TOGGLEGAMEMENU", 1, true))
        GetUIPanel = function() return sentinel end
        UISpecialFrames = {sentinel}
        GetBindingAction = function() return sentinel end
        assert(mapEscape():find("slot=unavailable | specialFrame=unavailable | binding=unavailable", 1, true))
        combat = true
        assert(mapEscape():find("World Map Escape | deferred in combat", 1, true))
        combat = false
        addon.isForever, GetUIPanel, UISpecialFrames, GetBindingAction = oldClient, oldSlot, oldSpecial, oldBinding
    end
    BattlefieldMapFrame.shown=false
    BattlefieldMapTab.GetRect=function() error("restricted") end
    WorldMapFrame.GetMapID = function() return sentinel end
    WorldMapFrame.GetCanvasZoomPercent = function() error("restricted") end
    text=report()
    assert(text:find("shown=false | visible=false",1,true) and text:find("BattlefieldMapTab | parent=UIParent | rectUI=unavailable",1,true))
    assert(text:find("World Map view | mapID=unavailable | nativeZoom=unavailable | playerMapID=84",1,true))
    WorldMapFrame.GetMapID = function() return 37 end
    WorldMapFrame.GetCanvasZoomPercent = function() return 0 end
    C_Map.GetBestMapForUnit = function() return sentinel end
    assert(report():find("World Map view | mapID=37 | nativeZoom=0.0% | playerMapID=unavailable",1,true))
    local cameraReads=0
    WorldMapFrame.IsForbidden=function() return true end
    WorldMapFrame.GetMapID=function() cameraReads=cameraReads+1; return 42 end
    assert(report():find("World Map view | mapID=unavailable | nativeZoom=unavailable | playerMapID=unavailable",1,true) and cameraReads==0)
    WorldMapFrame.IsForbidden=nil; WorldMapFrame.shown=false
    assert(report():find("World Map view | mapID=unavailable",1,true) and cameraReads==0)
    WorldMapFrame.shown=true; WorldMapFrame.GetMapID=nil; WorldMapFrame.GetCanvasZoomPercent=nil
    BattlefieldMapFrame, BattlefieldMapTab, C_Map = nil,nil,nil
    text=report()
    assert(text:find("World Map view | mapID=unavailable | nativeZoom=unavailable | playerMapID=unavailable",1,true)
        and text:find("BattlefieldMapFrame | not loaded",1,true) and text:find("BattlefieldMapTab | not loaded",1,true))
    WorldMapFrame, BattlefieldMapTab, BattlefieldMapFrame, C_Map = previousMap, previousTab, previousZone, previousAPI
    issecretvalue = previousSecret
end
VisiblePanel=frame('VisiblePanel',100,100)
MissingPanel=frame('MissingPanel',1100,900)
BookPanel=frame('BookPanel',100,100,100,100,false)
MerchantFrame=frame('MerchantFrame',100,100,100,100,false)
UIPanelWindows={VisiblePanel={},MissingPanel={},BookPanel={},MerchantFrame={}}
for name in pairs(UIPanelWindows) do
    addon.db.savedWorkspacePositions[name]={x=100,y=200}
    addon.db.openWorkspacePanels[name]=true
end
ShowUIPanel=function(f) f.shown=true end
GetUIPanel=function() return nil end
local preview={}
local priorReport=canvas.lastGatherReport
local recovered
addon.WorkspaceVisuals={Recovery=function(_,list) recovered=list end}
assert(addon.Recovery:Run(preview))
assert(not recovered and table.concat(preview,",")=="BookPanel,MissingPanel")
assert(not BookPanel.shown and MissingPanel.x==1100 and addon.db.savedWorkspacePositions.MissingPanel
    and canvas.lastGatherReport==priorReport,"Preview wrote a position, opened a panel or replaced diagnostics")
VisiblePanel.x=2500
local selected={BookPanel=true,MissingPanel=true}
assert(addon.Recovery:Run(nil,selected))
assert(#recovered==2 and recovered[1]~=recovered[2])
for _,f in ipairs(recovered) do assert(f==MissingPanel or f==BookPanel) end
addon.WorkspaceVisuals=nil
assert(VisiblePanel.x==2500,"A newly missing panel was repaired without appearing in the preview")
VisiblePanel.x,MissingPanel.x,MissingPanel.y=100,1100,900
BookPanel.x,BookPanel.shown=100,false
for _,name in ipairs({"MissingPanel","BookPanel"}) do
    addon.db.savedWorkspacePositions[name]={x=100,y=200}
    addon.db.openWorkspacePanels[name]=true
end
local ok,_,moved=canvas:GatherSafeUIToMainhand(true)
assert(ok and moved==2 and VisiblePanel.x==100,'missing-only gather moved a visible panel')
assert(MissingPanel.x>=1000 and BookPanel.shown and BookPanel.x>=1000)
local function separated(a,b)
    return a.x+a.w<=b.x or b.x+b.w<=a.x or a.y+a.h<=b.y or b.y+b.h<=a.y
end
assert(separated(MissingPanel,BookPanel),"two recovered panels obscured one another")
do
    local x,y=MissingPanel.x,MissingPanel.y
    -- Reproduce the second confirmation after the first window is already visible.
    BookPanel.x,BookPanel.y=2400,900
    local names={}
    assert(addon.Recovery:Run(names) and #names==1 and names[1]=="BookPanel")
    assert(BookPanel.x==2400 and MissingPanel.x==x and MissingPanel.y==y)
    assert(addon.Recovery:Run(nil,{BookPanel=true}))
    assert(separated(MissingPanel,BookPanel) and MissingPanel.x==x and MissingPanel.y==y)
    local saved=addon.db.savedMainPositions.BookPanel
    assert(saved.x==BookPanel.x and saved.y==BookPanel:GetTop())
    assert(BookPanel.x>=1012 and BookPanel.x+BookPanel.w<=1988 and BookPanel.y>=12 and BookPanel:GetTop()<=788)
end
do
    -- A visible half-scale root blocks the centre only after conversion.
    local saved=addon.db.savedMainPositions
    local old=addon.db.savedWorkspacePositions
    addon.db.savedMainPositions={HalfScale={},Retired={},Forbidden={}}
    addon.db.savedWorkspacePositions={}
    HalfScale=frame("HalfScale",2900,700,200,200)
    HalfScale.GetEffectiveScale=function() return .25 end
    Retired={IsVisible=function() error("expired provider") end}
    Forbidden=forbidden
    SecondLost=frame("SecondLost",-400,20)
    ThirdLost=frame("ThirdLost",2400,20)
    UIPanelWindows.SecondLost={};UIPanelWindows.ThirdLost={}
    local requested={SecondLost=true,ThirdLost=true}
    assert(addon.Recovery:Run(nil,requested))
    local centre=frame("Centre",1450,350)
    assert(separated(SecondLost,centre) and separated(ThirdLost,centre) and separated(SecondLost,ThirdLost))
    assert(HalfScale.x==2900 and HalfScale.y==700)
    -- A visible movable window also occupies space before Offhand saves it.
    -- The preview must not write a position or reserve hidden overlays.
    addon.db.savedMainPositions={}
    HalfScale.IsMovable=function() return true end
    local transparent=frame("Transparent",1450,350)
    transparent.IsMovable=HalfScale.IsMovable
    transparent.GetEffectiveAlpha=function() return 0 end
    UIParent.GetChildren=function() return HalfScale,transparent,forbidden end
    SecondLost.x,ThirdLost.x=-400,2400
    local preview={}
    assert(addon.Recovery:Run(preview) and SecondLost.x==-400 and ThirdLost.x==2400)
    assert(addon.Recovery:Run(nil,requested))
    assert(separated(SecondLost,centre) and separated(ThirdLost,centre) and separated(SecondLost,ThirdLost),
        "a recovered window obscured the untracked movable window at the centre")
    assert(HalfScale.x==2900 and HalfScale.y==700 and not addon.db.savedMainPositions.HalfScale)
    HalfScale.shown=false
    SecondLost.x=-400
    addon.db.savedMainPositions={}
    assert(addon.Recovery:Run(nil,{SecondLost=true}))
    assert(SecondLost.x==1450 and SecondLost.y==350,"hidden windows must not displace a recovery")
    UIParent.GetChildren=nil
    SecondLost.w,SecondLost.h,SecondLost.x=1500,1100,2500
    assert(addon.Recovery:Run(nil,requested))
    assert(SecondLost.x==1012 and SecondLost:GetTop()==788,"oversized panel lost its title")
    UIPanelWindows.SecondLost,UIPanelWindows.ThirdLost=nil,nil
    HalfScale,Retired,Forbidden,SecondLost,ThirdLost=nil,nil,nil,nil,nil
    addon.db.savedWorkspacePositions,addon.db.savedMainPositions=old,saved
end
assert(not MerchantFrame.shown,'recovery must not show a dead NPC interaction')
assert(addon.db.savedWorkspacePositions.VisiblePanel,'visible workspace ownership was retired')
BookPanel.shown=false
addon.db.savedWorkspacePositions.BookPanel={x=100,y=200}
addon.db.openWorkspacePanels.BookPanel=true
GetUIPanel=function() return VisiblePanel end
canvas:GatherSafeUIToMainhand(true)
assert(not BookPanel.shown,'hidden panel reopened into an occupied native slot')

PVEFrame=frame('PVEFrame',200,100)
GroupFinderFrame=frame('GroupFinderFrame',200,100)
GroupFinderFrame.GetParent=function() return PVEFrame end
GroupFinderFrame.SetPoint=function() error('gather moved a native Group Finder child') end
UIPanelWindows.PVEFrame={};UIPanelWindows.GroupFinderFrame={}
addon.db.savedWorkspacePositions.GroupFinderFrame={x=200,y=200}
local writes, point = 0,PVEFrame.SetPoint
PVEFrame.SetPoint=function(self,...) writes=writes+1;point(self,...) end
local untracked=frame('UntrackedMenu',300,100)
UntrackedMenu=untracked
local unsupported=frame('UnsupportedProtected',400,100);unsupported.protected=true
unsupported.IsProtected=function() return true end
local hudRoot=frame('NativeHUD',500,100);hudRoot.hud=true
for _, f in ipairs({untracked,unsupported,hudRoot}) do f.IsMovable=function() return true end end
UIParent.GetChildren=function() return untracked,unsupported,hudRoot end
local gathered,_,_,skipped=canvas:GatherSafeUIToMainhand()
assert(gathered and writes==1,'gather must deduplicate Group Finder content to one outer root')
assert(untracked.x>=1000,'broad gather missed an untracked movable top-level window')
assert(unsupported.x==400 and hudRoot.x==500 and skipped>=2,'unsupported roots must stay put and be counted')
local reasons=table.concat(canvas.lastGatherReport,',')
assert(reasons:find('UnsupportedProtected=protected-unregistered',1,true)
    and reasons:find('NativeHUD=native-HUD-or-EditMode',1,true),'gather must report the actual exclusion reasons')
UIParent.GetChildren=nil

-- The map body overlaps Mainhand, but its entire drag handle is above it.
assert(loadfile('Core/CanvasForeverMap.lua'))('Offhand',addon)
assert(loadfile('Core/CanvasFrameState.lua'))('Offhand',addon)
addon.isForever=true
addon.CanvasCompatibility={IsForeverSelfManagedBag=no}
local map=frame('WorldMapFrame',1150,200,600,900)
WorldMapFrame=map
UIPanelWindows.WorldMapFrame={}
local scaleWrites=0
function map:SetScale() scaleWrites=scaleWrites+1 end
function map:IsMaximized() return self.maximized end
local mapMoves, moveMap=0,map.SetPoint
function map:SetPoint(...)
    mapMoves=mapMoves+1
    moveMap(self,...)
end
-- The full addon supplies this same title-reachability policy from Init.lua.
function addon:IsWindowReachable(left,top,width,m)
    return top>=m.gameBottom+16 and top<=m.gameTop+2
        and math.min(left+width,m.gameRight)-math.max(left,m.gameLeft)>=math.min(48,width)
end
assert(inspect(map,metrics)=='missing','the visible map body masked an unreachable drag handle')
addon.db.savedWorkspacePositions.WorldMapFrame={x=1150,y=1100}
nativeGamepad=true
canvas:GatherSafeUIToMainhand(true,map)
assert(mapMoves==0,'map recovery moved the registered native Gamepad map')
nativeGamepad=false
externalMap=true
canvas:GatherSafeUIToMainhand(true,map)
assert(mapMoves==0,'map recovery moved an externally owned map')
externalMap=false
addon.CanvasFrameState.SetDragging(map,true)
canvas:GatherSafeUIToMainhand(true,map)
assert(mapMoves==0,'map recovery interrupted a drag')
addon.CanvasFrameState.SetDragging(map,false)
map.maximized=true
canvas:GatherSafeUIToMainhand(true,map)
assert(mapMoves==0,'map recovery moved the maximized map')
map.maximized=false
local savedWorkspace=addon.db.savedWorkspacePositions.WorldMapFrame
local setPoint=map.SetPoint
map.SetPoint=function() end -- Model a competing writer leaving the title out of reach.
local gatheredMap,_,reportedMove,reportedSkip=canvas:GatherSafeUIToMainhand(true,map)
assert(gatheredMap and reportedMove==0 and reportedSkip==1 and addon.db.savedWorkspacePositions.WorldMapFrame==savedWorkspace,
    'map recovery retired the saved placement without verifying the title')
map.SetPoint=setPoint
ok,_,moved=canvas:GatherSafeUIToMainhand(true,map)
assert(ok and moved==1 and mapMoves==1 and map:GetTop()==788,'oversized map recovery did not place the handle inside Mainhand')
assert(inspect(map,metrics)=='visible' and not addon.db.savedWorkspacePositions.WorldMapFrame
    and addon.db.savedMainPositions.WorldMapFrame.y==788,'map recovery did not retain reachable Mainhand ownership')
canvas:GatherSafeUIToMainhand(true,map)
assert(mapMoves==1,'missing-only recovery moved a map with a reachable handle')
map.shown=false
addon.db.savedWorkspacePositions.WorldMapFrame={x=1150,y=1100}
addon.db.openWorkspacePanels.WorldMapFrame=true
canvas:GatherSafeUIToMainhand(true,map)
assert(not map.shown and mapMoves==1,'gather reopened a closed map')
assert(scaleWrites==0,'missing-only map recovery changed scale')
WorldMapFrame=nil
UIPanelWindows.WorldMapFrame=nil
addon.isForever=false

-- Only the active anonymous RestedXP guide is eligible for explicit recovery.
local guide = frame(nil, 1100, 900)
local anonymous = frame(nil, 1100, 900)
anonymous.IsMovable = function() return true end
local arrow = frame('RXPG_ARROW', 1200, 300)
RXPG_ARROW = arrow
RXPV2GuideWindow = {frame=guide}
UIParent.GetChildren = function() return guide, anonymous, arrow end
guide.SetClampedToScreen = function() error('recovery changed the guide clamp policy') end
addon.db.openWorkspacePanels.BookPanel = nil
local function recoverGuide(expected)
    local success, _, count = addon.Recovery:Run()
    assert(success and count == expected, 'unexpected RestedXP V2 recovery count')
end
recoverGuide(1)
assert(guide.x >= metrics.gameLeft and inspect(guide, metrics) == 'visible',
    'missing RestedXP V2 guide must land on Mainhand')
assert(arrow.x == 1200 and arrow.y == 300 and anonymous.x == 1100,
    'guide recovery moved the arrow or another anonymous frame')
assert(not addon.db.savedMainPositions.RXPV2GuideWindow,
    'the RestedXP widget key must not be recorded as a global frame name')
assert(table.concat(canvas.lastGatherReport, ','):find('RXPV2GuideWindow=moved', 1, true),
    'RestedXP guide recovery must be included in the moved report')
recoverGuide(0)
guide.x, guide.y = 995, 100
recoverGuide(0)
assert(guide.x == 995, 'a guide intersecting a physical display must stay put')
guide.x, guide.y, guide.shown = 1100, 900, false
recoverGuide(0)
assert(not guide.shown and guide.y == 900, 'a hidden guide must stay hidden')
guide.shown, guide.protected = true, true
recoverGuide(0)
assert(guide.y == 900, 'a protected guide must stay put')
UIParent.GetChildren, RXPV2GuideWindow, RXPG_ARROW = nil, nil, nil

-- Hidden Extra Abilities is actionable only while the native action exists;
-- visible or dormant HUD systems never become layout-repair requests.
Enum={EditModeSystem={ExtraAbilities=7,Minimap=8}}
ExtraAbilityContainer=frame('ExtraAbilityContainer',1200,40,250,120,false)
MinimapCluster=frame('MinimapCluster',900,700) -- visible on both displays
local available=true
C_ActionBar={HasExtraActionBar=function() return available end}
local requests
addon.Mainhand={CreateOrUpdateEditModeLayout=function(_,options)
    requests=options.repairSystems; return true,'Test layout',#requests,'active'
end}
preview={}
assert(addon.Recovery:Run(preview) and requests==nil and table.concat(preview,","):find("ExtraAbilityContainer",1,true))
ok=addon.Recovery:Run()
assert(ok and #requests==1 and requests[1].system==7,'missing HUD repair included a visible system')
assert(requests[1].anchorInfo.offsetX>1000 and requests[1].anchorInfo.offsetX<2000)
requests=nil;available=false
assert(addon.Recovery:Run() and requests==nil,'inactive ability was treated as missing')
ExtraAbilityContainer.shown=true;ExtraAbilityContainer.x=1100
available=true
assert(addon.Recovery:Run() and requests==nil,'visible ability must remain where the player placed it')
local previousCompatibility = addon.HUDCompatibility
addon.HUDCompatibility = {IsExternallyOwnedEditModeSystem=function(entry) return entry.system==8 end}
MinimapCluster.x = -500
requests = nil
assert(addon.Recovery:Run() and requests==nil,
    'missing-only recovery must not offer a native anchor repair for an externally owned minimap')
addon.HUDCompatibility = previousCompatibility
MinimapCluster.x = 900
combat=true
local success,why=addon.Recovery:Run()
assert(not success and why=='combat')
combat=false

-- Confirmation is inert until acceptance, cancellable by doing nothing, and
-- a second acceptance cannot run the same layout-changing action twice.
StaticPopupDialogs={};ACCEPT='Accept';CANCEL='Cancel'
local popupData
addon.ShowPopup=function(_,key,_,_,data) popupData=data end
assert(loadfile('UI/OptionsActions.lua'))('Offhand',addon)
local calls=0
addon.OptionsActions.ConfirmRecovery('warning',function() calls=calls+1 end)
assert(calls==0 and StaticPopupDialogs.OFFHAND_CONFIRM_RECOVERY.button2=='Cancel')
StaticPopupDialogs.OFFHAND_CONFIRM_RECOVERY.OnAccept(nil,popupData)
StaticPopupDialogs.OFFHAND_CONFIRM_RECOVERY.OnAccept(nil,popupData)
assert(calls==1,'confirmation did not gate the recovery action exactly once')
print('PASS: missing-only recovery preserves visible UI, respects native visibility, and confirms before mutations')
