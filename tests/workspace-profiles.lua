local addon={db={enabled=true,hudScale=0.7,deckWidthRatio=.36,
    workspaceMapScale="AUTO",mainMapScale="AUTO",
    savedWorkspacePositions={WorldMapFrame={x=12,y=900,regionId="a",regionX=.1,regionY=.9}},
    savedMainPositions={},openWorkspacePanels={WorldMapFrame=true},
    workspacePanelRoutes={spells="b"},workspaceRegionThemes={b={theme="OBSIDIAN"}}}}
local combat=false
InCombatLockdown=function()return combat end
assert(loadfile('Core/WorkspaceProfiles.lua'))('Offhand',addon)
local p=addon.WorkspaceProfiles
local list,id=p:List();assert(#list==1 and id=='default')
local original=addon.db.savedWorkspacePositions
assert(p:Create(' Raid '));local _,raid=p:List()
assert(raid~='default' and addon.db.savedWorkspacePositions~=original)
addon.db.savedWorkspacePositions.WorldMapFrame.x=77
addon.db.workspaceRegionThemes.b.theme='PITCH_BLACK'
addon.db.workspaceMapScale,addon.db.mainMapScale=1.25,1.5
addon.db.externalMapAutoFitOwner='OpenMap'
addon.db.zoneMapDestination='b'
assert(p:Activate('default'))
assert(addon.db.zoneMapDestination==nil, 'A default preset opted into Zone Map positioning')
assert(addon.db.savedWorkspacePositions.WorldMapFrame.x==12 and addon.db.workspaceRegionThemes.b.theme=='OBSIDIAN')
assert(addon.db.workspaceMapScale=="AUTO" and addon.db.mainMapScale=="AUTO",
    "Auto-Fit map preferences must round-trip with a saved workspace profile")
assert(not addon.db.externalMapAutoFitOwner, "a legacy profile must not enable external transfer fitting")
assert(p:Activate(raid))
assert(addon.db.zoneMapDestination=='b', 'A named preset lost its independent Zone Map destination')
assert(addon.db.savedWorkspacePositions.WorldMapFrame.x==77 and addon.db.workspaceRegionThemes.b.theme=='PITCH_BLACK')
assert(addon.db.workspaceMapScale==1.25 and addon.db.mainMapScale==1.5)
assert(addon.db.externalMapAutoFitOwner=='OpenMap', "the owner's Auto-Fit choice must round-trip independently")
assert(addon.db.hudScale==.7 and addon.db.deckWidthRatio==.36,'Workspace selection changed calibration')
assert(not p:Create('Raid') and not p:Create('|cffff0000bad') and not p:Create(string.rep('a',49)))
assert(p:Rename(raid,'Gathering') and p:Save())
combat=true
local before=addon.db.savedWorkspacePositions
assert(not p:Activate('default') and not p:Create('Combat') and not p:Rename(raid,'Combat') and not p:Delete('default'))
assert(addon.db.savedWorkspacePositions==before,'Combat rejection mutated active data')
combat=false
assert(not p:Delete(raid) and not p:Delete('default'))
assert(p:Activate('default') and p:Delete(raid))
assert(p:Create(string.rep('界',48)),'Valid Unicode name was rejected')

local raw={schema=2,workspaceProfileID=string.rep('a',32),workspaceProfileName='Desktop'}
OffhandCompanionTopology=raw
local metrics={topologySchema=2,isSpanned=true}
p:SyncCompanion(metrics)
local _,linked=p:List();assert(linked=='companion_'..raw.workspaceProfileID)
addon.db.savedWorkspacePositions.WorldMapFrame.x=101
assert(p:Create('Manual choice'));local _,manual=p:List()
p:SyncCompanion(metrics);assert(select(2,p:List())==manual,'Repeated bridge synchronization overrode an in-game choice')
-- Simulate addon module recreation with the same saved DB on /reload.
assert(loadfile('Core/WorkspaceProfiles.lua'))('Offhand',addon);p=addon.WorkspaceProfiles
p:SyncCompanion(metrics);assert(select(2,p:List())==manual,'Cold module load overrode the saved manual choice')
raw.workspaceProfileID=string.rep('b',32);raw.workspaceProfileName='Second plan'
p:SyncCompanion(metrics);assert(select(2,p:List())=='companion_'..raw.workspaceProfileID)
raw.workspaceProfileName='Renamed plan';p:SyncCompanion(metrics)
assert(addon.db.workspaceProfiles.items['companion_'..raw.workspaceProfileID].name=='Renamed plan')
-- Exercise the actual bridge. A hand-built metrics table hid a missing schema
-- on the standard two-display path in Forever.
local bridge={db={enabled=true},isForever=true}
assert(loadfile('Core/WorkspaceRegions.lua'))('Offhand',bridge)
assert(loadfile('Core/Viewport.lua'))('Offhand',bridge)
UIParent={GetWidth=function()return 2560 end,GetHeight=function()return 720 end}
GetPhysicalScreenSize=function()return 5120,1440 end
raw={schema=1,mode='DUAL_DISPLAY',physicalWidth=5120,physicalHeight=1440,
    game={x=2560,y=0,width=2560,height=1440},workspace={x=0,y=0,width=2560,height=1440},
    workspaceProfileID=string.rep('d',32),workspaceProfileName='Two displays'}
OffhandCompanionTopology=raw
local dual=bridge.Viewport:GetMetrics()
assert(dual.isSpanned and dual.companionTopology and dual.topologyMode=='DUAL_DISPLAY')
assert(dual.topologySchema==1, 'Standard Companion schema missing from real viewport metrics')
p:Refresh() -- consume the preceding schema-2 preset change before spying on login
local restores=0
addon.isForever=true
addon.Canvas={RestorePersistentFrames=function() restores=restores+1 end}
p:SyncCompanion(dual)
p:Refresh()
assert(restores==0, 'Login queued a partial panel restore before the session map request')
addon._hasEnteredWorld=true
p:Refresh()
assert(restores==0, 'Consumed login changes must not queue a second restore at entry')
local active=select(2,p:List())
assert(p:Activate('default') and p:Activate(active))
assert(restores==2, 'In-world preset changes should still refresh panels')
addon.Canvas=nil
assert(select(2,p:List())=='companion_'..raw.workspaceProfileID,'A named two-display span did not select its preset')
raw.workspaceProfileID=string.rep('c',32);raw.mode='SPLIT_ULTRAWIDE'
p:SyncCompanion(bridge.Viewport:GetMetrics())
assert(select(2,p:List())~='companion_'..raw.workspaceProfileID,'A single-display split selected a named preset')
p:SyncCompanion({topologySchema=2,isSpanned=false})
assert(select(2,p:List())~='companion_'..raw.workspaceProfileID,'Disconnected geometry switched a layout')
local store=addon.db.workspaceProfiles
assert(p:Activate('default'))
addon.db.userMediaEnabled=true;addon.db.userMediaFitMode='FIT'
assert(p:Create('Background desk'));local _,mediaID=p:List()
addon.db.userMediaEnabled=false;addon.db.userMediaFitMode='STRETCH'
assert(p:Activate('default'))
assert(addon.db.userMediaEnabled and addon.db.userMediaFitMode=='FIT','Workspace lost global image preferences')
assert(p:Activate(mediaID))
assert(addon.db.userMediaEnabled==false and addon.db.userMediaFitMode=='STRETCH','Workspace image preferences leaked')
-- Profiles written before image preferences were included preserve current global choices.
store.items.default.state.mediaSettingsVersion=nil
store.items.default.state.userMediaEnabled=nil;store.items.default.state.userMediaFitMode=nil
assert(p:Activate('default'))
assert(addon.db.userMediaEnabled==false and addon.db.userMediaFitMode=='STRETCH','Legacy profile reset image preferences')
store.items[mediaID].state.mediaSettingsVersion=99
assert(not p:Activate(mediaID) and store.items[mediaID].state.mediaSettingsVersion==99,'Future image state was replaced')
store.items[mediaID].state.mediaSettingsVersion=1
store.version=99
assert(#p:List()==0 and not p:Create('Future') and addon.db.workspaceProfiles==store,'Future profile data was replaced')
store.version=1
addon.L=setmetatable({WORKSPACE_PROFILE_ACTIVE="Active %s"},{__index=function(_,key)return key end})
local message
addon.Print=function(_,fmt,...) message=string.format(fmt,...) end
p:RunCommand("load Manual choice")
assert(store.active==manual and message=="Active Manual choice")
p:RunCommand("load manual choice")
assert(store.active==manual and message=="WORKSPACE_PRESET_USAGE")
local ordered=p:List()
assert(p:Activate(ordered[#ordered].id))
combat=true
p:RunCommand("next")
assert(store.active==ordered[#ordered].id and message=="WORKSPACE_COMBAT")
combat=false
p:RunCommand("next")
assert(store.active==ordered[1].id and addon.db.hudScale==.7 and addon.db.deckWidthRatio==.36)
assert(raw.workspaceProfileID==string.rep("c",32),"Preset switching rewrote the native plan")
-- The cycle ignores both disconnected plan-specific presets and local
-- presets which reference a missing workspace. Direct selection stays explicit.
addon.Viewport={GetMetrics=function()return {isSpanned=true,companionTopology=true,
    workspaceRegions={{id="available"}}} end}
assert(p:Create("Test A",true))
local firstID=store.active
addon.db.savedWorkspacePositions={}
addon.db.workspacePanelRoutes={}
assert(p:Create("Test B",true))
addon.db.workspacePanelRoutes={map="unavailable"}
assert(p:Create("Test C",true))
local compatibleID=store.active
addon.db.workspacePanelRoutes={map="available"}
addon.db.zoneMapDestination="@mainhand"
assert(p:Activate(firstID))
local choices, selected = p:DisplayPanels()
assert(selected==firstID)
local found={}
for _, item in ipairs(choices) do found[item.name]=item.id end
assert(found["Test C"]==compatibleID and not found["Test B"])
p:RunCommand("next")
assert(store.active==compatibleID and addon.db.zoneMapDestination=="@mainhand")
addon.Viewport=nil
local oldName=store.items[manual].name
store.items[manual].name=store.items.default.name
p:RunCommand("load Default")
assert(message=="WORKSPACE_PRESET_AMBIGUOUS")
store.items[manual].name=oldName
local active=store.items[store.active]
active.state.savedWorkspacePositions='malformed'
assert(not p:Activate('default'),'Malformed profile data was accepted')
print('PASS: named workspace isolation, switching, Unicode, combat refusal, bridge identity, reload and malformed/future preservation')
