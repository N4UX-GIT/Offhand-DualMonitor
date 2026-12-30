-- Session-only observations. No inventory scans, timers, persistent versions
-- or blanket enable/disable decisions. An addon may have several independent
-- integrations, and its window objects may be replaced after a load screen.
local _, Offhand = ...
local R = {}
Offhand.AddonResilience = R
local registrations, faults, missing = {}, {}, {}
-- Track only method names. Provider objects and functions may change after load.
local expected = setmetatable({}, {__mode="k"})
function R:WatchMethods(provider)
    if type(provider) ~= "table" then return end
    local methods = expected[provider] or {}
    for name, value in next, provider do
        if type(name) == "string" and type(value) == "function" then methods[name] = true end
    end
    expected[provider] = methods
end

local function Lookup(provider, name) return provider[name] end

-- A removed optional callback is a problem only if this instance supplied it.
-- Protect lookup itself, including provider metatables that throw on access.
function R:Method(id, prefix, provider, name)
    if type(provider) ~= "table" or type(name) ~= "string" then return end
    local handler = rawget(provider, name)
    local ok = true
    if handler == nil and getmetatable(provider) then ok, handler = pcall(Lookup, provider, name) end
    local methods = expected[provider]
    if ok and type(handler) == "function" then
        if methods then methods[name] = true end
        if missing[id] and missing[id][prefix..name] then self:Capability(id, prefix..name) end
        return handler
    end
    if not ok or (methods and methods[name]) then self:Capability(id, prefix..name, name) end
end

local windows = setmetatable({}, {__mode="k"})
local function Now()
    return GetTime and GetTime() or 0
end

function R:Register(id, kind)
    if kind == "bridge" or not registrations[id] then registrations[id] = kind end
end

function R:Registration(id)
    return registrations[id]
end

-- Probe at the point of use, including after lazy module replacement.
-- Only retain a failed requirement. Never cache a vendor function or DB.
function R:Capability(id, feature, absent)
    if absent then
        missing[id] = missing[id] or {}
        missing[id][feature] = absent
    elseif missing[id] then
        missing[id][feature] = nil
        if not next(missing[id]) then missing[id] = nil end
    end
end

-- Only automatically repeated work can pause. Explicit actions, predicates,
-- ownership, release and cleanup must always get their normal dispatch.
local function Failed(previous, retryable)
    local failure = previous or {count=0}
    failure.count = math.min(10, failure.count + 1)
    if retryable and failure.count >= 3 and GetTime then
        failure.retry = Now() + math.min(60, 5 * 2^(failure.count-3))
    end
    return failure
end

local function Observe(id,event)
    if Offhand.SupportChecks then pcall(Offhand.SupportChecks.Observe,id,event) end
end
local function Result(id, operation, retryable, handler, ok, ...)
    local issues = faults[id]
    if not ok then
        issues = issues or {}
        faults[id] = issues
        if not issues[operation] then Observe(id,"failed") end
        issues[operation] = Failed(issues[operation], retryable)
        if retryable then issues[operation].handler = handler end
    elseif issues then
        if issues[operation] then Observe(id,"recovered") end
        issues[operation] = nil
        if not next(issues) then faults[id] = nil end
    end
    return ok, ...
end

function R:Call(id, operation, retryable, handler, ...)
    local failure = faults[id] and faults[id][operation]
    if retryable and failure and failure.handler and failure.handler ~= handler then
        faults[id][operation] = nil
    elseif retryable and failure and failure.retry and Now() < failure.retry then
        return nil
    end
    return Result(id, operation, retryable, handler, pcall(handler, ...))
end

-- Rule identity scopes failures to one profile and one placement. A new
-- root, even with the same global name, has to pass the original checks.
function R:Ready(record, frame)
    if issecretvalue and issecretvalue(frame) then return false end
    local state = windows[record]
    if not state then return true end
    if state.frame ~= frame then windows[record] = nil; return true end
    return not state.retry or Now() >= state.retry
end

function R:Observe(record, frame, reason, retryable)
    if type(record) ~= "table" then return end
    if not reason then windows[record] = nil; return end
    local state = windows[record]
    if state and (state.frame ~= frame or state.reason ~= reason) then state = nil end
    if retryable then state = Failed(state, true) end
    state = state or {}
    state.frame, state.reason = frame, reason
    windows[record] = state
end

function R:Problem(record, frame)
    if issecretvalue and issecretvalue(frame) then return "restricted" end
    local state = windows[record]
    if state and state.frame == frame then return state.reason end
end

-- Never erase a point written by another mover. A failed second SetPoint
-- may leave just our first point, which is safe to roll back if unchanged.
local function Matches(frame, index, point, tolerance)
    local p, parent, rp, x, y = frame:GetPoint(index)
    return p == point[1] and (parent or UIParent) == (point[2] or UIParent)
        and rp == point[3] and math.abs(x-point[4]) < tolerance and math.abs(y-point[5]) < tolerance
end

local function Write(frame, point, second, tolerance, inPlace)
    if not inPlace then
        frame:ClearAllPoints()
        if frame:GetNumPoints() ~= 0 then return false end
    end
    frame:SetPoint(unpack(point, 1, 5))
    if frame:GetNumPoints() ~= 1 or not Matches(frame, 1, point, tolerance) then return false end
    if not second then return true end
    frame:SetPoint(unpack(second, 1, 5))
    return frame:GetNumPoints() == 2 and
        ((Matches(frame, 1, point, tolerance) and Matches(frame, 2, second, tolerance))
        or (Matches(frame, 2, point, tolerance) and Matches(frame, 1, second, tolerance)))
end

local function Rollback(frame, original, previousSecond, target, second)
    if second and frame:GetNumPoints() == 1 and Matches(frame, 1, target, .01) then
        frame:ClearAllPoints()
    end
    if frame:GetNumPoints() ~= 0 then return end
    frame:SetPoint(unpack(original, 1, 5))
    if previousSecond and frame:GetNumPoints() == 1 and Matches(frame, 1, original, .01) then
        frame:SetPoint(unpack(previousSecond, 1, 5))
    end
end

local function PointReady(p)
    if type(p) ~= "table" then return false end
    for i = 1,5 do if issecretvalue and issecretvalue(p[i]) then return false end end
    return type(p[1]) == "string" and type(p[3]) == "string"
        and type(p[4]) == "number" and math.abs(p[4]) < math.huge
        and type(p[5]) == "number" and math.abs(p[5]) < math.huge
end

local function CanWrite(frame, target, original, second, previousSecond, inPlace)
    if issecretvalue and issecretvalue(frame) then return false end
    if frame.IsForbidden and frame:IsForbidden() then return false end
    if frame.IsProtected and frame:IsProtected() and (not InCombatLockdown or InCombatLockdown()) then return false end
    return type(frame.SetPoint) == "function" and type(frame.GetNumPoints) == "function"
        and type(frame.GetPoint) == "function" and (inPlace or type(frame.ClearAllPoints) == "function")
        and PointReady(target) and PointReady(original)
        and (not second or PointReady(second)) and (not previousSecond or PointReady(previousSecond))
        and frame:GetNumPoints() == (previousSecond and 2 or 1)
        and Matches(frame, 1, original, .01)
        and (not previousSecond or Matches(frame, 2, previousSecond, .01))
end

function R:Anchor(frame, target, original, second, previousSecond, tolerance, inPlace)
    -- Validate both ends before clearing anything, including rollback points.
    local ready, valid = pcall(CanWrite, frame, target, original, second, previousSecond, inPlace)
    if not ready or not valid then return false end
    local ok, accepted = pcall(Write, frame, target, second, tolerance or .01, inPlace)
    if ok and accepted then return true end
    pcall(Rollback, frame, original, previousSecond, target, second)
    return false
end

function R:ApplyDefault(id, name, frame, target, original, second, previousSecond, inPlace, tolerance)
    local operation = "anchor." .. name
    local issues = faults[id]
    local failure = issues and issues[operation]
    if failure and failure.frame ~= frame then failure = nil end
    if failure and failure.retry and Now() < failure.retry then return false end
    if self:Anchor(frame, target, original, second, previousSecond, tolerance or .6, inPlace) then
        if failure then Observe(id,"restored") end
        if issues then
            issues[operation] = nil
            if not next(issues) then faults[id] = nil end
        end
        return true
    end
    issues = issues or {}
    faults[id] = issues
    if not failure then Observe(id,"rejected") end
    failure = Failed(failure, true)
    failure.frame = frame
    issues[operation] = failure
    return false
end

local function Version(id)
    local getter = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if getter then
        local ok, value = pcall(getter, id, "Version")
        if ok and not (issecretvalue and issecretvalue(value)) and type(value) == "string" then
            return value:sub(1,48):gsub("[|%c]", "")
        end
    end
    return "unknown"
end

-- Called on demand only. Report identities and decisions, never raw error
-- messages, frame contents, user data, or the vendor's settings table.
function R:Report(filter)
    filter = (filter or ""):lower()
    local rows, aliases, count, saved = {}, {}, 0, 0
    local function Match(id)
        return filter == "" or filter == id:lower() or aliases[id]
    end
    if filter ~= "" then
        for _, id in ipairs(Offhand.Bridges:List()) do
            local bridge = Offhand.Bridges:Get(id)
            if type(bridge.addons) == "table" then
                for _, name in ipairs(bridge.addons) do
                    if type(name) == "string" and name:lower() == filter then aliases[id] = true end
                end
            end
        end
    end
    local function Add(id, detail)
        rows[#rows+1] = id .. " (" .. Version(id) .. ") " .. detail
    end
    for id, kind in pairs(registrations) do
        if Match(id) then
            count = count+1
            if filter ~= "" then Add(id, kind .. " registered") end
        end
    end
    for id, features in pairs(missing) do
        if Match(id) then
            for feature, requirement in pairs(features) do
                Add(id, feature .. " missing=" .. requirement)
            end
        end
    end
    for id, issues in pairs(faults) do
        if Match(id) then
            for operation, issue in pairs(issues) do
                local delay = math.max(0, math.ceil((issue.retry or 0)-Now()))
                Add(id, operation .. " failed" .. (delay > 0 and (" retry in " .. delay .. "s") or ""))
            end
        end
    end
    local function List(records, kind)
        if type(records) ~= "table" then return end
        for name, record in pairs(records) do
            local owner = type(record) == "table" and record.owner
            if type(name) == "string" and type(owner) == "string" and Match(owner) then
                saved = saved+1
                local reason = self:Problem(record, _G[name])
                if reason or filter ~= "" then
                    Add(owner, kind .. " " .. name .. " " .. (reason or (_G[name] and "saved" or "not-created")))
                end
            end
        end
    end
    local db = Offhand.db or {}
    local scanner = type(db.addonScanner) == "table" and db.addonScanner or {}
    List(db.learnedAddonWindows, "manual")
    List(scanner.placements, "fixed")
    List(scanner.rules, "scanner")
    table.sort(rows)
    Offhand:Print("Addon integrations=%d saved rules=%d details=%d", count, saved, #rows)
    for i=1,math.min(#rows,24) do Offhand:Print("%s", rows[i]) end
    if #rows > 24 then Offhand:Print("Filter with /offhand diag addons <folder>.") end
end

-- Read-only support snapshot. Never call a bridge refresh, opener, profile
-- operation, frame getter from a vendor, or user-supplied callback here.
local function MethodsIntact(provider)
    for key in pairs(expected[provider] or {}) do
        local ok, value = pcall(Lookup, provider, key)
        if not ok or type(value) ~= "function" then return false end
    end
    return true
end

function R:Inspect()
    local s = {registered=0, callbacks=0, rules=0, waiting=0, issues=0, findings={}, loaded={}}
    local function Warn(id, label)
        -- Feature keys may contain user-defined frame names. Only print
        -- registered addon identifiers and fixed categories in support output.
        if type(id) ~= "string" or not registrations[id] or not id:match("^[!%w_.%-]+$") then id="window" end
        local key = id:sub(1,32) .. " " .. label
        s.findings[key] = (s.findings[key] or 0) + 1
        s.issues = s.issues + 1
    end
    local query = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    local function Loaded(name)
        if type(name) ~= "string" or not name:match("^[!%w_.%-]+$") or not query then return end
        local ok, result = pcall(query, name)
        if ok and not (issecretvalue and issecretvalue(result)) and result then
            local version = Version(name)
            s.loaded[name:sub(1,32)] = version:match("^[vV]?%d[%d.%-_+]*$") and version:sub(1,20) or "?"
        end
    end
    for id, kind in pairs(registrations) do
        s.registered = s.registered + 1
        Loaded(id)
        if kind == "bridge" then
            local bridge = Offhand.Bridges:Get(id)
            if type(bridge) ~= "table" or bridge.contract ~= Offhand.Bridges.CONTRACT then
                Warn(id, "registration")
            else
                s.callbacks = s.callbacks + 1
                local aliases = rawget(bridge, "addons")
                if type(aliases) == "table" then
                    for _, alias in ipairs(aliases) do Loaded(alias) end
                end
                for _, key in ipairs({"bridge", "bagProvider", "mapProvider"}) do
                    local obj = key=="bridge" and bridge or rawget(bridge,key)
                    if obj and not MethodsIntact(obj) then Warn(id, key.." changed") end
                end
            end
        end
    end
    if type(query) ~= "function" then Warn(nil,"addon API unavailable") end
    for id, features in pairs(missing) do
        for _ in pairs(features) do Warn(id,"missing method") end
    end
    for id, issues in pairs(faults) do
        for _, fault in pairs(issues) do
            Warn(id, fault.retry and fault.retry > Now() and "retry pending" or "operation failed")
        end
    end
    local function Rules(records)
        if type(records) ~= "table" then return end
        for name, rule in pairs(records) do
            s.rules = s.rules + 1
            if type(rule) ~= "table" or type(name) ~= "string" or type(rule.owner) ~= "string" then
                Warn(nil,"invalid rule")
            else
                local frame = rawget(_G,name)
                local reason = self:Problem(rule,frame)
                if reason then
                    Warn(rule.owner, reason=="yielded" and "custom position" or "check placement")
                elseif not frame then
                    s.waiting = s.waiting + 1
                end
            end
        end
    end
    local db = Offhand.db or {}
    local scanner = type(db.addonScanner)=="table" and db.addonScanner or {}
    Rules(db.learnedAddonWindows)
    Rules(scanner.placements)
    Rules(scanner.rules)
    return s
end
