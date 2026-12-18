local _, Offhand = ...
local API = Offhand.API
if not API or API.BRIDGE_CONTRACT ~= 1 or not API.IsForeverClient() then return end
local HUD = API.GetBridgeNamespace("HUD")

-- DefaultUI++ 0.8.2, 0.8.4 and 0.8.5. Limit placement writes to names and roots that can be
-- matched through both OptionsAPI and the reviewed frame hierarchy.
local transfer = {id = "DefaultUIPlusPlus", addon = "DefaultUIPlusPlus", name = "DefaultUI++", version = "0.8.5"}
transfer.previousVersions = {["0.8.2"] = true, ["0.8.4"] = true}

local function Version(folder)
    local value = C_AddOns.GetAddOnMetadata(folder, "Version")
    return type(value) == "string" and value:gsub("^v", "") or nil
end

local maps = {}
for _, unit in ipairs({"Player", "Target", "Focus"}) do
    maps[#maps + 1] = HUD.Unit("unit." .. unit:lower(), unit)
end

local bars = {}
for i, id in ipairs({"main", "bottomleft", "bottomright", "right1", "right2", "bar6", "bar7", "bar8"}) do
    local index = ({"MainBar", "Bar2", "Bar3", "RightBar1", "RightBar2", "ExtraBar1", "ExtraBar2", "ExtraBar3"})[i]
    bars[i] = {key = "bar." .. id, system = "ActionBar", index = index, indices = "EditModeActionBarSystemIndices",
        nativeReference = "MicroMenuContainer", label = "ELLESMERE_HUD_NUMBERED_BAR", number = i,
        button = "DefaultUIPlusPlusBar" .. id:sub(1, 1):upper() .. id:sub(2) .. "Button1"}
end
local minimap = {key = "minimap", system = "Minimap", label = "ELLESMERE_HUD_MINIMAP"}

local function Parent(f)
    if f and f.GetParent and not (f.IsForbidden and f:IsForbidden()) then return f:GetParent() end
end

-- The named LAB button belongs to a secure header. Only the main header
-- fills a separate artwork frame (ActionBars/Module.lua, buildBand).
local function BarRow(map, mouseover)
    local button = _G[map.button]
    local header = Parent(button)
    if not header or not HUD.Bounds(header, true) or (not mouseover and header:GetEffectiveAlpha() <= 0) then return end
    local frame = map.number == 1 and Parent(header) or header
    if not frame or Parent(frame) ~= UIParent then return end
    local b = HUD.Bounds(frame, true)
    if not b then return end
    local row = {map = map, frame = frame, current = b}
    if map.number == 1 then
        -- Include both visible end caps. The registered layout frame only
        -- measures the center band and has no public reach accessor.
        local group = b
        local ratio = HUD.Scale(frame) / HUD.Scale(UIParent)
        for _, region in ipairs({frame:GetRegions()}) do
            if region:IsShown() then
                local x, y, w, h = region:GetRect()
                if not HUD.PublicNumber(x) or not HUD.PublicNumber(y) or not HUD.PublicNumber(w)
                    or not HUD.PublicNumber(h) then return end
                group = HUD.Union(group, {left = x * ratio, bottom = y * ratio, width = w * ratio, height = h * ratio})
            end
        end
        row.groupCurrent = group
    end
    return row
end

-- Compat/Minimap.lua adopts the map onto a one-unit seat inside the
-- layout frame. Only that frame includes the space for the zone bar.
local function MinimapRow()
    local map = _G.Minimap
    local seat = Parent(map)
    local frame = Parent(seat)
    if Parent(frame) ~= UIParent or not HUD.Bounds(map, true)
        or map:GetNumPoints() ~= 1 or seat:GetNumPoints() ~= 1 then return end
    -- Forever 71427 reads a 1x1 seat back as 1.000109 at this UI scale.
    local w, h = seat:GetWidth(), seat:GetHeight()
    if not HUD.PublicNumber(w) or not HUD.PublicNumber(h)
        or math.abs(w - 1) > .001 or math.abs(h - 1) > .001 then return end
    local point, relative = map:GetPoint()
    local anchor, host = seat:GetPoint()
    if point ~= "CENTER" or relative ~= seat or anchor ~= "CENTER" or host ~= frame then return end
    local b = HUD.Bounds(frame, true)
    if b then return {map = minimap, frame = frame, current = b} end
end

local function Options()
    local suite = _G.DefaultUIPlusPlus
    if type(suite) == "table" and type(suite.OptionsAPI) == "function" then return suite:OptionsAPI() end
end

function transfer:Ready()
    return API.HasBridgeMethods("DefaultUIPlusPlus", "profile", Options(), "Modules", "Elements", "Choice",
        "Profiles", "ProfileName", "Trying", "Unsaved", "ImportProfile", "ExportProfile",
        "CheckImport", "FreeProfileName", "Screen", "Size", "Values", "Revealed")
        and API.HasBridgeMethods("DefaultUIPlusPlus", "codec", C_EncodingUtil, "SerializeCBOR", "DeserializeCBOR",
            "CompressString", "DecompressString", "DecodeBase64", "EncodeBase64")
end

function transfer:ManualHelp()
    if not _G.DefaultUIPlusPlus then return end
    local ok, available = pcall(self.IsAvailable, self)
    if not ok or not available then return "DPP_HUD_MANUAL" end
end

local folders = {unitframes = "UnitFrames", actionbars = "ActionBars", minimap = "Minimap", statusbars = "StatusBars", infobar = "InfoBar", groupframes = "GroupFrames"}
local templates = {classic = true, centered = true, bottom = true, side = true, focused = true, compact = true,
    role_tank = true, role_healer = true, role_damage = true}

function transfer:Inspect(direction, live)
    local api = Options()
    local choice, profiles = api:Choice(), api:Profiles()
    if not live and (choice.trying or api:Trying() or api:Unsaved() or (api.Size and api:Size().trial)) then
        return nil, "HUD_EDITOR_BUSY"
    end
    local active = live and choice.trying or choice
    local template = active.preset and ("role_" .. active.preset) or active.layout
    if not templates[template] or not profiles.current or profiles.current ~= api:ProfileName() then return end
    local state = {rows = {}, profile = profiles.current, template = template, label = choice.label or template}
    -- LayoutMath.SnapOffsets rounds Screen edges to physical pixels.
    -- A repeat copy can differ by half a pixel plus frame readback noise.
    if GetPhysicalScreenSize and UIParent.GetHeight then
        local _, height = GetPhysicalScreenSize()
        if HUD.PublicNumber(height) and height > 0 then state.copyTolerance = .51 * UIParent:GetHeight() / height end
    end
    local talents = profiles.talents or {}
    if talents.enabled then state.block = "HUD_PROFILE_SPEC" end
    local core = Version(self.addon)
    local ids, enabled = {core, template, tostring(talents.active)}, {}
    for _, m in ipairs(api:Modules()) do
        if m.state == "pendingReload" then return nil, "HUD_EDITOR_BUSY" end
        enabled[m.key] = m.state == "enabled"
        if enabled[m.key] and folders[m.key] then
            if Version(self.addon .. "_" .. folders[m.key]) ~= core then return nil, "DPP_HUD_MANUAL" end
        end
        ids[#ids + 1] = m.key .. "=" .. m.state
    end
    local function Registered(module)
        local result = {}
        if enabled[module] then
            for _, element in ipairs(api:Elements(module)) do result[element.key] = element.label or true end
        end
        return result
    end
    if direction == "fit" then
        state.infoTop = Registered("infobar")["info.top"]
        if core == "0.8.5" then state.groupLabels = Registered("groupframes") end
    end
    if direction == "fit" and template == "compact" then
        state.loose = Registered("statusbars")["status.loose"]
    end
    state.units = enabled.unitframes
    local registered = Registered("unitframes")
    if direction == "fit" then state.unitLabels = registered end
    for _, map in ipairs(maps) do
        if registered[map.key] then
            local frame = _G["DefaultUIPlusPlusUnit" .. map.index]
            state.rows[#state.rows + 1] = {map = map, frame = frame, current = HUD.Bounds(frame, true)}
        end
    end
    registered = Registered("actionbars")
    if enabled.actionbars and api.Revealed and api:Revealed("actionbars") then return nil, "HUD_EDITOR_BUSY" end
    for _, map in ipairs(bars) do
        if registered[map.key] and api.Values and api:Values("actionbars", map.key).brought ~= false then
            local ok, row = pcall(BarRow, map)
            if ok and row then state.rows[#state.rows + 1] = row end
        end
    end
    -- DPP gives these headers their own positions. They don't have a
    -- Blizzard copy mapping. Use DPP's localized name in the fit preview.
    if direction == "fit" then
        -- With both corner rows stored, DPP changes its band layout.
        -- Translate their verified headers temporarily as a pair instead.
        local kinds = {"stance", "pet"}
        local screen = core == "0.8.5" and api:Screen()
        if type(screen) == "table" and screen.aspect == "32:9" then
            state.live = live
            if enabled.tooltips and Version(self.addon .. "_Tooltips") == core then
                state.tooltip = Registered("tooltips").tooltip
            end
            kinds = {"stance", "pet", "micro", "bags"}
            if enabled.damagemeter and Version(self.addon .. "_DamageMeter") == core then
                state.meter = Registered("damagemeter")["meter.window"]
            end
        end
        for _, kind in ipairs(kinds) do
            local key = "bar." .. kind
            -- Compact keeps mouseover headers with brought off.
            local mouseover = template == "compact" and (kind == "micro" or kind == "bags")
            if type(registered[key]) == "string" and (mouseover or api:Values("actionbars", key).brought ~= false) then
                local map = {key = key, system = "ActionBar", displayLabel = registered[key],
                    button = "DefaultUIPlusPlusBar" .. kind:sub(1, 1):upper() .. kind:sub(2) .. "Button1"}
                local ok, row = pcall(BarRow, map, mouseover)
                if ok and row then
                    if kind == "micro" or kind == "bags" then
                        state.corner = state.corner or {}
                        state.corner[key] = row
                        if live then state.rows[#state.rows + 1] = row end
                    else
                        state.rows[#state.rows + 1] = row
                    end
                elseif ok and key == "bar.pet" and core == "0.8.5" then
                    state.hiddenPetBar = map
                end
            end
        end
    end
    if Registered("minimap").minimap then
        local ok, row = pcall(MinimapRow)
        if ok and row then state.rows[#state.rows + 1] = row end
    end
    state.identity = table.concat(ids, "|")
    if #state.rows > 0 then return state end
end

-- Forever centers the combined action bar, menu and bags. DefaultUI++
-- gives the button band its own root and parks the menu elsewhere.
local function IsDefaultBar(context, map)
    local entry = HUD.FindSystem(context.transferLayout or context.generated, map)
    return entry and (entry.isInDefaultPosition or (context.transferDefaults and context.transferDefaults[entry]))
end

local function StackLeft(context, row, x, y)
    local number = row.map.number
    local center = (context.rect.left + context.rect.right) / 2
    local width = row.current.width
    if number == 1 then return center - width / 2 end

    -- A preset can put both bottom bars on one line. Center the pair
    -- together, keeping the projected gap where their widths permit it.
    local sibling = number == 2 and bars[3] or bars[2]
    for _, peer in ipairs(context.state.rows) do
        if peer.map == sibling and peer.current and IsDefaultBar(context, peer.map) then
            local pos, px, py = HUD.Position(context, peer.map, peer.frame)
            if pos then
                local other = peer.current
                local dx, dy = HUD.PointOrigin(pos.point, 0, 0, other.width, other.height)
                if math.abs(py - dy - y) < .01 then
                    local gap = number == 2 and px - dx - x - width or x - (px - dx) - other.width
                    local span = width + other.width + math.max(4, gap)
                    if span > context.rect.width then return x end
                    return number == 2 and center - span / 2 or center + span / 2 - width
                end
            end
        end
    end
    return center - width / 2
end

local function StockBand(context)
    local main = HUD.FindSystem(context.transferLayout or context.generated, bars[1])
    local anchor = main and main.anchorInfo
    return anchor and not main.anchorInfo2 and anchor.relativeTo == "MicroMenuContainer"
        and anchor.point == "BOTTOMRIGHT" and anchor.relativePoint == "BOTTOMLEFT"
        and (IsDefaultBar(context, bars[1]) or (anchor.offsetX == -4.5 and anchor.offsetY == -4))
end

function transfer:CopyPosition(context, row, x, y)
    local number = row.map.number
    if not number or number > 3 or (number > 1 and not IsDefaultBar(context, row.map))
        or not StockBand(context) then return x, y end

    x = StackLeft(context, row, x, y)
    -- Centered docks the band at the display edge. Copying Blizzard's
    -- menu height leaves a gap below it. Shift default rows together,
    -- preserving their spacing and any artwork below the band.
    if context.state.template == "centered" then
        for _, band in ipairs(context.state.rows) do
            if band.map == bars[1] and band.current then
                local pos, _, bottom = HUD.Position(context, band.map, band.frame)
                if pos and pos.point == "BOTTOMRIGHT" then
                    local art = band.groupCurrent or band.current
                    local edge = context.rect.bottom + (band.current.bottom - art.bottom)
                    y = edge + (y - bottom)
                end
                break
            end
        end
    end
    return x, y
end

function transfer:Encode(row, x, y)
    if math.abs(x) > 10000 or math.abs(y) > 10000 then return end
    if row.map.groupPoint then
        local px, py = HUD.PointOrigin(row.map.groupPoint, x, y, x + row.current.width, y + row.current.height)
        return {zone = "Screen", point = row.map.groupPoint, relPoint = "BOTTOMLEFT", x = px, y = py}, x, y
    end
    if row.map.key == "info.top" then
        local center, top = x + row.current.width / 2, y + row.current.height
        if center > 10000 or top > 10000 then return end
        return {zone = "Screen", point = "TOP", relPoint = "BOTTOMLEFT", x = center, y = top}, x, y
    end
    if row.map.key == "status.loose" then
        local center = x + row.current.width / 2
        if center > 10000 then return end
        return {zone = "Screen", point = "BOTTOM", relPoint = "BOTTOMLEFT", x = center, y = y}, x, y
    end
    return {zone = "Screen", point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = x, y = y}, x, y
end

-- Only accept a fresh, local positions export. Never decode user-supplied
-- strings. Leave styles, module options and account interface size at home.
local function Read(api)
    local codec = C_EncodingUtil
    local text = api:ExportProfile({modules = {}, positions = true, size = false})
    if not codec or type(text) ~= "string" or #text > 32768 then return end
    local body = text:match("^DUI1:([%w+/=]+)$")
    if not body then return end
    local raw = codec.DecompressString(codec.DecodeBase64(body))
    if not raw or #raw > 131072 then return end
    local data = codec.DeserializeCBOR(raw)
    if type(data) ~= "table" or type(data.schema) ~= "table" or type(data.layout) ~= "table"
        or (data.layouts ~= nil and type(data.layouts) ~= "table") then return end
    if type(data.addonVersion) ~= "string" or data.addonVersion:gsub("^v", "") ~= Version(transfer.addon) then return end
    return data
end

-- Core/Units.lua gives these roots global names even when no unit is
-- present. Layout/Presets/Base.lua resolves hangFrom to a zone offset,
-- so moving Target alone can leave Target of Target on the other display.
-- Accept only a resolved rectangle that agrees with a single anchor on
-- the stock Screen or CenterColumn. Never show or move a secure frame.
local function ZoneBounds(frame, rect, epsilon, petBar)
    local b = HUD.Bounds(frame, false)
    if not b or frame:GetNumPoints() ~= 1 then return end
    local point, zone, relative, x, y = frame:GetPoint()
    if Parent(zone) ~= UIParent or zone:GetName() or not HUD.PublicNumber(x) or not HUD.PublicNumber(y)
        or type(point) ~= "string" or type(relative) ~= "string" then return end
    local z = HUD.Bounds(zone, true)
    -- Some presets anchor the pet header to the short action bar band.
    -- Its bottom center coincides with the Screen zone's bottom center.
    local band = petBar and relative == "BOTTOM" and z and z.height < rect.screenHeight
    if not z or math.abs(z.bottom) > epsilon or (not band and math.abs(z.height - rect.screenHeight) > epsilon)
        or z.width > rect.screenWidth + epsilon
        or math.abs(z.left + z.width / 2 - rect.screenWidth / 2) > epsilon then return end
    local rx, ry = HUD.PointOrigin(relative, z.left, z.bottom, z.left + z.width, z.bottom + z.height)
    local fx, fy = HUD.PointOrigin(point, b.left, b.bottom, b.left + b.width, b.bottom + b.height)
    local scale = HUD.Scale(frame) / HUD.Scale(UIParent)
    if math.abs(fx - rx - x * scale) <= epsilon and math.abs(fy - ry - y * scale) <= epsilon then
        return b, not frame:IsVisible()
    end
end

local function IncludeUnitFrames(context)
    local state = context.state
    for _, unit in ipairs({"Pet", "Targettarget", "Focustarget"}) do
        local key = "unit." .. unit:lower()
        local label = state.unitLabels[key]
        if type(label) == "string" then
            state.rows[#state.rows + 1] = {frame = _G["DefaultUIPlusPlusUnit" .. unit],
                map = {key = key, system = "UnitFrame", displayLabel = label}}
        end
    end
    for _, row in ipairs(state.rows) do
        local map = row.map
        if map.system == "UnitFrame" and map.index ~= "Player" and not row.current then
            local ok, bounds, hidden = pcall(ZoneBounds, row.frame, context.rect, state.copyTolerance or .01)
            if ok and bounds then
                row.current = bounds
                if hidden then
                    local label = map.displayLabel or API.GetText(map.label)
                    row.map = {key = map.key, system = map.system,
                        displayLabel = string.format(API.GetText("DPP_HUD_HIDDEN"), label)}
                    context.identity = context.identity .. "|hidden=" .. map.key
                end
            end
        end
    end
end

-- Older Offhand copies included the Micro Menu inset. Identify the pair
-- by its exported UI offsets before pixel snapping, never by the screen
-- resolution. A manually raised row or a different preset stays put.
local function DockCenteredCopy(state, saved, band, upper, rect)
    if not (state.profile == "Offhand HUD" or state.profile:match("^Offhand HUD %d+$"))
        or not band or not band.current or not upper or not upper.current then return end
    local function Matches(row, y)
        local p = saved[row.map.key]
        return type(p) == "table" and p.zone == "Screen" and p.point == "BOTTOMLEFT"
            and p.relPoint == "BOTTOMLEFT" and HUD.PublicNumber(p.y) and math.abs(p.y - y) < .001
    end
    if not saved[band.map.key] or not saved[upper.map.key] then return end
    local native = API.GetHUDTransferSource(false)
    if native and native.generated and native.transferLayout then
        if not StockBand(native) or not IsDefaultBar(native, upper.map) then return end
        local main, _, y = HUD.Position(native, band.map, band.frame)
        local second, _, stacked = HUD.Position(native, upper.map, upper.frame)
        if not main or not second or second.point ~= "BOTTOM"
            or not Matches(band, y) or not Matches(upper, stacked) then return end
    else
        -- Forever can lose the source row at restart. Only recognize the
        -- exact old export pair, in UI units before DPP's pixel rounding.
        -- These are identifiers, never destination offsets.
        if not Matches(band, 27.7) or not Matches(upper, 101.9231)
            or (native and native.generated and not StockBand(native)) then return end
        local lower, higher = saved[band.map.key], saved[upper.map.key]
        if not HUD.PublicNumber(lower.x) or not HUD.PublicNumber(higher.x)
            or math.abs(higher.x - lower.x - 7) > .001 then return end
    end
    local shift = rect.bottom - (band.groupCurrent or band.current).bottom
    local center = (rect.left + rect.right) / 2
    for _, row in ipairs({band, upper}) do
        row.fit = {left = center - row.current.width / 2, bottom = row.current.bottom + shift}
    end
end

-- The first secure raid header anchors to the anonymous grid container.
-- Preserve its growth point. Never move its individual cells.
local function IncludeGroups(state, rect)
    if not state.groupLabels then return end
    local raid = _G.DefaultUIPlusPlusGroupRaid1
    local function Add(key, frame)
        local label = state.groupLabels[key]
        if type(label) ~= "string" or Parent(frame) ~= UIParent then return end
        local ok, b = pcall(ZoneBounds, frame, rect, state.copyTolerance or .01)
        if ok and b then
            local point = frame:GetPoint()
            state.rows[#state.rows+1] = {frame = frame, current = b,
                map = {key = key, displayLabel = label, groupPoint = point}}
        end
    end
    if raid and not (raid.IsForbidden and raid:IsForbidden()) and raid:GetNumPoints() == 1 then
        local _, container = raid:GetPoint()
        if container and not container:GetName() then Add("group.raid", container) end
    end
    Add("group.party", _G.DefaultUIPlusPlusGroupParty)
end

local projected = {}
local function Original(frame)
    local p = projected[frame]
    if not p or frame:GetNumPoints() ~= 1 then return end
    local point, zone, relative, x, y = frame:GetPoint()
    if point == p.point and zone == p.zone and relative == p.relative
        and HUD.PublicNumber(x) and HUD.PublicNumber(y)
        and math.abs(x - p.x) < .001 and math.abs(y - p.y) < .001 then return p end
end

-- DPP stores absolute Screen points. Keep the source display for each
-- verified import, so a later side/scale change can translate the original
-- offsets as a set. A Move Frames edit invalidates only the edited row.
local function History()
    local db = API.GetBridgeStorage and API.GetBridgeStorage(transfer.id)
    if not db then return end
    db.imports = db.imports or {}
    return db.imports
end

local function ScreenPoint(p, point)
    return type(p) == "table" and p.zone == "Screen" and p.relPoint == "BOTTOMLEFT"
        and p.point == point and HUD.PublicNumber(p.x) and HUD.PublicNumber(p.y)
end

-- Old Centered imports predate the display record. Require corroborating
-- anchors, not just a generated profile name. The TOP strip identifies
-- the old midpoint and Blizzard copies can use a five-unit inset.
-- Older Fit could squeeze only the outlying rows into one half of a
-- dual landscape span. Undo that pass only if both band rows agree.
local function LegacyDisplay(state, saved, r, rows)
    if state.template ~= "centered" or not (state.profile == "Offhand HUD"
        or state.profile:match("^Offhand HUD %d+$")) then return end
    local info, main, upper, edge = saved["info.top"], saved["bar.main"], saved["bar.bottomleft"], saved["bar.right1"]
    if not ScreenPoint(info, "TOP") or not ScreenPoint(main, "BOTTOMLEFT")
        or not ScreenPoint(upper, "BOTTOMLEFT") or not ScreenPoint(edge, "BOTTOMLEFT")
        or upper.y <= main.y or info.y <= upper.y then return end
    local function Width(key)
        local row = rows[key]
        return row and row.current and row.current.width
    end
    local mw, uw, ew = Width("bar.main"), Width("bar.bottomleft"), Width("bar.right1")
    if not mw or not uw or not ew then return end
    local function Centered(x, width, center) return math.abs(x + width / 2 - center) < 4 end
    local function recover(x) return x end
    if not Centered(main.x, mw, info.x) or not Centered(upper.x, uw, info.x) then
        if math.abs(r.screenWidth - 2 * r.width) > 1 or math.abs(r.screenHeight - r.height) > 1
            or r.width <= math.max(mw, uw, ew) then return end
        local low = main.x >= r.width and r.width or 0
        local center = low + r.width / 2
        -- Copy from Blizzard can already have repaired the band and the
        -- edge bar, leaving the DPP-only grid and forms on the old side.
        -- Require both displaced together before centering that pair.
        local inset = low + r.width - edge.x - ew
        if Centered(main.x, mw, center) and Centered(upper.x, uw, center)
            and (math.abs(inset - 8) < 2 or math.abs(inset - 5) < .5) then
            local raid, stance, sw = saved["group.raid"], saved["bar.stance"], Width("bar.stance")
            local split = sw and ScreenPoint(raid, "BOTTOM") and ScreenPoint(stance, "BOTTOMLEFT")
                and math.abs(raid.x - center) > r.width / 8
                and math.abs(raid.x - stance.x - sw / 2) < sw
            return {left = low, bottom = 0, width = r.width, height = r.height, split = split}
        end
        recover = function(x, width)
            if x < low or x + width > low + r.width or width >= r.width then return x end
            local source = (x - low) * (r.screenWidth - width) / (r.width - width)
            -- Fit left an axis alone if it already fit on that side.
            if source >= low and source + width <= low + r.width then return x end
            return source
        end
        if not Centered(recover(main.x, mw), mw, info.x)
            or not Centered(recover(upper.x, uw), uw, info.x) then return end
    end
    local right = recover(edge.x, ew) + ew + 8
    local left = 2 * info.x - right
    local party = saved["group.party"]
    if ScreenPoint(party, "TOPLEFT") and math.abs(party.x - 16 - left) < 2 then left = party.x - 16 end
    if left < -2 or info.x - left < mw / 2 or main.y < -1 then return end
    if math.abs(left - r.left) < 1 and math.abs(right - r.right) < 1
        and math.abs(main.y - r.bottom) < 1 and math.abs(info.y - r.top) < 1 then return end
    return {left = left, bottom = main.y, width = 2 * (info.x - left), height = info.y - main.y,
        recover = recover}
end

local function Reference(state, saved, r)
    local history = History()
    local prior = history and history[state.profile]
    local known = prior and prior[state.template]
    local rows = {}
    for _, row in ipairs(state.rows) do rows[row.map.key] = row end
    local legacy = not prior and LegacyDisplay(state, saved, r, rows)
    return function(key, point)
        local p = saved[key]
        if not ScreenPoint(p, point) then return end
        local entry = known and known[key]
        if entry and HUD.Same(entry.position, p) then return entry.rect end
        return legacy
    end
end

-- At 32:9 DPP places some families relative to CenterColumn. For edge
-- anchors use that zone's actual extent, not the entire spanned canvas.
local function Column(frame, r, epsilon)
    if not frame or not frame.GetNumPoints or frame:GetNumPoints() ~= 1 then return end
    local _, zone = frame:GetPoint()
    if Parent(zone) ~= UIParent or zone:GetName() then return end
    local z = HUD.Bounds(zone, true)
    if z and math.abs(z.bottom) <= epsilon and math.abs(z.height - r.screenHeight) <= epsilon
        and z.width < r.screenWidth and math.abs(z.left + z.width / 2 - r.screenWidth / 2) <= epsilon then
        return z
    end
end

-- DPP 0.8.5 Window.lua and Tooltips/Module.lua use unnamed holders.
-- Inspect only at a solve. Require a unique match, never a name guess
-- or a write to GameTooltip (which also serves cursor and owner anchors).
local function Holders(state, r)
    if not UIParent.GetChildren or InCombatLockdown() then return end
    local found, duplicate = {}, {}
    local function Inspect(f)
        if f:IsForbidden() or f:IsProtected() or f:GetName() or f:GetFrameStrata() ~= "MEDIUM"
            or f:GetNumPoints() ~= 1 or f:IsMouseEnabled() then return end
        local point, zone, relative = f:GetPoint()
        if point ~= "BOTTOMRIGHT" or (relative ~= point and relative ~= "BOTTOMLEFT") then return end
        local b = ZoneBounds(f, r, state.copyTolerance or .01)
        if not b then return end
        local key
        if state.tooltip and f:GetNumChildren() == 0 and math.abs(f:GetWidth() - 250) < .01
            and math.abs(f:GetHeight() - 150) < .01 and relative == point
            and math.abs(zone:GetWidth() - r.screenWidth) < 1 then
            key = "tooltip"
        elseif state.meter and f:GetNumChildren() == 1 and b.width > 100 then
            local window = f:GetChildren()
            if window:IsForbidden() or window:GetName() or window:GetNumPoints() ~= 2
                or not window:GetScript("OnMouseWheel") or not window:GetScript("OnMouseUp") then return end
            for i, corner in ipairs({"BOTTOMLEFT", "BOTTOMRIGHT"}) do
                local p, parent, rel = window:GetPoint(i)
                if parent ~= f or p ~= corner or rel ~= p then return end
            end
            key = "meter"
        end
        if not key then return end
        if found[key] then duplicate[key] = true end
        found[key] = {frame = f, current = b}
    end
    local ok, children = pcall(function() return {UIParent:GetChildren()} end)
    if not ok then return end
    for _, f in ipairs(children) do pcall(Inspect, f) end
    for key in pairs(duplicate) do found[key] = nil end
    return found.meter, found.tooltip
end

local function Translate(row, r, source, saved, point, x, y)
    local b, key = row.current, row.map.key
    local left, bottom = b.left, b.bottom
    local ox, oy = source and source.left or 0, source and source.bottom or 0
    local dx = r.width - (source and source.width or r.screenWidth)
    local dy = r.height - (source and source.height or r.screenHeight)
    if saved then
        local ax, ay = HUD.PointOrigin(point, 0, 0, b.width, b.height)
        left, bottom = saved.x - ax, saved.y - ay
        local centered = ox + (source.width - b.width) / 2
        if source.split and (key == "bar.stance" or key == "group.raid") then
            left = centered
        elseif source.recover then
            local restored = source.recover(left, b.width)
            if key == "bar.main" or key == "bar.bottomleft" or key == "group.raid"
                or (key == "bar.stance" and math.abs(restored - centered) < 4) then
                left = centered
            elseif restored >= ox - 1 and restored + b.width <= ox + source.width + 1
                and (key ~= "group.party" or math.abs(restored - ox - 16) < 2) then
                left = restored
            end
        end
    end
    return {left = left - ox + r.left + x * dx, bottom = bottom - oy + r.bottom + y * dy}
end

-- DPP 0.8.2 places generated anchors on the entire UIParent. Move a
-- preset's stack together even when some members already fit on Mainhand.
-- Explicit Move Frames positions keep the shared containment-only policy.
-- A Mainhand-aware solver reports the game display via Screen already.
function transfer:PlanFit(context)
    local r, state = context.rect, context.state
    if not r.isSpanned then return end
    -- Stock 0.8.5 solves the role templates through the same zones as
    -- Bottom and Centered. Keep earlier role versions containment-only.
    if state.template:match("^role_") and Version(self.addon) ~= "0.8.5" then return end
    local api = Options()
    if type(GetPhysicalScreenSize) ~= "function" then return "DPP_HUD_MANUAL" end
    local screen = api:Screen()
    local w, h = GetPhysicalScreenSize()
    if type(screen) ~= "table" or not HUD.PublicNumber(screen.width) or not HUD.PublicNumber(screen.height)
        or not HUD.PublicNumber(w) or not HUD.PublicNumber(h) or w <= 0 or h <= 0 then
        return "DPP_HUD_MANUAL"
    end
    if screen.width ~= w or screen.height ~= h then
        if screen.width == math.floor(w * r.width / r.screenWidth + .5)
            and screen.height == math.floor(h * r.height / r.screenHeight + .5) then return end
        return "DPP_HUD_MANUAL"
    end
    local data = Read(api)
    if not data or api:ProfileName() ~= state.profile then return "DPP_HUD_MANUAL" end
    local saved = state.template == "classic" and data.layout or (data.layouts or {})[state.template]
    if saved ~= nil and type(saved) ~= "table" then return "DPP_HUD_MANUAL" end
    saved = saved or {}
    IncludeUnitFrames(context)
    IncludeGroups(state, r)
    -- The pet header can be hidden on a character without a pet. Only
    -- include a brought, registered bar with a verifiable zone anchor.
    local pet = state.hiddenPetBar
    if pet then
        local frame = Parent(_G[pet.button])
        if Parent(frame) == UIParent and frame:GetEffectiveAlpha() > 0 then
            local ok, bounds, hidden = pcall(ZoneBounds, frame, r, state.copyTolerance or .01, true)
            if ok and bounds and hidden then
                pet.displayLabel = string.format(API.GetText("DPP_HUD_HIDDEN"), pet.displayLabel)
                state.rows[#state.rows + 1] = {map = pet, frame = frame, current = bounds}
                context.identity = context.identity .. "|hidden=" .. pet.key
            end
        end
    end
    -- Reconstruct the unmodified DPP solve for a repeat preview. A
    -- subsequent placement by DPP or Move Frames supersedes our offset.
    local function UndoProjection(row)
        local p = row.current and Original(row.frame)
        if p then
            -- Keep measured artwork for the diagram. Only the solver needs
            -- the underlying preset coordinates to avoid a second shift.
            row.liveBounds = row.groupCurrent or row.current
            local ratio = HUD.Scale(row.frame) / HUD.Scale(UIParent)
            local function Undo(b)
                return {left = b.left - (p.x - p.originalX) * ratio, bottom = b.bottom - (p.y - p.originalY) * ratio,
                    width = b.width, height = b.height}
            end
            row.current = Undo(row.current)
            if row.groupCurrent then row.groupCurrent = Undo(row.groupCurrent) end
        end
    end
    for _, row in ipairs(state.rows) do UndoProjection(row) end
    local reference
    if Version(self.addon) == "0.8.5" then
        state.display = {left = r.left, bottom = r.bottom, width = r.width, height = r.height}
        reference = Reference(state, saved, r)
    end
    local placement = state.units and api:Values("unitframes").placement or nil
    local topLeft = placement == "topleft" or (placement == nil and state.template == "classic")
    local band, upper, small = nil, nil, {}
    for _, row in ipairs(state.rows) do
        local map, b = row.map, row.current
        local key = map.key
        if key == "bar.main" then band = row end
        if key == "bar.bottomleft" then upper = row end
        local point = map.groupPoint or "BOTTOMLEFT"
        local source = reference and reference(key, point)
        if b and (not saved[key] or source) then
            local x, y
            if map.system == "UnitFrame" then
                -- Focused tracks character feet. Classic uses the top left.
                -- Other rows reserve a fixed stack below the unit family.
                if topLeft then x, y = 0, 1
                else x, y = .5, state.template == "focused" and .4 or 0 end
            elseif key == "group.raid" and state.template == "side" and map.groupPoint == "TOPRIGHT" then
                x, y = .5, .7
            elseif map.groupPoint then
                x, y = HUD.PointOrigin(map.groupPoint, 0, 0, 1, 1)
            elseif map.system == "Minimap" then
                x, y = 1, 1
            elseif key == "bar.micro" or key == "bar.bags" then
                local point, _, relative = row.frame:GetPoint()
                if point == "BOTTOMRIGHT" and relative == "BOTTOMRIGHT" then
                    x, y = 1, 0
                else
                    x, y = .5, 0
                end
            elseif key == "bar.stance" or key == "bar.pet" then
                x, y = .5, 0
                small[#small + 1] = row
            elseif map.number and map.number <= 3 then
                x, y = .5, 0
            elseif key == "bar.right1" or key == "bar.right2" then
                x, y = 1, .5
            end
            if x then
                local zone = source or (screen.aspect == "32:9" and Column(row.frame, r, state.copyTolerance or .01))
                row.fit = Translate(row, r, zone, source and saved[key], point, x, y)
                if key == "bar.main" and row.groupCurrent then
                    row.fit.bottom = r.bottom + b.bottom - row.groupCurrent.bottom
                end
            end
        end
    end
    local corner = state.corner
    local stock = corner and corner["bar.micro"] and corner["bar.bags"]
        and not saved["bar.micro"] and not saved["bar.bags"]
    local classic = stock and state.template == "classic"
    if classic then
        -- Classic anchors both headers inside the full band. Stack them
        -- together at the outside edge when the band moves to Mainhand.
        local menu, bags = corner["bar.micro"], corner["bar.bags"]
        menu.fit = {left = r.right - menu.current.width - 4, bottom = r.bottom + 2}
        bags.fit = {left = r.right - bags.current.width - 4, bottom = menu.fit.bottom + menu.current.height + 4}
    end
    local meter, tooltip
    if stock and (state.meter or (state.live and state.tooltip)) then
        meter, tooltip = Holders(state, r)
        if meter then UndoProjection(meter) end
        if tooltip then UndoProjection(tooltip) end
    end
    -- Reserve only the part of the right edge occupied at this height.
    local function RightEdge(bottom, top)
        local right = r.right - 4
        for _, row in ipairs(state.rows) do
            if row.map.key == "bar.right1" or row.map.key == "bar.right2" then
                local at = row.fit or row.current
                if at and at.left > r.right - r.width / 4 and at.bottom < top
                    and at.bottom + row.current.height > bottom then
                    right = math.min(right, at.left - 6)
                end
            end
        end
        return right
    end
    local mirror = state.template == "bottom" or state.template == "role_tank" or state.template == "role_healer"
    local dedicated = state.template == "compact" or state.template == "focused"
    local foot = 4
    if stock and mirror then
        local bags = corner["bar.bags"]
        foot = (bags.fit and bags.fit.bottom - r.bottom or bags.current.bottom) + bags.current.height + 1
    end
    if stock and (not dedicated or (state.live and meter)) and type(state.meter) == "string"
        and (not saved["meter.window"] or (reference and reference("meter.window", "BOTTOMRIGHT"))) then
        local inset, edge = 0, nil
        for _, row in pairs(corner) do
            if classic then
                inset = math.max(inset, row.current.width + 4)
                edge = r.screenWidth / 2
            else
                local z = Column(row.frame, r, state.copyTolerance or .01)
                local point, _, relative, x = row.frame:GetPoint()
                if not z or point ~= "BOTTOMRIGHT" or relative ~= point or not HUD.PublicNumber(x) then
                    edge = nil
                    break
                end
                local temporary = Original(row.frame)
                if temporary then x = temporary.originalX end
                edge = z.left + z.width
                inset = math.max(inset, row.current.width - x * HUD.Scale(row.frame) / HUD.Scale(UIParent))
            end
        end
        if mirror then
            local height = meter and meter.current.height or 195
            inset = r.right - RightEdge(r.bottom + foot, r.bottom + foot + height)
        end
        if dedicated then
            local original = Original(meter.frame)
            local _, _, _, x = meter.frame:GetPoint()
            inset = math.max(inset, -(original and original.originalX or x) * HUD.Scale(meter.frame) / HUD.Scale(UIParent))
        end
        local width = meter and meter.current.width or 238
        if edge and inset + width < (r.width - (band and band.current and band.current.width or 1024)) / 2 then
            local old = saved["meter.window"]
            local row = meter or {
                current = {left = (old and old.x or edge - inset) - width, bottom = old and old.y or 4,
                    width = width, height = 76},
            }
            row.map = {key = "meter.window", groupPoint = "BOTTOMRIGHT",
                displayLabel = meter and state.meter or string.format(API.GetText("DPP_HUD_ESTIMATE"), state.meter)}
            row.fit = {left = r.right - inset - width, bottom = r.bottom + foot}
            state.rows[#state.rows + 1] = row
        end
    end
    if state.live and tooltip and not saved.tooltip then
        local bags = corner["bar.bags"]
        local bottom = (bags.fit and bags.fit.bottom or r.bottom + bags.current.bottom) + bags.current.height + 8
        -- Leave the whole side-bar stack clear, including for tall tooltips.
        local right = RightEdge(bottom, r.top)
        if meter and meter.frame:IsVisible() then
            local at = meter.fit or meter.current
            if at.left < right and at.left + meter.current.width > right - tooltip.current.width then
                bottom = math.max(bottom, at.bottom + meter.current.height + 8)
            end
        end
        tooltip.map = {key = "tooltip"}
        tooltip.fit = {left = right - tooltip.current.width, bottom = bottom}
        state.rows[#state.rows + 1] = tooltip
    end
    -- The bare Compact band includes the lift above the loose XP strip.
    -- Clear the top of that holder when stacking the second row.
    if state.template == "compact" and band and band.fit and upper and upper.fit then
        upper.fit.bottom = math.max(upper.fit.bottom, band.fit.bottom + band.current.height + 4)
    end
    -- The anonymous top strip changes width with its feeds. Preview the
    -- stock kit size, but save its TOP anchor so the actual width and scale
    -- never affect centering. Leave custom positions and info.right alone.
    local oldTop = reference and reference("info.top", "TOP") and saved["info.top"]
    local mid = r.left + r.width / 2
    if type(state.infoTop) == "string" and (oldTop or not saved["info.top"])
        and (math.abs(mid - (oldTop and oldTop.x or r.screenWidth / 2)) > .5
            or math.abs(r.top - (oldTop and oldTop.y or r.screenHeight)) > .5) then
        local label = string.format(API.GetText("DPP_HUD_ESTIMATE"), state.infoTop)
        state.rows[#state.rows + 1] = {
            map = {key = "info.top", displayLabel = label},
            current = {left = (oldTop and oldTop.x or r.screenWidth / 2) - 280,
                bottom = (oldTop and oldTop.y or r.screenHeight) - 18, width = 560, height = 18},
            fit = {left = r.left + r.width / 2 - 280, bottom = r.top - 18},
        }
    end
    -- Compact's loose strips have an anonymous holder. Stock 0.8.2
    -- requests the absent status.xp width, so it uses the full four-strip
    -- kit. Estimate only the untouched default and never claim a measured
    -- fit for this row. Anchor its center independently of kit width.
    local oldLoose = reference and reference("status.loose", "BOTTOM") and saved["status.loose"]
    if type(state.loose) == "string" and (oldLoose or not saved["status.loose"]) then
        local label = string.format(API.GetText("DPP_HUD_ESTIMATE"), state.loose)
        state.rows[#state.rows + 1] = {
            map = {key = "status.loose", displayLabel = label},
            current = {left = (oldLoose and oldLoose.x or r.screenWidth / 2) - 512,
                bottom = oldLoose and oldLoose.y or 4, width = 1024, height = 18},
            fit = {left = r.left + r.width / 2 - 512, bottom = r.bottom + 4},
        }
        -- Keep the entire small row above both strips, including a pet.
        local lift = 0
        for _, row in ipairs(small) do lift = math.max(lift, r.bottom + 30 - row.fit.bottom) end
        for _, row in ipairs(small) do row.fit.bottom = row.fit.bottom + lift end
    end
    -- Centered can have a manually raised second row. Leave a small
    -- clearance for the forms/pet row if it would intersect that bar.
    if state.template == "centered" and upper and upper.current then
        DockCenteredCopy(state, saved, band, upper, r)
        local b, at = upper.current, upper.fit or upper.current
        for _, row in ipairs(small) do
            local f, size = row.fit, row.current
            if f.left < at.left + b.width and f.left + size.width > at.left
                and f.bottom + size.height > at.bottom and f.bottom < at.bottom + b.height + 8 then
                f.bottom = at.bottom + b.height + 8
            end
        end
        -- The old split profile kept the grid at its old height even
        -- when the copied second bar pushed the forms row upwards.
        for _, grid in ipairs(state.rows) do
            if grid.map.key == "group.raid" and grid.fit and saved["group.raid"] then
                local source = reference and reference(grid.map.key, grid.map.groupPoint)
                if source and source.split then
                    for _, row in ipairs(small) do
                        grid.fit.bottom = math.max(grid.fit.bottom, row.fit.bottom + row.current.height + 4)
                    end
                end
            end
        end
    end
end

-- Preview stock presets on the game display, including installer hovers.
-- Change only the offset of a verified DPP zone anchor, never its parent,
-- frame scale, click handlers, profile or protected button attributes.
local function ApplyRow(row)
    local f, target = row.frame, row.proposed
    if not f or not target or f:GetNumPoints() ~= 1 or InCombatLockdown() then return end
    local point, zone, relative, x, y = f:GetPoint()
    if not zone or Parent(zone) ~= UIParent or zone:GetName()
        or not HUD.PublicNumber(x) or not HUD.PublicNumber(y) then return end
    local old = Original(f)
    if old then x, y = old.originalX, old.originalY end
    local scale = HUD.Scale(f) / HUD.Scale(UIParent)
    local dx, dy = target.left - row.current.left, target.bottom - row.current.bottom
    local tx, ty = x + dx / scale, y + dy / scale
    if not old or math.abs(tx - old.x) > .001 or math.abs(ty - old.y) > .001 then
        f:SetPoint(point, zone, relative, tx, ty)
    end
    projected[f] = {point=point, zone=zone, relative=relative, originalX=x, originalY=y,
        x=tx, y=ty}
    return true
end

local function Restore(frame)
    local p = Original(frame)
    if p and not InCombatLockdown() then
        frame:SetPoint(p.point, p.zone, p.relative, p.originalX, p.originalY)
    end
end

function transfer:RefreshPreset(moving)
    if InCombatLockdown() or API.IsLoggingOut() or API.IsGeometryTransitionActive() then return false end
    local keep = {}
    local context = not moving and self:IsAvailable() and Version(self.addon) == "0.8.5"
        and API.GetHUDTransferSource(true)
    if context and not context.controller and context.rect.isSpanned then
        local state = self:Inspect("fit", true)
        context.state, context.identity = state, state and state.identity
        if state and not state.block and not self:PlanFit(context) then
            for _, row in ipairs(state.rows) do
                -- Project only stock anchors and recognized Offhand copies.
                -- Anonymous estimates require explicit import.
                if row.fit and row.frame then
                    HUD.Project(self, row, context, "fit")
                    if ApplyRow(row) then keep[row.frame] = true end
                end
            end
        end
    end
    for frame in pairs(projected) do
        if not keep[frame] then
            Restore(frame)
            projected[frame] = nil
        end
    end
    return true
end

function transfer:Prepare(state, rows)
    local api = Options()
    local data = Read(api)
    if not data or api:ProfileName() ~= state.profile then return end
    local payload = {schema = data.schema, addonVersion = data.addonVersion}
    local places
    -- The import replaces the entire supplied bucket. Forward every sibling
    -- from the decoded export, even when only one row was selected.
    if state.template == "classic" then
        payload.layout = data.layout
        places = payload.layout
    else
        payload.layouts = data.layouts or {}
        places = payload.layouts[state.template] or {}
        payload.layouts[state.template] = places
    end
    local changed = 0
    for _, row in ipairs(rows) do
        if row.position and not HUD.Same(places[row.map.key], row.position) then
            places[row.map.key] = row.position
            changed = changed + 1
        end
    end
    if changed == 0 then return nil, "ELLESMERE_HUD_NO_CHANGES" end
    local codec = C_EncodingUtil
    local raw = codec.SerializeCBOR(payload)
    if not raw or #raw > 131072 or not HUD.Same(codec.DeserializeCBOR(raw), payload) then return end
    local text = "DUI1:" .. codec.EncodeBase64(codec.CompressString(raw))
    if #text > 32768 then return end
    local report = api:CheckImport(text)
    if not report or report.positions ~= changed or report.size or report.failed ~= 0 or report.skipped ~= 0
        or next(report.missing) or next(report.modules) then return end
    local name = api:FreeProfileName("Offhand HUD")
    if not name or name == state.profile then return end
    return {name = name, snapshot = {name, payload}, warning = API.GetText("HUD_PROFILE_PRESETS"),
        apply = function()
            if api:ProfileName() ~= state.profile or api:FreeProfileName(name) ~= name then return false end
            local ok, actual, size = api:ImportProfile(text, name)
            if not ok or actual ~= name or api:ProfileName() ~= name or size then return false end
            local saved = Read(api)
            if not saved or not HUD.Same(saved.layout, data.layout)
                or not HUD.Same(saved.layouts or {}, payload.layouts or data.layouts or {}) then return false end
            if state.display then
                local history = History()
                if history then
                    local inherited = history[state.profile] or {}
                    local record, bucket = {}, {}
                    for template, entries in pairs(inherited) do record[template] = entries end
                    for key, entry in pairs(inherited[state.template] or {}) do bucket[key] = entry end
                    for _, row in ipairs(rows) do
                        if row.position then bucket[row.map.key] = {position = row.position, rect = state.display} end
                    end
                    record[state.template] = bucket
                    history[name] = record
                end
            end
            -- DPP can commit exactly the temporary zone offsets (notably
            -- Bottom, Side and Compact groups). Restore must never undo
            -- those anchors on the next layout event. Unchecked rows still
            -- belong to the reversible preview.
            for _, row in ipairs(rows) do
                if row.frame and row.position then projected[row.frame] = nil end
            end
            return true
        end}
end

-- Choice identifies the active layout even after installer skip. A completed
-- installer alone says nothing about which frames still fit on this display.
function transfer:WizardFitSummary(context, kept, total)
    local summary = string.format(API.GetText("DPP_HUD_KEEP"), context.state.label, context.profileName, kept, total)
    if kept < total then
        summary = summary .. "\n" .. string.format(API.GetText("HUD_PROFILE_BLOCKED"), total - kept)
    end
    return summary
end

HUD.Register(transfer)
transfer.labels.ELLESMERE_HUD_GUIDE_FIT = "DPP_HUD_FIT"
transfer.text = setmetatable({
    setupDesc = "DPP_HUD_SETUP", wizardExisting = "DPP_HUD_SETUP",
    wizardBody = "DPP_HUD_FIT",
}, {__index = transfer.text})
