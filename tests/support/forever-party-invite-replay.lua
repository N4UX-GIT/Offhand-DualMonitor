-- Offline only. The runner pins the Forever source files. Frame,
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
    securecallfunction = function(callback, ...) return callback(...) end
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

    -- Exercise the reviewed port dialog through the actual status handler
    -- and stack. Responses are recorded by a Lua double and never leave it.
    assert(loadstring(section(arg[5],"function PVPReadyDialog_OnEvent","PVPReadyDialogMixin = {}"), "@"..arg[5]))()
    InputUtil.IsGamepadUIEnabled=no
    UnitFactionGroup=function() return "Alliance" end
    GetIconForRole=function() return "role" end
    TextureKitConstants={IgnoreAtlasSize=true}
    local ready=fixture.frame()
    PVPReadyDialog=ready
    ready.allowCombatPlacement=true
    ready.IsVisible=ready.IsShown
    ready.GetID=function() return 0 end
    ready.SetParent=function(self,p) self.parent=p end
    ready.SetHeight,ready.SetFrameStrata=noop,noop
    ready.Show=function(self) assert(native); self.shown=true end
    ready.Hide=function(self) assert(native); self.shown=false; PVPReadyDialog_OnHide(self) end
    local widget={Show=noop, Hide=noop, IsShown=function() return true end,
        SetTexCoord=noop, SetTexture=noop, SetText=noop, ClearAllPoints=noop, SetPoint=noop,
        GetParent=function() return ready end, texture={SetAtlas=noop}}
    ready.roleDescription,ready.roleLabel,ready.roleIcon,ready.label=widget,widget,widget,widget
    ready.background,ready.enterButton,ready.leaveButton=widget,widget,widget
    ready.instanceInfo={Show=noop,name=widget,statusText=widget}
    local status,response
    GetBattlefieldStatus=function(index)
        assert(index==2)
        return status,"Warsong Gulch",10,false,false,"BATTLEGROUND","", "DAMAGER"
    end
    AcceptBattlefieldPort=function(index,enter)
        assert(native and index==2 and response==nil)
        response=enter
        return true
    end
    local ports=0
    for _,left in ipairs({0,2560}) do
        local k=768/1440/.7
        UIParent.GetWidth=function() return 5120*k end
        UIParent.GetHeight=function() return 1440*k end
        UIParent.GetEffectiveScale=function() return .7 end
        local m=fixture.metrics
        m.gameLeft,m.gameRight,m.gameTop=left*k,(left+2560)*k,1440*k
        ready.scale,StaticPopup1.scale=.7,.7
        for _,mode in ipairs({"combat","enter","reset","stack","out"}) do
            for _,action in ipairs({"accept","decline","expire"}) do
                status,response="confirm",nil
                fixture.setCombat(mode~="enter" and mode~="out")
                if mode=="stack" then dispatch(StaticPopup_Show,"TEST_OTHER") end
                dispatch(PVPReadyDialog_OnEvent,ready,"UPDATE_BATTLEFIELD_STATUS",2)
                local root=mode=="stack" and StaticPopup1 or ready
                local function check()
                    local p=root.points[1]
                    assert(ready:IsShown() and response==nil and ready.activeIndex==2)
                    assert(p[3]=="BOTTOMLEFT" and math.abs(p[4]/k-(left+1280))<.01
                        and math.abs(p[5]-(m.gameTop-135))<.01,mode.." wrong battleground root")
                    if root~=ready then assert(ready.points[1][2]==root) end
                end
                check()
                if mode=="enter" then fixture.setCombat(true) end
                if mode=="reset" then ready.points={{"TOP",UIParent,"TOP",0,-135}} end
                fixture.flush()
                check()
                if action=="expire" then
                    status="none"
                    dispatch(PVPReadyDialog_OnEvent,ready,"UPDATE_BATTLEFIELD_STATUS",2)
                    assert(response==nil)
                else
                    local button=action=="accept" and PVPReadyDialogEnterButtonMixin or PVPReadyDialogLeaveButtonMixin
                    dispatch(button.OnClick,widget)
                    assert(response==(action=="accept"))
                end
                if mode=="stack" then dispatch(StaticPopup_Hide,"TEST_OTHER") end
                fixture.flush()
                fixture.leaveCombat()
                assert(not ready:IsShown())
                ports=ports+1
            end
        end
    end
    print("PASS: "..ports.." battleground prompt cases with simulated status, combat and port responses")

    -- Leaving before a winner is declared goes through a separate pooled
    -- confirmation. Only a simulated click on Yes may invoke the leave API.
    assert(loadstring(section(arg[6],"function ConfirmOrLeaveBattlefield()", "function ConfirmSurrenderArena()"),
        "@"..arg[6]))()
    local which = "CONFIRM_LEAVE_BATTLEFIELD"
    CONFIRM_LEAVE_BATTLEFIELD, YES, CANCEL = "Leave?", "Yes", "Cancel"
    assert(loadstring(section(arg[7],'StaticPopupDialogs["CONFIRM_LEAVE_BATTLEFIELD"] =',
        'StaticPopupDialogs["PREMADE_SCENARIO_GROUP_SEARCH_DELIST_WARNING"] ='), "@"..arg[7]))()
    local exits, confirmations, rated = 0, 0, false
    GetBattlefieldWinner, IsActiveBattlefieldArena = no, no
    C_PvP={GetPVPActiveRatedMatchDeserterPenalty=no, IsInRatedMatchWithDeserterPenalty=function() return rated end}
    LeaveBattlefield=function() assert(native); exits=exits+1 end
    for _,d in ipairs({StaticPopup1, StaticPopup2}) do
        d.SetText=function(_,text) assert(native and text==CONFIRM_LEAVE_BATTLEFIELD) end
    end
    for _,layout in ipairs({{5120,1440,0},{5120,1440,2560},{4000,2560,0},{4000,2560,1440}}) do
        local k=768/layout[2]/.7
        local m=fixture.metrics
        m.gameLeft,m.gameRight,m.gameTop=layout[3]*k,(layout[3]+2560)*k,1440*k
        UIParent.GetWidth=function() return layout[1]*k end
        UIParent.GetHeight=function() return layout[2]*k end
        StaticPopup1.scale,StaticPopup2.scale=.7,.7
        for _,mode in ipairs({"out","combat","stack","reset"}) do
            for _,button in ipairs({1,2}) do
                local before=exits
                rated=mode=="reset"
                fixture.setCombat(mode=="combat")
                if mode=="stack" then dispatch(StaticPopup_Show,"TEST_OTHER") end
                dispatch(ConfirmOrLeaveBattlefield)
                local dialog=assert(StaticPopup_FindVisible(which))
                local function check()
                    local p=StaticPopup1.points[1]
                    assert(dialog:IsShown() and exits==before and p[3]=="BOTTOMLEFT"
                        and math.abs(p[4]/k-(layout[3]+1280))<.01 and math.abs(p[5]-(m.gameTop-135))<.01,
                        mode.." wrong leave confirmation root")
                    if mode=="stack" then assert(dialog.points[1][2]==StaticPopup1) end
                    assert(StaticPopupDialogs[which].acceptDelay==(rated and 5 or nil))
                end
                check()
                if mode=="reset" then StaticPopup1.points={{"TOP",UIParent,"TOP",0,-135}} end
                fixture.flush()
                check()
                dispatch(StaticPopup_OnClick,dialog,button)
                assert(not dialog:IsShown() and exits==before+(button==1 and 1 or 0))
                if mode=="stack" then dispatch(StaticPopup_Hide,"TEST_OTHER") end
                fixture.flush()
                fixture.leaveCombat()
                confirmations=confirmations+1
            end
        end
    end
    print("PASS: "..confirmations.." leave confirmations with simulated Yes and Cancel responses")
end
