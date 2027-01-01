-- Forever 1.60.1.71542 + EUI 10.2. Rounded UIParent offsets from the
-- 5120x1440 and maximized 2560x1369 smoke captures, including clamped bars.
local combat, version, writes, rect = false, "10.2", 0
InCombatLockdown = function() return combat end
C_AddOns = {GetAddOnMetadata = function() return version end}
local addon = {isForever = true, db = {enabled = true}}
local bridges = dofile("tests/support/core-bridges.lua").Load(addon, {
    "Bridges/Shared/HUDGeometry.lua", "Bridges/EllesmereUI/Layout.lua", "Bridges/EllesmereUI/Windows.lua",
})
local hud = addon.API.GetBridgeNamespace("HUD")
addon.API.GetMainhandRect = function() return rect end
UIParent = {
    GetWidth = function() return rect.screenWidth end, GetHeight = function() return rect.screenHeight end,
    GetEffectiveScale = function() return .65 end,
}
local movers, linked, profile, savedMeter = {}, {}, {}, nil
EllesmereUIDB = {unlockAnchors = {}}
EllesmereUI = {_unlockRegisteredElements = movers, IsUnlockAnchored = function(k) return linked[k] end,
    GetActiveProfileData = function() return profile end}
local function size(span)
    rect = {screenWidth = span and 4201 or 2244, screenHeight = span and 1182 or 1200,
        left = span and 2100.5 or 0, bottom = 0, isSpanned = span}
    rect.top, rect.right = rect.screenHeight, rect.screenWidth
    rect.width, rect.height = rect.right - rect.left, rect.top
end
local frame = {}
function frame:IsVisible() return not self.hidden end
function frame:IsForbidden() return self.forbidden end
function frame:IsProtected() return self.secure end
function frame:GetEffectiveScale() return .65 end
function frame:GetParent() return UIParent end
function frame:GetNumPoints() return 1 end
function frame:GetPoint() return unpack(self.p) end
function frame:SetPoint(p, parent, rel, x, y)
    assert(not combat and parent == UIParent and p == self.p[1] and rel == self.p[3])
    writes = writes + 1
    if not self.reject then self.p = {p, parent, rel, x, y} end
end
function frame:GetRect()
    local ox, oy = hud.PointOrigin(self.p[3], 0, 0, rect.screenWidth, rect.screenHeight)
    local dx, dy = hud.PointOrigin(self.p[1], 0, 0, self.w, self.h)
    return math.min(math.max(0, ox+self.p[4]-dx), rect.screenWidth-self.w),
        math.min(math.max(0, oy+self.p[5]-dy), rect.screenHeight-self.h), self.w, self.h
end
local function add(key, p, x, y, width, height, name, rel)
    local f = setmetatable({p = {p, UIParent, rel or "BOTTOMLEFT", x, y}, w=width, h=height, secure=not name},
        {__index=frame})
    _G[name or ("EABBar_" .. key)] = f
    movers[key] = {getFrame = function() return f end, savePosition = function() error("must not persist") end}
    return f
end
local function tick()
    bridges:Refresh("tick")
    assert(not bridges.errors.EllesmereUI, bridges.errors.EllesmereUI)
end
local function clear(a,b)
    local x,y,w,h = a:GetRect()
    local X,Y,W,H = b:GetRect()
    return x+w <= X or X+W <= x or y+h <= Y or Y+H <= y
end
size(true)
local main = add("MainBar","BOTTOMRIGHT",2192,25,558,45)
local b2 = add("Bar2","CENTER",1933,124,558,45)
local b3 = add("Bar3","CENTER",2518,124,558,45)
local b4 = add("Bar4","CENTER",3255,519,45,558)
local b5 = add("Bar5","CENTER",3204,519,45,558)
local stance = add("StanceBar","BOTTOMLEFT",1631,173,94,30)
local meter = add("EDM_Win1","TOPLEFT",3806,170,375,150,"EllesmereUIDMFrame1")
movers.EDM_Win1.loadPosition = function() return savedMeter end
local shard = add("EBS_ShardTransfer","CENTER",115,-409,250,50,"EllesmereUI_ShardTransferAnchor","CENTER")
local minimap = add("EBS_Minimap","TOPRIGHT",-3,-929,198,198,"Minimap","TOPRIGHT")
local tracker = add("EQT_Tracker","TOPRIGHT",-5,-286,260,773,"ObjectiveTrackerFrame","TOPRIGHT")
local chat = add("ECHAT_MainChat","BOTTOMLEFT",628,48,430,170,"ChatFrame1")
local menu = add("menu","BOTTOMLEFT",3116,6,302,40,"MicroMenuContainer")
local bags = add("bags","BOTTOMLEFT",3425,2,315,45,"BagsBar")
local tooltip = add("EUI_TooltipAnchor","CENTER",918,-433,280,165,"EllesmereUI_TooltipFixedAnchor","CENTER")
local utility = add("CDM_utility","CENTER",591,260,126,30,"ECME_CDMBar_utility","BOTTOM")
local player = add("player","BOTTOM",404,424,232,100,"EllesmereUIUnitFrames_Player","BOTTOM")
-- On Forever an EUI-managed bar can hide MainActionBar while leaving
-- Blizzard's own swing timers and buff selection on the native bottom root.
-- The ordinary single-screen micro menu point is shared by custom layouts.
do
    local original, registered = menu.p, movers.MainBar
    local function stack() return bridges:HasRole("hud.modernRoots") end
    local function point(x, y) menu.p={"BOTTOM",UIParent,"BOTTOM",x,y} end
    MICRO_MENU_ANCHOR_OFFSET_X, MICRO_MENU_ANCHOR_OFFSET_Y = 116.5, 6
    Enum = {EditModePresetLayouts={Modern=1}}
    local preset
    EditModeManagerFrame={IsActiveLayoutPreset=function() return preset~=nil end,
        GetActiveLayoutInfo=function() return {layoutIndex=preset} end}
    point(116.5,6)
    assert(not stack(), "an unrelated native layout must retain its stack")
    preset=1
    assert(stack(), "stock Modern before the layout click")
    preset=2
    assert(not stack())
    preset=nil
    local dx = (rect.left + rect.right - rect.screenWidth)/2
    point(116.5+dx+.04,6)
    assert(stack(), "projected menu should bring the native bottom stack along")
    version="10.2.2";assert(stack(), "reviewed patch must still move the native bottom stack")
    for _, other in ipairs({"10.2.1", "10.2.3", "10.2.20", "10.3"}) do
        version=other
        assert(not stack(), "unreviewed module "..other.." must retain its own stack")
    end
    version=nil;assert(not stack());version="10.2"
    movers.MainBar=nil;assert(not stack());movers.MainBar=registered
    menu.forbidden=true;assert(not stack());menu.forbidden=nil
    point(116.5+dx,16);assert(not stack())
    point(116.5-dx,6);assert(not stack())
    rect.left,rect.right=0,rect.screenWidth/2
    assert(stack(), "reversed Mainhand")
    size(false)
    point(116.5,6);assert(not stack())
    size(true)
    EditModeManagerFrame=nil
    menu.p=original
end
local function check()
    local items = {main,b2,b3,b4,b5,stance,meter,shard}
    assert(clear(tooltip,minimap) and clear(tooltip,tracker), "tooltip covers minimap or tracker")
    for i,a in ipairs(items) do
        assert(hud.Fits(hud.FrameBounds(a,.65),rect,1), "outside "..i)
        for j,b in ipairs(items) do if j>i then assert(clear(a,b), "overlap "..i.." "..j) end end
        for _,b in ipairs({menu,bags,chat,minimap,tracker,tooltip,utility,player}) do
            assert(clear(a,b), "obstacle "..i)
        end
    end
    local n = writes
    tick()
    assert(writes == n, "steady state rewrote an anchor")
end
assert(main:GetRect()<rect.left and not clear(meter,minimap))
combat = true; tick(); combat = false
version = "10.3"; tick(); version = "10.2"
profile.specOverrides={bar=true}; tick(); profile.specOverrides={}
main.forbidden=true;tick();main.forbidden=nil
local entry=movers.Bar3
movers.Bar3=nil; tick();movers.Bar3=entry
linked.Bar2=true;tick();linked.Bar2=nil
EllesmereUIDB.unlockAnchors.Other={target="MainBar"};tick();EllesmereUIDB.unlockAnchors.Other=nil
addon._displayGeometryTransitionActive=true; tick(); addon._displayGeometryTransitionActive=false
assert(writes==0)
main.reject=true;tick();assert(b2.p[4]==1933 and b3.p[4]==2518 and stance.p[4]==1631)
main.reject=nil
bridges:DisplaySettled()
assert(not bridges.errors.EllesmereUI, bridges.errors.EllesmereUI)
check()
assert(meter.p[4]~=3806)
-- The explicit import still offers each temporary position. Recovery itself
-- must leave the vendor profile untouched.
Enum = {}
addon.API.GetHUDTransferSource=function() return {rect=rect} end
local rows=addon.HUDTransfer:Preview("fit")
assert(rows[1].map.key=="MainBar" and rows[1].position)
assert(math.abs(rows[1].position.x - main:GetRect()) < .01)
-- Entering either editor must not undo the temporary layout. Wait through
-- Unlock's opening animation until its handles are available.
EditModeManagerFrame={editModeActive=true};tick();check()
EditModeManagerFrame=nil
EllesmereUI._unlockActive=true;tick();check()
EllesmereUI._unlockActive=false;tick();check()
-- Return to a full-size single window with the vendor's original anchors.
size(false)
menu.p[4],bags.p[4],chat.p[4]=1942,1929,20
assert(not clear(b4,b5))
tick();check()
assert(b4.p[4] > b5.p[4] and b4.p[4] < rect.right)
-- EUI rebuilds its fixed slot from saved coordinates when a tooltip opens.
tooltip.p[4],tooltip.p[5]=918,-433
assert(not clear(tooltip,minimap))
tick();check()
EllesmereUIDB.tooltipAnchorCursor=true;tick()
assert(tooltip.p[4]==918 and tooltip.p[5]==-433)
EllesmereUIDB.tooltipAnchorCursor=false;tick();check()
-- A live resize without a reload changes the bar point names and pixel
-- snapping while leaving the original unclamped rectangles in place.
local function reanchor(span)
    size(span)
    local nudge=span and .3 or 0
    menu.p[4],bags.p[4],chat.p[4]=span and 3116 or 1942,span and 3425 or 1929,span and 628 or 20
    main.p[4],main.p[5]=2192+nudge,25+nudge
    stance.p[4],stance.p[5]=1631-nudge,173+nudge
    b2.p={"BOTTOM",UIParent,"BOTTOMLEFT",1933+nudge,101.5+nudge}
    b3.p={"BOTTOM",UIParent,"BOTTOMLEFT",2518+nudge,101.5+nudge}
    b4.p={"RIGHT",UIParent,"BOTTOMLEFT",3277.5+nudge,519-nudge}
    b5.p={"RIGHT",UIParent,"BOTTOMLEFT",3226.5+nudge,519-nudge}
    tooltip.p[4],tooltip.p[5]=918+nudge,-433-nudge
    meter.p[4],meter.p[5]=3806,170
    tick();check()
    assert(b2.p[1]=="BOTTOM" and b4.p[1]=="RIGHT")
end
reanchor(true)
reanchor(false)
-- User placement persists through a refresh and release.
savedMeter={x=251,y=625}
meter.p[4],meter.p[5]=251,625
tick()
assert(meter.p[4]==251 and meter.p[5]==625)
addon.db.enabled=false;tick()
assert(main.p[4]==2192 and b4.p[4]==3277.5 and b5.p[4]==3226.5 and meter.p[4]==251)
assert(tooltip.p[4]==918 and tooltip.p[5]==-433)
assert(not clear(b2,b3) and not clear(b4,b5))
-- Login and /reload both start with a fresh bridge and one entering-world
-- event. Timers can be held behind loading. EAB replays its saved points
-- again about 1.6s after it finishes building the bars.
do
    local timers, calls, oldTimer = {}, 0, C_Timer
    C_Timer = {After=function(delay, run) timers[#timers+1]={delay,run} end}
    local function nextCheck()
        local t=table.remove(timers,1)
        assert(t and t[1]==(calls==0 and 0 or .2))
        calls=calls+1
        t[2]()
    end
    addon.db.enabled=true
    local n, saved=writes, {}
    for _,f in ipairs({main,b2,b3,b4,b5,stance}) do saved[f]=f.p end
    local oldHook, afterReplay = hooksecurefunc
    EllesmereUI._EnsureFallbackWatchers=function() end
    hooksecurefunc=function(owner,key,fn)
        if owner==EllesmereUI and key=="_EnsureFallbackWatchers" then afterReplay=fn end
    end
    bridges:BeginSession()
    hooksecurefunc=oldHook
    assert(afterReplay,"missing end-of-replay correction")
    assert(#timers==1 and writes==n)
    local m=movers.MainBar
    movers.MainBar=nil; nextCheck(); movers.MainBar=m
    combat=true; nextCheck(); combat=false
    addon._displayGeometryTransitionActive=true; nextCheck(); addon._displayGeometryTransitionActive=false
    EllesmereUI._unlockActive=true; nextCheck(); EllesmereUI._unlockActive=false
    assert(writes==n)
    nextCheck()
    assert(clear(b2,b3) and clear(b4,b5))
    n=writes
    while calls<9 do nextCheck() end
    assert(writes==n)
    for f,p in pairs(saved) do f.p=p end
    assert(not clear(b2,b3) and not clear(b4,b5))
    EllesmereUI._applyingSavedPositions=true; afterReplay(); EllesmereUI._applyingSavedPositions=nil
    combat=true; afterReplay(); combat=false
    assert(writes==n)
    afterReplay()
    assert(clear(b2,b3) and clear(b4,b5),"replay exposed stale anchors before the next timer")
    nextCheck()
    assert(clear(b2,b3) and clear(b4,b5) and meter.p[4]==251)
    n=writes
    while calls<13 do nextCheck() end
    for f,p in pairs(saved) do f.p=p end
    afterReplay()
    assert(writes==n,"startup hook still active after settling")
    tick(); n=writes
    bridges:BeginSession()
    assert(#timers==0 and writes==n and not bridges.errors.EllesmereUI)
    C_Timer=oldTimer
end
-- Unlock edits a bar to an unrelated position. Do not reapply or restore it.
tick()
main.p[4]=2197
tick();tick();assert(main.p[4]==2197 and b2.p[4]==1933)
-- A replacement row with its original unclamped anchor can be rescued.
local newMain=add("MainBar","BOTTOMRIGHT",2192,25,558,45)
tick()
assert(newMain.p[4]~=2192 and main.p[4]==2197)
addon.db.enabled=false;tick();assert(newMain.p[4]==2192)

-- Editor samples 10/12 and 17/19. Even when the unit and group containers
-- are hidden, their UIParent-relative points can lie below the client. The
-- real unit buttons are parented to the full-screen pet battle hider.
main = newMain
local hider = {GetEffectiveScale=frame.GetEffectiveScale, GetParent=frame.GetParent}
EllesmereUIUnitFrames_Hider = hider
local focus = add("focus","TOPLEFT",1682,-1155,232,100,"EllesmereUIUnitFrames_Focus","TOPLEFT")
local pet = add("pet","CENTER",-301,-261,120,49,"EllesmereUIUnitFrames_Pet","CENTER")
focus.GetParent=function() return hider end
pet.GetParent=focus.GetParent
local raid = add("RF_RaidFrames","TOPLEFT",1205,90,499,300,"EllesmereUIRaidFrameContainer")
local savedRaid = {point="TOPLEFT",relPoint="TOPLEFT",x=1205.5,y=-1091.3}
movers.RF_RaidFrames.loadPosition=function()return savedRaid end
local raidModule, raidHook, raidHooks = {}, nil, 0
EllesmereUI._ModuleNS = {EllesmereUIRaidFrames=raidModule}
raidModule._ApplyTierOffset=function() end
raidModule._RFBaseTopLeft=function() return savedRaid.x, rect.screenHeight+savedRaid.y, raid.w, raid.h end
raidModule._GetEffectiveRaidSize=function() return 16 end
raidModule._RFResolveTierOverride=function() return 20 end
hooksecurefunc=function(module, method, callback)
    assert(module == raidModule and method == "_ApplyTierOffset")
    raidHook,raidHooks=callback,raidHooks+1
end
local party = add("RF_PartyFrames","TOPLEFT",1205,-1092,125,300,"anonymousParty","TOPLEFT")
local flight = add("EUI_FlightTimer","CENTER",0,250,300,54,"anonymousFlight","CENTER")
party.GetName=function() return nil end
flight.GetName=party.GetName
local reminders = add("EABR_Reminders","CENTER",0,200,94,57,"EABR_Anchor","CENTER")
local toast = add("ECHAT_BNToast","BOTTOMLEFT",1545,442,250,50,"BNToastFrame")
local cast = add("ERB_CastBar","TOPLEFT",1807,229,253,20,"ERB_CastBarFrame")
local petbar = add("PetBar","TOPLEFT",1631,203,315,30)
for _,f in ipairs({focus,pet,raid,party,flight,toast,petbar}) do f.hidden=true end
linked.focusCastbar=true
EllesmereUIDB.unlockAnchors.focusCastbar={target="focus",side="BOTTOM"}
movers.focusCastbar={getSize=function()return 191,14 end,
    getFrame=function()error("restricted cast geometry must not be read")end}
movers.ERB_CastBar.getBottomExtra=function()return 13 end
movers.EABR_Reminders.getSize=function()return 94,57 end
local function inside(f)
    local p = f.p
    local ox,oy=hud.PointOrigin(p[3],0,0,rect.screenWidth,rect.screenHeight)
    local dx,dy=hud.PointOrigin(p[1],0,0,f.w,f.h)
    return hud.Fits({left=ox+p[4]-dx,bottom=oy+p[5]-dy,width=f.w,height=f.h},rect,1)
end
local function editorCheck()
    for i,f in ipairs({main,b2,b3,b4,b5,stance,petbar,focus,pet,raid,party,flight,reminders,cast,toast,shard,meter}) do
        assert(inside(f),"unclamped editor bounds "..i)
    end
    assert(clear(raid,party) and clear(stance,petbar) and clear(flight,reminders))
    assert(clear(meter,pet), "temporary meter covered the pet handle")
    assert(select(2,focus:GetRect())>=14 and select(2,cast:GetRect())>=13)
    assert(pet.hidden and raid.hidden and party.hidden and flight.hidden and toast.hidden)
end
savedMeter=nil
addon.db.enabled=true
reanchor(true)
editorCheck()
do
    assert(raidHooks==1 and raidHook)
    local x,y=raid.p[4],raid.p[5]
    local function vendorReset(skip)
        raid.p[4],raid.p[5]=1205,90
        local count=writes
        raidHook()
        if skip then
            assert(writes==count and raid.p[4]==1205 and raid.p[5]==90,"unexpected roster write")
        else
            assert(writes==count+1 and raid.p[4]==x and raid.p[5]==y,"first frame missed raid projection")
            raidHook();tick()
            assert(writes==count+1 and raidHooks==1,"idle update rewrote or hooked again")
        end
    end
    vendorReset()
    combat=true;vendorReset(true);combat=false
    EditModeManagerFrame={editModeActive=true};vendorReset(true);EditModeManagerFrame=nil
    addon._loggingOut=true;vendorReset(true);addon._loggingOut=nil
    addon._displayGeometryTransitionActive=true;vendorReset(true);addon._displayGeometryTransitionActive=nil
    addon.IsBlizzardInputReserved=function()return true end;vendorReset(true);addon.IsBlizzardInputReserved=nil
    raid.forbidden=true;vendorReset(true);raid.forbidden=nil
    UIParent.GetEffectiveScale=function()return .62 end;vendorReset(true);UIParent.GetEffectiveScale=frame.GetEffectiveScale
    addon.db.enabled=false;vendorReset(true);addon.db.enabled=true
    EllesmereUI._unlockActive=true;vendorReset(true);EllesmereUI._unlockActive=nil
    linked.RF_RaidFrames=true;vendorReset(true);linked.RF_RaidFrames=nil
    EllesmereUIDB.unlockAnchors.Other={target="RF_RaidFrames"}
    vendorReset(true);EllesmereUIDB.unlockAnchors.Other=nil
    local prior=profile
    profile={};vendorReset(true);profile=prior
    profile.specOverrides={test=1};vendorReset(true);profile.specOverrides=nil
    raid.w=530;vendorReset(true);raid.w=499
    savedRaid.x=1240;vendorReset(true);savedRaid.x=1205.5
    rect.isSpanned=false;vendorReset(true);rect.isSpanned=true
    size(false);vendorReset(true);size(true)
    raid.p[4]=1240;raidHook();assert(raid.p[4]==1240,"foreign point lost")
    vendorReset()
end
EditModeManagerFrame={editModeActive=true}
focus.hidden=false
tick();editorCheck()
EditModeManagerFrame=nil
focus.hidden=true
-- A late provider reapply after opening Unlock must refresh the detached
-- handle through Sync(), not rewrite its points or save a new profile.
local syncs=0
local handle={_barKey="MainBar",IsVisible=function()return true end,
    Sync=function() assert(inside(main));syncs=syncs+1 end}
EllesmereUnlockMode={IsVisible=handle.IsVisible,GetChildren=function()return handle end}
EllesmereUI._unlockActive=true
main.p[4]=2192.3
tick();tick();editorCheck();assert(syncs==1)
local before=writes
handle._dragging=true
local previous=main.p[4]
main.p[4]=2300
tick()
handle._dragging=false
tick();assert(writes==before and main.p[4]==2300)
main.p[4]=previous -- provider discarded the drag
EllesmereUI._unlockActive=false
tick();editorCheck()
-- Tiny empty anchor and the fallback reminder mover stay centred together.
local reminderX=reminders.p[4]
reminders.w,reminders.h=1,1
tick()
assert(reminderX > 0 and math.abs(reminders.p[4] - reminderX)<.01)
-- EUI converts the saved top offset to a bottom-relative point after each
-- resize. The two actual window heights differ by more than 18 UI units.
size(false);tick() -- Geometry may settle before EUI reapplies the saved position.
raid.p[4],raid.p[5]=1205.26,108.69
reanchor(false)
editorCheck()
raid.p[4],raid.p[5]=1205.33,90.26
reanchor(true)
editorCheck()
raid.p[4],raid.p[5]=1205.32,109.09
reanchor(false)
editorCheck()
addon.db.enabled=false
tick()
assert(focus.p[5]==-1155 and raid.p[5]==109.09 and party.p[5]==-1092)
-- The old layout combines three UIParent anchor conventions. At 2560 wide
-- the target sits partly on the player; on the span it intersects Bar4.
-- The stock mini remains on the player at either size. EUI owns the linked
-- target cast bar. Reserve its height without reading or moving the strip.
local target=add("target","BOTTOMRIGHT",-731,421.67,232,100,"EllesmereUIUnitFrames_Target","BOTTOMRIGHT")
local mini=add("targettarget","CENTER",383.33,-152.5,120,49,"EllesmereUIUnitFrames_TargetTarget","CENTER")
target.GetParent,mini.GetParent=pet.GetParent,pet.GetParent
-- EUI_UnitFrames_Init.lua inserts an extra visibility wrapper for the
-- player alone after the engine spawns it under the common unit hider.
local wrapper={GetEffectiveScale=frame.GetEffectiveScale,GetParent=pet.GetParent}
player._visWrap=wrapper
player.GetParent=function()return wrapper end
target.hidden,mini.hidden=true,true
local function saved(key,point,rel,x,y)
    movers[key].loadPosition=function() return {point=point,relPoint=rel,x=x,y=y} end
end
saved("player","BOTTOM","BOTTOM",404.17,424.17)
saved("target","BOTTOMRIGHT","BOTTOMRIGHT",-730.83,421.67)
saved("targettarget","CENTER","CENTER",383.33,-152.5)
saved("Bar4","CENTER","BOTTOMLEFT",3255,519)
saved("Bar5","CENTER","BOTTOMLEFT",3204,519)
for _,key in ipairs({"player","target"}) do
    local cb=key.."Castbar"
    linked[cb]=true
    EllesmereUIDB.unlockAnchors[cb]={target=key,side="BOTTOM",offsetX=0,offsetY=0}
    movers[cb]=movers.focusCastbar
end
local function unitCheck()
    assert(target.p[4]==-731 and target.p[5]==421.67, "target and linked cast must stay put")
    local strips={player,target,mini,b4,b5}
    for i,f in ipairs(strips)do
        assert(inside(f),"unit or right bar outside")
        for j=i+1,#strips do assert(clear(f,strips[j]),"unit overlap "..i.." "..j) end
    end
    assert(clear(mini,toast) and clear(mini,focus) and clear(mini,raid))
    assert(math.abs(b4:GetRect()-b5:GetRect()-51)<1,"side-bar pair changed spacing")
    local n=writes;tick();assert(n==writes,"unit projection drifted")
end
assert(not clear(player,target) and not clear(player,mini) and not clear(target,mini))
addon.db.enabled=true
player._visWrap=nil
tick();assert(not clear(player,target),"foreign player wrapper accepted")
player._visWrap=wrapper
wrapper.GetParent=function()return {} end
tick();assert(not clear(player,target),"foreign visibility parent accepted")
wrapper.GetParent=pet.GetParent
tick();unitCheck()
assert(player:GetRect()<target:GetRect() and mini.p[4]~=383.33)
EditModeManagerFrame={editModeActive=true}
target.hidden,mini.hidden=false,false
tick();unitCheck()
EditModeManagerFrame=nil
target.hidden,mini.hidden=true,true
reanchor(true);unitCheck()
assert(player.p[4]==404 and b4.p[4]~=3277.8)
EllesmereUI._unlockActive=true
tick();unitCheck()
EllesmereUI._unlockActive=false
addon.db.enabled=false;tick()
assert(not clear(b4,target) and mini.p[4]==383.33)
-- An arbitrary link, custom mini placement or a drag wins over recovery.
EllesmereUIDB.unlockAnchors.targetCastbar.offsetX=8
addon.db.enabled=true;tick()
assert(not clear(b4,target) and mini.p[4]==383.33)
EllesmereUIDB.unlockAnchors.targetCastbar.offsetX=0
mini.p[4]=410
saved("targettarget","CENTER","CENTER",410,-152.5)
tick();assert(mini.p[4]==410 and not clear(b4,target))
saved("targettarget","CENTER","CENTER",383.33,-152.5)
mini.p[4]=383.33;tick();unitCheck()
mini.p[4]=420;tick();tick();assert(mini.p[4]==420)
addon.db.enabled=false;tick()
assert(mini.p[4]==420)
addon.db.enabled=true
reanchor(false)
addon.db.enabled=false;tick()
-- Foreign parents, arbitrary dependent links and failed optional moves
-- cannot displace an already fitted action bar band.
focus.GetParent=function() return {} end
EllesmereUIDB.unlockAnchors.Other={target="RF_RaidFrames"}
party.reject=true
addon.db.enabled=true;tick()
assert(focus.p[5]==-1155 and raid.p[5]==109.09 and party.p[5]==-1092)
assert(inside(main) and inside(b3))

-- EUI_CDM_Blizzard parks a transparent viewer but its Selection can ignore
-- the parent alpha. Only EUI's exact park signature allows disabling the box.
local viewer=add("mockViewer","TOPLEFT",-10000,10000,330,63,"BuffBarCooldownViewer","TOPLEFT")
viewer.alpha=0
viewer.GetAlpha=function(self)return self.alpha end
viewer.SetPoint=function()error("native viewer must stay parked")end
local box=setmetatable({alpha=1,mouse=true,GetParent=function()return viewer end,
    GetAlpha=viewer.GetAlpha,SetMouseClickEnabled=function()error("must use EUI's helper")end,
    IsMouseClickEnabled=function(self)return self.mouse end,
    IsMouseMotionEnabled=function(self)return self.mouse end},{__index=frame})
viewer.Selection=box
local inertWrites=0
EllesmereUI.SetEditModeChildInert=function(f,inert)
    assert(f==box and not combat)
    f.alpha,f.mouse=inert and 0 or 1,not inert
    inertWrites=inertWrites+1
end
tick();assert(inertWrites==0)
EditModeManagerFrame={editModeActive=true}
combat=true;tick();combat=false
viewer.alpha=1;tick();viewer.alpha=0
viewer.p[4]=0;tick();viewer.p[4]=-10000
box.forbidden=true;tick();box.forbidden=nil
box.mouse=false;tick();box.mouse=true
assert(inertWrites==0)
tick();tick();assert(inertWrites==1 and box.alpha==0 and not box.mouse)
viewer.alpha=1;tick();assert(inertWrites==2 and box.alpha==1 and box.mouse)
version="10.2.8";viewer.alpha=0;tick();assert(inertWrites==2)
version="10.2.7";tick();assert(inertWrites==3 and box.alpha==0 and not box.mouse)
EditModeManagerFrame=nil;tick();assert(inertWrites==4 and box.alpha==1 and box.mouse)
EditModeManagerFrame={editModeActive=true};tick()
box.alpha=.5;EditModeManagerFrame=nil;tick()
assert(inertWrites==5 and box.alpha==.5, "another owner took over")
print("EllesmereUI temporary HUD recovery passed")
