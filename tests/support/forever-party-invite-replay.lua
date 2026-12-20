-- Offline only. The runner pins the three Forever source files. Frame,
-- button, timer and network methods below are Lua doubles, outside WoW.
return function(fixture)
    local function noop() end
    local function no() return false end
    local function section(path, start, stop)
        local f = assert(io.open(path, "rb"))
        local text = f:read("*a")
        f:close()
        local first = assert(text:find(start, 1, true))
        local last = assert(text:find(stop, first, true))
        return text:sub(first, last-1)
    end

    C_Glue, EventRegistry = {IsOnGlueScreen=no}, {RegisterCallback=noop,RegisterForOnUpdate=noop}
    CreateFrame = function()
        return {SetForbidden=noop, SetScript=function(self, _, fn) self.onAttribute = fn end,
            SetAttribute=function(self, ...) self:onAttribute(...) end}
    end
    CreateFromMixins = function() return {OnLoad=noop,GenerateCallbackEvents=noop,TriggerEvent=noop} end
    SecureTypes = {CreateSecureMap=function() return {} end}
    CreateCounter = function(n) return function() n=n+1; return n end end
    tInsertUnique = function(t,dialog)
        for _,d in ipairs(t) do if d==dialog then return end end
        table.insert(t,dialog)
        return #t
    end
    ipairs_reverse = function(t)
        local n=#t+1
        return function() n=n-1; if n>0 then return n,t[n] end end
    end
    InCinematic, PlaySound, FlashClientIcon, WillAcceptInviteRemoveQueues = no, noop, noop, no
    InputUtil = {IsMKBUIEnabled=function() return true end}
    GetAppropriateTopLevelParent = function() return UIParent end
    SOUNDKIT, GameEvent, INVITATION = {IG_PLAYER_INVITE=1}, {}, "%s"
    ACCEPT,DECLINE="Accept","Decline"
    timeFormatter={Format=function(_, n) return tostring(n) end}
    local accepts,declines=0,0
    AcceptGroup=function() accepts=accepts+1 end
    DeclineGroup=function() declines=declines+1 end
    C_Timer.NewTicker=function(_,func) return {Cancel=noop, fire=func} end
    assert(loadfile(arg[2]))()
    assert(loadstring(section(arg[3],"local function SetLockDeclineTimeText","local function UpdateQuestAcceptLogFullButton")
        ..section(arg[3],'StaticPopupDialogs["PARTY_INVITE"] =','StaticPopupDialogs["CHAT_CHANNEL_INVITE"] ='), "@"..arg[3]))()
    assert(loadstring(section(arg[4],"function GameEvent.HandlePartyInviteRequest","function GameEvent.HandleMirrorTimerStart"),
        "@"..arg[4]))()
    StaticPopupDialogs.TEST_OTHER = {}
    local native = false
    for id,d in ipairs({StaticPopup1, StaticPopup2}) do
        local decline = {GetText=function() return DECLINE end, SetText=noop,
            Disable=function(self) self.enabled=false end, Enable=function(self) self.enabled=true end}
        d.GetButton2 = function() return decline end
        d.GetID = function() return id end
        d.IsVisible = d.IsShown
        d.GetEditBox,d.Resize,d.Raise,d.SetFrameStrata,d.Init,d.SetWindow = noop,noop,noop,noop,noop,noop
        d.SetParent = function(self,p) self.parent=p end
        d.Show = function(self) assert(native); self.shown=true; StaticPopup_OnShow(self) end
        d.Hide = function(self)
            assert(native)
            if self.shown then self.shown=false; StaticPopup_OnHide(self) end
        end
        d.allowCombatPlacement = true
        StaticPopup_AddDialog(d)
    end
    fixture.hud:HookMainhandTransientFrames()
    local function dispatch(fn,...)
        native=true
        fn(...)
        native=false
    end
    local cases = 0
    for _,layout in ipairs({{4480,1440,0,2560,1440},{4480,1440,1920,4480,1440},
            {3000,1920,0,1920,1080},{3000,1920,1080,3000,1080}}) do
        for _,scale in ipairs({.56,.62,.65}) do
            local k=768/layout[2]/scale
            local m=fixture.metrics
            UIParent.GetWidth=function() return layout[1]*k end
            UIParent.GetHeight=function() return layout[2]*k end
            UIParent.GetEffectiveScale=function() return scale end
            m.gameLeft,m.gameRight,m.gameTop=layout[3]*k,layout[4]*k,layout[5]*k
            StaticPopup1.scale,StaticPopup2.scale=scale,scale
            for _,mode in ipairs({"combat","enter","reset","stack"}) do
                for _,button in ipairs({1,2,0}) do
                    local a,b=accepts,declines
                    fixture.setCombat(mode~="enter")
                    if mode=="stack" then dispatch(StaticPopup_Show,"TEST_OTHER") end
                    dispatch(GameEvent.HandlePartyInviteRequest,nil,"PARTY_INVITE_REQUEST","Guest")
                    local invite = assert(StaticPopup_FindVisible("PARTY_INVITE"))
                    local root=StaticPopup1
                    local function check()
                        local p=root.points[1]
                        assert(invite:IsShown() and p[3]=="BOTTOMLEFT" and p[2]==UIParent and p[1]=="TOP"
                            and math.abs(p[4]-(m.gameLeft+m.gameRight)/2)<.01
                            and math.abs(p[5]-(m.gameTop-135))<.01,mode.." wrong stock root")
                        if invite~=root then assert(invite.points[1][2]==root and invite.points[1][3]=="BOTTOM") end
                        assert(accepts==a and declines==b, "unexpected response")
                    end
                    check()
                    if mode=="enter" then fixture.setCombat(true) end
                    if mode=="reset" then root.points={{"TOP",UIParent,"TOP",0,-135}} end
                    fixture.flush()
                    check()
                    assert(not invite:GetButton2().enabled)
                    invite.ticker.fire()
                    assert(invite:GetButton2().enabled)
                    check()
                    if button==0 then dispatch(StaticPopup_OnUpdate,invite,61)
                    else dispatch(StaticPopup_OnClick,invite,button) end
                    assert(not invite:IsShown() and not StaticPopup_FindVisible("PARTY_INVITE"))
                    if button==1 then assert(accepts==a+1 and declines==b)
                    else assert(accepts==a and declines>b) end
                    if mode=="stack" then dispatch(StaticPopup_Hide,"TEST_OTHER") end
                    fixture.flush()
                    fixture.leaveCombat()
                    assert(not invite:IsShown())
                    cases=cases+1
                end
            end
        end
    end
    print("PASS: "..cases.." native party-invite stack cases, simulated combat, response and timeout")
end
