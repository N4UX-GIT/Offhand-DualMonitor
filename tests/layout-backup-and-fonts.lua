local combat, owner, enabled, hook = false, "Player-1", 1
function UnitGUID() return owner end
function InCombatLockdown() return combat end
function hooksecurefunc(api, key, fn)
    assert(api == C_AddOns and key == "SaveAddOns" and not hook)
    hook = fn
end
C_AddOns = {SaveAddOns=function() end, GetAddOnEnableState=function(name, guid)
    assert(name == "Offhand" and guid == owner)
    return enabled
end}
local original = {layoutName="Personal", systems={{anchorInfo={offsetX=21}}}}
local generated = {layoutName="Offhand Main - User", systems={}}
local data = {layouts={original, generated}, activeLayout=4}
local writes, ignored = 0, false
C_EditMode = {
    GetLayouts=function() return data end,
    SetActiveLayout=function(id)
        writes = writes + 1
        if not ignored then data.activeLayout = id end
    end,
    SaveLayouts=function() error("must not overwrite native layouts") end,
}
EditModePresetLayoutManager = {GetCopyOfPresetLayouts=function()
    return {{layoutName="Modern", systems={}}, {layoutName="Classic", systems={}}}
end}
OffhandCharDB = {}
local addon = {isForever=true, db={enabled=true}, Mainhand={}, MainhandCompatibility={},
    MainhandGeometry={IsPlayerCombatRestricted=InCombatLockdown}}
assert(loadfile("Core/MainhandEditMode.lua"))("Offhand",addon)
local main = addon.Mainhand
time=function() return 123456 end
main:InitializeLayoutBackup()
assert(main:GetOriginalLayoutBackup().capturedAt==123456)
time=function() return 789000 end
original.systems[1].anchorInfo.offsetX = 80
main:InitializeLayoutBackup()
assert(OffhandCharDB.originalLayout.layout.systems[1].anchorInfo.offsetX == 21)
OffhandCharDB.mainhandLayout = {ownerGUID=owner,generatedName=generated.layoutName,
    sourceName="Modern",sourcePreset=true}
data.layouts = {generated,original}
hook()
assert(writes == 0)
enabled = 0
hook()
assert(data.activeLayout == 5 and writes == 1, "select original by name after reorder")
hook()
assert(writes == 1, "leave manual selection alone")
do
    assert(main:GetOriginalLayoutBackup().capturedAt==123456)
    StaticPopupDialogs={}
    addon.L={HUD_BACKUP_CONFIRM="Switch %s to %s?",HUD_BACKUP_RESTORE="Restore"}
    local failures, activeChecks=0,0
    function addon:ShowHUDBackupHelp(failed,active)
        if failed then failures=failures+1 end
        if active then activeChecks=activeChecks+1 end
    end
    function addon:ShowPopup(key,from,to)
        assert(key=="OFFHAND_CONFIRM_BACKUP" and from==generated.layoutName and to=="Personal")
    end
    main:RequestOriginalHUD()
    assert(activeChecks==1 and writes==1)
    data.activeLayout=4
    main:RequestOriginalHUD()
    local accept=StaticPopupDialogs.OFFHAND_CONFIRM_BACKUP.OnAccept
    assert(writes==1)
    combat=true; accept(); combat=false
    owner="Player-2"; accept(); owner="Player-1"
    data.layouts[2]=nil; accept(); data.layouts[2]=original
    assert(failures==3 and writes==1)
    main:RequestOriginalHUD()
    StaticPopupDialogs.OFFHAND_CONFIRM_BACKUP.OnAccept()
    assert(data.activeLayout==5 and writes==2 and original.systems[1].anchorInfo.offsetX==80)
    writes=1
end
data.activeLayout = 4
combat = true
assert(main:RestoreOriginalLayout() == false and writes == 1)
combat, owner = false, "Player-2"
hook()
assert(writes == 1)
owner, ignored = "Player-1", true
assert(main:RestoreOriginalLayout() == false and writes == 2)
ignored = false
OffhandCharDB.originalLayout = nil
C_EditMode.ConvertLayoutInfoToString = function(layout) return "export:"..layout.layoutName end
assert(main:CaptureOriginalLayout() == "saved" and main:GetOriginalLayoutExport() == "export:Modern")
assert(main:RestoreOriginalLayout() and data.activeLayout == 1)

data.activeLayout = 4
OffhandCharDB.originalLayout = {ownerGUID=owner,name="Deleted",preset=false,export="saved"}
OffhandCharDB.mainhandLayout.sourceName = "Deleted"
assert(main:RestoreOriginalLayout() and data.activeLayout == 1)
assert(main:GetOriginalLayoutExport() == "saved")

do
    local mismatch={isSpanned=false,topologyStatus="MISMATCH"}
    local span={isSpanned=true,topologyStatus="READY",companionTopology=true}
    local record=OffhandCharDB.mainhandLayout
    record.geometrySignature="0:0:100:100:200:100:1"
    local current="different"
    function main:GetGeometrySignature() return current end
    data.activeLayout=4
    local offer=assert(main:TemporaryHUDChoice(mismatch))
    combat=true
    assert(not main:ApplyTemporaryHUD(offer,mismatch))
    combat=false
    assert(main:ApplyTemporaryHUD(offer,mismatch) and data.activeLayout==1)
    assert(main:TemporaryHUDChoice(span)==false)
    function addon.MainhandGeometry.ParseSignature(s)
        if s=="different" then return end
        local a,b,c,d,w,h=s:match("(%d+):(%d+):(%d+):(%d+):(%d+):(%d+):1")
        return tonumber(a),tonumber(b),tonumber(c),tonumber(d),tonumber(w),tonumber(h),true
    end
    current="90:0:180:90:180:90:1"
    assert(main:TemporaryHUDChoice(span)==false)
    current="0:0:90:90:180:90:1"
    local restore=assert(main:TemporaryHUDChoice(span))
    assert(not main:ApplyTemporaryHUD(restore,mismatch))
    assert(main:ApplyTemporaryHUD(restore,span) and data.activeLayout==4)
    assert(not OffhandCharDB.temporaryHUD and not main:TemporaryHUDChoice(span))
    ignored=true
    assert(main:RestoreOriginalLayout()==false and not OffhandCharDB.temporaryHUD)
    ignored=false
    hook()
    assert(data.activeLayout==1 and OffhandCharDB.temporaryHUD)
    assert(main:TemporaryHUDChoice(mismatch)==false)
    assert(main:ApplyTemporaryHUD(assert(main:TemporaryHUDChoice(span)),span))
    assert(data.activeLayout==4 and not OffhandCharDB.temporaryHUD)
    addon:RestoreLayoutBeforeDisable()
    assert(data.activeLayout==1 and main:TemporaryHUDChoice(span).kind=="restore")
    data.activeLayout=5
    assert(not main:TemporaryHUDChoice(span) and not OffhandCharDB.temporaryHUD)
    addon:RestoreLayoutBeforeDisable()
    assert(data.activeLayout==5 and not OffhandCharDB.temporaryHUD, "preserve a manual layout")
end

local pending, scale = nil, .4
UIParent = {GetEffectiveScale=function() return scale end}
C_Timer = {After=function(_,fn) assert(not pending); pending=fn end}
local function Flush() local fn=pending; pending=nil; fn() end
local template = {GetFont=function() return "font",12,"" end}
local function Label(height, stale)
    return {writes=0,GetObjectType=function() return "FontString" end,
        GetFontObject=function() return template end,GetFont=function() return "font",stale or height,"" end,
        SetFontObject=function(self,obj) assert(height==12 and obj==template); self.writes=self.writes+1 end,
        SetFont=function(self,path,size,flags)
            assert(path=="font" and size==height and flags=="")
            if height==12 then self.rebound=true; return end
            self.writes=self.writes+1
        end}
end
local latency, tab, coords, protected = Label(16), Label(12), Label(14), Label(20)
DeSyncIndicator = {GetRegions=function() return latency end}
MoonweaverOptionsFrame = {GetChildren=function()
    return {GetRegions=function() return tab end},
        {IsProtected=function() return true end,GetRegions=function() return protected end}
end}
WorldMapFrame = {overlayFrames={{PlayerCoords={Label=coords}}}}
assert(loadfile("Core/SpanFonts.lua"))("Offhand",addon)
local fonts, metrics = addon.SpanFonts, {isSpanned=true,physicalWidth=4000,physicalHeight=2560}
fonts:Update(metrics)
fonts:Update(metrics)
Flush()
assert(latency.writes==1 and tab.writes==1 and tab.rebound and coords.writes==1 and protected.writes==0)
fonts:Update(metrics)
assert(not pending)
scale=.36
fonts:Update(metrics)
Flush()
assert(latency.writes==2 and tab.writes==2 and coords.writes==2)
local cursor=Label(15)
WorldMapFrame.overlayFrames[1].CursorCoords={Label=cursor}
fonts:RefreshMap(WorldMapFrame)
assert(cursor.writes==1)
scale=.5
fonts:Update(metrics)
addon.db.enabled=false
Flush()
assert(latency.writes==2)
-- Forever can return stale font sizes during a resize in either direction.
addon.db.enabled=true
GameFontNormal, GameFontHighlightSmall = template, template
local button, body, map = Label(12,5), Label(12,23.9), Label(12,20)
latency = Label(16,5)
DeSyncIndicator.text = latency
DeSync = {db={profile={indicatorTextSize=16}}}
MoonweaverOptionsFrame = {
    GetFontString=function() return button end,
    GetRegions=function() return body end,
}
WorldMapFrame = {overlayFrames={{PlayerCoords={Label=map}}}}
fonts:Update(metrics)
Flush()
assert(latency.writes==1 and button.writes==1 and body.writes==1 and map.writes==1)
fonts:Update({isSpanned=false,physicalWidth=2544,physicalHeight=716})
Flush()
assert(latency.writes==2 and button.writes==2 and body.writes==2 and map.writes==2)
assert(not fonts.active)
-- First resize with an unmatched topology. No prior span or window sweep.
local reported = 5.5
latency.GetFont=function() return "font",reported,"" end
latency.SetFont=function(_,path,size)
    assert(path=="font" and size==16 and reported~=16)
    reported=size
end
fonts:OnDisplayChanged(false)
assert(reported==16 and pending)
fonts:OnDisplayChanged(false)
reported=8.7
Flush()
assert(reported==16 and not fonts.active and body.writes==2)
reported=5
combat=true
fonts:OnDisplayChanged(false)
combat=false
addon.db.enabled=false
fonts:OnDisplayChanged(false)
assert(not pending and reported==5)
addon.db.enabled=true
fonts:OnDisplayChanged(true,{isSpanned=false,topologyStatus="MISMATCH"})
assert(reported==16 and not pending)
assert(body.writes==3 and map.writes==3 and not fonts.active)
addon.isForever = true
assert(loadfile("Core/CanvasChat.lua"))("Offhand",addon)
dofile("tests/support/core-bridges.lua").Load(addon, {"Bridges/Chattynator/Bridge.lua"})
local point, x, y, saves = "BOTTOM", -270, 16, 0
local function no() return false end
function UIParent:GetWidth() return 2544 end
local primary = {
    TabsBar={},ScrollingMessagesWrapper={},IsForbidden=no,IsProtected=no,
    GetID=function() return 1 end,GetNumPoints=function() return point and 1 or 0 end,
    GetWidth=function() return 500 end,GetHeight=function() return 502 end,
    GetPoint=function() return point,UIParent,point,x,y end,
    ClearAllPoints=function() point=nil end,
    SetPoint=function(_,p,parent,to,dx,dy)
        assert(parent==UIParent and p==to)
        point,x,y=p,dx,dy
    end,
    SavePosition=function() saves=saves+1 end,
}
C_AddOns.GetAddOnMetadata=function() return "250" end
local handler={IsForbidden=no,GetPoint=function() return "TOPLEFT",primary end}
primary.GetParent=function() return handler end
Chattynator={API={GetHyperlinkHandler=function() return handler end}}
combat=true
addon.UpdateProviderChatPosition(true)
assert(saves==0)
combat=false
addon.UpdateProviderChatPosition(true)
assert(saves==1 and point=="BOTTOMLEFT" and x==8 and y==40)
addon.UpdateProviderChatPosition(true)
addon.UpdateProviderChatPosition(false)
assert(saves==2 and point=="BOTTOM" and x==-270 and y==16)
addon.UpdateProviderChatPosition(true)
x=50
addon.UpdateProviderChatPosition(false)
assert(saves==3 and x==50 and not OffhandCharDB.chattySpanPosition)
point,x,y="BOTTOM",0,20
primary.SavePosition=function() error("provider changed") end
addon.UpdateProviderChatPosition(true)
assert(point=="BOTTOM" and x==0 and y==20 and not OffhandCharDB.chattySpanPosition)
print("PASS: character layout backup, chat recovery, disable and span font refresh")
