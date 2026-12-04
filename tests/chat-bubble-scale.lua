local addon = { modules = {}, db = { enabled = true }, isRetail = true }
local uiScale = 0.39375
UIParent = {
    GetEffectiveScale = function() return uiScale end,
    GetObjectType = function() return "Frame" end,
}

local inInstance, instanceType = false, "party"
local metrics = { isSpanned = true }
addon.Viewport = {
    GetMetrics = function() return metrics end,
    GetWorldTextScaleControl = function() return nil, nil end,
}
IsInInstance = function() return inInstance, inInstance and instanceType or "none" end

local font = { file = "Fonts\\FRIZQT__.TTF", height = 13, flags = "OUTLINE", writes = 0 }
ChatBubbleFont = {
    GetFont = function()
        if font.readUnavailable then
            font.readUnavailable = false
            error("font readback unavailable")
        end
        return font.file, font.height, font.flags
    end,
    SetFont = function(_, file, height, flags)
        if font.writeFailure == "error" then error("font write unavailable") end
        if font.writeFailure == "refused" then return false end
        if font.writeFailure == "ignored" then return end
        font.file, font.height, font.flags = file, height, flags
        if font.roundHeight then font.height = math.floor(height * 1024 + 0.5) / 1024 end
        if font.minimum then font.height = math.max(font.minimum, font.height) end
        font.readUnavailable = font.deferReadback
        font.writes = font.writes + 1
        return true
    end,
}

local function NewFontString()
    local fs = { text = "", width = 220, height = 13, shown = true }
    function fs:GetObjectType() return "FontString" end
    function fs:SetFont(file, height, flags)
        self.file, self.fontHeight, self.flags = file, height, flags
        self.height = height
        return true
    end
    function fs:GetFont() return self.file or font.file, self.fontHeight or 13, self.flags or "" end
    function fs:SetText(value) self.text = value end
    function fs:GetText() return self.text end
    function fs:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
    function fs:GetTextColor() return 1, 1, 1, 1 end
    function fs:SetWidth(value) self.width = value end
    function fs:GetUnboundedStringWidth() return #self.text * 7 end
    function fs:GetStringWidth() return math.min(self.width, #self.text * 7) end
    function fs:GetStringHeight()
        local lines = math.max(1, math.ceil((#self.text * 7) / math.max(1, self.width)))
        return lines * (self.fontHeight or 13)
    end
    function fs:SetJustifyH() end
    function fs:SetJustifyV() end
    function fs:SetWordWrap() end
    function fs:SetNonSpaceWrap() end
    function fs:SetPoint() end
    return fs
end

local createdFrames, eventFrames, replacementFrames = {}, {}, {}
local function NewTexture()
    local t = { shown = false }
    function t:SetAtlas(name, useSize) self.atlas, self.useAtlasSize = name, useSize end
    function t:SetTexture(path) self.texture = path end
    function t:SetSize(w, h) self.width, self.height = w, h end
    function t:ClearAllPoints() self.points = {} end
    function t:SetPoint(...) self.points = { ... } end
    function t:Show() self.shown = true end
    return t
end

function CreateFrame(_, _, parent, template)
    local f = { parent = parent, template = template, shown = false, points = {}, scripts = {} }
    createdFrames[#createdFrames + 1] = f
    function f:RegisterEvent(event) self.registered = self.registered or {}; self.registered[event] = true end
    function f:SetScript(name, callback) self.scripts[name] = callback end
    function f:SetBackdrop(info) self.backdrop = info end
    function f:SetBackdropColor(...) self.backdropColor = { ... } end
    function f:SetBackdropBorderColor(...) self.borderColor = { ... } end
    function f:SetFrameStrata(value) self.strata = value end
    function f:SetFrameLevel(value) self.level = value end
    function f:EnableMouse(value) self.mouse = value end
    function f:Hide() self.shown = false end
    function f:Show() self.shown = true end
    function f:SetAlpha(value) self.alpha = value end
    function f:SetScale(value) self.scale = value end
    function f:SetSize(w, h) self.width, self.height = w, h end
    function f:GetWidth() return self.width end
    function f:GetHeight() return self.height end
    function f:GetScale() return self.scale or 1 end
    function f:GetEffectiveScale() return (self.scale or 1) * uiScale end
    function f:GetObjectType() return "Frame" end
    function f:CreateFontString() self.createdFont = NewFontString(); return self.createdFont end
    function f:CreateTexture() self.createdTexture = NewTexture(); return self.createdTexture end
    function f:ClearAllPoints() self.points = {} end
    function f:SetPoint(point, relative, relativePoint, x, y)
        if relative and relative.rejectAnchor then error("relative frame cannot be anchored") end
        self.points = {point, relative, relativePoint, x, y}
    end
    function f:GetNumPoints() return #self.points > 0 and 1 or 0 end
    function f:GetPoint() return unpack(self.points) end
    if parent == UIParent and template == "BackdropTemplate" then
        replacementFrames[#replacementFrames + 1] = f
    else
        eventFrames[#eventFrames + 1] = f
    end
    return f
end

local function Bubble(scale, inherited)
    return {
        scale = scale,
        writes = 0,
        inherited = inherited or function() return 1 end,
        IsForbidden = function(self) return self.forbidden end,
        IsProtected = function(self) return self.protected end,
        IsShown = function(self) return not self.hidden end,
        GetScale = function(self) return self.scale end,
        GetEffectiveScale = function(self) return self.scale * self.inherited() end,
        SetScale = function(self, value)
            assert(not self.forbidden and not self.protected)
            self.scale, self.writes = value, self.writes + 1
        end,
    }
end

local function ForeverBubble(text, alpha)
    local fs = NewFontString()
    fs:SetText(text)
    fs:SetFont(font.file, 13, font.flags)
    local child = {
        alpha = alpha or 1,
        alphaWrites = 0,
        points = { "CENTER", nil, "CENTER", 0, 0 },
    }
    child.String = fs
    function child:IsForbidden() return self.forbidden == true end
    function child:IsProtected() return self.protected == true end
    function child:GetRegions() return fs end
    function child:GetAlpha() return self.alpha end
    function child:SetAlpha(value) self.alpha, self.alphaWrites = value, self.alphaWrites + 1 end
    function child:GetObjectType() return "Frame" end
    function child:GetWidth() return 64 end
    function child:GetHeight() return 44 end
    function child:GetScale() return 1 end
    function child:GetEffectiveScale() return 1 end
    function child:GetNumPoints() return 1 end
    function child:GetPoint() return unpack(self.points) end

    local outer = Bubble(1)
    outer.child = child
    outer.hooks = {}
    outer.points = { "CENTER", UIParent, "CENTER", 50, 80 }
    function outer:GetChildren() return self.child end
    function outer:GetParent() return UIParent end
    function outer:GetObjectType() return "Frame" end
    function outer:GetWidth() return 64 end
    function outer:GetHeight() return 44 end
    function outer:GetNumPoints() return 1 end
    function outer:GetPoint() return unpack(self.points) end
    function outer:HookScript(name, callback) self.hooks[name] = callback end
    return outer, child, fs
end

local bubbles, ticks, tick = {}, 0
C_ChatBubbles = {
    GetAllChatBubbles = function() return bubbles end,
}
C_Timer = {
    NewTicker = function(interval, callback)
        assert(interval >= 0.1)
        ticks, tick = ticks + 1, callback
        return {}
    end,
    After = function(_, callback) callback() end,
}

local function Near(actual, expected)
    assert(math.abs(actual - expected) < 0.00001,
        string.format("expected %.5f, got %.5f", expected, actual))
end

assert(loadfile("Core/ChatBubbles.lua"))("Offhand", addon)
dofile("tests/support/core-bridges.lua").Load(addon, { "Bridges/EllesmereUI/Windows.lua" })
local module = addon.modules.ChatBubbles
module:Initialize(); module:Initialize()
assert(ticks == 1, "Initialization must not duplicate the watcher")
assert(#eventFrames == 1, "The lifecycle event frame must be created once")
for _, event in ipairs({
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE", "CHAT_MSG_MONSTER_SAY",
    "CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_EMOTE", "CHAT_MSG_PARTY",
    "CHAT_MSG_RAID", "CHAT_MSG_INSTANCE_CHAT",
}) do
    assert(eventFrames[1].registered[event], event .. " must trigger immediate bubble acquisition")
end

-- Existing non-Forever behavior remains unchanged.
local native = Bubble(1)
local inherited = Bubble(1, function() return uiScale end)
local custom = Bubble(0.8)
bubbles = { native, inherited, custom }
tick()
Near(native.scale, uiScale); Near(inherited.scale, 1); Near(custom.scale, uiScale * 0.8)
for _ = 1, 20 do tick() end
assert(native.writes == 1 and custom.writes == 1 and inherited.writes == 0,
    "Stable scales must not be rewritten or compounded")
uiScale = 0.5
module:ApplyLayout()
Near(native.scale, 0.5); Near(inherited.scale, 1); Near(custom.scale, 0.4)

-- Retail's forbidden instance path still uses and restores the shared font.
inInstance = true
tick()
Near(native.scale, 1); Near(inherited.scale, 1); Near(custom.scale, 0.8)
Near(font.height, 6.5)
local fontWrites = font.writes
tick()
assert(font.writes == fontWrites, "Stable instance font must not be rewritten")
inInstance = false
tick()
Near(font.height, 13)

-- Forever equal-height spans stay entirely native, protecting unaffected users.
addon.isRetail, addon.isForever = false, true
addon.Viewport.GetWorldTextScaleControl = function() return "WorldTextScale_v2", 0.5 end
metrics = { isSpanned = true, physicalHeight = 1080, gamePixelHeight = 1080,
    gamePixelLeft = 0, gamePixelBottom = 0 }
addon.db.speechBubbleCompensation = true
addon.db.speechBubbleScale = 1
local outer, child, nativeFS = ForeverBubble("Test")
bubbles = { outer }
tick()
Near(outer.scale, 1); Near(child.alpha, 1)
assert(#replacementFrames == 0, "Equal-height users must retain native bubbles")
local diagnostics = module:GetDiagnostics()
assert(diagnostics.replacementMode == "equal-height-native"
    and diagnostics.visualManaged == 0)

-- A mixed-height span receives one UIParent-owned classic replacement. Only
-- native alpha changes; Blizzard's root scale, points and dimensions do not.
metrics = { isSpanned = true, physicalHeight = 2560, gamePixelHeight = 1440,
    gamePixelLeft = 1440, gamePixelBottom = 6 }
addon.db.speechBubbleScale = 1.1
eventFrames[1].scripts.OnEvent(nil, "CHAT_MSG_SAY")
assert(#replacementFrames == 1, "Mixed-height span must create one replacement")
local replacement = replacementFrames[1]
assert(replacement.shown and replacement.alpha == 1 and replacement.scale == 1.1)
assert(replacement.text.text == "Test" and replacement.text.fontHeight == 13)
assert(replacement.backdrop.bgFile == "Interface\\Tooltips\\ChatBubble-Background"
    and replacement.backdrop.edgeFile == "Interface\\Tooltips\\ChatBubble-Backdrop")
assert(replacement.tail.atlas == "ChatBubble-NineSlice-Tail")
Near(child.alpha, 0); Near(outer.scale, 1)
assert(outer.writes == 0, "Forever's native root must never be scaled")
local alphaWrites = child.alphaWrites
tick()
assert(#replacementFrames == 1 and child.alphaWrites == alphaWrites,
    "Stable replacements must be pooled and must not rewrite native alpha")

do
    -- Synthetic body geometry that reproduces the reported 68 px reading
    -- with the old outer-center anchor. Use the same units as the live macro.
    local outerCenter, nativeBottom = 330, 300.25
    local pixelsPerUnit = metrics.physicalHeight / 768
    local function liftPixels()
        local point, relative, relativePoint, _, dy = replacement:GetPoint()
        local scale = replacement:GetEffectiveScale()
        local baseline
        if relative == outer and relativePoint == "CENTER" then
            baseline = outerCenter * outer:GetEffectiveScale()
        else
            assert(relative == child and relativePoint == "BOTTOM")
            baseline = nativeBottom * child:GetEffectiveScale()
        end
        if point == "CENTER" then baseline = baseline - replacement:GetHeight() * scale / 2 end
        return (baseline + (dy or 0) * scale - nativeBottom * child:GetEffectiveScale()) * pixelsPerUnit
    end
    Near(liftPixels(), 0)
    -- The child has no GetBottom method at acquisition. The anchor still
    -- follows its bottom center when Blizzard lays out the native body.
    local point, relative, relativePoint, dx, dy = replacement:GetPoint()
    assert(point == "BOTTOM" and relative == child and relativePoint == "BOTTOM"
        and (dx or 0) == 0 and (dy or 0) == 0, "Replacement must stay centered over the native lower edge")
    nativeBottom = nativeBottom + 40
    Near(liftPixels(), 0) -- no layout tick between engine movement and rendering
    local oldHeight = replacement.height
    nativeFS:SetText(string.rep("A longer test line ", 10))
    addon.db.speechBubbleScale = 0.8
    tick()
    assert(replacement.text.text == nativeFS:GetText() and replacement.height > oldHeight
        and replacement.scale == 0.8, "Reused bubbles must refresh text, size and slider scale")
    Near(liftPixels(), 0)
    addon.db.speechBubbleScale = 1.1
end
diagnostics = module:GetDiagnostics()
assert(diagnostics.replacementEligible and diagnostics.visualManaged == 1
    and diagnostics.visualNativeAnchors and diagnostics.replacementConflict == "none")

-- User disable is fail-open and restores Blizzard's child exactly once.
addon.db.speechBubbleCompensation = false
tick()
Near(child.alpha, 1)
assert(not replacement.shown and replacement:GetNumPoints() == 0)
diagnostics = module:GetDiagnostics()
assert(diagnostics.replacementMode == "user-disabled" and diagnostics.visualManaged == 0)

-- The pool is reused when compensation returns.
addon.db.speechBubbleCompensation = true
for _, restriction in ipairs({"forbidden", "protected", "rejectAnchor"}) do
    child[restriction] = true
    tick()
    assert(not replacement.shown and child.alpha == 1 and replacement:GetNumPoints() == 0,
        "The native visual body must remain visible if anchoring is unavailable: " .. restriction)
    child[restriction] = nil
end
tick()
assert(#replacementFrames == 1 and replacement.shown)
Near(child.alpha, 0)

-- An active native body can become restricted before the next layout pass.
-- Drop the attachment now and restore its alpha once it can be accessed.
local claimedAlphaWrites = child.alphaWrites
child.forbidden = true
tick()
assert(not replacement.shown and replacement:GetNumPoints() == 0 and child.alphaWrites == claimedAlphaWrites)
child.forbidden = false
addon.db.speechBubbleCompensation = false
tick()
Near(child.alpha, 1)
assert(child.alphaWrites == claimedAlphaWrites + 1)
addon.db.speechBubbleCompensation = true
tick()
Near(child.alpha, 0)

-- EllesmereUI explicitly owns bubbles when its customization is enabled.
EllesmereUI = { GetActiveProfileData = function()
    return { chatBubbles = { enabled = true } }
end }
tick()
Near(child.alpha, 1)
assert(not replacement.shown)
diagnostics = module:GetDiagnostics()
assert(diagnostics.replacementMode == "yielding"
    and diagnostics.replacementConflict == "EllesmereUI")
EllesmereUI = nil

-- A party dungeon keeps forbidden roots native. Its shared font follows the
-- usable height and slider without compounding even with native rounding.
tick(); Near(child.alpha, 0)
metrics.isSpanned = false
tick(); Near(child.alpha, 1)
assert(not replacement.shown)
metrics.isSpanned = true
inInstance = true
local enumerate = C_ChatBubbles.GetAllChatBubbles
local enumerations = 0
C_ChatBubbles.GetAllChatBubbles = function(includeForbidden)
    enumerations = enumerations + 1
    if includeForbidden then return {{IsForbidden = function() return true end}} end
    return {}
end
font.roundHeight = true
tick(); Near(child.alpha, 1)
assert(not replacement.shown and enumerations == 0)
local function CheckDungeonFont()
    local expected = 13 * (metrics.gamePixelHeight / metrics.physicalHeight) * addon.db.speechBubbleScale
    assert(math.abs(font.height - expected) < 0.001)
end
CheckDungeonFont()
fontWrites = font.writes
for _ = 1, 20 do tick() end
assert(font.writes == fontWrites and enumerations == 0, "rounded font readback must remain stable")
addon.db.speechBubbleScale = 0.50
eventFrames[1].scripts.OnEvent(nil, "CHAT_MSG_PARTY")
CheckDungeonFont()
assert(enumerations == 0, "no dungeon bubble frame is needed to size its font")
addon.db.speechBubbleScale = 1.50
tick(); CheckDungeonFont()
diagnostics = module:GetDiagnostics()
assert(diagnostics.replacementMode == "party-native-font" and diagnostics.fontManaged
    and diagnostics.forbidden == 1 and diagnostics.visualManaged == 0)

instanceType = "raid"
tick(); Near(font.height, 13)
diagnostics = module:GetDiagnostics()
assert(diagnostics.replacementMode == "instance-native")
instanceType = "party"
tick(); CheckDungeonFont()
metrics.gamePixelHeight = metrics.physicalHeight
tick(); Near(font.height, 13)
metrics.gamePixelHeight = 1440
tick(); CheckDungeonFont()
addon.db.speechBubbleCompensation = false
tick(); Near(font.height, 13)
addon.db.speechBubbleCompensation = true
tick(); CheckDungeonFont()
metrics.isSpanned = false
tick(); Near(font.height, 13)
metrics.isSpanned = true
tick(); CheckDungeonFont()
eventFrames[1].scripts.OnEvent(nil, "PLAYER_LOGOUT")
Near(font.height, 13)

font.minimum = 8
addon.db.speechBubbleScale = 0.5
tick(); Near(font.height, 8)
fontWrites = font.writes
tick()
assert(font.writes == fontWrites and module:GetDiagnostics().replacementMode == "party-font-unavailable",
    "a refused size must not compound the font or trigger a write every tick")
inInstance = false
tick(); Near(font.height, 13)
font.minimum = nil
inInstance = true
font.deferReadback = true
tick()
assert(module:GetDiagnostics().replacementMode == "party-font-unavailable")
font.deferReadback = false
fontWrites = font.writes
tick(); CheckDungeonFont()
assert(font.writes == fontWrites and module:GetDiagnostics().replacementMode == "party-native-font",
    "recovering a failed readback must confirm the first write without reapplying it")
eventFrames[1].scripts.OnEvent(nil, "PLAYER_LOGOUT")
Near(font.height, 13)

tick(); CheckDungeonFont()
inInstance = false
font.readUnavailable = true
fontWrites = font.writes
tick()
assert(module:GetDiagnostics().fontManaged and font.writes == fontWrites)
for _, failure in ipairs({"error", "refused", "ignored"}) do
    font.writeFailure = failure
    tick(); CheckDungeonFont()
    assert(module:GetDiagnostics().fontManaged, "failed restore lost the original font: " .. failure)
end
font.writeFailure = nil
tick(); Near(font.height, 13)
tick()
assert(not module:GetDiagnostics().fontManaged and font.writes == fontWrites + 1,
    "retry must restore exactly once when the native font becomes writable")

inInstance = true
tick(); CheckDungeonFont()
inInstance = false
font.deferReadback = true
tick(); Near(font.height, 13)
assert(module:GetDiagnostics().fontManaged, "wait for a readable restoration result")
font.deferReadback = false
inInstance = true
fontWrites = font.writes
tick(); CheckDungeonFont()
tick()
assert(font.writes == fontWrites + 1, "re-entering before the restore readback must reuse the original baseline")
inInstance = false
font.writeFailure = "refused"
tick()
font.writeFailure = nil
font.height = 22
fontWrites = font.writes
tick()
assert(font.height == 22 and font.writes == fontWrites and not module:GetDiagnostics().fontManaged,
    "a newer external setting must survive a pending restore")
-- On login inside the dungeon, abstain until the one-time legacy check
-- reads the native baseline; otherwise it can mistake the adjusted font for
-- the old undersized setting on the next tick.
local loginAddon = {isForever = true, modules = {}, db = {enabled = true, speechBubbleScale = 0.5},
    Viewport = addon.Viewport}
assert(loadfile("Core/ChatBubbles.lua"))("Offhand", loginAddon)
local loginBubbles = loginAddon.modules.ChatBubbles
inInstance = true
font.readUnavailable = true
loginBubbles:ApplyLayout()
assert(font.height == 22 and font.writes == fontWrites)
loginBubbles:ApplyLayout()
Near(font.height, 22 * 1440 / 2560 * 0.5)
inInstance = false
loginBubbles:ApplyLayout()
Near(font.height, 22)
font.height = 13
inInstance = true

-- External ownership acquired mid-dungeon survives stable ticks, slider
-- updates and instance exit. A later dungeon may use the new baseline.
tick(); CheckDungeonFont()
font.height = 20
fontWrites = font.writes
tick(); addon.db.speechBubbleScale = 1; tick()
assert(font.height == 20 and font.writes == fontWrites
    and module:GetDiagnostics().replacementMode == "party-font-yielding")
inInstance = false
tick(); Near(font.height, 20)
inInstance = true
tick(); Near(font.height, 20 * 1440 / 2560)
EllesmereUI = { GetActiveProfileData = function() return {chatBubbles = {enabled = true}} end }
tick(); Near(font.height, 20)
assert(module:GetDiagnostics().replacementMode == "yielding")
EllesmereUI = nil
inInstance = false
font.roundHeight = false
C_ChatBubbles.GetAllChatBubbles = enumerate

-- An already-hidden child is assumed to belong to another addon and is never claimed.
local ownedOuter, ownedChild = ForeverBubble("Owned elsewhere", 0)
bubbles = { ownedOuter }
tick()
Near(ownedChild.alpha, 0)
assert(not replacement.shown, "Unknown alpha ownership must remain untouched")

-- Startup recovery must not overwrite a later external font owner.
font.height = 21
module:ApplyLayout()
Near(font.height, 21)

addon.db.enabled = false
bubbles = { outer }
tick()
Near(child.alpha, 1); Near(outer.scale, 1)
diagnostics = module:GetDiagnostics()
assert(diagnostics.replacementMode == "offhand-disabled")

C_ChatBubbles = nil
addon.db.enabled = true
tick()
diagnostics = module:GetDiagnostics()
assert(not diagnostics.supported and diagnostics.visible == 0)

print("PASS: native client scaling, Retail font fallback, immediate topology-scoped Forever replacement, classic assets, pooling, ownership yielding, diagnostics and restoration")

-- Accessible native bubbles clamp against Mainhand rather than the full stacked
-- window. No world-space anchor, child, font or text mutation is needed.
addon.isForever, addon.isRetail = false, true
inInstance, uiScale = false, 0.5
addon.db.speechBubbleCompensation = true
EllesmereUI = nil
UIParent.GetWidth = function() return 1000 end
UIParent.GetHeight = function() return 800 end
metrics = {isSpanned=true, gameLeft=0,gameRight=1000,gameBottom=0,gameTop=400}
local bounded = Bubble(1)
local bubbleInsets, clampWrites, bubbleClamped = {0,0,0,0}, 0, false
bounded.GetClampRectInsets = function() return unpack(bubbleInsets) end
bounded.SetClampRectInsets = function(_, ...) bubbleInsets={...}; clampWrites=clampWrites+1 end
bounded.IsClampedToScreen = function() return bubbleClamped end
bounded.SetClampedToScreen = function(_, value) bubbleClamped=value end
bounded.SetPoint = function() error("native bubble anchor must remain engine-owned") end
C_ChatBubbles = {GetAllChatBubbles=function() return {bounded} end}
module:ApplyLayout()
assert(bubbleClamped and bubbleInsets[3] == 400,
    "stacked bubbles must reserve the upper workspace with physical-scale-aware clamp bounds")
local unchanged = clampWrites
module:ApplyLayout()
assert(clampWrites == unchanged, "unchanged bubble bounds must not churn")
bounded.protected = true
metrics.gameTop = 350
module:ApplyLayout()
assert(clampWrites == unchanged, "protected bubbles must receive no clamp writes")
bounded.protected = false
addon.db.speechBubbleCompensation = false
module:ApplyLayout()
assert(not bubbleClamped and bubbleInsets[3] == 0,
    "turning off compensation must restore the original native clamp")
addon.db.speechBubbleCompensation = true
module:ApplyLayout()
metrics.isSpanned = false
module:ApplyLayout()
assert(not bubbleClamped and bubbleInsets[3] == 0, "restored windows must restore native bubble bounds")
print("PASS: stacked native bubble clamping, protection, idempotence and restoration")
