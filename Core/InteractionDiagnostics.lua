-- Short Forever support captures. No saved data, error interception, UI
-- hooks or per-frame work. Named trials check field security outside combat.
local addonName, Offhand = ...
if not Offhand.isForever then return end

local listener, active
local results = {}
local duration, limit = 120, 24
local events = {
    dungeon = {"CURRENT_SPELL_CAST_CHANGED", "UPDATE_SPELL_TARGET_ITEM_CONTEXT",
        "LUA_WARNING", "BAG_OPEN", "BAG_CLOSED",
        "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD"},
    merchant = {"MERCHANT_SHOW", "MERCHANT_CLOSED"},
}

-- Only read the client counter at capture boundaries. A slow tick can
-- include unrelated work and cannot identify a particular callback.
local function SlowTicks()
    local api = C_AddOnProfiler
    local metric = Enum and Enum.AddOnProfilerMetric and Enum.AddOnProfilerMetric.CountTimeOver50Ms
    if not api or not metric or not api.GetAddOnMetric then return end
    if api.IsEnabled then
        local ok, enabled = pcall(api.IsEnabled)
        if not ok or (issecretvalue and issecretvalue(enabled)) or not enabled then return end
    end
    local ok, value = pcall(api.GetAddOnMetric, addonName, metric)
    if ok and not (issecretvalue and issecretvalue(value)) and type(value) == "number"
        and value >= 0 and value < math.huge then return value end
end

-- The callback registry is private. This field is written by Blizzard's
-- UpdateItemContextMatching on show and refresh. Its security state is a
-- clue about the last write, never proof of callback ownership or cost.
local trials = {"restored", "manual", "closed", "gear"}
local comparisons = {}
local gearSlots = {"Head","Neck","Shoulder","Back","Chest","Shirt","Tabard","Wrist",
    "Hands","Waist","Legs","Feet","Finger0","Finger1","Trinket0","Trinket1","MainHand","SecondaryHand","Ranged"}
local function Secret(v)
    return issecretvalue and issecretvalue(v)
end

local function CanInspect(frame)
    if Secret(frame) or type(frame) ~= "table" or not frame.IsForbidden then return end
    local forbidden = frame:IsForbidden()
    if Secret(forbidden) or forbidden ~= false then return end
    local visible = frame:IsVisible()
    if not Secret(visible) then return visible end
end

local function Classify(button)
    local visible = CanInspect(button)
    if visible == false then return end
    if not visible then return 4 end
    -- Undefined keys also report secure. Require an existing, public
    -- field and never retain its value or a third-party addon name.
    local value = rawget(button, "itemContextMatchResult")
    if Secret(value) or value == nil then return 4 end
    local secure, owner = issecurevariable(button, "itemContextMatchResult")
    if Secret(secure) or Secret(owner) then return 4 end
    if secure == true then return 2 end
    if secure == false and type(owner) == "string" then return owner == addonName and 1 or 3 end
    return 4
end

local function FieldCounts()
    local geometry = Offhand.MainhandGeometry
    if InCombatLockdown() or (geometry and geometry.IsPlayerCombatRestricted
        and geometry.IsPlayerCombatRestricted()) then return "deferred:combat" end
    if type(issecurevariable) ~= "function" then return "unavailable" end
    local bags, bar, gear = {0,0,0,0}, {0,0,0,0}, {0,0,0,0}
    local function Count(group, button)
        local ok, index = pcall(Classify, button)
        if not ok then index = 4 end
        if index then group[index] = group[index] + 1 end
    end
    local remaining = 256
    local function Container(frame)
        if not frame then return end
        local shown = CanInspect(frame)
        if shown == false then return end
        if not shown then return "partial" end
        -- GetBagSize may initialize the pool by calling SetBagSize.
        local size = rawget(frame, "size")
        local items = rawget(frame, "Items")
        if Secret(items) or type(items) ~= "table" then return "partial" end
        if Secret(size) or type(size) ~= "number" or size < 0 or size > remaining
            or size % 1 ~= 0 then return "partial" end
        remaining = remaining - size
        for i = 1, size do Count(bags, rawget(items, i)) end
    end
    local partial = Container(ContainerFrameCombinedBags)
    for i = 1, math.min(tonumber(NUM_CONTAINER_FRAMES) or 13, 40) do
        partial = Container(_G["ContainerFrame" .. i]) or partial
    end
    if MainMenuBarBackpackButton then Count(bar, MainMenuBarBackpackButton) end
    for i = 0, 3 do
        local button = _G["CharacterBag" .. i .. "Slot"]
        if button then Count(bar, button) end
    end
    for _, slot in ipairs(gearSlots) do
        local button = _G["Character" .. slot .. "Slot"]
        if button then Count(gear, button) end
    end
    return "bags=" .. table.concat(bags, "/") .. (partial and "*" or "")
        .. " bar=" .. table.concat(bar, "/") .. " gear=" .. table.concat(gear, "/")
end

local function TrialSample()
    local canvas = Offhand.Canvas or {}
    local ok, fields = pcall(FieldCounts)
    return string.format("req=%d shows=%s %s", canvas.nativeBagRestoreRequests or 0,
        tostring(canvas.nativeBagShows or "?"), ok and fields or "unavailable")
end

-- Match exact client clock samples in either event order. Keep only the
-- current group and totals, even when a warning repeats thousands of times.
local function FinishTimestamp(trace)
    if trace.groupSpells > 0 and trace.groupWarnings > 0 then
        trace.sharedTimes = trace.sharedTimes + 1
        trace.sharedSpells = trace.sharedSpells + trace.groupSpells
        trace.sharedWarnings = trace.sharedWarnings + trace.groupWarnings
        trace.peakWarnings = math.max(trace.peakWarnings, trace.groupWarnings)
    end
    if trace.groupWarnings > 0 and not trace.noSpellEvent and not trace.noTargetEvent then
        local cast = trace.groupSpells > 0
        local kind = trace.groupTarget and (cast and "both" or "target") or (cast and "cast" or "neither")
        trace.byTimestamp[kind] = trace.byTimestamp[kind] + trace.groupWarnings
        trace.firstKind = trace.firstKind or kind
    end
    trace.groupSpells, trace.groupWarnings, trace.groupTarget = 0, 0, false
end

-- These are counts of warnings, not counts of callbacks or timestamps.
-- If either event is missing, silence from it cannot establish "only".
local function PrintWarningContext(trace)
    local counts = trace.byTimestamp
    if trace.noSpellEvent or trace.noTargetEvent then
        Offhand:Print("Warnings by timestamp=unavailable")
    else
        Offhand:Print("Warnings by timestamp: cast only=%d target only=%d both=%d neither=%d",
            counts.cast, counts.target, counts.both, counts.neither)
    end
    Offhand:Print("First warning: combat=%s req=%s shows=%s opens=%s closes=%s timestamp=%s",
        trace.firstCombat, trace.firstRequests, trace.firstShows, trace.firstOpens, trace.firstCloses,
        trace.firstKind or "unavailable")
end

local function SharedTimes(trace)
    if trace.noSpellEvent or not trace.warnings then return "Shared timestamps=unavailable" end
    if trace.warnings == 0 then return nil end
    return string.format("Shared timestamps=%d warnings=%d spell changes=%d peak warnings=%d",
        trace.sharedTimes, trace.sharedWarnings, trace.sharedSpells, trace.peakWarnings)
end

local function Stop(trace)
    if active ~= trace then return end
    active = nil
    listener:UnregisterAllEvents()
    trace.finished = GetTime()
    if trace.mode == "dungeon" then FinishTimestamp(trace) end
    if trace.trial then
        trace.finalFields = TrialSample()
        trace.hadRestore = ((Offhand.Canvas and Offhand.Canvas.nativeBagRestoreRequests) or 0) > 0
        comparisons[trace.trial] = trace
    end
    if trace.initialTicks then
        local ticks = SlowTicks()
        if ticks and ticks >= trace.initialTicks then trace.slowTicks = ticks - trace.initialTicks end
    end
end

local function Record(trace, text)
    if active ~= trace then return end
    trace[#trace+1] = string.format("+%.2fs %s", GetTime()-trace.start, text)
    if #trace >= limit then Stop(trace) end
end

local function Visible(frame)
    if not frame then return "absent" end
    if frame.IsForbidden and frame:IsForbidden() then return "forbidden" end
    local shown = frame:IsVisible()
    if issecretvalue and issecretvalue(shown) then return "unknown" end
    return shown and "visible" or "hidden"
end

local function Context(trace)
    local compat = Offhand.CanvasCompatibility
    local owners = compat.GetActiveBagOwners()
    trace.companion = Offhand.Viewport:GetMetrics().companionVersion
    trace.owner = compat.GetWorldMapExternalOwner()
    local info = Offhand.Bridges:CallMap(trace.owner, "GetOwnerDiagnostics")
    local reads, moves, follow = Offhand.Bridges:CallMap(trace.owner, "GetFollowDiagnostics")
    trace.reads, trace.moves = reads, moves
    local _, kind = IsInInstance()
    return string.format("instance=%s mapOwner=%s bags=%s follow=%s", kind or "unknown",
        trace.owner or "Offhand", #owners > 0 and table.concat(owners, ",") or "native",
        tostring(follow)), info
end

local function Snapshot(trace)
    if trace.mode == "merchant" then
        if InCombatLockdown() then return "deferred:combat" end
        local m = Offhand.Viewport:GetMetrics()
        local reports = Offhand.HUD:GetInteractionVisibilityDiagnostics(m, "MerchantFrame")
        local saved = Offhand.db.savedWorkspacePositions
        return reports[1] .. " saved=" .. tostring(saved and saved.MerchantFrame ~= nil or false)
    end
    local line = "spellChanges=" .. trace.spells .. " bagsOpened/Closed=" .. trace.opens .. "/" .. trace.closes
        .. " warnings=" .. (trace.warnings or "unavailable")
        .. " map=" .. Visible(WorldMapFrame)
        .. " backpack=" .. Visible(ContainerFrame1)
    if not InCombatLockdown() then
        local other = 0
        for i = 2, math.min(tonumber(NUM_CONTAINER_FRAMES) or 13, 40) do
            if Visible(_G["ContainerFrame" .. i]) == "visible" then other = other + 1 end
        end
        line = line .. " combined=" .. Visible(ContainerFrameCombinedBags) .. " otherContainersVisible=" .. other
        local visible = 0
        for _, root in pairs(Offhand.BagPersistence.frames) do
            if Visible(root) == "visible" then visible = visible + 1 end
        end
        line = line .. " trackedBagsVisible=" .. visible
    end
    if trace.reads then
        local reads, moves = Offhand.Bridges:CallMap(trace.owner, "GetFollowDiagnostics")
        if reads and moves then
            line = line .. " followReads=" .. (reads-trace.reads) .. " glideRequests=" .. (moves-trace.moves)
        end
    end
    return line
end

local function Sample(trace, label)
    if active ~= trace then return end
    local ok, value = pcall(Snapshot, trace)
    Record(trace, label .. " " .. (ok and value or "unavailable"))
end

local function OnEvent(_, event)
    local trace = active
    if not trace then return end
    if event == "LUA_WARNING" or event == "CURRENT_SPELL_CAST_CHANGED"
        or event == "UPDATE_SPELL_TARGET_ITEM_CONTEXT" then
        -- Count every source without reading payloads or inspecting frames.
        local now = GetTime()
        if trace.groupTime ~= now then
            FinishTimestamp(trace)
            trace.groupTime = now
        end
        if event == "LUA_WARNING" then
            trace.warnings = trace.warnings + 1
            trace.groupWarnings = trace.groupWarnings + 1
            trace.lastWarning = now - trace.start
            if not trace.firstWarning then
                -- Use only existing counters. Reading a later snapshot could
                -- attribute a post-combat restore to an earlier warning.
                trace.firstWarning = trace.lastWarning
                trace.firstCombat = trace.noCombatEvents and "unknown" or (trace.inCombat and "yes" or "no")
                local canvas = Offhand.Canvas
                trace.firstRequests = canvas and (canvas.nativeBagRestoreRequests or 0) or "?"
                trace.firstShows = canvas and canvas.nativeBagShows or "?"
                trace.firstOpens = trace.noOpenEvent and "?" or trace.opens
                trace.firstCloses = trace.noCloseEvent and "?" or trace.closes
            end
        elseif event == "UPDATE_SPELL_TARGET_ITEM_CONTEXT" then
            trace.targets = trace.targets + 1
            trace.groupTarget = true
        else
            trace.spells = trace.spells + 1
            trace.groupSpells = trace.groupSpells + 1
            trace.lastSpell = now - trace.start
        end
        return
    end
    if event == "BAG_OPEN" or event == "BAG_CLOSED" then
        -- All bags may open together. Count the burst without inspecting roots.
        if event == "BAG_OPEN" then trace.opens = trace.opens + 1 else trace.closes = trace.closes + 1 end
        return
    end
    if event == "PLAYER_REGEN_DISABLED" then trace.inCombat = true end
    if event == "PLAYER_REGEN_ENABLED" then trace.inCombat = false end
    Sample(trace, event)
    if trace.mode ~= "merchant" then return end
    trace.generation = trace.generation + 1
    local generation = trace.generation
    if event == "MERCHANT_SHOW" and active == trace then
        -- Cover both the normal panel transaction and a later anchor change.
        for _, delay in ipairs({0, .15, .75, 2}) do
            C_Timer.After(delay, function()
                if generation == trace.generation then Sample(trace, "settle") end
            end)
        end
    end
end

local function PrintTrial(trace)
    local shared = SharedTimes(trace)
    Offhand:Print("%s spells=%s warnings=%s ticks>50ms=%s | %s -> %s%s", trace.trial,
        trace.noSpellEvent and "?" or trace.spells, tostring(trace.warnings or "?"), tostring(trace.slowTicks or "?"),
        trace.initialFields, trace.finalFields, shared and (" | " .. shared) or "")
    if trace.trial == "manual" and trace.hadRestore then
        Offhand:Print("Manual trial includes an earlier restore request. Reload with native bags closed before opening them manually.")
    end
end

local function PrintKey()
    Offhand:Print("Fields: Offhand/secure/other/unknown (* partial). Session req=restore requests, shows=container shows.")
end

function Offhand:RunInteractionDiagnostics(mode, action)
    local trial
    if mode == "dungeon" then
        if action == "compare" then
            PrintKey()
            for _, label in ipairs(trials) do
                local result = comparisons[label]
                if result then
                    PrintTrial(result)
                    if result.firstWarning then PrintWarningContext(result) end
                end
            end
            return
        end
        for _, label in ipairs(trials) do
            if action == label then trial, action = label, "capture" end
        end
    end
    local trace = results[mode]
    if action == "capture" then
        if active then
            self:Print("Finish the current capture with /offhand diag %s first.", active.mode)
            return
        end
        if InCombatLockdown() then self:Print("Start the capture out of combat.") return end
        if not listener then
            listener = CreateFrame("Frame")
            listener:SetScript("OnEvent", OnEvent)
        end
        trace = {mode=mode, start=GetTime(), spells=0, opens=0, closes=0, generation=0}
        if mode == "dungeon" then
            if trial then trace.trial, trace.initialFields = trial, TrialSample() end
            trace.initialTicks = SlowTicks()
            trace.warnings, trace.groupWarnings, trace.groupSpells = 0, 0, 0
            trace.sharedTimes, trace.sharedWarnings, trace.sharedSpells, trace.peakWarnings = 0, 0, 0, 0
            trace.targets = 0
            trace.byTimestamp = {cast=0, target=0, both=0, neither=0}
        end
        active, results[mode] = trace, trace
        local ok, context, detail = pcall(Context, trace)
        Record(trace, ok and context or "owners unavailable")
        if ok and detail then Record(trace, detail) end
        for _, event in ipairs(events[mode]) do
            local registered, result = pcall(listener.RegisterEvent, listener, event)
            if not registered or result == false then
                if event == "LUA_WARNING" then trace.warnings = nil end
                if event == "CURRENT_SPELL_CAST_CHANGED" then trace.noSpellEvent = true end
                if event == "UPDATE_SPELL_TARGET_ITEM_CONTEXT" then trace.noTargetEvent = true end
                if event == "BAG_OPEN" then trace.noOpenEvent = true end
                if event == "BAG_CLOSED" then trace.noCloseEvent = true end
                if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
                    trace.noCombatEvents = true
                end
                Record(trace, "unsupported=" .. event)
            end
        end
        Sample(trace, "start")
        C_Timer.After(duration, function()
            if active == trace then Sample(trace, "end") Stop(trace) end
        end)
        self:Print("Capturing %s for up to %d seconds or %d lines. Use /offhand diag %s before reloading.", mode, duration, limit, mode)
        return
    end
    if action ~= "" or not trace then
        self:Print("Use /offhand diag %s capture to start and /offhand diag %s to read.", mode, mode)
        return
    end
    if trace == active then Sample(trace, "end") Stop(trace) end
    self:Print("%s | Offhand %s | Companion %s | build %s | %.2fs", mode,
        self.fullVersion .. (self.candidate and (" [" .. self.candidate .. "]") or ""),
        trace.companion or "unknown", self.clientBuild, trace.finished-trace.start)
    if mode == "dungeon" then
        if trace.trial then PrintKey() PrintTrial(trace) end
        self:Print("Spell changes=%s last=%s bag opens=%s closes=%s target updates=%s",
            trace.noSpellEvent and "unavailable" or trace.spells,
            trace.lastSpell and string.format("+%.2fs",trace.lastSpell) or "none",
            trace.noOpenEvent and "?" or trace.opens, trace.noCloseEvent and "?" or trace.closes,
            trace.noTargetEvent and "unavailable" or trace.targets)
        local times = trace.firstWarning and string.format(" first=+%.2fs last=+%.2fs",
            trace.firstWarning, trace.lastWarning) or ""
        self:Print("Lua warnings (all)=%s%s | Offhand ticks >50ms=%s",
            tostring(trace.warnings or "unavailable"), times, tostring(trace.slowTicks or "unavailable"))
        if trace.firstWarning then PrintWarningContext(trace) end
        if not trace.trial then
            local shared = SharedTimes(trace)
            if shared then self:Print("%s", shared) end
        end
    end
    for _, line in ipairs(trace) do self:Print("%s", line) end
end
