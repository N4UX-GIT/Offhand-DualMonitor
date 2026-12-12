-- Replay the native absolute measurement followed by a WorldFrame-relative anchor.
-- Pass build 71346's Blizzard_CombatText/Shared/CombatText.lua and optionally
-- CombatTextUtil.lua to exercise its pool consumer and scroll functions.
-- Geometry, glyph metrics and scale composition are models. Only WoW can test taint.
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
local bottom, fs, pixels = 336, 0.394, 2.5
WorldFrame = {GetBottom = function() return bottom end, GetEffectiveScale = function() return 1 end}
local c = {textScaleY = 432/768, textSpacing = 6, textOffsetMax = 70, textOffsetAdjustment = 1,
    IsForbidden = no, IsProtected = no, xDir = 1}
CombatText = c
local function line()
    return {GetParent = function() return c end, scale = 1, textScale = 1,
        GetEffectiveScale = function(self) return fs * self.scale end,
        GetScale = function(self) return self.scale end,
        SetScale = function(self, value) self.scale = value end,
        GetTextScale = function(self) return self.textScale end,
        SetTextScale = function(self, value) self.textScale = value end,
        SetFontObject = noop, SetText = noop, SetTextColor = noop, SetAlpha = noop, Show = noop,
        -- Model Blizzard replacing the text scale after the seed was positioned.
        SetTextHeight = function(self, height) self.textScale = height / 25 end, ClearAllPoints = noop,
        SetPoint = function(self, ...) self.point = {...} end,
        GetPoint = function(self) return unpack(self.point) end,
        GetTop = function(self) return WorldFrame:GetBottom()/self:GetEffectiveScale() + self.point[5] end,
        GetBottom = function(self) return self:GetTop() - 16 * self.textScale end}
end
if arg[1] then
    assert(loadfile(arg[1]))()
    setmetatable(c, {__index = CombatTextMixin})
    c.fontStringPool = {Acquire = line}
    CombatTextConstants = {MessageHeight = 25, CriticalHitMinHeight = 30, MessageScrollSpeed = 1.9}
    CombatTextUtil = {StandardScroll = noop}
    if arg[2] then assert(loadfile(arg[2]))() end
else
    function c:InitializeFontString(f)
        f:SetPoint("TOP", WorldFrame, "BOTTOM", 0, self.textLocations.startY)
    end
    function c:EnumerateActiveFontStrings() return ipairs(self.activeFontStrings) end
    function c:AddMessage()
        local f = line()
        self:InitializeFontString(f)
        local start = self.textLocations.startY
        if start < self.textLocations.endY then
            f.startY = math.max(f:GetBottom(), start - self.textOffsetMax)
        else
            f.startY = math.min(f:GetTop(), start + self.textOffsetMax)
        end
        f:SetTextHeight(25)
        f:SetPoint("TOP", WorldFrame, "BOTTOM", 0, f.startY)
        self.activeFontStrings[1] = f
    end
end
local function reset(down)
    c.activeFontStrings = {}
    local path = {startX = 0, endX = 0, startY = 216, endY = (down and 159 or 609) * c.textScaleY}
    c.textLocations = setmetatable({}, {__index = path, __newindex = function(_, key)
        error("Offhand wrote Blizzard scroll field " .. key)
    end})
    return path
end
local function tick(displayType)
    local locations = c.textLocations
    c:AddMessage("100", noop, 0, 1, 0, displayType)
    assert(c.textLocations == locations)
    local f = c.activeFontStrings[#c.activeFontStrings]
    local nativeScale = displayType == "crit" and 30 / 25 or 1
    assert(math.abs(f:GetEffectiveScale() * f:GetTextScale() - fs * nativeScale) < 0.0001, "glyph size changed")
    return f:GetTop() * f:GetEffectiveScale() * pixels
end
reset(false)
assert(tick() > 1800, "stock incoming text begins near the top of Mainhand")
hud:SetForeverCombatTextSpan(true)
hud:SetForeverCombatTextSpan(true)
assert(hooks == 1)
local function checkOrigin(center, tolerance)
    for _, down in ipairs({false, true}) do
        reset(down)
        local y = tick()
        assert(math.abs(y - center) < tolerance, "first incoming heal must start by the character")
        if not down and fs <= 1 then
            assert(c.activeFontStrings[1].scale == 1, "normal upward text must retain native scale")
        end
        if arg[2] then
            local f = c.activeFontStrings[1]
            f.scrollTime = CombatTextConstants.MessageScrollSpeed
            local _, last = CombatTextUtil.StandardScroll(c, f)
            local distance = last - f.startY
            assert(math.abs(distance - (down and -225 or 225) * c.textScaleY) < 0.001)
            if not down then
                cos = function(angle) return math.cos(math.rad(angle)) end
                sin = function(angle) return math.sin(math.rad(angle)) end
                local x, top = CombatTextUtil.FountainScroll(c, f)
                assert(math.abs(x) <= 151 and top > f.startY and top * f:GetEffectiveScale() < 432,
                    "fountain left Mainhand")
            end
        end
        if arg[1] then
            local nextY = tick()
            assert(down and nextY > y or not down and nextY < y, "native stacking direction must survive")
            reset(down)
            assert(math.abs(tick("crit") - center) < tolerance, "critical heal moved off center")
            assert(c.activeFontStrings[1].endY == 216)
            local crit = c.activeFontStrings[1]
            for _, height in ipairs({60, 45, 30}) do
                crit:SetTextHeight(height)
                assert(math.abs(crit:GetTextScale() * crit:GetEffectiveScale() - fs * height / 25) < 0.0001)
            end
        end
    end
end
checkOrigin(1380, 17)
bottom, fs, pixels = 1.799999833107, 0.36562499403954, 2560 / 768
checkOrigin(726, 20)
bottom, fs, pixels = 336, 0.394, 2.5
local custom = reset(false)
custom.startY = 200
assert(tick() > 1800, "custom origin must be left alone")
reset(false)
local protected = line()
protected.IsProtected = function() return true end
c:InitializeFontString(protected)
assert(protected.point[5] == 216 and protected.scale == 1)
local restricted = line()
restricted.IsAnchoringSecret = function() return true end
restricted.GetPoint = function() error("read restricted anchor") end
c:InitializeFontString(restricted)
assert(restricted.point[5] == 216 and restricted.scale == 1)
local secret = line()
issecretvalue = function(value) return value == 216 end
c:InitializeFontString(secret)
issecretvalue = nil
assert(secret.point[5] == 216 and secret.scale == 1)
fs = 1
checkOrigin(1380, 41)
fs = 0.394
reset(true)
local reused = line()
c:InitializeFontString(reused)
local count = hooks
reused.scale = 1
c:InitializeFontString(reused)
assert(hooks == count, "a reused line should have only one height hook")
reused.scale = 1
hud:SetForeverCombatTextSpan(false)
c:InitializeFontString(reused)
reused:SetTextHeight(25)
assert(reused.textScale == 1 and reused.scale == 1)
assert(c.textLocations.startY == 216 and c.textLocations.endY == 159 * c.textScaleY)
reset(false)
assert(tick() > 1800, "the installed post-hook must become inert on Restore")
print("PASS: Forever incoming combat text at a raised Mainhand origin")

