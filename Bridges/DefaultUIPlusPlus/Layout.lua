local _, Offhand = ...
local API = Offhand.API
if not API or API.BRIDGE_CONTRACT ~= 1 or not API.IsForeverClient() then return end
local HUD = API.GetBridgeNamespace("HUD")

-- DefaultUI++ 0.8.2, 0.8.4, 0.8.5, 0.8.7 and 0.8.8. Limit placement writes to names and roots that can be
-- matched through both OptionsAPI and the reviewed frame hierarchy.
local transfer = {id = "DefaultUIPlusPlus", addon = "DefaultUIPlusPlus", name = "DefaultUI++", version = "0.8.8"}
transfer.previousVersions = {["0.8.2"] = true, ["0.8.4"] = true, ["0.8.5"] = true, ["0.8.7"] = true}

local function Version(folder)
    local value = C_AddOns.GetAddOnMetadata(folder, "Version")
    return type(value) == "string" and value:gsub("^v", "") or nil
end

local function HasDeferredLayout(version)
    return version == "0.8.7" or version == "0.8.8"
end

-- These packages share the same solver, holder hierarchy and mover.
local function ReviewedLayout(version)
    return version == "0.8.5" or HasDeferredLayout(version)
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
    -- The suite chooser also queries unavailable optional providers.
    if not _G.DefaultUIPlusPlus then return false end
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

function transfer:Inspect(direction, live, restoring, cooldownsOnly)
    local api = Options()
    if restoring then
        -- A normal single-display profile is entirely DPP's. Don't build
        -- a choice snapshot for every solve while its modules come up.
        local name = api:ProfileName()
        if type(name) ~= "string" or (name ~= "Offhand HUD" and not name:match("^Offhand HUD %d+$")) then return end
    end
    local choice, profiles = api:Choice(), api:Profiles()
    if not live and (choice.trying or api:Trying() or api:Unsaved() or (api.Size and api:Size().trial)) then
        return nil, "HUD_EDITOR_BUSY"
    end
    local active = live and choice.trying or choice
    local template = active.preset and ("role_" .. active.preset) or active.layout
    if not templates[template] or not profiles.current or profiles.current ~= api:ProfileName() then return end
    local state = {rows = {}, profile = profiles.current, template = template, label = choice.label or template}
    if restoring then
        if choice.trying or api:Trying() or api:Unsaved() then return end
        state.restoring = true
    end
    -- LayoutMath.SnapOffsets rounds Screen edges to physical pixels.
    -- A repeat copy can differ by half a pixel plus frame readback noise.
    if GetPhysicalScreenSize and UIParent.GetHeight then
        local _, height = GetPhysicalScreenSize()
        if HUD.PublicNumber(height) and height > 0 then state.copyTolerance = .51 * UIParent:GetHeight() / height end
    end
    local talents = profiles.talents or {}
    if talents.enabled then state.block = "HUD_PROFILE_SPEC" end
    local core = Version(self.addon)
    local reviewed = ReviewedLayout(core)
    local ids, enabled = {core, template, tostring(talents.active)}, {}
    for _, m in ipairs(api:Modules()) do
        -- Switching between profiles with different Chat switches can leave
        -- Chat pending for the whole session. Independent HUD modules still
        -- run. Never let an unsettled module into a saved import.
        if m.state == "pendingReload" and not (live and m.key == "chat") then
            return nil, "HUD_EDITOR_BUSY"
        end
        enabled[m.key] = m.state == "enabled"
        if enabled[m.key] and folders[m.key] then
            if Version(self.addon .. "_" .. folders[m.key]) ~= core then return nil, "DPP_HUD_MANUAL" end
        end
        ids[#ids + 1] = m.key .. "=" .. m.state
    end
    if cooldownsOnly then
        if choice.trying or api:Trying() or api:Unsaved() or not enabled.actionbars then return end
        if template ~= "centered" then
            state.live, state.units = true, enabled.unitframes
            return state
        end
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
        if reviewed then state.groupLabels = Registered("groupframes") end
        if live and not restoring and reviewed and enabled.dispel
            and Version(self.addon .. "_Dispel") == core then
            state.dispel = Registered("dispel")
        end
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
        local screen = reviewed and api:Screen()
        if type(screen) == "table" and (screen.aspect == "32:9" or live or restoring) then
            -- Packs:Changed covers both moved elements and edited layout
            -- options. Never infer an untouched setup from the profile name.
            if live and template == "centered" then
                state.centeredPreset = not choice.trying and choice.changed == false
            end
            if screen.aspect == "32:9" or restoring then
                state.stockCentered = template == "centered" and not choice.trying and choice.changed == false
                state.stockRole = (template == "role_damage" or template == "role_healer")
                    and not choice.trying and choice.changed == false
            end
            state.live = live
            if live then
                state.exit = registered["bar.exit"]
                if enabled.auras and Version(self.addon .. "_Auras") == core then
                    state.auras = Registered("auras")
                    state.defensives = state.auras["aura.defensives"]
                end
                if enabled.windows and Version(self.addon .. "_Windows") == core then
                    state.tracker = Registered("windows").tracker
                end
                if enabled.spellalerts and Version(self.addon .. "_SpellAlerts") == core then
                    local cards = Registered("spellalerts")
                    if cards["spellalerts.auras"] and not cards["spellalerts.icons"] then
                        state.alerts = "spellalerts.auras"
                    elseif cards["spellalerts.icons"] and not cards["spellalerts.auras"] then
                        state.alerts = "spellalerts.icons"
                    end
                end
            end
            if enabled.chat and Version(self.addon .. "_Chat") == core then
                state.chat = Registered("chat")["chat.general"]
                state.stockChat = not choice.trying and choice.changed == false
            end
            if live and enabled.whispers and Version(self.addon .. "_Whispers") == core then
                state.whispers = Registered("whispers")["whispers.window"]
            end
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
                elseif ok and key == "bar.pet" and reviewed then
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
    -- With the Forever cards in use, DPP can still hold raid warnings
    -- and loot. Let the live span solve inspect those core holders even
    -- without any profile rows. Never offer an empty import.
    if #state.rows > 0 or (live and not restoring and direction == "fit" and reviewed) then
        return state
    end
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
local function Read(api, withChat)
    local codec = C_EncodingUtil
    local text = api:ExportProfile({modules = withChat and {chat=true} or {}, positions = true, size = false})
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

local MoverDatabase
-- Core/Transfer.lua exports profile.layout and profile.layouts. During
-- play only the active bucket is needed. Read it directly from the same
-- verified AceDB instance as Move Frames, without materialising defaults
-- or encoding, compressing and decoding every other layout on each solve.
-- Reviews and imports still require a fresh provider export.
local function Positions(api, state)
    if state.live and LibStub and LibStub.GetLibrary then
        local ace = LibStub:GetLibrary("AceDB-3.0", true)
        if ace then
            local db, profile = MoverDatabase(ace, state.profile)
            if db then
                local layout = rawget(profile, "layout")
                local layouts = rawget(profile, "layouts")
                if (layout == nil or type(layout) == "table") and (layouts == nil or type(layouts) == "table") then
                    return {layout = layout or {}, layouts = layouts}
                end
            end
        end
    end
    return Read(api)
end

-- Core/Units.lua gives these roots global names even when no unit is
-- present. Layout/Presets/Base.lua resolves hangFrom to a zone offset,
-- so moving Target alone can leave Target of Target on the other display.
-- Accept only a resolved rectangle that agrees with a single anchor on
-- the stock Screen or CenterColumn. Measuring never shows or moves a frame.
local function ZoneBounds(frame, rect, epsilon, allowBand, clamp)
    local b = HUD.Bounds(frame, false)
    if not b or frame:GetNumPoints() ~= 1 then return end
    local point, zone, relative, x, y = frame:GetPoint()
    if Parent(zone) ~= UIParent or zone:GetName() or not HUD.PublicNumber(x) or not HUD.PublicNumber(y)
        or type(point) ~= "string" or type(relative) ~= "string" then return end
    local z = HUD.Bounds(zone, true)
    -- Some presets anchor a bar or the XP strip to the short action band.
    -- Its bottom center coincides with the Screen zone's bottom center.
    local band = allowBand and relative == "BOTTOM" and z and z.height < rect.screenHeight
    if not z or math.abs(z.bottom) > epsilon or (not band and math.abs(z.height - rect.screenHeight) > epsilon)
        or z.width > rect.screenWidth + epsilon
        or math.abs(z.left + z.width / 2 - rect.screenWidth / 2) > epsilon then return end
    local rx, ry = HUD.PointOrigin(relative, z.left, z.bottom, z.left + z.width, z.bottom + z.height)
    local fx, fy = HUD.PointOrigin(point, b.left, b.bottom, b.left + b.width, b.bottom + b.height)
    local scale = HUD.Scale(frame) / HUD.Scale(UIParent)
    if clamp and point == "TOPRIGHT" and relative == point then
        if math.abs(fx - math.min(rect.screenWidth - clamp.right*scale, rx+x*scale)) > epsilon
            or math.abs(fy - math.min(rect.screenHeight - clamp.top*scale, ry+y*scale)) > epsilon then return end
        b.left, b.bottom = rx+x*scale-b.width, ry+y*scale-b.height
        return b, not frame:IsVisible()
    end
    if clamp and point == "BOTTOMLEFT" and relative == point then
        -- Clamp insets affect the rendered rectangle, not GetPoint().
        if math.abs(fx - math.max(-clamp[1], rx + x*scale)) > epsilon
            or math.abs(fy - math.max(-clamp[2], ry + y*scale)) > epsilon then return end
        b.left, b.bottom = rx + x*scale, ry + y*scale
        return b, not frame:IsVisible()
    end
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
                    row.verifiedHidden = true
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
        local ok, b, hidden = pcall(ZoneBounds, frame, rect, state.copyTolerance or .01)
        if ok and b then
            local point = frame:GetPoint()
            state.rows[#state.rows+1] = {frame = frame, current = b, verifiedHidden = hidden,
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
    -- While switching profiles 0.8.5 can attach its menu to the band,
    -- doubling its live width before reapplying a saved 512-unit offset.
    -- Match the saved size only for recognition. Translate uses the live
    -- width so the complete band fits, including the attached controls.
    if state.restoring and main.x >= r.right and math.abs(mw - 1024) < 1
        and Centered(main.x, 512, info.x) then mw = 512 end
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

-- General chat is a profile setting. The active layout can change without
-- changing the size imported with it. Earlier copies only kept this proof
-- on the fitted rows. Never infer ownership from the dimensions alone.
local function ImportedChatSize(prior)
    if not prior then return end
    if prior.chatSize then return prior.chatSize end
    for template, entries in pairs(prior) do
        if templates[template] and type(entries) == "table" then
            for _, entry in pairs(entries) do
                local rect = type(entry) == "table" and entry.rect
                if type(rect) == "table" and rect.chatSize then return rect.chatSize end
            end
        end
    end
end

local function Reference(state, saved, r)
    local history = History()
    local prior = history and history[state.profile]
    local known = prior and prior[state.template]
    if state.chat then state.chatSize = ImportedChatSize(prior) end
    -- A Fit copy always reports changed. Carry the stock solve through
    -- profile activation, reload and restore only while the supplied
    -- positions still match Offhand's own import record.
    if state.stockCentered ~= nil and state.template == "centered" and next(saved) and known then
        state.stockCentered = true
        for key, p in pairs(saved) do
            local entry = known[key]
            if not entry or not entry.rect or not entry.rect.stockCentered or not HUD.Same(entry.position, p) then
                state.stockCentered = false
                break
            end
        end
    end
    local rows = {}
    for _, row in ipairs(state.rows) do rows[row.map.key] = row end
    -- Earlier copies only recorded the rows changed by their last Fit.
    -- On restore the band can be entirely outside the single window even
    -- though the recorded minimap and grid still match. Require the same
    -- corroborating geometry as a legacy import for these missing entries.
    local legacy = (not prior or state.restoring) and LegacyDisplay(state, saved, r, rows)
    return function(key, point)
        local p = saved[key]
        if not ScreenPoint(p, point) then return end
        local entry = known and known[key]
        if entry then
            if HUD.Same(entry.position, p) then return entry.rect end
            return
        end
        if prior and (not known or p.x < r.right) then return end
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

-- UnitFrames/Castbar.lua puts three separate StatusBars in an unnamed
-- full-screen layer. The player's bar is wider, the two small ones
-- correspond to target and focus. Match the layer
-- structure as well as the zone geometry, never a lone status bar.
local function Covers(frame, parent)
    if frame:IsForbidden() or frame:GetName() or frame:GetNumPoints() ~= 2 then return end
    for i, point in ipairs({"TOPLEFT", "BOTTOMRIGHT"}) do
        local p, owner, rel, x, y = frame:GetPoint(i)
        if p ~= point or owner ~= parent or rel ~= p or x ~= 0 or y ~= 0 then return end
    end
    return true
end

-- GroupFrames/Grid.lua publishes group.raid.used over the occupied
-- rows. The player cast bar follows that anchor automatically. Verify
-- it as part of the layer without applying the grid's offset twice.
local function GridCast(state, bar)
    if state.template ~= "role_healer" and state.template ~= "centered" then return end
    local p, mark, rel, x = bar:GetPoint()
    -- Layout:onGrid snaps even a zero offset to the nearest pixel.
    if p ~= "BOTTOM" or rel ~= "TOP" or not HUD.PublicNumber(x)
        or math.abs(x * HUD.Scale(bar) / HUD.Scale(UIParent)) > (state.copyTolerance or .01)
        or not mark or mark:IsForbidden()
        or mark:GetName() or mark:GetNumPoints() ~= 2 then return end
    local grid = Parent(mark)
    for _, row in ipairs(state.rows) do
        if row.map.key == "group.raid" and row.frame == grid and row.map.groupPoint == "BOTTOM" then
            for i, corner in ipairs({"BOTTOMLEFT","BOTTOMRIGHT"}) do
                local point, owner, relative, dx, dy = mark:GetPoint(i)
                if point ~= corner or owner ~= grid or relative ~= point or dx ~= 0 or dy ~= 0 then return end
            end
            return true
        end
    end
end

-- DPP 0.8.5 can fall back to the top-left Focus block independently
-- of Target. Keep the unit, its target and the cast bar on that edge.
local focusFallback = {compact=true, bottom=true, role_tank=true}

local function CastRows(state, r, layer)
    if not Covers(layer, UIParent) or layer:IsProtected() or layer:GetFrameLevel() ~= UIParent:GetFrameLevel() then return end
    local small, player = {}
    for _, bar in ipairs({layer:GetChildren()}) do
        if not bar:IsForbidden() and bar:GetObjectType() == "StatusBar" and bar:GetNumPoints() == 1 then
            if bar:GetName() or bar:IsProtected() then return end
            local bounds, hidden = ZoneBounds(bar, r, state.copyTolerance or .01, true)
            local follows = not bounds and GridCast(state, bar)
            if follows then bounds = HUD.Bounds(bar, false) end
            if bounds then
                local layers = {}
                for _, child in ipairs({bar:GetChildren()}) do
                    if Covers(child, bar) then layers[child:GetFrameLevel() - bar:GetFrameLevel()] = true end
                end
                if not (layers[1] and layers[2] and layers[3]) then return end
                local row = {frame=bar, current=bounds, verifiedHidden=hidden}
                local point, _, relative = bar:GetPoint()
                if follows and not player then player = {current=bounds, follows=true}
                elseif point == "BOTTOM" and relative == "BOTTOM" and not player then player = row
                elseif point == "TOPLEFT" and (relative == "BOTTOMLEFT"
                    or ((state.topLeft or focusFallback[state.template]) and relative == point)) then
                    row.topLeft = relative == point
                    small[#small+1] = row
                end
            end
        end
    end
    if not player or #small ~= 2 then return end
    local a,b = small[1].current, small[2].current
    if math.abs(a.width-b.width) > .01 or math.abs(a.height-b.height) > .01
        or a.width >= player.current.width then return end
    -- Compact and Focused can put Focus alongside Target. In Classic's top-left
    -- arrangement Focus is below Target, the opposite of Around.
    local swap
    if small[1].topLeft ~= small[2].topLeft then
        if not focusFallback[state.template] then return end
        swap = small[1].topLeft
    elseif math.abs(a.bottom-b.bottom) <= a.height then
        if (state.template ~= "compact" and state.template ~= "focused")
            or math.abs(a.left-b.left) <= a.width then return end
        swap = a.left > b.left
    elseif state.topLeft then swap = a.bottom < b.bottom
    else swap = a.bottom > b.bottom end
    if swap then small[1],small[2] = small[2],small[1] end
    return {["cast.player"]=not player.follows and player or nil,
        ["cast.target"]=small[1], ["cast.focus"]=small[2]}
end

-- DPP 0.8.5 Window.lua, InfoBar and Tooltips use unnamed holders.
-- Inspect only at a solve. Require a unique match, never a name guess
-- or a write to GameTooltip (which also serves cursor and owner anchors).
local function HolderCandidates(state)
    -- Share one enumeration between anonymous HUD and loot discovery.
    -- Keep it local to this solve. Reparenting and newly registered
    -- modules can change the candidates without changing their count.
    if state.candidates then return state.candidates end
    local candidates = {}
    if state.live then state.candidates = candidates end
    local ok, children = pcall(function() return {UIParent:GetChildren()} end)
    if ok then
        local function Collect(f)
            if not f:IsForbidden() and not f:GetName() then candidates[#candidates+1] = f end
        end
        for _, f in ipairs(children) do pcall(Collect, f) end
    end
    return candidates
end

-- Forever's CustomAuraContainerTemplate can have secret geometry. Only
-- inspect the public interface and parent, never any aura slots.
local function CustomContainer(container, holder)
    return not container:IsForbidden() and container:GetObjectType() == "Frame"
        and not container:GetName() and container:GetParent() == holder
        and type(container.SetUnit) == "function"
        and type(container.SetFlowLayoutMaximumLineSize) == "function"
        and type(container.AddAuraGroup) == "function"
        and type(container.AddAuraSlot) == "function"
        and type(container.SetAuraSlotEnabled) == "function"
end

-- SpellAlerts 0.8.5 keeps the AuraContainer inside a full-size holder.
-- Preview.lua adds a second layer on first use and only hides it later.
-- Identify the active card without reading aura buttons or preview art.
local function SpellAlertRoot(f, key, saved, point, relative)
    if not key or saved[key] or relative ~= "CENTER" then return end
    local icons = key == "spellalerts.icons"
    if point ~= (icons and "TOP" or "CENTER")
        or math.abs(f:GetWidth() - (icons and 156 or 672)) > .01
        or math.abs(f:GetHeight() - (icons and 64 or 424)) > .01 then return end
    local count = f:GetNumChildren()
    if count ~= 1 and count ~= 2 then return end
    local holder, preview = f:GetChildren()
    if not Covers(holder, f) then return end
    if count == 2 then
        if not Covers(preview, f) then return end
        local level = f:GetFrameLevel() + 10
        if holder:GetFrameLevel() == level then holder, preview = preview, holder end
        if preview:GetFrameLevel() ~= level or holder:GetFrameLevel() == level then return end
    end
    if holder:GetNumChildren() ~= 1 then return end
    local container = holder:GetChildren()
    if container:IsForbidden() then return end
    -- Forever exposes CustomAuraContainerTemplate as a Frame with secret
    -- geometry, including its point count. Check its public interface and
    -- parent without calling aura methods or querying any child geometry.
    local kind = container:GetObjectType()
    if kind == "Frame" then
        return CustomContainer(container, holder)
    end
    if kind ~= "AuraContainer" or container:GetNumPoints() ~= 1 then return end
    local p, owner, rel, x, y = container:GetPoint()
    return p == point and owner == holder and rel == p and x == 0
        and math.abs(y - (icons and -7.2 or 0)) < .01
end

local function Holders(state, r)
    if not UIParent.GetChildren or InCombatLockdown() then return {} end
    local found, duplicate = {}, {}
    local function Inspect(f)
        if f:GetNumPoints() ~= 1 then
            local units = state.unitLabels
            if state.live and (r.isSpanned or state.centeredSlots) and units["cast.player"]
                and units["cast.target"] and units["cast.focus"] then
                local casts = CastRows(state, r, f)
                if casts and found.casts then duplicate.casts = true end
                if casts then found.casts = casts end
            end
            return
        end
        local strata = f:GetFrameStrata()
        local strip = strata == "BACKGROUND" and state.live and state.infoTop
        local point, zone, relative = f:GetPoint()
        local alerts = r.isSpanned and SpellAlertRoot(f, state.alerts, state.saved, point, relative)
        -- Secure feed buttons propagate protection to the plain InfoBar
        -- root. Only adjust its zone offset when the client permits it.
        if f:IsProtected() and (not (strip or alerts) or not f.CanChangeProtectedState
            or f:CanChangeProtectedState() ~= true) then return end
        if not strip and not alerts and (strata ~= "MEDIUM" or f:IsMouseEnabled()) then return end
        -- Whispers/Module.lua anchors the pending bar to this window.
        -- Require the exact stock kit and a unique blank Screen root.
        local whisper = r.isSpanned and state.whispers and not state.saved["whispers.window"]
            and point == "LEFT" and relative == "LEFT" and f:GetNumChildren() == 0
            and math.abs(f:GetWidth() - 340) < .01 and math.abs(f:GetHeight() - 200) < .01
        local loose = state.live and state.loose and point == "BOTTOM" and not strip
        if not alerts and (point ~= (strip and "TOP" or loose and "BOTTOM" or whisper and "LEFT" or "BOTTOMRIGHT")
            or (relative ~= point and relative ~= "BOTTOMLEFT")) then return end
        local b, hidden = ZoneBounds(f, r, state.copyTolerance or .01, loose)
        if not b then return end
        local key
        if alerts then
            key = "alerts"
        elseif strip then
            -- InfoBar/Module.lua builds a plate covering the strip, with a
            -- single content frame. The vertical bar uses a different strata.
            if b.height > 36 or b.width < 100 or f:GetNumChildren() ~= 1
                or not f:GetScript("OnEnter") or not f:GetScript("OnLeave") then return end
            local plate = f:GetChildren()
            if plate:IsForbidden() or plate:GetName() or plate:GetNumChildren() ~= 1
                or plate:GetNumPoints() ~= 2 then return end
            local content = plate:GetChildren()
            if content:IsForbidden() or content:GetName() then return end
            for i = 1, 2 do
                if select(2, plate:GetPoint(i)) ~= f then return end
            end
            key = "strip"
        elseif whisper then
            local prior = Original(f)
            local _, _, _, x, y = f:GetPoint()
            if prior then x, y = prior.originalX, prior.originalY end
            if math.abs(x - 60) > 1 or math.abs(y - 40) > 1
                or math.abs(zone:GetWidth() - r.screenWidth) > 1 then return end
            key = "whispers"
        elseif loose then
            -- StatusBars/Bars.lua stacks two nine-unit mouse boxes on
            -- Compact's loose strip. The on-band version isn't a UIParent child.
            if f:GetNumChildren() ~= 2 or math.abs(f:GetWidth() - 1024) > .01
                or math.abs(f:GetHeight() - 18) > .01 or not f:GetScript("OnSizeChanged") then return end
            local lower, upper = f:GetChildren()
            for _, slot in ipairs({lower, upper}) do
                if slot:IsForbidden() or slot:GetName() or not slot:IsMouseEnabled()
                    or not slot:GetScript("OnEnter") or not slot:GetScript("OnLeave")
                    or slot:GetNumPoints() ~= 1 or math.abs(slot:GetHeight() - 9) > .01 then return end
                local p, parent, rp = slot:GetPoint()
                if p ~= "BOTTOMLEFT" or rp ~= p or parent ~= (slot == lower and f or lower) then return end
            end
            key = "loose"
        elseif state.tooltip and f:GetNumChildren() == 0 and math.abs(f:GetWidth() - 250) < .01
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
        found[key] = {frame = f, current = b, verifiedHidden = hidden}
    end
    for _, f in ipairs(HolderCandidates(state)) do pcall(Inspect, f) end
    for key in pairs(duplicate) do found[key] = nil end
    return found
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

-- Base.lua places the boss column and the side bars on different edges
-- of an ultrawide screen. With just the game display those edges coincide:
-- the column starts below the minimap and both bars line up beneath it.
local function BossColumn(state, r, undo)
    local label = state.unitLabels["unit.boss"]
    if not label or state.saved["unit.boss"] then return end
    local boss = Parent(_G.DefaultUIPlusPlusUnitBoss1)
    if not boss or Parent(boss) ~= UIParent or boss:GetName()
        or Parent(_G.DefaultUIPlusPlusUnitBoss5) ~= boss then return end
    local ok, bounds, hidden = pcall(ZoneBounds, boss, r, state.copyTolerance or .01)
    if not ok or not bounds then return end
    local point, _, relative = boss:GetPoint()
    -- Base.lua tries other columns and then the right edge on shorter
    -- canvases. Keep these exact zone anchors when they are available.
    if point ~= "TOPRIGHT" and (point ~= relative
        or (point ~= "TOPLEFT" and point ~= "RIGHT" and point ~= "BOTTOMRIGHT")) then return end
    local map, first, second
    for _, row in ipairs(state.rows) do
        if row.map.key == "minimap" then map = row.fit or row.current end
        if row.map.key == "bar.right1" then first = row end
        if row.map.key == "bar.right2" then second = row end
    end
    local row = {map={key="unit.boss", groupPoint=point}, frame=boss, current=bounds, verifiedHidden=hidden}
    undo(row)
    local at
    if state.stockCentered and map and point == "TOPRIGHT" then
        at = {left=r.right - 8 - bounds.width, bottom=map.bottom - 8 - bounds.height}
    else
        -- The Classic full band reserves space for both side bars.
        -- Preserve the boss column's own edge inset on every template.
        local zone = Column(boss, r, state.copyTolerance or .01)
        local x, y = HUD.PointOrigin(point, 0, 0, 1, 1)
        at = Translate(row, r, zone, nil, point, x, y)
        at.left = math.max(r.left, math.min(at.left, r.right-bounds.width))
        if map and at.left + bounds.width > map.left then
            at.bottom = math.min(at.bottom, map.bottom - 8 - bounds.height)
        end
    end
    at.bottom = math.max(r.bottom, math.min(at.bottom, r.top-bounds.height))
    if state.live then
        row.fit = at
        state.rows[#state.rows+1] = row
    end
    if first and first.fit and first.current.width < first.current.height
        and first.fit.left + first.current.width > at.left and first.fit.left < at.left + bounds.width then
        local bottom = at.bottom - 8 - first.current.height
        -- On a short Mainhand the boss column, both vertical bars and
        -- the corner stack cannot share an edge. Keep the stock buttons
        -- above the bags and move the boss column just inside both bars.
        -- A verified imported Centered profile has fitted side bars too,
        -- even if the rest of its layout has since been customized.
        local bags = state.template == "centered" and state.corner and state.corner["bar.bags"]
        if bags and bags.fit and first.fit.left + first.current.width > bags.fit.left then
            local floor = bags.fit.bottom + bags.current.height + 8
            local inner = second and second.fit or first.fit
            local left = inner.left - 8 - bounds.width
            if bottom < floor and left >= r.left and floor + first.current.height <= r.top then
                at.left = left
                first.fit.bottom = floor
                if second and second.fit then second.fit.bottom = floor end
                return
            end
        end
        if bottom >= r.bottom and first.fit.bottom > bottom then
            first.fit.bottom = bottom
            if second and second.fit and math.abs(first.current.height - second.current.height) < 1 then
                second.fit.bottom = bottom
            end
        end
    end
end

-- Base.lua selects a different arrangement for a full-width CenterColumn
-- on 32:9. The stock Classic+ band, its upper row and the Around Character
-- family identify the single-screen solve. All measurements are UIParent
-- units, independent of the render scale (Forever 71542, DPP 0.8.5).
local function CenteredStack(state, r, band, upper)
    local function Kit(row, w, h)
        local b = row and row.current
        return b and math.abs(b.width - w) < 1 and math.abs(b.height - h) < 1
    end
    if not Kit(band, 512, 53) or not Kit(upper, 498, 36) or r.width < 1800 or r.height < 900 then return end
    local player
    for _, row in ipairs(state.rows) do
        if row.map.key == "unit.player" then player = row end
    end
    if not Kit(player, 203, 70) or not player.fit then return end
    local mid = r.left + r.width / 2
    -- Base's automatic fit can spread the unit frames independently,
    -- move focus to the opposite side, and put the grid over the bars.
    -- The stock marker and kit sizes identify this layout. Coordinates
    -- are outputs of that solve and cannot identify it.
    local function slot(x,y) return {left=mid+x, bottom=r.bottom+y} end
    -- The pet and totem dependents follow their own parent in play.
    -- Move Frames also needs those offsets for the independent handles.
    local slots = {
        ["bar.main"]=slot(-256,0), ["bar.bottomleft"]=slot(-248,73),
        ["bar.pet"]=slot(-226,147), ["bar.exit"]=slot(-392,38), ["bar.totem"]=slot(-390,4),
        ["cast.player"]=slot(-137.2,228), ["cast.pet"]=slot(-65,275.44),
        ["cast.target"]=slot(324.2,171.8), ["cast.focus"]=slot(324.2,362),
        ["unit.player"]=slot(-503,250), ["unit.target"]=slot(300,250), ["unit.focus"]=slot(300,440.3),
        ["unit.pet"]=slot(-433,207.5), ["unit.targettarget"]=slot(393.3,200.5),
        ["unit.focustarget"]=slot(393.3,390.8),
        ["unit.totems"]=slot(-469.8,210.6),
    }
    state.centeredSlots = slots
    for i = #state.rows, 1, -1 do
        local row = state.rows[i]
        local key, b = row.map.key, row.current
        if key == "bar.stance" or key == "bar.pet" then
            -- Storing either as a move makes Layout:MovedRects feed the
            -- projected bar back into the next solve and freezes the
            -- ultrawide pet grid. Leave those two to the live projection.
            if not state.live and not state.saved[key] then
                table.remove(state.rows, i)
            elseif b and (row.fit or (state.restoring and not state.saved[key])) then
                -- Restoring skips unsaved rows in the generic pass.
                -- These two are intentionally unsaved even in a Fit.
                row.useStock = not state.live
                row.fit = key == "bar.stance" and slot(-b.width / 2,117) or slots[key]
            end
        elseif row.fit and slots[key] then
            row.fit = slots[key]
        elseif row.fit and key == "group.raid"
            and b.width < r.width - 230 and b.height < r.height - 8 then
            -- Grid.lua:shaped applies the compressed 32:9 cell envelope
            -- to stored TOPLEFT anchors as well. Use its free top edge
            -- on import so DPP retains the card's full size and growth.
            if not state.live then row.map.groupPoint = "TOP" end
            row.fit = {left=r.left + 230, bottom=r.top - 8 - b.height}
        end
    end
end

-- DPP 0.8.2 places generated anchors on the entire UIParent. Move a
-- preset's stack together even when some members already fit on Mainhand.
-- Explicit Move Frames positions keep the shared containment-only policy.
-- A Mainhand-aware solver reports the game display via Screen already.
function transfer:PlanFit(context, cooldownsOnly)
    local r, state = context.rect, context.state
    if not r.isSpanned and not state.restoring then return end
    -- Stock 0.8.5 solves the role templates through the same zones as
    -- Bottom and Centered. Keep earlier role versions containment-only.
    if state.template:match("^role_") and not ReviewedLayout(Version(self.addon)) then return end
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
    local data = Positions(api, state)
    if not data or api:ProfileName() ~= state.profile then return "DPP_HUD_MANUAL" end
    local saved = state.template == "classic" and data.layout or rawget(data.layouts or {}, state.template)
    if saved ~= nil and type(saved) ~= "table" then return "DPP_HUD_MANUAL" end
    saved = saved or {}
    -- With a tall workspace DPP sees a conventional aspect ratio but
    -- solves the cooldowns against the full canvas. Allow the same kit
    -- checks and verified import history as for a double-wide display.
    if r.isSpanned and state.centeredPreset ~= nil and r.screenHeight > r.height then
        state.stockCentered = state.centeredPreset
    end
    if state.stockCentered and next(saved) then state.stockCentered = false end
    if state.restoring and state.stockCentered and not next(saved) then return end
    state.saved = saved
    local placement = state.units and api:Values("unitframes").placement or nil
    state.topLeft = placement == "topleft" or (placement == nil and state.template == "classic")
    -- Centered has a different stack when the stock kit is present.
    -- Read the kit before projecting its cooldowns, even on a resize.
    if cooldownsOnly and state.template ~= "centered" then return end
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
                state.rows[#state.rows + 1] = {map = pet, frame = frame, current = bounds, verifiedHidden = true}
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
    if ReviewedLayout(Version(self.addon)) then
        state.display = {left = r.left, bottom = r.bottom, width = r.width, height = r.height}
        reference = Reference(state, saved, r)
        if state.stockCentered then state.display.stockCentered = true end
    end
    if state.exit and r.isSpanned and not saved["bar.exit"] then
        local header = Parent(_G.DefaultUIPlusPlusBarExitButton1)
        if Parent(header) == UIParent then
            local ok, b, hidden = pcall(ZoneBounds, header, r, state.copyTolerance or .01, true)
            if ok and b then
                local exit = {map={key="bar.exit",groupPoint="BOTTOM"},frame=header,current=b,verifiedHidden=hidden}
                UndoProjection(exit)
                state.rows[#state.rows+1] = exit
            end
        end
    end
    local topLeft = state.topLeft
    local band, upper, small = nil, nil, {}
    for _, row in ipairs(state.rows) do
        local map, b = row.map, row.current
        local key = map.key
        if key == "bar.main" then band = row end
        if key == "bar.bottomleft" then upper = row end
        local point = map.groupPoint or "BOTTOMLEFT"
        local source = reference and reference(key, point)
        if b and (source or (not state.restoring and not saved[key])) then
            local x, y
            if map.system == "UnitFrame" then
                -- Focused tracks character feet. Classic uses the top left.
                -- Other rows reserve a fixed stack below the unit family.
                local fallback = focusFallback[state.template] and (key == "unit.focus" or key == "unit.focustarget")
                    and row.frame:GetNumPoints() == 1 and select(3,row.frame:GetPoint()) == "TOPLEFT"
                if topLeft or fallback then x, y = 0, 1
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
                -- On a double-width Screen the stock BesideChat candidate
                -- fits in the workspace. On a single landscape it would
                -- cover the player. Match the upper-left alternative from
                -- Base.lua instead. The in-raid BOTTOM grid stays centred.
                if (state.stockCentered or (state.stockRole and not next(saved))) and key == "group.raid" and not saved[key]
                    and point == "BOTTOMLEFT" and math.abs(b.bottom - 184) < 1
                    and screen.aspect == "32:9" and r.width > 230 + b.width and r.height > 8 + b.height then
                    map.groupPoint = "TOPLEFT"
                    row.fit = {left = r.left + 230, bottom = r.top - 8 - b.height}
                end
                if key == "bar.main" and row.groupCurrent then
                    if state.stockCentered then
                        -- The gryphons extend below the visible band by
                        -- design. Raising the band changes the bar stack.
                        row.groupCurrent.bottom = b.bottom
                    else
                        row.fit.bottom = r.bottom + b.bottom - row.groupCurrent.bottom
                    end
                end
            end
        end
    end
    if state.stockCentered then
        CenteredStack(state, r, band, upper)
    end
    if cooldownsOnly then return end
    if state.chat and r.isSpanned and (state.stockCentered or state.stockChat) then state.chatRect = r end
    if r.isSpanned and (state.live or state.stockCentered) then BossColumn(state, r, UndoProjection) end
    -- The Damage grid can meet both Pet and Target of Target. Reserve
    -- their slots even when hidden and leave the action rows clear.
    if state.template == "role_damage" then
        local grid
        for _, row in ipairs(state.rows) do
            if row.map.key == "group.raid" then grid = row end
        end
        if grid and grid.fit then
            local g, bottom, floor = grid.fit, grid.fit.bottom, r.bottom
            for _, row in ipairs(state.rows) do
                local b, at = row.current, row.fit or row.current
                if b and row ~= grid and at.left < g.left + grid.current.width and at.left + b.width > g.left then
                    if (row.map.key == "unit.targettarget" or row.map.key == "unit.pet")
                        and at.bottom > g.bottom then
                        bottom = math.min(bottom, at.bottom - grid.current.height - 4)
                    elseif at.bottom < g.bottom then
                        floor = math.max(floor, at.bottom + b.height + 4)
                    end
                end
            end
            if bottom >= floor then g.bottom = bottom end
        end
    end
    local corner = state.corner
    local stock = corner and corner["bar.micro"] and corner["bar.bags"]
        and not saved["bar.micro"] and not saved["bar.bags"]
    local classic = stock and state.template == "classic"
    local inBand
    if classic then
        -- Classic's full band carries the menu and bags in its right
        -- half. Keep their offsets from opposite ends of the same Band.
        -- Older and mixed kits without that pair use the corner stack.
        local menu, bags = corner["bar.micro"], corner["bar.bags"]
        local p, z, rel = menu.frame:GetPoint()
        local q, owner, relative = bags.frame:GetPoint()
        if band and band.fit and math.abs(band.current.width-1024) < 1
            and p == "BOTTOMLEFT" and rel == p and q == "BOTTOMRIGHT" and relative == q and z == owner then
            -- The Band can already follow bar.main by the next pass.
            -- Use the original local offsets rather than adding that
            -- shift again to an inherited on-screen position.
            for key, row in pairs(corner) do
                local _, _, _, x, y = row.frame:GetPoint()
                local prior = Original(row.frame)
                if prior then x, y = prior.originalX, prior.originalY end
                if HUD.PublicNumber(x) and HUD.PublicNumber(y) then
                    local scale = HUD.Scale(row.frame) / HUD.Scale(UIParent)
                    local inset = key == "bar.micro" and 0 or band.current.width - row.current.width
                    row.fit = {left=band.fit.left+inset+x*scale, bottom=band.fit.bottom+y*scale}
                    row.inBand = true
                end
            end
            inBand = true
        else
            menu.fit = {left = r.right - menu.current.width - 4, bottom = r.bottom + 2}
            bags.fit = {left = r.right - bags.current.width - 4, bottom = menu.fit.bottom + menu.current.height + 4}
        end
    end
    local meter, tooltip, strip, loose
    if (stock and (state.meter or (state.live and state.tooltip)))
        or (state.live and (state.infoTop or state.loose or state.whispers or state.alerts
            or state.unitLabels["cast.player"])) then
        local found = Holders(state, r)
        meter, tooltip, strip, loose = found.meter, found.tooltip, found.strip, found.loose
        if meter then UndoProjection(meter) end
        if tooltip then UndoProjection(tooltip) end
        if strip then UndoProjection(strip) end
        if loose then UndoProjection(loose) end
        local whispers = found.whispers
        if whispers then
            UndoProjection(whispers)
            whispers.map = {key="whispers.window", groupPoint="LEFT"}
            whispers.fit = Translate(whispers, r, nil, nil, "LEFT", 0, .5)
            state.rows[#state.rows + 1] = whispers
        end
        local alerts = found.alerts
        if alerts then
            UndoProjection(alerts)
            alerts.map = {key=state.alerts}
            alerts.fit = Translate(alerts, r, nil, nil, "CENTER", .5, .5)
            state.rows[#state.rows+1] = alerts
        end
        for key, row in pairs(found.casts or {}) do
            if not saved[key] then
                UndoProjection(row)
                row.map = {key=key}
                local edge = row.topLeft or (topLeft and key ~= "cast.player")
                local zone = edge and Column(row.frame, r, state.copyTolerance or .01)
                row.fit = state.centeredSlots and state.centeredSlots[key]
                    or Translate(row, r, zone, nil, "BOTTOM", edge and 0 or .5,
                        edge and 1 or (state.template == "focused" and .4 or 0))
                state.rows[#state.rows+1] = row
            end
        end
    end
    if strip and (not saved["info.top"] or (reference and reference("info.top", "TOP"))) then
        strip.map = {key = "info.top"}
        strip.fit = {left = r.left + (r.width - strip.current.width) / 2, bottom = r.top - strip.current.height}
        state.rows[#state.rows + 1] = strip
    end
    local oldLoose = reference and reference("status.loose", "BOTTOM") and saved["status.loose"]
    if loose and (oldLoose or (not state.restoring and not saved["status.loose"])) then
        loose.map = {key = "status.loose"}
        loose.fit = {left = r.left + (r.width - loose.current.width) / 2, bottom = r.bottom + 4}
        state.rows[#state.rows + 1] = loose
    end
    -- Reserve only the part of the right edge occupied at this height.
    local function RightEdge(bottom, top)
        local right = r.right - 4
        for _, row in ipairs(state.rows) do
            if row.map.key == "bar.right1" or row.map.key == "bar.right2" then
                local at = row.fit or row.current
                if at and at.left > r.right - r.width / 4 and at.bottom < top
                    and at.bottom + row.current.height > bottom then
                    right = math.min(right, at.left - (state.stockCentered and 3 or 6))
                end
            end
        end
        return right
    end
    local mirror = state.template == "bottom" or state.template == "role_tank" or state.template == "role_healer"
    local dedicated = state.template == "compact" or state.template == "focused"
    local cornerTop = r.bottom
    if stock then
        for _, row in pairs(corner) do
            local bottom = row.fit and row.fit.bottom or r.bottom + row.current.bottom
            cornerTop = math.max(cornerTop, bottom + row.current.height)
        end
    end
    local foot = stock and mirror and cornerTop - r.bottom + 1 or 4
    if state.restoring then
        -- DPP's stock corner follows the new window, but a verified Fit
        -- meter still has the old span's coordinates. Recheck its stack
        -- against the current menu height and translated right bars.
        local source = meter and reference and reference("meter.window", "BOTTOMRIGHT")
        if source then
            meter.map = {key = "meter.window", groupPoint = "BOTTOMRIGHT"}
            local at = Translate(meter, r, source, saved["meter.window"], "BOTTOMRIGHT", 1, 0)
            if stock and mirror then
                at.bottom = r.bottom + foot
                at.left = math.min(at.left, RightEdge(at.bottom, at.bottom + meter.current.height) - meter.current.width)
            end
            meter.fit = at
            state.rows[#state.rows + 1] = meter
        end
    elseif stock and (not dedicated or (state.live and meter)) and type(state.meter) == "string"
        and (not saved["meter.window"] or (reference and reference("meter.window", "BOTTOMRIGHT"))) then
        local inset, edge = 0, nil
        for _, row in pairs(corner) do
            if classic then
                inset = inBand and 4 or math.max(inset, row.current.width + 4)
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
        if state.stockCentered then
            -- Presets/Base.lua reserves TOOLTIP.room (320 + 3) from
            -- the block's right edge, not just its visible bag width.
            local room = 4 + 323
            if room + width < (r.width - (band and band.current and band.current.width or 1024)) / 2 then
                inset = math.max(inset, room)
            end
        end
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
    -- TooltipCorner can return a stock point only three units from the
    -- bottom, or just above the bags when a fitted meter occupies that
    -- space. Resolve the real holder and its Move Frames outline together
    -- on both the restored window and the span. Never move a custom slot.
    if stock and state.live and tooltip and not saved.tooltip then
        local bottom = cornerTop + (state.stockCentered and 3 or 8)
        -- Leave the whole side-bar stack clear, including for tall tooltips.
        local right = RightEdge(bottom, r.top)
        if meter and not state.stockCentered then
            local at = meter.fit or meter.current
            if at.left < right and at.left + meter.current.width > right - tooltip.current.width then
                -- The 0.8.5 Tank holder can shrink to 135 while TooltipOffset
                -- still subtracts the empty rows of the 195-unit stack. Keep
                -- the same stack allowance when changing to a shorter meter.
                local height = mirror and math.max(195, meter.current.height) or meter.current.height
                bottom = math.max(bottom, at.bottom + height + 8)
            end
        end
        tooltip.map = {key = "tooltip"}
        tooltip.fit = {left = right - tooltip.current.width, bottom = bottom}
        state.rows[#state.rows + 1] = tooltip
    end
    if state.restoring then return end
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
    if not strip and type(state.infoTop) == "string" and (oldTop or not saved["info.top"])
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
    if type(state.loose) == "string" and (oldLoose or not saved["status.loose"]) then
        if not loose then
            local label = string.format(API.GetText("DPP_HUD_ESTIMATE"), state.loose)
            state.rows[#state.rows + 1] = {
                map = {key = "status.loose", displayLabel = label},
                current = {left = (oldLoose and oldLoose.x or r.screenWidth / 2) - 512,
                    bottom = oldLoose and oldLoose.y or 4, width = 1024, height = 18},
                fit = {left = r.left + r.width / 2 - 512, bottom = r.bottom + 4},
            }
        end
        -- Keep the entire small row above both strips, including a pet.
        local lift = 0
        for _, row in ipairs(small) do lift = math.max(lift, r.bottom + 30 - row.fit.bottom) end
        for _, row in ipairs(small) do row.fit.bottom = row.fit.bottom + lift end
    end
    -- Centered can have a manually raised second row. Leave a small
    -- clearance for the forms/pet row if it would intersect that bar.
    if state.template == "centered" and not state.stockCentered and upper and upper.current then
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

-- 0.8.5 Layout/Held.lua and Compat/Frames.lua. The named Blizzard frame
-- hangs from an anonymous DPP element at a matching zero-offset point.
-- Verify both links and the stock Screen placement before translating
-- only the element. The group finder normally hangs from the minimap,
-- so only its separate Screen fallback is eligible.
local held = {
    ["hud.talkinghead"] = {"TalkingHeadFrame", "BOTTOM", 0, 380},
    ["hud.extraabilities"] = {"ExtraAbilityContainer", "BOTTOM", 0, 190},
    ["hud.lossofcontrol"] = {"LossOfControlFrame", "CENTER", 0, 0},
    ["hud.lootframe"] = {"LootFrame", "TOPLEFT", 16, -116},
    ["hud.encounterbar"] = {"EncounterBar", "BOTTOM", 0, 340},
    ["hud.raidwarning"] = {"RaidWarningFrame", "TOP", 0, -182},
    ["hud.durability"] = {"DurabilityFrame", "TOPRIGHT", -20, 40, "RIGHT"},
    ["hud.timers"] = {"MirrorTimerContainer", "TOP", 0, -100},
    ["hud.groupfinder"] = {"QueueStatusButton", "CENTER", -186, -224, "TOPRIGHT"},
    ["hud.vehicleseat"] = {"VehicleSeatIndicator", "TOPRIGHT", -100, 40, "RIGHT"},
    ["hud.archaeology"] = {"ArcheologyDigsiteProgressBar", "BOTTOM", 0, 250},
}

local function Public(value)
    return (not issecretvalue or not issecretvalue(value)) and (not canaccessvalue or canaccessvalue(value))
end

local function PlainHolder(f)
    return Public(f) and f and not f:IsForbidden() and not f:IsProtected()
        and not f:GetName() and f:GetObjectType() == "Frame" and Parent(f) == UIParent and f:GetNumPoints() == 1
end

local function NativeHolder(frame, point)
    if not frame or frame:IsForbidden() or frame:IsProtected() or frame:GetNumPoints() ~= 1 then return end
    local p, holder, rel, x, y = frame:GetPoint(1)
    if Public(p) and Public(rel) and Public(holder) and p == point and rel == point
        and HUD.PublicNumber(x) and HUD.PublicNumber(y) and x == 0 and y == 0 then return holder end
end

local function ZoneRow(state, r, key, holder, point, dx, dy, relative)
    local p, zone, rel, x, y = holder:GetPoint(1)
    relative = relative or point
    if not Public(p) or not Public(rel) or not Public(zone) or p ~= point or rel ~= relative then return end
    local epsilon = state.copyTolerance or .01
    local prior = Original(holder)
    local b = ZoneBounds(holder, r, epsilon, nil, prior and (prior.clamp or prior.tracker))
    local z = b and HUD.Bounds(zone, true)
    if not z or math.abs(z.width - r.screenWidth) > epsilon then return end
    local scale = HUD.Scale(holder) / HUD.Scale(UIParent)
    if prior then
        b.left = b.left - (x - prior.originalX) * scale
        b.bottom = b.bottom - (y - prior.originalY) * scale
        x, y = prior.originalX, prior.originalY
    end
    -- LayoutMath.SnapOffsets rounds each edge to a physical pixel.
    if math.abs(x * scale - dx) > epsilon or math.abs(y * scale - dy) > epsilon then return end
    local left, bottom = HUD.PointOrigin(relative, r.left, r.bottom, r.right, r.top)
    local ax, ay = HUD.PointOrigin(point, 0, 0, b.width, b.height)
    return {map = {key = key}, frame = holder, current = b, verifiedHidden = true,
        fit = {left = left + dx - ax, bottom = bottom + dy - ay}}, zone
end

local function HeldRow(state, r, key, holder, ...)
    if not PlainHolder(holder) then return end
    local row, zone = ZoneRow(state, r, key, holder, ...)
    if row then row.held = true end
    return row, zone
end

-- Dispel/Module.lua registers either the secure header (rows) or its
-- one-column box (columns). Only project the stock Screen placement.
-- Healer's box follows group.raid, and a real drag belongs to DPP.
local function DispelRow(state, r)
    local header = _G.DefaultUIPlusPlusDispelPanel
    if not header or header:IsForbidden() or Parent(header) ~= UIParent or header:GetNumPoints() ~= 1
        or header:CanChangeProtectedState() ~= true then return end
    local key, holder = "dispel.panel", header
    if state.dispel["dispel.columns"] then
        local point, box, relative, x, y = header:GetPoint(1)
        if not Public(point) or not Public(relative) or point ~= relative
            or not HUD.PublicNumber(x) or not HUD.PublicNumber(y) or x ~= 0 or y ~= 0
            or not Public(box) or not box or box:IsForbidden() or box:GetName()
            or Parent(box) ~= UIParent or box:GetNumPoints() ~= 1
            or box:CanChangeProtectedState() ~= true then return end
        key, holder = "dispel.columns", box
    end
    if state.dispel[key] and not state.saved[key] then
        return ZoneRow(state, r, key, holder, "BOTTOMLEFT", 592, 142)
    end
end

-- Layout/LootRolls.lua. Only the first active slot is centred without
-- an offset. Between rolls require a unique match on the very same
-- Screen zone verified through RaidWarningFrame, including the kit size.
local function LootRow(state, r, screen)
    local x, y = 0, 300
    if state.template == "role_healer" then x, y = 462, 212
    elseif state.template == "centered" or state.template == "role_tank" or state.template == "role_damage" then
        y = 152
    end
    local active, first
    for i = 1, 4 do
        local roll = _G["GroupLootFrame" .. i]
        if roll and not roll:IsForbidden() and roll:IsVisible() then
            active = true
            local holder = NativeHolder(roll, "CENTER")
            if holder and first and holder ~= first then return end
            first = holder or first
        end
    end
    if active then
        if first then return HeldRow(state, r, "loot.rolls", first, "BOTTOM", x, y) end
        return
    end
    if not screen then return end
    local width, height = 277, 67
    local roll = _G.GroupLootFrame1
    if roll and not roll:IsForbidden() then
        local w, h = roll:GetSize()
        if HUD.PublicNumber(w) and HUD.PublicNumber(h) and w > 0 and h > 0 then width, height = w, h end
    end
    local function Match(f)
        if not PlainHolder(f) then return end
        local point, zone = f:GetPoint(1)
        if not Public(point) or not Public(zone) or point ~= "BOTTOM" or zone ~= screen then return end
        local w, h = f:GetSize()
        if HUD.PublicNumber(w) and HUD.PublicNumber(h)
            and math.abs(w - width) < .01 and math.abs(h - height) < .01 then
            return HeldRow(state, r, "loot.rolls", f, "BOTTOM", x, y)
        end
    end
    local found
    for _, f in ipairs(HolderCandidates(state)) do
        local ok, row = pcall(Match, f)
        if ok and row then
            if found then return end
            found = row
        end
    end
    return found
end

-- Chat/Frame.lua and Compat/Systems.lua attach the Blizzard window by
-- both opposite corners. An Offhand workspace assignment or another
-- chat provider breaks that link. Never reposition ChatFrame1 itself.
local function ChatHolder()
    local chat = _G.ChatFrame1
    if not chat or chat:IsForbidden() or chat:GetNumPoints() ~= 2 then return end
    local holder
    for i, corner in ipairs({"TOPLEFT", "BOTTOMRIGHT"}) do
        local point, owner, rel, x, y = chat:GetPoint(i)
        if not Public(point) or not Public(owner) or not Public(rel) or point ~= corner or rel ~= point
            or not HUD.PublicNumber(x) or not HUD.PublicNumber(y) or x ~= 0 or y ~= 0
            or (holder and holder ~= owner) then return end
        holder = owner
    end
    return holder
end

-- Read only the native attachment on one screen. A new profile, edited
-- position, foreign holder or changed scale still has to pass ChatRow on
-- the settled span before any clamp can be applied.
local singleChat
local function SingleChat()
    local f = ChatHolder()
    if not PlainHolder(f) or HUD.Scale(f) ~= HUD.Scale(UIParent) then return end
    local b = HUD.Bounds(f, true)
    if b then return {holder=f, width=b.width, height=b.height} end
end

local function ChatRow(state, r)
    local holder = ChatHolder()
    if not holder then return end
    local sv = _G.DefaultUIPlusPlusDB
    local profiles = type(sv) == "table" and rawget(sv, "profiles")
    local profile = type(profiles) == "table" and rawget(profiles, state.profile)
    if type(profile) ~= "table" then return end
    local modules = rawget(profile, "modules")
    local settings = type(modules) == "table" and rawget(modules, "chat")
    if settings then
        -- AceDB materializes both empty subtables on a new profile.
        local origin = rawget(settings, "chatFrom")
        local size = rawget(settings, "general")
        if (origin and origin ~= "pack") or rawget(settings, "chatSize") == "first"
            or next(rawget(settings, "adopted") or {})
            or (size and next(size) and not HUD.Same(size, state.chatSize)) then return end
    end
    local row = HeldRow(state, r, "chat.general", holder, "BOTTOMLEFT", 35, 35)
    if not row or HUD.Scale(holder) ~= HUD.Scale(UIParent) then return end
    -- Compat/Systems hooks SetPoint on this holder. A new point makes
    -- Layout:readCentral solve the entire HUD again and reset that point.
    -- Use the pack's already clamped frame and leave its anchor alone.
    if not holder.IsClampedToScreen or not holder:IsClampedToScreen() or not holder.SetClampedToScreen
        or not holder.GetClampRectInsets or not holder.SetClampRectInsets then return end
    row.chatClamp = true
    local _, physical = GetPhysicalScreenSize()
    if HUD.PublicNumber(physical) and physical > 0 and r.screenHeight > 0 then
        local pixels = physical / r.screenHeight
        row.chatSnap = math.floor(35 * pixels + .5) / pixels
    end
    -- Chat/Pure/General.lua derives only the low window's width from
    -- screen width. Keep its height and font exactly as DPP set them.
    local function Width(w) return math.min(800, math.max(413, math.floor(w * .1463 + .5))) end
    local original, target = Width(r.screenWidth), Width(r.width)
    local previous = projected[holder]
    if not state.chatSize and (math.abs(row.current.width - original) < .01
        or (previous and previous.width and math.abs(row.current.width - previous.width) < .01)) then
        row.width, row.originalWidth = target, original
    end
    return row
end

-- Layout/Cooldowns.lua groups Blizzard viewers in rows. The first
-- attached viewer and its seat have matching zero offsets to the
-- piece they hang from. Edit Mode can detach individual viewers.
local function CooldownPiece(viewer, point)
    local seat = NativeHolder(viewer, point)
    local holder = PlainHolder(seat) and NativeHolder(seat, point)
    if PlainHolder(holder) then return holder end
end

local function CooldownRow(state, r, key)
    local stack = key == "hud.cooldowns"
    local point = stack and "TOP" or "BOTTOM"
    local viewer = _G[stack and "BuffIconCooldownViewer" or "BuffBarCooldownViewer"]
    local holder = CooldownPiece(viewer, point)
    if stack and not holder and HasDeferredLayout(Version(transfer.addon)) then
        holder = CooldownPiece(_G.EssentialCooldownViewer, point) or CooldownPiece(_G.UtilityCooldownViewer, point)
    end
    if not holder then return end
    local p, _, rel, x, y = holder:GetPoint()
    if not Public(p) or not Public(rel) or p ~= point or rel ~= "BOTTOM" then return end
    local prior = Original(holder)
    if prior then x, y = prior.originalX, prior.originalY end
    if not HUD.PublicNumber(x) or not HUD.PublicNumber(y) then return end
    local scale = HUD.Scale(holder) / HUD.Scale(UIParent)
    local row = HeldRow(state, r, key, holder, point, x * scale, y * scale, rel)
    if row and state.centeredSlots then
        row.fit.left = r.left + (r.width - row.current.width) / 2 - (stack and 0 or 415)
        row.fit.bottom = r.bottom + (stack and 470 - row.current.height or 422)
    elseif row and not stack and state.template == "focused" then
        row.fit.bottom = row.fit.bottom + .4 * (r.height - r.screenHeight)
    elseif row and not stack and state.topLeft then
        row.fit = Translate(row, r, Column(_G.DefaultUIPlusPlusUnitPlayer, r, state.copyTolerance or .01),
            nil, "BOTTOM", 0, 1)
    end
    return row
end

local function TrackerRow(state, r)
    local tracker = _G.ObjectiveTrackerFrame
    local f = NativeHolder(tracker, "TOPRIGHT")
    if not f or (tracker.IsInDefaultPosition and not tracker:IsInDefaultPosition())
        or not f.GetClampRectInsets or not f.SetClampRectInsets
        or not f.IsClampedToScreen or not f.SetClampedToScreen then return end
    local row, zone = HeldRow(state, r, "tracker", f, "TOPRIGHT", -100, -260)
    if row then row.tracker = r end
    return row, zone
end

-- DPP 0.8.5/7 builds two LOW roots with the same Screen zone as its
-- Blizzard holders. The kit wraps 32 buffs and 16 debuffs at 35-unit
-- intervals with optional 12-unit timers. Preserve snapped preset offsets.
local function AuraRow(state, r, zone, f)
    if not PlainHolder(f) or f:GetFrameStrata() ~= "LOW" then return end
    local point, parent, rel, x, y = f:GetPoint()
    if point ~= "TOPRIGHT" or rel ~= point or parent ~= zone then return end
    local cols = math.floor((f:GetWidth()+5)/35 + .5)
    if cols < 4 or cols > 16 or (cols > 8 and cols%2 ~= 0)
        or math.abs(f:GetWidth() - (cols*35-5)) > .01 then return end
    local key
    for _,step in ipairs({35,47}) do
        local buffs, debuffs = math.ceil(32/cols)*step-5, math.ceil(16/cols)*step-5
        local h = f:GetHeight()
        if math.abs(h-buffs) < .01 or math.abs(h-(buffs+debuffs+8)) < .01 then key = "aura.buffs"
        elseif math.abs(h-debuffs) < .01 then key = "aura.debuffs" end
    end
    if not key or not state.auras[key] or state.saved[key] then return end
    local holder, preview = f:GetChildren()
    if f:GetNumChildren() > 2 or not Covers(holder, f) or (preview and not Covers(preview, f))
        or holder:GetNumChildren() ~= 1 or not CustomContainer(holder:GetChildren(), holder) then return end
    local prior, scale = Original(f), HUD.Scale(f)/HUD.Scale(UIParent)
    if prior then x, y = prior.originalX, prior.originalY end
    if not HUD.PublicNumber(x) or not HUD.PublicNumber(y) or x > 0 or y > 0 then return end
    return HeldRow(state, r, key, f, point, x*scale, y*scale)
end

local function IncludeHeld(state, r)
    if not state.saved or (not r.isSpanned and not state.centeredSlots) then return end
    local api = Options()
    if not r.isSpanned then
        -- A restored Fit can reserve different room for both cooldown
        -- holders. Preserve the viewers' attachment to each holder.
        for _, element in ipairs(api:Elements("core") or {}) do
            if (element.key == "hud.cooldowns" or element.key == "hud.cooldownbars")
                and not state.saved[element.key] then
                local ok, row = pcall(CooldownRow, state, r, element.key)
                if ok and row then state.rows[#state.rows+1] = row end
            end
        end
        return
    end
    local screen, loot
    if state.tracker and not state.saved.tracker then
        local ok, row, zone = pcall(TrackerRow, state, r)
        if ok and row then
            screen = zone
            state.rows[#state.rows+1] = row
        end
    end
    if state.dispel then
        local ok, row = pcall(DispelRow, state, r)
        if ok and row then state.rows[#state.rows + 1] = row end
    end
    if state.chat and not state.saved["chat.general"] then
        local ok, row = pcall(ChatRow, state, r)
        if ok and row then state.rows[#state.rows + 1] = row end
    end
    if state.defensives and not state.saved["aura.defensives"] then
        local ok, frame = pcall(NativeHolder, _G.ExternalDefensivesFrame, "TOP")
        if ok and frame then
            local valid, row = pcall(HeldRow, state, r, "aura.defensives", frame, "TOP", 0, -25)
            if valid and row then state.rows[#state.rows+1] = row end
        end
    end
    for _, element in ipairs(api:Elements("core") or {}) do
        local key = element.key
        if not state.saved[key] then
            local spec = held[key]
            if spec then
                local ok, frame = pcall(NativeHolder, _G[spec[1]], spec[2])
                if ok and frame then
                    local valid, row, zone = pcall(HeldRow, state, r, key, frame, spec[2], spec[3], spec[4], spec[5])
                    if valid and row then
                        if key == "hud.raidwarning" then screen = zone end
                        state.rows[#state.rows + 1] = row
                    end
                end
            elseif key == "loot.rolls" then
                loot = true
            elseif key == "hud.cooldowns" or key == "hud.cooldownbars" then
                local ok, row = pcall(CooldownRow, state, r, key)
                if ok and row then state.rows[#state.rows + 1] = row end
            end
        end
    end
    if state.auras and screen then
        local found = {}
        for _,f in ipairs(HolderCandidates(state)) do
            local ok, row = pcall(AuraRow, state, r, screen, f)
            if ok and row then
                local key = row.map.key
                found[key] = found[key] == nil and row or false
            end
        end
        for _,key in ipairs({"aura.buffs", "aura.debuffs"}) do
            if found[key] then state.rows[#state.rows+1] = found[key] end
        end
    end
    if loot then
        local ok, row = pcall(LootRow, state, r, screen)
        if ok and row then state.rows[#state.rows + 1] = row end
    end
end

-- Preview stock presets on the game display, including installer hovers.
-- Change only the offset of a verified DPP zone anchor, never its parent,
-- frame scale, click handlers, profile or protected button attributes.
local function ChatInsets(frame, left, right, top, bottom)
    frame:SetClampRectInsets(left, right, top, bottom)
    -- Forever can retain the old rendered rectangle until the next
    -- resize even though the new insets already read back correctly.
    if frame:GetNumPoints() > 0 and frame:IsClampedToScreen() then
        frame:SetClampedToScreen(false)
        frame:SetClampedToScreen(true)
    end
end

local function ReleaseChatClamp(frame, p)
    if not p.clamp or InCombatLockdown() or frame:IsForbidden() or frame:IsProtected() then return end
    local left, right, top, bottom = frame:GetClampRectInsets()
    local lx, by = p.clamp[1], p.clamp[2]
    -- When the window shrinks, Forever can proportionally reduce both
    -- clamp insets before DISPLAY_SIZE_CHANGED. Recognize that pair only
    -- across a real resize, never an unrelated change to one edge.
    local ratio = lx ~= 0 and left / lx or 0
    local resized = p.screenWidth ~= GetPhysicalScreenSize() and ratio > 0 and by ~= 0
        and math.abs(bottom - by * ratio) < .01
    if resized or (math.abs(left - lx) < .01 and math.abs(bottom - by) < .01) then
        ChatInsets(frame, p.originalLeft, right, top, p.originalBottom)
        return true
    end
end

-- DPP reads ChatFrame1 and its buttons in UIParent coordinates while
-- solving for the full span. A clamped chat would intersect its *native*
-- main bar and trigger a complete scale search for each geometry change.
-- Keep the width record across suspension so it is never written again
-- just because DPP cleared the holder to set its point.
function transfer:SuspendChat(frame)
    local p = projected[frame]
    if not p or not p.clamp or p.suspended or p.key ~= "chat.general" then return end
    if ReleaseChatClamp(frame, p) then
        p.clamp, p.suspended = {p.originalLeft, p.originalBottom}, p.clamp
        return true
    end
end

-- Only the same unchanged holder may resume inside a DPP scheduler
-- tick. Anything else goes through the usual full layout review.
function transfer:ResumeChat(frame)
    if InCombatLockdown() or API.IsLoggingOut() or API.IsGeometryTransitionActive()
        or not PlainHolder(frame) or ChatHolder() ~= frame or not frame:IsClampedToScreen() then return end
    local p = Original(frame)
    -- The first resize can start with a 35-unit offset snapped to the
    -- old window. Layout:PlaceAll will snap it again on the new grid.
    -- Accept only that exact stock snap on the same, unchanged holder.
    local warm, snapX, snapY = projected[frame]
    if not p and warm and warm.suspended and warm.snap then
        local point, zone, rel, x, y = frame:GetPoint()
        local b = HUD.Bounds(frame, true)
        if point == warm.point and zone == warm.zone and rel == warm.relative
            and HUD.PublicNumber(x) and HUD.PublicNumber(y)
            and math.abs(x - warm.snap) < .001 and math.abs(y - warm.snap) < .001
            and b and math.abs(b.width - warm.w) < .01 and math.abs(b.height - warm.h) < .01 then
            p, snapX, snapY = warm, x, y
        end
    end
    if not p or not p.suspended or p.screenWidth ~= GetPhysicalScreenSize() then return end
    local left, right, top, bottom = frame:GetClampRectInsets()
    if math.abs(left - p.originalLeft) > .01 or math.abs(bottom - p.originalBottom) > .01 then return end
    ChatInsets(frame, p.suspended[1], right, top, p.suspended[2])
    left, right, top, bottom = frame:GetClampRectInsets()
    if math.abs(left - p.suspended[1]) > .01 or math.abs(bottom - p.suspended[2]) > .01 then return end
    if snapX then p.originalX, p.originalY, p.x, p.y, p.snap = snapX, snapY, snapX, snapY, nil end
    p.clamp, p.suspended = p.suspended, nil
    return true
end

-- Systems.fitHeight runs on the holder's SetPoint. Moving that point
-- directly feeds the changed height back into PlaceAll. Constrain the
-- rendered top right and notify Systems once, leaving its point intact.
local function TrackerInsets(f, p, target, rect, scale)
    if InCombatLockdown() or f:IsForbidden() or f:IsProtected() then return end
    local left, right, top, bottom = f:GetClampRectInsets()
    local active = f:IsClampedToScreen()
    local old = p and p.tracker
    if old then
        if not active then return end
        local w,h = GetPhysicalScreenSize()
        local ratio = old.right > 0 and right/old.right or 0
        local resized = (w ~= old.width or h ~= old.height) and ratio > 0
            and math.abs(top-old.top*ratio) < .01
        if not resized and (math.abs(right-old.right) > .01 or math.abs(top-old.top) > .01) then return end
    end
    if not old and (active or right ~= 0 or top ~= 0 or left ~= 0 or bottom ~= 0) then return end
    local dx, dy = 0, 0
    if target then
        dx = (rect.screenWidth-target.left-target.width)/scale
        dy = (rect.screenHeight-target.bottom-target.height)/scale
    end
    if math.abs(right-dx) > .01 or math.abs(top-dy) > .01 or active ~= (target ~= nil) then
        f:SetClampRectInsets(left, dx, dy, bottom)
        f:SetClampedToScreen(target ~= nil)
        if Original(f) or (not p and target) then f:SetPoint(f:GetPoint(1)) end
    end
    local w,h = GetPhysicalScreenSize()
    return {right=dx, top=dy, width=w, height=h}
end

local function ApplyRow(row, displaySettled)
    local f, target = row.frame, row.proposed
    if row.held and not PlainHolder(f) then return end
    if not f or not target or f:GetNumPoints() ~= 1 or InCombatLockdown() then return end
    local point, zone, relative, x, y = f:GetPoint()
    if not zone or Parent(zone) ~= UIParent or zone:GetName()
        or not HUD.PublicNumber(x) or not HUD.PublicNumber(y) then return end
    local scale = HUD.Scale(f) / HUD.Scale(UIParent)
    -- In Classic the menu and bags are anchored to the band, which may
    -- have just moved. Measure the remaining delta from the live position.
    -- A unit watch or editor can reveal a frame without a layout pass.
    -- Only ZoneBounds-verified hidden roots can be placed early.
    local current = HUD.Bounds(f, not row.verifiedHidden)
    if not current then return end
    local old = Original(f)
    if row.tracker then
        local insets = TrackerInsets(f, old, target, row.tracker, scale)
        if not insets then return end
        projected[f] = {key=row.map.key, held=true, point=point, zone=zone, relative=relative,
            x=x, y=y, originalX=x, originalY=y, tracker=insets}
        return true
    end
    if row.chatClamp then
        local prior = projected[f]
        local bridge = API.GetBridgeNamespace(transfer.id)
        local watch = bridge.WatchChat
        local unchanged = displaySettled and singleChat and singleChat.holder == f
            and math.abs(singleChat.width - current.width) < .01
            and math.abs(singleChat.height - current.height) < .01
            and (not row.width or math.abs(current.width - row.width) < .01)
        if watch and not watch(f, unchanged) then return prior and prior.suspended end
        local left, right, top, bottom = f:GetClampRectInsets()
        if prior and prior.clamp and (math.abs(left - prior.clamp[1]) > .01
            or math.abs(bottom - prior.clamp[2]) > .01) then return end
        local l, b = prior and prior.originalLeft or left, prior and prior.originalBottom or bottom
        local lx, by = math.min(l, -target.left), math.min(b, -target.bottom)
        if math.abs(lx-left) > .01 or math.abs(by-bottom) > .01 then
            ChatInsets(f, lx, right, top, by)
            lx, right, top, by = f:GetClampRectInsets()
        end
        projected[f] = {key=row.map.key, held=true, point=point, zone=zone, relative=relative,
            clamp={lx,by}, originalLeft=l, originalBottom=b, screenWidth=GetPhysicalScreenSize(),
            snap=unchanged and row.chatSnap or (prior and prior.snap), w=current.width, h=current.height,
            x=x,y=y,originalX=x,originalY=y,width=row.width,originalWidth=row.originalWidth}
        -- The provider can reassign its default width on the following
        -- solve. Never start another solve by fighting a reasserted size.
        if not prior and row.width and math.abs(current.width - row.width) > .01 then
            local setWidth = bridge.SetChatWidth or f.SetWidth
            setWidth(f, row.width)
        end
        return true
    end
    local dx, dy = target.left - current.left, target.bottom - current.bottom
    local tx, ty = x + dx / scale, y + dy / scale
    if row.map.key == "bar.main" and HasDeferredLayout(Version(transfer.addon)) then
        local watch = API.GetBridgeNamespace(transfer.id).WatchBand
        if watch then watch(f) end
    end
    if row.held and (row.map.key == "hud.cooldowns" or row.map.key == "hud.cooldownbars")
        and HasDeferredLayout(Version(transfer.addon)) then
        local watch = API.GetBridgeNamespace(transfer.id).WatchCooldown
        if watch then watch(f) end
    end
    if math.abs(tx - x) > .001 or math.abs(ty - y) > .001 then
        f:SetPoint(point, zone, relative, tx, ty)
    end
    projected[f] = {key=row.map.key, held=row.held, point=point, zone=zone, relative=relative,
        width=row.width, originalWidth=row.originalWidth,
        originalX=old and old.originalX or x, originalY=old and old.originalY or y,
        x=tx, y=ty}
    if row.width and math.abs(current.width - row.width) > .01 then f:SetWidth(row.width) end
    return true
end

-- A real drop may land on exactly our temporary position, with the same
-- anchor. Once DPP reports it stored, release that row without undoing it.
function transfer:StoredPosition(key)
    if type(key) ~= "string" then return end
    for frame, p in pairs(projected) do
        if p.key == key then
            if p.tracker then TrackerInsets(frame, p) end
            ReleaseChatClamp(frame, p)
            projected[frame] = nil
        end
    end
end

local function Restore(frame)
    if projected[frame].tracker then TrackerInsets(frame, projected[frame]); return end
    if projected[frame].clamp then ReleaseChatClamp(frame, projected[frame]) end
    if projected[frame].held and not PlainHolder(frame) then return end
    local p = Original(frame)
    if p and not InCombatLockdown() then
        if not p.clamp then
            frame:SetPoint(p.point, p.zone, p.relative, p.originalX, p.originalY)
        end
        if p.width and math.abs(frame:GetWidth() - p.width) < .01 then frame:SetWidth(p.originalWidth) end
    end
end

-- 0.8.5 caches the logical drag rect separately from the outline. Its five
-- toolbar filters all call Mover:SetFilter, which rebuilds those rects from
-- Layout:Placement without saving, clearing Undo or reopening Move Frames.
-- Accept only the current filter on the verified toolbar, never its other
-- buttons (including the Edit Mode cover).
local drawingMover = false
local filterScripts = {}
local function CurrentFilter(bar, labels)
    local selected, lit, count = nil, nil, 0
    local buttons = {}
    for _, group in ipairs({bar:GetChildren()}) do
        if group:GetObjectType() == "Frame" and not group:IsForbidden() and group:GetNumChildren() == 5 then
            for _, button in ipairs({group:GetChildren()}) do
                if button:IsForbidden() or button:IsProtected() or button:GetObjectType() ~= "Button"
                    or not button:IsVisible() or button:GetName() then return end
                local back, text = button:GetRegions()
                if back and back:GetObjectType() == "FontString" then back, text = text, back end
                if not back or back:GetObjectType() ~= "Texture" or not text or text:GetObjectType() ~= "FontString"
                    or not labels[text:GetText()] or type(button:GetScript("OnClick")) ~= "function" then return end
                labels[text:GetText()] = nil
                buttons[#buttons+1] = button
                if back:IsShown() then
                    -- Hover can light a second button, but never the Active atlas.
                    lit, count = button, count + 1
                    if back:GetAtlas() == "Options_List_Active" then
                        if selected then return end
                        selected = button
                    end
                end
            end
        end
    end
    selected = selected or (count == 1 and lit)
    if not selected or #buttons ~= 5 or next(labels) then return end
    for _, button in ipairs(buttons) do
        if not filterScripts[button] then
            local onClick = button:GetScript("OnClick")
            button:HookScript("OnClick", function()
                if not drawingMover and API.GetBridgeNamespace(transfer.id).MoverToolbar == bar then
                    API.CallBridgeFeature("DefaultUIPlusPlus", "filter", transfer.RefreshPreset, transfer, true)
                end
            end)
            filterScripts[button] = onClick
        end
    end
    return filterScripts[selected]
end

-- Find only DPP's already-open AceDB runtime object. Its cached profile
-- must be identical to the current, exported SavedVariables profile.
function MoverDatabase(library, name)
    local sv = _G.DefaultUIPlusPlusDB
    local profiles = type(sv) == "table" and rawget(sv, "profiles")
    local profile = type(profiles) == "table" and rawget(profiles, name)
    if type(profile) ~= "table" then return end
    local match
    for db in pairs(library.db_registry or {}) do
        if type(db) == "table" and rawget(db, "sv") == sv and rawget(db, "profile") == profile
            and rawget(db, "profiles") == profiles and db.keys.profile == name then
            if match then return end
            match = db
        end
    end
    return match, profile
end

local function CopyTable(source)
    local t = {}
    for k, v in pairs(source or {}) do t[k] = v end
    return t
end

local function DrawMover(context)
    local namespace = API.GetBridgeNamespace(transfer.id)
    local bar, state, api = namespace.MoverToolbar, context.state, Options()
    if not bar or not bar:IsVisible() or api:Trying() or api:Unsaved()
        or api:Size().trial or not LibStub or not LibStub.GetLibrary then return end
    local single = not state
    if single then
        local choice = api:Choice()
        if context.rect.isSpanned or choice.layout ~= "classic" or choice.preset or choice.trying
            or choice.changed ~= false then return end
        state = {profile=api:ProfileName(), template="classic", rows={}}
    elseif not state.saved then return end
    local ace = LibStub:GetLibrary("AceDB-3.0", true)
    local locales = LibStub:GetLibrary("AceLocale-3.0", true)
    local L = locales and locales:GetLocale(transfer.addon, true)
    if not L or not ace then return end
    local db, profile = MoverDatabase(ace, state.profile)
    if not db then return end
    local classic = state.template == "classic"
    local places = classic and profile.layout or (profile.layouts or {})[state.template]
    if single then state.saved = places or {} end
    if not HUD.Same(places or {}, state.saved) then return end
    local extras = namespace.GetMoverExtras
        and namespace.GetMoverExtras(api, context.rect, state.saved, state.centeredSlots, classic)
    if single and (not extras or not extras["hud.cooldownbars"]) then return end
    local draw = CurrentFilter(bar, {[L.MOVER_ALL]=true, [L.MOVER_UNITS]=true, [L.MOVER_BARS]=true,
        [L.MOVER_GROUP]=true, [L.MOVER_OTHER]=true})
    if not draw then return end
    local shadow, bucket = CopyTable(profile), CopyTable(places)
    if classic then
        shadow.layout = bucket
    else
        shadow.layouts = CopyTable(profile.layouts)
        shadow.layouts[state.template] = bucket
    end
    for key, pos in pairs(extras or {}) do
        if not bucket[key] and ScreenPoint(pos, "BOTTOMLEFT") then bucket[key] = pos end
    end
    for _, row in ipairs(state.rows) do
        if row.position and row.frame then bucket[row.map.key] = row.position end
    end
    if InCombatLockdown() or namespace.MoverToolbar ~= bar or api:ProfileName() ~= state.profile
        or rawget(db, "profile") ~= profile then return end
    -- Only the synchronous stock filter redraw sees this private copy.
    -- Neither the SV profile nor any of its position tables are modified.
    -- Restore before any event, user drag, Undo, export or error reporting.
    drawingMover = true
    rawset(db, "profile", shadow)
    local ok, err = pcall(draw)
    rawset(db, "profile", profile)
    if not ok then pcall(draw) end
    drawingMover = false
    if not ok then error(err) end
    return true
end

-- A native Edit Mode activation can place the DPP units again without
-- changing profiles. Dispel can also be placed independently when its
-- secure header changes size. The slow ticker reads just these anchors.
local dispelHolder
function transfer:LostProjection()
    local player = _G.DefaultUIPlusPlusUnitPlayer
    local band = Parent(Parent(_G[bars[1].button]))
    local menu = Parent(_G.DefaultUIPlusPlusBarMicroButton1)
    return player and projected[player] and not Original(player)
        or band and projected[band] and not Original(band)
        or menu and projected[menu] and not Original(menu)
        or dispelHolder and projected[dispelHolder] and not Original(dispelHolder)
end

-- In 0.8.7 the cooldown pieces are independent of Preset.MOVED. Use
-- only their verified Screen anchors while DPP is reading the small
-- bars. Leave every other temporary projection intact until the full fit.
function transfer:RefreshCooldowns()
    if drawingMover or InCombatLockdown() or API.IsLoggingOut() or API.IsGeometryTransitionActive()
        or API.IsControllerOwned() or not HasDeferredLayout(Version(self.addon)) then return end
    local context = API.GetHUDTransferSource(true)
    if not context or context.controller or not context.rect.isSpanned or not self:IsAvailable() then return end
    local state = self:Inspect("fit", true, false, true)
    if not state or state.block then return end
    context.state, context.identity = state, state.identity
    if self:PlanFit(context, true) or not state.saved then return end
    for _, element in ipairs(Options():Elements("core") or {}) do
        local key = element.key
        if (key == "hud.cooldowns" or key == "hud.cooldownbars") and not state.saved[key] then
            local ok, row = pcall(CooldownRow, state, context.rect, key)
            if ok and row then
                HUD.Project(self, row, context, "fit")
                if row.proposed then ApplyRow(row) end
            end
        end
    end
end

function transfer:RefreshPreset(moving, displaySettled, unstoredOnly)
    if drawingMover then return false end
    if InCombatLockdown() or API.IsLoggingOut() or API.IsGeometryTransitionActive() then return false end
    -- Layout:Preview temporarily attaches a dragged element directly to
    -- UIParent. Let DPP finish the drop before rebuilding the other handles.
    if moving and IsMouseButtonDown and IsMouseButtonDown("LeftButton") then return false end
    local keep = {}
    if not unstoredOnly then
        dispelHolder = nil
        self.centeredDefaults = nil
    end
    local eligible = (not moving or API.GetBridgeNamespace(self.id).MoverToolbar)
        and not API.IsControllerOwned() and self:IsAvailable() and ReviewedLayout(Version(self.addon))
    local context = eligible and API.GetHUDTransferSource(true)
    if eligible and not context and not API.IsNativeGamepadInterface() and not API.IsControllerOwned() then
        local rect = API.GetGameRect()
        if rect and not rect.isSpanned and rect.screenWidth and rect.screenHeight then
            context = {rect = rect}
        end
    end
    if unstoredOnly and (moving or not context or context.controller or not context.rect.isSpanned) then return false end
    if context and not context.controller then
        local state = self:Inspect("fit", true, not context.rect.isSpanned)
        context.state, context.identity = state, state and state.identity
        if not state and moving and not context.rect.isSpanned then
            -- Keep single-screen profiles fully provider owned. Only
            -- DPP's clipped Classic handle needs a transient redraw.
            API.CallBridgeFeature("DefaultUIPlusPlus", "mover", DrawMover, context)
        end
        local ready = state and not state.block and not self:PlanFit(context)
        -- Preset.MOVED only names pet and stance. Never alter or release
        -- stored bars before DPP has read their live rectangles.
        if unstoredOnly and (not ready or not state.saved
            or state.saved["bar.pet"] ~= nil or state.saved["bar.stance"] ~= nil) then return false end
        if ready then
            dispelHolder = nil
            self.centeredDefaults = state.centeredSlots and not state.saved["bar.pet"] and not state.saved["bar.stance"]
            IncludeHeld(state, context.rect)
            for _, row in ipairs(state.rows) do
                -- Project only stock anchors and recognized Offhand copies.
                -- Anonymous estimates require explicit import.
                if row.fit and row.frame then
                    HUD.Project(self, row, context, "fit")
                    -- Once a Classic header has followed Band, its live
                    -- bounds already match. The mover still reads the
                    -- unshifted solver's placement on every filter pass.
                    if moving and row.inBand and not row.position and HUD.Fits(row.current, context.rect) then
                        row.position = self:Encode(row, row.current.left, row.current.bottom)
                    end
                    -- The filter reads the live holder size while drawing.
                    -- A failed redraw releases this along with its offset.
                    if moving and row.width and row.proposed then ApplyRow(row) end
                end
            end
            local ok, aligned = true, true
            if moving then ok, aligned = API.CallBridgeFeature("DefaultUIPlusPlus", "mover", DrawMover, context) end
            if ok and aligned then
                for _, row in ipairs(state.rows) do
                    if row.proposed and ApplyRow(row, displaySettled) then
                        keep[row.frame] = true
                        if row.map.key == "dispel.panel" or row.map.key == "dispel.columns" then
                            dispelHolder = row.frame
                        end
                    end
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
    singleChat = nil
    if context and not context.rect.isSpanned then
        local watch = API.GetBridgeNamespace(self.id).WatchChat
        if watch then
            watch(nil)
            local ok, sample = pcall(SingleChat)
            if ok and not moving then singleChat = sample end
        end
    end
    return true
end

function transfer:Prepare(state, rows)
    local api = Options()
    local withChat = state.chat and state.chatRect and state.display
        and ((state.stockCentered and state.centeredSlots) or (state.stockChat and state.template ~= "centered"))
        and not state.saved["chat.general"] and not state.chatSize
    local data = Read(api, withChat)
    if not data or api:ProfileName() ~= state.profile then return end
    local payload = {schema = data.schema, addonVersion = data.addonVersion}
    -- DPP resets its holder width after every solve. A fresh preset
    -- copy can carry the pack's single-display dimensions via its own
    -- importer. Forward the exported chat settings without changing tabs,
    -- fonts or a user resize. Never write to the source profile.
    local chat = withChat and data.modules and data.modules.chat
    local chatSize
    if type(chat) == "table" and chat.enabled == true and not next(chat.general or {})
        and not next(chat.adopted or {}) and (not chat.chatFrom or chat.chatFrom == "pack")
        and chat.chatSize ~= "first" then
        local ok, row = pcall(ChatRow, state, state.chatRect)
        if ok and row and row.width and row.current.height >= 120 and row.current.height <= 800 then
            chatSize = {width=row.width, height=math.floor(row.current.height+.5)}
            chat.general = chatSize
            payload.modules = {chat=chat}
        end
    end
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
        if row.useStock and row.position and places[row.map.key] then
            -- Only selected rows from a verified, previously generated
            -- Centered profile. Keeping the old move pins the pet header
            -- at nine columns on the new import (ActionBars:keptColumns).
            places[row.map.key] = nil
            changed = changed + 1
        elseif row.position and not HUD.Same(places[row.map.key], row.position) then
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
        or next(report.missing) then return end
    local warning = API.GetText("HUD_PROFILE_PRESETS")
    if chatSize then
        local change = report.modules[1]
        if #report.modules ~= 1 or not change or change.key ~= "chat" or change.settings ~= 1
            or change.waiting or change.on ~= nil then return end
        warning = string.format("%s  %s %d × %d", warning, state.chat, chatSize.width, chatSize.height)
    elseif next(report.modules) then return end
    local name = api:FreeProfileName("Offhand HUD")
    if not name or name == state.profile then return end
    return {name = name, snapshot = {name, payload}, warning = warning,
        apply = function()
            if api:ProfileName() ~= state.profile or api:FreeProfileName(name) ~= name then return false end
            local ok, actual, size = api:ImportProfile(text, name)
            if not ok or actual ~= name or api:ProfileName() ~= name or size then return false end
            local saved = Read(api, chatSize)
            if chatSize and not (saved and saved.modules and saved.modules.chat
                and HUD.Same(saved.modules.chat.general, chatSize)) then return false end
            if not saved or not HUD.Same(saved.layout, data.layout)
                or not HUD.Same(saved.layouts or {}, payload.layouts or data.layouts or {}) then return false end
            if state.display then
                if chatSize then state.display.chatSize = chatSize end
                local history = History()
                if history then
                    local inherited = history[state.profile] or {}
                    local record, bucket = {}, {}
                    for template, entries in pairs(inherited) do record[template] = entries end
                    record.chatSize = chatSize or state.chatSize
                    for key, entry in pairs(inherited[state.template] or {}) do bucket[key] = entry end
                    for _, row in ipairs(rows) do
                        if row.useStock and row.position then bucket[row.map.key] = nil
                        elseif row.position then bucket[row.map.key] = {position = row.position, rect = state.display} end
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
