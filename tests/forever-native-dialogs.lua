local addon = {
    isForever = true, db = { enabled = true, seamRedirect = true },
    HUDCompatibility = { UsesForeverEditMode = function() return true end },
}
local combat = false
InCombatLockdown = function() return combat end
UIParent = {
    GetEffectiveScale = function() return 0.7 end,
    GetWidth = function() return 3000 end,
    GetHeight = function() return 1920 end,
    GetTop = function() return 1920 end,
    GetRight = function() return 3900 end,
}
local metrics = { isSpanned = true, gameLeft = 1950, gameRight = 3900,
    gameBottom = 0, gameTop = 1097, hudScale = 1 }
addon.Viewport = { GetMetrics = function() return metrics end }
local layout = { CanChangeProtectedState = function() return true end }
local offsets = { LEFT_OFFSET = 16, TOP_OFFSET = -116, RIGHT_OFFSET_BUFFER = 80 }
local centerPanel
GetUIPanelLayoutFrame = function() return layout end
GetUIPanelLayoutAttribute = function(key) return offsets[key] end
SetUIPanelLayoutAttribute = function(key, value) offsets[key] = value end
GetUIPanel = function(slot) return slot == "center" and centerPanel or nil end
-- The target build applies the center panel's bottom clamp in UIParent units,
-- then converts the result to the frame's scale.
ClampUIPanelY = function(dialog, offset, minimum, bottomClamp)
    return math.min(minimum or -10, math.max(offset,
        (bottomClamp or 140) - UIParent:GetTop() + 605 * dialog:GetScale()))
end
assert(loadfile("Core/CanvasPanelPlacement.lua"))("Offhand", addon)
addon.CanvasPanelPlacement.RefreshNativeMainhandOrigin(metrics, true)
local queued = {}
C_Timer = { After = function(_, callback) queued[#queued + 1] = callback end }
local function flush()
    local pending = queued
    queued = {}
    for _, callback in ipairs(pending) do callback() end
end
local combatQueue = {}
addon.RunOrQueueCombat = function(_, callback)
    if combat then
        combatQueue[#combatQueue + 1] = callback
    else
        callback()
    end
end
local function leaveCombat()
    combat = false
    local pending = combatQueue
    combatQueue = {}
    for _, callback in ipairs(pending) do callback() end
    flush()
end
local combatWriteAttempts, shutdownWriteAttempts, nativeLifecycleAttempts = 0, 0, 0
local function frame()
    local value = { points = {}, shown = false, scale = 0.7, writes = 0 }
    function value:IsShown() return self.shown end
    function value:IsForbidden() return self.forbidden == true end
    function value:IsProtected() return self.protected == true end
    function value:GetParent() return self.parent or UIParent end
    function value:IsUserPlaced() return self.userPlaced == true end
    function value:CanChangeProtectedState() return self.allowCombatPlacement == true end
    function value:IsAnchoringRestricted() return self.restricted == true end
    function value:IsAnchoringSecret() return self.secret == true end
    function value:GetNumPoints() return #self.points end
    function value:GetPoint(index)
        if self.failReadback then
            self.failReadback = nil
            error("native point readback failed")
        end
        if self.points[index] then return unpack(self.points[index]) end
    end
    function value:GetEffectiveScale() return self.scale end
    function value:GetScale() return self.scale / UIParent:GetEffectiveScale() end
    function value:GetAttribute(key)
        assert(key:find("^UIPanelLayout%-"), "read native panel attributes only")
        return self[key]
    end
    function value:ClearAllPoints()
        local allowed = self:CanChangeProtectedState() and not (self:IsProtected() or self:IsAnchoringRestricted())
        if combat and not allowed then combatWriteAttempts = combatWriteAttempts + 1 end
        if addon._loggingOut then shutdownWriteAttempts = shutdownWriteAttempts + 1 end
        assert(not combat or allowed, "addon must defer restricted combat placement")
        assert(not addon._loggingOut, "addon must not position frames during shutdown")
        self.points = {}
        self.writes = self.writes + 1
    end
    function value:SetPoint(...)
        if combat and not self:CanChangeProtectedState() then combatWriteAttempts = combatWriteAttempts + 1 end
        if addon._loggingOut then shutdownWriteAttempts = shutdownWriteAttempts + 1 end
        if select(3, ...) == "BOTTOMLEFT" then
            if self.rejectPlacement then
                self.rejectedPlacement = true
                return
            end
            self.failReadback = self.rejectReadback
        end
        self.points[#self.points + 1] = {...}
    end
    local function nativeLifecycleWrite()
        nativeLifecycleAttempts = nativeLifecycleAttempts + 1
        error("native dialog scripts and visibility must remain untouched")
    end
    value.HookScript, value.SetScript = nativeLifecycleWrite, nativeLifecycleWrite
    value.Show, value.Hide = nativeLifecycleWrite, nativeLifecycleWrite
    return value
end
GuildInviteFrame, ChatConfigFrame, StaticPopup1, StaticPopup2 = frame(), frame(), frame(), frame()
StaticPopup_SetUpPosition = function(dialog)
    dialog.points = {dialog.customPoint or {"TOP", UIParent, "TOP", 0, -135}}
    return "native-position"
end
StaticPopupSpecial_Show = function(dialog)
    StaticPopup_SetUpPosition(dialog)
    dialog.shown = true
    return "native-show"
end
StaticPopup_FindVisible = function(which)
    for _, popup in ipairs({StaticPopup1, StaticPopup2}) do
        if popup.which == which and popup.shown then return popup end
    end
end
local stackedInvite, nextPopupSlot
StaticPopup_Show = function(which)
    local dialog = nextPopupSlot or (stackedInvite and StaticPopup2 or StaticPopup1)
    dialog.which = which
    StaticPopup_SetUpPosition(dialog)
    if stackedInvite then dialog.points = {{"TOP", StaticPopup1, "BOTTOM", 0, 0}} end
    dialog.shown = true
    return dialog
end
StaticPopupSpecial_Hide = function(dialog) dialog.shown = false end
StaticPopup_Hide = function() StaticPopup1.shown = false end
local nextNativeTradePoint
local function nativeTradeAnchor()
    return {nextNativeTradePoint or {"TOPLEFT", UIParent, "TOPLEFT", 16, -104}}
end
local function nativeTradeReflow()
    if TradeFrame and TradeFrame.shown then TradeFrame.points = nativeTradeAnchor() end
end
local function nativeChatReflow()
    if centerPanel == ChatConfigFrame then
        ChatConfigFrame.points = {{"TOP", UIParent, "TOP", 0,
            ClampUIPanelY(ChatConfigFrame, offsets.TOP_OFFSET) / ChatConfigFrame:GetScale()}}
    end
end
ShowUIPanel = function(dialog)
    if dialog == ChatConfigFrame then
        centerPanel = dialog
        nativeChatReflow()
    else
        dialog.points = dialog == TradeFrame and nativeTradeAnchor() or {{"TOP", UIParent, "TOP", 0, -16}}
    end
    dialog.shown = true
    if dialog ~= TradeFrame then nativeTradeReflow() end
    return "native-panel"
end
HideUIPanel = function(dialog)
    dialog.shown = false
    if centerPanel == dialog then centerPanel = nil end
    if dialog ~= TradeFrame then nativeTradeReflow() end
end
UpdateUIPanelPositions = function()
    nativeTradeReflow()
    nativeChatReflow()
end
local hookCount = 0
hooksecurefunc = function(name, callback)
    local native = _G[name]
    hookCount = hookCount + 1
    _G[name] = function(...)
        local result = native(...)
        callback(...)
        return result
    end
end
assert(loadfile("Core/HUDTransientPolicy.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientFrames.lua"))("Offhand", addon)
assert(loadfile("Core/MenuPlacement.lua"))("Offhand", addon)
local function points(target, ...)
    local desired = {...}
    local same = #desired == #target.points
    for index, point in ipairs(desired) do
        for field = 1, 5 do
            if not target.points[index] or target.points[index][field] ~= point[field] then same = false end
        end
    end
    if same then return end
    target:ClearAllPoints()
    for _, point in ipairs(desired) do target:SetPoint(unpack(point)) end
end
local hud = {}
addon.HUDTransientFrames.Install(hud, {
    Points = points, Prepare = function() end,
    Anchor = function() error("native popup stack must retain its links") end,
})
if arg and arg[1]=="--party-replay" then
    dofile("tests/support/forever-party-invite-replay.lua")({
        hud=hud, metrics=metrics, flush=flush, leaveCombat=leaveCombat, frame=frame,
        setCombat=function(value) combat=value end,
    })
    assert(combatWriteAttempts==0 and nativeLifecycleAttempts==0)
    return
end
hud:HookMainhandTransientFrames()
local firstHookCount = hookCount
hud:HookMainhandTransientFrames()
assert(hookCount == firstHookCount, "native transaction hooks must be idempotent")
assert(StaticPopupSpecial_Show(GuildInviteFrame) == "native-show")
assert(GuildInviteFrame.points[1][3] == "TOP", "wait for native focus handling")
flush()
assert(GuildInviteFrame.points[1][4] == 2925 and GuildInviteFrame.points[1][5] == 962)
assert(hud:GetForeverInviteDiagnostics():find("GuildInviteFrame parent=UIParent",1,true))
assert(ShowUIPanel(ChatConfigFrame) == "native-panel")
flush()
assert(GetUIPanelAttribute == nil, "the Forever panel manager's attribute reader is private")
assert(ChatConfigFrame.points[1][4] == 2925 and ChatConfigFrame.points[1][5] == 981,
    "chat settings must apply the native Mainhand top inset exactly once")
UpdateUIPanelPositions()
flush()
assert(ChatConfigFrame.points[1][3] == "BOTTOMLEFT" and ChatConfigFrame.points[1][5] == 981,
    "panel manager reflows retain the chat settings position")
ChatConfigFrame.scale = 1.4
UpdateUIPanelPositions()
flush()
assert(ChatConfigFrame.points[1][4] == 1462.5 and ChatConfigFrame.points[1][5] == 675,
    "a scaled chat window must keep the native bottom clamp")
ChatConfigFrame.scale = 0.7
UpdateUIPanelPositions()
flush()
-- A static popup anchored near the top uses its own margin even if an addon
-- opens the same dialog through the popup stack while it owns the center slot.
StaticPopupSpecial_Show(ChatConfigFrame)
flush()
assert(ChatConfigFrame.points[1][5] == 962, "a shared-stack margin is already Mainhand-relative")
UpdateUIPanelPositions()
flush()
local writes = GuildInviteFrame.writes + ChatConfigFrame.writes
hud:PositionMainhandTransientFrames()
assert(writes == GuildInviteFrame.writes + ChatConfigFrame.writes, "stable placement must be a no-op")

-- Native shared-stack links survive either close order, including a hidden root.
StaticPopup1.points = {{"TOP", GuildInviteFrame, "BOTTOM", 0, 0}}
StaticPopup1.shown = true
StaticPopupSpecial_Hide(GuildInviteFrame)
flush()
assert(GuildInviteFrame.points[1][3] == "BOTTOMLEFT")
assert(StaticPopup1.points[1][2] == GuildInviteFrame)
StaticPopup_Hide()
flush()
assert(GuildInviteFrame.points[1][3] == "TOP")
assert(GuildInviteFrame.points[1][5] == -135)
HideUIPanel(ChatConfigFrame)
flush()
assert(ChatConfigFrame.points[1][3] == "TOP")

ShowUIPanel(ChatConfigFrame)
combat = true
flush()
assert(ChatConfigFrame.points[1][3] == "TOP")
assert(#combatQueue == 1, "native popup work should schedule one post-combat retry")
leaveCombat()
assert(ChatConfigFrame.points[1][3] == "BOTTOMLEFT")
addon.db.seamRedirect = false
hud:PositionPremadeGroupDialogs()
assert(ChatConfigFrame.points[1][3] == "TOP")
addon.db.seamRedirect = true
ChatConfigFrame.userPlaced = true
hud:PositionPremadeGroupDialogs()
assert(ChatConfigFrame.points[1][3] == "TOP")
ChatConfigFrame.userPlaced = false
ChatConfigFrame.points = {{"TOP", UIParent, "TOP", 40, -20}}
hud:PositionPremadeGroupDialogs()
assert(ChatConfigFrame.points[1][4] == 40, "offset UIParent anchors retain external ownership")
ChatConfigFrame.points = {{"TOP", {}, "TOP", 40, 0}}
hud:PositionPremadeGroupDialogs()
assert(ChatConfigFrame.points[1][4] == 40, "external anchors retain ownership")
ChatConfigFrame.points = {{"TOP", UIParent, "TOP", 0, -16}}
ChatConfigFrame.protected = true
hud:PositionPremadeGroupDialogs()
assert(ChatConfigFrame.points[1][3] == "TOP")
ChatConfigFrame.protected = false
metrics.isSpanned = false
hud:PositionPremadeGroupDialogs()
assert(ChatConfigFrame.points[1][3] == "TOP")

metrics.isSpanned = true
ChatConfigFrame.shown = false
-- The ordinary party invite can open just before combat, then lose any
-- permission to reposition. It must already be on Mainhand before the tick.
do
    StaticPopup1.allowCombatPlacement = true
    local invite = StaticPopup_Show("PARTY_INVITE")
    local function assertCentered(why)
        local p = invite.points[1]
        assert(p[1]=="TOP" and p[2]==UIParent and p[3]=="BOTTOMLEFT" and p[4]==2925 and p[5]==962, why)
    end
    assertCentered("party invite must be placed before entering combat on the next update")
    local placed = invite.writes
    combat, invite.allowCombatPlacement = true, false
    flush()
    assertCentered("the first combat update must retain an already placed invite")
    assert(invite.writes==placed and #combatQueue==1)
    leaveCombat()
    assert(invite.writes==placed, "do not nudge a stable invite at combat end")
    StaticPopup_Hide()
    flush()

    -- Another dialog already has a post-combat retry. Blizzard or a later
    -- hook can restore the stock anchor during the new invite's show.
    combat, invite.allowCombatPlacement = true, true
    StaticPopup_Show("QUEST_ACCEPT")
    flush()
    StaticPopup_Hide()
    StaticPopup_Show("PARTY_INVITE")
    assertCentered("place even when a post-combat retry is already pending")
    invite.points = {{"TOP",UIParent,"TOP",0,-135}}
    flush()
    assertCentered("a late stock reset must recover during combat")
    assert(#combatQueue==1 and #queued==0, "the immediate retry must be bounded")
    local stable = invite.writes
    UpdateUIPanelPositions()
    flush()
    assert(invite.writes==stable, "a stable invite must not be rewritten")
    StaticPopup_SetUpPosition(invite)
    assertCentered("native stack reflow must be handled immediately")
    invite.points = {{"TOP",UIParent,"TOP",0,-135}}
    flush()
    assertCentered("late reset after a second stack reflow")
    -- A delayed check may never take over another dialog using this slot.
    StaticPopup_Hide()
    StaticPopup_Show("PARTY_INVITE")
    StaticPopup_Hide()
    StaticPopup_Show("QUEST_ACCEPT")
    stable = invite.writes
    flush()
    assert(invite.writes==stable and invite.points[1][3]=="TOP" and #queued==0)
    StaticPopup_Hide()
    -- Each guard must be re-evaluated at the time of the check, even after
    -- the original stock point has already passed every check once.
    for _, guard in ipairs({"hidden","custom","restricted","disabled","unspanned"}) do
        StaticPopup_Show("PARTY_INVITE")
        assertCentered("eligible before "..guard)
        invite.points = {{"TOP",UIParent,"TOP",0,-135}}
        if guard=="hidden" then StaticPopup_Hide()
        elseif guard=="custom" then invite.points[1][4]=50
        elseif guard=="restricted" then invite.restricted=true
        elseif guard=="disabled" then addon.db.seamRedirect=false
        else metrics.isSpanned=false end
        stable=invite.writes
        flush()
        assert(invite.writes==stable and #queued==0, "stale retry for "..guard)
        invite.restricted, addon.db.seamRedirect, metrics.isSpanned = false, true, true
        StaticPopup_Hide()
    end
    leaveCombat()
    invite.allowCombatPlacement = nil
end
-- Other popups and invites that refuse native permission still settle after combat.
for _, which in ipairs({"PARTY_INVITE", "QUEST_ACCEPT"}) do
    combat = true
    local popupWrites = StaticPopup1.writes
    StaticPopup1.allowCombatPlacement = which == "QUEST_ACCEPT"
    for _ = 1, 2 do
        assert(StaticPopup_Show(which) == StaticPopup1)
        flush()
        assert(StaticPopup1.shown and StaticPopup1.points[1][3] == "TOP"
            and StaticPopup1.writes == popupWrites, which .. " must retain native placement in combat")
        assert(#combatQueue == 1, "popup reflows in a single combat must share the retry")
    end
    leaveCombat()
    assert(StaticPopup1.shown and StaticPopup1.points[1][3] == "BOTTOMLEFT"
        and StaticPopup1.writes == popupWrites + 1, which .. " settles after combat")
    StaticPopup_Hide()
    flush()
end

combat = true
StaticPopup1.allowCombatPlacement = true
assert(StaticPopup_Show("PARTY_INVITE") == StaticPopup1)
assert(StaticPopup1.shown and StaticPopup1.points[1][3] == "BOTTOMLEFT"
    and StaticPopup1.points[1][4] == 2925 and StaticPopup1.points[1][5] == 962,
    "the native invite must be on Mainhand before the next update")
StaticPopup_SetUpPosition(StaticPopup1)
assert(StaticPopup1.points[1][3] == "BOTTOMLEFT", "a native stack reflow must not send the live invite offscreen")
flush()
leaveCombat()
StaticPopup_Hide()
flush()
assert(StaticPopup1.points[1][3] == "TOP", "hiding the invite must release Offhand's anchor")

combat = true
StaticPopup1.which, StaticPopup1.shown = "OTHER_POPUP", true
StaticPopup1.restricted = true
StaticPopup2.allowCombatPlacement = true
stackedInvite = true
StaticPopup_Show("PARTY_INVITE")
assert(StaticPopup1.points[1][3] == "TOP" and StaticPopup2.points[1][2] == StaticPopup1,
    "a restricted stock root must retain the native stack")
StaticPopup1.restricted = nil
StaticPopup_Show("PARTY_INVITE")
assert(StaticPopup1.points[1][3] == "BOTTOMLEFT" and StaticPopup2.points[1][2] == StaticPopup1,
    "placement must move the stock stack root without unlinking the invite")
flush()
leaveCombat()
StaticPopup2.shown, stackedInvite = false, false
StaticPopup_Hide()
flush()

combat = true
StaticPopup1.rejectPlacement = true
StaticPopup_Show("PARTY_INVITE")
assert(StaticPopup1.points[1][3] == "TOP", "a failed combat write must restore the native point")
assert(hud:GetForeverInviteDiagnostics():find("combatChecks=rejected",1,true))
StaticPopup1.rejectPlacement = nil
local failedWrites = StaticPopup1.writes
StaticPopup_SetUpPosition(StaticPopup1)
flush()
assert(StaticPopup1.writes == failedWrites, "do not retry a rejected root during the same combat")
StaticPopup_Hide()
nextPopupSlot = StaticPopup2
StaticPopup2.allowCombatPlacement = true
StaticPopup_Show("PARTY_INVITE")
assert(StaticPopup2.points[1][3] == "BOTTOMLEFT", "a failed write on another root must not strand the next invite")
flush()
leaveCombat()

-- When Blizzard reorders the stack, a rejected root can become a child.
-- It still must not be written, but the new root can be moved.
combat = true
StaticPopup2.rejectPlacement = true
StaticPopup_SetUpPosition(StaticPopup2)
StaticPopup2.rejectPlacement = nil
local secondWrites = StaticPopup2.writes
StaticPopup1.which, StaticPopup1.shown = "OTHER_POPUP", true
StaticPopup2.points = {{"TOP", StaticPopup1, "BOTTOM", 0, 0}}
StaticPopup_SetUpPosition(StaticPopup1)
assert(StaticPopup1.points[1][3] == "BOTTOMLEFT" and StaticPopup2.writes == secondWrites,
    "an earlier rejection on a child must not block a different root")
StaticPopup2.shown, nextPopupSlot = false, nil
flush()
leaveCombat()
StaticPopup_Hide()
flush()

-- Mixed 2560 + 1920 span, left Mainhand. The stock span center sits near
-- the right edge of the game. Only eligible prompts can move in combat.
do
    local parentScale, parentWidth, parentHeight = UIParent.GetEffectiveScale, UIParent.GetWidth, UIParent.GetHeight
    for _, scale in ipairs({.65, .56, .62}) do
        local k = 768 / 1440 / scale
        UIParent.GetEffectiveScale = function() return scale end
        UIParent.GetWidth = function() return 4480*k end
        UIParent.GetHeight = function() return 1440*k end
        metrics.gameLeft, metrics.gameRight, metrics.gameTop = 0, 2560*k, 1440*k
        for _, mode in ipairs({"normal","combat","restricted"}) do
            combat = mode ~= "normal"
            StaticPopup1.scale, StaticPopup1.allowCombatPlacement = scale, mode ~= "restricted"
            local popup = StaticPopup_Show("PARTY_INVITE")
            flush()
            local writesBefore = popup.writes
            local detail = hud:GetForeverInviteDiagnostics()
            assert(detail:find("redirect=on | PARTY_INVITE parent=UIParent",1,true))
            if mode == "restricted" then
                assert(detail:find("anchor=TOP/UIParent/TOP(0.0,-135.0) combatChecks=blocked",1,true))
                assert(math.abs(UIParent:GetWidth()/2/k - 2240) < .001)
            else
                assert(detail:find("anchor=TOP/UIParent/BOTTOMLEFT",1,true))
            end
            popup.secret = true
            assert(hud:GetForeverInviteDiagnostics():find("anchor=restricted",1,true))
            popup.secret, popup.forbidden = false, true
            assert(not hud:GetForeverInviteDiagnostics())
            popup.forbidden = false
            assert(popup.writes == writesBefore, "diagnostics must never reposition an invite")
            if combat then leaveCombat() end
            assert(popup.points[1][3]=="BOTTOMLEFT" and math.abs(popup.points[1][4]/k-1280)<.001)
            StaticPopup_Hide()
            flush()
            assert(not hud:GetForeverInviteDiagnostics())
        end
    end
    UIParent.GetEffectiveScale, UIParent.GetWidth, UIParent.GetHeight = parentScale, parentWidth, parentHeight
    StaticPopup1.scale, StaticPopup1.allowCombatPlacement = .7, true
end

-- A bottom-aligned landscape game with a taller portrait workspace. At
-- 1x the native y=1785 is in the gap above the 1080-high game.
metrics.gameLeft, metrics.gameRight, metrics.gameTop = 0, 1920, 1080
for _, which in ipairs({"PARTY_INVITE", "GROUP_INVITE_CONFIRMATION", "LOOT_BIND", "CONFIRM_LOOT_ROLL"}) do
    combat = true
    local data = {}
    StaticPopup1.data, StaticPopup1.scale = data, 1.4
    local popup = StaticPopup_Show(which)
    local function checkPosition()
        local p = popup.points[1]
        assert(p[1] == "TOP" and p[2] == UIParent and p[3] == "BOTTOMLEFT"
            and p[4] == 480 and p[5] == 405, which .. " must use the scaled Mainhand top during combat")
        assert(popup.data == data and popup.shown and popup.which == which)
    end
    checkPosition()
    StaticPopup_SetUpPosition(popup)
    checkPosition()
    flush()
    checkPosition()
    StaticPopup_Hide()
    flush()
    leaveCombat()
    assert(not popup.shown and popup.points[1][3] == "TOP", "never reopen an expired combat prompt")
    StaticPopup1.scale, StaticPopup1.data = 0.7, nil
end

combat = true
LFGInvitePopup = frame()
LFGInvitePopup.allowCombatPlacement = true
local findVisible = StaticPopup_FindVisible
StaticPopup_FindVisible = nil
StaticPopupSpecial_Show(LFGInvitePopup)
assert(LFGInvitePopup.points[1][3] == "BOTTOMLEFT" and LFGInvitePopup.points[1][4] == 960
    and LFGInvitePopup.points[1][5] == 945, "role selection invites use a separate native frame")
StaticPopup_FindVisible = findVisible
assert(addon.HUDTransientPolicy.IsNativeDialogRoot(LFGInvitePopup), "generic rescue must yield to role invites")
-- A new ordinary popup sorts ahead of the visible special. Blizzard
-- rewrites the links before showing it. Only the new root may move.
StaticPopup1.which, StaticPopup1.shown = "OTHER_POPUP", false
LFGInvitePopup.points = {{"TOP", StaticPopup1, "BOTTOM", 0, 0}}
StaticPopup_SetUpPosition(StaticPopup1)
assert(StaticPopup1.points[1][3] == "BOTTOMLEFT" and LFGInvitePopup.points[1][2] == StaticPopup1)
StaticPopupSpecial_Hide(LFGInvitePopup)
flush()
leaveCombat()

-- The small leave confirmation shares the ordinary pool. Check it before
-- the first timer, then reuse the slot before the deferred check runs.
do
    for _, inCombat in ipairs({false, true}) do
        combat = inCombat
        local popup = StaticPopup_Show("CONFIRM_LEAVE_BATTLEFIELD")
        assert(popup.points[1][3] == "BOTTOMLEFT" and popup.points[1][4] == 960,
            "the Leave Battleground confirmation must open on Mainhand")
        StaticPopup_Hide()
        combat = true
        StaticPopup_Show("QUEST_ACCEPT")
        local writes = popup.writes
        flush()
        assert(popup.writes == writes and popup.points[1][3] == "TOP", "never move a reused pooled slot in combat")
        StaticPopup_Hide()
        leaveCombat()
    end
    combat = true
    StaticPopup1.protected = true
    local writes = StaticPopup1.writes
    StaticPopup_Show("CONFIRM_LEAVE_BATTLEFIELD")
    flush()
    assert(StaticPopup1.writes == writes, "a protected leave prompt must defer in combat")
    StaticPopup1.protected = false
    leaveCombat()
    assert(StaticPopup1.points[1][3] == "BOTTOMLEFT", "place the still-open confirmation once permitted")
    StaticPopup_Hide()
    flush()
end

-- The battleground port dialog is a special frame, not a pooled party invite
-- or the similarly named PvP role popup. Native buttons own both responses.
do
    local ready = frame()
    PVPReadyDialog = ready
    ready.allowCombatPlacement = true
    ready.activeIndex = 2
    assert(addon.HUDTransientPolicy.IsNativeDialogRoot(ready))
    local after, late = C_Timer.After
    C_Timer.After = function(delay, callback)
        if delay == 0.25 then late = callback else after(delay, callback) end
    end
    StaticPopupSpecial_Show(ready)
    flush()
    ready.points = {{"TOP", UIParent, "TOP", 0, -135}}
    late()
    assert(ready.points[1][3] == "BOTTOMLEFT" and ready.points[1][4] == 960, "repair a late stock reset out of combat")
    StaticPopupSpecial_Hide(ready)
    flush()
    local report = hud:GetForeverInviteDiagnostics()
    assert(report:find("last PVPReadyDialog combat=no",1,true) and report:find("BOTTOMLEFT",1,true),
        "placement diagnostics must survive the port prompt closing")
    C_Timer.After = after
    for _, startInCombat in ipairs({true, false}) do
        combat = startInCombat
        assert(StaticPopupSpecial_Show(ready) == "native-show")
        assert(ready.points[1][3] == "BOTTOMLEFT" and ready.points[1][4] == 960 and ready.points[1][5] == 945,
            "a writable battleground prompt must be on Mainhand on return from Show")
        combat = true
        ready.points = {{"TOP", UIParent, "TOP", 0, -135}}
        flush()
        assert(ready.points[1][3] == "BOTTOMLEFT" and ready.activeIndex == 2 and ready.shown)
        assert(hud:GetForeverInviteDiagnostics():find("PVPReadyDialog",1,true))
        ready.points = {{"TOP", StaticPopup1, "BOTTOM", 0, 0}}
        StaticPopup_SetUpPosition(StaticPopup1)
        assert(StaticPopup1.points[1][3] == "BOTTOMLEFT" and ready.points[1][2] == StaticPopup1)
        StaticPopupSpecial_Hide(ready)
        flush()
        leaveCombat()
        assert(not ready.shown and StaticPopup1.points[1][3] == "TOP")
    end
    for _, flag in ipairs({"protected", "restricted", "secret", "userPlaced", "forbidden", "parent"}) do
        combat = true
        ready[flag] = flag == "parent" and {} or true
        local writes = ready.writes
        StaticPopupSpecial_Show(ready)
        flush()
        assert(ready.writes == writes, flag .. " must prevent combat placement of the port dialog")
        StaticPopupSpecial_Hide(ready)
        ready[flag] = nil
        leaveCombat()
    end
    combat = true
    StaticPopupSpecial_Show(ready)
    StaticPopupSpecial_Hide(ready)
    ready.points = {{"TOP", UIParent, "TOP", 0, -135}}
    flush()
    assert(not ready.shown and ready.points[1][3] == "TOP", "expired port must not be repositioned")
    leaveCombat()
    PVPReadyDialog = nil
end

for _, flag in ipairs({"protected", "restricted", "secret", "userPlaced", "forbidden", "parent"}) do
    combat = true
    local writes = StaticPopup1.writes
    StaticPopup1[flag] = flag == "parent" and {} or true
    StaticPopup_Show("GROUP_INVITE_CONFIRMATION")
    assert(StaticPopup1.writes == writes, flag .. " must prevent combat placement")
    StaticPopup1[flag] = nil
    StaticPopup_Hide()
    flush()
    leaveCombat()
end
combat = true
for _, anchor in ipairs({{"TOP", UIParent, "TOP", 10, -135}, {"TOP", UIParent, "TOP", 0, -50},
    {"TOP", {}, "BOTTOM", 0, 0}, {"CENTER", UIParent, "CENTER", 0, 0}}) do
    StaticPopup1.customPoint = anchor
    local writes = StaticPopup1.writes
    StaticPopup_Show("LOOT_BIND")
    assert(StaticPopup1.writes == writes, "leave nonstandard anchors alone in combat")
    StaticPopup_Hide()
end
StaticPopup1.customPoint = nil
addon.db.seamRedirect = false
StaticPopup_Show("LOOT_BIND")
assert(StaticPopup1.points[1][3] == "TOP", "respect disabled automatic redirection")
addon.db.seamRedirect, metrics.isSpanned = true, false
StaticPopup_Show("LOOT_BIND")
assert(StaticPopup1.points[1][3] == "TOP", "leave single-screen placement alone")
StaticPopup_Hide()
flush()
leaveCombat()
metrics.isSpanned = true
StaticPopup1.allowCombatPlacement, StaticPopup2.allowCombatPlacement = nil, nil

-- The portrait workspace on the right leaves a physical void above Mainhand.
metrics.gameLeft, metrics.gameRight, metrics.gameTop = 0, 1920, 1080
metrics.workspaceLeft, metrics.workspaceRight = 1920, 3000
metrics.workspaceBottom, metrics.workspaceTop = 0, 1920
metrics.workspaceRegions = {{ x = 1920, y = 0, width = 1080, height = 1920 }}
TradeFrame = frame()
function TradeFrame:GetLeft() return self.points[1][4] end
function TradeFrame:GetTop()
    return self.points[1][5] + (self.points[1][3] == "TOPLEFT" and UIParent:GetHeight() or 0)
end
function TradeFrame:GetWidth() return 340 end
function TradeFrame:GetHeight() return 470 end

local function assertStockTrade(message)
    local point, relative, relativePoint, x, y = TradeFrame:GetPoint(1)
    assert(TradeFrame:GetNumPoints() == 1 and point == "TOPLEFT" and relative == UIParent
        and relativePoint == "TOPLEFT" and x == 16 and y == -104, message)
end
local function assertRecoveredTrade(message)
    local point, relative, relativePoint, x, y = TradeFrame:GetPoint(1)
    assert(TradeFrame.shown and TradeFrame:GetNumPoints() == 1 and point == "TOPLEFT"
        and relative == UIParent and relativePoint == "BOTTOMLEFT" and x == 16 and y == 976, message)
end

assert(addon.HUDTransientPolicy.IsNativeDialogRoot(TradeFrame), "generic void rescue must yield to TradeFrame recovery")
assert(ShowUIPanel(TradeFrame) == "native-panel")
assertStockTrade("trade recovery must wait for the native panel transaction")
flush()
assertRecoveredTrade("a stock trade window in the void must recover to Mainhand with native offsets")
local tradeWrites = TradeFrame.writes
addon.MenuPlacement:Refresh()
assert(TradeFrame.writes == tradeWrites, "steady trade placement must not write its anchor again")

addon.Canvas = { CanManagePanelsFromAddon = function() return false end }
metrics.isSpanned = false
addon.MenuPlacement:Refresh()
assert(TradeFrame.writes == tradeWrites, "native Gamepad ownership must also prevent restoration writes")
metrics.isSpanned = true
addon.Canvas = nil

addon.db.enabled = false
addon.MenuPlacement:Refresh()
assertStockTrade("disabling Offhand must release its trade anchor")
addon.db.enabled = true
UpdateUIPanelPositions()
flush()
assertRecoveredTrade("a later native trade reflow must recover again")
metrics.isSpanned = false
addon.MenuPlacement:Refresh()
assertStockTrade("unspanning must release Offhand's trade anchor")
metrics.isSpanned = true

TradeFrame.points = nativeTradeAnchor()
tradeWrites = TradeFrame.writes
StaticPopupSpecial_Show(GuildInviteFrame)
flush()
assert(TradeFrame.writes == tradeWrites, "unrelated popup transactions must leave the trade anchor alone")
StaticPopupSpecial_Hide(GuildInviteFrame)
UpdateUIPanelPositions()
flush()
assertRecoveredTrade("a trade reflow following a popup in the same frame must still recover")

local otherPanel = frame()
-- Native panel delegation can reflow the trade without calling the global update hook.
ShowUIPanel(otherPanel)
assertStockTrade("showing another panel must exercise the native trade reflow")
flush()
assertRecoveredTrade("showing another panel must recover the trade after its native reflow")
HideUIPanel(otherPanel)
assertStockTrade("hiding another panel must exercise the native trade reflow")
flush()
assertRecoveredTrade("hiding another panel must recover the trade after its native reflow")

nextNativeTradePoint = {"TOPLEFT", UIParent, "TOPLEFT", 2000, -104}
tradeWrites = TradeFrame.writes
UpdateUIPanelPositions()
flush()
assert(TradeFrame.writes == tradeWrites and TradeFrame:GetLeft() == 2000,
    "a fully visible trade window on the workspace must keep its native anchor")
local customPoint = {"TOPLEFT", {}, "TOPLEFT", 16, -104}
nextNativeTradePoint = customPoint
UpdateUIPanelPositions()
flush()
assert(TradeFrame.writes == tradeWrites and TradeFrame.points[1] == customPoint,
    "trade recovery must yield to a custom anchor")
nextNativeTradePoint = nil
TradeFrame.userPlaced = true
UpdateUIPanelPositions()
flush()
assert(TradeFrame.writes == tradeWrites, "trade recovery must yield to a user-placed frame")
assertStockTrade("user-placed trade anchor should remain native")
TradeFrame.userPlaced = nil

TradeFrame.rejectPlacement = true
UpdateUIPanelPositions()
flush()
assert(TradeFrame.rejectedPlacement, "exercise a native trade write that was silently refused")
assertStockTrade("a silently refused SetPoint must restore the native trade anchor")
TradeFrame.rejectPlacement = nil
TradeFrame.rejectReadback = true
UpdateUIPanelPositions()
flush()
assertStockTrade("a failed placement readback must restore the native trade anchor")
TradeFrame.rejectReadback = nil

combat = true
tradeWrites = TradeFrame.writes
for _ = 1, 2 do
    UpdateUIPanelPositions()
    flush()
    assert(TradeFrame.writes == tradeWrites and #combatQueue == 1,
        "native trade reflows must defer once per combat without writing")
    assertStockTrade("combat must retain the native trade anchor")
end
StaticPopup1.which = "PARTY_INVITE"
StaticPopupSpecial_Show(StaticPopup1)
flush()
assert(#combatQueue == 1 and StaticPopup1.points[1][3] == "TOP",
    "popup and trade work must share the existing post-combat retry")
leaveCombat()
assertRecoveredTrade("a shown trade must recover after combat ends")
assert(StaticPopup1.points[1][3] == "BOTTOMLEFT", "the same retry must also recover the visible native popup")
StaticPopup_Hide()
HideUIPanel(TradeFrame)
flush()
assert(not TradeFrame.shown, "trade close remains owned by the native panel")
assertStockTrade("closing the trade window must release Offhand's anchor")

combat = true
ShowUIPanel(TradeFrame)
flush()
assert(#combatQueue == 1, "the trade reopen should schedule a fresh combat retry")
addon._loggingOut = true
tradeWrites = TradeFrame.writes
local popupWrites = StaticPopup1.writes
leaveCombat()
StaticPopupSpecial_Show(StaticPopup1)
UpdateUIPanelPositions()
flush()
assertStockTrade("shutdown must preserve the native trade anchor")
assert(TradeFrame.writes == tradeWrites and StaticPopup1.writes == popupWrites and shutdownWriteAttempts == 0,
    "queued and new native transactions must not write anchors during shutdown")
assert(combatWriteAttempts == 0 and nativeLifecycleAttempts == 0,
    "no addon path may write combat anchors, install native scripts, or change native visibility")
print("PASS: Forever native popup and trade placement, combat deferral, ownership, and rollback")
