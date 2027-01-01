-- Forever 71619, EUI 10.2.5. Align Gamepad Aim puts Mainhand in
-- the middle third for either workspace side. No chat or units required.
local combat, external, version, native = false, false, "10.2.5", true
InCombatLockdown = function() return combat end
C_AddOns = {GetAddOnMetadata=function(k)
    if k == "EllesmereUI" or k == "EllesmereUIActionBars" or k=="EllesmereUIQuestTracker"
        or not native and (k == "EllesmereUIUnitFrames" or k == "EllesmereUIChat") then return version end
end}
Enum = {}
local addon = {isForever=true,db={enabled=true}}
dofile("tests/support/core-bridges.lua").Load(addon, {
    "Bridges/Shared/HUDGeometry.lua","Bridges/EllesmereUI/Layout.lua","Bridges/EllesmereUI/Windows.lua"})
local api = addon.API
local refresh = api.GetBridgeNamespace("EllesmereUI").RefreshRecovery
local rect = {isSpanned=true,screenWidth=5850,screenHeight=1097,left=1950,bottom=0,right=3900,top=1097,width=1950,height=1097}
local metrics = {controllerAimActive=true,paddedDualDisplay=true}
api.GetMainhandRect = function() return rect end
api.GetViewportMetrics = function() return metrics end
api.IsNativeGamepadInterface = function() return native end
api.IsControllerOwned = function() return external end
UIParent = {GetWidth=function() return 5850 end,GetHeight=function() return 1097 end,GetEffectiveScale=function() return .7 end}
local elements, links = {}, {Bar4={target="SCREEN_RIGHT",side="LEFT",offsetY=-23.33}}
local profile = {tooltipFixedPos={centerX=961.951,centerY=-339.500061},shardTransferPos={centerX=-957.951,centerY=-161}}
local ab = {bars={},barPositions={}}
EllesmereUIDB = {unlockAnchors=links}
EllesmereUI = {_unlockRegisteredElements=elements,GetActiveProfileData=function() return profile end,
    IsUnlockAnchored=function(key) return links[key] ~= nil end,IsScreenEdgeKey=function() return true end,
    Lite={GetAddon=function(k) if k=="EllesmereUIActionBars" then return {db={profile=ab}} end end}}
local function make(key,points)
    local o={points=points}
    function o:GetPoint(i) return unpack(self.points[i or 1]) end
    function o:GetNumPoints() return #self.points end
    function o:GetEffectiveScale() return .7 end
    function o:GetParent() return UIParent end
    function o:IsForbidden() return false end
    function o:IsVisible() return not self.hidden end
    function o:IsProtected() return key=="Bar4" or key=="Bar5" end
    function o:IsUserPlaced() return self.user end
    function o:GetRect() return 2925+self.points[1][4]-22.5,548.5+self.points[1][5]-279,45,558 end
    function o:ClearAllPoints() assert(not combat and not self:IsProtected()) self.points={} end
    function o:SetPoint(...)
        assert(not combat and key~="Bar4")
        self.points[key:match("^SCREEN_") and #self.points+1 or 1]={...}
    end
    elements[key]={key=key,folder="EllesmereUIActionBars",getFrame=function() return o end,
        isHidden=function() return o.hidden end,savePosition=function() error("unexpected save") end}
    return o
end
local edge=make("SCREEN_RIGHT",{{"TOPLEFT",UIParent,"TOPRIGHT",0,0},{"BOTTOMLEFT",UIParent,"BOTTOMRIGHT",0,0}})
local function bar(key,x,y)
    ab.bars[key]={orientation="vertical",growDirection="center",overrideNumRows=1,overrideNumIcons=12}
    ab.barPositions[key]={point="CENTER",relPoint="CENTER",x=x,y=y}
    return make(key,{{"CENTER",UIParent,"CENTER",x,y}})
end
EABBar_Bar4=bar("Bar4",1099.17,-22.5)
EABBar_Bar4.points[1][4]=2902.5
EABBar_Bar5=bar("Bar5",1045,-77.500002)
function EllesmereUI.PropagateAnchorChain(key)
    if key=="SCREEN_BOTTOM" then return end
    assert(key=="SCREEN_RIGHT")
    EABBar_Bar4.points[1][4]=2902.5+edge.points[1][4]
end
local function check(four,five)
    refresh()
    assert(EABBar_Bar4:GetRect()==(four and 3855 or 5805),"right edge")
    local l=EABBar_Bar5:GetRect()
    assert(five and l>3780 and l+45<3855 or not five and l==3947.5,"optional column")
    assert(ab.barPositions.Bar5.x==1045)
end
combat=true check(false,false) combat=false
external=true check(false,false) external=false
version="10.2.8" check(false,false)
version="10.2.7" check(true,true)
metrics.controllerAimActive,metrics.paddedDualDisplay=false,false
rect.width,rect.left,rect.right=2925,2925,5850
refresh()
assert(EABBar_Bar4:GetRect()==5805 and EABBar_Bar5:GetRect()==5752)
-- UIParent width and the height-derived edge are rounded separately.
for _,delta in ipairs({-.00014,.00014,.02}) do
    rect.right=5850+delta
    rect.width=rect.right-rect.left
    refresh()
    local want=delta==.02 and 3947.5 or 5752+delta
    assert(math.abs(EABBar_Bar5:GetRect()-want)<.01,"fractional right edge "..delta)
end
rect.width=2925
rect.left,rect.right=0,2925
refresh()
assert(EABBar_Bar4:GetRect()==2880 and EABBar_Bar5:GetRect()==2827)
ab.barPositions.Bar5.x=750
refresh()
assert(EABBar_Bar5:GetRect()==3947.5)
ab.barPositions.Bar5.x=1045
rect.width,rect.left,rect.right=1950,1950,3900
metrics.controllerAimActive,metrics.paddedDualDisplay=true,true
version="10.2.6" check(true,true) version="10.2.5"
metrics.paddedDualDisplay=false check(false,false) metrics.paddedDualDisplay=true
check(true,true) check(true,true)
metrics.controllerAimActive=false check(false,false) metrics.controllerAimActive=true
links.other={fallback={target="SCREEN_RIGHT"}} check(false,false) links.other=nil
links.Bar4.offsetY=-65 check(false,false) links.Bar4.offsetY=-23.33
ab.barPositions.Bar5.y=-65 check(true,false) ab.barPositions.Bar5.y=-77.5
EABBar_Bar5.user=true check(true,false) EABBar_Bar5.user=nil
links.other={target="Bar5"} check(true,false) links.other=nil
EABBar_Bar4.hidden=true EABBar_Bar5.hidden=true check(false,false)
EABBar_Bar4.hidden=false EABBar_Bar5.hidden=false check(true,true)
-- Back to keyboard UI without removing aim padding. Blizzard's
-- tracker now occupies the last 260 units of the viewport.
make("SCREEN_BOTTOM",{{"TOPLEFT",UIParent,"BOTTOMLEFT",0,0},{"TOPRIGHT",UIParent,"BOTTOMRIGHT",0,0}})
local function link(k,base,p,q,x,y)
    links[k]={mode="POINT",target=base,sourcePoint=p,targetPoint=q,offsetX=x,offsetY=y}
end
link("MainBar","SCREEN_BOTTOM","BOTTOMRIGHT","TOP",-39,2)
link("Bar2","MainBar","BOTTOMLEFT","TOPLEFT",35,25)
link("Bar3","Bar2","BOTTOMLEFT","BOTTOMRIGHT",10,0)
link("player","SCREEN_BOTTOM","BOTTOMRIGHT","TOP",-220,372)
link("target","player","BOTTOMLEFT","BOTTOMRIGHT",441,-6)
native=false
ObjectiveTrackerFrame={GetEffectiveScale=UIParent.GetEffectiveScale,IsVisible=function() return true end,
    IsForbidden=function() return false end,GetRect=function() return 3640,120,260,688 end}
refresh()
assert(EABBar_Bar4:GetRect()==3589 and EABBar_Bar5:GetRect()==3536,"avoid the keyboard tracker")
-- The custom tracker can still report its setup rectangle while this
-- same refresh is placing it farther left than the Blizzard tracker.
do
    local before=version
    version="10.2.7"
    elements.EBS_Minimap={loadPosition=function() return {point="CENTER",relPoint="CENTER",x=1004,y=476} end}
    EUI_CustomQuestTracker=make("EQT_Tracker",{{"TOPLEFT",UIParent,"BOTTOMLEFT",1902,856}})
    function EUI_CustomQuestTracker:GetRect() return 1902,88,277,768 end
    refresh()
    local left=EUI_CustomQuestTracker.points[1][4]
    assert(math.abs(left-(rect.right-341.67))<1)
    assert(math.abs(EABBar_Bar4:GetRect()-(left-51))<.01,"first placement must use the pending tracker")
    assert(math.abs(EABBar_Bar5:GetRect()-(left-104))<.01)
    -- 71619 Modern leaves both Blizzard columns hidden at their default
    -- right points. The live EUI strip follows its own link asynchronously.
    Enum.EditModePresetLayouts={Modern=1}
    EditModeManagerFrame={IsActiveLayoutPreset=function() return true end,
        GetActiveLayoutInfo=function() return {layoutIndex=1} end}
    MultiBarRight=make("right",{{"RIGHT",UIParent,"RIGHT",-5,-77}})
    MultiBarLeft=make("left",{{"RIGHT",UIParent,"RIGHT",-55,-77}})
    elements.EQT_Tracker.loadPosition=function()
        return {point="TOPLEFT",relPoint="BOTTOMLEFT",x=1902,y=856}
    end
    local function unit(key,p,x,y)
        local f=make(key,{{p,UIParent,"CENTER",x,y}})
        function f:GetRect() return 2925+x,548.5+y,232,100 end
        function f:SetPoint() error("direct unit write") end
        return f
    end
    PlayerFrame=make("nativePlayer",{{"BOTTOMRIGHT",UIParent,"BOTTOM",-300,250}})
    TargetFrame=make("nativeTarget",{{"BOTTOMLEFT",UIParent,"BOTTOM",300,250}})
    EllesmereUIUnitFrames_Player=unit("player","BOTTOMRIGHT",-202,-184)
    EllesmereUIUnitFrames_Target=unit("target","BOTTOMLEFT",201,-190)
    local e=EllesmereUI
    function e._ExtraAnchorOffset(k)
        if e._anchorExtraOffset and e._anchorExtraOffset[k] then return e._anchorExtraOffset[k]() end
        return 0,0
    end
    function e.ReapplyUnlockAnchor() assert(not combat) end
    for i=1,3 do
        refresh()
        local px,py=e._ExtraAnchorOffset("player")
        local tx,ty=e._ExtraAnchorOffset("target")
        assert(px==-98 and py==-115 and tx==197 and ty==6,"provider owns both unit links")
        assert(EABBar_Bar4:GetRect()==rect.right-50)
        assert(EABBar_Bar5:GetRect()==rect.right-100)
        assert(math.abs(edge.points[1][5]+links.Bar4.offsetY+77)<.01)
        assert(math.abs(EABBar_Bar5.points[1][5]+77)<.01)
        local point=EUI_CustomQuestTracker.points[1]
        assert(point[4]==rect.right-105-277 and point[5]==rect.top-286)
    end
    links.player.offsetY=390
    assert(e._ExtraAnchorOffset("player")==0 and e._ExtraAnchorOffset("target")==0)
    refresh()
    assert(not e._anchorExtraOffset.player and not e._anchorExtraOffset.target)
    links.player.offsetY=372
    local other=function() return 5,5 end
    e._anchorExtraOffset.player=other
    refresh()
    assert(e._anchorExtraOffset.player==other and not e._anchorExtraOffset.target)
    e._anchorExtraOffset,e.ReapplyUnlockAnchor,e._ExtraAnchorOffset=nil,nil,nil
    PlayerFrame,TargetFrame,EllesmereUIUnitFrames_Player,EllesmereUIUnitFrames_Target=nil,nil,nil,nil
    elements.player,elements.target=nil,nil
    EABBar_Bar5.hidden=true
    refresh()
    assert(EUI_CustomQuestTracker.points[1][4]==rect.right-55-277)
    EABBar_Bar5.hidden=false
    EUI_CustomQuestTracker.points[1]={"TOPLEFT",UIParent,"BOTTOMLEFT",100,700}
    refresh()
    assert(EUI_CustomQuestTracker.points[1][4]==100)
    EditModeManagerFrame,MultiBarRight,MultiBarLeft=nil,nil,nil
    elements.EQT_Tracker,elements.EBS_Minimap,EUI_CustomQuestTracker=nil,nil,nil
    version=before
    refresh()
    assert(EABBar_Bar4:GetRect()==3589 and EABBar_Bar5:GetRect()==3536)
end
-- At .70 the Classic stance bar reaches the message frame and its
-- detached input strip. Reserve the whole panel, including the edit box.
link("StanceBar","Bar2","BOTTOMLEFT","TOPLEFT",8.33,3.33)
EABBar_StanceBar=make("StanceBar",{{"BOTTOMLEFT",UIParent,"CENTER",-554,-429}})
function EABBar_StanceBar:GetRect() return 2371,120,96,30 end
ChatFrame1=make("ECHAT_MainChat",{{"CENTER",UIParent,"CENTER",-847,-379}})
function ChatFrame1:GetRect() return 2925+self.points[1][4]-215,548.5+self.points[1][5]-85,430,170 end
local cfg={chatPosition={point="CENTER",relPoint="CENTER",x=-847,y=-379}}
EllesmereUI._ModuleNS={EllesmereUIChat={ECHAT={DB=function() return cfg end,PositionChatPanel=function() end}}}
local bg={GetEffectiveScale=UIParent.GetEffectiveScale,IsForbidden=function() return false end}
function bg:GetRect() local x,y=ChatFrame1:GetRect() return x-20,y-48,470,221 end
EllesmereUI._chatCFD=function() return {bg=bg} end
-- When the stance chain just misses at startup, its final scale can
-- still put it underneath chat. Reserve space before the root resizes.
do
    local stanceRect = EABBar_StanceBar.GetRect
    function EABBar_StanceBar:GetRect() return 2490,120,96,30 end
    function GetPhysicalScreenSize() return 7680,1440 end
    metrics.physicalWidth,metrics.physicalHeight=7680,1440
    metrics.screenWidth,metrics.screenHeight=5850,1097
    metrics.gameLeft,metrics.gameRight,metrics.gameBottom,metrics.gameTop=1950,3900,0,1097
    metrics.isSpanned,metrics.companionTopology,metrics.topologyStatus=true,true,"READY"
    api.GetTargetHUDScale=function(m) assert(m==metrics);return .7*1.1 end
    local entry=api.GetBridgeNamespace("EllesmereUI").EntryChat
    entry(EllesmereUI)
    local x,y=ChatFrame1:GetRect()
    assert(math.abs(x-2016)<1 and math.abs(y-204*1.1)<1, "anticipate stance cleanup at the destination scale")
    -- The saved bar offsets survive the temporary root scale and the
    -- background is a deferred follower with an out-of-date rectangle.
    local previous, oldRect = EllesmereUI._chatCFD, bg.GetRect
    local delta=1097/2*(1-1/1.1)
    EABBar_MainBar=make("MainBar",{{"CENTER",UIParent,"CENTER",0,0}})
    function EABBar_MainBar:GetRect() return 2328,2+delta,558,45 end
    function EABBar_StanceBar:GetRect() return 2490,120+delta,96,30 end
    function bg:GetRect() return 2118,88,470,221 end
    EllesmereUI._chatCFD=function() return {bg=bg,_bgIns={l=-20,b=-48}} end
    local sync=0
    EllesmereUI._ModuleNS.EllesmereUIChat.ECHAT._PositionChatPanelNow=function(f)
        assert(f==ChatFrame1);sync=sync+1
    end
    ChatFrame1.points[1]={"CENTER",UIParent,"CENTER",-847,-379}
    entry(EllesmereUI,true)
    assert(math.abs(select(2,ChatFrame1:GetRect())-204*1.1)<1 and sync==1)
    EllesmereUI._chatCFD,bg.GetRect=previous,oldRect
    EABBar_MainBar,elements.MainBar=nil,nil
    EABBar_StanceBar.GetRect=stanceRect
    api.GetTargetHUDScale=nil
end
refresh()
local _,bottom=bg:GetRect()
assert(bottom>=155 and bottom<160,"keep the input strip clear")
refresh()
assert(select(2,bg:GetRect())==bottom and cfg.chatPosition.y==-379)
EABBar_StanceBar.hidden=true refresh()
assert(select(2,bg:GetRect())<100)
EABBar_StanceBar.hidden=false
cfg.chatSize={width=430,height=170} refresh()
assert(select(2,bg:GetRect())<100)
cfg.chatSize=nil
cfg.chatPosition.x,cfg.chatPosition.y=720,132
ChatFrame1.points[1][4],ChatFrame1.points[1][5]=720,132
refresh()
assert(ChatFrame1.points[1][4]==720 and ChatFrame1.points[1][5]==132)
native=true
ObjectiveTrackerFrame=nil
check(true,true)
EABBar_Bar5.points[1][4]=750
refresh()
assert(EABBar_Bar5.points[1][4]==750)
rect.isSpanned=false refresh()
assert(EABBar_Bar4:GetRect()==5805 and EABBar_Bar5.points[1][4]==750)
print("PASS aligned Gamepad side bars")
