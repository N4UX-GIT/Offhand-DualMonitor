local m={isSpanned=true,gameLeft=1000,gameRight=2000,gameBottom=0,gameTop=800,
    workspaceRegions={{id="left",x=0,y=0,width=1000,height=800}},primaryWorkspaceRegion="left"}
local a={db={enabled=true},Viewport={GetMetrics=function()return m end}}
UIParent={GetWidth=function()return 2000 end,GetHeight=function()return 800 end}
local function noop() end
CreateFrame=function()return {SetFrameStrata=noop,SetFrameLevel=noop,SetAllPoints=noop,
    SetPoint=noop,ClearAllPoints=noop} end
assert(loadfile("Core/MainhandGeometry.lua"))("Offhand",a)
assert(loadfile("Core/Bridges.lua"))("Offhand",a)
local api,calls,mainCalls=a.API,{},0
api.RegisterGeometryCallback("game",function()mainCalls=mainCalls+1 end)
api.RegisterWorkspaceGeometryCallback("work",function(rects,reason,revision)
    calls[#calls+1]={rects=rects,reason=reason,revision=revision}
    if rects[1] then rects[1].width=-1 end
end)
local failures=0
api.RegisterWorkspaceGeometryCallback("bad",function()failures=failures+1;error("test")end)
assert(a.Mainhand:Update("login"))
assert(#calls==1 and mainCalls==1 and api.GetWorkspaceRects()[1].width==1000)
m.workspaceRegions[1].width=400
m.workspaceRegions[2]={id="right",x=400,y=0,width=600,height=800}
a.Mainhand:Update("split")
a.Mainhand:Update("settled")
assert(#calls==2 and calls[2].revision==2 and calls[2].reason=="split" and mainCalls==1 and failures==1)
m.primaryWorkspaceRegion="right"
a.Mainhand:Update("primary")
assert(#calls==3 and calls[3].rects[2].isPrimary)
local pending
InCombatLockdown=function()return true end
a.RunOrQueueCombat=function(_,fn)pending=fn end
m.workspaceRegions={m.workspaceRegions[2],m.workspaceRegions[1]}
a.Mainhand:Update("reorder")
assert(#calls==3 and pending)
InCombatLockdown=function()return false end
pending()
assert(#calls==4 and calls[4].rects[1].id=="right" and calls[4].reason=="combat-ended")
a.db.enabled=false
a.Mainhand:Update("disable")
assert(#calls==5 and #calls[5].rects==0 and mainCalls==2)
api.UnregisterWorkspaceGeometryCallback("work")
a.db.enabled=true
m.workspaceRegions=nil
m.workspaceLeft,m.workspaceRight,m.workspaceBottom,m.workspaceTop=0,1000,0,800
a.Mainhand:Update("manual")
assert(api.GetWorkspaceRects()[1].isPrimary and #calls==5 and api.GetWorkspaceGeometryRevision()==6)
local widths={}
api.RegisterWorkspaceGeometryCallback("nested",function(rects) widths[#widths+1]=rects[1].width end)
api.RegisterGeometryCallback("change-layout",function()
    -- GetMetrics may produce a new table for each pass. The outer pass must
    -- never publish its older table after this newer layout completes.
    m={isSpanned=true,gameLeft=900,gameRight=2000,gameBottom=0,gameTop=800,
        workspaceLeft=0,workspaceRight=600,workspaceBottom=0,workspaceTop=800}
    a.Mainhand:Update("nested")
    return false
end)
m.gameLeft=900
m.workspaceRight=500
a.Mainhand:Update("outer")
assert(#widths==1 and widths[1]==600 and api.GetWorkspaceRects()[1].width==600)
print("PASS: independent workspace callback, primary, order, combat, disabled state and isolated snapshots")
