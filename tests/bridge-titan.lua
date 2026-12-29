-- Titan 9.3.7 short bars on stacked 4K monitors with a half-width upper workspace.
local C = dofile("tests/support/bridge-client.lua")
local path = "Bridges/Titan/Bridge.lua"
local name = "Titan_Bar__Display_Short02"
local function check(label, options)
    local o = options or {}
    C.Reset({loaded={Titan=true},width=1920,height=2160,rect={0,0,3840,2160}})
    local addon = C.LoadOffhand()
    addon.db = {enabled=true}
    addon.Viewport = {GetMetrics=function() return {isSpanned=true,
        workspaceRegions={{x=0,y=2160,width=1920,height=2160}}} end}
    UIParent.right, UIParent.top = 1920, 2160
    local f = C.Frame(name, UIParent)
    local x,y,w = o.x or 3100,o.y or 650,310
    local v = {off_x=x,off_y=y,off_w=w,show=true,tscale=1}
    TitanBarData = {[name]={frame_name=name,user_move=not o.full}}
    TitanBarDataVars = {[name]=v}
    local writes=0
    Titan_G={vars={SetStrata=function() end, SetBarPos=function(frame,reset,a,b,c)
        writes=writes+1
        if o.fail and writes>1 then error("provider failure") end
        v.off_x,v.off_y,v.off_w=a,b,c
    end}}
    C.Load(path)
    addon.Bridges:RefreshScale()
    addon.Bridges:BeginSession()
    Titan_G.vars.SetStrata()
    local a,b = math.min(x,1920-w),math.min(y,2160-24)
    f:SetSize(w,24)
    f:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",a,b)
    Titan_G.vars.SetBarPos(f,false,a,b,w)
    if not o.small then
        UIParent:SetSize(3840,4320)
        UIParent.right,UIParent.top=3840,4320
    end
    if o.move then
        a,b=400,450
        f:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",a,b)
        Titan_G.vars.SetBarPos(f,false,a,b,w)
    end
    if o.hidden then f:Hide() end
    if o.drag then f.isMoving=true end
    if o.replaced then _G[name]=C.Frame(name, UIParent) end
    if o.otherAnchor then f:SetPoint("TOPLEFT",UIParent,"TOPLEFT",20,-20) end
    if o.profile then TitanBarDataVars[name]={} end
    if o.resize then v.off_w=299 end
    if o.combat then C.combat=true end
    if o.unspan then C.spanned=false end
    if o.reject then f.SetPoint=function() end end
    C.RunTimers()
    local _,_,_,fx,fy=f:GetPoint()
    local wantX,wantY=o.skip and a or x,o.skip and b or y
    assert(fx==wantX and fy==wantY and v.off_x==wantX and v.off_y==wantY,label.." "..tostring(fx).."/"..v.off_x)
    assert(v.off_w==(o.resize and 299 or w),label.." changed width")
    local expectedWrites = (o.move or o.fail or not o.skip) and 2 or 1
    assert(writes==expectedWrites,label.." unexpected save")
    addon.Bridges:BeginSession()
    C.RunTimers()
    assert(writes==expectedWrites, "zone entry must not replay the initial profile")
end
check("main")
check("workspace",{x=500,y=3100})
check("gap",{x=3150,y=3200,skip=true})
check("left",{x=300,skip=true})
for _,key in ipairs({"move","profile","resize","combat","unspan","small","reject","fail","full","hidden","drag","replaced","otherAnchor"}) do
    check(key,{[key]=true,skip=true})
end
print("PASS: Titan short-bar startup, saved positions, provider failures and ownership")

local function normal(suffix, edge, y, startup)
    C.Reset({loaded={Titan=true},width=7680,height=4320,rect={3840,0,7680,2160}})
    local addon = C.LoadOffhand()
    local id, hover = "Titan_Bar__Display_"..suffix, "Titan_Bar__Hider_"..suffix
    local f, h = C.Frame(id, UIParent), C.Frame(hover, UIParent)
    f:SetScale(.8)
    local a, b = edge.."LEFT", edge.."RIGHT"
    local d = {frame_name=id,user_move=false,hider=hover,hide_y=edge=="TOP" and 72 or -72,
        show={pt="TOPLEFT",rel_fr="UIParent",rel_pt=a},
        bott={pt="BOTTOMRIGHT",rel_fr="UIParent",rel_pt=b}}
    local v = {show=true,off_x=0,off_y=y,auto_hide=true}
    TitanBarData, TitanBarDataVars = {[id]=d}, {[id]=v}
    local function draw(offset)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT",UIParent,a,0,offset)
        f:SetPoint("BOTTOMRIGHT",UIParent,b,0,offset-24)
    end
    local bars={HEIGHT=24,Show=function() draw(y); h:Hide() end,
        Hide=function()
            draw(d.hide_y)
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT",UIParent,a,0,y)
            h:Show()
        end}
    Titan_G={bars=bars}
    bars.Show(id)
    C.Load(path)
    addon.Bridges:RefreshScale()
    local function expect(frame, i, x, dy)
        local _, parent, rel, px, py=frame:GetPoint(i)
        assert(parent==UIParent and rel==(_=='TOPLEFT' and a or b) and math.abs(px-x)<.01 and math.abs(py-dy)<.01,
            suffix.." "..frame:GetName().." "..tostring(px)..","..tostring(py).." expected "..x..","..dy)
    end
    if startup then
        UIParent:SetSize(3840,4320)
        C.rect={0,0,3840,2160}
        addon.Bridges:BeginSession()
        bars.Show(id)
        f.IsMouseOver=function() return startup=="hover" end
        if startup=="manual" then f:SetPoint("TOPLEFT",UIParent,a,123,56) end
        if startup=="pinned" then v.auto_hide=false end
        if startup=="combat" then C.combat=true end
        if startup=="external" then C.loaded.TitanOffhand=true end
        C.RunTimers()
        assert(h:IsShown()==(startup=="stale"),suffix.." startup "..startup)
        if startup=="stale" then
            local base=edge=="TOP" and -2160 or 0
            expect(h,1,0,base+y*.8)
            expect(h,2,0,base+(y-24)*.8)
            bars.Show(id)
            addon.Bridges:BeginSession()
            C.RunTimers()
            assert(not h:IsShown(),"startup repair repeated")
        end
        return
    end
    local dy=edge=="TOP" and -2160 or 0
    expect(f,1,4800,y+dy/.8)
    expect(f,2,0,y-24+dy/.8)
    bars.Hide(id)
    expect(f,1,0,d.hide_y)
    expect(h,1,3840,dy+y*.8)
    expect(h,2,0,dy+(y-24)*.8)
    C.rect={0,2160,3840,4320}
    C.Geometry()
    dy=edge=="TOP" and 0 or 2160
    expect(h,2,-3840,dy+(y-24)*.8)
    expect(f,2,0,d.hide_y-24)
    C.spanned=false
    C.Geometry()
    assert(h:GetNumPoints()==1)
    expect(h,1,0,y)
    C.spanned=true
    C.combat=true
    bars.Show(id)
    expect(f,2,0,y-24)
    C.combat=false
    addon.Bridges:Refresh("tick")
    expect(f,2,-4800,y-24+dy/.8)
    bars.Show(id)
    expect(f,2,-4800,y-24+dy/.8)
    C.spanned=false
    C.Geometry()
    expect(f,2,0,y-24)
    C.spanned=true
    f:SetPoint("TOPLEFT",UIParent,a,123,56)
    C.Geometry()
    expect(f,2,123,56)
    bars.Hide(id)
    h:SetPoint("TOPLEFT",UIParent,a,222,44)
    C.Geometry()
    expect(h,2,222,44)
    C.loaded.TitanOffhand=true
    bars.Show(id)
    expect(f,2,0,y-24)
    assert(d.show.rel_fr=="UIParent" and d.bott.rel_fr=="UIParent" and v.off_y==y)
end
for _,mode in ipairs({"stale","hover","manual","pinned","combat","external"}) do
    normal("Bar","TOP",0,mode)
    normal("Bar2","TOP",-24,mode)
end
normal("Bar","TOP",0)
normal("Bar2","TOP",-24)
normal("AuxBar","BOTTOM",24)
normal("AuxBar2","BOTTOM",48)
print("PASS: Titan normal bars, auto-hide, scale, geometry, combat retry and independent ownership")
