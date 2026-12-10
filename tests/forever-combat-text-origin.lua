-- Replay the native absolute measurement followed by a WorldFrame-relative anchor.
-- Pass build 71346's Blizzard_CombatText/Shared/CombatText.lua to exercise its real pool consumer.
local addon = {isForever = true, db = {enabled = true, seamRedirect = true}, HUDCompatibility = {}}
local noop = function() end
local function no() return false end
local hud = {}
assert(loadfile("Core/HUDTransientPolicy.lua"))("Offhand", addon)
assert(loadfile("Core/HUDTransientFrames.lua"))("Offhand", addon)
addon.HUDTransientFrames.Install(hud, {Points = noop, Anchor = noop, Prepare = noop})
local hooks = 0
function hooksecurefunc(obj, key, callback)
    local original = obj[key]
    obj[key] = function(...) original(...); callback(...) end
    hooks = hooks + 1
end
-- The screenshot uses 2.5 physical pixels per world unit, with an 840px bottom inset.
WorldFrame = {GetBottom = function() return 336 end, GetEffectiveScale = function() return 1 end}
local fs = 0.394
local c = {textScaleY = 432/768, textSpacing = 6, textOffsetMax = 70, textOffsetAdjustment = 1,
    IsForbidden = no, IsProtected = no, xDir = 1}
CombatText = c
local function line()
    return {GetParent = function() return c end, GetEffectiveScale = function() return fs end,
        SetFontObject = noop, SetText = noop, SetTextColor = noop, SetAlpha = noop, Show = noop,
        SetTextHeight = noop, ClearAllPoints = noop,
        SetPoint = function(self, ...) self.point = {...} end,
        GetPoint = function(self) return unpack(self.point) end,
        GetTop = function(self) return WorldFrame:GetBottom()/fs + self.point[5] end,
        GetBottom = function(self) return self:GetTop() - 16 end}
end
if arg[1] then
    assert(loadfile(arg[1]))()
    setmetatable(c, {__index = CombatTextMixin})
    c.fontStringPool = {Acquire = line}
    CombatTextConstants = {MessageHeight = 16, CriticalHitMinHeight = 16}
    CombatTextUtil = {StandardScroll = noop}
else
    function c:InitializeFontString(f)
        f:SetPoint("TOP", WorldFrame, "BOTTOM", 0, self.textLocations.startY)
    end
    function c:EnumerateActiveFontStrings() return ipairs(self.activeFontStrings) end
    function c:AddMessage()
        local f = line()
        self:InitializeFontString(f)
        f.startY = self.textLocations.startY < self.textLocations.endY and f:GetBottom() or f:GetTop()
        f:SetPoint("TOP", WorldFrame, "BOTTOM", 0, f.startY)
        self.activeFontStrings[1] = f
    end
end
local function reset(down)
    c.activeFontStrings = {}
    c.textLocations = {startX = 0, endX = 0, startY = 216, endY = (down and 159 or 609) * c.textScaleY}
end
local function tick()
    c:AddMessage("100", noop, 0, 1, 0)
    return c.activeFontStrings[#c.activeFontStrings]:GetTop() * fs * 2.5
end
reset(false)
assert(tick() > 1800, "stock incoming text begins near the top of Mainhand")
hud:SetForeverCombatTextSpan(true)
hud:SetForeverCombatTextSpan(true)
assert(hooks == 1)
for _, down in ipairs({false, true}) do
    reset(down)
    local y = tick()
    assert(math.abs(y - 1380) < 17, "first incoming heal must start by the character")
    if arg[1] then
        local nextY = tick()
        assert(down and nextY > y or not down and nextY < y, "native stacking direction must survive")
    end
end
hud:SetForeverCombatTextSpan(false)
assert(c.textLocations.startY == 216 and c.textLocations.endY == 159 * c.textScaleY)
reset(false)
assert(tick() > 1800, "the installed post-hook must become inert on Restore")
print("PASS: Forever incoming combat text at a raised Mainhand origin")

