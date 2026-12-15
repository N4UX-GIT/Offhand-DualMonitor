-- Lua 5.1. Synthetic vendor surfaces only. No SavedVariables or game client.
local combat, lastButton, lastFrame
function InCombatLockdown() return combat end
local function Region()
    local f = { shown = true, scripts = {} }
    function f:GetWidth() return self.w end
    function f:GetHeight() return self.h end
    function f:GetCenter() return self.left + self.w/2, self.bottom + self.h/2 end
    function f:GetBottom() return self.bottom end
    function f:GetRect() return self.left, self.bottom, self.w, self.h end
    function f:GetNumPoints() return 1 end
    function f:GetPoint() return "BOTTOMLEFT", self.relative or UIParent end
    function f:GetEffectiveScale() return self.scale or .75 end
    function f:IsProtected() return self.protected end
    function f:IsShown() return self.shown end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:SetScript(key, fn) self.scripts[key] = fn end
    function f:SetSize(w, h) self.w, self.h = w, h end
    function f:SetPoint(_, _, _, x, y) self.left, self.bottom = x, y end
    function f:CreateTexture() return Region() end
    local function noop() end
    f.ClearAllPoints, f.SetAllPoints, f.SetColorTexture, f.SetWidth, f.SetHeight = noop, noop, noop, noop, noop
    f.SetFrameStrata, f.EnableMouse, f.SetClampedToScreen, f.SetText = noop, noop, noop, noop
    return f
end
function CreateFrame(kind)
    local region = Region()
    if kind == "Button" then lastButton = region else lastFrame = region end
    return region
end
local function Box(left, bottom, w, h)
    local frame = Region()
    frame.left, frame.bottom, frame.w, frame.h = left, bottom, w, h
    return frame
end
UIParent = Box(0, 0, 4000, 2560)
local metrics = {isSpanned = true, screenHeight = 2560, physicalHeight = 3200,
    gameLeft = 1440, gameBottom = 200, gameRight = 4000, gameTop = 1640}
local addon = {db = {enabled = true}, isForever = true,
    L = {HUD_EDITOR_OPEN = "Align %s", HUD_EDITOR_HELP = "Use %s", HUD_EDITOR_NUDGE_HELP = "Nudge %s", HUD_EDITOR_FIT = "Fit"},
    Viewport = {GetMetrics = function() return metrics end}, Print = function() end}
local function Load(target)
    for _, path in ipairs({"Core/Bridges", "Core/MainhandGeometry", "Core/CenterGuide",
        "Bridges/DefaultUIPlusPlus/Bridge", "Bridges/ElvUI/Editor", "Bridges/ElvUI/Bags"}) do
        assert(loadfile(path .. ".lua"))("Offhand", target)
    end
end
Load(addon)
local bridges, guide = addon.Bridges, addon.CenterGuide
local function Tick() guide.watcher.scripts.OnUpdate(guide.watcher, .1) end
assert(#bridges:GetHUDLayoutActions() == 0 and not bridges:HasRole("hud.actionBars"))
local calls, events, opens = 0, {}, 0
local options = {}
function options:Modules()
    calls = calls + 1
    return {{key="actionbars", state="enabled"}, {key="unitframes", state="off", enabled=true},
        {key="windows", state="enabled"}, {key="groupframes", state="failed"}}
end
function options:On(name, fn) assert(not events[name]); events[name] = fn end
function options:CanOpenMover() return true end
function options:OpenMover()
    opens = opens + 1
    events.MOVER_TOGGLED(true)
    return true
end
DefaultUIPlusPlus = {OptionsAPI = function() return options end}
bridges:Refresh("layout")
bridges:Refresh("tick")
assert(bridges:HasRole("hud.actionBars") and bridges:HasRole("hud.objectiveTracker"))
assert(not bridges:HasRole("hud.unitFrames") and not bridges:HasRole("hud.groupFrames"))
events.MODULE_STATE_CHANGED("actionbars", "pendingReload")
events.MODULE_STATE_CHANGED("unitframes", "pendingReload")
assert(bridges:HasRole("hud.actionBars") and not bridges:HasRole("hud.unitFrames"))
events.MODULE_STATE_CHANGED("actionbars", "off")
events.MODULE_STATE_CHANGED("groupframes", "enabled")
assert(not bridges:HasRole("hud.actionBars") and bridges:HasRole("hud.partyFrames"))
assert(table.concat(bridges:GetRoleOwners("hud.layoutSignature"), ":") ==
    "DefaultUIPlusPlus_GroupFrames:DefaultUIPlusPlus_Windows")
assert(calls == 1, "no repeated enumeration or subscriptions")
local action = bridges:GetHUDLayoutActions()[1]
assert(action.primaryLabel == "Align DefaultUI++")
combat = true
bridges:RunSlashCommand("dpp")
combat = false
metrics.isSpanned = false
action.onPrimary()
metrics.isSpanned = true
options.Trying = function() return {} end
action.onPrimary()
options.Trying = nil
options.Unsaved = function() return true end
action.onPrimary()
options.Unsaved = nil
assert(opens == 0)
local resumed = 0
assert(addon.API.OpenHUDEditor(action.editor, function() resumed = resumed + 1 end))
assert(guide.frame:IsShown() and guide.frame.left == 1440 and guide.frame.bottom == 200)
assert(guide.edges[1]:IsShown() and bridges:IsEditModeActive())
bridges:RunSlashCommand("dpp")
assert(opens == 1, "no overlapping editors")
events.MOVER_TOGGLED(false)
Tick()
assert(resumed == 1 and not guide.frame:IsShown() and not guide.watcher.scripts.OnUpdate)
guide:Toggle()
action.onPrimary()
events.MOVER_TOGGLED(false)
Tick()
assert(guide.frame:IsShown() and not guide.edges[1]:IsShown(), "retain pre-existing guide")
guide:Toggle()
action.onPrimary()
guide:Toggle()
guide:Toggle()
events.MOVER_TOGGLED(false)
Tick()
assert(guide.frame:IsShown(), "a later manual toggle wins")
guide:Toggle()

local bar = Box(10, 20, 200, 40)
bar.name = "Bar"
local e = {UIParent=Box(400, 0, 3200, 2560), db={}, MoverNudgeFrame=Box(20, 80, 200, 110),
    CreatedMovers={Bar={mover=bar}}, ConnectedMovers={}}
e.MoverNudgeFrame.child = bar
function e:ToggleMoveMode(which) assert(which == "all"); self.ConfigurationMode = true end
function e:CalculateMoverPoints(frame) return frame.left, frame.bottom, "BOTTOMLEFT" end
local nudges = 0
function e:NudgeMover(dx, dy)
    nudges = nudges + 1
    bar.left, bar.bottom = self.UIParent.left + bar.left + dx, bar.bottom + dy
end
ElvUI = {e}
assert(#bridges:GetHUDLayoutActions() == 2 and bridges:Get("ElvUI").bagProvider.order == 50)
assert(bridges:GetHUDLayoutActions()[2].status == "Nudge ElvUI")
assert(bridges:RunSlashCommand("elvui"))
assert(bridges:IsEditModeActive() and guide.session)
bar.protected = true
Tick()
assert(not lastButton)
bar.protected = nil
bar.relative = Box(0,0,100,100)
Tick()
assert(not lastButton)
-- Forever 71427, ElvUI 16.04. The parent can be protected even when
-- AlertFrameMover and its nudge panel are both unprotected.
bar.relative = e.UIParent
e.UIParent.protected = true
e.MoverNudgeFrame.protected = true
Tick()
assert(not lastButton, "protected nudge panel")
e.MoverNudgeFrame.protected = nil
e.UIParent.scale = .9
Tick()
assert(not lastButton, "mismatched parent scale")
e.UIParent.scale = nil
e.UIParent.IsForbidden = function() return true end
Tick()
assert(not lastButton, "forbidden parent")
e.UIParent.IsForbidden = nil
Tick()
assert(lastButton, "protected parent is only a coordinate reference")
local button, ghost = lastButton, lastFrame
button.scripts.OnEnter()
assert(ghost:IsShown() and ghost.left == 1450 and ghost.bottom == 220)
e.db = {}
button.scripts.OnClick()
assert(nudges == 0 and not ghost:IsShown(), "profile changed during preview")
button.scripts.OnEnter()
metrics.gameBottom = 300
button.scripts.OnClick()
assert(nudges == 0, "topology changed during preview")
metrics.gameBottom = 200
button.scripts.OnEnter()
e.MoverNudgeFrame.child = nil
button.scripts.OnClick()
assert(nudges == 0, "mover changed during preview")
e.MoverNudgeFrame.child = bar
button.scripts.OnEnter()
button.scripts.OnClick()
Tick()
assert(nudges == 1 and bar.left == 1450 and bar.bottom == 220 and not button:IsShown(),
    "vendor nudge offsets account for the narrower ultrawide parent")
-- A right/top anchor on the upper display in a stacked span.
metrics.gameLeft, metrics.gameRight, metrics.gameBottom, metrics.gameTop = 0, 4000, 0, 1280
bar.left, bar.bottom = 3750, 2500
function e:CalculateMoverPoints(frame) return frame.left+frame.w-4000, frame.bottom+frame.h-2560, "TOPRIGHT" end
Tick()
button.scripts.OnEnter()
assert(ghost.left == 3750 and ghost.bottom == 1220, "preserve right and top insets")
combat = true
button.scripts.OnClick()
Tick()
assert(nudges == 1 and not guide.session and not button:IsShown() and not guide.frame:IsShown())
combat = false
e.ConfigurationMode = false
bridges:RunSlashCommand("elvui")
addon.db.enabled = false
Tick()
assert(not guide.session and not guide.frame:IsShown())
local other = {isForever=false}
Load(other)
assert(#other.Bridges:GetHUDLayoutActions() == 0 and other.Bridges:Get("ElvUI").bagProvider)
assert(not next(bridges.errors))
print("PASS: suite HUD editor handoff, ownership, guide lifetime and selected ElvUI mover")
