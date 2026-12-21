-- Offline comparison. Pinning and staging are in scripts/test-beta54-upgrade.py.
-- Run the 10.2.2 deferred roster branch. Unit painting, secure headers and timers are doubles.
local release=arg[1]
local candidate=release=="candidate"
local hooks=0
function hooksecurefunc(t,k,callback)
    assert(k=="_ApplyTierOffset" and not t.hooked)
    local vendor=t[k]
    t.hooked=true
    hooks=hooks+1
    t[k]=function(...) vendor(...); callback(...) end
end
local function section(file,first,last)
    local rows={}
    local f=assert(io.open("../"..file..".lua","rb"))
    for i=1,last do
        local line=assert(f:read("*l"))
        if i>=first then rows[#rows+1]=line end
    end
    f:close()
    return table.concat(rows,"\n").."\n"
end
local definitions=section("EllesmereUIRaidFrames",1113,1124)
    ..section("EUI_RaidFrames_Reload",452,748)
    ..section("EUI_RaidFrames_Reload",894,940)
    .."return function()\n"..section("EUI_RaidFrames_Events",423,489).."end"
local rect,scale,combat
InCombatLockdown=function() return combat end
C_AddOns={GetAddOnMetadata=function(_,field) if field=="Version" then return "10.2.2" end end}
Enum={}
UIParent={GetEffectiveScale=function() return scale end,GetScale=function() return scale end,
    GetWidth=function() return rect.screenWidth end,GetHeight=function() return rect.screenHeight end}
local addon={isForever=true,db={enabled=true}}
for _,path in ipairs({"Locales/enUS","Core/AddonResilience","Core/Bridges","Bridges/Shared/HUDGeometry",
        "Bridges/EllesmereUI/Layout","Bridges/EllesmereUI/Windows"}) do
    assert(loadfile(path..".lua"))("Offhand",addon)
end
addon.API.GetMainhandRect=function() return rect end
local function tick()
    addon.Bridges:Refresh("tick")
    assert(not addon.Bridges.errors.EllesmereUI,addon.Bridges.errors.EllesmereUI)
end
local function trial(side,ui,x,order)
    scale,combat=ui,false
    local pixel=768/1440/scale
    local left=side=="right" and 2560*pixel or 0
    local width,height=2560*pixel,1440*pixel
    rect={isSpanned=side~="single",screenWidth=side=="single" and width or 2*width,screenHeight=height,
        left=left,right=left+width,top=height,bottom=0,width=width,height=height}
    local pos={point="LEFT",relPoint="LEFT",x=x,y=0}
    local profile={unlockPos=pos,frameWidth=125,frameHeight=60,raidSizeOverrides={[25]={offsetX=24}}}
    local n,rosterReads=16,0
    local function zero() return 0 end
    local ns={RF_CellSpacing=zero,RF_GroupSpacing=zero,RF_GroupRowSpacing=zero,
        _UpdatePartyVisibility=zero,PF_Flush=zero,_activeSizeW=125,_activeSizeH=60,
        _GetRaidSizeFrameDimensions=function() return 125,60 end,
        _GetEffectiveRaidSize=function() rosterReads=rosterReads+1; return n end}
    local frame={writes=0}
    function frame:GetName() return "EllesmereUIRaidFrameContainer" end
    function frame:GetNumPoints() return self.pt and 1 or 0 end
    function frame:GetPoint(i) if (i or 1)==1 and self.pt then return unpack(self.pt) end end
    function frame:GetParent() return UIParent end
    function frame:GetEffectiveScale() return scale end
    function frame:GetScale() return 1 end
    function frame:IsShown() return true end
    frame.IsVisible=frame.IsShown
    function frame:IsForbidden() return false end
    function frame:IsProtected() return false end
    function frame:ClearAllPoints() assert(not combat); self.pt=nil end
    function frame:SetPoint(p,parent,q,dx,dy)
        assert(not combat and p=="TOPLEFT" and q=="BOTTOMLEFT" and parent==UIParent)
        self.pt={p,parent,q,dx,dy}
        self.writes=self.writes+1
    end
    function frame:GetWidth() return self.w end
    function frame:GetHeight() return self.h end
    function frame:GetRect() return self.pt[4],self.pt[5]-self.h,self.w,self.h end
    EllesmereUIRaidFrameContainer=frame
    EllesmereUIDB={unlockAnchors={}}
    local active={addons={EllesmereUIRaidFrames=profile}}
    local pp={perfect=768/1440,IsNum=function(v) return type(v)=="number" end}
    setfenv(assert(loadstring(section("EllesmereUI_PixelPerfect",183,194))),{PP=pp,math=math})()
    EllesmereUI={PP=pp,IsUnlockAnchored=function() return false end,
        _ModuleNS={EllesmereUIRaidFrames=ns},GetActiveProfileData=function() return active end,
        _unlockRegisteredElements={RF_RaidFrames={getFrame=function() return frame end,
            loadPosition=function() return profile.unlockPos end}}}
    local layouts,reloads=0,0
    local env=setmetatable({ns=ns,db={profile=profile},containerFrame=frame,MOVER_GROUPS=4,
        C_Timer={NewTimer=function(t,fn)
            assert(t==0)
            return {Cancel=function(timer) timer.fire=nil end,fire=fn}
        end},
        GetTime=zero,framesVisible=true,allButtons={},UpdateVisibility=zero,
        RebuildHealerManaIfFramesHidden=zero,RebuildUnitMap=zero,
        LayoutGroups=function() layouts=layouts+1 end,
        ReloadFrames=function()
            reloads=reloads+1
            -- Like EUI's real reload, apply before the event also applies.
            local _,ov=ns._RFResolveTierOverride(n)
            ns._activeTierOverride=ov
            frame.w,frame.h=ns._RFFootprint(ov and ov.width or 125,60,"DOWN","RIGHT",0,0,2,0)
            ns._ApplyTierOffset()
        end,
        floor=math.floor,max=math.max,min=math.min},{__index=_G})
    local schedule=setfenv(assert(loadstring(definitions)),env)()
    if order then
        -- Forever Classic's linked action bars select the Classic recovery path.
        local function link(key,target,p,q,dx,dy)
            EllesmereUIDB.unlockAnchors[key]={target=target,mode="POINT",sourcePoint=p,targetPoint=q,offsetX=dx,offsetY=dy}
        end
        link("MainBar","SCREEN_BOTTOM","BOTTOMRIGHT","TOP",-39,2)
        link("Bar2","MainBar","BOTTOMLEFT","TOPLEFT",35,25)
        link("Bar3","Bar2","BOTTOMLEFT","BOTTOMRIGHT",10,0)
        link("player","SCREEN_BOTTOM","BOTTOMRIGHT","TOP",-220,372)
        link("target","player","BOTTOMLEFT","BOTTOMRIGHT",441,-6)
        EllesmereUI.PropagateAnchorChain=zero
        EllesmereUI.IsScreenEdgeKey=function(k) return k=="SCREEN_BOTTOM" end
        EllesmereUI._unlockRegisteredElements.SCREEN_BOTTOM={getFrame=function() return {} end}
        function frame:IsShown() return false end
        frame.IsVisible=frame.IsShown
        function frame:SetSize(w,h) self.w,self.h=w,h end
    end
    local function roster()
        schedule()
        local old=ns._rosterUpdateTimer
        schedule()
        assert(not old.fire)
        ns._rosterUpdateTimer.fire()
        assert(not ns._rosterUpdateTimer)
    end
    frame.w,frame.h=ns._RFFootprint(125,60,"DOWN","RIGHT",0,0,2,0)
    local function px() return frame.pt[4]/pixel end
    ns._ApplyTierOffset()
    local raw=px()
    tick()
    local placed=px()
    local function same(a,b) return math.abs(a-b)<.01 end
    if order then
        assert(same(placed,2800))
        for _,v in ipairs({.70,.64}) do
            scale,pixel=v,768/1440/v
            local w,h=2560*pixel,1440*pixel
            rect={isSpanned=true,left=w,right=2*w,top=h,bottom=0,width=w,height=h,screenWidth=2*w,screenHeight=h}
            if order=="tick-first" then tick() end
            ns._ApplyTierOffset()
            tick()
            local expected=v==.70 and 2823 or 2800
            assert(same(px(),expected),order.." after scale "..v.." RF x="..px())
            ns._ApplyTierOffset()
            assert(same(px(),expected),order.." lost tier hook after "..v)
            local writes=frame.writes
            for i=1,3 do tick() end
            assert(writes==frame.writes and pos.x==200 and pos.y==0)
        end
        -- An external move after the change must still win.
        frame.pt[4]=frame.pt[4]+37
        local moved=px()
        tick()
        assert(same(px(),moved))
        print("Classic raid scale 64/70/64 and external move passed: "..order)
        return
    end
    local displaced=side=="right" and x==200
    local changed=release~="53" and displaced
    if changed then assert(placed>=2560-.01 and placed+frame.w/pixel<=5120+.01,
        ("unexpected settled edges %.14f %.14f"):format(placed,placed+frame.w/pixel))
    else assert(same(raw,placed)) end
    local jumps=0
    for count=17,20 do
        n=count
        roster()
        local before=px()
        assert(same(before,candidate and placed or raw), "unexpected first-frame position "..before.." vs "..placed)
        local firstWrites=frame.writes
        tick()
        if candidate then assert(firstWrites==frame.writes,"ticker had to repair roster") end
        assert(same(placed,px()))
        if not same(before,placed) then jumps=jumps+1 end
        local writes,reads=frame.writes,rosterReads
        tick()
        assert(rosterReads==reads,"idle tick scanned the roster")
        assert(frame.writes==writes,"idle tick rewrote settled point")
    end
    assert(jumps==(changed and not candidate and 4 or 0))
    assert(layouts==4 and reloads==0)
    combat=true
    ns._ApplyTierOffset()
    tick()
    assert(same(placed,px()))
    combat=false
    -- An actual tier transition has a legitimate new offset even with the same frame size.
    n=21
    roster()
    assert(reloads==1)
    local other=px()
    assert(math.abs(other-(candidate and placed or raw)-24/pixel)<1.01)
    tick()
    assert(same(px(),other),"new vendor tier offset overridden")
    if changed and not candidate then assert(px()<2560,"test must distinguish a changed tier on the other display") end
    if candidate and displaced then
        local function verify(count,expected)
            n=count
            roster()
            assert(same(px(),expected), "roster "..count.." got "..px().." expected "..expected)
            local countBefore,reads=frame.writes,rosterReads
            tick()
            assert(rosterReads==reads,"idle tick scanned the roster")
            assert(same(px(),expected) and countBefore==frame.writes,"ticker changed roster "..count)
        end
        verify(22,other)
        verify(21,other)
        verify(20,placed)
        verify(20,placed)
        verify(19,placed)
        profile.raidSizeOverrides[30]={offsetX=-48,width=130}
        verify(27,placed)
        verify(28,placed)
        verify(21,other)
        -- Re-enable while the 25-player offset is active. A cold fit
        -- should agree with reaching the same tier through a join.
        addon.db.enabled=false
        tick()
        assert(math.abs(px()-raw-24/pixel)<1.01)
        addon.db.enabled=true
        tick()
        assert(same(px(),other),"cold fit lost tier offset: "..px().." vs "..other)
        verify(22,other)
        verify(20,placed)
        verify(21,other)
    end
    assert(profile.unlockPos==pos and pos.x==x and pos.y==0)
    print(("Beta %s %s scale=%.2f savedX=%.1f settled=%.1f roster=%.1f nextTick=%.1f jumps=%d/4 tier21=%.1f")
        :format(release,side,scale,x,placed,candidate and placed or raw,placed,jumps,other))
end
for _,ui in ipairs({.56,.62,.64,.70,.85}) do
    trial("single",ui,200)
    trial("left",ui,200)
    trial("right",ui,200)
    trial("right",ui,200+2560*768/1440/ui)
end
if candidate then
    trial("right",.64,200,"vendor-first")
    trial("right",.64,200,"tick-first")
end
assert(hooks==(candidate and 7 or 0))
