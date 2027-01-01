-- EUI 10.2, Forever 71542. Rounded UIParent units from the 2530 x 1353
-- reset reference (64%, 2243.902 x 1200), including dormant Unlock handles.
local rect, combat, writes, cascades, syncs = nil, false, 0, 0, 0
InCombatLockdown = function() return combat end
-- The same geometry must recover with the reviewed 10.2.2 cooldown,
-- chat and Unlock modules. The 10.2 provider remains covered by recovery.
C_AddOns = {GetAddOnMetadata = function() return "10.2.2" end}
Enum = {}
local addon = {isForever = true, db = {enabled = true}}
assert(loadfile("Locales/enUS.lua"))("Offhand",addon)
local bridges = dofile("tests/support/core-bridges.lua").Load(addon, {
    "Bridges/Shared/HUDGeometry.lua", "Bridges/EllesmereUI/Layout.lua", "Bridges/EllesmereUI/Windows.lua",
})
local hud = addon.API.GetBridgeNamespace("HUD")
addon.API.GetMainhandRect = function() return rect end
addon.API.GetHUDTransferSource = function() return {rect=rect} end
UIParent = {GetWidth = function() return rect.screenWidth end, GetHeight = function() return rect.screenHeight end,
    GetEffectiveScale = function() return .64 end}
local function window(span)
    rect = {screenWidth=span and 4266.67 or 2243.902, screenHeight=1200, isSpanned=span,
        left=span and 2133.335 or 0, top=1200, bottom=0}
    rect.right, rect.width, rect.height = rect.screenWidth, rect.screenWidth-rect.left, 1200
end
window(false)
local links, elements, profile = {}, {}, {tooltipFixedPos={centerX=961.951,centerY=-339.5}}
local function link(key, target, p, q, x, y)
    links[key]={mode="POINT",target=target,sourcePoint=p,targetPoint=q,offsetX=x,offsetY=y}
end
link("MainBar","SCREEN_BOTTOM","BOTTOMRIGHT","TOP",-39,2)
link("Bar2","MainBar","BOTTOMLEFT","TOPLEFT",35,25)
link("Bar3","Bar2","BOTTOMLEFT","BOTTOMRIGHT",10,0)
link("player","SCREEN_BOTTOM","BOTTOMRIGHT","TOP",-220,372)
link("target","player","BOTTOMLEFT","BOTTOMRIGHT",441,-6)
links.CDM_utility={target="SCREEN_BOTTOM",side="TOP",offsetX=0,offsetY=248}
EllesmereUIDB={unlockAnchors=links}
EllesmereUI={_unlockRegisteredElements=elements, GetActiveProfileData=function() return profile end,
    IsUnlockAnchored=function(key) return links[key] ~= nil end, IsScreenEdgeKey=function(key) return key=="SCREEN_BOTTOM" end}
local frame={}
function frame:IsForbidden() return false end
function frame:IsProtected() return self.secure end
function frame:IsVisible() return true end
function frame:GetEffectiveScale() return .64 end
function frame:GetName() return self.name end
function frame:GetParent() return UIParent end
function frame:GetNumPoints() return #self.points end
function frame:GetPoint(index) return unpack(self.points[index or 1]) end
function frame:ClearAllPoints()
    assert(self.key=="SCREEN_BOTTOM" and not combat)
    self.points={}
end
function frame:SetPoint(p,parent,q,x,y)
    assert(parent==UIParent and not combat and not self.secure)
    writes=writes+1
    local i=self.key=="SCREEN_BOTTOM" and #self.points+1 or 1
    self.points[i]={p,parent,q,x,y}
end
function frame:GetRect()
    local p,_,q,x,y=self:GetPoint()
    local left,bottom=hud.PointOrigin(q,0,0,rect.screenWidth,rect.screenHeight)
    local dx,dy=hud.PointOrigin(p,0,0,self.width,self.height)
    return left+x-dx,bottom+y-dy,self.width,self.height
end
local function add(key,name,x,y,w,h,p,q)
    local pos={point=p or "CENTER",relPoint=q or "CENTER",x=x,y=y}
    local f=setmetatable({name=name,key=key,width=w,height=h,points={{pos.point,UIParent,pos.relPoint,x,y}}},{__index=frame})
    if name then _G[name]=f end
    elements[key]={getFrame=function() return f end,loadPosition=function() return pos end,
        savePosition=function() error("No saved writes during projection") end}
    return f
end
local edge=add("SCREEN_BOTTOM",nil,0,0,2243.902,1,"TOPLEFT","BOTTOMLEFT")
edge.points[2]={"TOPRIGHT",UIParent,"BOTTOMRIGHT",0,0}
local main=add("MainBar","EABBar_MainBar",-39,-597.8,562,45,"BOTTOMRIGHT")
local player=add("player","EllesmereUIUnitFrames_Player",-202.4,-234.9,232,100,"BOTTOMRIGHT")
local target=add("target","EllesmereUIUnitFrames_Target",200.6,-241.1,232,100,"BOTTOMLEFT")
main.secure,player.secure,target.secure=true,true,true
-- The vendor consumes the strip and follows its own links. The bridge
-- must not write directly to any of these secure frames.
function EllesmereUI.PropagateAnchorChain(key)
    assert(key=="SCREEN_BOTTOM")
    cascades=cascades+1
    local dx=(edge.points[1][4]+edge.points[2][4])/2
    main.points[1][4],player.points[1][4],target.points[1][4]=dx-39,dx-202.4,dx+200.6
end
local map=add("EBS_Minimap","Minimap",1004,476,198,198)
-- EUI crops the square canvas to its anonymous parent's visible size.
local crop=setmetatable({points={{"CENTER",map,"CENTER",0,0}}},{__index=frame})
map.GetParent=function() return crop end
local chat=add("ECHAT_MainChat","ChatFrame1",-846.6,-378.7,430,170)
local chatUpdates=0
EllesmereUI._ModuleNS={EllesmereUIChat={ECHAT={PositionChatPanel=function(f)
    assert(f==chat)
    chatUpdates=chatUpdates+1
end}}}
local chatModule=EllesmereUI._ModuleNS.EllesmereUIChat
local panel,chatConfig=chatModule.ECHAT,{chatPosition=elements.ECHAT_MainChat.loadPosition()}
local chatHooks,panelPasses,panelLeft=0,0
local afterDefault
GameTooltip_SetDefaultAnchor=function() end
panel.DB=function() return chatConfig end
panel.PositionChatPanelsNow=function()
    panelPasses=panelPasses+1
    panelLeft=chat:GetRect()
end
hooksecurefunc=function(provider,method,callback)
    if provider=="GameTooltip_SetDefaultAnchor" then
        assert(not afterDefault, "one default-anchor hook")
        afterDefault=method
        return
    end
    assert(provider==panel and method=="PositionChatPanelsNow" and chatHooks==0)
    chatHooks=chatHooks+1
    local original=provider[method]
    provider[method]=function() original(); callback() end
end
local toast=add("ECHAT_BNToast","BNToastFrame",9.8,344.1,250,50,"BOTTOMLEFT","BOTTOMLEFT")
local timer=add("EBS_ShardTransfer","EllesmereUI_ShardTransferAnchor",-957.9,-161.4,250,50)
local tracker=add("EQT_Tracker","EUI_CustomQuestTracker",1902.4,855.9,277,768,"TOPLEFT","BOTTOMLEFT")
local tip=add("EUI_TooltipAnchor","EllesmereUI_TooltipFixedAnchor",962.3,-339.7,280,165)
local meter=add("EDM_Win1","EllesmereUIDMFrame1",1848.902,170,375,150,"TOPLEFT","BOTTOMLEFT")
elements.EDM_Win1.loadPosition=function() return nil end
local raid=add("RF_RaidFrames","EllesmereUIRaidFrameContainer",200.4,751.2,500,302,"TOPLEFT","BOTTOMLEFT")
local party=add("RF_PartyFrames",nil,400,0,125,302,"LEFT","LEFT")
local cast=add("ERB_CastBar","ERB_CastBarFrame",0,-54,253,20)
local reminder=add("EABR_Reminders","EABR_Anchor",0,200,94,57)
local flight=add("EUI_FlightTimer",nil,0,249.7,300,54)
local boss=add("boss","EllesmereUIUnitFrames_Boss1",660.8,251.4,232,100)
-- Independent 10.2 alert and resource anchors exist outside LayoutSets.
local indicators={
    add("EUI_CombatAlert",nil,0,169,140,34),
    add("EUI_GroupDeathAlert",nil,0,180,140,34),
    add("EUI_TargetDistance",nil,0,120,100,30),
    add("EUI_MovementAlert","EUI_MovementAlertFrame",0,50,200,40),
    add("EUI_LootRolls","EllesmereUILootRolls",0,250.4166717529297,400,44),
    add("ECHAT_WhisperAlert",nil,0,-180,400,100,"TOP","TOP"),
    add("ERB_SwingTimer","ERB_SwingTimerFrame",0,-130,300,30),
    add("ERB_MirrorBars","ERB_MirrorBars",0,300,300,30),
    add("ERB_GCDBar","ERB_GCDBarFrame",0,-78,300,20),
    add("ERB_TotemBar","ERB_TotemBarFrame",0,-120,200,30),
    -- Live Forever span at 1.2 pixels per unit. GetRect rounds both edges.
    add("resource","EllesmereUIResourceBarsFrame",0,-100,1.200222730636597/1.2,1.199984908103943/1.2),
    add("crosshair","EUI_CharacterCrosshair",0,0,1,1),
}
elements.resource,elements.crosshair=nil,nil
local linked=add("EUI_GatewayShardAlert","EUI_GatewayShardFrame",0,150,200,40)
links.EUI_GatewayShardAlert={target="EUI_SecondaryStats"}
local custom=add("EUI_TimeSpiralAlert","EUI_TimeSpiralFrame",41,100,200,40)
local disabledGets=0
local disabled={isHidden=function() return true end,
    getFrame=function() disabledGets=disabledGets+1 end}
elements.EUI_SelfCombatText=disabled
-- Existing 10.2 QoL frames can be hidden or absent from Unlock.
elements.EUI_MovementAlert,elements.EUI_LootRolls=disabled,disabled
elements.EUI_TimeSpiralAlert,elements.EUI_GatewayShardAlert=nil,nil
for _,f in ipairs({indicators[4],indicators[5],linked,custom}) do
    f.IsVisible=function() return false end
end
local function tick()
    bridges:Refresh("tick")
    assert(not bridges.errors.EllesmereUI,bridges.errors.EllesmereUI)
end
local function expect(f,left)
    local actual=f:GetRect()
    assert(math.abs(left-actual)<1.1,f.key.." expected "..left.." got "..actual)
end
local function verifyIndicators()
    for _,f in ipairs(indicators) do expect(f,(rect.left+rect.right-f.width)/2) end
    expect(custom,rect.screenWidth/2-59)
    assert(disabledGets==0,"do not instantiate disabled indicators")
end
local function verify()
    local mid=(rect.left+rect.right)/2
    expect(main,mid-601)
    expect(player,mid-434.4)
    expect(target,mid+200.6)
    expect(map,rect.right-217.33)
    expect(chat,rect.left+60)
    expect(toast,rect.left+10)
    expect(timer,rect.left+39)
    expect(tracker,rect.right-341.67)
    expect(tip,rect.right-300)
    expect(meter,rect.right-395)
    expect(raid,rect.left+200)
    expect(party,rect.left+400)
    expect(cast,mid-126.5)
    expect(reminder,mid-47)
    expect(flight,mid-150)
    expect(boss,mid+545)
    verifyIndicators()
    expect(linked,rect.screenWidth/2-100)
end
tick(); verify(); assert(writes==0 and cascades==0)
-- 71619: a newly created character layout has no stock Modern grid.
-- QuestTracker can be installed without EUI's minimap. Its wizard capture
-- came from a 2243.9-unit window and crosses a 2133.3-unit Mainhand.
do
    local metadata, manager, minimap = C_AddOns.GetAddOnMetadata, EditModeManagerFrame, elements.EBS_Minimap
    EditModeManagerFrame = {IsActiveLayoutPreset=function() return false end}
    C_AddOns.GetAddOnMetadata=function() return "10.2.7" end
    elements.EBS_Minimap=nil
    profile.shardTransferPos={centerX=-958,centerY=-161}
    local saved=elements.EQT_Tracker.loadPosition()
    window(true)
    for _,left in ipairs({0, rect.left}) do
        rect.left,rect.right=left,left+rect.width
        tick();tick()
        expect(tracker,rect.right-341.67)
        assert(saved.x==1902.4 and saved.y==855.9)
    end
    links.other={fallback={target="EQT_Tracker"}}
    tick();expect(tracker,1902.4)
    links.other=nil
    saved.x=1890;tick();expect(tracker,1902.4)
    saved.x=1902.4
    tracker.secure=true;tick();expect(tracker,1902.4)
    tracker.secure=nil
    profile.shardTransferPos=nil
    tick();expect(tracker,1902.4)
    elements.EBS_Minimap=minimap
    C_AddOns.GetAddOnMetadata,EditModeManagerFrame=metadata,manager
    window(false);tick();verify()
    writes,cascades,chatUpdates=0,0,0
end
do
    local metadata, native = C_AddOns.GetAddOnMetadata, addon.API.IsNativeGamepadInterface
    local manager = EditModeManagerFrame
    EditModeManagerFrame = {
        IsActiveLayoutPreset=function() return true end,
        GetActiveLayoutInfo=function() return {layoutIndex=2,interfaceStyle=1} end,
    }
    C_AddOns.GetAddOnMetadata=function() return "10.2.7" end
    addon.API.IsNativeGamepadInterface=function() return true end
    profile.shardTransferPos={centerX=-957.951,centerY=-161}
    window(true)
    for _,left in ipairs({rect.left,0}) do
        rect.left,rect.right=left,left+rect.width
        tick()
        local mid=(rect.left+rect.right)/2
        expect(player,mid-434.4)
        expect(target,mid+200.6)
        expect(map,rect.right-217.33)
        expect(tracker,rect.right-341.67)
        assert(math.abs(tracker.points[1][5]-(rect.top-286))<.01,
            "reserve room for the full Gamepad quest list before it expands")
        expect(timer,rect.screenWidth/2-1082.9)
    end
    local saved=elements.EBS_Minimap.loadPosition()
    saved.x=730
    links.other={fallback={target="EQT_Tracker"}}
    tick()
    expect(map,rect.screenWidth/2+905)
    expect(tracker,1902.4)
    links.other,saved.x=nil,1004
    window(false);tick();verify()
    C_AddOns.GetAddOnMetadata,addon.API.IsNativeGamepadInterface=metadata,native
    EditModeManagerFrame=manager
    profile.shardTransferPos=nil
    writes,cascades=0,0
end
window(true)
combat=true; tick(); combat=false
profile.specOverrides={key=true}; tick(); profile.specOverrides=nil
assert(writes==0 and cascades==0)
-- EUI queues PropagateAnchorChain for the next update. The reviewed
-- cooldown links must also see the new display edge on this update.
link("CDM_cooldowns","CDM_utility","BOTTOM","TOP",0,4.16667)
link("CDM_buffs","CDM_cooldowns","BOTTOM","TOP",0,5)
local reapplied={}
EllesmereUI.ReapplyOwnAnchor=function(key)
    assert(not combat and edge.points[1][4]==rect.left)
    reapplied[#reapplied+1]=key
end
tick(); verify(); assert(cascades==1 and chatUpdates==1)
assert(bridges:HasRole("hud.classicPlayerOverlap"))
links.player.offsetY=480
assert(not bridges:HasRole("hud.classicPlayerOverlap"),"custom unit placement was claimed")
links.player.offsetY=372
local previousBags=BagsBar
BagsBar={IsVisible=function() return true end}
tick()
local ml,mb,mw=meter:GetRect()
assert(ml+mw<=tracker:GetRect()-7 and mb>117,"meter overlaps tracker or bottom row")
local fixedWrites=writes
tick()
assert(writes==fixedWrites,"meter was repositioned twice")
-- The provider can recreate its unsaved bottom-right point after our
-- first fit, using the post-scale UIParent width instead of the login width.
meter.points[1]={"TOPLEFT",UIParent,"BOTTOMLEFT",rect.screenWidth-395,170}
tick()
local lx,ly=meter:GetRect()
assert(math.abs(lx-ml)<.01 and math.abs(ly-mb)<.01,"late default meter escaped Mainhand")
local settled=writes
tick()
assert(writes==settled,"late default meter kept moving")
meter.points[1]={"TOPLEFT",UIParent,"BOTTOMLEFT",rect.screenWidth-399,170}
tick(); tick()
expect(meter,rect.screenWidth-399)
meter.points[1][4]=1848.902
tick()
expect(meter,ml)
local unsavedMeter=elements.EDM_Win1.loadPosition
elements.EDM_Win1.loadPosition=function() return {x=rect.screenWidth-395,y=170} end
meter.points[1]={"TOPLEFT",UIParent,"BOTTOMLEFT",rect.screenWidth-395,170}
tick()
elements.EDM_Win1.loadPosition=unsavedMeter
tick()
expect(meter,rect.screenWidth-395)
meter.points[1][4]=1848.902
tick()
expect(meter,ml)
BagsBar=previousBags
tick(); verify()
tick()
assert(table.concat(reapplied,",")=="CDM_utility,CDM_cooldowns,CDM_buffs")
EllesmereUI.ReapplyOwnAnchor=nil
links.CDM_cooldowns,links.CDM_buffs=nil,nil
do
    -- 10.2 applies its saved centre synchronously on Unlock close and in
    -- a one-shot update after Edit Mode, then refreshes the numeric art.
    local projected=chat.points[1]
    local function reapply(x)
        chat.points[1]={"CENTER",UIParent,"CENTER",x or -846.6,-378.7}
        panel.PositionChatPanelsNow()
    end
    local w=writes
    reapply(); verify()
    assert(chatHooks==1 and writes==w+1 and panelPasses==2 and panelLeft==chat:GetRect())
    for i=1,30 do panel.PositionChatPanelsNow() end
    assert(writes==w+1 and panelPasses==32,"interaction follower must converge")
    EllesmereUI._unlockActive=true; reapply(); EllesmereUI._unlockActive=false
    assert(writes==w+1)
    -- 10.2 snapshots, announces Unlock with the overlay hidden, then
    -- shows it. Its first mover sync must already measure Mainhand.
    local shown=false
    EllesmereUnlockMode={IsShown=function() return shown end}
    EllesmereUI.IsUnlockModeActive=function() return true end
    EllesmereUI._unlockActive=true
    reapply(); verify()
    assert(writes==w+2 and panelLeft==chat:GetRect())
    shown=true
    for i=1,10 do panel.PositionChatPanelsNow() end
    -- Yield even if a drag or keyboard nudge lands on the saved point.
    reapply(-812); reapply()
    assert(chat.points[1][4]==-846.6 and writes==w+2)
    shown=false
    EllesmereUI._unlockActive=false
    reapply(); assert(writes==w+2,"combat suspension retains session ownership")
    EllesmereUI._unlockActive=true
    EllesmereUI._specialUnlockGroup={}
    reapply(); assert(writes==w+2,"leave override sessions alone")
    EllesmereUI._specialUnlockGroup=nil
    EllesmereUI._unlockActive=false
    EllesmereUI.IsUnlockModeActive=nil
    EllesmereUnlockMode=nil
    w=writes
    reapply(); verify(); assert(writes==w+1)
    -- Re-apply on the new physical pixel grid after a resize.
    chat.GetWidth=function() return chat.width end
    chat.GetHeight=function() return chat.height end
    EllesmereUI.PP={SnapCenterForDim=function(value,dim,scale)
        assert(scale==.64 and (dim==430 or dim==170))
        return dim==430 and value-.5 or value
    end}
    reapply(-847.1); verify(); assert(writes==w+2)
    w=writes
    reapply(-846.8)
    EllesmereUI.PP=nil
    combat=true; reapply(); combat=false
    addon.db.enabled=false; reapply(); addon.db.enabled=true
    chatModule._chatSizingActive=true; reapply(); chatModule._chatSizingActive=nil
    chatModule._chatCanonPending=true; reapply(); chatModule._chatCanonPending=nil
    chatConfig.chatSize={w=430,h=170}; reapply(); chatConfig.chatSize=nil
    chatConfig.chatPosition.x=-846.4; reapply(); chatConfig.chatPosition.x=-846.6
    chat.width=425; reapply(); chat.width=430
    rect.left=rect.left+100; reapply(); rect.left=rect.left-100
    profile.specOverrides={key=true}; reapply(); profile.specOverrides=nil
    links.ECHAT_MainChat={target="player"}; reapply(); links.ECHAT_MainChat=nil
    reapply(-820)
    chat.points[2]={"BOTTOMLEFT",UIParent,"BOTTOMLEFT",16,24}
    reapply(); chat.points[2]=nil
    assert(writes==w,"leave changed chat, ownership and display state alone")
    chat.points[1]=projected
end
local before=writes
tick(); verify(); assert(writes==before)
-- BlizzardSkin 10.2.2 parks its fixed box at the saved centre during
-- each default hover. Test before OnShow, with no intervening HUD tick.
do
    local projected=tip.points[1]
    local saved=profile.tooltipFixedPos
    local target=tip
    GameTooltip={GetPoint=function() return "BOTTOMRIGHT",target end,
        IsForbidden=function() return false end}
    local function hover(dx)
        tip.points[1]={"CENTER",UIParent,"CENTER",saved.centerX+(dx or 0),saved.centerY}
        if afterDefault then afterDefault(GameTooltip, UIParent) end
    end
    hover()
    assert(writes==before+1, "fixed tooltip appeared at the old unspanned position before OnShow")
    verify()
    afterDefault(GameTooltip,UIParent)
    assert(writes==before+1, "a settled tooltip should not be written twice")
    target=UIParent; hover(); target=tip
    combat=true; hover(); combat=false
    EllesmereUI._unlockActive=true; hover(); EllesmereUI._unlockActive=false
    EllesmereUIDB.tooltipAnchorCursor=true; hover(); EllesmereUIDB.tooltipAnchorCursor=nil
    EllesmereUIDB.customTooltips=false; hover(); EllesmereUIDB.customTooltips=nil
    links.EUI_TooltipAnchor={target="player"}; hover(); links.EUI_TooltipAnchor=nil
    saved.centerX=saved.centerX+1; hover(); saved.centerX=saved.centerX-1
    rect.left=rect.left+5; hover(); rect.left=rect.left-5
    hover(3)
    assert(writes==before+1,"do not fight edits, custom anchors or stale layouts")
    tip.points[1]=projected
    GameTooltip=nil
end
-- Re-opening a fixed tooltip can reset the source point. Resync detached
-- movers without committing any position to the vendor profile.
tip.points[1][4]=962.3
tip.points[1][5]=-339.7
local mover={_barKey="EUI_TooltipAnchor",IsVisible=frame.IsVisible,Sync=function() syncs=syncs+1 end}
EllesmereUnlockMode={GetChildren=function() return mover end,IsVisible=frame.IsVisible}
EllesmereUI._unlockActive=true
tick(); verify(); assert(syncs==1)
EllesmereUI._unlockActive=false
local saved=elements.MainBar.loadPosition()
EllesmereUI.SnapshotAllAddons=function() return {addons={EllesmereUIActionBars={barPositions={MainBar=saved}}}} end
EllesmereUI.EncodePayload=function(payload)
    assert(payload.data.addons.EllesmereUIActionBars.barPositions.MainBar==saved)
    assert(payload.data.partialImport and payload.data.layoutExcluded)
    return "copy"
end
EllesmereUI.ImportProfileInteractive=function(p) return p.importString=="copy" and p.profileName==nil end
local rows=assert(addon.HUDTransfer:Preview("fit"))
assert(rows[1].position and rows[1].classicCopy)
for i=2,#rows do assert(not rows[i].position,rows[i].map.key) end
assert(addon.HUDTransfer:OpenImport(rows))
assert(profile.tooltipFixedPos.centerX==961.951 and saved.x==-39 and links.player.offsetX==-220)
window(false); tick(); verify(); assert(cascades==2)
-- 10.2 snaps the imported copy's saved links to physical pixels. Check
-- the observed 5120 x 1440 import and /reload against the original layout.
links.MainBar.offsetX,links.MainBar.offsetY=-39.1666675,1.6666667
links.target.offsetX,links.target.offsetY=440.83334,-5.8333335
links.player.offsetY,links.CDM_utility.offsetY=371.66667497,248.33333888
-- Forever 71619, 10.2.5. Exercise the live rounded links, including an
-- already active layout with the two secure units and linked bars.
do
    local metadata, before = C_AddOns.GetAddOnMetadata, cascades
    local versions = {EllesmereUI="10.2.5", EllesmereUIActionBars="10.2.5", EllesmereUIUnitFrames="10.2.5"}
    C_AddOns.GetAddOnMetadata = function(folder) return versions[folder] end
    local ns = addon.API.GetBridgeNamespace("EllesmereUI")
    assert(not ns.ReviewedModule("EllesmereUI"), "do not opt unrelated features into recovery")
    window(true)
    for folder in pairs(versions) do
        versions[folder]="10.2.50"
        assert(not bridges:HasRole("hud.modernPreset"))
        tick()
        assert(cascades==before, "unreviewed "..folder)
        versions[folder]="10.2.5"
    end
    links.Bar2.offsetX=61; tick(); assert(not bridges:HasRole("hud.modernPreset")); links.Bar2.offsetX=35
    combat=true; tick(); combat=false
    profile.specOverrides={key=true}; tick(); profile.specOverrides=nil
    assert(cascades==before)
    tick(); tick()
    assert(bridges:HasRole("hud.modernPreset"), "allow the remaining stock systems on Modern")
    local mid=(rect.left+rect.right)/2
    expect(main,mid-601); expect(player,mid-434.4); expect(target,mid+200.6)
    assert(cascades==before+1)
    window(false); tick()
    assert(cascades==before+2 and edge.points[1][4]==0)
    expect(main,rect.width/2-601); expect(player,rect.width/2-434.4); expect(target,rect.width/2+200.6)
    assert(links.MainBar.offsetX==-39.1666675 and links.player.offsetY==371.66667497)
    C_AddOns.GetAddOnMetadata=metadata
end
window(true);tick();verify()
do
    local transfer, db = addon.HUDTransfer, EllesmereUIDB
    local function snapshot(t)
        if type(t) ~= "table" then return t end
        local out = {}
        for k,v in pairs(t) do out[k] = snapshot(v) end
        return out
    end
    local function needsCopy()
        local plan = assert(transfer:Preview("fit"))
        assert(plan[1].position and plan[1].classicCopy and not transfer:GetWizardFit())
    end
    db.activeProfile = "Default"
    db.profiles = {Default=profile}
    EllesmereUI.GetActiveProfileName = function() return db.activeProfile end
    profile.unlockLayout = {anchors=snapshot(links)}
    profile.addons = {EllesmereUIActionBars={barPositions={MainBar=snapshot(saved)}}}
    needsCopy()
    db.activeProfile,db.profiles.Default = "My HUD",snapshot(profile)
    db.profiles[db.activeProfile]=profile
    transfer.reloadProfile=db.activeProfile
    needsCopy()
    transfer.reloadProfile=nil
    elements.focusCastbar = {getFrame=function() return {} end}
    local focus=add("focus",nil,500,0,220,100)
    local fit = assert(transfer:GetWizardFit())
    assert(fit.summary:find(db.activeProfile,1,true))
    for _,row in ipairs(transfer:Preview("fit")) do
        assert(not row.position and not row.classicCopy)
        assert(row.reason == (row.map.key=="focusCastbar" and "ELLESMERE_HUD_BOUNDS" or "ELLESMERE_HUD_KEEP"))
    end
    assert(transfer:GetWizardFit().signature==fit.signature)
    focus.points[1][4]=516
    assert(transfer:GetWizardFit().signature~=fit.signature, "remeasure before Finish")
    focus.points[1][4]=-510
    needsCopy()
    focus.points[1][4]=500
    local link=profile.unlockLayout.anchors.MainBar
    link.offsetX=link.offsetX-3
    needsCopy()
    link.offsetX=links.MainBar.offsetX
    local point=profile.addons.EllesmereUIActionBars.barPositions.MainBar
    point.x=point.x+20
    needsCopy()
    point.x=saved.x
    profile.specOverrides={example=true}
    assert(not transfer:GetWizardFit())
    profile.specOverrides=nil
    assert(transfer:GetWizardFit())
    local copy=assert(transfer:Preview("ellesmere"))
    assert(copy[1].reason~="ELLESMERE_HUD_KEEP", "explicit native import stays available")
end
window(false);tick();verify();assert(cascades==6)
-- A cold launch on the wider client can leave the bottom-right meter at
-- the wider client's unprojected X after restoring the smaller client.
meter.points[1][4]=3871.67
tick();verify()
links.Bar2.offsetX=44
window(true); tick(); assert(cascades==6 and edge.points[1][4]==0)
links.Bar2.offsetX=35
tick(); verify()
chat.points[1][4]=100
tick(); tick(); assert(chat.points[1][4]==100)
addon.db.enabled=false; tick()
assert(edge.points[1][4]==0 and cast.points[1][4]==0 and chat.points[1][4]==100)
print("PASS Forever Classic linked formations, independent roots, Unlock and profile copy")

-- A return from Healer Hub retains the meter's absolute top-left position
-- and its saved centre offsets. Neither should be permanently rewritten.
addon.db.enabled=true
local retained=add("EDM_Win1","EllesmereUIDMFrame1",20,1180,375,150,"TOPLEFT","BOTTOMLEFT")
local originalMeter={point="CENTER",relPoint="CENTER",x=-1926,y=505}
elements.EDM_Win1.loadPosition=function() return originalMeter end
tick();tick()
expect(retained,rect.left+20)
assert(originalMeter.x==-1926)
addon.db.enabled=false;tick()
expect(retained,20)

-- After a spanned Forever Classic wizard run preserving the original
-- chat, the map and tracker describe a different width from the tooltip.
local function checkRetainedCorners()
    tick();tick()
    expect(chat,rect.left+60)
    expect(timer,rect.left+39)
    expect(tip,rect.right-300)
    expect(map,rect.right-217.33)
    expect(tracker,rect.right-341.67)
end
profile.shardTransferPos={centerX=-958,centerY=-161}
map=add("EBS_Minimap","Minimap",2015,476,198,198)
tracker=add("EQT_Tracker","EUI_CustomQuestTracker",3925,855.833,277,768,"TOPLEFT","BOTTOMLEFT")
chat=add("ECHAT_MainChat","ChatFrame1",-846.666748,-379.166717,430,170)
addon.db.enabled=true
checkRetainedCorners()
expect(retained,rect.left+20)
rect.left,rect.right=0,rect.width
checkRetainedCorners()
window(false); checkRetainedCorners()
addon.db.enabled=false; tick()
assert(chat.points[1][4]==-846.666748 and map.points[1][4]==2015)

-- Rerunning the vendor wizard keeps its map, chat, tracker and tooltip,
-- and replaces the screen links with independent centres. Exercise the
-- ordinary checker without requiring an installed copy of the provider.
addon.db.enabled=true
for key in pairs(links) do links[key]=nil end
profile.unlockLayout=nil
profile.addons.EllesmereUIActionBars={bars={},barPositions={},foreverHideEndCaps=true}
local ab=profile.addons.EllesmereUIActionBars
chat.points[1][4]=-846.6
toast=add("ECHAT_BNToast","BNToastFrame",10,344.1666870117188,250,50,"BOTTOMLEFT","BOTTOMLEFT")
local bars={}
for i=1,5 do
    local k=i==1 and "MainBar" or "Bar"..i
    bars[i]=add(k,"EABBar_"..k,i<4 and 0 or (i==4 and -362 or 363),-488+49*(i-1),i<4 and 562 or 135,45)
    ab.bars[k]={orientation="horizontal",overrideNumIcons=12,overrideNumRows=i<4 and 1 or 4}
    ab.barPositions[k]=elements[k].loadPosition()
end
saved=ab.barPositions.MainBar
local independent=add("player","EllesmereUIUnitFrames_Player",-237,-218,200,60)
local cd=add("CDM_cooldowns","ECME_CDMBar_cooldowns",0,-119,150,52)
local dm=add("EDM_Win1","EllesmereUIDMFrame1",922,-513,375,150)
EllesmereUIDB.activeProfile="Default"
EllesmereUIDB.profiles.Default=profile
for _,count in ipairs({1,2,3,5}) do
    for i,f in ipairs(bars) do ab.bars[f.key].barVisibility=i<=count and "always" or "never" end
    window(true)
    tick();tick()
    verifyIndicators()
    checkRetainedCorners()
    local mid=(rect.left+rect.right)/2
    for i,f in ipairs(bars) do
        expect(f,(i<=count and mid or rect.screenWidth/2)+ab.barPositions[f.key].x-f.width/2)
    end
    expect(cd,mid-75)
    expect(toast,rect.left+10)
    expect(independent,mid-337)
    expect(dm,rect.right-387)
    expect(tracker,rect.right-341.67)
    expect(map,rect.right-217.33)
    local copy=assert(addon.HUDTransfer:Preview("fit"))
    assert(copy[1].classicCopy and copy[1].position.x==0 and not addon.HUDTransfer:GetWizardFit())
    assert(addon.HUDTransfer:OpenImport(copy))
    window(false)
    tick()
    verifyIndicators()
    checkRetainedCorners()
    expect(bars[1],rect.screenWidth/2-281)
    expect(toast,10)
    assert(saved.x==0)
end
-- Hidden EUI 10.2 BNet toast retained across a Wide Angle switch. A
-- provider reset in Unlock must bring its visible handle along too.
window(true)
local toastSyncs=0
local toastMover={_barKey="ECHAT_BNToast",IsVisible=frame.IsVisible,Sync=function() toastSyncs=toastSyncs+1 end}
EllesmereUnlockMode={GetChildren=function() return toastMover end,IsVisible=frame.IsVisible}
EllesmereUI._unlockActive=true
function toast:IsVisible() return false end
tick(); tick()
expect(toast,rect.left+10)
assert(toastSyncs==1)
toast.points[1][4]=60
tick(); expect(toast,60)
EllesmereUI._unlockActive=false
window(false); tick(); expect(toast,60)
-- In a wizard-to-wizard switch the map keeps its original single-screen
-- centre but the chat position was picked on the full span. The toast can
-- come from either the original left edge or the recovered chat panel.
local chatSettings={chatPosition={point="CENTER",relPoint="CENTER",x=-1858,y=-378}}
profile.addons.EllesmereUIChat={chat=chatSettings}
chat=add("ECHAT_MainChat","ChatFrame1",-1858,-378,430,170)
for _,left in ipairs({2,2075}) do
    local bottom=left==2 and 345 or 346
    chatSettings.toastPosition={point="BOTTOMLEFT",relPoint="BOTTOMLEFT",x=left,y=bottom}
    toast=add("ECHAT_BNToast","BNToastFrame",left,bottom,250,50,"BOTTOMLEFT","BOTTOMLEFT")
    window(true)
    tick();tick()
    expect(chat,rect.left+60)
    expect(toast,rect.left+2)
    window(false)
    tick()
    expect(chat,60)
    expect(toast,left)
    assert(chatSettings.toastPosition.x==left and chatSettings.chatPosition.x==-1858)
end
window(true)
ab.bars.Bar4.overrideNumRows=1
tick(); expect(bars[1],rect.screenWidth/2-281)
print("PASS independent EUI wizard presets and unchanged partial import")

-- Switch sides without restoring. A previously linked alert is independent now.
rect.left,rect.right=0,rect.width
tick(); verifyIndicators()
expect(linked,(rect.left+rect.right-linked.width)/2)
window(false); tick()
rect.isSpanned,rect.screenHeight=true,2400
function EUI_CharacterCrosshair:GetEffectiveScale() return .32 end
tick(); verifyIndicators()
assert(indicators[1].points[1][5]==169-600 and indicators[6].points[1][5]==-1380)
assert(EUI_CharacterCrosshair.points[1][5]==-1200)
-- A provider event may reapply its stock point. A user move must win.
indicators[1].points[1][5]=169
tick()
assert(indicators[1].points[1][5]==169-600)
indicators[1].points[1][4],indicators[1].points[1][5]=41,91
tick(); window(false); tick()
assert(indicators[1].points[1][4]==41 and indicators[1].points[1][5]==91)
assert(EUI_CharacterCrosshair.points[1][5]==0 and indicators[6].points[1][5]==-180)
local root=EllesmereUIResourceBarsFrame
assert(root.points[1][4]==0 and root.points[1][5]==-100)
window(true)
root.width=1.02
tick(); assert(root.points[1][4]==0)
root.width,root.height=1,.98
tick(); assert(root.points[1][4]==0)
root.height,root.points[1][5]=1,-99
tick(); assert(root.points[1][4]==0)
root.points[1][5]=-100.0001
tick(); expect(root,(rect.left+rect.right-1)/2)
window(false); tick()
assert(root.points[1][4]==0 and root.points[1][5]==-100.0001)
custom.points[1][4]=0
window(true); tick()
expect(custom,(rect.left+rect.right-custom.width)/2)
window(false); tick()
assert(custom.points[1][4]==0 and EllesmereUILootRolls.points[1][5]==250.4166717529297)
EllesmereUILootRolls=nil
window(true); tick()
assert(disabledGets==0 and not EllesmereUILootRolls)
print("PASS EUI stock alerts on left and stacked spans, scale, reset and manual move")
