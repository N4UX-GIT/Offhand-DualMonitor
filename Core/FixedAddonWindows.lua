-- Explicit placement of independently anchored, non-movable addon windows.
local _, Offhand = ...
local Windows = Offhand.LearnedAddonWindows
if not Windows.supportsPlacement then return end
local Fixed = {}
local resilience = Offhand.AddonResilience
Offhand.FixedAddonWindows = Fixed
local active = {}
local function Records()
    local scanner = Offhand.db and Offhand.db.addonScanner
    return type(scanner) == "table" and type(scanner.placements) == "table" and scanner.placements or nil
end

function Fixed:Inspect(frame)
    local ok, info = pcall(Windows.InspectFixedRoot, Windows, frame)
    if ok then return info end
end

local axes = {
    TOPLEFT={0,1}, TOP={0.5,1}, TOPRIGHT={1,1}, LEFT={0,0.5}, CENTER={0.5,0.5},
    RIGHT={1,0.5}, BOTTOMLEFT={0,0}, BOTTOM={0.5,0}, BOTTOMRIGHT={1,0},
}
local function Unit(v)
    return type(v) == "number" and v >= 0 and v <= 1
end

local function Finite(value)
    return type(value) == "number" and math.abs(value) < math.huge
end

local function Bounds(m, side, region)
    if side == "MAINHAND" then
        return m.gameLeft, m.gameBottom, m.gameRight-m.gameLeft, m.gameTop-m.gameBottom
    elseif side == "OFFHAND" then
        if region then
            if not Offhand.WorkspaceRegions:Get(m, region) then return end
            m = Offhand.WorkspaceRegions:ForRegion(m, region)
        end
        return m.workspaceLeft, m.workspaceBottom, m.workspaceWidth, m.workspaceHeight
    end
end

local function VendorAnchor(rule)
    local a = rule.anchor
    if type(a) == "table" and axes[a[1]] and axes[a[2]] and type(a[3]) == "number"
        and type(a[4]) == "number" and math.abs(a[3]) < math.huge and math.abs(a[4]) < math.huge then
        return {a[1], UIParent, a[2], a[3], a[4]}
    end
end

local function Layout(info, rule, m)
    local anchor = VendorAnchor(rule)
    if not anchor then return end
    local left, bottom, width, height = Bounds(m, rule.side, rule.region)
    if not left or not width or not height or width < info.width or height < info.height then return end
    local travelX, travelY = width - info.width, height - info.height
    local x, y
    if rule.x ~= nil or rule.y ~= nil then
        if not Unit(rule.x) or not Unit(rule.y) then return end
        x, y = travelX * rule.x, travelY * rule.y
    else
        local point, relative = axes[anchor[1]], axes[anchor[3]]
        x = width * relative[1] - info.width * point[1] + anchor[4] * info.scale
        y = height * relative[2] - info.height * point[2] + anchor[5] * info.scale
    end
    return left + math.max(0, math.min(x, travelX)), bottom + math.max(0, math.min(y, travelY)) + info.height
end

local function Matches(info, rule)
    return info and info.current and info.owner == rule.owner and info.file == rule.file
end

local function Apply(info, rule, m)
    local x,y = Layout(info, rule, m)
    if not x then return false, "layout" end
    local state = active[info.name]
    if state and state.frame ~= info.frame then state = nil end
    local original = VendorAnchor(rule)
    local held = state and Windows.SamePlacementAnchor(info.current, state.applied)
    if state and not held then state.yielded = true end
    if state and state.yielded then return false, "yielded" end
    if not held and not Windows.SamePlacementAnchor(info.default or info.current, original) then return false, "changed" end
    local target = {"TOPLEFT", UIParent, "BOTTOMLEFT", x/info.scale, y/info.scale}
    if not Windows.SamePlacementAnchor(info.current, target)
        and not Windows.SetPlacementAnchor(info.frame, target, info.current) then
        return false, "anchor-rejected"
    end
    if not held or state.rule ~= rule or not Windows.SamePlacementAnchor(state.applied, target) then
        active[info.name] = {frame=info.frame, rule=rule, applied=target, original=original}
    end
    local saved = active[info.name]
    saved.left, saved.bottom, saved.areaWidth, saved.areaHeight = Bounds(m, rule.side, rule.region)
    saved.width, saved.height, saved.scale = info.width / info.scale, info.height / info.scale, info.scale
    return true
end

local function Release(name, state)
    if _G[name] == state.frame then
        local info = Fixed:Inspect(state.frame)
        if not info or not info.current then return end
        if info.owner ~= state.rule.owner or info.file ~= state.rule.file then
            active[name] = nil
            return
        end
        if not state.yielded and Windows.SamePlacementAnchor(info.current, state.applied) then
            if not Windows.SetPlacementAnchor(state.frame, state.original, state.applied) then return end
        end
    end
    active[name] = nil
    local bridge = Offhand.Bridges:Get(state.rule.owner)
    if bridge and bridge.placementFiles and bridge.Refresh then bridge:Refresh() end
end

function Fixed:OwnsPosition(frame, name)
    local state = active[name]
    if state and state.frame == frame then return true end
    local rules = Records()
    local rule = rules and rules[name]
    -- A popup can appear before the scanner's first tick after a reload.
    -- Let the explicit placement handle it while its original anchor is intact.
    return type(rule) == "table" and Matches(self:Inspect(frame), rule)
end

function Fixed:HasYielded(name)
    return active[name] and active[name].yielded
end

local function NeedsRefresh(state, m, rule)
    if not state or state.rule ~= rule then return true end
    if state.yielded then return false end
    local l,b,w,h = Bounds(m, rule.side, rule.region)
    if l ~= state.left or b ~= state.bottom or w ~= state.areaWidth or h ~= state.areaHeight then return true end
    local ok, unchanged = pcall(Windows.FixedAnchorUnchanged, state.frame, state)
    return not ok or not unchanged
end

local function RefreshRule(name, rule, m, frame)
    local info = Fixed:Inspect(frame)
    if not info or not info.current then return frame and "ineligible" or nil end
    if not Matches(info, rule) then return "changed" end
    if active[name] and not Layout(info, rule, m) then
        Release(name, active[name])
        return "layout"
    end
    local _, reason = Apply(info, rule, m)
    return reason
end

function Fixed:Refresh()
    local rules = Records()
    if (not rules or not next(rules)) and not next(active) then return end
    if not Windows:CanScan() then return end
    local m = Offhand.db and Offhand.db.enabled and Offhand.Viewport:GetMetrics()
    for name,state in pairs(active) do
        if not m or not m.isSpanned or not rules or rules[name] ~= state.rule or _G[name] ~= state.frame then
            Release(name, state)
        end
    end
    if not m or not m.isSpanned then return end
    for name,rule in pairs(rules or {}) do
        if type(name) == "string" and type(rule) == "table" and NeedsRefresh(active[name], m, rule) then
            local frame = _G[name]
            if not resilience or resilience:Ready(rule, frame) then
                local ok, reason = pcall(RefreshRule, name, rule, m, frame)
                if not ok then reason = "inspection-error" end
                if resilience then resilience:Observe(rule, frame, reason, not ok or reason=="anchor-rejected") end
            end
        end
    end
end

local function InspectRow(row)
    if not row or row.profile ~= Offhand.db then return end
    local m = Windows:GetSelectionMetrics()
    if not m then return end
    local info = Fixed:Inspect(_G[row.name])
    if Matches(info, row) then return info, m end
end

local function Preview(info, m, row, side)
    local rules = Records()
    local saved = rules and rules[row.name]
    if type(saved) ~= "table" then saved = nil end
    local a = info.default or info.current
    local state = active[row.name]
    if state and not state.yielded and state.frame == info.frame and Windows.SamePlacementAnchor(info.current, state.applied) then
        a = state.original
    end
    local rule = {owner=row.owner, file=row.file, side=side or (saved and saved.side) or "MAINHAND",
        anchor={a[1], a[3], a[4], a[5]}}
    if not side and saved then rule.x, rule.y, rule.region = saved.x, saved.y, saved.region end
    local x,y = Layout(info, rule, m)
    if x then return info, rule, m, x,y end
end

function Fixed:Preview(row, side)
    local info, m = InspectRow(row)
    if info then return Preview(info, m, row, side) end
end

function Fixed:PlacementOptions(row)
    local info, m = InspectRow(row)
    if not info then return {} end
    return {Preview(info, m, row, "MAINHAND") ~= nil, Preview(info, m, row, "OFFHAND") ~= nil,
        Preview(info, m, row) ~= nil}
end

function Fixed:Place(row, side, left, top, preview)
    local info, rule, m = self:Preview(row, side)
    if not info then return false end
    local scanner = Offhand.db.addonScanner
    if scanner ~= nil and (type(scanner) ~= "table"
        or (scanner.placements ~= nil and type(scanner.placements) ~= "table")) then return false end
    if preview and (preview.frame ~= info.frame or preview.width ~= info.width or preview.height ~= info.height
        or not Windows.SamePlacementAnchor(preview.current, info.current)) then return false end
    if left ~= nil or top ~= nil then
        if not Finite(left) or not Finite(top) then return false end
        local cx, cy = left+info.width/2, top-info.height/2
        if cx >= m.gameLeft and cx <= m.gameRight and cy >= m.gameBottom and cy <= m.gameTop then
            rule.side = "MAINHAND"
            rule.region = nil
        else
            rule.side = "OFFHAND"
            rule.region = Offhand.WorkspaceRegions:Destination(m, left, top, info.width, info.height)
        end
        local l,b,w,h = Bounds(m, rule.side, rule.region)
        if not l or w < info.width or h < info.height then return false end
        if cx < l or cx > l+w or cy < b or cy > b+h then return false end
        rule.x = math.max(0,math.min(1,(left-l)/math.max(1,w-info.width)))
        rule.y = math.max(0,math.min(1,(top-info.height-b)/math.max(1,h-info.height)))
    end
    local rules = Records() or {}
    if not rules[row.name] then
        local count = 0
        for _ in pairs(rules) do count=count+1 end
        if count >= 32 then return false end
    end
    local previous = active[row.name]
    if previous and (previous.yielded or not Windows.SamePlacementAnchor(info.current, previous.applied)) then active[row.name] = nil end
    if not Apply(info, rule, m) then active[row.name] = previous; return false end
    Offhand.db.addonScanner = Offhand.db.addonScanner or {}
    Offhand.db.addonScanner.placements = rules
    rules[row.name] = rule
    return true
end

function Fixed:Reset(row)
    local rules = Records()
    if not row or row.profile ~= Offhand.db or not rules or not rules[row.name] then return end
    rules[row.name] = nil
    self:Refresh()
end
