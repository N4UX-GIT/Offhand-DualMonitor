-- Bridges/TellMeWhen/Bridge.lua: inert loads, the cursor dummy and the options windows moved from
-- their default spots onto the game rectangle, icon groups learned, held only while locked with
-- the editor closed, refitted when TellMeWhen anchors them again, given back on unlock and on
-- the editor's IE:Load, never in combat, a placed group left alone, the addon table absent,
-- unspanned and right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/TellMeWhen/Bridge.lua"
local ID = "TellMeWhen"

local function Expect(frame, want, message)
    local got = Client.Point(frame)
    assert(got == want, string.format("%s: expected %s, got %s", message, want, got))
end

local function Listed()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Inert(options, message)
    Client.Reset(options)
    Client.LoadOffhand()
    Client.Load(PATH)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        message .. ": the bridge must create no frame, timer, ticker or slash command")
    assert(not Listed(), message .. ": the bridge must not register")
end

local function Diag(token, message)
    local text = Client.Diagnostics() or ""
    assert(string.find(text, token, 1, true), string.format("%s: expected %s in %s", message, token, text))
end

-- TellMeWhen.lua: the TMW root frame on UIParent, TMW.profile and TMW.global hold the groups.
local function Root(locked)
    local t = Client.Frame("TMW", UIParent)
    t.Locked = locked
    t.profile, t.global = {}, {}
    return t
end

-- GroupModule_GroupPosition/module.lua SetPos: from the stored point, then the scale.
local function SetPos(group)
    local p = group.gs.Point
    group:ClearAllPoints()
    group:SetPoint(p.point, _G[p.relativeTo], p.relativePoint, p.x, p.y)
    group:SetScale(group.gs.Scale)
end

-- Components/Core/Group.lua Group:GetOrCreate (parent TMW), defaults from RegisterGroupDefaults.
local function Group(t, domain, id, point)
    local name = (domain == "global" and "TellMeWhen_GlobalGroup" or "TellMeWhen_Group") .. id
    local g = Client.Frame(name, t, { scale = 2 })
    g.gs = { Scale = 2, Point = point or { point = "CENTER", relativeTo = "UIParent", relativePoint = "CENTER", x = 0, y = 0 } }
    function g:GetSettings() return self.gs end
    t[domain][id] = g
    SetPos(g)
    return g
end

-- module.lua UpdatePositionAfterMovement: the measured CENTER offsets stored, then SetPos.
local function Measure(group)
    local _, _, _, x, y = group:GetPoint(1)
    group.gs.Point.x, group.gs.Point.y = x, y
    SetPos(group)
end

-- module.lua SetNewScale.
local function SetNewScale(group, scale)
    local p, rt, rp, x, y = group:GetPoint()
    local old = group:GetScale()
    group:SetPoint(p, rt, rp, x * old / scale, y * old / scale)
    group.gs.Scale = scale
    group:SetScale(scale)
    Measure(group)
end

-- TellMeWhen.lua TMW:LockToggle, then TMW:Update sets every group up again.
local function LockToggle(t)
    t.Locked = not t.Locked
    for _, domain in ipairs({ "profile", "global" }) do
        for _, g in pairs(t[domain]) do SetPos(g) end
    end
end

-- Options/TellMeWhen_Options.xml TellMeWhen_IconEditor (two anchors); IE:Load shows it.
local function Editor(t)
    local ie = Client.Frame("TellMeWhen_IconEditor", UIParent, { shown = false })
    ie:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    ie:SetPoint("TOP", UIParent, "TOP", 0, -60)
    function ie:Load() self:Show() end
    t.IE = ie
    return ie
end

-- module.lua CheckState while unlocked: SetPoint(unpack(CursorAnchorPoint)), parent UIParent.
local function Cursor()
    local f = Client.Frame("TMW_CursorAnchor", UIParent)
    f:SetPoint("CENTER", nil, "CENTER", 0, 100)
    return f
end

local function Dialog(name, point, x, y)          -- TellMeWhen_SimpleDialog children, hidden
    local f = Client.Frame(name, UIParent, { shown = false })
    f:SetPoint(point, UIParent, point, x, y)
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when TellMeWhen is not loaded
Inert(nil, "without TellMeWhen")

-- 3. Inert on a non-Forever client
Inert({ loaded = { TellMeWhen = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half, a fresh unlocked profile: the dummy and the notice move, the
--    group stays where TellMeWhen stored it
Client.Reset({ loaded = { TellMeWhen = true } })
Client.LoadOffhand()
local t = Root(false)
local group = Group(t, "profile", 1)
local cursor = Cursor()
local warning = Dialog("TellMeWhen_ConfigWarning", "TOP", 0, -60)
warning:Show()
Client.Load(PATH)
assert(Listed(), "the bridge must register when TellMeWhen is loaded on Forever")
Client.Tick()
Expect(cursor, "CENTER>CENTER -1280.0,100.0", "the cursor dummy must move to the game monitor")
Expect(warning, "TOP>TOP -1280.0,-60.0", "the unlocked notice must move to the game monitor")
Expect(group, "CENTER>CENTER 0.0,0.0", "an unlocked group must stay at its stored spot")
Diag("TellMeWhenAnchors=2/7", "diagnostics must count two moved windows")
Diag("TellMeWhenGroups=0/1", "diagnostics must count one known group, not held")

-- 5. Options windows created after load (TellMeWhen_Options loads on demand) are picked up
local restored = Dialog("TellMeWhen_DBRestoredNofication", "CENTER", 0, 50)
local cpu = Dialog("TellMeWhen_CpuProfileDialog", "CENTER", 0, 50)
local changelog = Dialog("TellMeWhen_ChangelogStandalone", "CENTER", 0, 0)
local picker = Dialog("TellMeWhen_ColorPicker", "CENTER", 0, 0)
local nogroups = Dialog("TellMeWhen_NoGroupsWarning", "TOP", 0, -180)
Client.Tick()
Expect(restored, "CENTER>CENTER -1280.0,50.0", "the restored-settings notice must move")
Expect(cpu, "CENTER>CENTER -1280.0,50.0", "the CPU profiler must move")
Expect(changelog, "CENTER>CENTER -1280.0,0.0", "the changelog must move")
Expect(picker, "CENTER>CENTER -1280.0,0.0", "the colour picker must move")
Expect(nogroups, "TOP>TOP -1280.0,-180.0", "the no-groups notice must move")

-- 6. In configuration mode a scale change and a resize store TellMeWhen's own spot
SetNewScale(group, 1.5)
assert(group.gs.Point.x == 0 and group.gs.Point.y == 0, "an unlocked scale change must store the default spot")
Expect(group, "CENTER>CENTER 0.0,0.0", "the unlocked group must stay at its stored spot")

-- 7. Locking holds the untouched group: CENTER delta -1280,0 at scale 1.5 is -853.3 in its units
LockToggle(t)
Expect(group, "CENTER>CENTER -853.3,0.0", "a locked group must move at once when TellMeWhen anchors it")
Diag("TellMeWhenGroups=1/1", "diagnostics must count the held group")
SetPos(group)
Expect(group, "CENTER>CENTER -853.3,0.0", "a group set up again must be refitted at once")
assert(group.gs.Point.x == 0 and group.gs.Point.y == 0, "the stored point must not change")

-- 8. A global group created later is learned on the next tick
local global = Group(t, "global", 1)
Expect(global, "CENTER>CENTER 0.0,0.0", "a group not yet known stays where TellMeWhen put it")
Client.Tick()
Expect(global, "CENTER>CENTER -640.0,0.0", "a global group must move once learned")
Diag("TellMeWhenGroups=2/2", "diagnostics must count both groups")

-- 9. The right half: CENTER delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(group, "CENTER>CENTER 853.3,0.0", "the group must follow the game to the right half")
Expect(cursor, "CENTER>CENTER 1280.0,100.0", "the cursor dummy must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 10. Combat: the held group does not move, even when anchored again
Client.combat = true
local pointCount, measured = group.GetNumPoints, false
group.GetNumPoints = function(...) measured = true; return pointCount(...) end
SetPos(group)
Expect(group, "CENTER>CENTER 0.0,0.0", "a group anchored again in combat must not be fitted")
Client.Tick()
Expect(group, "CENTER>CENTER 0.0,0.0", "a group must not be fitted in combat")
group.GetNumPoints = pointCount
assert(not measured, "the secured frame must not be measured during lockdown")
Client.combat = false
Client.Tick()
Expect(group, "CENTER>CENTER -853.3,0.0", "the group must be fitted after combat")

-- 11. The editor opened while locked (/tmw options): IE:Load gives the groups back at once, and a
--     scale change then stores TellMeWhen's own spot
local editor = Editor(t)
Client.Tick()
Expect(group, "CENTER>CENTER -853.3,0.0", "a closed editor must not release the group")
t.IE:Load()
Expect(group, "CENTER>CENTER 0.0,0.0", "opening the editor must give the group back at once")
Expect(global, "CENTER>CENTER 0.0,0.0", "opening the editor must give every group back")
Expect(editor, "CENTER>CENTER 0.0,0.0 | TOP>TOP 0.0,-60.0", "the two-anchor editor must be left alone")
SetNewScale(group, 1)
assert(group.gs.Point.x == 0 and group.gs.Point.y == 0, "a scale change in the editor must store the default spot")
Client.Tick()
Expect(group, "CENTER>CENTER 0.0,0.0", "the group must stay given back while the editor is open")
editor:Hide()
Client.Tick()
Expect(group, "CENTER>CENTER -1280.0,0.0", "closing the editor must hold the group again at its new scale")

-- 12. Unlocking gives the groups back
LockToggle(t)
Expect(group, "CENTER>CENTER 0.0,0.0", "unlocking must give the group back")
Client.Tick()
Expect(group, "CENTER>CENTER 0.0,0.0", "an unlocked group must stay given back")
Diag("TellMeWhenGroups=0/2", "diagnostics must count no held group")

-- 13. A dragged group (another stored point) is left alone when locked; a dragged dummy too
group.gs.Point = { point = "TOPLEFT", relativeTo = "UIParent", relativePoint = "BOTTOMLEFT", x = 300, y = 900 }
SetPos(group)
cursor:ClearAllPoints()
cursor:SetPoint("CENTER", UIParent, "CENTER", 400, 80)
LockToggle(t)
Client.Tick()
Expect(group, "TOPLEFT>BOTTOMLEFT 300.0,900.0", "a dragged group must be left alone")
Expect(cursor, "CENTER>CENTER 400.0,80.0", "a dragged cursor dummy must be left alone")

-- 14. A group anchored to a frame not there yet sits at CENTER 0,0 as a fallback: not moved
local waiting = Group(t, "profile", 2, { point = "LEFT", relativeTo = "SomeFrame", relativePoint = "RIGHT", x = 5, y = 0 })
waiting:ClearAllPoints()
waiting:SetPoint("CENTER", UIParent)                          -- module.lua SetPos fallback
Client.Tick()
Expect(waiting, "CENTER>CENTER 0.0,0.0", "a group waiting for its anchor frame must be left alone")

-- 15. Unspanned puts moved frames back
Client.spanned = false
Client.Tick()
Expect(global, "CENTER>CENTER 0.0,0.0", "unspanned, the global group must go back to its default")
Expect(restored, "CENTER>CENTER 0.0,50.0", "unspanned, the notice must go back to its default")
Expect(cursor, "CENTER>CENTER 400.0,80.0", "unspanned, a dragged dummy must stay where the player put it")
Client.spanned = true
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 16. Without the TMW table, or with a malformed one, nothing is learned and nothing fails
Client.Reset({ loaded = { TellMeWhen = true } })
Client.LoadOffhand()
Client.Load(PATH)
Client.Tick()
Diag("TellMeWhenAnchors=0/7", "diagnostics must count no moved windows")
Diag("TellMeWhenGroups=0/0", "diagnostics must count no groups")
_G.TMW = { Locked = true, profile = "not a table", global = { 1, false }, IE = { Load = "not a function" } }
Client.Tick()
Diag("TellMeWhenGroups=0/0", "a malformed TMW table must not add groups")
_G.TMW = nil
local late = Cursor()
Client.Tick()
Expect(late, "CENTER>CENTER -1280.0,100.0", "a dummy created after load must move on the next tick")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: TellMeWhen bridge (inert loads, windows fit, groups held while locked, refit, editor and unlock release, combat, placed groups, no addon table, unspanned, right half)")
