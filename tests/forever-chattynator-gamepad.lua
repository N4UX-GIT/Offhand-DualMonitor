-- Forever 71619. Model the native clamp separately from GetPoint, which
-- Chattynator 250 persists from both OnSizeChanged and the end of a drag.
local function yes() return true end
local function no() return false end
local pad, combat, editing, version = true, false, false, "250"
InCombatLockdown = function() return combat end
C_AddOns = {GetAddOnMetadata=function() return version end}
OffhandCharDB, SlashCmdList, CHATTYNATOR_CURRENT_PROFILE = {}, {}, "DEFAULT"
local screen=5850
UIParent = {GetWidth=function() return screen end, GetHeight=function() return 1097 end,
    GetEffectiveScale=function() return .7 end}
local m = {paddedDualDisplay=true,controllerAimActive=true,gameLeft=1950,gameRight=3900,
    gameTop=1097,gameBottom=0,workspaceLeft=0,workspaceRight=1950,workspaceTop=1097,workspaceBottom=0}
local owner = {IsForbidden=no}
local function window(pt,x,y,w,h)
    local f = {point={pt,UIParent,"BOTTOM",x,y}, w=w,h=h,inset=0,IsVisible=yes,IsShown=yes,IsForbidden=no,
        GetEffectiveScale=UIParent.GetEffectiveScale, GetScale=function() return 1 end, IsProtected=no,
        GetWidth=function(self) return self.w end, GetHeight=function(self) return self.h end,
        GetPoint=function(self) return unpack(self.point) end,GetNumPoints=function() return 1 end,
        ClearAllPoints=function() error("point write") end,SetPoint=function() error("point write") end}
    function f:GetRight()
        return math.min(screen-self.inset,screen/2+self.point[4]+(self.point[1]=="BOTTOM" and self.w/2 or 0))
    end
    function f:GetLeft() return self:GetRight()-self.w end
    function f:GetBottom() return self.point[5] end
    function f:GetTop() return self:GetBottom()+self.h end
    return f
end
PlayerFrame=window("BOTTOMRIGHT",-185,295,232,100)
local chat=window("BOTTOM",-270,16,500,502)
chat.ScrollingMessages,chat.ButtonsBar,chat.TabsBar={},{},{}
function chat:GetParent() return owner end
function chat:GetID() return 1 end
function chat:SavePosition() error("vendor write") end
function chat:SetScale() error("scale write") end
function chat:IsClampedToScreen() return self.clamped~=false end
function chat:SetClampedToScreen(v) self.clamped=v end
function chat:GetClampRectInsets() return 0,self.inset,0,0 end
function chat:SetClampRectInsets(l,r,t,b)
    assert(not combat and l==0 and t==0 and b==0)
    self.inset=r
end
chat.StartMoving,chat.StartSizing=no,no
function hooksecurefunc(f,key,cb)
    local fn=f[key]
    f[key]=function(...) fn(...);cb(...) end
end
function owner:GetPoint() return "TOPLEFT",chat end
Chattynator={API={GetHyperlinkHandler=function() return owner end}}
local addon={isForever=true,db={enabled=true},modules={}}
local bridges=dofile("tests/support/core-bridges.lua").Load(addon)
assert(loadfile("Core/PopupBounds.lua"))("Offhand",addon)
local api=addon.API
api.IsForeverClient,api.IsControllerOwned,api.IsLoggingOut,api.IsGeometryTransitionActive=yes,no,no,no
api.IsNativeGamepadInterface=function() return pad end
api.IsHUDEditing=function() return editing end
api.GetOptionsMetrics=function() return m end
api.GetViewportMetrics=function() return {} end
assert(loadfile("Bridges/Chattynator/Bridge.lua"))("Offhand",addon)
local function refresh() bridges:Refresh("geometry"); assert(not bridges.errors.Chattynator, tostring(bridges.errors.Chattynator)) end
local command=assert(SlashCmdList.OFFHANDPADCHAT)
local function clear() assert(chat.inset==0 and chat.point[2]==UIParent) end
local function fitted()
    assert(chat:GetRight()==PlayerFrame:GetLeft()-12 and chat:GetLeft()>m.gameLeft)
    assert(chat.point[4]==-270 and chat.w==500 and OffhandCharDB.chattyPadFit)
end
refresh(); clear()
command("fit"); fitted()
refresh(); fitted()
m.workspaceLeft=3900;m.workspaceRight=5850;refresh();fitted()
-- A keyboard workspace assignment is still recorded in native Gamepad.
local restored=0
addon.WorkspaceZones={HasPanel=yes, Restore=function(_,f)
    assert(f==chat and chat.inset==0)
    if not pad then restored=restored+1 end
end}
refresh();fitted()
pad=false;refresh();clear();assert(restored==1)
pad=true;refresh();fitted()
combat=true;command("off");refresh();fitted();combat=false
command("off");clear();assert(not OffhandCharDB.chattyPadFit)
command("fit");fitted();command("off");clear()
addon.WorkspaceZones=nil
chat.point[4]=-700;command("fit");clear();assert(not OffhandCharDB.chattyPadFit)
chat.point[4]=-270;command("fit");fitted()
pad=false;refresh();clear();pad=true;refresh();fitted()
m.controllerAimActive=false;refresh();clear();m.controllerAimActive=true
editing=true;refresh();clear();editing=false;refresh();fitted()
local span=m;m=nil;refresh();clear()
-- The native interface still has the same overlap after Restore Window.
screen=2133
api.GetViewportMetrics=function() return {topologyStatus="RESTORED",isSpanned=false,
    screenWidth=screen,screenHeight=1097,gameLeft=0,gameRight=screen,gameBottom=0,gameTop=1097,workspaceRight=0} end
refresh(); assert(chat:GetRight()==PlayerFrame:GetLeft()-12 and chat:GetLeft()>0)
pad=false;refresh();clear()
pad=true;screen=5850;m=span;refresh();fitted()
CHATTYNATOR_CURRENT_PROFILE="Other";refresh();clear()
CHATTYNATOR_CURRENT_PROFILE="DEFAULT";refresh();fitted()
PlayerFrame.point[4]=-190;refresh();clear();PlayerFrame.point[4]=-185;refresh();fitted()
chat.w=501;refresh();clear();chat.w=500;refresh();fitted()
version="251";refresh();fitted()
version="252";refresh();clear()
-- An unfamiliar build can prove the same clamp-only contract. The mock
-- fails immediately if it sees a point, scale or persistence write.
local function child(parent) return {IsForbidden=no,GetParent=function() return parent end} end
ChattynatorHyperlinkHandler=owner
chat.ScrollingMessagesWrapper=child(chat)
chat.ScrollingMessages=child(chat.ScrollingMessagesWrapper)
chat.ButtonsBar,chat.TabsBar=child(chat),child(chat)
refresh();fitted()
local get=Chattynator.API.GetHyperlinkHandler
Chattynator.API.GetHyperlinkHandler=function() error("provider loading") end
refresh();clear();Chattynator.API.GetHyperlinkHandler=get;refresh();fitted()
for _,pair in ipairs({{chat,"TabsBar"},{chat,"StartSizing"},{chat,"GetID"},
    {chat.ScrollingMessages,"GetParent"},{Chattynator.API,"GetHyperlinkHandler"},
    {_G,"ChattynatorHyperlinkHandler"},{_G,"CHATTYNATOR_CURRENT_PROFILE"}}) do
    local t,k=unpack(pair)
    local old=t[k];t[k]=nil;refresh();clear();command("fit");clear()
    t[k]=old;refresh();fitted()
end
CHATTYNATOR_CURRENT_PROFILE=" ";refresh();clear()
CHATTYNATOR_CURRENT_PROFILE="DEFAULT";refresh();fitted()
chat:SetClampRectInsets(0,34,0,0);refresh();assert(chat.inset==34)
chat:SetClampRectInsets(0,0,0,0);command("fit");fitted()
version="251";refresh();fitted()
version="250";refresh();fitted()
chat.point[4]=-300;refresh();clear();assert(chat.point[4]==-300)
chat.point[4]=-270;refresh();clear()
command("fit"); fitted()
chat:StartMoving();refresh();clear();assert(not OffhandCharDB.chattyPadFit)
command("fit");fitted();chat:StartSizing();refresh();clear();assert(not OffhandCharDB.chattyPadFit)
m.gameLeft=2000;command("fit");clear();m.gameLeft=1950
command("fit");fitted()
chat:SetClampRectInsets(0,31,0,0);refresh();command("off");assert(chat.inset==31)
chat:SetClampRectInsets(0,0,0,0)
command("fit");fitted();command("off");clear()
-- An existing approval may run before the display debounce, only with
-- current, authoritative UI and physical dimensions.
m.isSpanned,m.topologyStatus=true,"READY"
m.screenWidth,m.screenHeight,m.physicalWidth,m.physicalHeight=screen,1097,7680,1440
api.GetViewportMetrics=function() return m end
local pending,physical=true,2560
api.IsGeometryTransitionActive=function() return pending end
GetPhysicalScreenSize=function() return physical,1440 end
OffhandCharDB.chattyPadDeclined=nil
OffhandCharDB.chattyPadFit={profile="DEFAULT",x=-270,y=16,w=500,h=502,playerX=-185,playerY=295,playerW=232,playerH=100}
bridges:BeginSession();clear()
physical=7680
combat=true;bridges:BeginSession();clear()
combat=false;bridges:BeginSession();fitted()
pending=false;refresh();fitted()
command("off");clear()
local clock,offers=0,0
GetTime=function() return clock end
StaticPopupDialogs={}
api.GetText=function(k) return k end
local popup={}
addon._gamepadSafePopup=popup
function popup:Hide()
    self.popupKey=nil
    self.definition.OnHide()
end
api.ShowPopup=function(k)
    assert(not combat and not popup.popupKey)
    popup.popupKey=k;popup.definition=assert(StaticPopupDialogs[k])
    offers=offers+1
    return popup
end
local function wait()
    refresh();clock=clock+3;refresh()
end
wait();assert(offers==0,"explicit off is also a decline")
OffhandCharDB.chattyPadDeclined=nil
combat=true;wait();combat=false;assert(offers==0)
editing=true;wait();editing=false;assert(offers==0)
popup.popupKey="RESTORE";wait();assert(offers==0);popup.popupKey=nil
chat.point[4]=-700;wait();assert(offers==0);chat.point[4]=-270
refresh(); assert(offers==0);clock=clock+3;refresh()
assert(offers==1 and popup.popupKey=="OFFHAND_PAD_CHAT_FIT")
clear();popup:Hide();popup.definition.OnCancel();wait()
assert(offers==1 and OffhandCharDB.chattyPadDeclined);clear()
local function newSession()
    local fresh={isForever=true,db={enabled=true},modules=addon.modules,_gamepadSafePopup=popup}
    local b=dofile("tests/support/core-bridges.lua").Load(fresh)
    for _,k in ipairs({"IsForeverClient","IsNativeGamepadInterface","IsControllerOwned","IsLoggingOut",
        "IsGeometryTransitionActive","IsHUDEditing","GetOptionsMetrics","GetViewportMetrics","ShowPopup","GetText",
        "GetOptionsWindowHelpers"}) do fresh.API[k]=api[k] end
    assert(loadfile("Bridges/Chattynator/Bridge.lua"))("Offhand",fresh)
    bridges=b
    wait()
end
newSession();assert(offers==1);clear()
OffhandCharDB.chattyPadDeclined=nil;newSession();assert(offers==2)
chat.point[4]=-280;popup:Hide();popup.definition.OnAccept();clear()
assert(not OffhandCharDB.chattyPadFit,"stale accept")
chat.point[4]=-270;newSession();assert(offers==3)
popup:Hide();popup.definition.OnAccept();fitted();wait();assert(offers==3)
print("PASS Chattynator Gamepad placement, persistence and ownership")
