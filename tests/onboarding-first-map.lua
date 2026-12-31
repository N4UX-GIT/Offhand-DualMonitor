-- No saved routes or provider changes may be silently overwritten at completion.
local active, locked, owner, signature, selected, moved = {}, false, nil, "A", nil, 0
local metrics = {isSpanned=true, workspaceLeft=100,workspaceRight=200,workspaceBottom=0,workspaceTop=100}
local addon = {UIControls={},
    db={enabled=true}, isForever=true, L=setmetatable({}, {__index=function(_,key) return key end}),
    Viewport={GetMetrics=function() return metrics end},
    SetupPlacement={Signature=function() return signature end},
    WorkspaceRouting={GetPlacement=function() return active end},
    Canvas={CanManagePanelsFromAddon=function() return true end},
    CanvasCompatibility={GetWorldMapExternalOwner=function() return owner end,ShouldYieldWorldMap=function() return owner end},
    CanvasMapPresentation={IsNativeGamepadOwned=function() return false end},
    Bridges={HasRole=function() return false end, CallMap=function(_,id,method,target)
        assert(id=="OpenMap")
        if method=="Recover" then assert(target); moved=moved+1 end
        return true
    end},
    Options={ShowAddonBrowser=function() selected="scanner" end,ShowMapSettings=function() selected="settings" end,
        ShowPanelLayout=function() selected="placements" end},
    AddonScanner={}, ShowPopup=function() return true end, Print=function() end,
}
InCombatLockdown=function() return locked end
UIParent={}
StaticPopupDialogs={}
OffhandCharDB={wizardWorkspaceReadyPending="firstCalibration"}
WorldMapFrame={
    left=104,IsForbidden=function() return false end, IsMaximized=function(self) return self.max end,
    IsShown=function(self) return self.shown end, IsVisible=function(self) return self.shown end,
    GetLeft=function(self) return self.left end,GetTop=function() return 90 end,
    GetWidth=function() return 80 end, GetHeight=function() return 80 end,
}
ShowUIPanel=function(map) map.shown=true end
for _,file in ipairs({"Core/WorkspaceRegions.lua","Core/ExpandedMap.lua","UI/Wizard.lua"}) do
    assert(loadfile(file))("Offhand", addon)
end
local map=addon.ExpandedMap
function map:MoveCompact(workspace) assert(workspace and not owner); moved=moved+1; return true end
addon.db.enabled=false
local target=assert(map:MapStartCandidate(metrics))
assert(not map:OpenSetupMap(target) and moved==0 and not WorldMapFrame.shown)
addon.db.enabled=true
locked=true
assert(not map:MapStartCandidate(metrics) and not map:OpenSetupMap(target))
locked=false
OffhandCharDB.activeProfile="Other"
assert(not map:OpenSetupMap(target))
OffhandCharDB.activeProfile=nil
owner="OpenMap"
assert(not map:OpenSetupMap(target) and moved==0)
owner=nil
assert(map:OpenSetupMap(target) and moved==1 and WorldMapFrame.shown)
local promptText
addon.ShowPopup=function(_,key,title,body) promptText=body; return true end
OffhandCharDB.wizardWorkspaceReadyPending="mapOpened"
assert(addon.Wizard:ShowPendingWorkspaceReady())
assert(promptText:find(addon.L.TOUR_MAP_READY,1,true) and not promptText:find(addon.L.WORKSPACE_READY_SCANNER_BODY,1,true))
local ready=StaticPopupDialogs.OFFHAND_WORKSPACE_READY
assert(ready.button1==addon.L.SCAN_TITLE and ready.button3==addon.L.TAB_PANEL_LAYOUT)
ready.OnAccept()
assert(selected=="scanner" and not addon.Wizard:ShowPendingWorkspaceReady() and moved==1)
OffhandCharDB.wizardWorkspaceReadyPending="firstCalibration"
moved, WorldMapFrame.shown=0,nil
local offer=assert(map:FirstMapOffer())
local function review(button, dest)
    OffhandCharDB.wizardWorkspaceReadyPending="firstCalibration"
    assert(addon.Wizard:ShowPendingWorkspaceReady())
    local dialog=StaticPopupDialogs.OFFHAND_WORKSPACE_READY
    assert(dialog.button1==addon.L.SCAN_TITLE and dialog.button2==addon.L.WHATS_NEW_DONE and dialog.button3==button)
    selected=nil
    dialog.OnAlt()
    assert(selected==dest and not addon.Wizard:ShowPendingWorkspaceReady())
end
assert(addon.Wizard:ShowPendingWorkspaceReady())
local d=StaticPopupDialogs.OFFHAND_WORKSPACE_READY
assert(d.button1==addon.L.START_MAP and d.button2==addon.L.WHATS_NEW_DONE and d.button3==addon.L.SCAN_TITLE)
assert(not OffhandCharDB.wizardWorkspaceReadyPending and moved==0)
d.OnAlt(); assert(selected=="scanner")
local feedback
addon.Print=function(_,text) feedback=text end
d.OnAccept(); assert(moved==1 and WorldMapFrame.shown and feedback==addon.L.TOUR_MAP_READY)
signature="B"; d.OnAccept(); assert(moved==1 and selected=="settings" and feedback==addon.L.WORKSPACE_PLAN_CHANGED)
signature="A"; locked=true; assert(not map:OpenFirstMap(offer)); locked=false
for _,key in ipairs({"main","work","rule","missing"}) do active[key]={}; assert(not map:FirstMapOffer()); active[key]=nil end
addon.db.workspacePanelRoutes={map="SECOND"}
review(addon.L.TAB_PANEL_LAYOUT,"placements")
addon.db.workspacePanelRoutes=nil
addon.db.workspaceProfiles={active="named"}
assert(not map:OpenFirstMap(offer))
review(addon.L.TAB_PANEL_LAYOUT,"placements")
addon.db.workspaceProfiles={active="default"}
OffhandCharDB.activeProfile="Alt"
assert(not map:OpenFirstMap(offer))
OffhandCharDB.activeProfile=nil
addon.CanvasCompatibility.ShouldYieldFrameToExternalOwner=function() return true end
assert(not map:FirstMapOffer())
addon.CanvasCompatibility.ShouldYieldFrameToExternalOwner=nil
WorldMapFrame.max=true; assert(not map:FirstMapOffer())
review(addon.L.MAP_SETTINGS,"settings")
WorldMapFrame.max=false
local call=addon.Bridges.CallMap
owner="Other"
addon.Bridges.CallMap=function() return false end
review(addon.L.MAP_SETTINGS,"settings")
addon.Bridges.CallMap=call
owner="OpenMap"; assert(not map:OpenFirstMap(offer) and moved==1)
offer=assert(map:FirstMapOffer()); assert(map:OpenFirstMap(offer) and moved==2)
WorldMapFrame.left=92; assert(not map:OpenFirstMap(offer) and moved==3)
addon.db={enabled=true}; assert(not map:OpenFirstMap(offer))
WorldMapFrame.shown=false
ShowUIPanel=function(frame) frame.shown=true; owner=nil end
assert(not map:OpenFirstMap(assert(map:FirstMapOffer())) and moved==3)
addon.isForever=false; assert(not map:FirstMapOffer())
print("PASS: first panel, guarded provider handoff, profile and bounds checks")
