-- Forever 71542, EllesmereUI 10.2. Its Forever Classic wizard writes toasts,
-- selects Modern (1) and returns from Apply immediately before reloading.
local timers, writes = {}, {}
local s, record
local addon = {
    isForever = true, db = {enabled = true},
    Viewport = {GetMetrics = function() return {isSpanned = not s.single} end},
    Mainhand = {GetGeometrySignature = function() return s.geometry end},
    MainhandCompatibility = {IsNativeGamepadInterface = function() return s.gamepad end},
    HUD = {GetForeverEditModeLayoutStatus = function() return s end},
}
local layout = {}
EllesmereUI = {_SetupWizard = {_Layout = layout}}
UnitGUID = function() return s.guid end
InCombatLockdown = function() return s.locked end
UnitAffectingCombat = function() return s.combat end
EditModeManagerFrame = {
    IsShown = function() return s.editor end, HasActiveChanges = function() return s.unsaved end,
}
C_EditMode = {
    SetActiveLayout = function(id)
        writes[#writes + 1] = id
        if not s.refuse then s.activeID = id end
    end,
    SaveLayouts = function() error("wizard must not write native layouts") end,
}
C_AddOns = {GetAddOnMetadata = function() return "10.2" end}
C_Timer = {After = function(_, fn) timers[#timers + 1] = fn end}
hooksecurefunc = function(t, key, after)
    local before = assert(t[key])
    t[key] = function(...)
        local result = before(...)
        after(...)
        return result
    end
end
function layout.WriteChatToasts() end
function EllesmereUI.UseModernEditMode() C_EditMode.SetActiveLayout(1) end
function layout.Apply(st)
    if not st.skip then layout.WriteChatToasts(nil, nil, st) end
    if st.layout == "foreverclassic" and not st.keep then EllesmereUI.UseModernEditMode() end
    if st.beforeReturn then st.beforeReturn() end
    return true
end
local function reset()
    s = {activeID = 7, preferredID = 7, preferredName = "Offhand Main", preferredAvailable = true,
        guid = "Player-1", geometry = "5120x1440-right"}
    record = {generatedID = 7, generatedName = s.preferredName, geometrySignature = s.geometry,
        ownerGUID = s.guid, sourcePreset = true, sourceID = 1, modernProjection = true}
    OffhandCharDB, writes = {mainhandLayout = record}, {}
end
reset()
local bridges = dofile("tests/support/core-bridges.lua").Load(addon, {
    "Bridges/Shared/HUDGeometry.lua", "Bridges/EllesmereUI/Layout.lua", "Bridges/EllesmereUI/Windows.lua",
})
bridges:BeginSession()
local function drain()
    while #timers > 0 do table.remove(timers, 1)() end
end
local function expect(sequence)
    assert(table.concat(writes, ",") == sequence, "unexpected layout sequence " .. table.concat(writes, ","))
end
assert(layout.Apply({layout = "foreverclassic"}))
expect("1,7")
assert(s.activeID == 7, "restore before Apply returns")
C_EditMode.SetActiveLayout(1) -- later deliberate Blizzard selection
drain()
expect("1,7,1")
assert(s.activeID == 1)

for _, invalidate in ipairs({
    function() s.locked = true end, function() s.combat = true end,
    function() s.gamepad = true end, function() s.single = true end,
    function() s.editor = true end, function() s.unsaved = true end,
    function() s.geometry = "changed" end, function() s.guid = "other character" end,
    function() s.preferredID = 8 end, function() s.recoveryPending = true end,
    function() record.modernProjection = false end, function() record.sourceID = 2 end,
    function() record.activationPending = true end, function() s.preferredAvailable = false end,
}) do
    reset()
    invalidate()
    assert(not addon.API.CaptureWizardMainhand(), "unsafe starting context must not be captured")
    layout.Apply({layout = "foreverclassic"})
    expect("1")
    reset()
    layout.Apply({layout = "foreverclassic", beforeReturn = invalidate})
    expect("1")
end
reset()
s.activeID = 8
layout.Apply({layout = "foreverclassic"})
expect("1")
reset()
layout.Apply({layout = "foreverclassic", keep = true})
EllesmereUI.UseModernEditMode()
drain()
expect("1")
reset()
addon._displayGeometryTransitionActive = true
layout.Apply({layout = "foreverclassic"})
addon._displayGeometryTransitionActive = nil
expect("1")
reset()
layout.Apply({layout = "foreverclassic", beforeReturn = function() C_EditMode.SetActiveLayout(8) end})
expect("1,8")
reset()
layout.Apply({layout = "classic", beforeReturn = EllesmereUI.UseModernEditMode})
expect("1")
reset()
local interrupted = {layout = "foreverclassic", skip = true}
layout.WriteChatToasts(nil, nil, interrupted)
drain()
layout.Apply(interrupted)
expect("1")
reset()
layout.WriteChatToasts(nil, nil, interrupted)
layout.Apply({layout = "foreverclassic", skip = true})
expect("1")
reset()
local restore = assert(addon.API.CaptureWizardMainhand())
s.activeID, s.refuse = 1, true
assert(not restore(), "native selection must be confirmed")
s.refuse = false
assert(not restore(), "failed restore cannot be replayed later")
expect("7")
print("PASS: Forever Classic wizard restores only its own Modern switch on the verified span")
