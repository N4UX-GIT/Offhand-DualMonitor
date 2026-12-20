-- Offline Forever transition replay. Count anchor mutations as well as final
-- coordinates so a reset followed by a correct reapply still fails the test.
local combat, deferred, delayed = false, {}, {}
function InCombatLockdown() return combat end
C_Timer = { After = function(_, fn) delayed[#delayed + 1] = fn end }
local function flush()
    local batch = delayed
    delayed = {}
    for _, fn in ipairs(batch) do fn() end
end
local function frame(name, anchor, y)
    local f = { name = name, points = {}, writes = 0, scripts = {}, parent = UIParent }
    if anchor then f.points[1] = { anchor, UIParent, anchor, 0, y or 0 } end
    function f:GetName() return self.name end
    function f:GetParent() return self.parent end
    function f:GetNumPoints() return #self.points end
    function f:GetPoint(i) return unpack(self.points[i or 1] or {}) end
    function f:GetEffectiveScale() return self.scale or UIParent.scale end
    function f:IsShown() return self.shown end
    function f:IsForbidden() return false end
    function f:IsProtected() return false end
    function f:IsUserPlaced() return self.placed end
    function f:SetClampedToScreen(value) self.clamped = value end
    function f:ClearAllPoints()
        self.writes = self.writes + 1
        self.points = {}
    end
    function f:SetPoint(...)
        self.writes = self.writes + 1
        self.points[#self.points + 1] = { ... }
    end
    function f:SetAllPoints(parent)
        self:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
        self:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
    end
    function f:HookScript(script, fn)
        assert(not self.scripts[script], "duplicate hook for " .. name)
        self.scripts[script] = fn
    end
    function f:show()
        self.shown = true
        self.scripts.OnShow(self)
    end
    function f:check(point, target, edge, x, expectedY)
        local a, b, c, d, e = self:GetPoint()
        assert(self:GetNumPoints() == 1 and point == a and target == b and edge == c
            and math.abs(x - d) < 0.001 and math.abs(expectedY - e) < 0.001,
            name .. " unexpected " .. tostring(a) .. " on " .. tostring(b and b.name)
                .. " " .. tostring(c) .. " " .. tostring(d) .. ", " .. tostring(e))
    end
    return f
end
UIParent = frame("UIParent")
UIParent.scale = 0.8
AlertFrame = frame("AlertFrame", "BOTTOM", 128)
AlertFrame.scale = 1
ZoneTextFrame = frame("ZoneTextFrame", "TOP", -128)
ReadyCheckFrame = frame("ReadyCheckFrame", "CENTER", -10)
OverlayPlayerCastingBarFrame = frame("OverlayPlayerCastingBarFrame", "CENTER")
SpellActivationOverlayFrame = frame("SpellActivationOverlayFrame", "CENTER")
TimerTracker = frame("TimerTracker")
TimerTracker:SetAllPoints(UIParent)
local go = frame("GoTexture", "CENTER")
TimerTracker.timerList = { { GoTexture = go } }

local single = { isSpanned = false }
local right = { isSpanned = true, gameLeft = 1440, gameRight = 4000,
    gameBottom = 6, gameTop = 1446, hudScale = 1 }
local left = { isSpanned = true, gameLeft = 0, gameRight = 1920,
    gameBottom = 320, gameTop = 1400, hudScale = 0.75 }
local metrics = single
local addon = {
    isForever = true, HUD = {}, db = { enabled = true, seamRedirect = true },
    Viewport = { GetMetrics = function() return metrics end },
    RunOrQueueCombat = function(_, fn) deferred[#deferred + 1] = fn end,
}
for _, file in ipairs({ "HUDCompatibility", "HUDTransientPolicy", "HUDRecovery",
    "HUDTransientFrames", "SeamRedirect" }) do
    assert(loadfile("Core/" .. file .. ".lua"))("Offhand", addon)
end
local hud = addon.HUD
hud:HookMainhandTransientFrames()
hud:HookMainhandTransientFrames()
AlertFrame:show()
assert(AlertFrame.writes == 0 and go.writes == 0)
metrics = right
flush()
AlertFrame:check("BOTTOM", UIParent, "BOTTOMLEFT", 2176, 107.2)
ZoneTextFrame:check("TOP", UIParent, "BOTTOMLEFT", 2720, 1318)
ReadyCheckFrame:check("CENTER", UIParent, "BOTTOMLEFT", 2720, 716)
SpellActivationOverlayFrame:check("CENTER", UIParent, "BOTTOMLEFT", 2720, 726)
go:check("CENTER", TimerTracker, "CENTER", 0, 0)

-- A burst of shows and late timer callbacks during combat can only enqueue
-- one repair. The eventual callback must use the current side, scale and owner.
local alertWrites, timerWrites, goWrites = AlertFrame.writes, TimerTracker.writes, go.writes
combat = true
ReadyCheckFrame:show()
TimerTracker.scripts.OnEvent(TimerTracker, "START_TIMER")
metrics = left
flush()
assert(#deferred == 1, "multiple repairs queued in combat")
assert(AlertFrame.writes == alertWrites and TimerTracker.writes == timerWrites and go.writes == goWrites)
local mover = frame("AddonMover")
ZoneTextFrame.points = { { "TOP", mover, "TOP", 5, -44 } }
combat = false
table.remove(deferred, 1)()
AlertFrame:check("BOTTOM", UIParent, "BOTTOMLEFT", 768, 332.8)
ZoneTextFrame:check("TOP", mover, "TOP", 5, -44)
ReadyCheckFrame:check("CENTER", UIParent, "BOTTOMLEFT", 960, 852.5)
OverlayPlayerCastingBarFrame:check("CENTER", UIParent, "BOTTOMLEFT", 960, 860)
SpellActivationOverlayFrame:check("CENTER", UIParent, "BOTTOMLEFT", 960, 860)

-- A native reset between the OnShow hook and the delayed repairs needs one
-- correction. Steady roots must stay untouched even if another root changed.
alertWrites, timerWrites, goWrites = AlertFrame.writes, TimerTracker.writes, go.writes
ReadyCheckFrame:show()
ReadyCheckFrame.points = { { "CENTER", UIParent, "CENTER", 0, -10 } }
local readyWrites = ReadyCheckFrame.writes
flush()
ReadyCheckFrame:check("CENTER", UIParent, "BOTTOMLEFT", 960, 852.5)
assert(ReadyCheckFrame.writes == readyWrites + 2, "native reset repaired repeatedly")
assert(AlertFrame.writes == alertWrites and TimerTracker.writes == timerWrites, "stable anchors rewritten")
assert(go.writes == goWrites, "stable countdown completion texture rewritten")

-- START_TIMER can add more textures after the original pass. An identical
-- third-party anchor is not ours to restore, nor is one that changes later.
local alreadyCentered, changed = frame("AlreadyCentered"), frame("Changed", "CENTER")
alreadyCentered.points = { { "CENTER", TimerTracker, "CENTER", 0, 0 } }
TimerTracker.timerList[2] = { GoTexture = alreadyCentered }
TimerTracker.timerList[3] = { GoTexture = changed }
TimerTracker.scripts.OnEvent(TimerTracker, "START_TIMER")
changed:check("CENTER", TimerTracker, "CENTER", 0, 0)
changed.points = { { "TOP", mover, "TOP", 4, -11 } }

-- Profile changes and restores can both happen before a delayed retry.
AlertFrame:show()
addon.db = { enabled = true, seamRedirect = false }
flush()
AlertFrame:check("BOTTOM", UIParent, "BOTTOM", 0, 128)
ZoneTextFrame:check("TOP", mover, "TOP", 5, -44)
SpellActivationOverlayFrame:check("CENTER", UIParent, "CENTER", 0, 0)
go:check("CENTER", UIParent, "CENTER", 0, 0)
assert(alreadyCentered.writes == 0)
changed:check("TOP", mover, "TOP", 4, -11)
addon.db.seamRedirect = true
go.points = { { "CENTER", mover, "CENTER", 4, 12 } }
AlertFrame:show()
go:check("CENTER", mover, "CENTER", 4, 12)
metrics = single
flush()
AlertFrame:check("BOTTOM", UIParent, "BOTTOM", 0, 128)
ReadyCheckFrame:check("CENTER", UIParent, "CENTER", 0, -10)
go:check("CENTER", mover, "CENTER", 4, 12)
assert(alreadyCentered.writes == 0)
changed:check("TOP", mover, "TOP", 4, -11)
print("Forever transient transitions passed")
