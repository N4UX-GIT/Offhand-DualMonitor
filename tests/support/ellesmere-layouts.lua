-- Optional Lua 5.1 replay. Only the two installed layout files run, in
-- memory with a private _G. No client, account or character files are loaded.
local Suite = {}
Suite.__index = Suite

function Suite.Copy(t)
    if type(t)~="table" then return t end
    local out={}
    for k,v in pairs(t) do out[k]=Suite.Copy(v) end
    return out
end

function Suite.Same(a,b)
    if type(a)~="table" or type(b)~="table" then return a==b end
    for k,v in pairs(a) do if not Suite.Same(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
Suite.ids={"foreverclassic","classic","healer","lowprofile","wide"}

function Suite.Load(dir)
    assert(dir and dir ~= "", "Pass the path to the EllesmereUI addon folder")
    local wizard = {PickedEui=function(st) return st.style=="eui" end}
    function wizard.Register(step) if step.key == "layout" then wizard.step = step end end
    local eui = {IS_FOREVER=true, _SetupWizard=wizard, L=function(s) return s end,
        CanUseModernEditMode=function() return true end}
    local env = {EllesmereUI=eui, math=math, string=string, table=table, pairs=pairs,
        ipairs=ipairs, type=type, tonumber=tonumber, tostring=tostring, setmetatable=setmetatable,
        pcall=pcall, unpack=unpack, next=next, select=select, assert=assert, error=error}
    env._G = env
    for _, file in ipairs({"EllesmereUI_LayoutSets.lua", "EllesmereUI_SetupWizard_Layout.lua"}) do
        local chunk = assert(loadfile(dir .. "/" .. file))
        setfenv(chunk, env)
        chunk("EllesmereUI")
    end
    local suite = setmetatable({eui=eui, env=env, sets=assert(eui._LayoutSets),
        layout=assert(wizard._Layout), step=assert(wizard.step)},Suite)
    -- Capture the actual resolver result used by Finish, including fallback
    -- if Forever Classic does not fit. Do not infer it from the requested ID.
    local resolve = suite.sets.Resolve
    suite.sets.Resolve = function(id, ...)
        suite.effectiveID = id
        suite.plan = resolve(id, ...)
        return suite.plan
    end
    eui.UseModernEditMode = function() suite.modern = true end
    return suite
end

local resources = {ERB_CastBar="castBar", ERB_Health="health", ERB_Power="primary", ERB_ClassResource="secondary"}

-- Read what the wizard wrote, independently of the resolver's proposed rect.
-- The meter and raid keys use nested saves, the stance point can be LEFT,
-- and the boss position is the top unit, not the centre of the entire group.
local function savedPosition(key, p)
    if p.barPositions then return p.barPositions[key] end
    if p.positions then return p.positions[key] end
    if p.cdmBarPositions then return p.cdmBarPositions[key:sub(5)] end
    if resources[key] then return p[resources[key]].unlockPos end
    if key=="RF_RaidFrames" then return p.unlockPos end
    if key=="RF_PartyFrames" then return p.partyUnlockPos end
    if key=="EDM_Win1" then return p.dm.windows[1].position end
    if key=="ECHAT_MainChat" then return p.chat.chatPosition end
    if key=="EBS_Minimap" then return p.minimap.position end
    if key=="EQT_Tracker" then return p.questTracker.customPos end
end

function Suite:Apply(id, w, h, look, options)
    options = options or {}
    local db = options.db or {activeProfile="Default", profiles={Default={addons={}}}}
    local st = {layout=id, style=look or "forever", modules={EllesmereUIBlizzardSkin=true},
        resume=options.resume, newProfile=options.newProfile}
    for _, folder in ipairs(self.sets.FOLDERS) do st.modules[folder]=true end
    local env = self.env
    env.EllesmereUIDB = db
    env.UIParent = {GetSize=function() return w,h end, GetEffectiveScale=function() return options.scale or .64 end}
    self.modern, self.plan, self.effectiveID = false, nil, nil
    self.eui._unlockRegisteredElements = nil
    local applied = self.layout.Apply(st)
    local profile = db.profiles[db.activeProfile]
    local positions = {}
    for _, key in ipairs(self.plan and self.plan.order or {}) do
        local p = profile.addons[self.sets.KEY_FOLDER[key]]
        positions[key] = assert(savedPosition(key, p), "missing saved position for "..key)
    end
    return {db=db, profile=profile, plan=self.plan, positions=positions, st=st, modern=self.modern,
        effectiveID=self.effectiveID, applied=applied, width=w, height=h}
end

local eachSpan = dofile("tests/support/display-matrix.lua")
function Suite:EachSpan(callback)
    eachSpan(callback)
end

return Suite
