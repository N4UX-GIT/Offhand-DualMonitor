-- Lua 5.1, from the checkout root
-- lua scripts/test-ellesmere-layouts.lua 'C:/Games/World of Warcraft/_forever_/Interface/AddOns/EllesmereUI'
-- Runs the installed layout resolver and Finish path, with isolated mock
-- profiles. There is no client, no actual /reload and no disk persistence.
local suite = dofile("tests/support/ellesmere-layouts.lua").Load(arg[1])
local snapshot, same = suite.Copy, suite.Same
local function near(a,b) return math.abs(a-b)<=.501 end

local function checkSaved(sample,rect)
    local w,h = rect.width,rect.height
    local anchors = sample.db.unlockAnchors
    assert(sample.applied and sample.plan and sample.plan.set.id==sample.effectiveID)
    assert(sample.modern==(sample.effectiveID=="foreverclassic"))
    for _, key in ipairs(sample.plan.order) do
        local element = sample.plan.el[key]
        local r,pos = element.rect,sample.positions[key]
        local bw,bh = r.r-r.l,r.t-r.b
        if key=="boss" then
            local units = sample.st.style=="eui" and suite.sets.EUI_UF or suite.sets.STOCK_UF
            bh = units.bossFrame[2]
        end
        local actual = suite.layout.StoredRect(pos,bw,bh,w,h)
        assert(near(actual.l,r.l) and near(actual.t,r.t),key.." saved point differs from wizard")
        assert(same(anchors[key],element.anchor),key.." saved link differs from wizard")
        if anchors[key] then
            local target = anchors[key].target
            assert(sample.positions[target] or target=="SCREEN_BOTTOM" or target=="SCREEN_RIGHT",
                key.." orphaned link to "..tostring(target))
        end
    end
    if sample.effectiveID=="foreverclassic" then
        assert(anchors.MainBar.target=="SCREEN_BOTTOM" and anchors.Bar4.target=="SCREEN_RIGHT")
        assert(anchors.player.target=="SCREEN_BOTTOM" and anchors.target.target=="player")
        assert(anchors.CDM_utility.target=="SCREEN_BOTTOM" and anchors.Bar3.target=="Bar2")
    end
end

local count,offered,falls,nonfits,editChecks = 0,0,0,0,0
local function checkSpan(rect,scale)
    for _,look in ipairs({"forever","eui"}) do
        local classic
        for _,id in ipairs(suite.ids) do
            local v = suite:Apply(id,rect.width,rect.height,look,{scale=scale})
            count = count+1
            checkSaved(v,rect)
            if id=="classic" then classic=snapshot(v.db) end
            if v.effectiveID~=id then
                assert(id=="foreverclassic" and v.effectiveID=="classic")
                local requested = suite.layout.Resolve(id,v.st)
                assert(not suite.sets.OfferedOn(id,look,requested),"unexpected fallback")
                falls = falls+1
            else
                offered=offered+1
            end
            if not v.plan.fits then
                -- 10.2 offers Healer Hub even at widths where its stock pet
                -- bar crosses the left edge. Count this as a vendor non-fit.
                assert(id=="healer" and look=="forever" and v.plan.el.PetBar.rect.l<0)
                nonfits=nonfits+1
            end
            local before = snapshot(v.db)
            local resumed = suite:Apply("editmode",rect.width,rect.height,look,{db=v.db,resume=true,scale=scale})
            assert(not resumed.applied and not resumed.plan and same(before,resumed.db),"resume changed layout")
            editChecks=editChecks+1
        end
        -- First install keeps the captured spots. New Profile has no
        -- capture and turns the Edit Mode selection into Classic Center.
        local fresh = suite:Apply("editmode",rect.width,rect.height,look,{scale=scale})
        local ab = fresh.profile.addons.EllesmereUIActionBars
        assert(not fresh.applied and not fresh.plan and ab.foreverHideEndCaps and not ab.barPositions)
        local new = suite:Apply("editmode",rect.width,rect.height,look,{newProfile=true,scale=scale})
        assert(new.effectiveID=="classic" and same(new.db,classic),"new profile did not use Classic Center")
        editChecks=editChecks+2
    end
end
local spans=0
suite:EachSpan(function(rect,scale,label)
    local ok,reason=pcall(checkSpan,rect,scale)
    assert(ok,label.." "..tostring(reason))
    spans=spans+1
end)
print(("PASS: EUI wizard, %d spans, %d selections, %d as selected, %d vendor fallbacks, %d Edit Mode checks")
    :format(spans,count,offered,falls,editChecks))
print(("Vendor results outside Mainhand before bridge placement: %d stock Healer Hub pet bars"):format(nonfits))
assert(spans==1128 and count==11280 and editChecks==15792 and falls==280 and nonfits==140,"vendor outcomes changed")
