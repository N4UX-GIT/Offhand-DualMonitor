-- Forever 71619. The native Gamepad UI owns the HUD, while ECHAT
-- renders the message frame under an independent panel on UIParent.
local versions={EllesmereUI="10.2.5",EllesmereUIChat="10.2.5"}
C_AddOns={GetAddOnMetadata=function(name) return versions[name] end}
local combat,controller,pad=false,false,true
InCombatLockdown=function() return combat end
local addon={isForever=true,db={enabled=true}}
local bridges=dofile("tests/support/core-bridges.lua").Load(addon,{
    "Bridges/Shared/HUDGeometry.lua","Bridges/EllesmereUI/Layout.lua","Bridges/EllesmereUI/Windows.lua"})
local r={screenWidth=3900,screenHeight=1097,width=1950,height=1097,left=1950,right=3900,bottom=0,top=1097,isSpanned=true}
addon.API.GetMainhandRect=function() return r end
addon.API.IsNativeGamepadInterface=function() return pad end
addon.API.IsControllerOwned=function() return controller end
UIParent={GetWidth=function() return r.screenWidth end,GetHeight=function() return r.screenHeight end,
    GetEffectiveScale=function() return .7 end}
local saved={point="CENTER",relPoint="CENTER",x=-847,y=-379}
local cfg={chatPosition=saved}
local profile={tooltipFixedPos={centerX=961.951,centerY=-339.500061},shardTransferPos={centerX=-958,centerY=-161}}
local original={"CENTER",UIParent,"CENTER",-847.24,-378.67}
local writes,panels,hook=0,0
local f={point=original}
ChatFrame1=f
function f:GetPoint() return unpack(self.point) end
function f:GetNumPoints() return 1 end
function f:GetParent() return UIParent end
function f:IsVisible() return not self.hidden end
function f:IsForbidden() return self.forbidden end
function f:IsProtected() return self.protected end
function f:GetEffectiveScale() return .7 end
function f:GetRect() return 1950+self.point[4]-215,548.5+self.point[5]-57,430,114 end
function f:SetPoint(...)
    assert(not combat and not self.forbidden and not self.protected)
    self.point={...}
    writes=writes+1
end
local el={getFrame=function() return f end,isHidden=function() return false end,
    loadPosition=function() return saved end,savePosition=function() error("unexpected write") end}
local links={}
EllesmereUIDB={unlockAnchors=links}
local panel={DB=function() return cfg end,PositionChatPanel=function(cf) assert(cf==f);panels=panels+1 end,
    PositionChatPanelsNow=function() panels=panels+1 end}
local mod={ECHAT=panel}
EllesmereUI={_unlockRegisteredElements={ECHAT_MainChat=el},_ModuleNS={EllesmereUIChat=mod},
    IsUnlockAnchored=function(k) return links[k]~=nil end,GetActiveProfileData=function() return profile end}
local replay
EllesmereUI._EnsureFallbackWatchers=function() end
hooksecurefunc=function(owner,key,fn)
    if owner==EllesmereUI and key=="_EnsureFallbackWatchers" then
        assert(not replay); replay=fn; return
    end
    assert(owner==panel and key=="PositionChatPanelsNow" and not hook)
    hook=fn
end
local function tick() bridges:DisplaySettled();assert(not bridges.errors.EllesmereUI) end
local function expected()
    local x,y,w,h=f:GetRect()
    assert(x>=r.left and x+w<=r.right and y>r.height/2 and y+h<r.top,"chat outside safe area")
    assert(saved.x==-847 and saved.y==-379)
end
local entry=addon.API.GetBridgeNamespace("EllesmereUI").EntryChat
local transition=addon.API.IsGeometryTransitionActive
addon.API.IsGeometryTransitionActive=function() return true end
function GetPhysicalScreenSize() return 5120,1440 end
local m={isSpanned=true,companionTopology=true,topologyStatus="READY",screenWidth=3900,screenHeight=1097,
    physicalWidth=5120,physicalHeight=1440,gameLeft=r.left,gameRight=r.right,gameTop=r.top,gameBottom=r.bottom}
addon.API.GetViewportMetrics=function() return m end
m.screenWidth=3880;entry(EllesmereUI);m.screenWidth=3900
cfg.chatScreenPoint="CENTER";entry(EllesmereUI);cfg.chatScreenPoint=nil
links.other={fallback={target="ECHAT_MainChat"}};entry(EllesmereUI);links.other=nil
combat=true;entry(EllesmereUI);combat=false
assert(writes==0)
local ns=addon.API.GetBridgeNamespace("EllesmereUI")
local pulse={}
function pulse:SetScript(event,fn) assert(event=="OnUpdate");self.run=fn end
function CreateFrame() return pulse end
ns.BeginChat(EllesmereUI);expected()
f.point=original;hook();expected();assert(writes==2)
pulse:run();pulse:run()
assert(not pulse.run and not ns.entryChat)
f.point=original;hook();assert(writes==2 and f.point==original)
addon.API.IsGeometryTransitionActive=transition
tick();expected();tick();assert(hook and replay and writes==3 and panels==3)
-- Unlock discard in 10.2.6 can restore an explicit pick without changing x/y.
versions.EllesmereUIChat,versions.EllesmereUI="10.2.6","10.2.6"
f.point=original;cfg.chatScreenPoint="CENTER";hook();tick();assert(writes==3)
cfg.chatScreenPoint=nil
mod._chatReanchor=true;hook();tick();assert(writes==3);mod._chatReanchor=nil
EllesmereUI._applyingSavedPositions=true;hook();tick();assert(writes==3);EllesmereUI._applyingSavedPositions=nil
tick();expected();assert(writes==4)
versions.EllesmereUIChat,versions.EllesmereUI="10.2.7","10.2.7"
mod._chatReanchor=true
f.point=original;cfg.chatScreenPoint="CENTER";hook();tick();assert(writes==4)
cfg.chatScreenPoint=nil;mod._chatCanonPending=true;hook();tick();assert(writes==4);mod._chatCanonPending=nil
cfg.chatScreenPoint=nil;tick();expected();assert(writes==5)
tick();expected();assert(writes==5);mod._chatReanchor=nil
versions.EllesmereUIChat,versions.EllesmereUI="10.2.5","10.2.5"
local previousWrites,previousPanels=writes,panels
f.point=original;hook();expected();assert(writes==previousWrites+1 and panels==previousPanels+1)
f.point=original;mod._chatSizingActive=true;hook();tick();assert(writes==previousWrites+1);mod._chatSizingActive=nil
r.left,r.right=0,1950;tick();expected()
r.isSpanned=false;tick();assert(f.point[4]==original[4] and f.point[5]==original[5])
r.isSpanned=true
local n=writes
for _,pair in ipairs({{cfg,"chatSize"},{mod,"_chatUnlockReset"},{mod,"_chatCanonPending"},
    {f,"protected"},{f,"forbidden"},{f,"hidden"},{EllesmereUI,"_unlockActive"}}) do
    pair[1][pair[2]]=true;tick();pair[1][pair[2]]=nil
    assert(writes==n,pair[2])
end
links.other={fallback={target="ECHAT_MainChat"}};tick();links.other=nil
controller=true;tick();controller=false
combat=true;tick();combat=false
versions.EllesmereUIChat="10.2.6";tick();versions.EllesmereUIChat="10.2.5"
profile.shardTransferPos.centerX=-920;tick();profile.shardTransferPos.centerX=-958
pad=false;tick();pad=true
saved.x=-846;f.point[4]=-846;tick();assert(writes==n)
saved.x=-800;f.point[4]=-800;tick();assert(writes==n)
saved.x=-847;f.point[4]=-847.24;tick();expected()
f.point=original;EllesmereUI._applyingSavedPositions=true;replay();assert(writes==n+1)
EllesmereUI._applyingSavedPositions=nil;replay();expected();assert(writes==n+2)
saved.x=50;f.point={"CENTER",UIParent,"CENTER",50,0};replay()
r.isSpanned=false;tick();assert(f.point[4]==50 and writes==n+2)
print("PASS native Gamepad UI wizard chat, both sides, reapply, custom points and restore")
