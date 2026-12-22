-- Historical controls and candidate. Run by scripts/test-beta54-upgrade.py.
assert(_VERSION=="Lua 5.1")
local file=assert(io.open("EllesmereUI_Startup.lua","rb"))
local startup=file:read("*a")
file:close()
startup=startup:sub(1,assert(startup:find("-- Apply the saved unit name font",1,true))-1)

local function near(a,b)
    assert(math.abs(a-b)<.00001, ("got %.8f, expected %.8f"):format(a,b))
end
local function copy(t)
    if type(t)~="table" then return t end
    local c={}
    for k,v in pairs(t) do c[k]=copy(v) end
    return c
end
local function boot(version, account, profile, native, game, other, vendor, controller, character)
    local root, writes = native, 0
    local w,h=game[1]+other[1],math.max(game[2],other[2])
    local env=setmetatable({OffhandDB=copy(account), OffhandCharDB={activeProfile=profile}}, {__index=_G})
    env._G=env
    if character then
        env.OffhandCharDB=copy(character)
        env.UnitGUID=function(unit) assert(unit=="player"); return character.characterGUID end
    end
    env.GetBuildInfo=function() return "1.60.1","71542","",16001 end
    env.InCombatLockdown=function() return false end
    env.GetCVar=function(k) if k=="uiScale" then return "1" end end
    env.SetCVar=function(k) error("Unexpected CVar change "..k) end
    env.GetPhysicalScreenSize=function() return w,h end
    env.UIParent={
        GetScale=function() return root end, GetEffectiveScale=function() return root end,
        SetScale=function(_,s) root,writes=s,writes+1 end,
        GetWidth=function() return w*768/(h*root) end, GetHeight=function() return 768/root end,
    }
    if other[1]>0 then
        env.OffhandCompanionTopology={schema=1,mode="DUAL_DISPLAY",physicalWidth=w,physicalHeight=h,
            game={x=0,y=0,width=game[1],height=game[2]},
            workspace={x=game[1],y=other[3] or 0,width=other[1],height=other[2]}}
        if other.windowsPercent then
            env.OffhandCompanionTopology.panelScaleMetadata={version=1,
                game={device="game",identity="game-id",percent=other.windowsPercent},
                workspaces={workspace={device="other",identity="other-id",percent=other.windowsPercent}}}
        end
    end
    if vendor then
        local f={RegisterEvent=function() end,UnregisterEvent=function() end,
            SetScript=function(self,k,v) self[k]=v end}
        env.CreateFrame=function() return f end
        env.EllesmereUIDB={ppUIScale=vendor}
        env.max,env.min=math.max,math.min
        setfenv(assert(loadstring(startup)),env)("EllesmereUI")
        f:OnEvent("ADDON_LOADED","EllesmereUI")
        root=native -- simulate the engine restoring the root before login
        f:OnEvent("PLAYER_LOGIN")
    end
    local a={isForever=true}
    for _,path in ipairs({"Core/Config.lua","Core/Viewport.lua","Core/MainhandCompatibility.lua",
            "Core/MainhandGeometry.lua","UI/Controls.lua"}) do
        setfenv(assert(loadfile(version.."/"..path)),env)("Offhand",a)
    end
    a:InitializeConfig()
    a.IsGamepadUIEnabled=function() return controller end
    a.db.enabled=true
    local v=a.Viewport
    local function apply()
        v:ApplyGlobalScale()
        local count=writes
        for i=1,4 do v:ApplyGlobalScale() end
        assert(writes==count, "scale compounded or repeated writes")
        return root
    end
    local m=v:GetMetrics()
    assert(m.isSpanned==(other[1]>0))
    local selected=apply()
    return selected,env.OffhandDB,a,apply,function()
        env.OffhandCompanionTopology=nil
        w,h=game[1],game[2]
        assert(not v:GetMetrics().isSpanned)
        return apply()
    end,env.OffhandCharDB
end

local game={2560,1440}
local span={1920,1080}
local solo={0,0}
local _,saved,old=boot("53",{firstRunComplete=true},"Default",.64,game,span)
assert(old:IsSetupComplete() and old.db.hudScaleExplicit==nil)
near(old.db.hudScale,.70)
-- The previous wizard stored just the number. Simulate the identical pre-upgrade saves.
for _,n in ipairs({56,65,70,85,100}) do
    local p=copy(old.db)
    p.hudScale=n/100
    saved.profiles["Chosen"..n]=p
end

local cases=0
for _,native in ipairs({.5333333333,.56,.62,.64,.70,.8,1}) do
    for _,shape in ipairs({{game,span},{{3440,1440},{3440,1440}},{game,{1440,2560}},
            {{1920,1080},{1080,1920}},{{1080,1920},{1920,1080}}}) do
        local g,o=unpack(shape)
        local ratio=math.min(g[2],g[1]*768/1100)/math.max(g[2],o[2])
        for _,name in ipairs({"Default","Chosen56","Chosen65","Chosen70","Chosen85","Chosen100"}) do
            local setting=saved.profiles[name].hudScale
            local before=boot("53",saved,name,native,g,o)
            local after,db,a,_,restore=boot("54",saved,name,native,g,o)
            near(before,setting*ratio)
            near(after,(setting==.70 and native or setting)*ratio)
            assert(a:IsSetupComplete() and not a:GetOnboardingResumeStep())
            near(a.db.hudScale,setting)
            near(boot("54",db,name,native,g,o),after)
            near(boot("53",db,name,native,g,o),before)
            near(restore(),native)
            local fixed,current,upgraded,_,unspan=boot("candidate",saved,name,native,g,o)
            assert(upgraded:IsSetupComplete() and upgraded.db.hudScaleExplicit)
            assert(upgraded.db.reviewBeta54Scale == false)
            near(fixed,before)
            near(boot("candidate",current,name,native,g,o),before)
            near(unspan(),native)
            local from54,post,existing=boot("candidate",db,name,native,g,o)
            assert(existing.db.reviewBeta54Scale == (setting == .70))
            local _,rollback = boot("53",db,name,native,g,o)
            local reverted,_,back = boot("candidate",rollback,name,native,g,o)
            near(reverted,after)
            assert(back.db.reviewBeta54Scale == (setting == .70))
            near(from54,after)
            near(boot("candidate",post,name,native,g,o),after)
            if setting==.70 then
                existing.Viewport.previewHUDProfile = existing.db
                existing.Viewport:ApplyGlobalScale()
                near(existing.Viewport:GetHUDScale(),.70)
                near(boot("candidate",post,name,native,g,o),after)
                existing.Viewport.previewHUDProfile = nil
                existing.Viewport:ApplyGlobalScale()
                near(existing.Viewport:GetHUDScale(),native)
                existing.UIControls.SetHUDScale(.70)
                assert(existing.db.reviewBeta54Scale == false)
                near(boot("candidate",post,name,native,g,o),before)
                existing.UIControls.SetHUDScale(nil)
                local _,_,ack = boot("candidate",post,name,native,g,o)
                assert(ack.db.reviewBeta54Scale == false)
                near(boot("candidate",post,name,native,g,o),after)
            end
            if setting==.70 then
                a.UIControls.SetHUDScale(.70)
                assert(a.db.hudScaleExplicit)
                near(boot("54",db,name,native,g,o),before)
                near(boot("54",saved,name,native,g,o,nil,true),before)
            end
            cases=cases+1
        end
    end
end
print("PASS",cases,"upgrade cases including repeated apply, reload, downgrade and unspan")
for _,vendor in ipairs({.53,.62,.8}) do
    local expected=vendor==.53 and .5333333333 or vendor
    local before=boot("53",saved,"Chosen70",.64,game,span,vendor)
    local after=boot("54",saved,"Chosen70",.64,game,span,vendor)
    near(before,.7)
    near(after,expected)
    near(boot("candidate",saved,"Chosen70",.64,game,span,vendor),before)
    near(boot("candidate",{},"Default",.64,game,span,vendor),expected)
    print(("EUI saved %.2f, game %.2f, Beta 53 %.5f, Beta 54 %.5f, difference %+.2f%%")
        :format(vendor,.64,before,after,100*(after/before-1)))
    for _,version in ipairs({"53","54","candidate"}) do
        near(boot(version,saved,"Chosen70",.64,game,solo,vendor),expected)
        near(boot(version,saved,"Chosen70",.64,game,solo),.64)
    end
end
print("PASS single-window controls and EllesmereUI startup")
-- The two ultrawide captures also changed aspect ratio. Check the root
-- at each window size without assuming that a provider uses center anchors.
for _,size in ipairs({{3434,1433},{3426,823}}) do
    for _,v in ipairs({"53","54","candidate"}) do
        near(boot(v,saved,"Default",.62,size,solo),.62)
    end
end
local offsetSpan={1920,1080,2}
near(boot("candidate",saved,"Chosen70",.64,game,offsetSpan,.62),.70)
near(boot("candidate",{},"Default",.64,game,offsetSpan,.62),.62)
print("PASS ultrawide unspanned roots and mixed displays with a two-pixel offset")
local fresh,_,new=boot("54",{},"Default",.64,game,span)
local legacy,_,existing=boot("54",saved,"Chosen70",.64,game,span)
near(fresh,.64)
near(legacy,fresh)
assert(new.db.hudScaleExplicit==false and existing.db.hudScaleExplicit==false)
near(new.db.hudScale,existing.db.hudScale)
print("PASS fresh and upgraded automatic scale settings are indistinguishable by scale fields")
do
    local _,archive = boot("54",saved,"Default",.64,game,span)
    local _,rollback = boot("53",archive,"Default",.64,game,span)
    rollback.profiles.Default.hudScale = .85
    local effective,account,mod = boot("candidate",rollback,"Default",.64,game,span)
    near(effective,.85)
    assert(mod.db.reviewBeta54Scale == false)
    local _,freshDB = boot("candidate",{},"Default",.64,game,span)
    local _,_,freshAgain = boot("candidate",freshDB,"Default",.64,game,span)
    assert(freshAgain.db.reviewBeta54Scale == false)
    assert(account.profiles.Chosen70.hudScaleExplicit and not account.profiles.Chosen70.reviewBeta54Scale)
end

-- Same physical displays, same WoW scale, same profile. Test the actual signature
-- used by the automatic layout restore path, without calling protected Edit Mode APIs.
local function signature(v,account,name,root)
    local _,db,a=boot(v,account,name,root,game,span)
    local g=a.MainhandGeometry
    return g.Signature(g.GetCurrentRect()),db,a
end
for _,root in ipairs({.62,.64,.70,.8}) do
    for _,name in ipairs({"Chosen65","Chosen70","Default"}) do
        local before=signature("53",saved,name,root)
        assert(signature("candidate",saved,name,root)==before)
        local after,upgraded,a=signature("54",saved,name,root)
        assert(signature("candidate",upgraded,name,root)==after)
        local match=a.MainhandGeometry.SignaturesMatch
        assert(match(before,after)==(name=="Chosen65" or root==.70))
        if name=="Chosen70" then
            print("Geometry",root,before,after,match(before,after) and "match" or "stale")
            a.UIControls.SetHUDScale(.70)
            local recovered=signature("54",upgraded,name,root)
            assert(recovered==before,"fixed scale did not recover original geometry")
            local other=signature("54",upgraded,"Default",root)
            assert(other==after,"changing one profile leaked to a separate profile")
            a.UIControls.SetHUDScale(nil)
            assert(signature("54",upgraded,name,root)==after,"native reset did not release fixed scale")
        end
    end
end
print("PASS profile isolation, geometry mismatch and manual recovery")

-- Simulate distinct character files loading the same account after logout.
-- The physical rectangles and Windows percentages match the mixed-height report.
do
    local displays={1920,1080,2,windowsPercent=125}
    local function character(id)
        return {characterGUID=id,activeProfile="Default",mainhandLayout={ownerGUID=id}}
    end
    local first,second=character("Player-1-AAAA"),character("Player-1-BBBB")
    local function login(account,who,scale,prompt)
        local root,updated,mod,_,_,char=boot("candidate",account,"Default",.62,game,displays,nil,nil,who)
        near(root,scale)
        assert(char.characterGUID==who.characterGUID and char.mainhandLayout.ownerGUID==who.characterGUID)
        assert(mod.db.reviewBeta54Scale==prompt)
        return updated,mod,char
    end
    local _,archive=boot("54",saved,"Default",.62,game,displays)
    local account,mod
    account,mod,first=login(archive,first,.62,true)
    mod.Viewport.previewHUDProfile=mod.db
    mod.Viewport:ApplyGlobalScale()
    near(mod.Viewport:GetHUDScale(),.70)
    account,mod,second=login(account,second,.62,true)
    mod.UIControls.SetHUDScale(.70)
    account,mod,first=login(account,first,.70,false)
    mod.UIControls.SetHUDScale(nil)
    account,mod,second=login(account,second,.62,false)
    assert(account.profiles.Chosen85.hudScale==.85)
    assert(first.characterGUID~=second.characterGUID)
end
print("PASS two character records share a scale decision, keep their HUD owners and discard preview")
