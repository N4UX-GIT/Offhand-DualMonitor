-- Forever 71619. These protected bars were initially captured while hidden.
local versions={EllesmereUI="10.2.5",EllesmereUIActionBars="10.2.5"}
C_AddOns={GetAddOnMetadata=function(name) return versions[name] end}
local combat,writes=false,0
InCombatLockdown=function() return combat end
local addon={isForever=true,db={enabled=true}}
local bridges=dofile("tests/support/core-bridges.lua").Load(addon,{
    "Bridges/Shared/HUDGeometry.lua","Bridges/EllesmereUI/Layout.lua","Bridges/EllesmereUI/Windows.lua"})
local r={screenWidth=3900,screenHeight=1097,width=1950,height=1097,left=0,right=1950,bottom=0,top=1097,isSpanned=true}
addon.API.GetMainhandRect=function() return r end
UIParent={GetWidth=function() return r.screenWidth end,GetHeight=function() return r.screenHeight end,
    GetEffectiveScale=function() return .70 end}
local elements,links,bars,pos,defaults,frames={},{},{},{},{},{}
local profile={bars=bars,barPositions=pos}
local entries={db={profile=profile}}
EllesmereUIDB={unlockAnchors=links,ppUIScale=.6399999856948853}
EllesmereUI={PP={perfect=768/1440},_unlockRegisteredElements=elements,
    Lite={GetAddon=function(k) assert(k=="EllesmereUIActionBars");return entries end},
    IsUnlockAnchored=function(k) return links[k]~=nil end}
EditModeManagerFrame={GetDefaultAnchor=function(_,f) return defaults[f] end}
local function frame(x,y,w,h,point)
    local f={point={point or "CENTER",UIParent,"CENTER",x,y},parent=UIParent}
    function f:GetPoint() return unpack(self.point) end
    function f:GetNumPoints() return 1 end
    function f:GetParent() return self.parent end
    function f:IsVisible() return not self.hidden end
    function f:IsForbidden() return self.forbidden end
    function f:IsProtected() return true end
    function f:IsUserPlaced() return self.placed end
    function f:GetEffectiveScale() return .7 end
    function f:GetHeight() return h end
    function f:GetRect() return r.screenWidth/2+self.point[4]-w/2,r.screenHeight/2+self.point[5]-(point and h or h/2),w,h end
    function f:SetPoint(...)
        assert(not combat and not self.forbidden and self.parent==UIParent and not self.placed)
        self.point={...}
        writes=writes+1
    end
    return f
end
local function tick() bridges:DisplaySettled();assert(not bridges.errors.EllesmereUI) end
for i=6,8 do
    local key="Bar"..i
    local y=-50*(i-6)
    local native=frame(0,y*.99999992370605,562,45,"TOP")
    _G["MultiBar"..(i-1)]=native
    defaults[native]={point="TOP",relativePoint="CENTER",offsetX=0,offsetY=y}
    local saved=i==6 and -21.666667150954 or y-22.5
    local f=frame(.38,saved+.25,558,45)
    frames[i],_G["EABBar_"..key]=f,f
    pos[key]={point="CENTER",relPoint="CENTER",x=0,y=saved}
    bars[key]={barVisibility="always",orientation="horizontal",overrideNumRows=1,overrideNumIcons=12,growDirection="center"}
    elements[key]={key=key,folder="EllesmereUIActionBars",isHidden=function() return f.hidden or false end,
        getFrame=function() return f end, savePosition=function() error("unexpected save") end}
end
EllesmereUIUnitFrames_Player=frame(-1295,-133,232,100)
EllesmereUIUnitFrames_Target=frame(-655,-140,232,100)
EllesmereUIUnitFrames_Target.hidden=true
local function expect(i,x)
    assert(math.abs(frames[i].point[4]-x)<.01,"Bar"..i.." at "..frames[i].point[4])
end
local function reset() r.isSpanned=false; tick();r.isSpanned=true end
combat=true; tick(); combat=false; assert(writes==0)
EllesmereUI._unlockActive=true;tick();EllesmereUI._unlockActive=nil;assert(writes==0)
tick()
for i=6,8 do expect(i,-974.62);assert(frames[i].point[5]+22.5 < -190) end
local y=frames[6].point[5]
assert(math.abs(y-frames[8].point[5]-100.83333)<.01)
tick();assert(writes==3)
frames[7].hidden=true;tick();expect(7,.38);assert(frames[6].point[5]==y)
frames[7].hidden=false;tick();expect(7,-974.62)
-- The initial lower band intersects the native Main Hand timer on Forever.
-- The entire root, including the dormant buff row, must stay available.
SwingTimerMainHandFrame=frame(-975,-309,426,30)
tick()
local upper=frames[6].point[5]
assert(upper+23<r.top/2 and upper-123>0 and math.abs(upper-frames[8].point[5]-100.83333)<.01)
SwingTimerMainHandFrame.hidden=true
BottomManagedFrameContainer=frame(-975,-375,573,185)
tick();assert(frames[6].point[5]==upper)
frames[7].hidden=true;tick();expect(7,.38);assert(math.abs(frames[8].point[5]-upper+100.83333)<.01)
frames[7].hidden=false
BottomManagedFrameContainer.hidden=true
tick();assert(frames[6].point[5]==y)
r.left,r.right=1950,3900;tick()
EllesmereUIUnitFrames_Player.point[4]=655
EllesmereUIUnitFrames_Target.point[4]=1295
BottomManagedFrameContainer.hidden=false
BottomManagedFrameContainer.point[4]=975
tick();assert(frames[6].point[5]==upper)
for i=6,8 do expect(i,975.38) end
reset()
for i=6,8 do expect(i,.38);assert(pos["Bar"..i].x==0) end
-- Native Gamepad UI still draws EUI's independent optional holders.
-- Keep the controller frame in place even when it intersects the stack.
local native,owner=addon.API.IsNativeGamepadInterface,addon.API.IsControllerOwned
addon.API.IsNativeGamepadInterface=function() return true end
GamepadMainActionBarFrame=frame(975,-100,650,202)
local points={}
for i=6,8 do
    local f=_G["MultiBar"..(i-1)]
    points[i]=f.point
    f.point,f.hidden,f.parent={"TOPLEFT",UIParent,"TOPLEFT",0,0},true,{}
end
local getDefault=EditModeManagerFrame.GetDefaultAnchor
EditModeManagerFrame.GetDefaultAnchor=function() error("Gamepad has no Edit Mode default") end
tick();for i=6,8 do expect(i,975.38);assert(frames[i].point[5]>0) end
assert(GamepadMainActionBarFrame.point[5]==-100)
reset()
MultiBar5.hidden=false;MultiBar6.point[4]=1;pos.Bar8.y=-122
tick();for i=6,8 do expect(i,.38) end
MultiBar5.hidden=true;MultiBar6.point[4]=0;pos.Bar8.y=-122.5
tick();for i=6,8 do expect(i,975.38) end
addon.API.IsControllerOwned=function() return true end
tick();for i=6,8 do expect(i,.38) end
addon.API.IsNativeGamepadInterface,addon.API.IsControllerOwned=native,owner
GamepadMainActionBarFrame=nil
EditModeManagerFrame.GetDefaultAnchor=getDefault
for i=6,8 do
    local f=_G["MultiBar"..(i-1)]
    f.point,f.hidden,f.parent=points[i],false,UIParent
end
-- First span, before 10.2.5 rewrites the 1369-high profile on the 1440 grid.
local old={-21.91380618740122,-72.75383654217205,-122.7173146494468}
pos.MainBar={point="CENTER",relPoint="CENTER",x=-319.9415703360578,y=-575.894826604904}
for i=6,8 do
    pos["Bar"..i].y=old[i-5]
    frames[i].point[5]=old[i-5]+.25
end
tick();for i=6,8 do expect(i,975.38) end
reset()
pos.MainBar.x=pos.MainBar.x+.1
tick();for i=6,8 do expect(i,.38) end
pos.MainBar.x=-319.9415703360578
pos.Bar7.y=old[2]+.02
tick();for i=6,8 do expect(i,.38) end
-- Custom X, a deliberately centered custom Y, and an incoming fallback.
for _,custom in ipairs({{-22,-72,-122},{-23.33333,-71.66667,-121.66667}}) do
    for i=6,8 do
        pos["Bar"..i].y=custom[i-5]
        frames[i].point[5]=custom[i-5]+.25
    end
    tick();for i=6,8 do expect(i,.38) end
end
for i=6,8 do
    pos["Bar"..i].y=i==6 and -21.666667150954 or -50*(i-6)-22.5
    frames[i].point[5]=pos["Bar"..i].y+.25
end
pos.Bar6.x=30;pos.Bar7.y=100;links.child={fallback={target="Bar8"}}
tick();for i=6,8 do expect(i,.38) end
pos.Bar6.x=0;pos.Bar7.y=-72.5;links.child=nil
links.Bar6={target="player"};bars.Bar7.barVisibility="never";defaults[MultiBar7].offsetY=-90
tick();for i=6,8 do expect(i,.38) end
links.Bar6=nil;bars.Bar7.barVisibility="always";defaults[MultiBar7].offsetY=-100
MultiBar5.point[5]=.02;MultiBar6.point[5]=-49;MultiBar7.point[5]=-99
tick();for i=6,8 do expect(i,.38) end
MultiBar5.point[5]=0;MultiBar6.point[5]=-50;MultiBar7.point[5]=-100
frames[6].placed=true;frames[7].forbidden=true;frames[8].parent={}
tick();for i=6,8 do expect(i,.38) end
frames[6].placed=nil;frames[7].forbidden=nil;frames[8].parent=UIParent
versions.EllesmereUI="10.2.50";tick();for i=6,8 do expect(i,.38) end
versions.EllesmereUI="10.2.5";tick();expect(6,975.38)
-- A user saves our current point, moves a second row, then unspans.
pos.Bar6={point="CENTER",relPoint="CENTER",x=frames[6].point[4],y=frames[6].point[5]}
frames[7].point[4]=93
reset();expect(6,975.38);expect(7,93);expect(8,.38)
print("PASS numbered EUI bars on both sides, unit clearance, hide, custom saves, links and restore")
