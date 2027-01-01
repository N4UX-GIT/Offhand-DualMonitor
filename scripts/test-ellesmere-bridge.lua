-- Lua 5.1, from the checkout root
-- lua scripts/test-ellesmere-bridge.lua <EllesmereUI folder> [layout-id]
-- Production bridge, vendor snapshots and real vendor cascade calculations.
-- Covers bar and unit root positions, not rendering, combat or persistence.
local loadSuite = dofile("tests/support/ellesmere-layouts.lua").Load
local suite = loadSuite(arg[1])
local versions={}
for _,folder in ipairs({"EllesmereUI","EllesmereUIActionBars","EllesmereUIUnitFrames"}) do
    local toc=assert(io.open(arg[1].."/../"..folder.."/"..folder..".toc","r"))
    versions[folder]=toc:read("*a"):match("## Version:%s*([^%s]+)")
    toc:close()
    -- Use the real metadata. The production bridge owns the review policy.
    assert(versions[folder] and versions[folder]~="",folder.." missing version")
    assert(versions[folder]==versions.EllesmereUI,folder.." does not match the EllesmereUI version")
end
print("Replaying EllesmereUI "..versions.EllesmereUI)
local rect,scale
UIParent={pw=1920,ph=1080,GetEffectiveScale=function() return scale end,
    GetWidth=function() return rect.screenWidth end, GetHeight=function() return rect.screenHeight end,
    GetSize=function() return rect.screenWidth,rect.screenHeight end}
local vendor = dofile("tests/support/ellesmere-positions.lua")(arg[1],suite)
EllesmereUI = suite.eui
InCombatLockdown = function() return false end
C_AddOns = {GetAddOnMetadata=function(folder,field) if field=="Version" then return versions[folder] end end}
Enum={}
local addon={isForever=true, db={enabled=true}}
assert(loadfile("Locales/enUS.lua"))("Offhand",addon)
local bridges = dofile("tests/support/core-bridges.lua").Load(addon, {
    "Bridges/Shared/HUDGeometry.lua", "Bridges/EllesmereUI/Layout.lua", "Bridges/EllesmereUI/Windows.lua",
})
addon.API.GetMainhandRect = function() return rect end
local origin = addon.API.GetBridgeNamespace("HUD").PointOrigin
local frame={}
frame.__index=frame
function frame:IsForbidden() return false end
function frame:IsProtected() return self.kind~=nil end
function frame:IsVisible() return true end
function frame:GetScale() return 1 end
function frame:GetEffectiveScale() return scale end
function frame:GetName() return self.name end
function frame:GetParent() return self.parent or UIParent end
function frame:GetNumPoints() return #self.points end
function frame:GetPoint(i) return unpack(self.points[i or 1] or {}) end
function frame:ClearAllPoints() self.points={} end
function frame:SetPoint(p,parent,q,x,y)
    assert(parent==UIParent)
    local i=#self.points+1
    for j,pt in ipairs(self.points) do if pt[1]==p then i=j end end
    self.points[i]={p,parent,q,x,y}
end
function frame:GetRect()
    local w,h=UIParent:GetSize()
    local p,_,q,x,y=self:GetPoint()
    if not p then return end
    if self.edge then
        local _,_,_,x2,y2=self:GetPoint(2)
        if self.key=="SCREEN_BOTTOM" then return x,y-1,w+x2-x,1 end
        return w+x,y2,1,h+y-y2
    end
    local tx,ty=origin(q,0,0,w,h)
    local dx,dy=origin(p,0,0,self.w,self.h)
    return tx+x-dx,ty+y-dy,self.w,self.h
end
function frame:GetLeft() local l=self:GetRect(); return l end
function frame:GetBottom() local _,b=self:GetRect(); return b end
function frame:GetRight() local l,_,w=self:GetRect(); return l+w end
function frame:GetTop() local _,b,_,h=self:GetRect(); return b+h end
function frame:GetWidth() return self.w end
function frame:GetHeight() return self.h end
function frame:GetCenter() local l,b,w,h=self:GetRect(); return l+w/2,b+h/2 end
EllesmereUIUnitFrames_Hider=setmetatable({},frame)

local keys={"MainBar","Bar2","Bar3","Bar4","Bar5","StanceBar","PetBar","player","target","focus","pet","targettarget"}
local names={player="Player",target="Target",focus="Focus",pet="Pet",targettarget="TargetTarget"}
local function init(v)
    EllesmereUIDB=v.db
    vendor:activate(v)
    local frames={}
    for _,key in ipairs({"SCREEN_BOTTOM","SCREEN_RIGHT"}) do
        local f=setmetatable({key=key,edge=true,points={}},frame)
        if key=="SCREEN_BOTTOM" then
            f:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",0,0)
            f:SetPoint("TOPRIGHT",UIParent,"BOTTOMRIGHT",0,0)
        else
            f:SetPoint("TOPLEFT",UIParent,"TOPRIGHT",0,0)
            f:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMRIGHT",0,0)
        end
        vendor:register(f)
    end
    for _,key in ipairs(keys) do
        local name=names[key] and "EllesmereUIUnitFrames_"..names[key] or "EABBar_"..key
        _G[name]=nil
        if v.positions[key] then
            local r=v.plan.el[key].rect
            local f=setmetatable({name=name,key=key,points={},w=r.r-r.l,h=r.t-r.b,
                kind=names[key] and "unit" or "bar"},frame)
            if names[key] then f.parent=EllesmereUIUnitFrames_Hider end
            if key=="player" then
                f._visWrap=setmetatable({parent=f.parent},frame)
                f.parent=f._visWrap
            end
            frames[key],_G[name]=f,f
            vendor:register(f,v.positions[key],f.kind)
        end
    end
    return frames
end

local function tick()
    bridges:Refresh("tick")
    assert(not bridges.errors.EllesmereUI,bridges.errors.EllesmereUI)
    vendor:flush()
end
local function unlock(frames)
    vendor:unlock(true)
    -- Simulate visible detached movers. The vendor's linked elements
    -- follow its own cascade, the bridge must sync independent movers.
    local movers={}
    for key,f in pairs(frames) do
        if not EllesmereUI.IsUnlockAnchored(key) then
            movers[#movers+1]={_barKey=key, IsVisible=frame.IsVisible, Sync=function(m)
                m.left,m.bottom=f:GetRect()
            end}
        end
    end
    if #movers==0 then movers[1]={_barKey="MainBar",IsVisible=frame.IsVisible,Sync=function() end} end
    EllesmereUnlockMode={IsVisible=frame.IsVisible,GetChildren=function() return unpack(movers) end}
    vendor:restore(frames)
    for _,m in ipairs(movers) do m:Sync() end
    return movers
end
local function screen(r,s,pixel)
    rect,scale=r,s
    UIParent.pw,UIParent.ph=math.floor(rect.screenWidth/pixel+.5),math.floor(rect.screenHeight/pixel+.5)
end
local clamped, paddedFocus, protected = 0,0,0
local function run(id,look,span,es,pixel,guards)
    local w,h=span.width,span.height
    local v=suite:Apply(id,w,h,look,{scale=768/h})
    local single={left=0,bottom=0,width=w,height=h,right=w,top=h,screenWidth=w,screenHeight=h,isSpanned=false}
    screen(single,768/h,pixel)
    local frames=init(v)
    vendor:restore(frames)
    local snapshot=suite.Copy(v.db)
    local expected={}
    for k,f in pairs(frames) do expected[k]={f:GetRect()} end
    local overflow=not v.plan.fits
    if overflow then
        local left=v.plan.el.PetBar.rect.l
        assert(id=="healer" and look=="forever" and (math.abs(left+29)<.01 or math.abs(left+3)<.01))
        assert(math.abs(expected.PetBar[1]-left)<1)
        clamped=clamped+1
    end
    local issue
    local function check(stage)
        tick()
        for _,k in ipairs(keys) do
            local f=frames[k]
            if f then
                local x,y=f:GetRect()
                local l,b=expected[k][1]+rect.left,expected[k][2]+rect.bottom
                -- The narrow stock Healer Hub extends the pet bar past
                -- the left edge. Keep the original single display position.
                if overflow and k=="PetBar" and rect.isSpanned then
                    l=rect.left
                    assert(math.abs(x-l)<.01,"Healer Hub pet bar still crosses Mainhand")
                end
                -- At 3:2 and 80%, the visible 191-unit focus fits but
                -- its padded 232-unit root extends beyond Mainhand.
                if rect.isSpanned and k=="focus" and l+f.w>rect.right+1.1 then
                    assert(id=="healer" and look=="forever" and math.abs(w-1440)<.01 and f.w==232)
                    assert(v.plan.el.focus.rect.r<=w)
                    if stage=="span" then paddedFocus=paddedFocus+1 end
                    l=rect.right-f.w
                    assert(math.abs(x-l)<.01,"padded focus not flush with Mainhand")
                end
                if not issue and (math.abs(x-l)>1.1 or math.abs(y-b)>1.1) then
                    issue=("%s %s expected %.1f %.1f got %.1f %.1f"):format(stage,k,l,b,x,y)
                end
            end
        end
    end
    check("single")
    screen(span,es,pixel)
    vendor:restore(frames)
    check("span")
    check("second tick")
    local movers=unlock(frames)
    check("unlock")
    for _,m in ipairs(movers) do
        local f=frames[m._barKey]
        if m.left then
            assert(math.abs(m.left-f:GetLeft())<.01 and math.abs(m.bottom-f:GetBottom())<.01,
                "detached mover not synced for "..m._barKey)
        end
    end
    vendor:unlock(false)
    EllesmereUnlockMode=nil
    check("after unlock")
    screen(single,768/h,pixel)
    vendor:restore(frames)
    check("restored")
    assert(suite.Same(v.db,snapshot),"saved profile changed")
    if guards then
        screen(span,es,pixel)
        local main=v.positions.MainBar
        local function untouched(frame)
            vendor:restore(frames)
            local l,b=frame:GetRect()
            tick()
            assert(frame:GetLeft()==l and frame:GetBottom()==b,"custom placement overwritten")
            protected=protected+1
        end
        -- Per-spec positions can belong to a different layout altogether.
        v.db.activeProfile="Edited"
        v.db.profiles.Default=suite.Copy(v.profile)
        v.db.profiles.Edited=v.profile
        v.profile.specOverrides={example=true}
        frames=init(v)
        untouched(frames.MainBar)
        untouched(frames.player)
        v.profile.specOverrides=nil
        if id=="foreverclassic" then
            v.db.unlockAnchors.Bar2.offsetX=61
        else
            main.x=57
        end
        untouched(frames.MainBar)
        assert(suite.Same(v.db.profiles.Default,snapshot.profiles.Default),"other profile changed")
        screen(single,768/h,pixel)
        vendor:restore(frames)
        tick()
    end
    return issue
end
local passed,total,guarded=0,0,false
local failures={}
suite:EachSpan(function(span,es,label,side,pixel)
    for _,look in ipairs({"forever","eui"}) do
        for _,id in ipairs(suite.ids) do
            if not arg[2] or id==arg[2] then
                local issue=run(id,look,span,es,pixel,side=="RIGHT" and not guarded)
                total=total+1
                if not issue then passed=passed+1 else
                    local key=id.." "..look.." "..side
                    if not failures[key] then print(label,id,look,issue) end
                    failures[key]=true
                end
            end
        end
    end
    if side=="RIGHT" then guarded=true end
end)
print(("EllesmereUI single, span, repeat, Unlock, restore, saved profile intact: %d/%d"):format(passed,total))
print(("Healer Hub stock pet bar clamped at Mainhand left: %d, custom/override checks: %d"):format(clamped,protected))
local healer=not arg[2] or arg[2]=="healer"
assert(clamped==(healer and 140 or 0))
assert(paddedFocus==(healer and 12 or 0))
assert(protected==(arg[2] and 6 or 30))
assert(total>0 and passed==total)

-- Finish on the entire span. Derive the independent reference by running
-- the real wizard again on a fresh, single-display profile. Offhand must
-- retain the first profile's saves and recover the second profile's geometry.
local function direct(id,look,right,retained)
    local width,height,pixel=2560/1.2,1200,1/1.2
    local left=right and width or 0
    local span={isSpanned=true,screenWidth=2*width,screenHeight=height,width=width,height=height,
        left=left,bottom=0,right=left+width,top=height}
    local single={isSpanned=false,screenWidth=width,screenHeight=height,width=width,height=height,
        left=0,bottom=0,right=width,top=height}
    local maximized=suite.Copy(single)
    maximized.width=2530*height/1353
    maximized.right,maximized.screenWidth=maximized.width,maximized.width
    local function build(w)
        if not retained then return suite:Apply(id,w,height,look) end
        -- 5120x1440 session #50, 64% scale. The wizard saw the retained
        -- tracker and used the live module's zero-spacing group defaults.
        local raid={frameWidth=125,frameHeight=60,cellSpacing=0,groupSpacing=0}
        local cdm={{key="cooldowns",iconSize=49.6674,spacing=0},
            {key="utility",iconSize=30.15521,spacing=0},{key="buffs",iconSize=39.9113}}
        local db={activeProfile="Default",profiles={Default={addons={EllesmereUIRaidFrames=raid,
            EllesmereUICooldownManager={cdmBars={bars=cdm}}}}}}
        suite.env.ObjectiveTrackerFrame={GetRect=function() return w-341.667,87.833,277,768 end,
            GetEffectiveScale=function() return .64 end}
        local sample=suite:Apply(id,w,height,look,{db=db})
        suite.env.ObjectiveTrackerFrame=nil
        if id=="lowprofile" then
            -- Session #51 reused the previous Forever Classic meter.
            local m=sample.positions.EDM_Win1
            m.x,m.y=821,-427
            sample.profile.addons.EllesmereUIDamageMeters.dm.windows[1].position=m
        end
        return sample
    end
    local baseline=build(width)
    local larger=build(maximized.width)
    local v=build(2*width)
    if retained then
        assert(v.positions.boss.x==1672 and v.positions.boss.y==223)
        if id=="wide" then
            assert(v.positions.RF_RaidFrames.x==-1863 and v.positions.RF_PartyFrames.y==-30 and v.positions.EDM_Win1.x==1934)
        elseif id=="lowprofile" then
            assert(v.positions.RF_RaidFrames.x==-1801 and v.positions.target.x==407 and v.positions.focus.x==622)
        elseif id=="healer" then
            assert(v.positions.EDM_Win1.x==-1926 and v.positions.focus.x==624 and v.positions.targettarget.x==470)
        end
    end
    local frames=init(v)
    local function extra(key,name,kind)
        local r=v.plan.el[key].rect
        local h=key=="boss" and suite.sets.EUI_UF.bossFrame[2] or r.t-r.b
        local f=setmetatable({key=key,name=name,kind=kind,w=r.r-r.l,h=h,points={}},frame)
        frames[key]=f
        if name then _G[name]=f end
        vendor:register(f,v.positions[key],kind)
    end
    extra("boss","EllesmereUIUnitFrames_Boss1","unit")
    extra("RF_RaidFrames","EllesmereUIRaidFrameContainer")
    extra("RF_PartyFrames")
    extra("EDM_Win1","EllesmereUIDMFrame1")
    local snapshot=suite.Copy(v.db)
    local function compare(r,ref,px)
        screen(r,.64,px or pixel)
        vendor:restore(frames)
        for _,key in ipairs({"RF_RaidFrames","EDM_Win1"}) do
            local f=frames[key]
            local l,b=f:GetRect()
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",l,b+f.h)
        end
        tick()
        tick()
        for key,f in pairs(frames) do
            if f.kind~="bar" then
                local x,y=f:GetCenter()
                local p=ref.positions[key]
                local expected=p.x
                if key=="boss" and look=="forever" then
                    -- Wizard Boss() places the 191-wide visible art. The
                    -- stock root is 232 wide, including its transparent rim.
                    assert(f.w==232 and f.h==100)
                    expected=math.min(expected,r.width/2-116)
                end
                local dx,dy=x-r.left-r.width/2-expected,y-height/2-p.y
                assert(math.abs(dx)<1.1 and math.abs(dy)<1.1,
                    ("%s %s %s %s drift %g %g"):format(id,look,key,r.isSpanned and "span" or "single",dx,dy))
            end
        end
        assert(suite.Same(snapshot,v.db),"recovery changed the provider profile")
    end
    compare(span,baseline)
    compare(single,baseline)
    compare(maximized,larger,height/1353)
    -- A subsequent drag is not the absolute reapply caused by a resize.
    local raid=frames.RF_RaidFrames
    local p,parent,q,x,y=raid:GetPoint()
    raid:SetPoint(p,parent,q,x+120,y-25)
    local l,b=raid:GetRect()
    tick()
    tick()
    assert(raid:GetLeft()==l and raid:GetBottom()==b,"raid frame drag overwritten")
    if id=="wide" then
        v.positions.player.x=v.positions.player.x+65
        vendor:restore(frames)
        local x=frames.player:GetLeft()
        tick()
        assert(math.abs(x-frames.player:GetLeft())<.01,"Wide Angle overrode a saved player move")
    end
end
local count=0
for _,id in ipairs(suite.ids) do
    if id~="foreverclassic" and (not arg[2] or id==arg[2]) then
        for _,look in ipairs({"forever","eui"}) do
            direct(id,look,true)
            direct(id,look,false)
            count=count+2
        end
    end
end
if count>0 then print(("EllesmereUI span-created layout and single-screen recovery: %d"):format(count)) end
for _,id in ipairs({"wide","classic","healer","lowprofile"}) do
    if not arg[2] or arg[2]==id then
        direct(id,"forever",true,true)
        direct(id,"forever",false,true)
        print("PASS: "..id.." with retained tracker and live raid spacing, both sides")
    end
end
