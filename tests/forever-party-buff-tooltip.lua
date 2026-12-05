-- The stock party hover panel is a parentless Frame. Its 15-unit icons
-- inherit the panel's scale, even though it is anchored to a party button.
local addon = { isForever = true, modules = {}, db = { enabled = true } }
local spanned, combat, customParty = true, false, false
addon.Viewport = { GetMetrics = function() return { isSpanned = spanned } end }
addon.HUDCompatibility = { HasCustomPartyFrames = function() return customParty end }
InCombatLockdown = function() return combat end
UIParent = { GetEffectiveScale = function() return 0.40 end }
local tip = { scale = 1, writes = 0 }
function tip:GetParent() return self.parent end
function tip:GetScale() return self.scale end
function tip:SetScale(value)
    assert(not combat, "party popup changed in combat")
    self.scale, self.writes = value, self.writes + 1
end
function tip:IsForbidden() return self.forbidden end
function tip:IsProtected() return self.protected end
PartyMemberBuffTooltip = tip
assert(loadfile("Core/PopupBounds.lua"))("Offhand", addon)
local function layout() addon.PopupBounds:ApplyLayout() end

layout()
assert(tip.scale == 0.40 and tip.writes == 1, "prepare the hidden stock popup at the HUD scale")
local reports = table.concat(addon.PopupBounds:GetTooltipPresentationDiagnostics(), "\n")
assert(reports:match("PartyMemberBuffTooltip=[^\n]*localScale=0%.400[^\n]*uiScale=0%.400"))
layout()
assert(tip.writes == 1)
combat = true
UIParent.GetEffectiveScale = function() return 0.52 end
layout()
assert(tip.scale == 0.40, "retain the prepared scale through combat")
combat = false
layout()
assert(tip.scale == 0.52)
spanned = false
layout()
assert(tip.scale == 1, "release when returning to one screen")
spanned = true
tip.parent = UIParent
layout()
assert(tip.scale == 1, "a popup already inheriting UIParent needs no correction")
tip.parent = nil
for _, key in ipairs({ "forbidden", "protected" }) do
    tip[key] = true
    layout()
    assert(tip.scale == 1)
    tip[key] = false
end
layout()
customParty = true
layout()
assert(tip.scale == 1, "release for an external party frame owner")
customParty = false
local groupOwner
addon.Bridges = { FirstRoleOwner = function(_, role) return role == "hud.groupFrames" and groupOwner end }
layout()
groupOwner = "replacement"
layout()
assert(tip.scale == 1, "release for a replacement that owns all group frames")
groupOwner = nil
layout()
tip.scale = 0.8
layout()
addon.db.enabled = false
layout()
assert(tip.scale == 0.8, "an external scale change must survive release")
print("PASS: Forever party buff hover panel follows HUD scale and preserves combat and external ownership")
