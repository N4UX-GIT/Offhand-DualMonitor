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
    Mainhand={GetGeometrySignature=function() return geometry end},
    MainhandCompatibility={IsNativeGamepadInterface=function() return pad end},
    MainhandGeometry={IsPlayerCombatRestricted=InCombatLockdown, SignaturesMatch=function(a,b) return a==b end},
    Bridges={HasRole=function() return false end, GetRoleOwners=function() return {owner},{} end},
    HUDCompatibility={IsAddonPresent=function() return true end},
    GetHUDLayoutProvider=function() end, IsBlizzardInputReserved=function() return false end,
    Print=function(_,s) message=assert(s) end,
    ShowPopup=function(_,key,_,_,req) popup={dialog=assert(StaticPopupDialogs[key]),req=req}; return true end}
local function module(path) assert(loadfile(path))("Offhand",addon) end
module("Core/MainhandEditMode.lua")
module("Core/EditModeLibrary.lua")
local lib=addon.EditModeLibrary
local function apply(action, name, new)
    local request = assert(lib:Prepare(action,name))
    return lib:Commit(request,new)
end
local function rejected(reason, ok, why) assert(not ok and why==reason, tostring(why)) end
assert(#lib:List()==0 and not OffhandLayoutDB)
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
EventRegistry={RegisterCallback=function(self,key,fn) self[key]=fn end}
Menu={ModifyMenu=function(tag,fn) assert(tag=="MENU_EDIT_MODE_MANAGER"); populate=fn end}
C_Timer={After=function(_,fn) fn() end}
module("Locales/enUS.lua")
module("UI/EditModeLibrary.lua")
local function node(fn)
    return {click=fn,CreateButton=function(self,label,cb) self[label]=node(cb); return self[label] end,
        CreateDivider=function() end, SetScrollMode=function() end}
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
print("PASS: Forever library copies, slot ownership, confirmed switching, native edits and menu callbacks")
