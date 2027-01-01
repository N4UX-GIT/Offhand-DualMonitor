-- Optional Lua 5.1 replay of installed EllesmereUI 10.2 positioning code.
-- The wizard supplies the element sizes. WoW frame iterators, actual icon
-- geometry, asynchronous events and the rendering engine are simulated.
local function loadVendor(dir, suite)
    local env, eui = suite.env, suite.eui
    local function module(folder, file, ns)
        local chunk = assert(loadfile(dir.."/../"..folder.."/"..file..".lua"))
        setfenv(chunk, env)
        chunk(folder, ns)
    end
    local function nop() end
    local function widget() return {} end
    env.CreateFrame = function()
        return {CreateTexture=widget, CreateMaskTexture=widget, CreateFontString=widget,
            SetStatusBarTexture=nop, GetStatusBarTexture=nop, RegisterEvent=nop, SetScript=nop}
    end
    env.getmetatable, env.max, env.min = getmetatable, math.max, math.min
    env.InCombatLockdown = function() return false end
    env.wipe=function(t) for k in pairs(t) do t[k]=nil end return t end
    env.C_Texture,env.CreateColor = {GetAtlasInfo=nop},widget
    env.CopyTable=suite.Copy
    env.GetPhysicalScreenSize = function() return UIParent.pw, UIParent.ph end
    eui.Motion = {setters={}}
    local bars = {_internals={barFrames={}, BAR_CONFIG={}}, EAB={}}
    local units = {_internals={dbSetters={}}}
    local ns = {}
    module("EllesmereUI", "EllesmereUI_PixelPerfect", ns)
    module("EllesmereUI", "EUI_UnlockMode_PointAnchors", ns)
    -- 10.2.5 checks whether a link can place its child before restoring a
    -- saved position. Load just the installed helper, without the UI hooks.
    local file = assert(io.open(dir.."/EUI_UnlockMode.lua", "r"))
    local check = file:read("*a"):match("function EllesmereUI%.UnlockAnchorPlaces%([^\n]-%).-\nend")
    file:close()
    if check then
        env.issecretvalue = function() return false end
        setfenv(assert(loadstring("local ns = ...\n"..check)), env)(ns)
    end
    module("EllesmereUI", "EUI_UnlockMode_Positions", ns)
    module("EllesmereUIActionBars", "EUI_ActionBars_Unlock", bars)
    module("EllesmereUIUnitFrames", "EUI_UnitFrames_Layout", units)
    module("EllesmereUIUnitFrames", "EUI_UnitFrames_StockStyles", units)
    units.UF_BLIZZ=units.UF_ForeverKit()
    local um = {
        BAR_LOOKUP={}, registeredElements={}, movers={}, pendingPositions={}, PP=eui.PP,
        _pendingAnchorKeys={}, MatchH={ChainDrivenToBar=function() return false end},
        GetAnchorDB=function() return env.EllesmereUIDB.unlockAnchors end,
        GetAnchorInfo=function(key) return env.EllesmereUIDB.unlockAnchors[key] end,
        GetBarGrowDirActual=function(key)
            local cfg = bars.EAB.db.profile.bars[key]
            return cfg and (cfg.growDirection or "up"):upper() or "CENTER"
        end,
        ScheduleAnchorBatch=nop,
    }
    eui.IsScreenEdgeKey=function(k) return k=="SCREEN_BOTTOM" or k=="SCREEN_RIGHT" end
    eui.ClearFramePoints=function(f) f:ClearAllPoints() end
    eui.SetFramePoint=function(f,...) f:SetPoint(...) end
    ns.unlockParts.Positions(um)
    eui.GetActiveProfileName=function() return env.EllesmereUIDB.activeProfile end
    eui.GetActiveProfileData=function() return env.EllesmereUIDB.profiles[eui.GetActiveProfileName()] end
    local vendor = {elements=um.registeredElements}
    function vendor:unlock(active)
        um.isUnlocked,eui._unlockActive=active,active
        if not active then env.wipe(um.pendingPositions) end
    end
    function vendor:activate(v)
        env.UIParent,env.EllesmereUIDB = UIParent,v.db
        eui._unlockRegisteredElements = self.elements
        bars.EAB.db={profile=v.profile.addons.EllesmereUIActionBars}
        eui._abBarPositions = bars.EAB.db.profile.barPositions
        eui._abBarKeys = {}
        self.stock = v.st.style=="forever"
        for _,set in ipairs(units._internals.dbSetters) do set({profile=v.profile.addons.EllesmereUIUnitFrames}) end
        for key in pairs(self.elements) do self.elements[key]=nil end
        for key in pairs(bars._internals.barFrames) do bars._internals.barFrames[key]=nil end
        for i in pairs(bars._internals.BAR_CONFIG) do bars._internals.BAR_CONFIG[i]=nil end
    end
    function vendor:register(frame, position, kind)
        local key=frame.key
        self.elements[key] = {getFrame=function() return frame end, isHidden=function() return frame.edge end,
            savePosition=function() error("unexpected vendor profile write") end}
        if kind=="bar" then
            local cfg=bars._internals.BAR_CONFIG
            cfg[#cfg+1]={key=key}
            bars._internals.barFrames[key]=frame
            eui._abBarKeys[key]=true
            self.elements[key].loadPosition=function() return bars.EAB:ConvertEdgeToCenter(key, position) end
        elseif position then
            self.elements[key].loadPosition=function() return position end
            if self.stock and kind=="unit" then
                -- PointAnchors uses the visible bounds in a padded stock frame.
                local kit=units.UF_BLIZZ[units.UF_BlizzKind(key=="boss" and "boss1" or key)]
                frame.w,frame.h=kit.w,kit.h
                local p=kit.vis
                self.elements[key].getInsets=function() return p.l,p.r,p.t,p.b end
            end
        end
    end
    function vendor:restore(frames)
        eui.PP.RefreshPhysical()
        eui.PP.mult=eui.PP.perfect/UIParent:GetEffectiveScale()
        bars._internals.RestoreBarPositions()
        for key,f in pairs(frames) do
            if f.kind=="unit" then units._internals.ApplyFramePosition(f,key) end
            -- The central pass follows the module restore and applies the
            -- bar's actual grow direction, e.g. BOTTOM relative to CENTER.
            um.ApplyCenterPosition(key,self.elements[key].loadPosition())
        end
        eui.ReapplyAllUnlockAnchors()
    end
    function vendor:flush()
        -- An anchor batch can enqueue a later pass while propagating.
        for n=1,20 do
            local pending=um._pendingAnchorKeys
            if not next(pending) then return end
            um._pendingAnchorKeys={}
            for k in pairs(pending) do um.PropagateAnchorChain(k) end
        end
        error("vendor did not settle after 20 anchor batches")
    end
    return vendor
end
return loadVendor
