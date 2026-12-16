local function frame(left,bottom,width,height,scale)
    return {GetEffectiveScale=function() return scale or 1 end,
        GetRect=function() return left,bottom,width,height end}
end
UIParent=frame(0,0,4000,1400)
UIParent.GetWidth=function() return 4000 end
UIParent.GetHeight=function() return 1400 end
Enum={EditModeSystem={ActionBar=0,Minimap=1,UnitFrame=2},EditModeActionBarSystemIndices={MainBar=1},
    EditModeUnitFrameSystemIndices={Player=1,Target=2,Focus=3}}
InCombatLockdown=function() return false end
local context={rect={left=2000,right=4000,bottom=0,top=1400,width=2000,height=1400,screenWidth=4000,screenHeight=1400},
    source={systems={}},generated={systems={}}}
local addon={isForever=true,db={enabled=true},Mainhand={GetHUDTransferSource=function() return context end}}
local apiState,dependency='disabled',false
C_AddOns={GetAddOnInfo=function(name) if apiState~='missing' then return name,name,nil,false,apiState=='incarnation-disabled' and 'DISABLED' or nil end end,
    GetAddOnEnableState=function(name) return (apiState=='disabled' or dependency and name=='EllesmereUI') and 0 or 2 end,
    GetAddOnDependencies=function() if dependency then return 'EllesmereUI' end end,
    IsAddOnLoaded=function() return apiState=='loaded' end}
local elements={}
local specKey='262'
local spec={assignedSpells={keep=123},trackedBuffBars={bars={{group=1},{group=1}}},tbbPositions={['9']={x=99}}}
EllesmereUIDB={spellAssignments={profiles={Default={specProfiles={['262']=spec,['263']={untouched=true}}}}}}
local payload
EllesmereUI={_unlockRegisteredElements=elements,IsUnlockAnchored=function() return false end,
    GetActiveProfileName=function() return 'Default' end,GetActiveProfileData=function() return {} end,
    GetProfileKeys=function() return {} end,EncodePayload=function(p) payload=p;return 'encoded' end,
    ImportProfileInteractive=function() return true end,
    SnapshotAllAddons=function() return {addons={EllesmereUICooldownManager={style='keep'},EllesmereUIResourceBars={castBar={enabled=true}}}} end,
    _ModuleNS={EllesmereUICooldownManager={GetActiveSpecKey=function() return specKey end,
        GetTrackedBuffBars=function() return spec.trackedBuffBars end,TBBBarGroupID=function(cfg) return cfg.group end}}}
dofile('tests/support/core-bridges.lua').Load(addon,{"Bridges/Shared/HUDGeometry.lua", "Bridges/Shared/HUDPreview.lua", 'Bridges/EllesmereUI/Layout.lua'})
local transfer=addon.HUDTransfer
local rows=transfer:Preview('fit')
assert(rows[1].reason=='ELLESMERE_HUD_ENABLE_MODULE' and rows[1].reasonArgs[1]=='EllesmereUIActionBars')
apiState='missing';assert(transfer:Preview('fit')[1].reason=='ELLESMERE_HUD_INSTALL_MODULE')
apiState='enabled';assert(transfer:Preview('fit')[1].reason=='ELLESMERE_HUD_RELOAD_MODULE')
apiState='incarnation-disabled';assert(transfer:Preview('fit')[1].reason=='ELLESMERE_HUD_ENABLE_MODULE',
    'the current loader reason must override another character/incarnation enable scope')
apiState='enabled'
dependency=true;rows=transfer:Preview('fit');assert(rows[1].reasonArgs[1]=='EllesmereUI')
dependency=false;apiState='loaded';assert(transfer:Preview('fit')[1].reason=='ELLESMERE_HUD_CHECK_MODULE')
local function element(key,left,bottom,w,h,scale,hidden)
    elements[key]={label=key,getFrame=function() return frame(left,bottom,w,h,scale) end,isHidden=function() return hidden end}
end
element('CDM_cooldowns',1900,200,200,40,.8)
element('CDM_utility',1950,150,100,40,1)
element('ERB_CastBar',1900,500,240,20,1)
element('TBB_1',1900,100,300,24,1)
element('TBB_2',1900,72,300,24,1,true)
local byKey={}
rows=transfer:Preview('ellesmere')
for _,row in ipairs(rows)do byKey[row.map.key]=row end
assert(byKey.CDM_cooldowns.position and byKey.ERB_CastBar.position and byKey.TBB_1.position)
assert(not byKey.TBB_2,'a grouped child must not get an independent row')
assert(byKey.TBB_1.groupProposed.height==52,'fit the complete tracking group')
assert(byKey.TBB_1.groupProposed.left >= context.rect.left + 8,'new placements need a seam inset')
local selected={byKey.CDM_cooldowns,byKey.ERB_CastBar,byKey.TBB_1}
assert(transfer:OpenImport(selected))
assert(payload.data.partialImport and payload.data.layoutExcluded and payload.data.overridesExcluded)
assert(payload.data.addons.EllesmereUICooldownManager.style=='keep')
assert(payload.data.addons.EllesmereUIResourceBars.castBar.enabled)
assert(payload.data.cdmSpells['262'].assignedSpells.keep==123)
assert(payload.data.cdmSpells['262'].tbbPositions['9'].x==99)
assert(payload.data.cdmSpells['262'].tbbPositions['1'].x==payload.data.cdmSpells['262'].tbbPositions['2'].x)
assert(not spec.tbbPositions['1'] and spec.assignedSpells.keep==123,'active spell store must remain untouched')
specKey='263';assert(not transfer:OpenImport(selected),'reject a stale tracking-bar spec')
element('CDM_cooldowns',2200,200,200,40,1)
for _,row in ipairs(transfer:Preview('ellesmere'))do
    if row.map.key=='CDM_cooldowns' then assert(row.reason=='ELLESMERE_HUD_KEEP' and not row.position,
        'repeating the transfer must preserve an EUI-only bar already inside Mainhand') end
end
local empty=frame(nil,nil,100,40,1)
empty.GetWidth=function() return 100 end;empty.GetHeight=function() return 40 end
empty.GetPoint=function() return 'CENTER',UIParent,'CENTER',0,-200 end
elements.CDM_empty={label='Empty cooldowns',getFrame=function() return empty end}
for _,row in ipairs(transfer:Preview('fit'))do
    if row.map.key=='CDM_empty' then assert(row.current.left==1950 and row.position,
        'empty cooldown movers must resolve their public UIParent anchor') end
end

do
    Enum.EditModeSystem.CooldownViewer=20
    Enum.EditModeSystem.CastBar=1
    Enum.EditModeCooldownViewerSystemIndices={Essential=1,Utility=2,BuffIcon=3,BuffBar=4}
    Enum.EditModeActionBarSystemIndices.StanceBar=11
    Enum.EditModeActionBarSystemIndices.PetActionBar=12
    Enum.EditModeUnitFrameSystemIndices.Party=4
    Enum.EditModeUnitFrameSystemIndices.Raid=5
    Enum.EditModeUnitFrameSystemIndices.Boss=6

    local savedSource,savedGenerated,savedSnapshot=context.source,context.generated,EllesmereUI.SnapshotAllAddons
    -- Place EllesmereUI frames near Mainhand's left half (x=2100 inside 2000..4000) so
    -- Copy Offhand to EllesmereUI must use Blizzard Edit Mode coordinates rather than
    -- fitFallback's Fits() shortcut.
    element('CDM_cooldowns',2100,200,200,40,1)
    element('CDM_utility',2100,150,100,40,1)
    element('CDM_buffs',2100,250,150,40,1)
    element('ERB_CastBar',2100,300,240,20,1)
    element('TBB_1',2100,100,300,24,1)
    element('StanceBar',2100,120,180,32,1)
    element('PetBar',2100,120,260,32,1)
    element('boss',2100,400,180,180,1)
    element('RF_PartyFrames',200,600,220,180,1)
    element('RF_RaidFrames',300,500,360,240,1)
    element('ECHAT_BNToast',765,450,250,60,1)
    MicroMenuContainer=frame(2900,10,200,40,1)
    MicroMenuContainer.IsVisible=function() return true end
    MicroMenuContainer.GetWidth=function() return 200 end
    MicroMenuContainer.GetHeight=function() return 40 end

    local function sys(kind,idx,pt,rpt,rel,x,y)
        return {system=kind,systemIndex=idx,anchorInfo={point=pt,relativePoint=rpt,relativeTo=rel,offsetX=x,offsetY=y}}
    end
    context.generated={layoutName='Offhand Main',systems={}}
    context.transferLayout={systems={
        sys(20,1,'BOTTOM','BOTTOM','UIParent',1000,315),
        sys(20,2,'BOTTOM','BOTTOM','UIParent',1000,245),
        sys(20,3,'BOTTOM','BOTTOM','UIParent',1000,375),
        sys(20,4,'BOTTOMRIGHT','BOTTOMRIGHT','UIParent',-120,445),
        sys(1,nil,'TOPLEFT','BOTTOMLEFT','MicroMenuContainer',-200,200),
        sys(0,11,'BOTTOMLEFT','BOTTOMLEFT','MicroMenuContainer',-300,144),
        sys(0,12,'TOPLEFT','BOTTOMLEFT','MicroMenuContainer',-300,174),
        sys(2,4,'TOPLEFT','BOTTOMLEFT','UIParent',2024,1220),
        sys(2,5,'TOPLEFT','BOTTOMLEFT','UIParent',2024,1220),
        sys(2,6,'RIGHT','RIGHT','UIParent',0,-200),
    }}
    context.generatedActive=true
    EllesmereUI.SnapshotAllAddons=function()
        return {addons={
            EllesmereUIActionBars={},
            EllesmereUIUnitFrames={},
            EllesmereUICooldownManager={style='keep'},
            EllesmereUIResourceBars={castBar={enabled=true}},
            EllesmereUIRaidFrames={keep=true},
            EllesmereUIChat={chat={keep=true}},
        }}
    end

    local mapped={}
    for _,row in ipairs(transfer:Preview('ellesmere'))do mapped[row.map.key]=row end
    assert(mapped.CDM_cooldowns.position and math.abs(mapped.CDM_cooldowns.proposed.left-(3000-100))<1,
        'CDM_cooldowns must project to Edit Mode Mainhand center instead of fitFallback keep')
    assert(mapped.CDM_utility.position and math.abs(mapped.CDM_utility.proposed.left-(3000-50))<1,
        'CDM_utility must map to Edit Mode Utility coordinates')
    assert(mapped.CDM_buffs.position and math.abs(mapped.CDM_buffs.proposed.left-(3000-75))<1,
        'CDM_buffs must map to Edit Mode BuffIcon coordinates')
    assert(mapped.TBB_1.position and mapped.TBB_1.position.relPoint=='BOTTOMRIGHT'
        and mapped.TBB_1.position.x==-120 and mapped.TBB_1.proposed.left > context.rect.left,
        'TBB_1 must map to Edit Mode BuffBar coordinates')
    assert(mapped.ERB_CastBar.position and mapped.ERB_CastBar.position.x==2700,
        'ERB_CastBar must resolve MicroMenuContainer-relative CastBar coordinates')
    assert(mapped.StanceBar.position and mapped.StanceBar.position.x==2600
        and mapped.PetBar.position and mapped.PetBar.position.x==2600,
        'StanceBar and PetBar must resolve MicroMenuContainer-relative coordinates')
    assert(mapped.boss.position and mapped.boss.proposed.left+mapped.boss.proposed.width<=context.rect.right+.5,
        'boss unit frame must map to Edit Mode Boss coordinates')
    assert(mapped.RF_PartyFrames.position and mapped.RF_PartyFrames.position.x==2024
        and mapped.RF_RaidFrames.position and mapped.RF_RaidFrames.position.x==2024,
        'Party and Raid frames must map to Edit Mode Mainhand coordinates')
    assert(mapped.ECHAT_BNToast.position and mapped.ECHAT_BNToast.proposed.left>=context.rect.left,
        'BNet Toast on Offhand must move onto Mainhand via fitFallback')

    specKey='262'
    local pick={mapped.RF_PartyFrames,mapped.RF_RaidFrames,mapped.ECHAT_BNToast}
    assert(transfer:OpenImport(pick),'import top-level raid frame keys and BNet Toast chat table')
    assert(payload.data.addons.EllesmereUIRaidFrames.partyUnlockPos.x==2024
        and payload.data.addons.EllesmereUIRaidFrames.unlockPos.x==2024
        and payload.data.addons.EllesmereUIRaidFrames.keep==true,
        'EllesmereUIRaidFrames top-level unlock keys must preserve unrelated profile fields')
    assert(payload.data.addons.EllesmereUIChat.chat.toastPosition
        and payload.data.addons.EllesmereUIChat.chat.keep==true,
        'EllesmereUIChat.chat.toastPosition must preserve unrelated chat settings')

    context.source,context.generated,EllesmereUI.SnapshotAllAddons=savedSource,savedGenerated,savedSnapshot
    context.transferLayout,context.generatedActive,MicroMenuContainer=nil,nil,nil
end

do
    local savedImport = EllesmereUI.ImportProfileInteractive
    local savedProfile = EllesmereUI.GetActiveProfileName
    local savedSnapshot = EllesmereUI.SnapshotAllAddons
    local activeProfile = 'Main'
    local importCalls, rootSaveCalls, rootApplyCalls = 0, 0, 0
    local savedX, savedY, savedPoint, savedRelPoint, importOpts
    EllesmereUI.GetActiveProfileName = function() return activeProfile end
    EllesmereUI.SnapshotAllAddons = function()
        return {addons = {EllesmereUIMinimap = {minimap = {enabled = true}}}}
    end
    EllesmereUI.ImportProfileInteractive = function(opts)
        importCalls = importCalls + 1
        importOpts = opts
        return true
    end
    elements.EBS_ShardTransfer = {
        label = 'World Refresh Timer',
        getFrame = function() return frame(800, 600, 250, 50, 1) end,
        isHidden = function() return false end,
        savePos = function(_, pt, rpt, x, y)
            rootSaveCalls = rootSaveCalls + 1
            savedPoint, savedRelPoint, savedX, savedY = pt, rpt, x, y
        end,
        applyPos = function() rootApplyCalls = rootApplyCalls + 1 end,
    }
    elements.EBS_Minimap = {
        label = 'Minimap',
        getFrame = function() return frame(500, 500, 198, 198, 1) end,
        isHidden = function() return false end,
    }

    local fitByKey, copyByKey = {}, {}
    for _, row in ipairs(transfer:Preview('fit')) do fitByKey[row.map.key] = row end
    for _, row in ipairs(transfer:Preview('ellesmere')) do copyByKey[row.map.key] = row end
    for label, row in pairs({fit = fitByKey.EBS_ShardTransfer, ellesmere = copyByKey.EBS_ShardTransfer}) do
        assert(row and row.position and row.position.point == 'CENTER' and row.position.relPoint == 'CENTER',
            label .. ' must store EBS_ShardTransfer as CENTER/CENTER')
        assert(row.proposed.left >= context.rect.left + 8 + 29 and row.groupProposed.left >= context.rect.left + 8,
            label .. ' must keep the 29-unit minimize button inside Mainhand')
        local expectedCX = row.proposed.left + 125 - context.rect.screenWidth / 2
        local expectedCY = row.proposed.bottom + 25 - context.rect.screenHeight / 2
        assert(math.abs(row.position.x - expectedCX) < 0.01 and math.abs(row.position.y - expectedCY) < 0.01,
            label .. ' CENTER offset must match proposed box')
    end

    assert(transfer:OpenImport({fitByKey.EBS_Minimap, fitByKey.EBS_ShardTransfer}))
    assert(importCalls == 1 and rootSaveCalls == 0 and rootApplyCalls == 0,
        'combined import must not apply shardTransferPos before profile import completes')
    importOpts.callback(true)
    assert(rootSaveCalls == 0 and rootApplyCalls == 0,
        'inactive import completion must not mutate shardTransferPos')
    activeProfile = 'OffhandImport'
    importOpts.callback(true)
    assert(rootSaveCalls == 1 and rootApplyCalls == 1 and savedPoint == 'CENTER' and savedRelPoint == 'CENTER',
        'activated new profile must apply shardTransferPos onto the new profile')

    local doneResult
    assert(transfer:OpenImport({copyByKey.EBS_ShardTransfer}, function(res) doneResult = res end))
    assert(importCalls == 1 and rootSaveCalls == 2 and rootApplyCalls == 2 and doneResult == 'applied',
        'standalone EBS_ShardTransfer must apply directly without opening profile importer')

    elements.EBS_ShardTransfer, elements.EBS_Minimap = nil, nil
    EllesmereUI.ImportProfileInteractive = savedImport
    EllesmereUI.GetActiveProfileName = savedProfile
    EllesmereUI.SnapshotAllAddons = savedSnapshot
end

print('PASS: EUI dependency guidance, CDM/cast coverage, tracking group fit and isolated full-spec import')
