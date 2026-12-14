local _, Offhand = ...
local API = Offhand.API
if not API or API.BRIDGE_CONTRACT ~= 1 or not API.IsForeverClient() then return end
local HUD = API.GetBridgeNamespace("HUD")

-- ElvUI 16.04. Read actual mover anchors, including the vendor's centered
-- parent and attached movers. Never toggle Move Mode or nudge the live HUD.
local transfer = {id = "ElvUI", addon = "ElvUI", name = "ElvUI", version = "16.04"}
local maps = {}
for _, unit in ipairs({"Player", "Target", "Focus"}) do
    maps[#maps + 1] = HUD.Unit("ElvUF_" .. unit .. "Mover", unit)
end
for i = 1, 15 do
    -- Extra bars do not necessarily represent the same Blizzard slots.
    -- Only the main bar has a reviewed native counterpart.
    maps[#maps + 1] = {key = "ElvAB_" .. i, label = "ELLESMERE_HUD_NUMBERED_BAR", number = i,
        system = "ActionBar", indices = "EditModeActionBarSystemIndices",
        index = i == 1 and "MainBar" or false, nativeReference = "MicroMenuContainer"}
end

function transfer:Ready()
    local e = type(_G.ElvUI) == "table" and _G.ElvUI[1]
    return e and e.data and e.db and e.data.profile == e.db and e.CreatedMovers and e.GetModule
        and type(e.data.GetCurrentProfile) == "function"
end

-- These mover groups have no unambiguous one-to-one native layout row.
-- Use ElvUI's localized labels and permit fit only for visible roots.
for _, suffix in ipairs({"Pet", "TargetTarget", "Party", "Raid1", "Raid2", "Raid3",
    "PlayerCastbar", "TargetCastbar", "FocusCastbar", "PetCastbar"}) do
    maps[#maps + 1] = {key = "ElvUF_" .. suffix .. "Mover", index = false}
end

local function Group(holder, children, seen)
    if seen[holder] then return end
    seen[holder] = true
    local b = HUD.Bounds(holder.mover)
    local parent = HUD.Bounds(holder.parent, true)
    if not b or not parent then return end
    b = HUD.Union(b, parent)
    for _, child in ipairs(children[holder] or {}) do
        if child.parent:IsVisible() then
            local bounds = Group(child, children, seen)
            if not bounds then return end
            b = HUD.Union(b, bounds)
        end
    end
    return b
end

local function Usable(frame)
    return frame and not (frame.IsForbidden and frame:IsForbidden())
end

function transfer:Inspect()
    local e = _G.ElvUI[1]
    if e.ConfigurationMode or e.configMode or (e.ConnectedMovers and next(e.ConnectedMovers)) then
        return nil, "HUD_EDITOR_BUSY"
    end
    local profile = e.data:GetCurrentProfile()
    if not profile then return end
    local state = {rows = {}, profile = profile, engine = e}
    if e.data.IsDualSpecEnabled and e.data:IsDualSpecEnabled() then state.block = "HUD_PROFILE_SPEC" end
    local owners, children, relatives, links = {}, {}, {}, {}
    for key, h in pairs(e.CreatedMovers) do
        if Usable(h.mover) and Usable(h.parent) and not (e.DisabledMovers and e.DisabledMovers[key]) then
            owners[h.mover], owners[h.parent] = h, h
        end
    end
    for key, h in pairs(e.CreatedMovers) do
        if owners[h.mover] == h and h.mover:GetNumPoints() == 1 then
            local point, relative, anchor, x, y = h.mover:GetPoint()
            relative = relative or UIParent
            relatives[h] = relative
            local root = owners[relative]
            if root then
                children[root] = children[root] or {}
                table.insert(children[root], h)
            end
            links[#links + 1] = table.concat({key, tostring(relative), point or "", anchor or "",
                tostring(x), tostring(y), tostring(h.parent:IsVisible())}, ",")
        end
    end
    table.sort(links)
    state.identity = table.concat(links, "|")
    for _, map in ipairs(maps) do
        local h = e.CreatedMovers[map.key]
        if h and owners[h.mover] == h and h.parent:IsVisible() then
            local row = {map = map, frame = h.mover, current = HUD.Bounds(h.mover)}
            if not map.label then row.map = {key = map.key, index = false, displayLabel = h.mover.textString or map.key} end
            local relative = relatives[h]
            if relative and (relative == UIParent or relative == e.UIParent) then
                local point, _, anchor = h.mover:GetPoint()
                row.point, row.relativePoint = point, anchor or point
                row.relative = relative:GetName()
                row.origin = HUD.Bounds(relative)
                row.ratio = HUD.Scale(UIParent) / HUD.Scale(h.mover)
                row.groupCurrent = Group(h, children, {})
                if not row.groupCurrent or not row.origin or not row.relative then
                    row.reason = "ELLESMERE_HUD_BOUNDS"
                elseif (row.groupCurrent.width > row.current.width or row.groupCurrent.height > row.current.height) then
                    row.linkedGroup = true
                end
            else
                row.reason = "ELLESMERE_HUD_ANCHORED"
            end
            state.rows[#state.rows + 1] = row
        end
    end
    if #state.rows > 0 then return state end
end

local function Axis(value, origin, ratio, lo, hi)
    local n = math.max(math.ceil((lo - origin) * ratio), math.min(math.floor((hi - origin) * ratio),
        math.floor((value - origin) * ratio + .5)))
    return n, origin + n / ratio
end

function transfer:Encode(row, x, y, left, bottom, right, top)
    -- Keep both anchor points. ElvUI also uses the point to orient
    -- decorations, and changing it alters placement after a resolution change.
    local b = row.origin
    local rx, ry = HUD.PointOrigin(row.relativePoint, b.left, b.bottom, b.left + b.width, b.bottom + b.height)
    local dx, dy = HUD.PointOrigin(row.point, 0, 0, row.current.width, row.current.height)
    local sx, tx = Axis(x, rx - dx, row.ratio, left, right)
    local sy, ty = Axis(y, ry - dy, row.ratio, bottom, top)
    return {point = row.point, relPoint = row.relativePoint, x = sx, y = sy, relative = row.relative}, tx, ty
end

-- Distributor removes default values, blacklisted keys and unrecognized
-- fields. Find non-default omissions before asking the player to confirm.
local function Omitted(active, defaults, exported, result, prefix, depth)
    if active == defaults or active == exported then return end
    if depth > 24 then error("profile nesting") end
    for k, value in pairs(active) do
        local default, saved
        if type(defaults) == "table" then default = defaults[k] end
        if type(exported) == "table" then saved = exported[k] end
        local path = prefix .. tostring(k)
        if type(value) == "table" then
            Omitted(value, default, saved, result, path .. ".", depth + 1)
        elseif value ~= saved and value ~= default then
            result[#result + 1] = path
        end
    end
end

function transfer:Prepare(state, rows)
    local e = state.engine
    local d = e:GetModule("Distributor", true)
    if not d or not d.SetImportedProfile or e.data:GetCurrentProfile() ~= state.profile then return end
    local key, data = d:GetProfileData("profile", state.profile)
    if key ~= state.profile or not data or data == e.db or (data.movers and data.movers == e.db.movers) then return end
    local omitted = {}
    Omitted(e.db, e.DF.profile, data, omitted, "", 0)
    table.sort(omitted)
    local name, number = "Offhand HUD", 1
    local taken = {}
    for _, existing in ipairs(e.data:GetProfiles()) do taken[existing] = true end
    while taken[name] do
        number = number + 1
        name = "Offhand HUD " .. number
    end
    data.movers = data.movers or {}
    local expected = {}
    for _, row in ipairs(rows) do
        local pos = row.position
        if pos then
            local value = table.concat({pos.point, pos.relative, pos.relPoint, pos.x, pos.y}, ",")
            data.movers[row.map.key], expected[row.map.key] = value, value
        end
    end
    if not next(expected) then return end
    return {name = name, snapshot = {name, data, omitted},
        warning = #omitted > 0 and string.format(API.GetText("HUD_PROFILE_FILTERED"), #omitted, omitted[1]),
        apply = function()
            if e.data:GetCurrentProfile() ~= key then return false end
            for _, other in ipairs(e.data:GetProfiles()) do if other == name then return false end end
            d:SetImportedProfile("profile", name, data, false)
            if e.data:GetCurrentProfile() ~= name or not e.data.profile.movers then return false end
            for mover, value in pairs(expected) do
                if e.data.profile.movers[mover] ~= value then return false end
            end
            return true
        end}
end

HUD.Register(transfer)
