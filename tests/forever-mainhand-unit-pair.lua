-- Simulate the native layout collection on Forever 1.60.1.71619. The unit
-- addon owns live frames, but stock still uses the saved rows on next login.
local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for k, v in pairs(value) do result[k] = copy(v) end
    return result
end
local function same(a,b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k,v in pairs(a) do if not same(v,b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end
local function entry(kind, id, point, parent, relative, x, y)
    return {system=kind, systemIndex=id, isInDefaultPosition=true,
        anchorInfo={point=point, relativeTo=parent, relativePoint=relative, offsetX=x, offsetY=y}}
end
local unit, player, target = 5, 1, 2
Enum = {EditModeLayoutType={Account=1, Character=2}, InputDeviceInterfaceType={Mkb=0, Gamepad=1},
    EditModeSystem={ActionBar=1, MicroMenu=2, UnitFrame=unit, ChatFrame=6},
    EditModeUnitFrameSystemIndices={Player=player, Target=target, Focus=4},
    EditModeActionBarSystemIndices={MainBar=1}}
local modern = {layoutName="Modern", layoutIndex=0, interfaceStyle=0, systems={
    entry(2,nil,"BOTTOM","UIParent","BOTTOM",116.5,6),
    entry(1,1,"BOTTOMRIGHT","MicroMenuContainer","BOTTOMLEFT",-4.5,-4),
    entry(unit,target,"BOTTOMLEFT","UIParent","BOTTOM",300,250),
    entry(unit,4,"BOTTOMLEFT","UIParent","BOTTOM",693.3,353.3),
    entry(unit,player,"BOTTOMRIGHT","UIParent","BOTTOM",-300,250),
    entry(6,nil,"BOTTOMLEFT","UIParent","BOTTOMLEFT",35,145),
}}
local original = copy(modern)
local function find(layout,id)
    for _,e in ipairs(layout.systems) do
        if e.system == unit and e.systemIndex == id then return e end
    end
end
local data, saves, external, corrupt, metrics
local addon = {isForever=true, db={enabled=true}, Viewport={GetMetrics=function() return metrics end},
    HUDCompatibility={IsExternallyOwnedEditModeSystem=function(e)
        return e.system == 6 or (external and e.system == unit)
    end}}
UnitName = function() return "PairTester" end
UnitGUID = function() return "Player-forever-pair" end
C_InputInterfaceStyle = {GetCurrentStyle=function() return 0 end}
ACTION_BARS_RELATIVE_TO_BASE_POSITIONING = true
EditModePresetLayoutManager = {GetCopyOfPresetLayouts=function()
    return {modern, {layoutName="Classic",systems=copy(modern.systems)}, {layoutName="Gamepad",systems={}}}
end}
EditModeManagerFrame = {GetRegisteredSystemFrame=function() end}
local function activate(id) data.activeLayout = id end
C_EditMode = {GetLayouts=function() return copy(data) end, SetActiveLayout=activate, OnLayoutAdded=activate,
    SaveLayouts=function(d)
        saves, data = saves+1, copy(d)
        for _,row in ipairs(data.layouts) do
            for _,e in ipairs(row.systems) do
                local a = e.anchorInfo
                a.offsetX, a.offsetY = tonumber(("%.1f"):format(a.offsetX)), tonumber(("%.1f"):format(a.offsetY))
            end
        end
        if corrupt then corrupt(data.layouts[4]) end
    end}
for _,file in ipairs({"MainhandGeometry","MainhandCompatibility","MainhandGamepad","MainhandEditMode"}) do
    assert(loadfile("Core/"..file..".lua"))("Offhand",addon)
end
local function reset(width,height,left,bottom,right,top)
    OffhandDB, OffhandCharDB, saves, external, corrupt = {}, {}, 0, true, nil
    data = {activeLayout=1, layouts={}}
    for i=1,3 do data.layouts[i]={layoutName="Personal "..i,layoutType=1,systems={}} end
    UIParent = {GetWidth=function() return width end,GetHeight=function() return height end,
        GetEffectiveScale=function() return .65 end}
    metrics={isSpanned=true,companionTopology=true,gameLeft=left,gameBottom=bottom,gameRight=right,gameTop=top}
    addon.Mainhand.rect = addon.MainhandGeometry.GetCurrentRect()
end
local function rightHand()
    reset(5120/1.2,1440/1.2,2560/1.2,0,5120/1.2,1440/1.2)
end
local function generate()
    local ok, name, _, status = addon.Mainhand:CreateOrUpdateEditModeLayout()
    assert(ok,name)
    assert(status=="active" and data.activeLayout==7)
    return data.layouts[4]
end
local function check(row)
    local center = (metrics.gameLeft+metrics.gameRight)/2
    local shift = center - UIParent:GetWidth()/2
    for _,id in ipairs({player,target}) do
        local e, base = find(row,id), find(modern,id).anchorInfo
        local a = e.anchorInfo
        assert(math.abs(a.offsetX-base.offsetX-shift)<.051 and math.abs(a.offsetY-base.offsetY-metrics.gameBottom)<.051,
            "stock anchor "..id.." on wrong monitor at "..a.offsetX..","..a.offsetY)
        assert(e.isInDefaultPosition==false and a.point==base.point and a.relativePoint=="BOTTOM" and a.relativeTo=="UIParent")
    end
    assert(math.abs(row.systems[1].anchorInfo.offsetX-116.5-shift)<.051)
    assert(same(row.systems[2].anchorInfo,modern.systems[2].anchorInfo))
    assert(same(row.systems[6],modern.systems[6]) and same(modern,original))
end
-- A restored character copy can be active while another copy is preferred.
do
    rightHand()
    local active = generate()
    local main = addon.Mainhand
    local current = copy(OffhandCharDB.mainhandLayout)
    local preferred = copy(current)
    preferred.generatedName, preferred.generatedID = current.generatedName .. " (2)", 8
    OffhandCharDB.mainhandLayout = preferred
    OffhandCharDB.mainhandLayoutsByMode = {["standard:" .. active.layoutName] = current}
    local before = copy(OffhandCharDB)
    assert(main:HasActiveMainhandHUD(data), "a valid alternate HUD already satisfies setup")
    assert(same(before, OffhandCharDB) and saves == 1, "guidance must leave both copies alone")
    for field,value in pairs({generatedID=9, ownerGUID="other", activationPending=true,
        controllerLayout=true, geometrySignature="0:0:200:100:400:100:1"}) do
        local old = current[field]
        current[field] = value
        assert(not main:HasActiveMainhandHUD(data), field)
        current[field] = old
    end
    data.activeLayout = 1
    assert(not main:HasActiveMainhandHUD(data), "a preset is not an owned Mainhand HUD")
end

local function legacy()
    rightHand()
    local row = generate()
    row.systems[3],row.systems[5] = copy(modern.systems[3]),copy(modern.systems[5])
    -- A custom Focus row must stay put even when ownership returns to Blizzard.
    row.systems[4].isInDefaultPosition = false
    row.systems[4].settings = {{setting=1,value=15}}
    return row
end

for _,geometry in ipairs({{5120/1.2,1200,2560/1.2,0,5120/1.2,1200},
        {4500,1440,0,0,1920,1440}, {2300,2600,0,1300,2300,2600},
        {4421.5,1950,1720.25,380.5,4421.5,1950}}) do
    reset(unpack(geometry))
    local row = generate()
    check(row)
    assert(same(row.systems[4],modern.systems[4]))
    check(generate())
    assert(saves==1,"repeat refresh rewrote the pair")
end
for _,owner in ipairs({true,false}) do
    local old = copy(legacy())
    external = owner
    local row = generate()
    check(row)
    assert(same(row.systems[4],old.systems[4]))
    assert(same(OffhandCharDB.mainhandLayoutBackups[row.layoutName].layout,old))
    external = false
    check(generate())
    assert(saves==2,"ownership change translated the pair twice")
end
for _,edit in ipairs({
    function(row) find(row,target).anchorInfo.offsetX=730 end,
    function(row) find(row,player).isInDefaultPosition=false end,
    function(row) find(row,player).anchorInfo2=copy(find(row,player).anchorInfo) end,
    function(row) table.remove(row.systems,3) end,
    function(row) table.insert(row.systems,copy(find(row,player))) end,
}) do
    local row = legacy()
    edit(row)
    local before = copy(row)
    assert(same(generate(),before) and saves==1,"changed a customized or ambiguous pair")
end
rightHand()
data.activeLayout=2
assert(same(find(generate(),player),find(modern,player)),"treated Classic as Modern")

-- A targeted action bar repair must not opportunistically migrate the pair.
local old = copy(legacy())
assert(addon.Mainhand:CreateOrUpdateEditModeLayout({repairSystems={{
    system=2,anchorInfo=entry(2,nil,"BOTTOM","UIParent","BOTTOM",1050,12).anchorInfo}}}))
for _,id in ipairs({player,target}) do
    assert(same(find(old,id),find(data.layouts[4],id)))
end

local row = legacy()
local record = OffhandCharDB.mainhandLayout
local preferred, other = copy(row),copy(record)
preferred.layoutName = row.layoutName.." (2)"
other.generatedName, other.generatedID = preferred.layoutName,8
data.layouts[5] = copy(preferred)
OffhandCharDB.mainhandLayoutsByMode = {standard=other, ["standard:"..row.layoutName]=record}
OffhandCharDB.mainhandLayout = other
local nameKey,idKey = addon:GetForeverLayoutKeys(false)
OffhandCharDB[nameKey],OffhandCharDB[idKey] = preferred.layoutName,8
local before = copy(data)
for key,value in pairs({ownerGUID="wrong",generatedID=9,geometrySignature="old",sourceID=2,activationPending=true}) do
    local prior = record[key]
    record[key]=value
    local ok,reason = addon.Mainhand:CreateOrUpdateEditModeLayout()
    assert(not ok and reason=="stale" and saves==1 and same(before,data),"unsafe alternate record "..key)
    record[key]=prior
end
check(generate())
assert(saves==2 and OffhandCharDB.mainhandLayout==other and OffhandCharDB.mainhandLayoutsByMode.standard==other
    and OffhandCharDB[nameKey]==preferred.layoutName and OffhandCharDB[idKey]==8)
before.layouts[4].systems[3],before.layouts[4].systems[5] = data.layouts[4].systems[3],data.layouts[4].systems[5]
assert(same(before,data),"alternate refresh changed another row or setting")
assert(OffhandCharDB.mainhandLayoutBackups[row.layoutName].record.generatedID==7)
local ok,_,count,state = addon.Mainhand:CreateOrUpdateEditModeLayout()
assert(ok and count==0 and state=="applied" and saves==2 and same(before,data))

rightHand()
external=false
check(generate())
rightHand()
corrupt=function(saved) saved.systems[5],saved.systems[3]=saved.systems[3],saved.systems[5] end
check(generate())
for _,change in ipairs({
    function(saved) find(saved,player).isInDefaultPosition=true end,
    function(saved) find(saved,target).anchorInfo.offsetX=300 end,
}) do
    rightHand()
    corrupt=change
    local ok,reason=addon.Mainhand:CreateOrUpdateEditModeLayout()
    assert(not ok and reason=="save" and data.activeLayout==1 and not OffhandCharDB.mainhandLayout,
        "activated an incompletely saved layout")
    corrupt=nil
    check(generate())
    assert(#data.layouts==4,"retry consumed another slot")
end

-- Live Forever 1.60.1.71619. With .70 active and .64 stock, the same
-- geometry has two different widths in UIParent units.
do
    local live = 5120*768/(1440*.70)
    reset(live,768/.70,live/2,0,live,768/.70)
    UIParent.GetScale = function() return .70 end
    addon.Viewport.originalScale,addon.Viewport.appliedScale = .64,.70
    local function native(row)
        local p,t = find(row,player).anchorInfo,find(row,target).anchorInfo
        assert(p.offsetX==766.7 and t.offsetX==1366.7 and p.offsetY==250 and t.offsetY==250)
        assert(row.systems[1].anchorInfo.offsetX==1183.2 and row.systems[1].anchorInfo.offsetY==6)
        assert(same(row.systems[2].anchorInfo,modern.systems[2].anchorInfo))
        assert(OffhandCharDB.mainhandLayout.geometrySignature==addon.Mainhand:GetGeometrySignature())
        assert(math.abs(OffhandCharDB.mainhandLayout.nativeBottomShift.x-5120/1.2/4)<.01)
    end
    local row = generate()
    native(row)
    native(generate())
    assert(saves==1)
    row.systems[3],row.systems[5] = copy(modern.systems[3]),copy(modern.systems[5])
    external=false
    native(generate())
    native(generate())
    assert(saves==2)

    -- Simulate Blizzard loading the serialized row before the addon reapplies
    -- its configured HUD scale. Frame-local coordinates include frame scale.
    local saved = copy(data.layouts[4])
    local frames, writes = {},0
    local function fixture(name,entry,factor)
        local a = entry.anchorInfo
        local frame = {x=a.offsetX/factor, y=a.offsetY/factor}
        function frame:GetName() return name end
        function frame:GetEffectiveScale() return UIParent:GetEffectiveScale()*factor end
        function frame:IsProtected() return true end
        function frame:CanChangeProtectedState() return true end
        function frame:IsForbidden() return false end
        function frame:IsUserPlaced() return false end
        function frame:GetParent() return UIParent end
        function frame:GetNumPoints() return 1 end
        function frame:GetPoint() return a.point,UIParent,a.relativePoint,self.x,self.y end
        function frame:SetPoint(p,parent,q,x,y)
            assert(parent==UIParent and p==a.point and q==a.relativePoint)
            writes,self.x,self.y=writes+1,x,y
        end
        frames[entry.system.."/"..tostring(entry.systemIndex)] = frame
        _G[name]=frame
        return frame
    end
    local p = fixture("PlayerFrame", find(saved,player),1)
    local t = fixture("TargetFrame", find(saved,target),.8)
    local m = fixture("MicroMenuContainer",saved.systems[1],1)
    local manager = EditModeManagerFrame
    local get = manager.GetRegisteredSystemFrame
    manager.GetRegisteredSystemFrame=function(_,kind,id) return frames[kind.."/"..tostring(id)] end
    local main = addon.Mainhand
    local refresh = main.RefreshBottomAnchors or main.RefreshModernRoots
    InCombatLockdown = function() return true end
    refresh(main)
    assert(writes==0,"combat reposition")
    InCombatLockdown = function() return false end
    local prior = find(data.layouts[4],target).anchorInfo.offsetX
    find(data.layouts[4],target).anchorInfo.offsetX=prior+25
    refresh(main)
    assert(p.x==766.7 and t.x==1366.7/.8,"one edited partner allowed a partial translation")
    find(data.layouts[4],target).anchorInfo.offsetX=prior
    external=true
    refresh(main)
    assert(p.x==766.7 and t.x==1366.7/.8,"external HUD was overridden")
    external=false
    refresh(main)
    assert(math.abs(p.x+300-live/4)<.01 and math.abs(t.x*.8-300-live/4)<.01)
    assert(math.abs(m.x-116.5-live/4)<.01 and writes==3,"live bar center")
    refresh(main)
    p.x=710
    refresh(main)
    assert(writes==3 and p.x==710 and saves==2 and same(data.layouts[4],saved),"drift or live edit lost")
    -- A restored profile can name a different preferred layout, or retain
    -- no metadata at all. Recreate a cold load from the rounded native row.
    local matching = copy(OffhandCharDB.mainhandLayout)
    local other = copy(matching)
    other.generatedID, other.generatedName = 8, saved.layoutName.." (2)"
    local function reload(db, edit, expect)
        -- Drop the previous session's live points before replacing the frames.
        addon.db.enabled=false
        refresh(main)
        addon.db.enabled=true
        OffhandCharDB = db
        local active = copy(saved)
        data.layouts[4] = active
        if edit then edit(active) end
        local oldDB, oldData = copy(db), copy(data)
        p = fixture("PlayerFrame",find(saved,player),1)
        t = fixture("TargetFrame",find(saved,target),.8)
        m = fixture("MicroMenuContainer",saved.systems[1],1)
        writes = 0
        refresh(main)
        refresh(main)
        if expect then
            assert(math.abs(p.x+300-live/4)<.01 and math.abs(t.x*.8-300-live/4)<.01
                and math.abs(m.x-116.5-live/4)<.01 and writes==3,"missing metadata displaced the bottom group")
        else
            assert(p.x==766.7 and t.x==1366.7/.8 and m.x==1183.2 and writes==0,"unsafe recovery")
        end
        assert(saves==2 and same(data,oldData) and same(OffhandCharDB,oldDB),"recovery changed saved state")
    end
    -- The real Modern preset carries stack hints that Forever omits
    -- from the serialized action bar. Only its actual attachment persists.
    modern.systems[2].anchorInfo.bottomBarOffsetX = 0
    reload({},nil,true)
    -- Login may run every layout pass while UI_SCALE_CHANGED is pending.
    addon._displayGeometryTransitionActive=true
    OffhandCompanionTopology={physicalWidth=5120,physicalHeight=1440}
    GetPhysicalScreenSize=function() return 5120,1440 end
    metrics.topologyStatus="MISMATCH"
    reload({},nil,false)
    metrics.topologyStatus="READY"
    reload({},nil,true)
    metrics.gameLeft=metrics.gameLeft-30
    reload({},nil,false)
    metrics.gameLeft=live/2
    GetPhysicalScreenSize=function() return 2560,1440 end
    reload({},nil,false)
    -- FinishDisplay applies while flagged. Only its own generation
    -- may retry after the flag clears, once, with a fresh active layout.
    local oldTimer,queued=C_Timer,{}
    C_Timer={After=function(delay,fn) assert(delay==0); queued[#queued+1]=fn end}
    addon._displayGeometryGeneration=10
    reload({},nil,false)
    assert(#queued==1)
    addon._displayGeometryGeneration=11
    reload({},nil,false)
    assert(#queued==2)
    addon._displayGeometryTransitionActive=false
    GetPhysicalScreenSize=function() return 5120,1440 end
    queued[1]()
    assert(writes==0,"stale display correction")
    queued[2]()
    assert(writes==3 and math.abs(p.x+300-live/4)<.01 and math.abs(t.x*.8-300-live/4)<.01 and saves==2)
    addon._displayGeometryGeneration,C_Timer=nil,oldTimer
    GetPhysicalScreenSize,OffhandCompanionTopology=nil,nil
    modern.systems[2].anchorInfo.bottomBarOffsetX = nil
    reload({mainhandLayout=other,mainhandLayoutsByMode={standard=other}},nil,true)
    local partial = copy(matching)
    partial.nativeBottomShift = nil
    reload({mainhandLayout=partial},nil,true)
    for _,edit in ipairs({
        function(a) a.layoutName="My custom layout" end,
        function(a) a.layoutName="Offhand Main - Another" end,
        function(a) a.layoutType=1 end,
        function(a) a.interfaceStyle=1 end,
        function(a) find(a,target).anchorInfo.offsetY=251 end,
        function(a) find(a,player).anchorInfo.offsetX=765 end,
        function(a) a.systems[1].anchorInfo.offsetX=1183 end,
        function(a) a.systems[2].anchorInfo.offsetX=-7 end,
        function(a) table.insert(a.systems,copy(a.systems[2])) end,
    }) do reload({},edit,false) end
    for key,value in pairs({ownerGUID="wrong",generatedID=8,sourceID=2,activationPending=true,controllerLayout=true}) do
        local bad=copy(partial)
        bad[key]=value
        reload({mainhandLayoutsByMode={standard=bad}},nil,false)
    end
    manager.editModeActive=true
    reload({},nil,false)
    manager.editModeActive=false
    external=true
    reload({},nil,false)
    external=false
    UIParent.GetScale=function() return .82 end
    reload({},nil,false)
    manager.GetRegisteredSystemFrame=get
    PlayerFrame,TargetFrame,MicroMenuContainer=nil,nil,nil
    reset(live,768/.70,live/2,0,live,768/.70)
    UIParent.GetScale = function() return .82 end
    check(generate())
    assert(not OffhandCharDB.mainhandLayout.nativeBottomShift, "stale applied scale")
    addon.Viewport.originalScale,addon.Viewport.appliedScale = nil,nil
end
print("PASS: Forever saves Modern anchors across HUD scale and ownership changes")
