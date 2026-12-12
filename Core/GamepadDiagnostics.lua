-- Short, opt-in observations while the player operates the gamepad with chat closed.
local _, Offhand = ...
local duration, interval, limit = 30, 0.10, 32
local trace
local unknown = {}

local function Secret(value)
    return issecretvalue and issecretvalue(value)
end

local function Read(getter, ...)
    if type(getter) ~= "function" then return unknown end
    local ok, value = pcall(getter, ...)
    if not ok or Secret(value) then return unknown end
    return value
end

local function Field(object, field)
    if Secret(object) or object == unknown or not object then return unknown end
    return object[field]
end

local function FrameMethod(frame, method)
    if frame.IsForbidden then
        local forbidden = frame:IsForbidden()
        if Secret(forbidden) or forbidden then return unknown end
    end
    return frame[method](frame)
end

local function Inspect(frame, method)
    if Secret(frame) or frame == unknown then return unknown end
    if frame then return Read(FrameMethod, frame, method) end
end

local function Name(frame)
    if Secret(frame) or frame == unknown then return "?" end
    if not frame then return "-" end
    local name = Inspect(frame, "GetName")
    return type(name) == "string" and name or "?"
end

local function Flag(value)
    if value == true then return "yes" end
    if value == false then return "no" end
    return "?"
end

local function VisibleRoots(names)
    local visible = {}
    for _, name in ipairs(names) do
        local shown = Inspect(_G[name], "IsVisible")
        if shown == true then visible[#visible + 1] = name
        elseif shown == unknown then visible[#visible + 1] = name .. "?" end
    end
    return #visible > 0 and table.concat(visible, "+") or "-"
end

local npcRoots = { "GossipFrame", "QuestFrame", "MerchantFrame", "ClassTrainerFrame", "TaxiFrame" }

local function Snapshot(bagRoots)
    local mode = Read(Offhand.IsGamepadUIEnabled, Offhand)
    local manager = Read(Field, GamepadMode, "FrameControlsManager")
    local uiFocus = Read(Field, manager, "isUIFocused")
    local focused = Name(Read(Field, manager, "focusedFrame"))
    local tip = Inspect(GameTooltip, "IsVisible")
    local owner = tip == true and Name(Inspect(GameTooltip, "GetOwner")) or "-"
    local hover = Read(C_GamePad and C_GamePad.GetAllowHoverEventsWithFreeLook)
    local behavior = Offhand.WorkspaceBehavior
    local stick = Read(behavior and behavior.GetGamepadStickDiagnostics, behavior)
    local backKey = GAMEPAD_FACE_RIGHT or "PAD2"
    local back = Read(GetBindingAction, backKey, true)
    return string.format("gamepadUI=%s focus=%s frame=%s map=%s left=%s bags=%s npc=%s tooltip=%s owner=%s freelookHover=%s %s back=%s/%s",
        Flag(mode), uiFocus == true and "UI" or (uiFocus == false and "world" or "?"), focused,
        Flag(Inspect(WorldMapFrame, "IsVisible")), Name(Read(GetUIPanel, "left")),
        VisibleRoots(bagRoots), VisibleRoots(npcRoots), Flag(tip), owner, Flag(hover),
        type(stick) == "string" and stick or "PADLSTICK=?", backKey,
        type(back) == "string" and (back ~= "" and back or "-") or "?")
end

local function Sample()
    local elapsed = GetTime() - trace.started
    if elapsed >= duration then
        trace.reason = "finished"
        return
    end
    local chat = ChatFrameUtil and ChatFrameUtil.GetActiveWindow or ChatEdit_GetActiveWindow
    if chat and Read(chat) then return end
    local state = Snapshot(trace.bagRoots)
    if state == trace.last then return end
    trace.last = state
    trace[#trace + 1] = string.format("+%.1fs %s", elapsed, state)
    if #trace == limit then trace.reason = "change limit reached" end
end

function Offhand:RunGamepadDiagnostics(action)
    if action == "capture" then
        if trace and not trace.reason then
            self:Print("Gamepad capture is running. Use /offhand diag gamepad to finish and read it.")
            return
        end
        if not (C_Timer and C_Timer.After and GetTime) then
            self:Print("Gamepad capture requires a client with timers.")
            return
        end
        local bagRoots = { "ContainerFrameCombinedBags" }
        for index = 1, math.min(NUM_CONTAINER_FRAMES or 13, 32) do
            bagRoots[#bagRoots + 1] = "ContainerFrame" .. index
        end
        local bridges = self.Bridges
        local controller = Read(bridges and bridges.FirstRoleOwner, bridges, "hud.controller")
        trace = {
            started = GetTime(),
            bagRoots = bagRoots,
            controller = type(controller) == "string" and controller or (controller == nil and "none" or "?"),
            persistence = Flag(self.db and self.db.persistentWorkspacePanels ~= false),
        }
        local active = trace
        local function Poll()
            if active ~= trace or active.reason then return end
            Sample()
            if not active.reason then C_Timer.After(interval, Poll) end
        end
        C_Timer.After(interval, Poll)
        self:Print("Gamepad capture started for 30 seconds or 32 changes. Reproduce the issue with chat closed, then use /offhand diag gamepad before reloading.")
    elseif action == "" and trace then
        trace.reason = trace.reason or "stopped"
        self:Print("Gamepad capture (%s), WoW %s build %s, Offhand %s, candidate=%s, controllerOwner=%s persistentWorkspacePanels=%s at start, %d changes.",
            trace.reason, self.clientVersion, self.clientBuild, self.fullVersion, self.candidate or "-",
            trace.controller, trace.persistence, #trace)
        for _, line in ipairs(trace) do self:Print("%s", line) end
    else
        self:Print("Use /offhand diag gamepad capture to start and /offhand diag gamepad to read the changes.")
    end
end
