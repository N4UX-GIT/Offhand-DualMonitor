local client = dofile("tests/support/bridge-client.lua")
client.Reset()
local addon=client.LoadOffhand()
local api, bridges, r=addon.API, addon.Bridges, addon.AddonResilience
local now, count, other = 1,0,0
GetTime=function() return now end
local bad={contract=1,addons={"ChatAlias"},Refresh=function() error("private error") end,
    bagProvider={GetToggleFrame=function() error("private") end,toggleActions={"TEST"}},
    mapProvider={owner="Map",UpdateFollow=function() return true end}}
assert(api.RegisterBridge("Vendor",bad))
assert(api.RegisterBridge("Healthy",{contract=1,Refresh=function() other=other+1 end}))
assert(api.RegisterAddonData("Facts",{}))
for i=1,3 do bridges:Refresh("tick") end
assert(other==3)
bad.Refresh=function() count=count+1 end
bridges:Refresh("tick")
assert(count==1 and other==4,"replacement must not inherit backoff")
bad.Refresh=nil
bad.mapProvider.UpdateFollow=nil
setmetatable(bad.mapProvider,{__index=function() error("private lookup") end})
bridges:Refresh("tick")
bridges:CallMap("Map","UpdateFollow")
assert(other==5 and not bridges:GetBagToggleFrame("TEST"))
assert(r:Inspect().issues>=3)
bad.Refresh=function() count=count+1 end
bad.mapProvider.UpdateFollow=function() return 1 end
bad.bagProvider.GetToggleFrame=function() return "safe" end
assert(bridges:GetBagToggleFrame("TEST")=="safe")
assert(bridges:CallMap("Map","UpdateFollow")==1)
bridges:Refresh("tick")
assert(r:Inspect().issues==0)
-- All shared anchor writers must reject an anchor changed after capture.
local f=client.Frame("TestFrame")
f:SetPoint("CENTER",UIParent,"CENTER",45,0)
local here={f:GetPoint(1)}
local nextPoint={"CENTER",UIParent,"CENTER",60,0}
f:ClearAllPoints()
f:SetPoint("CENTER",UIParent,"CENTER",50,0)
assert(not r:Anchor(f,nextPoint,here))
assert(select(4,f:GetPoint(1))==50)
here={f:GetPoint(1)}
nextPoint[4]=math.huge
assert(not r:Anchor(f,nextPoint,here) and select(4,f:GetPoint(1))==50)
nextPoint[4]=60
f.SetPoint=false
assert(not r:Anchor(f,nextPoint,here) and f:GetNumPoints()==1)
f.SetPoint=nil
assert(r:Anchor(f,nextPoint,here))
client.loaded.ChatAlias=true
C_AddOns.GetAddOnMetadata=function(name,key)
    if name=="Offhand" then return key=="Version" and "2.1.5" or "beta.55" end
    return "1.02 @everyone |Hprivate"
end
client.spanned=false
addon.db={enabled=true,learnedAddonWindows={privateName={owner="privateOwner"}}}
assert(loadfile("Locales/enUS.lua"))("Offhand",addon)
local controls={}
local widgets={}
local function Widget()
    local w={scripts={}}
    function w:SetText(v) self.text=v end
    function w:GetText() return self.text end
    function w:SetHeight(v) self.h=v end
    function w:SetScript(k,fn) self.scripts[k]=fn end
    function w:CreateFontString() return Widget() end
    function w:Show() self.hidden=false end
    function w:Hide() self.hidden=true end
    function w:SetFocus() self.focus=true end
    function w:ClearFocus() self.focus=false end
    function w:HighlightText() self.selected=true end
    local function noop() end
    w.SetSize,w.SetJustifyH,w.SetWidth,w.SetPoint,w.ClearAllPoints=noop,noop,noop,noop,noop
    w.SetAutoFocus,w.SetMultiLine,w.SetFontObject=noop,noop,noop
    return w
end
controls.CreateFrame=function() local w=Widget(); widgets[#widgets+1]=w; return w end
controls.GetCardContentTop=function() return 32 end
controls.MeasureWrappedText=function() return 45 end
addon.UIControls=controls
assert(loadfile("UI/SupportDiagnostics.lua"))("Offhand",addon)
local s=addon.SupportDiagnostics
local function run()
    local text,n,loaded,waiting=s.Run()
    assert(#text<1900 and not text:find("private") and not text:find("@"))
    assert(loaded==1 and waiting==1 and text:find("ChatAlias",1,true),text)
    return text,n
end
local text,n=run()
assert(n==0,text)
assert(count==2 and other==6,"diagnostics must not refresh providers")
local card=s.Create({}, Widget, function() end)
local first=card.h
assert(widgets[2].hidden)
widgets[1].scripts.OnClick()
assert(card.h>first and widgets[3].text==text)
widgets[2].scripts.OnClick()
assert(widgets[3].selected and widgets[3].focus)
widgets[3].scripts.OnEscapePressed(widgets[3])
assert(not widgets[3].focus)
local function rect(l,b,rr,t)
    return {left=l,bottom=b,right=rr,top=t,screenWidth=7680,screenHeight=1440,isSpanned=true}
end
addon.MainhandGeometry.GetCurrentRect=function() return rect(2560,0,5120,1440) end
for _,x in ipairs({0,5120,2500,7680}) do
    api.GetWorkspaceRects=function() return {rect(x,0,x+2560,1440)} end
    local report,warnings=run()
    assert(warnings==((x==0 or x==5120) and 0 or 1),report)
end
addon.MainhandGeometry.GetCurrentRect=function()
    local area=rect(0,0,7680,1440)
    area.isSpanned=false
    return area,{topologyStatus="MISMATCH",physicalWidth=2405,physicalHeight=1353}
end
api.GetWorkspaceRects=function() return {} end
local summary,n=run()
assert(n==1 and summary:find("Companion MISMATCH") and summary:find("2405x1353"))
for i=1,300 do
    local id="Addon"..i
    api.RegisterAddonData(id,{})
    client.loaded[id]=true
    api.CallBridgeFeature(id,"privateThing",function() error("private") end)
end
local many, issues=s.Run()
assert(issues>=300 and #many<1900 and many:find("(+",1,true) and not many:find("private"))
r.Inspect=function() error("private runtime") end
widgets[1].scripts.OnClick()
assert(widgets[2].hidden and widgets[3].hidden,"no stale report after failure")
print("PASS: provider replacement, stale writes, support privacy, copy, display and failure paths")
