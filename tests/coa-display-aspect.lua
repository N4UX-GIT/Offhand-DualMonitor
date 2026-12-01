local current, clock, combat, resets, layouts, pending
local addon = {db = {enabled = true}, Viewport = {}}
function addon:ApplyFullLayout() layouts = layouts + 1 end
InCombatLockdown = function() return combat end
GetCVar = function(key) assert(key == "gxResolution"); return current end
SetCVar = function(key, value) assert(key == "gxResolution"); current = value end
RestartGx = function() resets = resets + 1 end
GetTime = function() return clock end
C_Timer = {After = function(delay, fn) pending = fn end}
OffhandCoAWindow = {token = "span"}
assert(loadfile("Core/CoADisplay.lua"))("Offhand", addon)
OffhandDB = {}
clock, resets, layouts, current = 0, 0, 0, "2560x1440"
addon:ApplyCoADisplay("spanned", 3840, 2160)
assert(not pending and not OffhandDB.coaDisplayResolution)
combat = true
addon:ApplyCoADisplay("spanned", 4000, 2560)
assert(resets == 0)
combat = false
addon:ApplyCoADisplay("spanned", 4000, 2560)
assert(current == "4000x2560" and resets == 1 and OffhandDB.coaDisplayResolution.original == "2560x1440")
addon.Viewport.observedWrathTopology = {}
addon:ApplyCoADisplay("spanned", 4000, 2560)
pending()
assert(layouts == 0)
clock = 2
pending()
assert(layouts == 1 and resets == 1)
OffhandCoAWindow = {token = "restore"}
addon.db.enabled = false
addon:ApplyCoADisplay("restored")
assert(current == "2560x1440" and resets == 2)
addon:ApplyCoADisplay("restored")
assert(not OffhandDB.coaDisplayResolution)
OffhandDB.coaDisplayResolution = {original = "2560x1440", applied = "4000x2560"}
current = "1920x1080"
addon:ApplyCoADisplay("restored")
assert(current == "1920x1080" and not OffhandDB.coaDisplayResolution)
print("PASS: CoA resolution ownership, delayed scale, graphics restart and restore")

addon.db.enabled = true
OffhandCoAWindow.token = "new-span"
addon:ApplyCoADisplay("spanned", 3000, 1920)
assert(current == "3000x1920" and OffhandDB.coaDisplayResolution.original == "1920x1080")
OffhandCoAWindow.token = "new-restore"
addon.db.enabled = false
addon:ApplyCoADisplay("restored")
assert(current == "1920x1080")
