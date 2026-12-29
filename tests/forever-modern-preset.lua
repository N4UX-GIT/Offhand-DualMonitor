-- Forever 1.60.1.71542, two 2560 x 1440 displays. Dimensions in UI units
-- from the maximized Modern and spanned Edit Mode captures documented in
-- docs/EDITOR-PLACEMENT-LIVE.md. Exercises serialized layouts and simulated
-- runtime anchors after switching back to the native HUD.
local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for k, v in pairs(value) do result[k] = copy(v) end
    return result
end

local half, height, effectiveScale = 2100.5, 1181.54, .65
local metrics = {isSpanned=true, companionTopology=true, gameLeft=half, gameBottom=0,
    gameRight=2*half, gameTop=height, gamePixelWidth=2560, gamePixelHeight=1440}
local addon = {isForever=true, db={enabled=true}, Viewport={GetMetrics=function() return metrics end}}
local style = 0
C_InputInterfaceStyle = {GetCurrentStyle=function() return style end}
UnitName = function() return "ModernTester" end
UnitGUID = function() return "Player-modern-test" end
ACTION_BARS_RELATIVE_TO_BASE_POSITIONING = true
RIGHT_ACTION_BAR_DEFAULT_OFFSET_X, RIGHT_ACTION_BAR_DEFAULT_OFFSET_Y = -5, -77
local system = {ActionBar=1, MicroMenu=2, Bags=3, StatusTrackingBar=4, UnitFrame=5,
    DamageMeter=6, ChatFrame=7, VehicleLeaveButton=8, DurabilityFrame=9, ObjectiveTracker=10}
local bars = {MainBar=1, Bar2=2, Bar3=3, RightBar1=4, RightBar2=5, StanceBar=8,
    PetActionBar=9, PossessActionBar=10, ClassBar=11}
local units = {Player=1, Target=2, Pet=3, Boss=4, Focus=5}
Enum = {
    EditModeLayoutType={Account=1, Character=2}, InputDeviceInterfaceType={Mkb=0, Gamepad=1},
    EditModeSystem=system, EditModeActionBarSystemIndices=bars, EditModeUnitFrameSystemIndices=units,
    EditModeStatusTrackingBarSystemIndices={StatusTrackingBar1=1, StatusTrackingBar2=2},
}

local function frame(name, w, h)
    local function forbidden() error("direct native write to " .. tostring(name)) end
    return {
        GetName=function() return name end, GetWidth=function() return w end,
        GetHeight=function() return h end, GetEffectiveScale=function() return effectiveScale end,
        SetPoint=forbidden, ClearAllPoints=forbidden, SetScale=forbidden,
    }
end
UIParent = frame("UIParent", 2*half, height)
local frames, indices = {}, {}
local modern = {layoutName="Modern", layoutIndex=0, interfaceStyle=0, systems={}}
local function anchor(point, relativeTo, relativePoint, x, y)
    return {point=point, relativeTo=relativeTo, relativePoint=relativePoint, offsetX=x, offsetY=y}
end
local function add(kind, id, name, w, h, ...)
    local f = frame(name, w, h)
    frames[kind] = frames[kind] or {}
    frames[kind][id or 0] = f
    local row = {system=kind, systemIndex=id, isInDefaultPosition=true, anchorInfo=anchor(...)}
    table.insert(modern.systems, row)
    if name then _G[name], indices[name] = f, #modern.systems end
    return row.anchorInfo
end
local function row(layout, name) return assert(layout.systems[indices[name]], name) end
local function bottom(kind, id, name, w, h)
    return add(kind, id, name, w, h, "BOTTOM", "UIParent", "BOTTOM", 0, 0)
end
add(system.MicroMenu,nil,"MicroMenuContainer",302,40,"BOTTOM","UIParent","BOTTOM",116.5,6)
add(system.ActionBar,bars.MainBar,"MainActionBar",562,45,"BOTTOMRIGHT","MicroMenuContainer","BOTTOMLEFT",-4.5,-4)
add(system.Bags,nil,"BagsBar",315,45,"BOTTOMLEFT","MicroMenuContainer","BOTTOMRIGHT",7,-4)
-- The artwork extends below y=0. Fitting its entire rectangle raises the buttons by 18 units.
add(48,nil,nil,154,95,"RIGHT","MainActionBar","LEFT",30,5)
add(49,nil,nil,154,95,"LEFT","BagsBar","RIGHT",-30,5)
bottom(system.ActionBar,bars.Bar2,"MultiBarBottomLeft",562,45).bottomBarOffsetX = 22
local third = bottom(system.ActionBar,bars.Bar3,"MultiBarBottomRight",562,45)
third.bottomBarOffsetX, third.bottomBarExcludeFromStackIncrement = 606, true
add(system.ActionBar,bars.RightBar1,"MultiBarRight",45,562,"RIGHT","UIParent","RIGHT",-5,-77)
add(system.ActionBar,bars.RightBar2,"MultiBarLeft",45,562,"RIGHT","UIParent","RIGHT",-5,-77)
bottom(system.ActionBar,bars.StanceBar,"StanceBar",94,30)
bottom(system.ActionBar,bars.PetActionBar,"PetActionBar",318,30)
bottom(system.ActionBar,bars.PossessActionBar,"PossessActionBar",62,30)
bottom(system.VehicleLeaveButton,nil,"MainMenuBarVehicleLeaveButton",32,32)
add(system.StatusTrackingBar,1,"MainStatusTrackingBarContainer",1192,17,"BOTTOM","StatusTrackingBarManager","BOTTOM",0,0)
add(system.StatusTrackingBar,2,"SecondaryStatusTrackingBarContainer",1192,17,"BOTTOM","StatusTrackingBarManager","BOTTOM",0,0)
add(system.UnitFrame,units.Player,"PlayerFrame",232,100,"BOTTOMRIGHT","UIParent","BOTTOM",-300,250)
add(system.UnitFrame,units.Target,"TargetFrame",232,100,"BOTTOMLEFT","UIParent","BOTTOM",300,250)
add(system.UnitFrame,units.Focus,"FocusFrame",174,75,"BOTTOMLEFT","UIParent","BOTTOM",693.3,353.3)
add(system.UnitFrame,units.Pet,"PetFrame",120,49,"CENTER","UIParent","CENTER",0,0)
add(system.UnitFrame,units.Boss,"BossTargetFrameContainer",214,305,"RIGHT","UIParent","RIGHT",0,0)
add(system.DurabilityFrame,nil,"DurabilityFrame",58,75,"RIGHT","UIParent","RIGHT",0,0)
add(system.ObjectiveTracker,nil,"ObjectiveTrackerFrame",260,391,"TOPRIGHT","UIParent","TOPRIGHT",-110,-275)
add(system.ChatFrame,nil,"ChatFrame1",430,170,"BOTTOMLEFT","UIParent","BOTTOMLEFT",35,145)
add(system.DamageMeter,nil,"DamageMeter",400,140,"TOPLEFT","UIParent","TOPLEFT",0,0)

local pad = {layoutName="Gamepad", layoutIndex=2, interfaceStyle=1,
    systems={copy(row(modern,"PlayerFrame"))}}
local data, saves
EditModePresetLayoutManager = {GetCopyOfPresetLayouts=function()
    return copy({modern, {layoutName="Classic", layoutIndex=1, systems={}}, pad})
end}
EditModeManagerFrame = {GetRegisteredSystemFrame=function(_,kind,id)
    return frames[kind] and frames[kind][id or 0]
end}
local function activate(id) data.activeLayout = id end
C_EditMode = {
    GetLayouts=function() return copy(data) end, OnLayoutAdded=activate, SetActiveLayout=activate,
    SaveLayouts=function(d)
        saves, data = saves+1, copy(d)
        -- A persisted row loses the preset's stack hints on Forever.
        for _, layout in ipairs(data.layouts) do
            for _, entry in ipairs(layout.systems) do
                local a = entry.anchorInfo
                a.bottomBarOffsetX, a.bottomBarExcludeFromStackIncrement = nil, nil
            end
        end
    end,
}
local onHide
function EditModeManagerFrame:HookScript(event, handler)
    if event == "OnHide" then onHide = handler end
end
EventRegistry = {RegisterCallback=function() end}
C_Timer = {After=function() error("unexpected timer") end}
for _, file in ipairs({"MainhandGeometry", "MainhandCompatibility", "MainhandGamepad", "MainhandEditMode"}) do
    assert(loadfile("Core/" .. file .. ".lua"))("Offhand", addon)
end
EventRegistry, C_Timer = nil, nil
local function reset()
    OffhandDB, OffhandCharDB, saves = {}, {}, 0
    data = {activeLayout=1, layouts={}}
end
local function generate()
    local ok, name, _, status = addon.Mainhand:CreateOrUpdateEditModeLayout()
    assert(ok, name)
    assert(status=="active" and data.activeLayout==4 and #data.layouts==1, "expected one active character layout")
    return data.layouts[1]
end
local function checkAnchor(layout, name, p, q, x, y)
    local entry = row(layout, name)
    local a = entry.anchorInfo
    assert(entry.isInDefaultPosition==false and a.point==p and a.relativeTo=="UIParent" and a.relativePoint==q
        and math.abs(a.offsetX-x)<.01 and math.abs(a.offsetY-y)<.01,
        name .. " expected " .. x .. "," .. y .. " got " .. a.offsetX .. "," .. a.offsetY)
end
local function checkModern(layout)
    checkAnchor(layout,"MicroMenuContainer","BOTTOM","BOTTOM",half/2+116.5,6)
    checkAnchor(layout,"PlayerFrame","BOTTOMRIGHT","BOTTOM",half/2-300,250)
    checkAnchor(layout,"TargetFrame","BOTTOMLEFT","BOTTOM",half/2+300,250)
    checkAnchor(layout,"ChatFrame1","BOTTOMLEFT","BOTTOMLEFT",half+35,145)
    checkAnchor(layout,"DamageMeter","TOPLEFT","TOPLEFT",half,0)
    for _, name in ipairs({"MainActionBar","BagsBar","MultiBarBottomLeft","MultiBarBottomRight",
        "MultiBarRight","MultiBarLeft","StanceBar","PetActionBar","PossessActionBar",
        "MainMenuBarVehicleLeaveButton","MainStatusTrackingBarContainer","SecondaryStatusTrackingBarContainer",
        "PetFrame","BossTargetFrameContainer","DurabilityFrame","ObjectiveTrackerFrame"}) do
        assert(row(layout,name).isInDefaultPosition==true, name .. " lost native positioning")
    end
    assert(OffhandCharDB.mainhandLayout.modernProjection==1, "missing Modern layout revision")
end

-- The Mainhand centre shifts by half the workspace width even when the
-- displays differ. Model additional sizes using the same native UI units.
do
    local savedHalf, savedHeight, savedParent, savedMetrics = half, height, UIParent, copy(metrics)
    local initialScale = effectiveScale
    for _, case in ipairs({
        {1920,1920,1080,.64}, {1920,2560,1440,.8}, {2560,3840,2160,.75},
        {1920,3440,1440,.9},
    }) do
        local workspace, game, h, scale = unpack(case)
        local factor = 768 / (scale*h)
        half, height = workspace*factor, h*factor
        UIParent = frame("UIParent", (workspace+game)*factor, height)
        effectiveScale = scale
        metrics.gameLeft, metrics.gameTop, metrics.gameRight = half, height, UIParent:GetWidth()
        metrics.gamePixelWidth, metrics.gamePixelHeight = game, h
        reset()
        checkModern(generate())
        checkModern(generate())
        assert(saves == 1, "different-sized span drifted on refresh")
    end
    half, height, UIParent, metrics = savedHalf, savedHeight, savedParent, savedMetrics
    effectiveScale = initialScale
end

reset()
checkModern(generate())
checkModern(generate())
assert(saves==1, "unchanged refresh rewrote the Modern layout")

local main = addon.Mainhand
local name = data.layouts[1].layoutName
local ticket = {restoreLayoutName=name, restoreLayoutID=4, fallbackLayoutID=1}
data.activeLayout = 1
local available, action = main:CanRefreshRestoredLayout(name, true, ticket)
assert(available and action == "restore" and not OffhandCharDB.foreverEditModeRecovery)
assert(not main:CanRefreshRestoredLayout(name, true), "no persisted ticket")
data.activeLayout = 2
assert(not main:CanRefreshRestoredLayout(name, true, ticket), "manual Classic choice")
data.activeLayout = 1
OffhandCharDB.mainhandLayoutDeferred = true
assert(not main:CanRefreshRestoredLayout(name, true, ticket), "deferred setup")
OffhandCharDB.mainhandLayoutDeferred = nil
data.activeLayout = 4
assert(not main:CanRefreshRestoredLayout(name), "already current")

-- A deliberate edit after generation survives a later refresh.
local edited = row(data.layouts[1],"MultiBarBottomRight")
edited.anchorInfo, edited.isInDefaultPosition = anchor("BOTTOMLEFT","UIParent","BOTTOMLEFT",3000,200), false
checkAnchor(generate(),"MultiBarBottomRight","BOTTOMLEFT","BOTTOMLEFT",3000,200)

-- A build 16 refresh used a persisted layout with no stack hints. Bar 3
-- landed above Bar 2 and the three auxiliary bars occupied the same row.
reset()
local old = copy(modern)
old.layoutName, old.layoutIndex, old.layoutType = "Offhand Main - ModernTester", nil, Enum.EditModeLayoutType.Character
local function prior(name, ...)
    local entry = row(old,name)
    entry.isInDefaultPosition, entry.anchorInfo = false, anchor(...)
end
prior("MicroMenuContainer","BOTTOM","UIParent","BOTTOM",1166.75,24)
prior("MultiBarBottomLeft","BOTTOM","MainActionBar","TOP",0,50)
prior("MultiBarBottomRight","BOTTOM","MainActionBar","TOP",0,103)
prior("MultiBarRight","RIGHT","UIParent","BOTTOMLEFT",4196,height/2-77)
prior("MultiBarLeft","RIGHT","UIParent","BOTTOMLEFT",4146,height/2-77)
prior("MainStatusTrackingBarContainer","BOTTOM","MainActionBar","TOP",320,3)
prior("SecondaryStatusTrackingBarContainer","BOTTOM","MainActionBar","TOP",320,24)
prior("StanceBar","BOTTOMLEFT","MicroMenuContainer","BOTTOMLEFT",-566.5,197)
prior("PetActionBar","TOPLEFT","MicroMenuContainer","BOTTOMLEFT",-566.5,227)
prior("PossessActionBar","TOPLEFT","MicroMenuContainer","BOTTOMLEFT",-566.5,227)
prior("MainMenuBarVehicleLeaveButton","BOTTOM","UIParent","BOTTOM",half/2,0)
prior("PlayerFrame","BOTTOMRIGHT","UIParent","BOTTOM",half/2-300,250)
prior("TargetFrame","BOTTOMLEFT","UIParent","BOTTOM",half/2+300,250)
prior("FocusFrame","BOTTOMLEFT","UIParent","BOTTOMLEFT",3600,490)
prior("PetFrame","CENTER","UIParent","CENTER",half/2,0)
prior("BossTargetFrameContainer","RIGHT","UIParent","RIGHT",0,0)
prior("DurabilityFrame","RIGHT","UIParent","RIGHT",0,0)
prior("ObjectiveTrackerFrame","TOPRIGHT","UIParent","TOPRIGHT",-110,-275)
prior("DamageMeter","TOPLEFT","UIParent","TOPLEFT",half*1.5,0)
data.activeLayout, data.layouts[1] = 4, old
OffhandCharDB.mainhandLayout = {
    version=1, generatedName=old.layoutName, generatedID=4, sourceName="Modern", sourceID=1,
    sourcePreset=true, ownerName=UnitName(), ownerGUID=UnitGUID(), ownershipSignature="",
    geometrySignature=addon.Mainhand:GetGeometrySignature(), movedSystems=18,
}
addon.API.IsFrameOnWorkspace = function(f) return f == ChatFrame1 end
assert(main:CanRefreshRestoredLayout(old.layoutName), "old projection still needs refresh under the same ownership")
for pass=1,2 do
    local migrated = generate()
    checkModern(migrated)
    checkAnchor(migrated,"FocusFrame","BOTTOMLEFT","BOTTOMLEFT",3600,490)
end
assert(saves==1, "migration must settle after a single write")
local backup = OffhandCharDB.mainhandLayoutBackups[old.layoutName].layout
assert(row(backup,"MicroMenuContainer").anchorInfo.offsetY==24, "pre-migration layout was not backed up")

-- From the visible restore prompt the old row must never become active
-- before the migrated anchors are saved. Preserve independent edits.
data.activeLayout, data.layouts[1], saves = 1, copy(old), 0
OffhandCharDB.mainhandLayout.modernProjection = nil
local refresh = {name=old.layoutName, id=4, session=ticket}
local originalSave = C_EditMode.SaveLayouts
C_EditMode.SaveLayouts = function(d)
    assert(d.activeLayout == 1 and data.activeLayout == 1, "old layout was activated first")
    originalSave(d)
end
local function fromPrompt()
    return main:CreateOrUpdateEditModeLayout({refreshModern=refresh})
end
ticket.restoreLayoutID = 5
assert(not fromPrompt() and saves==0 and data.activeLayout==1)
ticket.restoreLayoutID = 4
assert(fromPrompt() and saves==1 and data.activeLayout==4)
checkModern(data.layouts[1])
checkAnchor(data.layouts[1],"FocusFrame","BOTTOMLEFT","BOTTOMLEFT",3600,490)
C_EditMode.SaveLayouts = originalSave

-- Two suites can hand different systems to Blizzard on exactly the same span.
reset()
local registry, policy = addon.Bridges, addon.HUDCompatibility
local owner = "first"
addon.HUDCompatibility = {IsAddonPresent=function() return true end}
addon.Bridges = {
    GetRoleOwners=function() return {owner}, {} end, HasRole=function() return false end,
    LayoutSuite=function(_, signature) return signature end, GetRoleEntries=function() return {} end,
}
local firstName = generate().layoutName
owner, data.activeLayout = "second", 1
assert(main:CreateOrUpdateEditModeLayout())
assert(data.activeLayout == 5 and #data.layouts == 2 and data.layouts[1].layoutName == firstName)
assert(OffhandCharDB.mainhandLayoutsByMode["standard:"..firstName].ownershipSignature == "first")
local secondName = data.layouts[2].layoutName
owner, data.activeLayout = "third", 1
local matches, alternate = main:MatchRecoverySuite(secondName, data)
assert(not matches and not alternate and main:MatchRecoverySuite("Unrelated"), "wrong suite inherited a restore")
owner, data.activeLayout = "first", 1
table.insert(data.layouts, 1, {layoutName="added account layout", layoutType=0})
local compatible, known, slot = main:MatchRecoverySuite(secondName, data)
assert(not compatible and known and known.generatedName == firstName and slot == 5, "stale slot after account insert")
main:RememberRecoverySuite(known, slot)
assert(main:MatchRecoverySuite(firstName) and not main:MatchRecoverySuite(secondName))
assert(OffhandCharDB.mainhandLayoutsByMode["standard:"..secondName].ownershipSignature == "second")
table.remove(data.layouts, 1)
main:RememberRecoverySuite(OffhandCharDB.mainhandLayoutsByMode["standard:"..secondName], 5)
assert(main:CreateOrUpdateEditModeLayout())
assert(data.activeLayout == 4 and #data.layouts == 2 and data.layouts[1].layoutName == firstName)
addon.Bridges, addon.HUDCompatibility = registry, policy

-- Native controller layout selection remains independent.
reset()
style, data.activeLayout = 1, 3
assert(generate().interfaceStyle==1 and OffhandCharDB.mainhandLayout.sourceID==3, "replaced Gamepad with Modern")
assert(not OffhandCharDB.mainhandLayout.modernProjection, "Gamepad received a keyboard migration marker")
print("PASS: Forever Modern preset projection, native bar management, migration and refresh")

-- Replay actual viewport scaling and Edit Mode serialization together. These
-- are simulated spans, not live renderer measurements. Keep the Modern
-- endcaps' native overhang and the native overlaps visible in Edit Mode.
style, addon.API.IsFrameOnWorkspace = 0, nil
system.Minimap, system.HudTooltip, system.AuraFrame = 11, 12, 13
add(system.Minimap,nil,"MinimapCluster",273,283,"TOPRIGHT","UIParent","TOPRIGHT",0,0)
add(system.HudTooltip,nil,"GameTooltipDefaultContainer",252,152,"BOTTOMRIGHT","UIParent","BOTTOMRIGHT",-9,85)
add(system.AuraFrame,1,"BuffFrame",400,135,"TOPRIGHT","UIParent","TOPRIGHT",-255,-10)
assert(loadfile("Core/Viewport.lua"))("Offhand",addon)
InCombatLockdown = function() return false end
addon.db.hudScaleExplicit = false
local function close(a,b) return math.abs(a-b)<.01 end
local function managedColumn(point,x,y,width)
    local root = frame(point,width,0)
    root.enabled, root.insets = false, {0,0,0,0}
    function root:GetPoint() return point,UIParent,point,x,y end
    function root:GetNumPoints() return 1 end
    function root:GetClampRectInsets() return unpack(self.insets) end
    function root:SetClampRectInsets(...) self.insets = {...} end
    function root:IsClampedToScreen() return self.enabled end
    function root:SetClampedToScreen(value) self.enabled = value end
    return root
end
local function replay(gw, gh, ww, wh, side, align, scale)
    reset()
    local vertical = side=="TOP" or side=="BOTTOM"
    local pw = vertical and math.max(gw,ww) or gw+ww
    local ph = vertical and gh+wh or math.max(gh,wh)
    local left = vertical and (pw-gw)*align or (side=="RIGHT" and ww or 0)
    local bottom = vertical and (side=="TOP" and wh or 0) or (ph-gh)*align
    OffhandCompanionTopology = {schema=1, mode="DUAL_DISPLAY", physicalWidth=pw,physicalHeight=ph,
        game={x=left,y=bottom,width=gw,height=gh},
        workspace={x=vertical and (pw-ww)*align or (side=="LEFT" and gw or 0),
            y=vertical and (side=="BOTTOM" and gh or 0) or (ph-wh)*align,width=ww,height=wh}}
    GetPhysicalScreenSize = function() return pw, ph end
    effectiveScale = scale
    UIParent = {
        GetEffectiveScale=function() return effectiveScale end,
        GetScale=function() return effectiveScale end,
        SetScale=function(_,v) effectiveScale=v end,
        GetWidth=function() return pw*768/(ph*effectiveScale) end,
        GetHeight=function() return 768/effectiveScale end,
    }
    addon.Viewport:ApplyGlobalScale()
    local factor = 768 / (ph*effectiveScale)
    local dx, dy = (left+(gw-pw)/2)*factor, (bottom+(gh-ph)/2)*factor
    local x0, y0 = left*factor, bottom*factor
    local x1, y1 = (left+gw-pw)*factor, (bottom+gh-ph)*factor
    local lower = managedColumn("BOTTOM",0,y0+150,573)
    local right = managedColumn("TOPRIGHT",-105,-260,260)
    BottomManagedFrameContainer, RightManagedFrameContainer = lower, right
    local layout = generate()
    assert(OffhandCharDB.mainhandLayout.modernProjection==1)
    local function translated(name, x, y)
        local original = row(modern,name).anchorInfo
        if close(x,0) and close(y,0) then assert(row(layout,name).isInDefaultPosition,name)
        else checkAnchor(layout,name,original.point,original.relativePoint,
            original.offsetX+x,original.offsetY+y) end
    end
    -- The saved Modern bottom roots use the original UIParent scale.
    local stock = 768 / (ph*scale)
    local sx, sy = (left+(gw-pw)/2)*stock, bottom*stock
    translated("MicroMenuContainer",sx,sy)
    translated("PlayerFrame",sx,sy)
    translated("TargetFrame",sx,sy)
    translated("FocusFrame",dx,y0)
    translated("ChatFrame1",x0,y0)
    translated("DamageMeter",x0,y1)
    translated("MinimapCluster",x1,y1)
    translated("BuffFrame",x1,y1)
    translated("GameTooltipDefaultContainer",x1,y0)
    for _, name in ipairs({"MainActionBar","BagsBar","MultiBarBottomLeft","MultiBarBottomRight",
        "StanceBar","PetActionBar","PossessActionBar","MainMenuBarVehicleLeaveButton",
        "MainStatusTrackingBarContainer","SecondaryStatusTrackingBarContainer","PetFrame",
        "BossTargetFrameContainer","DurabilityFrame","ObjectiveTrackerFrame"}) do
        assert(row(layout,name).isInDefaultPosition, name.." lost native positioning")
    end
    if close(x1,0) and close(dy,0) then
        assert(row(layout,"MultiBarRight").isInDefaultPosition and row(layout,"MultiBarLeft").isInDefaultPosition)
    else
        local y = (bottom+gh/2)*factor-77
        checkAnchor(layout,"MultiBarRight","RIGHT","BOTTOMLEFT",(left+gw)*factor-5,y)
        checkAnchor(layout,"MultiBarLeft","RIGHT","BOTTOMLEFT",(left+gw)*factor-55,y)
    end
    generate()
    assert(saves==1,"refresh drift")
    main:RefreshModernRoots()
    local l,r = lower:GetClampRectInsets()
    local center = math.max(-l+573/2,math.min(pw*factor/2,pw*factor-r-573/2))
    assert(close(center,(left+gw/2)*factor),"bottom stack missed Mainhand center")
    assert(close(math.max(right.insets[2],105),105-x1) and close(math.max(right.insets[3],260),260-y1),
        "right stack did not preserve its edge offsets")
    if gw==2560 and gh==1440 and ww==gw and wh==gh and left>0 and scale==.64 then
        local rec = OffhandCharDB.mainhandLayout
        local owner, saved, current = rec.ownerGUID, rec.geometrySignature, effectiveScale
        rec.ownerGUID = UnitGUID("player")
        effectiveScale = .70
        main:RefreshModernRoots()
        local inset = lower:GetClampRectInsets()
        assert(close(-inset + 573/2, 3840*768/(ph*.70)), "scale change left the swing timer on the seam")
        assert(rec.geometrySignature==saved and saves==1, "temporary clamp changed saved geometry")
        rec.ownerGUID = "other"
        main:RefreshModernRoots()
        assert(not lower.enabled, "foreign layout acquired a stale projection")
        rec.ownerGUID, effectiveScale = owner, current
        main:RefreshModernRoots()
    end
    pw,ph=gw-30,gh-87
    addon.Viewport:ApplyGlobalScale()
    assert(not addon.Viewport:GetMetrics().isSpanned and close(effectiveScale,scale),"restore")
    assert(not lower.enabled and not right.enabled,"managed root clamp survived restore")
end
local function matrix(label, sides, sizes)
    local count = 0
    for _, size in ipairs(sizes) do
        local gw,gh,ww,wh = unpack(size)
        local offset = sides[1]=="TOP" and gw~=ww or sides[1]=="LEFT" and gh~=wh
        for _, side in ipairs(sides) do
            for _, align in ipairs(offset and {0,.5,1} or {0}) do
                for _, scale in ipairs({.64,.8,1}) do
                    local ok, reason = pcall(replay,gw,gh,ww,wh,side,align,scale)
                    assert(ok,table.concat(size,"x").." "..side.." "..align.." "..scale.." "..tostring(reason))
                    count = count+1
                end
            end
        end
    end
    print("PASS: Modern "..label.." ("..count.." simulated spans)")
end
local sides = {"LEFT","RIGHT"}
matrix("equal-height landscape",sides,{
    {1600,900,1600,900},{1920,1080,1920,1080},{2560,1440,2560,1440},{3840,2160,3840,2160},
    {2560,1600,2560,1600},{3440,1440,2560,1440},{5120,1440,2560,1440}})
matrix("mixed landscape",sides,{
    {1920,1080,2560,1440},{2560,1440,1920,1080},{3840,2160,1920,1080},{1920,1080,3840,2160},
    {3440,1440,3840,2160},{2560,1440,2560,1600}})
matrix("portrait Offhand",sides,{
    {1920,1080,1080,1920},{2560,1440,1080,1920},{2560,1440,1440,2560},{2560,1440,1200,1920},
    {3440,1440,1440,2560},{3840,2160,1080,1920},{3840,2160,2160,3840}})
matrix("portrait Mainhand",sides,{
    {1080,1920,1920,1080},{1440,2560,2560,1440},{1440,2560,1440,2560}})
matrix("stacked",{"TOP","BOTTOM"},{
    {1920,1080,1920,1080},{2560,1440,2560,1440},{2560,1440,1920,1080},{1920,1080,2560,1440},
    {2560,1440,1440,2560},{3440,1440,3840,2160}})

-- Replay a single persisted right-Mainhand row across scale, window,
-- portrait and back. Regenerating a row for each size masks stale offsets.
do
    reset()
    system.PersonalResourceDisplay=21
    add(21,nil,"PersonalResourceDisplayFrame",200,34,"BOTTOM","UIParent","BOTTOM",-410,380)
    local previous=addon.Viewport.GetMetrics
    addon.Viewport.GetMetrics=function() return metrics end
    local function view(w,h,k,left,bottom,spanned)
        UIParent=frame("UIParent",w/k,h/k)
        metrics={isSpanned=spanned,gameLeft=left/k,gameRight=(left+2560)/k,
            gameBottom=bottom/k,gameTop=(bottom+1440)/k}
    end
    view(5120,1440,1.2,2560,0,true)
    local layout=generate()
    local rec=OffhandCharDB.mainhandLayout
    rec.ownerGUID=UnitGUID()
    local oldSig=rec.geometrySignature
    local menu,resource=MicroMenuContainer,PersonalResourceDisplayFrame
    local function native(f,x,y)
        local a=row(layout,f:GetName()).anchorInfo
        a.offsetX=x
        f.x,f.y=x,y
        function f:GetPoint() return "BOTTOM",UIParent,"BOTTOM",self.x,self.y end
        function f:GetParent() return UIParent end
        function f:GetNumPoints() return 1 end
        function f:IsUserPlaced() return false end
        function f:IsForbidden() return false end
        function f:IsProtected() return true end
        function f:CanChangeProtectedState() return true end
        function f:SetPoint(p,rel,q,u,v)
            assert(p=="BOTTOM" and rel==UIParent and q=="BOTTOM")
            self.x,self.y=u,v
        end
    end
    native(menu,1183.2,6)
    native(resource,656.7,380)
    native(BuffFrame,-255,-10)
    function BuffFrame:GetPoint() return "TOPRIGHT",UIParent,"TOPRIGHT",self.x,self.y end
    function BuffFrame:SetPoint(p,rel,q,x,y)
        assert(p=="TOPRIGHT" and rel==UIParent and q=="TOPRIGHT")
        self.x,self.y=x,y
    end
    local oldHook,oldTimer,queued = hooksecurefunc,C_Timer,{}
    hooksecurefunc=function(f,k,callback)
        local original=f[k]
        f[k]=function(...) original(...); callback(...) end
    end
    C_Timer={After=function(_,fn) table.insert(queued,fn) end}
    for _,bar in ipairs({MultiBarRight,MultiBarLeft}) do
        native(bar,-5,-77)
        if bar==MultiBarLeft then bar.x=-55 end
        function bar:GetPoint() return "RIGHT",UIParent,"RIGHT",self.x,self.y end
        function bar:SetPoint(p,rel,q,x,y)
            assert(p=="RIGHT" and rel==UIParent and q=="RIGHT")
            self.x,self.y=x,y
        end
    end
    local function check(dx,dy)
        for n=1,3 do
            main:RefreshModernRoots()
            assert(close(menu.x-151-4.5,dx-39) and close(menu.y,6+dy),"native action and XP bar stack missed game center")
            assert(close(resource.x,dx-410) and close(resource.y,380+dy),"resource bars left behind")
        end
        assert(saves==1 and rec.geometrySignature==oldSig and row(layout,"MicroMenuContainer").anchorInfo.offsetX==1183.2)
    end
    view(5120,1440,1.3125,2560,0,true)
    InCombatLockdown=function() return true end
    main:RefreshModernRoots()
    assert(menu.x==1183.2)
    InCombatLockdown=function() return false end
    check(1280/1.3125,0)
    view(2530,1353,1.1275,0,0,false)
    check(0,0)
    view(4000,2560,1.3125,0,0,true)
    check(-720/1.3125,0)
    assert(close(BuffFrame.x,-255-1440/1.3125) and close(BuffFrame.y,-10-1120/1.3125),"buffs left on portrait")
    assert(close(MultiBarRight.x,-5-1440/1.3125) and close(MultiBarLeft.x,MultiBarRight.x-50)
        and close(MultiBarLeft.y,-77-560/1.3125),"right bars left on portrait or stacked on each other")
    assert(#queued==0,"own writes scheduled another refresh")
    MultiBarRight:SetPoint("RIGHT",UIParent,"RIGHT",-5,-77)
    MultiBarLeft:SetPoint("RIGHT",UIParent,"RIGHT",-55,-77)
    assert(#queued==1,"native bar resets did not schedule one review")
    table.remove(queued)()
    assert(#queued==0 and close(MultiBarRight.x,-5-1440/1.3125) and close(MultiBarLeft.x,MultiBarRight.x-50),
        "opening a panel displaced both side bars")
    MultiBarLeft:SetPoint("RIGHT",UIParent,"RIGHT",-55,-77)
    MultiBarLeft:SetPoint("RIGHT",UIParent,"RIGHT",-127,-9)
    table.remove(queued)()
    assert(MultiBarLeft.x==-127 and MultiBarLeft.y==-9, "delayed review overwrote a newer bar position")
    MultiBarLeft:SetPoint("RIGHT",UIParent,"RIGHT",-55,-77)
    main:RefreshModernRoots()
    hooksecurefunc,C_Timer=oldHook,oldTimer
    local oldRegistry=addon.Bridges
    addon.Bridges={HasRole=function(_,role) return role=="hud.classicPlayerOverlap" end}
    main:RefreshModernRoots()
    assert(resource.y==300,"personal bar overlaps the Classic player frame")
    view(5120,1440,1.2,2560,0,true)
    main:RefreshModernRoots()
    assert(resource.y==300 and BuffFrame.x==-255 and BuffFrame.y==-10,"same geometry still needs clearance")
    addon.Bridges=oldRegistry
    view(4000,2560,1.2,0,560,true)
    check(-600,560/1.2)
    view(2530,1353,1.1275,0,0,false)
    check(0,0)
    addon.db.enabled=false
    main:RefreshModernRoots()
    assert(menu.x==1183.2 and resource.x==656.7)
    addon.db.enabled=true
    rec.ownerGUID="other"
    main:RefreshModernRoots()
    assert(menu.x==1183.2)
    rec.ownerGUID=UnitGUID()
    -- WoW loaded a previous EUI row while the character preferred its DPP
    -- copy. Neither selecting a new row nor overwriting the preference is OK.
    local preferred=copy(rec)
    preferred.generatedName,preferred.generatedID=rec.generatedName.." (2)",rec.generatedID+1
    local records={standard=preferred,["standard:"..rec.generatedName]=rec}
    OffhandCharDB.mainhandLayout,OffhandCharDB.mainhandLayoutsByMode=preferred,records
    rec.activationPending=true
    main:RefreshModernRoots()
    assert(menu.x==1183.2,"pending secondary layout changed the HUD")
    rec.activationPending=nil
    rec.ownerGUID="another player"
    main:RefreshModernRoots()
    assert(menu.x==1183.2,"foreign secondary layout changed the HUD")
    rec.ownerGUID=UnitGUID()
    check(0,0)
    view(4000,2560,1.3125,0,0,true)
    check(-720/1.3125,0)
    assert(OffhandCharDB.mainhandLayout==preferred and records.standard==preferred
        and data.activeLayout==rec.generatedID,"fitting the active row replaced the preference")
    view(2530,1353,1.1275,0,0,false)
    check(0,0)
    menu.x=725
    row(layout,"PersonalResourceDisplayFrame").anchorInfo.offsetX=300
    main:RefreshModernRoots()
    assert(menu.x==725 and resource.x==656.7,"did not yield to edits")
    addon.Viewport.GetMetrics=previous
    print("PASS: existing Modern row across both monitor orders, window and portrait")
end

-- A saved DPP copy can remain active after disabling DPP. The original
-- 5120 x 1440 capture had Player at x=1922 and chat at x=42. Exercise
-- both sides without pressing the Refresh button or saving a new layout.
local function returnToBlizzard(right)
    reset()
    effectiveScale = .64
    local pixels = 1440 * effectiveScale / 768
    local width = 2560 / pixels
    UIParent = frame("UIParent", 2*width, 1440/pixels)
    metrics.gameLeft = right and width or 0
    metrics.gameRight, metrics.gameTop = metrics.gameLeft + width, UIParent:GetHeight()
    metrics.isSpanned = true
    addon.Viewport.GetMetrics = function() return metrics end
    addon.db.chatPosition = "GAME"
    local layout = copy(modern)
    layout.layoutName, layout.layoutType = "Offhand Main - ModernTester", Enum.EditModeLayoutType.Character
    data.activeLayout, data.layouts[1] = 4, layout
    local record = {
        generatedName=layout.layoutName, generatedID=4, sourceID=1, sourcePreset=true, modernProjection=1,
        ownerGUID=UnitGUID(), geometrySignature=main:GetGeometrySignature(),
        ownershipSignature="DefaultUIPlusPlus_UnitFrames:DefaultUIPlusPlus_Chat",
    }
    OffhandCharDB.mainhandLayout = record
    local writes, locked = 0, false
    InCombatLockdown = function() return locked end
    local function native(f, scale)
        local a = row(layout, f:GetName()).anchorInfo
        f.x, f.y = a.offsetX / scale, a.offsetY / scale
        function f:GetPoint() return a.point, UIParent, a.relativePoint, self.x, self.y end
        function f:GetParent() return UIParent end
        function f:GetNumPoints() return 1 end
        function f:GetEffectiveScale() return effectiveScale * scale end
        function f:IsUserPlaced() return false end
        function f:IsForbidden() return false end
        function f:IsProtected() return self ~= ChatFrame1 end
        function f:CanChangeProtectedState() return not locked end
        function f:SetPoint(p, relative, corner, x, y)
            writes = writes + 1
            assert(p == a.point and relative == UIParent and corner == a.relativePoint)
            self.x, self.y = x, y
        end
    end
    native(PlayerFrame, 1)
    native(TargetFrame, 1)
    native(FocusFrame, .75)
    native(ChatFrame1, 1)
    locked = true
    main:RefreshModernRoots()
    locked, style = false, 1
    main:RefreshModernRoots()
    style, record.ownerGUID = 0, "other"
    main:RefreshModernRoots()
    record.ownerGUID, data.activeLayout = UnitGUID(), 2
    main:RefreshModernRoots()
    assert(writes == 0, "ineligible layout wrote a Blizzard point")
    data.activeLayout = 4
    local dx = right and width/2 or -width/2
    local function check()
        assert(close(PlayerFrame.x, dx-300) and close(TargetFrame.x, dx+300))
        assert(close(FocusFrame.x*.75, dx+520) and close(FocusFrame.y*.75, 265))
        assert(close(ChatFrame1.x, metrics.gameLeft+35) and close(ChatFrame1.y, 145))
    end
    main:RefreshModernRoots()
    check()
    local count = writes
    main:RefreshModernRoots()
    assert(writes == count, "unchanged defaults were rewritten")
    -- The player and chat stayed at their unprojected defaults when a suite
    -- was removed at a scale different from the stored landscape geometry.
    -- That saved geometry does not describe these untouched system rows.
    local savedSignature = record.geometrySignature
    record.geometrySignature = "0.0:0.0:1950.5:1097.1:3047.6:1950.5:1"
    main:RefreshModernRoots()
    check()
    assert(writes == count, "scale mismatch released a returning default")
    PlayerFrame.x, TargetFrame.x, ChatFrame1.x = -300, 300, 35
    main:RefreshModernRoots()
    check()
    row(layout,"ChatFrame1").isInDefaultPosition = false
    ChatFrame1.x = 135
    main:RefreshModernRoots()
    assert(ChatFrame1.x == 135, "custom chat offset changed after suite removal")
    row(layout,"ChatFrame1").isInDefaultPosition = true
    record.geometrySignature = savedSignature
    -- Blizzard replays the saved points during Edit Mode exit. Check
    -- positions in the hide callback itself, before a timer can run.
    PlayerFrame.x, ChatFrame1.x = -300, 35
    onHide(EditModeManagerFrame)
    check()
    TargetFrame.x = 123
    addon.db.savedWorkspacePositions = {ChatFrame1={x=35,y=145}}
    main:RefreshModernRoots()
    assert(close(ChatFrame1.x,35) and close(TargetFrame.x,123), "workspace or live override lost")
    addon.db.savedWorkspacePositions = nil
    row(layout,"ChatFrame1").isInDefaultPosition = false
    main:RefreshModernRoots()
    assert(close(ChatFrame1.x,35), "deliberate chat drop at the default offset was moved")
    metrics.isSpanned = false
    main:RefreshModernRoots()
    assert(close(PlayerFrame.x,-300) and close(FocusFrame.x*.75,520) and close(TargetFrame.x,123))
    assert(saves == 0 and data.activeLayout == 4 and row(layout,"PlayerFrame").anchorInfo.offsetX == -300)
end
row(modern,"FocusFrame").anchorInfo = anchor("BOTTOMLEFT","UIParent","BOTTOM",520,265)
returnToBlizzard(true)
returnToBlizzard(false)
print("PASS: DPP to Blizzard default anchors, Edit Mode exit and restore on both sides")

-- A direct preset selection has no geometry event. Even with no outstanding
-- Player/chat translations, the editor can reset the two independent roots.
reset()
Enum.EditModePresetLayouts = {Modern=0}
add(72,nil,"RaidWarningFrame",800,100,"TOP","UIParent","TOP",0,-182)
system.LossOfControl, system.LootFrame = 73, 74
add(73,nil,"LossOfControlFrame",256,58,"CENTER","UIParent","CENTER",0,0)
add(74,nil,"LootFrame",220,290,"TOPLEFT","UIParent","TOPLEFT",16,-116)
local function instrument(f,p,x,y)
    function f:GetPoint() return p,UIParent,p,x,y end
    function f:GetParent() return UIParent end
    function f:GetNumPoints() return 1 end
    function f:IsForbidden() return false end
    f.IsUserPlaced,f.IsProtected=f.IsForbidden,f.IsForbidden
    function f:SetPoint(pt,parent,relative,nx,ny)
        assert(pt==p and parent==UIParent and relative==pt)
        x,y=nx,ny
    end
    return function() return x end
end
local locX=instrument(LossOfControlFrame,"CENTER",0,0)
local lootX=instrument(LootFrame,"TOPLEFT",16,-116)
LootFrameMixin={Open=function() end}
LootFrame.Open,LootFrame.isOpen,LootFrame.IsShown=LootFrameMixin.Open,true,function() return true end
local cursor=false
GetCVarBool=function(key) assert(key=="lootUnderMouse"); return cursor end
local warningX,warningY=0,-182
function RaidWarningFrame:GetPoint() return "TOP",UIParent,"TOP",warningX,warningY end
function RaidWarningFrame:GetParent() return UIParent end
function RaidWarningFrame:GetNumPoints() return 1 end
function RaidWarningFrame:IsForbidden() return false end
RaidWarningFrame.IsUserPlaced,RaidWarningFrame.IsProtected=RaidWarningFrame.IsForbidden,RaidWarningFrame.IsForbidden
function RaidWarningFrame:SetPoint(point,parent,relative,x,y)
    assert(point=="TOP" and parent==UIParent and relative==point)
    warningX,warningY=x,y
end
metrics.isSpanned, metrics.topologyStatus = true, "READY"
EditModeManagerFrame.IsActiveLayoutPreset = function() return true end
EditModeManagerFrame.GetActiveLayoutInfo = function() return modern end
addon.HUDCompatibility = {HasCustomActionBarAddon=function() return false end}
local reviews = 0
addon.HUD = {PositionForeverCenteredRoots=function(_, view, names, preview)
    assert(view == nil and preview and #names==2)
    assert(names[1]=="PersonalResourceDisplayFrame" and names[2]=="ExternalDefensivesFrame")
    reviews = reviews + 1
end}
onHide(EditModeManagerFrame)
assert(reviews==1, "missed native resource preview after editor exit")
main:RefreshModernRoots()
assert(reviews==2, "missed direct Modern selection")
assert(math.abs(warningX-(metrics.gameLeft+metrics.gameRight-UIParent:GetWidth())/2)<.01 and warningY==-182,
    "Modern raid warning is still centered on the span")
assert(close(locX(),warningX),"Modern loss of control must follow the game centre")
local ok,why=main:CreateOrUpdateEditModeLayout({repairFrameName="LossOfControlFrame"})
assert(not ok and why=="repair-system" and saves==0)
local function loot()
    main:FitModernLoot()
    return lootX()
end
local expected=16+metrics.gameLeft
assert(close(loot(),expected) and close(loot(),expected),"stock loot anchor must fit once")
main:RefreshModernRoots()
assert(close(lootX(),expected), "a HUD refresh released the open loot window")
LootFrame:SetPoint("TOPLEFT",UIParent,"TOPLEFT",16,-116)
cursor=true
assert(loot()==16)
cursor=false
assert(close(loot(),expected),"native second loot open lost the fit")
LootFrame:SetPoint("TOPLEFT",UIParent,"TOPLEFT",37,-116)
assert(loot()==37)
warningX=11
metrics.isSpanned = false
main:RefreshModernRoots()
assert(warningX==11,"overwrote an independent raid warning edit")
assert(close(locX(),0) and lootX()==37, "loss of control release or independent loot edit lost")
assert(reviews==3 and saves==0, "unexpected single-screen resource translation or save")
print("PASS: Direct Modern selection and native resource review")

-- Re-enabling a reviewed suite can leave the Modern preset active. It
-- supplies its own bars, but the remaining native defaults still move.
metrics.isSpanned, warningX = true, 0
addon.HUDCompatibility.HasCustomActionBarAddon=function() return true end
local permit=false
addon.Bridges={HasRole=function(_,role) return permit and role=="hud.modernPreset" end}
main:RefreshModernRoots()
assert(warningX==0)
permit=true
main:RefreshModernRoots()
assert(math.abs(warningX-(metrics.gameLeft+metrics.gameRight-UIParent:GetWidth())/2)<.01)
metrics.isSpanned=false
main:RefreshModernRoots()
assert(warningX==0 and saves==0)
print("PASS: opted-in provider leaves remaining Modern defaults with Mainhand")

-- Forever 71619. The controller is protected. Its cast bar follows it,
-- and both XP containers follow the status manager rather than UIParent.
do
    reset()
    local preset, controller, combat, statusOwned = true, false, false, false
    style, data.activeLayout, metrics.isSpanned, metrics.companionTopology = 1, 3, true, true
    Enum.EditModePresetLayouts.Gamepad = 2
    EditModeManagerFrame.GetActiveLayoutInfo = function() return pad end
    EditModeManagerFrame.IsActiveLayoutPreset = function() return preset end
    addon.Bridges.HasRole = function(_, role) return controller and role=="hud.controller" end
    addon.HUDCompatibility.IsExternallyOwnedEditModeSystem = function(entry)
        return statusOwned and entry.system == system.StatusTrackingBar
    end
    InCombatLockdown = function() return combat end
    local function root(name, y, protected)
        local f = frame(name, 600, 20)
        _G[name] = f
        f.x, f.y, f.n = 0, y, 0
        function f:GetNumPoints() return 1 end
        function f:GetParent() return UIParent end
        function f:IsForbidden() return false end
        function f:IsUserPlaced() return self.placed end
        function f:IsProtected() return protected end
        function f:CanChangeProtectedState() return not self.blocked end
        function f:GetPoint() return "BOTTOM",UIParent,"BOTTOM",self.x,self.y end
        function f:SetPoint(p,parent,q,x,dy)
            assert(not combat and not self.blocked and p=="BOTTOM" and q==p and parent==UIParent and dy==y)
            self.n, self.x = self.n+1, x
        end
        return f
    end
    local bar, xp = root("GamepadMainActionBarFrame",110,true), root("StatusTrackingBarManager",0,false)
    function MainStatusTrackingBarContainer:GetParent() return xp end
    function MainStatusTrackingBarContainer:IsForbidden() return false end
    frames[30] = {[0]=bar}
    pad.systems = {
        {system=30,isInDefaultPosition=true,anchorInfo=anchor("BOTTOM","UIParent","BOTTOM",0,110)},
        {system=system.StatusTrackingBar,systemIndex=1,isInDefaultPosition=true,
            anchorInfo=anchor("BOTTOM","StatusTrackingBarManager","BOTTOM",0,0)},
    }
    local width = UIParent:GetWidth()/2
    local function check(left, bx, sx)
        metrics.gameLeft, metrics.gameRight = left, left+width
        main:RefreshModernRoots()
        assert(math.abs(bar.x-bx)<.01 and math.abs(xp.x-sx)<.01 and saves==0)
    end
    check(0,-width/2,-width/2)
    check(0,-width/2,-width/2)
    assert(bar.n==1 and xp.n==1)
    combat=true
    check(width,-width/2,-width/2)
    combat=false
    check(width,width/2,width/2)
    check(width/2,0,0)
    controller=true
    check(0,0,0)
    controller, preset=false,false
    check(width,0,0)
    preset, bar.blocked, statusOwned=true,true,true
    check(width,0,0)
    bar.blocked,statusOwned,bar.placed=false,false,true
    check(width,0,width/2)
    bar.placed=false
    check(width,width/2,width/2)
    bar.x, metrics.isSpanned = 91,false
    check(0,91,0)
    print("PASS: stock Gamepad controller and XP roots, both sides, protected frames, edits and restore")
end
