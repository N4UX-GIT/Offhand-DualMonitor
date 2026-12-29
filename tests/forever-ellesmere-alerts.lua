-- Forever 71619. QoL and Forever Essentials can run without the HUD suite.
local version, combat, children, scans, writes, cfg, feed = {}, false, {}, 0, 0, {}, {enabled=true}
InCombatLockdown=function() return combat end
C_AddOns={GetAddOnMetadata=function(name) return version[name] end}
version.EllesmereUI, version.EllesmereUIForeverEssentials, version.EllesmereUIQoL="10.2.5","10.2.5","10.2.5"
local addon={isForever=true,db={enabled=true}}
local bridges=dofile("tests/support/core-bridges.lua").Load(addon,{
    "Bridges/Shared/HUDGeometry.lua","Bridges/EllesmereUI/Layout.lua","Bridges/EllesmereUI/Windows.lua"})
local r={screenWidth=3840,screenHeight=1080,left=0,right=1920,top=1080,bottom=0,isSpanned=true}
addon.API.GetMainhandRect=function() return r end
UIParent={GetWidth=function() return r.screenWidth end, GetHeight=function() return r.screenHeight end,
    GetEffectiveScale=function() return .65 end, GetChildren=function() scans=scans+1; return unpack(children) end}
local function frame(p,x,y)
    local f={point={p,UIParent,p,x,y}, GetParent=function() return UIParent end,GetNumPoints=function() return 1 end,
        GetEffectiveScale=UIParent.GetEffectiveScale, IsForbidden=function(self) return self.forbidden end,
        IsProtected=function(self) return self.secure end, GetPoint=function(self) return unpack(self.point) end,
        SetPoint=function(self,...) assert(not combat); self.point={...}; writes=writes+1 end}
    children[#children+1]=f
    return f
end
local function warning()
    local f=frame("CENTER",0,250)
    function f:_applySettings() end
    function f:_show() end
    function f:GetName() return self.name end
    function f:GetWidth() return 399.99996948242 end
    function f:GetHeight() return 39.999938964844 end
    function f:GetFrameStrata() return "HIGH" end
    function f:GetFrameLevel() return 50 end
    f._text={GetParent=function() return f end}
    return f
end
local loot=frame("BOTTOMRIGHT",-320,259.81)
local decoy=warning()
decoy.name="OtherAddon"
local links,profile={},{}
EllesmereUIDB={unlockAnchors=links}
EllesmereUI={_LootFeed={Get=function(k) return feed[k] end}, QoLExtrasGet=function(k) return cfg[k] end,
    _durWarnPreviewShown=function() end, GetActiveProfileData=function() return profile end,
    IsUnlockAnchored=function(key) return links[key] end,
    _unlockRegisteredElements={EUI_LootFeed={getFrame=function() assert(feed.enabled); return loot end}}}
local hook
hooksecurefunc=function(e,k,fn) assert(e==EllesmereUI and k=="QoLExtrasGet" and not hook); hook=fn end
local function tick()
    bridges:DisplaySettled()
    assert(not bridges.errors.EllesmereUI,bridges.errors.EllesmereUI)
end
tick(); tick()
assert(loot.point[4]==-2240 and decoy.point[4]==0 and scans==1 and writes==1)
local warn=warning()
hook("durWarnTextSize")
assert(warn.point[4]==-960 and warn.point[5]==250 and scans==2)
tick(); tick(); assert(writes==2 and scans==2)
cfg.durWarnYOffset=131
warn.point[4],warn.point[5]=0,131
hook("durWarnTextSize")
assert(warn.point[4]==-960 and warn.point[5]==131 and scans==2)
r.left,r.right=1920,3840
combat=true; tick(); combat=false
assert(warn.point[4]==-960 and loot.point[4]==-2240)
tick(); assert(warn.point[4]==960 and loot.point[4]==-320)
r.left,r.bottom,r.screenHeight=0,1080,2160
r.top=2160
tick(); assert(warn.point[4]==0 and warn.point[5]==671 and loot.point[5]==1339.81)
r.isSpanned=false; tick()
assert(warn.point[5]==131 and loot.point[5]==259.81)
r.isSpanned,r.right,r.bottom,r.top,r.screenHeight=true,1920,0,1080,1080
feed.pos,cfg.durWarnPos={point="BOTTOMRIGHT"},{point="CENTER"}
tick(); assert(loot.point[4]==-320 and warn.point[4]==0)
feed.pos,cfg.durWarnPos=nil,nil
links.other={target="EUI_LootFeed"}
tick(); assert(loot.point[4]==-320 and warn.point[4]==-960)
links.other=nil; links.EUI_LootFeed={target="other"}
tick(); assert(loot.point[4]==-320)
links.EUI_LootFeed=nil; feed.enabled=false; tick()
feed.enabled=true; profile.specOverrides={custom=true}
tick(); assert(warn.point[4]==0 and loot.point[4]==-320)
profile.specOverrides=nil
local native=addon.API.IsNativeGamepadInterface
addon.API.IsNativeGamepadInterface=function() return true end
tick();assert(warn.point[4]==-960 and loot.point[4]==-320)
cfg.durWarnPos={point="CENTER"};tick();assert(warn.point[4]==0)
cfg.durWarnPos=nil
addon.API.IsNativeGamepadInterface=native
version.EllesmereUIQoL="10.2.50"
tick(); assert(warn.point[4]==0 and loot.point[4]==-2240)
version.EllesmereUIQoL="10.2.5"
loot.point[4]=-77; warn.point[4]=66; tick()
assert(loot.point[4]==-77 and warn.point[4]==66)
loot.point[4],warn.point[4]=-320,0
EllesmereUI._unlockActive=true; tick()
assert(loot.point[4]==-320 and warn.point[4]==0)
EllesmereUI._unlockActive=false; tick()
assert(loot.point[4]==-2240 and warn.point[4]==-960)
-- A full feed would cover the portrait and its small secondary unit.
function loot:GetRect() return 3840+self.point[4]-300,self.point[5],300,226 end
local function unit(left,bottom,w,h)
    return {GetEffectiveScale=UIParent.GetEffectiveScale,
        GetRect=function() return left,bottom,w,h end, IsVisible=function() return false end}
end
EllesmereUIUnitFrames_Target=unit(1160,355,235,70)
EllesmereUIUnitFrames_TargetTarget=unit(1270,420,160,40)
tick(); tick()
assert(loot.point[4]==-2102 and loot.point[5]==259.81, "reserve the hidden pair with an 8-unit gap")
ObjectiveTrackerFrame=unit(1600,160,320,800)
function ObjectiveTrackerFrame:IsVisible() return true end
tick()
assert(loot.point[4]==-2248 and loot.point[5]==468, "clear the tracker and both unit frames")
addon.db.enabled=false; tick()
assert(loot.point[4]==-320 and warn.point[4]==0 and scans==2)

-- 10.2.5. The two dialogs appear before or without the action bar suite.
local ui,motion,host,hooks=EllesmereUI,{},{},{}
hooksecurefunc=function(obj,k,fn)
    assert(not hooks[k] and (obj==motion or obj==host))
    hooks[k]=fn
end
function motion.Arrive() end
function motion.Stay() end
function host.HostPopup() end
ui.Motion={Toast=function() return motion end}
ui._previewLevelUpToast=function() end
ui.PP={Scale=function(n) assert(n==-284);return -283.43 end}
ui._ModuleNS={EllesmereUIChat={ECHAT=host}}
version.EllesmereUIChat="10.2.5"
addon.db.enabled=true;tick();tick()
local toast=frame("BOTTOM",0,-283.43)
toast.point[3]="TOP"
function toast:GetWidth() return 640 end
function toast:GetFrameStrata() return "FULLSCREEN_DIALOG" end
function toast:GetName() end
local popup=frame("CENTER",0,60)
local dimmer={_popup=popup}
popup._dimmer=dimmer
popup._textBox,popup._editBox={},{}
function popup:GetParent() return dimmer end
function popup:GetName() end
function popup:GetFrameStrata() return "FULLSCREEN_DIALOG" end
function popup:GetWidth() return 520 end
function popup:GetHeight() return 340 end
hooks.Arrive(toast,"panel"); hooks.HostPopup({_eb={}})
assert(toast.point[4]==0 and popup.point[4]==0)
combat=true; hooks.Arrive(toast,"toast"); hooks.HostPopup(dimmer)
assert(toast.point[4]==0 and popup.point[4]==0); combat=false
hooks.Arrive(toast,"toast"); hooks.HostPopup(dimmer)
assert(toast.point[4]==-960 and toast.point[3]=="TOP" and popup.point[4]==-960)
toast.point[4]=0; hooks.Stay(toast); assert(toast.point[4]==-960)
local barProfile={useBlizzardDataBars=false,barPositions={}}
ui.Lite={GetAddon=function(id) assert(id=="EllesmereUIActionBars"); return {db={profile=barProfile}} end}
version.EllesmereUIActionBars="10.2.5"
local function bar(key,y)
    local b=frame("TOP",0,y)
    function b:GetName() return "EllesmereEAB_"..key end
    _G[b:GetName()]=b
    ui._unlockRegisteredElements[key]={folder="EllesmereUIActionBars",key=key,
        getFrame=function() return b end,loadPosition=function() return barProfile.barPositions[key] end}
    return b
end
local xp,rep=bar("XPBar",-100),bar("RepBar",-84)
links.sub={target="XPBar"};barProfile.barPositions.RepBar={point="TOP"}
tick();assert(xp.point[4]==0 and rep.point[4]==0)
links.sub=nil;barProfile.barPositions.RepBar=nil;barProfile.useBlizzardDataBars=true
tick();assert(xp.point[4]==0 and rep.point[4]==0)
barProfile.useBlizzardDataBars=false;tick();assert(xp.point[4]==-960 and rep.point[4]==-960)
local applied=writes;tick();assert(writes==applied)
r.left,r.right=1920,3840;tick()
assert(xp.point[4]==960 and rep.point[4]==960 and popup.point[4]==960 and toast.point[4]==960)
popup.point[4]=120; xp.point[4]=190; tick()
r.isSpanned=false;tick()
assert(toast.point[4]==0 and popup.point[4]==120 and xp.point[4]==190 and rep.point[4]==0)
popup.point[4]=0;version.EllesmereUIChat="10.2.6";version.EllesmereUIQoL="10.2.6"
r.isSpanned=true;hooks.Arrive(toast,"toast");hooks.HostPopup(dimmer);tick()
assert(popup.point[4]==0 and toast.point[4]==0)
print("PASS level toast, copy panel and custom XP/reputation bars")
print("PASS independent Forever loot and durability defaults, late creation, custom positions and restoration")
