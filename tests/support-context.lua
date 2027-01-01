-- Exercise the production report against a tall span and a loaded alias.
local C=dofile("tests/support/bridge-client.lua")
C.Reset({width=3840,height=4320,rect={0,0,3840,2160},loaded={Titan=true,Alias=true}})
local A=C.LoadOffhand()
A.db={enabled=true,persistentWorkspacePanels=true}
local m={isSpanned=true,gamePixelLeft=0,gamePixelWidth=3840,physicalWidth=3840,physicalHeight=4320,
    controllerAimActive=true,workspaceRegions={{x=0,y=2160,width=1920,height=2160}}}
local get=A.MainhandGeometry.GetCurrentRect
A.MainhandGeometry.GetCurrentRect=function() return get(),m end
A.Viewport={GetMetrics=function() return m end,
    GetSetupDisplaySizes=function() return 1,1,{{width=1080,height=1920}},3 end}
A.API.IsGamepadUIEnabled=function() return false end
local function frame(name,x,y,w,h)
    local f=C.Frame(name,UIParent)
    f.x,f.y=x,y
    function f:IsVisible() return not self.hidden end
    function f:GetRect() return self.x,self.y,w,h end
    return f
end
local name="Titan_Bar__Display_Short02"
local short=frame(name,1050,643,308,32)
TitanBarData={[name]={frame_name=name,user_move=true}}
TitanBarDataVars={[name]={show=true,off_x=1050}}
Titan_G={vars={PanelGet=function() return 1 end}}
C.Load("Bridges/Titan/Bridge.lua")
local unit=frame("PrivateName",500,100,200,60)
local probes=0
A.API.RegisterBridge("Demo",{contract=1,addons={"Alias"},CollectSupport=function(_,s)
    probes=probes+1
    s:Frame("player",unit)
    s:Value("scale","private @everyone")
    s:Frame("PrivateName",unit)
end})
A.API.RegisterBridge("Missing",{contract=1,CollectSupport=function() error("private") end})
A.API.RegisterBridge("StateOnly",{contract=1,addons={"Alias"},CollectSupport=function(_,s)
    s:Value("held",true)
end})
C.Load("Locales/enUS.lua")
C.Load("Core/SupportChecks.lua")
C.Load("UI/SupportDiagnostics.lua")
local S=A.SupportDiagnostics
local function report(detail)
    local out,n=S.Run(detail)
    assert(#out<1900 and not out:lower():find("private") and not out:find("@"),out)
    return out,n
end
local text,n=report()
assert(n==0 and text:find("Titan short2 Mainhand 1050,643") and text:find("restores=0"),text)
assert(text:find("Client displays 3") and text:find("Align aim on") and text:find("regions 25%%"),text)
assert(text:find("Demo visible=1") and not text:find("Missing"),text)
assert(text:find("StateOnly held=yes") and not text:find("StateOnly visible"),text)
assert(report(true):find("Demo player Mainhand"),text)
-- The unused upper right area is inside the client but on neither display.
short.x,short.y=2400,3000
text,n=report()
assert(n==1 and text:find("Check Titan short2 outside displays"),text)
short.x,short.y=400,2150
text,n=report()
assert(n==1 and text:find("crosses seam"),text)
short.x,short.y=500,2400
text,n=report()
assert(n==0 and text:find("Earlier Titan short2") and text:find("workspace1"),text)
assert(TitanBarDataVars[name].off_x==1050 and short.x==500)
C.loaded.Alias=false
text,n=report()
assert(not text:find("Demo visible"),text)
C.loaded.Missing=true
text,n=report()
assert(n==1 and text:find("Missing check unavailable") and text:find("Titan short2"),text)
C.loaded.Missing=false
C.loaded.Alias=true
unit.IsForbidden=function() return true end
unit.GetRect=function() error("private") end
assert(report(true):find("player restricted"))
local before=probes
C.combat=true
assert(report():find("deferred in combat") and probes==before)
C.combat=false
local ticks,done={},0
C_Timer.After=function(_,fn) ticks[#ticks+1]=fn end
assert(A.SupportChecks.Start(function() done=done+1 end))
assert(not A.SupportChecks.Start() and #ticks==1)
short.x=820
for i=1,40 do assert(#ticks==1); table.remove(ticks,1)() end
assert(done==1 and #ticks==0 and not A.SupportChecks.Running() and report(true):find("short2 moved"))
A.API.CallBridgeFeature("Demo","secret",function() error("private") end)
A.API.CallBridgeFeature("Demo","secret",function() end)
assert(report(true):find("Demo operation recovered"))
local printed={}
A.Print=function(_,fmt,...) printed[#printed+1]=select("#",...)>0 and string.format(fmt,...) or fmt end
S.Print("")
assert(table.remove(printed)==A.L.DIAG_MORE and table.concat(printed,"\n")==report())
print("PASS: support reports, provider isolation, real Titan probe, gap, seam, movement and bounded capture")
