-- Replay the two provider resets and its SaveFramePositions representation.
local C = dofile("tests/support/bridge-client.lua")
C.Reset({loaded={RXPGuides=true},width=3840,height=4320,rect={0,0,3840,2160}})
local addon=C.LoadOffhand()
addon.db={enabled=true}
local f=C.Frame("RXPG_ARROW",UIParent)
local settings={profile={framePositions={}}}
RXP={arrowFrame=f,enabledFrames={arrowFrame=f},settings=settings}
function settings:SaveFramePositions()
    local points={}
    for i=1,f:GetNumPoints() do
        local a,_,b,x,y=f:GetPoint(i)
        points[i]={a,"UIParent",b,x,y}
    end
    self.profile.framePositions.arrowFrame=points
end
function RXP.ResetArrowPosition(legacy)
    f:ClearAllPoints()
    if legacy then f:SetPoint("CENTER",0,200) else f:SetPoint("TOP") end
end
local function point(a,x,y)
    local p,r,q,u,v=f:GetPoint()
    assert(p==a and r==UIParent and q==a and x==u and y==v,C.Point(f))
end
local function saved(a,x,y)
    settings:SaveFramePositions()
    local s=settings.profile.framePositions.arrowFrame[1]
    assert(s[1]==a and s[3]==a and s[4]==x and s[5]==y,"temporary correction leaked into profile")
end
RXP.ResetArrowPosition()
C.Load("Bridges/RestedXP/Bridge.lua")
C.Tick()
point("TOP",0,-2160)
saved("TOP",0,0)
RXP.ResetArrowPosition(true)
point("CENTER",0,-880)
saved("CENTER",0,200)
C.rect={1920,0,3840,2160}
C.Geometry()
point("CENTER",960,-880)
f:SetPoint("CENTER",UIParent,"CENTER",11,45)
C.Tick()
point("CENTER",11,45)
saved("CENTER",11,45)
RXP.ResetArrowPosition()
point("TOP",960,-2160)
local old=settings.profile
settings.profile={framePositions={arrowFrame={{"TOP","UIParent","TOP",960,-2160}}}}
C.Tick()
assert(settings.profile.framePositions.arrowFrame[1][4]==960,"rewrote a matching profile outside a save")
settings.profile=old
C.spanned=false
C.Geometry()
point("TOP",0,0)
C.spanned=true
C.rect={0,0,1920,2160}
f:SetScale(.5)
C.Geometry()
point("TOP",-1920,-4320)
saved("TOP",0,0)
f:SetPoint("TOP",UIParent,"TOP",320,-101)
C.Geometry()
point("TOP",320,-101)
saved("TOP",320,-101)
-- Even a matching first point does not give Offhand a multi-anchor frame.
f:ClearAllPoints()
f:SetPoint("TOP",UIParent,"TOP",0,0)
f:SetPoint("BOTTOM",UIParent,"BOTTOM",0,50)
C.Geometry()
assert(f:GetNumPoints()==2)
point("TOP",0,0)
saved("TOP",0,0)
assert(settings.profile.framePositions.arrowFrame[2][5]==50)
-- An unregistered or non-persistent frame must not acquire a fitted offset.
RXP.enabledFrames.arrowFrame=nil
RXP.ResetArrowPosition()
C.Tick()
point("TOP",0,0)
RXP.enabledFrames.arrowFrame=f
f.savePosition=false
C.Geometry()
point("TOP",0,0)
f.savePosition=true
C.Tick()
point("TOP",-1920,-4320)
RXP.arrowFrame=nil
RXP.ResetArrowPosition()
C.Tick()
point("TOP",0,0)
assert(not next(C.Errors()))
print("PASS: RestedXP current and legacy resets, save, scale, custom placement, unspan and ownership")
