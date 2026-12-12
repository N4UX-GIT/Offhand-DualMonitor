-- The extended report is on demand. It must not alter a secure vendor unit,
-- read its children while forbidden, or include a target name or other text.
local data
local api = {BRIDGE_CONTRACT = 1, RegisterAddonData = function(id, value)
    assert(id == "EllesmereUI")
    data = value
end}
assert(loadfile("Bridges/EllesmereUI/Bridge.lua"))("Offhand", {API = api})
local diag, layerDiag
for _, entry in ipairs(data.diagnostics) do
    if entry.label == "EllesmereTarget" then diag = entry
    elseif entry.label == "EllesmereTargetLayers" then layerDiag = entry end
end
assert(diag and diag.slot == "compat.head" and diag.detect.forever and diag.detect.loaded == "EllesmereUIUnitFrames")
assert(layerDiag and layerDiag.slot == "compat.head" and layerDiag.detect.forever and layerDiag.detect.loaded == "EllesmereUIUnitFrames")
assert(data.frameRules.diagnosticFrame[1] == "EllesmereUIUnitFrames_Target")

local source, selected, targetName = "eui", true, "Private target name"
EllesmereUI = {_ModuleNS = {EllesmereUIUnitFrames = {GetUnitFrameSource = function(unit)
    assert(unit == "target")
    return source
end}}}
UnitExists = function(unit) assert(unit == "target"); return selected end
UnitName = function(unit) assert(unit == "target"); return targetName end
UnitHealth = function(unit) assert(unit == "target"); return 100 end
UnitPower = function(unit) assert(unit == "target"); return 0 end
local secret = {}
issecretvalue = function(value) return rawequal(value, secret) end
local function region(text, value)
    return {IsVisible = function() return true end, GetText = function() return text end,
        GetValue = function() return value end}
end
local visible, forbidden, unit = true, false, "target"
local root = {IsForbidden = function() return forbidden end, IsVisible = function() return visible end,
    GetAttribute = function(_, key) assert(key == "unit"); return unit end,
    GetEffectiveAlpha = function() return 0.9 end,
    LeftText = region(targetName), RightText = region("Private health label"), CenterText = region(""),
    Health = region(nil, 100), Power = region(nil, 0)}
EllesmereUIUnitFrames_Target = root
local actual = diag.value()
assert(actual == "selected=yes,source=eui,root=visible,unit=target,alpha=0.90,health=nonzero-match,power=zero-match,text(L/R/C/X)=target-name/text/empty/missing")
targetName = "Next private target"
UnitHealth = function() return 37 end
assert(diag.value():find("health=nonzero-diff", 1, true))
assert(diag.value():find("=text/text/empty/missing", 1, true))
visible, unit = false, "focus"
root.GetEffectiveAlpha = function() return 0 end
assert(diag.value():find("root=hidden,unit=other,alpha=0.00", 1, true))
visible = true
root.LeftText = region(secret)
root.Health = region(nil, secret)
unit = secret
local limited = diag.value()
assert(limited:find("unit=unknown", 1, true) and limited:find("health=visible", 1, true)
    and limited:find("=unset-or-unavailable/text/empty/missing", 1, true))
forbidden = true
root.GetAttribute = function() error("forbidden frame was queried") end
assert(diag.value() == "selected=yes,source=eui,root=restricted")
EllesmereUIUnitFrames_Target = nil
source, selected = "blizzard", false
assert(diag.value() == "selected=no,source=blizzard,root=missing")
source = "hidden"
assert(diag.value() == "selected=no,source=hidden,root=missing")
EllesmereUI = nil
assert(diag.value() == "selected=no,source=unknown,root=missing")
assert(layerDiag.value() == "root=missing")

-- Layer diagnostics: overlay, clip, border, health fill texture, and PP.mult
local layerHealthTex = {
    IsVisible = function() return true end,
    GetEffectiveAlpha = function() return 0.9 end,
}
local layerRoot = {
    IsForbidden = function() return false end,
    IsVisible = function() return true end,
    _textOverlay = { IsVisible = function() return true end, GetFrameLevel = function() return 25 end },
    _barClip = { IsVisible = function() return true end, GetFrameLevel = function() return 5 end, DoesClipChildren = function() return true end },
    unifiedBorder = { IsVisible = function() return true end, GetFrameLevel = function() return 15 end },
    Health = { GetStatusBarTexture = function() return layerHealthTex end },
}
EllesmereUIUnitFrames_Target = layerRoot
EllesmereUI = { PP = { mult = 1.2277 } }
assert(layerDiag.value() == "overlay=visible@25,clip=visible@5:clip,border=visible@15,fillTex=visible/0.90,mult=1.2277",
    "Target layer diagnostics mismatch: " .. tostring(layerDiag.value()))

layerRoot._textOverlay.GetFrameLevel = function() return secret end
layerHealthTex.GetEffectiveAlpha = function() return secret end
EllesmereUI.PP.mult = secret
assert(layerDiag.value() == "overlay=visible,clip=visible@5:clip,border=visible@15,fillTex=visible,mult=unknown",
    "Secret frame levels or mult must degrade safely: " .. tostring(layerDiag.value()))

layerRoot.IsForbidden = function() return true end
assert(layerDiag.value() == "root=restricted")
EllesmereUIUnitFrames_Target = nil
EllesmereUI = nil
print("PASS EllesmereUI target diagnostics")
