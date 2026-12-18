-- Model the Forever API's combined preset + custom IDs. No live QA implied.
local guid, geometry, pad, combat, owner = "Player-1", "wide", false, false, ""
UnitGUID = function() return guid end
InCombatLockdown = function() return combat end
Enum = {EditModeLayoutType={Preset=0, Account=1, Character=2}, InputDeviceInterfaceType={Mkb=0,Gamepad=1}}
Constants = {EditModeConsts={EditModeMaxLayoutsPerType=5}}
local function row(name, kind, x, style)
    return {layoutName=name, layoutType=kind, interfaceStyle=style or 0, systems={{x=x}}}
end
local presets = {row("Modern",0,1),row("Classic",0,2),row("Pad",0,3,1)}
EditModePresetLayoutManager = {GetCopyOfPresetLayouts=function() return presets end}
local data = {activeLayout=4,layouts={row("Offhand Library",1,4)}}
for i=1,4 do table.insert(data.layouts,row("User"..i,2,i+4)) end
local saves, added, failed, blocked = 0,0
local manager = {layoutInfo=data, HasActiveChanges=function(self) return self.dirty end,
    IsShown=function(self) return self.editModeActive end,
    GetActiveLayoutInfo=function() return presets[data.activeLayout] or data.layouts[data.activeLayout-3] end}
EditModeManagerFrame = manager
local function selectLayout(id)
    if blocked then return false end
    data.activeLayout=id
end
C_EditMode = {
    GetLayouts=function() return data end,
    SaveLayouts=function(value)
        saves=saves+1
        if failed then return false end
        data=value
        manager.layoutInfo=value
    end,
    OnLayoutAdded=function(id, activate, imported)
        assert(activate and not imported)
        added=added+1
        return selectLayout(id)
    end,
    SetActiveLayout=selectLayout,
    ConvertLayoutInfoToString=function(r) return r.interfaceStyle.." "..r.systems[1].x end,
    ConvertStringToLayoutInfo=function(s)
        local style,x=s:match("^(%d) (%d+)$")
        return row("Decoded",1,assert(tonumber(x)),tonumber(style))
    end,
}
local popup, message, populate
local addon = {isForever=true, db={enabled=true}, L={},
    MainhandCompatibility={IsNativeGamepadInterface=function() return pad end},
    Bridges={HasRole=function() return false end, GetRoleOwners=function() return {owner},{} end},
    HUDCompatibility={IsAddonPresent=function() return true end},
    GetHUDLayoutProvider=function() end, IsBlizzardInputReserved=function() return false end,
    Print=function(_,s) message=assert(s) end,
    ShowPopup=function(_,key,arg,_,req) popup={dialog=assert(StaticPopupDialogs[key]),req=req,arg=arg}; return true end}
local function module(path) assert(loadfile(path))("Offhand",addon) end
module("Core/MainhandGeometry.lua")
local getSignature=addon.Mainhand.GetGeometrySignature
addon.Mainhand.GetGeometrySignature=function() return geometry end
module("Core/MainhandEditMode.lua")
module("Core/EditModeLibrary.lua")
local lib=addon.EditModeLibrary
local function apply(action, name, new)
    local request = assert(lib:Prepare(action,name))
    return lib:Commit(request,new)
end
local function rejected(reason, ok, why) assert(not ok and why==reason, tostring(why)) end
assert(#lib:List()==0 and not OffhandLayoutDB)
-- First import is optional, including on an upgrade with every slot full.
table.insert(data.layouts,row("Last",2,10))
local first=assert(lib:Prepare("import"))
assert(#first.plan==6 and not OffhandLayoutDB)
data.layouts[3].systems[1].x=70
rejected("changed",lib:Commit(first))
assert(not OffhandLayoutDB and saves==0)
data.layouts[3].systems[1].x=6
assert(apply("import"))
assert(OffhandLayoutDB.entries["Offhand Library"].text=="0 4" and OffhandLayoutDB.entries.Last.text=="0 10")
rejected("empty",lib:Prepare("import"))
rejected("full",apply("load","Last"))
assert(saves==0 and added==0 and data.activeLayout==4)
OffhandLayoutDB=nil
table.remove(data.layouts)
for i=1,15 do assert(apply("create",nil," Copy "..i.." ")) end
selectLayout(5)
assert(apply("create",nil,"Different"))
assert(#lib:List()==16 and saves==0 and added==0)
rejected("name",apply("create",nil,"copy 1"))
rejected("name",apply("create",nil,"|bad"))
rejected("changed",lib:Prepare("create","Different"))
local old=assert(lib:Prepare("load","Copy 1"))
selectLayout(4)
rejected("changed",lib:Commit(old))
owner="suite"
rejected("mismatch",lib:Prepare("load","Copy 1"))
owner,geometry="","tall"
rejected("mismatch",lib:Prepare("load","Copy 1"))
geometry,pad="wide",true
selectLayout(3)
rejected("mismatch",lib:Prepare("load","Copy 1"))
pad,combat=false,true
selectLayout(4)
rejected("combat",lib:List())
combat,manager.dirty=false,true
rejected("dirty",lib:Prepare("create"))
manager.dirty,guid=false,"Player-2"
rejected("conflict",lib:List())
guid="Player-1"
table.insert(data.layouts,row("Last",2,10))
assert(apply("create",nil,"Full"))
rejected("full",apply("load","Full"))
assert(saves==0)
table.remove(data.layouts)
failed=true
rejected("failed",apply("load","Copy 1"))
assert(not OffhandLayoutDB.slots.keyboard and #data.layouts==5)
failed,blocked=false,true
rejected("failed",apply("load","Copy 1"))
assert(added==1 and #data.layouts==6 and data.layouts[6].layoutName=="Offhand Library 2")
blocked=false
assert(apply("load","Copy 1") and saves==2 and data.activeLayout==9)
assert(apply("load","Different") and added==1 and saves==3 and #data.layouts==6)
assert(data.layouts[1].systems[1].x==4 and data.layouts[6].systems[1].x==5)
for i=1,4 do assert(data.layouts[i+1].layoutName=="User"..i) end
local entries=OffhandLayoutDB.entries
manager.editModeActive=true
lib:BeginEdit()
data.layouts[6].systems[1].x=20
lib:Saved()
lib:EndEdit()
assert(entries.Different.text=="0 20" and entries["Copy 1"].text=="0 4")
data.layouts[6].systems[1].x=12
lib:BeginEdit()
lib:Saved()
assert(entries.Different.text=="0 20")
rejected("conflict",lib:Prepare("load","Copy 1"))
rejected("conflict",lib:Prepare("import"))
assert(not select(3,lib:List()))
manager.editModeActive=false
selectLayout(4)
table.remove(data.layouts)
assert(apply("load","Different") and added==2 and data.layouts[6].systems[1].x==20)
assert(apply("rename","Different","Renamed") and OffhandLayoutDB.slots.keyboard.entry=="Renamed")
assert(apply("delete","Renamed") and OffhandLayoutDB.slots.keyboard.entry==nil and #data.layouts==6)
entries.Full.text="invalid"
rejected("unavailable",apply("load","Full"))
assert(saves==4)
StaticPopupDialogs={}
ACCEPT="Accept"
EventRegistry={RegisterCallback=function(self,key,fn) self[key]=fn end}
Menu={ModifyMenu=function(tag,fn) assert(tag=="MENU_EDIT_MODE_MANAGER"); populate=fn end}
C_Timer={After=function(_,fn) fn() end}
module("Locales/enUS.lua")
module("UI/EditModeLibrary.lua")
local function node(fn)
    return {click=fn,CreateButton=function(self,label,cb) self[label]=node(cb); return self[label] end,
        CreateDivider=function() end, SetScrollMode=function() end, SetEnabled=function() end, SetTooltip=function() end}
end
local L=addon.L
local root=node()
manager.editModeActive=true
EventRegistry["EditMode.Enter"]()
populate(nil,root)
local menu=assert(root[L.LAYOUT_LIBRARY_TITLE])
menu[L.WORKSPACE_PROFILE_NEW].click()
popup.dialog.OnAccept({EditBox={GetText=function() return "From menu" end}},popup.req)
assert(entries["From menu"] and message==L.LAYOUT_LIBRARY_SAVED)
popup=nil
menu["Copy 1"].click()
assert(message==L.LAYOUT_LIBRARY_QUEUED and not popup)
EventRegistry["EditMode.SavedLayouts"]()
manager.editModeActive=false
EventRegistry["EditMode.Exit"]()
assert(not popup and saves==4)
manager.editModeActive=true
EventRegistry["EditMode.Enter"]()
menu["Copy 1"].click()
manager.editModeActive=false
EventRegistry["EditMode.Exit"]()
assert(popup.req.action=="load" and saves==4)
combat=true
popup.dialog.OnAccept({},popup.req)
assert(message==L.LAYOUT_LIBRARY_COMBAT and saves==4)
combat=false
-- A new import must not overwrite a copy, duplicate an export, or include
-- the working row, a preset, the wrong input style or a broken export.
selectLayout(4)
assert(apply("create",nil,"user2"))
local long=string.rep("界",21)
assert(apply("create",nil,long))
data.layouts[4].layoutName=long
data.layouts[5].systems[1].x=6
table.insert(data.layouts,row("Pad only",1,28,1))
table.insert(data.layouts,row("Bad",1,-1))
table.insert(data.layouts,row("Preset",0,30))
manager.editModeActive=true
EventRegistry["EditMode.Enter"]()
populate(nil,root)
menu=root[L.LAYOUT_LIBRARY_TITLE]
menu[L.LAYOUT_LIBRARY_IMPORT_BUTTON].click()
assert(popup.dialog.button1==ACCEPT and popup.req.action=="import" and popup.arg=="3" and not entries["User2 (2)"])
popup.dialog.OnAccept({},popup.req)
assert(entries["User2 (2)"].text=="0 6" and entries.user2.text=="0 4")
assert(entries[string.rep("界",20).." (2)"].text=="0 7" and entries[long].text=="0 4")
assert(entries.User1.text=="0 5" and #lib:List()==22 and saves==4 and added==2 and data.activeLayout==4)
rejected("empty",lib:Prepare("import"))
assert(apply("rename","User2 (2)","Custom"))
rejected("empty",lib:Prepare("import"))
for i=1,3 do table.remove(data.layouts) end
manager.editModeActive=false
EventRegistry["EditMode.Exit"]()
assert(apply("load","Custom"))
selectLayout(4)
local missingRow=table.remove(data.layouts)
local before=saves
geometry="tall"
assert(not select(3,lib:List()))
geometry="wide"
assert(select(3,lib:List())=="Custom")
manager.editModeActive=true
EventRegistry["EditMode.Enter"]()
populate(nil,root)
popup=nil
root[L.LAYOUT_LIBRARY_TITLE][L.LAYOUT_LIBRARY_RESTORE:format("Custom")].click()
assert(not popup and saves==before)
manager.editModeActive=false
EventRegistry["EditMode.Exit"]()
assert(popup.req.action=="load" and popup.req.name=="Custom")
table.insert(data.layouts,missingRow)
popup.dialog.OnAccept({},popup.req)
assert(message==L.LAYOUT_LIBRARY_CHANGED and saves==before)
table.remove(data.layouts)
assert(apply("load","Custom"))
assert(not select(3,lib:List()) and saves==before+1 and added==3 and data.activeLayout==9)

-- Model settled Companion window sizes. Edit Mode can still be displaying the
-- shared row from the other size until the player selects the matching copy.
addon.Mainhand.GetGeometrySignature=getSignature
local metrics
addon.Viewport={GetMetrics=function() return metrics end}
UIParent={GetWidth=function() return metrics.w end,GetHeight=function() return metrics.h end}
local function resize(spanned)
    metrics={w=spanned and 4000 or 2114,h=spanned and 2560 or 1353,isSpanned=spanned,
        gameLeft=1440,gameBottom=6,gameRight=4000,gameTop=1446}
    addon.Mainhand.rect=addon.MainhandGeometry.GetCurrentRect()
end
local function savePosition(x)
    manager.editModeActive=true
    EventRegistry["EditMode.Enter"]()
    manager:GetActiveLayoutInfo().systems[1].x=x
    EventRegistry["EditMode.SavedLayouts"]()
    manager.editModeActive=false
    EventRegistry["EditMode.Exit"]()
end
resize(false)
selectLayout(5)
assert(apply("create",nil,"Single"))
resize(true)
selectLayout(6)
assert(apply("create",nil,"Spanned"))
assert(apply("load","Spanned"))
local sharedID=data.activeLayout
local switching=assert(lib:Prepare("load","Spanned"))
resize(false)
rejected("changed",lib:Commit(switching))
rejected("mismatch",lib:Prepare("load","Spanned"))
assert(apply("load","Single") and data.activeLayout==sharedID)
savePosition(11)
resize(true)
assert(apply("load","Spanned") and data.activeLayout==sharedID)
assert(manager:GetActiveLayoutInfo().systems[1].x==6)
savePosition(22)
-- Link both modes through the real menu without changing the live selection.
module("Core/WorkspaceProfiles.lua")
module("Core/HUDRecovery.lua")
addon.HUDCompatibility.UsesForeverEditMode=function() return true end
addon.HUDCompatibility.UsesNativeGamepadInterface=function() return pad end
addon.GetForeverLayoutKeys=function() return "foreverEditModeLayoutName","foreverEditModeLayoutID" end
addon.HUD={}
addon.HUDRecovery.Install(addon.HUD)
OffhandCharDB={activeProfile="Default"}
addon.db.savedWorkspacePositions={WorldMapFrame={x=44}}
addon.db.savedMainPositions={}
addon.HidePopup=function(_,key) assert(key=="OFFHAND_DISPLAY_SWITCH"); popup=nil end
addon.Mainhand.PromptReload=function() message="reload" end
local panels=addon.WorkspaceProfiles
assert(panels:Create("Videos", true))
addon.db.savedWorkspacePositions={}
assert(panels:Activate("default"))
local function manage(name)
    manager.editModeActive=true
    EventRegistry["EditMode.Enter"]()
    local menuRoot=node()
    populate(nil,menuRoot)
    return menuRoot[L.LAYOUT_LIBRARY_TITLE][L.LAYOUT_LIBRARY_MANAGE][name]
end
local function closeMenu()
    manager.editModeActive=false
    EventRegistry["EditMode.Exit"]()
end
before=saves
assert(not lib:ObserveDisplay(metrics))
manage("Spanned")[L.LAYOUT_LIBRARY_SPAN].Default.click()
assert(not popup.dialog.text:find(L.LAYOUT_LIBRARY_EXTERNAL_BARS,1,true))
assert(not OffhandLayoutDB.links)
popup.dialog.OnAccept({},popup.req)
closeMenu()
resize(false)
local originalRole=addon.Bridges.HasRole
addon.Bridges.HasRole=function(_,role) return role=="hud.actionBars" end
manage("Single")[L.LAYOUT_LIBRARY_SINGLE].Videos.click()
assert(popup.dialog.text:find(L.LAYOUT_LIBRARY_EXTERNAL_BARS,1,true))
popup.dialog.OnAccept({},popup.req)
closeMenu()
assert(saves==before and data.activeLayout==sharedID)
addon._displayGeometryTransitionActive=true
addon.HUD:UpdateForeverRecoveryLayout(metrics)
assert(not lib:HasDisplayOffer())
addon._displayGeometryTransitionActive=false
addon.HUD:UpdateForeverRecoveryLayout(metrics)
assert(lib:HasDisplayOffer() and addon.HUD:IsForeverLayoutRecoveryHandlingSpan(metrics))
assert(popup.req.panelName=="Videos" and popup.req.name=="Single")
assert(lib:HandlesDisplaySetup() and popup.dialog.text:find(L.LAYOUT_LIBRARY_EXTERNAL_BARS,1,true))
addon.Bridges.HasRole=originalRole
popup.dialog.OnCancel()
assert(not lib:HandlesDisplaySetup())
addon.HUD:UpdateForeverRecoveryLayout(metrics)
assert(not lib:HasDisplayOffer() and saves==before)
assert(select(2,panels:List())=="default")
resize(true)
lib:ObserveDisplay(metrics)
resize(false)
assert(lib:ObserveDisplay(metrics))
local stale=popup
addon._displayGeometryGeneration=42
lib:DismissDisplayOffer()
stale.dialog.OnAccept({},stale.req)
assert(saves==before)
resize(true)
lib:ObserveDisplay(metrics)
resize(false)
assert(lib:ObserveDisplay(metrics))
blocked=true
popup.dialog.OnAccept({},popup.req)
blocked=false
assert(select(2,panels:List())=="default")
assert(apply("load","Single"))
assert(select(2,panels:List())=="local_1" and not addon.db.savedWorkspacePositions.WorldMapFrame)
assert(lib:HandlesDisplaySetup())
lib:SinglePanelPositions(true).WorldMapFrame={x=110,y=420}
local priorProfile=assert(lib:Prepare("load","Single"))
OffhandCharDB.activeProfile="Other"
assert(not lib:SingleLink() and not lib:DisplayRequest())
assert(not lib:HandlesDisplaySetup())
rejected("changed",lib:Commit(priorProfile))
OffhandCharDB.activeProfile="Default"
pad=true
assert(not lib:SingleLink())
pad=false
resize(true)
assert(lib:ObserveDisplay(metrics) and popup.req.panelName=="Default")
popup.dialog.OnAccept({},popup.req)
assert(message=="reload" and data.activeLayout==sharedID and not lib:SinglePanelPositions())
assert(select(2,panels:List())=="default" and addon.db.savedWorkspacePositions.WorldMapFrame.x==44)
resize(false)
assert(lib:ObserveDisplay(metrics) and lib:HasDisplayOffer())
combat=true
popup.dialog.OnAccept({},popup.req)
combat=false
assert(message==L.LAYOUT_LIBRARY_COMBAT and select(2,panels:List())=="default")
assert(apply("load","Single") and lib:SinglePanelPositions().WorldMapFrame.x==110)
assert(apply("rename","Single","Solo") and OffhandLayoutDB.links["keyboard-single"].name=="Solo")
assert(apply("rename","Solo","Single"))
-- Login may return the original spanned layout and drop the fifth row.
-- Only a confirmed click may recreate it. Prefer the linked copy when
-- the grace timer would otherwise present Modern.
selectLayout(5)
local oldSlot=table.remove(data.layouts)
local savedSlot=OffhandLayoutDB.slots.keyboard
savedSlot.entry,savedSlot.text="Spanned",entries.Spanned.text
OffhandCharDB.foreverEditModeLayoutName=data.layouts[2].layoutName
OffhandCharDB.foreverEditModeLayoutID=5
metrics.topologyStatus="MISMATCH"
local legacy=0
addon.ShowForeverLayoutRecoveryPrompt=function() legacy=legacy+1 end
module("UI/EditModeLibrary.lua")
before=saves
addon.HUD:UpdateForeverRecoveryLayout(metrics)
assert(legacy==0 and lib:HasDisplayOffer() and popup.req.name=="Single")
assert(saves==before and data.activeLayout==5 and not OffhandCharDB.foreverEditModeRecovery)
popup.dialog.OnCancel()
addon.HUD:UpdateForeverRecoveryLayout(metrics)
assert(not lib:HasDisplayOffer() and legacy==0 and saves==before)
-- An outstanding legacy card from the previous mode must not swallow a span.
addon._gamepadSafePopup={popupKey="OFFHAND_FOREVER_SINGLE_SCREEN_LAYOUT"}
addon.HUD.foreverRecoveryPromptShown="fallback"
addon.HideForeverLayoutRecoveryPrompt=function(_,kind)
    assert(kind=="fallback")
    addon._gamepadSafePopup.popupKey=nil
end
resize(true)
addon.HUD:UpdateForeverRecoveryLayout(metrics)
assert(lib:HasDisplayOffer() and popup.req.name=="Spanned" and not addon._gamepadSafePopup.popupKey)
lib:DismissDisplayOffer()
-- A cold start on the matching display can recover the last verified
-- linked row only if there is room. An unrelated native choice stays put.
resize(false)
savedSlot.entry,savedSlot.text="Single",entries.Single.text
module("UI/EditModeLibrary.lua")
table.insert(data.layouts,row("Occupied",2,70))
assert(not lib:ObserveDisplay(metrics))
table.remove(data.layouts)
module("UI/EditModeLibrary.lua")
assert(lib:ObserveDisplay(metrics) and lib:HasDisplayOffer() and saves==before)
popup.dialog.OnAccept({},popup.req)
assert(saves==before+1 and data.activeLayout==sharedID)
assert(data.layouts[sharedID-3].layoutName==oldSlot.layoutName)
-- Forever 71427, restored working row in the last character slot. Reload
-- once after the span and once before accepting the return to one screen.
do
    local allocations=added
    local function checkSlot(text, panel, writes)
        assert(added==allocations and saves==before+writes and #data.layouts==6)
        assert(data.activeLayout==sharedID and OffhandLayoutDB.slots.keyboard.text==text)
        assert(C_EditMode.ConvertLayoutInfoToString(manager:GetActiveLayoutInfo())==text)
        assert(select(2,panels:List())==panel and legacy==0)
        assert(entries.Single.text=="0 11" and entries.Spanned.text=="0 22")
    end
    resize(true)
    metrics.topologyStatus="READY"
    addon.HUD:UpdateForeverRecoveryLayout(metrics)
    assert(lib:HasDisplayOffer() and popup.req.name=="Spanned")
    checkSlot("0 11","local_1",1)
    popup.dialog.OnAccept({},popup.req)
    module("UI/EditModeLibrary.lua")
    addon.HUD:UpdateForeverRecoveryLayout(metrics)
    assert(not lib:HasDisplayOffer() and lib:HandlesDisplaySetup())
    checkSlot("0 22","default",2)
    resize(false)
    metrics.topologyStatus="MISMATCH"
    addon.HUD:UpdateForeverRecoveryLayout(metrics)
    assert(lib:HasDisplayOffer() and popup.req.name=="Single")
    local pendingOffer=popup
    module("UI/EditModeLibrary.lua")
    addon.HUD:UpdateForeverRecoveryLayout(metrics)
    assert(lib:HasDisplayOffer() and popup~=pendingOffer and popup.req.name=="Single")
    checkSlot("0 22","default",2)
    popup.dialog.OnAccept({},popup.req)
    checkSlot("0 11","local_1",3)
    assert(lib:SinglePanelPositions().WorldMapFrame.x==110)
end
selectLayout(5)
module("UI/EditModeLibrary.lua")
assert(not lib:ObserveDisplay(metrics) and not lib:HasDisplayOffer())
selectLayout(sharedID)
local badPanel=assert(lib:Prepare("load","Single"))
assert(panels:Activate("default"))
assert(panels:Delete("local_1"))
rejected("panel_missing",lib:Commit(badPanel))
rejected("panel_missing",lib:Prepare("load","Single"))
assert(not lib:HandlesDisplaySetup())
manage("Single")[L.LAYOUT_LIBRARY_UNLINK_BUTTON].click()
popup.dialog.OnAccept({},popup.req)
closeMenu()
assert(not OffhandLayoutDB.links["keyboard-single"] and entries.Single and not lib:SinglePanelPositions())
assert(not lib:SingleLink() and lib:HasLinks())
assert(apply("create",nil,"Temporary"))
assert(apply("link","Temporary") and lib:SingleLink())
assert(apply("delete","Temporary") and not lib:SingleLink() and not OffhandLayoutDB.links["keyboard-single"])
resize(true)
assert(apply("load","Spanned"))
resize(false)
-- Saving before switching changes the native row. Preserve the unclaimed
-- edits and both verified copies until the player resolves the conflict.
savePosition(99)
resize(true)
rejected("conflict",lib:Prepare("load","Spanned"))
assert(manager:GetActiveLayoutInfo().systems[1].x==99)
assert(entries.Single.text=="0 11" and entries.Spanned.text=="0 22")
assert(data.layouts[2].systems[1].x==5 and data.layouts[3].systems[1].x==6)
print("PASS: Forever library copies, slot ownership, confirmed switching, native edits, menu callbacks and window sizes")

-- Fresh wizard flow, including a reload between the guide and HUD creation.
-- Exercise the same native adapters with different preset counts and IDs.
for _, retail in ipairs({false, true}) do
    addon.isRetail, addon.isForever = retail, not retail
    if retail then table.remove(presets) end
    local offset = #presets
    manager.GetActiveLayoutInfo = function()
        return presets[data.activeLayout] or data.layouts[data.activeLayout-offset]
    end
    local complete = false
    addon.IsSetupComplete = function() return complete end
    local function restart()
        module("Core/MainhandEditMode.lua")
        module("Core/EditModeLibrary.lua")
        module("UI/EditModeLibrary.lua")
        lib = addon.EditModeLibrary
        addon.Mainhand.PromptReload = function() message="reload" end
    end
    restart()
    data={activeLayout=1,layouts={}}
    manager.layoutInfo=data
    OffhandLayoutDB,OffhandCharDB,popup=nil,{activeProfile="Default"},nil
    local beforeSetup=saves
    resize(true)
    lib:CaptureSetup()
    assert(not OffhandLayoutDB, "never guess the original while already spanned")
    resize(false)
    complete=true
    lib:CaptureSetup()
    assert(not OffhandLayoutDB, "no automatic migration")
    complete=false
    combat=true
    lib:CaptureSetup()
    combat=false
    assert(not OffhandLayoutDB)
    lib:CaptureSetup()
    assert(OffhandLayoutDB.setup and not next(OffhandLayoutDB.entries))
    lib:FinishSetup(nil)
    assert(not OffhandLayoutDB.setup and not lib:HasLinks(), "skipped HUD")
    lib:CaptureSetup()
    OffhandCharDB.activeProfile="Other"
    resize(true)
    local function generated()
        OffhandCharDB.mainhandLayout={generatedName="Offhand",generatedID=offset+1,ownerGUID=guid,
            geometrySignature=getSignature(addon.Mainhand)}
        data.layouts[1]=row("Offhand",retail and 1 or 2,21)
        data.activeLayout=offset+1
    end
    generated()
    assert(not lib:FinishSetup("Offhand") and not lib:HasLinks(), "changed profile")
    OffhandCharDB={activeProfile="Default"}
    data.layouts,data.activeLayout={},1
    resize(false)
    addon.db.enabled=false
    rejected("unavailable",lib:Prepare("create"))
    metrics.topologyStatus="MISMATCH"
    lib:CaptureSetup()
    assert(not OffhandLayoutDB.setup, "unconfirmed span must not become the original HUD")
    -- A guide resumed at placement can require exact geometry even with
    -- the packaged (empty) bridge. Never save its fallback canvas as a HUD.
    metrics.topologyStatus,metrics.manualCanvasState="ABSENT","EXACT_REQUIRED"
    restart()
    lib:CaptureSetup()
    assert(not OffhandLayoutDB.setup and saves==beforeSetup)
    metrics.topologyStatus,metrics.manualCanvasState="RESTORED",nil
    lib:CaptureSetup()
    assert(OffhandLayoutDB.setup, "first-run viewport is initially disabled")
    local original=OffhandLayoutDB.setup
    restart()
    metrics.w=2100
    lib:CaptureSetup()
    assert(OffhandLayoutDB.setup==original, "guide reload during resize must preserve the first capture")
    addon.db.enabled=true
    resize(true)
    generated()
    local staged = OffhandLayoutDB.setup
    local custom = {name="Personal", profile="Default"}
    OffhandLayoutDB.links={["keyboard-span"]=custom}
    assert(not lib:FinishSetup("Offhand") and OffhandLayoutDB.links["keyboard-span"]==custom)
    assert(not next(OffhandLayoutDB.entries) and not OffhandLayoutDB.setup)
    OffhandLayoutDB.links,OffhandLayoutDB.setup=nil,staged
    assert(lib:FinishSetup("Offhand"))
    complete=true
    assert(saves==beforeSetup and #data.layouts==1 and not OffhandLayoutDB.slots.keyboard)
    assert(OffhandLayoutDB.links["keyboard-single"].name=="One screen")
    assert(OffhandLayoutDB.links["keyboard-span"].name=="Two screens")
    local generatedCount=#data.layouts
    for i=1,retail and 5 or 4 do table.insert(data.layouts,row("User"..i,2,i+100)) end
    assert(lib:ObserveDisplay(metrics) and not popup and lib:HandlesDisplaySetup(), "active wizard HUD needs no slot")
    resize(false)
    message=nil
    assert(not lib:ObserveDisplay(metrics) and not popup and message==L.LAYOUT_LIBRARY_FULL)
    message=nil
    assert(not lib:ObserveDisplay(metrics) and not message, "report capacity once")
    restart()
    assert(not lib:ObserveDisplay(metrics) and message==L.LAYOUT_LIBRARY_FULL and not popup,
        "reloading with a full list must keep the stock fallback available")
    assert(OffhandLayoutDB.entries["One screen"].text==original.text
        and OffhandLayoutDB.entries["Two screens"].text=="0 21")
    rejected("full",apply("load","One screen"))
    assert(saves==beforeSetup and data.activeLayout==offset+1 and not OffhandLayoutDB.slots.keyboard)
    for i=#data.layouts,generatedCount+1,-1 do
        assert(data.layouts[i].systems[1].x==100+i-generatedCount)
        table.remove(data.layouts)
    end
    resize(true)
    assert(lib:ObserveDisplay(metrics) and not popup, "no switch after first setup")
    savePosition(23)
    assert(OffhandLayoutDB.entries["Two screens"].text=="0 23")
    resize(false)
    restart() -- reload before the first Restore Window callback
    local function observe()
        if retail then return addon.Mainhand:UpdateWindowModeLayout(metrics) end
        return lib:ObserveDisplay(metrics)
    end
    addon._displayGeometryTransitionActive=true
    observe()
    assert(not popup and data.activeLayout==offset+1)
    addon._displayGeometryTransitionActive=false
    assert(observe() and popup.req.name=="One screen" and saves==beforeSetup)
    popup.dialog.OnCancel()
    popup=nil
    assert(observe() and not popup and saves==beforeSetup and data.activeLayout==offset+1)
    assert(not OffhandLayoutDB.slots.keyboard and OffhandLayoutDB.entries["Two screens"].text=="0 23")
    resize(true)
    assert(observe() and not popup)
    -- The post-wizard message can still be open on the first restore.
    -- It must yield to Apply before Retail's legacy selector changes rows.
    local hidePopup = addon.HidePopup
    addon._gamepadSafePopup = {popupKey="OFFHAND_WORKSPACE_READY"}
    addon.HidePopup = function(_, key)
        assert(key=="OFFHAND_WORKSPACE_READY")
        addon._gamepadSafePopup.popupKey=nil
    end
    assert(observe() and addon._gamepadSafePopup.popupKey=="OFFHAND_WORKSPACE_READY")
    resize(false)
    assert(observe() and popup and popup.req.name=="One screen", "first restore lost its Apply offer")
    assert(not addon._gamepadSafePopup.popupKey and data.activeLayout==offset+1 and saves==beforeSetup)
    addon.HidePopup,addon._gamepadSafePopup=hidePopup,nil
    popup.dialog.OnAccept({},popup.req)
    popup=nil
    assert(data.activeLayout==offset+2 and #data.layouts==2 and data.layouts[1].systems[1].x==23)
    assert(manager:GetActiveLayoutInfo().systems[1].x==1)
    savePosition(8)
    assert(OffhandLayoutDB.entries["One screen"].text=="0 8")
    resize(true)
    restart() -- verify working slot identity across a cold start
    assert(observe() and popup.req.name=="Two screens")
    popup.dialog.OnAccept({},popup.req)
    popup=nil
    assert(#data.layouts==2 and data.activeLayout==offset+2 and manager:GetActiveLayoutInfo().systems[1].x==23)
    -- Both copies now use the same working slot. Editing the spanned copy
    -- must leave the one-screen edit and the wizard's original row intact.
    savePosition(37)
    local allocations = added
    for _, target in ipairs({{"One screen", 8}, {"Two screens", 37}}) do
        resize(target[1]=="Two screens")
        restart()
        assert(observe() and popup.req.name==target[1])
        popup.dialog.OnAccept({},popup.req)
        popup=nil
        assert(added==allocations and #data.layouts==2 and data.activeLayout==offset+2)
        assert(manager:GetActiveLayoutInfo().systems[1].x==target[2])
        assert(OffhandLayoutDB.entries["One screen"].text=="0 8"
            and OffhandLayoutDB.entries["Two screens"].text=="0 37")
    end
    assert(presets[1].systems[1].x==1 and data.layouts[1].systems[1].x==23)
    assert(not OffhandLayoutDB.setup and not OffhandLayoutDB.links["keyboard-single"].panel)
    print("PASS: first-run layout pair and confirmed switching on "..(retail and "Retail" or "Forever"))
end
