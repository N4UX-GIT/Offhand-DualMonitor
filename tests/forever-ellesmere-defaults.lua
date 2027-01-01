-- Registered, opt-in 10.2.5 elements with no dependency on the HUD suite.
local versions={EllesmereUI="10.2.5", EllesmereUIForeverEssentials="10.2.5", EllesmereUIQoL="10.2.5"}
C_AddOns={GetAddOnMetadata=function(name) return versions[name] end}
local combat, mouse, writes, profile, links, registry=false, false, 0, {}, {}, {}
InCombatLockdown=function() return combat end
IsMouseButtonDown=function() return mouse end
local addon={isForever=true,db={enabled=true}}
local bridges=dofile("tests/support/core-bridges.lua").Load(addon,{
    "Bridges/Shared/HUDGeometry.lua","Bridges/EllesmereUI/Layout.lua","Bridges/EllesmereUI/Windows.lua"})
local r, scale={}, .65
addon.API.GetMainhandRect=function() return r end
UIParent={GetWidth=function() return r.screenWidth end,GetHeight=function() return r.screenHeight end,
    GetEffectiveScale=function() return scale end}
local function span(w,h,s,right,stacked)
    scale=s
    EllesmereUI.PP.perfect=768/h
    local width,height=w*768/h/s,768/s
    r={screenWidth=width,screenHeight=height,isSpanned=true,left=0,bottom=0,right=width,top=height}
    if stacked then r.bottom=height/2 elseif right then r.left=width/2 else r.right=width/2 end
end
local qol={}
EllesmereUIDB={unlockAnchors=links}
EllesmereUI={PP={perfect=768/1080}, _ModuleNS={EllesmereUIQoL=qol}, _unlockRegisteredElements=registry,
    IsUnlockAnchored=function(k) return links[k]~=nil end, GetActiveProfileData=function() return profile end}
local fixtures={}
local function register(key,source,field,y,name,ratio)
    local settings={enabled=true,indicator=true}
    local module={Get=function(k) return settings[k] end}
    if field=="_Fishing" then module.IndicatorOn=function() return settings.indicator end end
    source[field]=module
    local f={key=key,name=name,y=y,ratio=ratio,settings=settings,parent=UIParent,point={"CENTER",UIParent,"CENTER",0,y}}
    function f:GetName() return self.name end
    function f:GetParent() return self.parent end
    function f:IsForbidden() return self.forbidden end
    function f:IsProtected() return self.secure end
    function f:IsUserPlaced() return self.placed end
    function f:GetEffectiveScale() return scale*self.ratio end
    function f:GetNumPoints() return self.points or 1 end
    function f:GetPoint() return unpack(self.point) end
    function f:SetPoint(...)
        assert(not (combat or mouse or self.forbidden or self.secure or self.placed or self.parent~=UIParent))
        self.point={...}; writes=writes+1
    end
    if name then _G[name]=f end
    f.default={point="CENTER",relPoint="CENTER",x=0,y=y}
    f.element={key=key,folder=source==qol and "EllesmereUIQoL" or "EllesmereUIForeverEssentials",
        loadPosition=function() return settings.pos or f.default end,
        isHidden=function() return settings.hidden or false end,
        getFrame=function() assert(not settings.hidden); return f end,
        savePosition=function() error("must never save position") end}
    registry[key]=f.element
    fixtures[#fixtures+1]=f
    return f
end
local function tick() bridges:DisplaySettled() end
local function check(f,x,y)
    assert(math.abs(f.point[4]-x)<.01 and math.abs(f.point[5]-y)<.01, f.key.." misplaced at "..f.point[4]..","..f.point[5])
end
local function verify()
    tick()
    for _,f in ipairs(fixtures) do
        local dx,dy=0,0
        if r.isSpanned and addon.db.enabled then
            dx=(r.left+r.right-r.screenWidth)/2/f.ratio
            dy=(r.top+r.bottom-r.screenHeight)/2/f.ratio
        end
        check(f,(f.x or 0)+dx,f.y+dy)
        assert(not f.settings.pos)
    end
    local n=writes; tick(); assert(n==writes,"steady state rewrote positions")
end
span(3840,1080,.65)
tick()
local stance=register("EUI_ActiveForm",EllesmereUI,"_ActiveForm",-200,"EllesmereUIActiveForm",1)
local bobber=register("EUI_FishingBobber",EllesmereUI,"_Fishing",-180,nil,1)
local junk=register("EUI_JunkList",EllesmereUI,"_JunkItems",0,"EllesmereUIJunkList",1)
local arrow=register("EUI_WaypointArrow",qol,"WaypointArrow",220,nil,.8)
stance.x,stance.point[4]=.547,.547
-- Even without a snap in the original place function these points land
-- on a pixel boundary in the live client.
bobber.x,bobber.point[4]=.38,.38
bobber.y,bobber.point[5]=-180.19,-180.19
arrow.y,arrow.point[5]=220.19,220.19
-- No main bar, unit frames or regular DisplaySettled pass yet.
local hooks={}
EllesmereUI._EnsureFallbackWatchers=function() end
EllesmereUI.RegisterUnlockElements=function() end
hooksecurefunc=function(owner,key,cb)
    assert(owner==EllesmereUI and not hooks[key])
    hooks[key]=cb
end
bridges:BeginSession()
bridges:BeginSession()
assert(writes==4)
local replay,registered=hooks._EnsureFallbackWatchers,hooks.RegisterUnlockElements
arrow.point[4]=0
EllesmereUI._applyingSavedPositions=true; replay(); tick(); assert(writes==4)
EllesmereUI._applyingSavedPositions=nil; replay(); assert(writes==5)
junk.point[4]=0
registered(EllesmereUI,{{key="Bar2"}},"EllesmereUIActionBars"); assert(writes==5)
registered(EllesmereUI,{{key="XPBar"}},"EllesmereUIActionBars"); assert(writes==6)
hooksecurefunc=nil
verify()
span(5120,1440,.7,true)
local n=writes
combat=true; tick(); combat=false
mouse=true; tick(); mouse=false
EllesmereUI._unlockActive=true; tick(); EllesmereUI._unlockActive=nil
assert(n==writes)
verify()
span(2560,2880,.7,false,true); verify()
r.isSpanned=false; verify()
-- Provider lays the frame out afresh when size or style changes.
stance.x,stance.point[4]=0,0
bobber.x,bobber.point[4]=0,0
span(3840,1080,.65,true); verify()
addon.db.enabled=false; verify(); addon.db.enabled=true
-- Even an explicit saved point identical to the default is user-owned.
stance.settings.pos=stance.default
links.child={target=bobber.key}
links[junk.key]={target="other"}
arrow.settings.hidden=true
n=writes; tick(); assert(writes==n)
links.child={target="other",fallback={target=bobber.key}}
tick(); assert(writes==n)
stance.settings.pos=nil; links.child=nil; links[junk.key]=nil; arrow.settings.hidden=nil
n=writes
stance.settings.enabled=false; bobber.settings.indicator=false; junk.default.x=1; arrow.points=2
tick(); assert(writes==n)
stance.settings.enabled=true; bobber.settings.indicator=true; junk.default.x=0; arrow.points=1
stance.element.folder="Unexpected"; bobber.name="Other"; junk.points=2; arrow.default.y=225
tick(); assert(writes==n)
stance.element.folder="EllesmereUIForeverEssentials"; bobber.name=nil; junk.points=nil; arrow.default.y=220
stance.placed=true; bobber.secure=true; junk.forbidden=true; arrow.point[4]=51
tick(); assert(writes==n)
stance.placed=nil; bobber.secure=nil; junk.forbidden=nil; arrow.point[4]=0
profile.specOverrides={custom=true}; tick(); assert(writes==n); profile.specOverrides=nil
versions.EllesmereUI="10.2.6"; tick(); assert(writes==n); versions.EllesmereUI="10.2.5"
versions.EllesmereUIForeverEssentials="10.2.50"; tick(); assert(writes==n+1)
versions.EllesmereUIForeverEssentials="10.2.5"; verify()
-- A future matched installation exposes named roots without opting in
-- anonymous widgets, private hooks, the wizard or profile operations.
r.isSpanned=false;verify()
for k in pairs(versions) do versions[k]="11.0-test" end
r.isSpanned=true
local getter=stance.element.getFrame
stance.element.getFrame=function() error("would create a frame") end
EllesmereUIActiveForm=nil
tick();check(stance,stance.x,stance.y);check(arrow,0,arrow.y);check(bobber,bobber.x,bobber.y)
assert(junk.point[4]>0 and not bridges.errors.EllesmereUI)
EllesmereUIActiveForm=stance;stance.element.getFrame=getter
tick();assert(stance.point[4]>0)
r.isSpanned=false;verify()
links.custom={target=stance.key}
junk.settings.pos=junk.default
r.isSpanned=true;n=writes;tick();assert(writes==n)
links.custom=nil;junk.settings.pos=nil
for k in pairs(versions) do versions[k]="10.2.6" end
verify()
for k in pairs(versions) do versions[k]="10.2.7" end
verify()
for k in pairs(versions) do versions[k]="10.2.5" end
-- Explicitly saving the current translated point transfers ownership.
local saved={point="CENTER",relPoint="CENTER",x=arrow.point[4],y=arrow.point[5]}
arrow.settings.pos=saved
r.isSpanned=false; tick(); check(arrow,saved.x,saved.y)
assert(arrow.settings.pos==saved)
arrow.settings.pos=nil; arrow.point[4]=0; r.isSpanned=true; verify()
-- Releasing an owned point may never write to a newly protected or reparented frame.
stance.parent={}; bobber.secure=true; junk.forbidden=true; arrow.point[4]=73
r.isSpanned=false; n=writes; tick(); assert(writes==n); check(arrow,73,arrow.y)
assert(not bridges.errors.EllesmereUI,bridges.errors.EllesmereUI)
-- An optional provider error cannot suppress recovery of its siblings.
r.isSpanned=true; arrow.point[4]=0
stance.parent=UIParent; stance.point[4]=stance.x
stance.element.loadPosition=function() error("simulated provider failure") end
EllesmereUI._LootFeed={Get=function() error("simulated feed failure") end}
EllesmereUI._durWarnPreviewShown=function() end
EllesmereUI.QoLExtrasGet=function() end
function UIParent:GetChildren() error("simulated optional warning failure") end
tick(); assert(writes==n+1 and arrow.point[4]>0 and stance.point[4]==stance.x)
print("PASS independent optional EllesmereUI anchors, both sides, scale, stacking, user ownership and fault isolation")
