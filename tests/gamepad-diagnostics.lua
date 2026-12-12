-- Exercise the public slash command with no live frame mutation or input.
local addon, lines, clock, pending = {}, {}, 0, {}
GetBuildInfo = function() return "1.60.1", "71139", "", 16001 end
GetAddOnMetadata = function(_, key)
    if key == "X-Offhand-Candidate" then return "gamepad-test" end
end
CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end
SlashCmdList, StaticPopupDialogs = {}, {}
strtrim = function(s) return s:match("^%s*(.-)%s*$") end
strsplit = function(_, s) return s:match("^(%S+)%s*(.*)$") end
assert(loadfile("Core/Init.lua"))("Offhand", addon)
assert(loadfile("Core/GamepadDiagnostics.lua"))("Offhand", addon)
addon.Print = function(_, fmt, ...) lines[#lines + 1] = string.format(fmt, ...) end
local function run(command)
    lines = {}
    SlashCmdList.OFFHAND(command)
    return table.concat(lines, "\n")
end
assert(run("diag gamepad"):find("to start") and run("diag gamepad capture"):find("requires"))
local function root(name, visible)
    return {name = name, visible = visible, GetName = function(self) return self.name end,
        IsVisible = function(self) return self.visible end}
end
local secret = {}
issecretvalue = function(value) return value == secret end
GetTime = function() return clock end
C_Timer = {After = function(delay, callback) assert(delay == 0.1); pending[#pending + 1] = callback end}
local function tick(time)
    clock = time
    table.remove(pending, 1)()
end
WorldMapFrame = root("WorldMapFrame", true)
ContainerFrameCombinedBags = root("ContainerFrameCombinedBags", false)
ContainerFrame1 = root("ContainerFrame1", true)
GossipFrame = root("GossipFrame", false)
GameTooltip = root("GameTooltip", false)
GameTooltip.GetOwner = function() return root("WorldFrame", true) end
local manager = {isUIFocused = true, focusedFrame = WorldMapFrame}
GamepadMode = {FrameControlsManager = manager}
local left, chat = WorldMapFrame, true
GetUIPanel = function(slot) assert(slot == "left"); return left end
ChatFrameUtil = {GetActiveWindow = function() return chat end}
C_GamePad = {GetAllowHoverEventsWithFreeLook = function() return false end}
addon.IsGamepadUIEnabled = function() return true end
addon.WorkspaceBehavior = {GetGamepadStickDiagnostics = function() return "PADLSTICK=TOGGLEAUTORUN/example" end}
local back = "TOGGLEUIFOCUS"
GetBindingAction = function(key, effective) assert(key == "PAD2" and effective); return back end
local controller = "ConsolePort"
addon.Bridges = {
    RunSlashCommand = function() return false end,
    FirstRoleOwner = function(_, role) assert(role == "hud.controller"); return controller end,
}
addon.db = {persistentWorkspacePanels = true}

assert(run("diag gamepad capture"):find("capture started"))
assert(run("diag gamepad capture"):find("is running") and #pending == 1)
tick(0.1) -- The slash command's chat state is excluded.
chat = nil
tick(0.2)
tick(0.3) -- An identical state should be omitted.
left, manager.focusedFrame = GossipFrame, GossipFrame
WorldMapFrame.visible, GossipFrame.visible = false, true
back = "CLICK InputFunctionBindingButton_PAD2:LeftButton"
tick(0.4)
manager.isUIFocused, manager.focusedFrame, left = false, nil, nil
GossipFrame.visible, GameTooltip.visible = false, true
tick(0.5)
controller, addon.db.persistentWorkspacePanels = nil, false
local report = run("diag gamepad")
assert(report:find("candidate=gamepad-test", 1, true))
assert(#lines == 4 and report:find("build 71139", 1, true) and report:find("3 changes", 1, true))
assert(lines[1]:find("controllerOwner=ConsolePort persistentWorkspacePanels=yes at start", 1, true))
assert(lines[2]:find("+0.2s", 1, true) and lines[2]:find("focus=UI frame=WorldMapFrame map=yes left=WorldMapFrame bags=ContainerFrame1 npc=-", 1, true))
assert(lines[2]:find("back=PAD2/TOGGLEUIFOCUS", 1, true))
assert(lines[3]:find("frame=GossipFrame map=no left=GossipFrame bags=ContainerFrame1 npc=GossipFrame", 1, true))
assert(lines[3]:find("back=PAD2/CLICK InputFunctionBindingButton_PAD2:LeftButton", 1, true))
assert(lines[4]:find("focus=world", 1, true) and lines[4]:find("tooltip=yes owner=WorldFrame freelookHover=no PADLSTICK=TOGGLEAUTORUN/example", 1, true))
assert(run("diag gamepad") == report, "a stopped capture must remain available")

run("diag gamepad capture")
tick(0.6) -- A callback left over from the previous trace must not sample the new trace.
assert(#pending == 1)
local forbidReads = 0
WorldMapFrame.IsForbidden = function() return true end
WorldMapFrame.IsVisible = function() forbidReads = forbidReads + 1 end
GameTooltip.GetOwner = function() error("unreadable owner") end
ContainerFrame1.visible = secret
manager.focusedFrame, manager.isUIFocused = secret, secret
C_GamePad.GetAllowHoverEventsWithFreeLook = function() return secret end
tick(0.7)
GamepadMode, GetUIPanel, GameTooltip, C_GamePad = nil, nil, nil, nil
addon.IsGamepadUIEnabled, addon.WorkspaceBehavior = nil, nil
tick(0.8)
tick(30.6)
report = run("diag gamepad")
assert(#pending == 0 and forbidReads == 0 and report:find("finished", 1, true))
assert(lines[1]:find("controllerOwner=none persistentWorkspacePanels=no at start", 1, true))
assert(lines[2]:find("focus=? frame=? map=?", 1, true) and lines[2]:find("bags=ContainerFrame1?", 1, true)
    and lines[2]:find("tooltip=yes owner=? freelookHover=?", 1, true))
assert(lines[3]:find("gamepadUI=? focus=? frame=?", 1, true) and lines[3]:find("tooltip=? owner=- freelookHover=? PADLSTICK=?", 1, true))

run("diag gamepad capture")
for i = 1, 32 do
    GossipFrame.visible = i % 2 == 0
    tick(31 + i / 10)
end
assert(#pending == 0 and run("diag gamepad"):find("change limit reached") and #lines == 33)
do
    local hints, style = {}, 0
    local client = {isForever = true, db = {enabled = true}, L = {
        CONTROLLER_SPAN_ON_HINT = "on", CONTROLLER_SPAN_OFF_HINT = "off",
    }, Print = function(_, hint) table.insert(hints, hint) end}
    local visible, blocked = {}, true
    function client:ShowControllerSpanHint(hint)
        if blocked then return false end
        visible[#visible + 1] = hint
        return true
    end
    assert(loadfile("Core/ClientRuntime.lua"))("Offhand", client)
    Enum = {InputDeviceInterfaceType = {Gamepad = 1}}
    C_InputInterfaceStyle = {GetCurrentStyle = function() return style end}
    OffhandCharDB = {}
    local m = {companionTopology = true, topologyMode = "DUAL_DISPLAY", controllerAimActive = false}
    client:CheckControllerSpanMode(m)
    style = 1
    OffhandCharDB.lastControllerSpanGamepadUI = true -- older build already observed this style
    client:CheckControllerSpanMode({topologyStatus = "MISMATCH"})
    client:CheckControllerSpanMode(m)
    assert(#hints == 0 and #visible == 0, "unready layout and open settings cannot consume a notice")
    blocked = false
    client:CheckControllerSpanMode(m)
    client:CheckControllerSpanMode(m)
    assert(#visible == 1 and visible[1] == "CONTROLLER_SPAN_ON_HINT" and #hints == 1 and hints[1] == "on")
    style = 0
    client:CheckControllerSpanMode(m)
    style = 1
    client:CheckControllerSpanMode(m)
    assert(#visible == 2 and hints[2] == "on", "re-enabling Gamepad UI must show the notice again")
    m.controllerAimActive, style = true, 0
    client:CheckControllerSpanMode(m)
    assert(#hints == 3 and hints[3] == "off")
    m.controllerAimActive, style = nil, 1
    client:CheckControllerSpanMode(m)
    assert(#hints == 3, "legacy and ineligible plans have no mode prompt")
end
print("PASS: gamepad capture records bounded panel, focus, input and tooltip transitions")
