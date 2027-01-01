-- Mainhand Edit Mode layout generation, persistence, diagnostics, and prompts.
local _, Offhand = ...
local Mainhand = assert(Offhand.Mainhand, "Offhand Mainhand geometry must load before Edit Mode")
local Geometry = assert(Offhand.MainhandGeometry, "Offhand Mainhand geometry must load before Edit Mode")
local Compatibility = assert(Offhand.MainhandCompatibility, "Offhand Mainhand compatibility must load before Edit Mode")
local NativeGamepadInterface = Compatibility.IsNativeGamepadInterface
local ControllerMode = Compatibility.IsControllerMode
local fallbackBase = "Offhand HUD - Blizzard"

-- SetActiveLayout can synchronously notify chat providers. Give them the
-- same read window for a saved layout, the library, a transfer or recovery.
-- Callers still validate and approve the target and check the native result.
function Mainhand:ActivateNativeLayout(id)
    local bridges, finishes = Offhand.Bridges
    if Offhand.isForever and bridges and bridges.GetRoleOwners then
        local _, entries = bridges:GetRoleOwners("hud.chat")
        for _, owner in ipairs(entries or {}) do
            if owner.beforeLayoutRestore then
                local ok, finish = pcall(owner.beforeLayoutRestore)
                if ok and type(finish) == "function" then
                    finishes = finishes or {}
                    finishes[#finishes + 1] = finish
                end
            end
        end
    end
    local called, result = pcall(C_EditMode.SetActiveLayout, id)
    if finishes then
        for _, finish in ipairs(finishes) do pcall(finish) end
    end
    return called, result
end

local function GeometrySignaturesMatch(saved, current)
    if Geometry and Geometry.SignaturesMatch then
        return Geometry.SignaturesMatch(saved, current)
    end
    return saved == current
end

local function IsTransferFallbackName(name)
    return name == fallbackBase or name:match("^Offhand HUD %- Blizzard %(%d+%)$") ~= nil
end

-- An external controller addon owns the protected controller HUD.
local function HasExternalController()
    return Offhand.Bridges and Offhand.Bridges:HasRole("hud.controller") or false
end

local function ExternallyOwnedSystem(entry)
    return Offhand.HUDCompatibility and Offhand.HUDCompatibility.IsExternallyOwnedEditModeSystem
        and Offhand.HUDCompatibility.IsExternallyOwnedEditModeSystem(entry) or false
end

local function DeepCopy(value, seen)
    if type(value) ~= "table" then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local copy = {}
    seen[value] = copy
    for key, item in pairs(value) do copy[DeepCopy(key, seen)] = DeepCopy(item, seen) end
    return copy
end

local function SameLayoutData(first, second)
    if first == second then return true end
    if type(first) ~= "table" or type(second) ~= "table" then return false end
    for key, value in pairs(first) do
        if not SameLayoutData(value, second[key]) then return false end
    end
    for key in pairs(second) do
        if first[key] == nil then return false end
    end
    return true
end

local function PublicLayoutNumber(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then return false end
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function MatchesSavedAnchor(actual, expected)
    if type(actual) ~= "table" or type(expected) ~= "table" then return false end
    for key, value in pairs(expected) do
        local saved = actual[key]
        if key == "offsetX" or key == "offsetY" then
            if not PublicLayoutNumber(saved) or not PublicLayoutNumber(value) then return false end
            -- Blizzard persists offsets to one decimal place across a restart.
            -- Accept the generated value or its serialized representation.
            if math.abs(saved - value) > 0.01 then
                local persisted = tonumber(("%.1f"):format(value))
                if not persisted or math.abs(saved - persisted) > 0.001 then return false end
            end
        elseif not SameLayoutData(saved, value) then return false end
    end
    for key in pairs(actual) do
        if expected[key] == nil then return false end
    end
    return true
end

local function EditModeData()
    if not C_EditMode or type(C_EditMode.GetLayouts) ~= "function" then return nil end
    local ok, data = pcall(C_EditMode.GetLayouts)
    if not ok or type(data) ~= "table" or type(data.layouts) ~= "table" then return nil end
    return data
end

local function Presets()
    local manager = _G.EditModePresetLayoutManager
    if not manager or type(manager.GetCopyOfPresetLayouts) ~= "function" then return {} end
    local ok, layouts = pcall(manager.GetCopyOfPresetLayouts, manager)
    return ok and type(layouts) == "table" and layouts or {}
end

local function FindGamepadPreset(presets)
    local style = Enum and Enum.InputDeviceInterfaceType and Enum.InputDeviceInterfaceType.Gamepad
    for index, candidate in ipairs(presets) do
        local name = type(candidate.layoutName) == "string" and candidate.layoutName or ""
        if (style ~= nil and candidate.interfaceStyle == style) or name:lower():find("gamepad", 1, true) then
            return candidate, index
        end
    end
end

local function LayoutName(layout, fallback)
    local name = type(layout) == "table" and layout.layoutName or nil
    return type(name) == "string" and name:match("%S") and name or fallback
end

local function ResolveActiveLayout(data, presets)
    local active = tonumber(data and data.activeLayout)
    if not active then return nil end
    local offset = Offhand.isForever and 3 or #presets
    local customIndex = active - offset
    if customIndex >= 1 and data.layouts[customIndex] then
        return data.layouts[customIndex], active, customIndex, false
    end
    for index, layout in ipairs(presets) do
        -- Preset layoutIndex is a zero-based enum used for default anchors.
        -- activeLayout and SetActiveLayout use the one-based combined list.
        if index == active then
            return layout, active, index, true
        end
    end
    if Offhand.isForever and active > 3 and data.layouts[active - 3] then
        return data.layouts[active - 3], active, active - 3, false
    end
    if not Offhand.isForever and data.layouts[active] then
        return data.layouts[active], active, active, false
    end
end

local function FindNamedLayout(data, presets, wanted)
    if type(wanted) ~= "string" then return nil end
    local lower = string.lower(wanted)
    local offset = Offhand.isForever and 3 or #presets
    for index, layout in ipairs(data.layouts) do
        if string.lower(LayoutName(layout, "")) == lower then
            return layout, offset + index, index, false
        end
    end
    for index, layout in ipairs(presets) do
        if string.lower(LayoutName(layout, "")) == lower then
            return layout, index, index, true
        end
    end
end

local function PointBase(point, rect)
    point = type(point) == "string" and point or "CENTER"
    local x = point:find("LEFT", 1, true) and rect.left
        or point:find("RIGHT", 1, true) and rect.right
        or (rect.left + rect.right) / 2
    local y = point:find("BOTTOM", 1, true) and rect.bottom
        or point:find("TOP", 1, true) and rect.top
        or (rect.bottom + rect.top) / 2
    return x, y
end

local function TransformLayout(layout, rect, skipEntry)
    local screen = { left = 0, bottom = 0, right = UIParent:GetWidth(), top = UIParent:GetHeight() }
    local moved, transformed = 0, {}
    for index, entry in ipairs(layout.systems or {}) do
        if entry.isInDefaultPosition ~= false and not (skipEntry and skipEntry(entry)) then
            for _, key in ipairs({"anchorInfo", "anchorInfo2"}) do
                local info = entry[key]
                if type(info) == "table" and (info.relativeTo == nil or info.relativeTo == "UIParent")
                    and type(info.offsetX) == "number" and type(info.offsetY) == "number" then
                    local relativePoint = info.relativePoint or info.point or "CENTER"
                    local sx, sy = PointBase(relativePoint, screen)
                    local gx, gy = PointBase(relativePoint, rect)
                    info.offsetX = info.offsetX + gx - sx
                    info.offsetY = info.offsetY + gy - sy
                    transformed[index] = true
                end
            end
            if transformed[index] then
                entry.isInDefaultPosition = false
                moved = moved + 1
            end
        end
    end
    return moved, transformed
end

local function FirstEnumValue(values, names)
    if type(values) ~= "table" then return nil end
    for _, name in ipairs(names) do
        if values[name] ~= nil then return values[name] end
    end
end

local function IsGroupRecoveryFrame(name)
    return name == "PartyFrame" or name == "PartyMemberFrame1"
        or name == "CompactPartyFrame" or name == "CompactRaidFrameContainer"
end

local function GroupRecoveryKind(name)
    if name == "CompactRaidFrameContainer" then return "raid" end
    if IsGroupRecoveryFrame(name) then return "party" end
end

-- Party and raid entries on Forever can be relative to another Edit Mode
-- system rather than UIParent. The generic translation deliberately skips
-- those relationships, which can leave the preview in a mixed-height span's
-- physical void. Rebase only a default non-UIParent group entry, or an entry
-- covered by the player's explicit Repair HUD action. Blizzard remains the
-- owner and applies the serialized anchor during its layout transaction.
local function RefineGroupHUDLayout(layout, rect, sourceDefaults, transformed, repairFrameName, ignoreExternal)
    local systems = Enum and Enum.EditModeSystem
    local indices = Enum and Enum.EditModeUnitFrameSystemIndices
    local unitSystem = systems and systems.UnitFrame
    if unitSystem == nil or type(indices) ~= "table" then return 0, 0 end

    local partyIndex = FirstEnumValue(indices, { "Party", "PartyFrame", "PartyFrames" })
    local raidIndex = FirstEnumValue(indices, { "Raid", "RaidFrame", "RaidFrames" })
    if partyIndex == nil and raidIndex == nil then return 0, 0 end

    local targetKind = GroupRecoveryKind(repairFrameName)
    local moved, repaired = 0, 0
    for index, entry in ipairs(layout.systems or {}) do
        local partyEntry = entry.system == unitSystem and partyIndex ~= nil
            and entry.systemIndex == partyIndex
        local raidEntry = entry.system == unitSystem and raidIndex ~= nil
            and entry.systemIndex == raidIndex
        local groupEntry = partyEntry or raidEntry
        local repairEntry = targetKind == "party" and partyEntry
            or targetKind == "raid" and raidEntry
        local info = groupEntry and entry.anchorInfo or nil
        local systemRelative = type(info) == "table"
            and info.relativeTo ~= nil and info.relativeTo ~= "UIParent"
        if groupEntry and (ignoreExternal or not ExternallyOwnedSystem(entry)) and type(info) == "table"
            and (repairEntry or (sourceDefaults[index] and systemRelative)) then
            info.point = "TOPLEFT"
            info.relativeTo = "UIParent"
            info.relativePoint = "BOTTOMLEFT"
            info.offsetX = rect.left + 24
            info.offsetY = rect.top - math.min(180, rect.height * 0.15)
            entry.isInDefaultPosition = false
            if repairEntry then repaired = repaired + 1 end
            if not transformed[index] then moved = moved + 1 end
        end
    end
    return moved, repaired
end

local function PointFractions(point)
    point = type(point) == "string" and point or "CENTER"
    local x = point:find("LEFT", 1, true) and 0
        or point:find("RIGHT", 1, true) and 1 or 0.5
    local y = point:find("BOTTOM", 1, true) and 0
        or point:find("TOP", 1, true) and 1 or 0.5
    return x, y
end

local function IsExtraAbilityRecovery(name)
    return name == "ExtraAbilityContainer" or name == "ExtraActionBarFrame" or name == "ZoneAbilityFrame"
end

local function IsEncounterRecovery(name)
    return name == "EncounterBar" or name == "UIWidgetPowerBarContainerFrame"
end

local function IsCastBarRecovery(name)
    return name == "PlayerCastingBarFrame" or name == "CastingBarFrame"
end

local function RefineExtraAbilityRecovery(layout, rect, transformed, repairFrameName)
    if not IsExtraAbilityRecovery(repairFrameName) then return 0, 0 end
    local systems = Enum and Enum.EditModeSystem
    local extra = systems and (systems.ExtraAbilities or systems.ExtraAbility)
    if extra == nil then return 0, 0 end
    for index, entry in ipairs(layout.systems or {}) do
        if entry.system == extra then
            -- Explicit Repair HUD consent covers this one system's custom
            -- relationship too. Let Blizzard apply the serialized anchor.
            entry.anchorInfo = { point = "BOTTOM", relativeTo = "UIParent", relativePoint = "BOTTOMLEFT",
                offsetX = (rect.left + rect.right) / 2,
                offsetY = rect.bottom + math.min(180, rect.height * 0.25) }
            entry.isInDefaultPosition = false
            return transformed[index] and 0 or 1, 1
        end
    end
    return 0, 0
end

local function FrameSize(frame, fallbackWidth, fallbackHeight)
    local width, height
    if frame and frame.GetWidth then
        local ok, value = pcall(frame.GetWidth, frame)
        if ok and type(value) == "number" and value > 0 then width = value end
    end
    if frame and frame.GetHeight then
        local ok, value = pcall(frame.GetHeight, frame)
        if ok and type(value) == "number" and value > 0 then height = value end
    end
    return width or fallbackWidth, height or fallbackHeight
end

local function FramePoint(frame, fallback)
    if frame and frame.GetPoint then
        local ok, point = pcall(frame.GetPoint, frame, 1)
        if ok and type(point) == "string" then return point end
    end
    return type(fallback) == "string" and fallback or "CENTER"
end

local function FrameEdge(frame, method)
    if frame and type(frame[method]) == "function" then
        local ok, value = pcall(frame[method], frame)
        if ok and type(value) == "number" then return value end
    end
end

local function PlaceFromMainAnchor(entry, mainAnchor, targetFrame,
    fallbackWidth, fallbackHeight, left, bottom)
    if type(entry) ~= "table" or type(mainAnchor) ~= "table"
        or type(mainAnchor.offsetX) ~= "number"
        or type(mainAnchor.offsetY) ~= "number" then return false end
    local current = entry.anchorInfo
    local targetPoint = FramePoint(targetFrame, current and current.point)
    local width, height = FrameSize(targetFrame, fallbackWidth, fallbackHeight)
    local px, py = PointFractions(targetPoint)
    local info = DeepCopy(mainAnchor)
    -- Keep Action Bar 1's proven UIParent reference point, but retain the target
    -- frame's own attachment point. Forever's systems use different fixed self
    -- points; treating every entry like Action Bar 1 moves wide bars into the
    -- Offhand canvas.
    info.point = targetPoint
    info.offsetX = mainAnchor.offsetX + left + (width * px)
    info.offsetY = mainAnchor.offsetY + bottom + (height * py)
    entry.anchorInfo = info
    entry.isInDefaultPosition = false
    return true
end

-- Refine only HUD systems that were still in their source layout's default
-- position. Explicitly customized source entries remain untouched. Enum lookup
-- keeps this capability-based across Forever and Retail without assuming that
-- numeric system identifiers are identical between client versions.
local function RefineGamepadStatusBars(layout, rect, sourceDefaults)
    local systems = Enum and Enum.EditModeSystem
    local statusSystem = systems and systems.StatusTrackingBar
    if statusSystem == nil then return 0 end
    local statusIndices = Enum.EditModeStatusTrackingBarSystemIndices
    local secondary = statusIndices and statusIndices.StatusTrackingBar2
    local _, primaryHeight = FrameSize(_G.MainStatusTrackingBarContainer, 400, 14)
    local screen = { left = 0, bottom = 0,
        right = UIParent:GetWidth(), top = UIParent:GetHeight() }
    local sx, sy = PointBase("BOTTOM", screen)
    local gx, gy = PointBase("BOTTOM", rect)
    local refined = 0
    for index, entry in ipairs(layout.systems or {}) do
        if sourceDefaults[index] and entry.system == statusSystem then
            local isSecondary = secondary ~= nil and entry.systemIndex == secondary
            entry.anchorInfo = {
                point = "BOTTOM", relativeTo = "UIParent", relativePoint = "BOTTOM",
                offsetX = gx - sx,
                offsetY = gy - sy + 12 + (isSecondary and (primaryHeight + 4) or 0),
            }
            entry.isInDefaultPosition = false
            refined = refined + 1
        end
    end
    return refined
end

local function ParentScale(frame)
    if not frame or not frame.GetEffectiveScale or not UIParent.GetEffectiveScale then return 1 end
    local ok, scale = pcall(frame.GetEffectiveScale, frame)
    local parent = UIParent:GetEffectiveScale()
    if ok and type(scale) == "number" and scale > 0 and parent and parent > 0 then return scale / parent end
    return 1
end

local function RefineEncounterRecovery(layout, rect, repairFrameName)
    if not IsEncounterRecovery(repairFrameName) then return 0 end
    local system = Enum and Enum.EditModeSystem and Enum.EditModeSystem.EncounterBar
    if system == nil then return 0 end
    for _, entry in ipairs(layout.systems or {}) do
        if entry.system == system and not ExternallyOwnedSystem(entry) then
            -- A custom/system-relative anchor survives ordinary generation.
            -- Explicit Repair HUD consent covers this system only. Blizzard
            -- applies the saved anchor; never reanchor its protected live root.
            -- EditModeSystemMixin divides serialized offsets by GetScale()
            -- when applying them. Keep saved offsets in UIParent units.
            entry.anchorInfo = {
                point = "CENTER", relativeTo = "UIParent", relativePoint = "BOTTOMLEFT",
                offsetX = (rect.left + rect.right) / 2,
                offsetY = rect.bottom + rect.height * 0.6,
            }
            entry.anchorInfo2 = nil
            entry.isInDefaultPosition = false
            return 1
        end
    end
    return 0
end

local function RefineCastBarRecovery(layout, rect, repairFrameName)
    if not IsCastBarRecovery(repairFrameName) then return 0 end
    local system = Enum and Enum.EditModeSystem and Enum.EditModeSystem.CastBar
    if system == nil then return 0 end
    for _, entry in ipairs(layout.systems or {}) do
        if entry.system == system and not ExternallyOwnedSystem(entry) then
            entry.anchorInfo = {
                point = "BOTTOM", relativeTo = "UIParent", relativePoint = "BOTTOMLEFT",
                offsetX = (rect.left + rect.right) / 2,
                offsetY = rect.bottom + math.min(180, rect.height * 0.22),
            }
            entry.anchorInfo2 = nil
            entry.isInDefaultPosition = false
            return 1
        end
    end
    return 0
end

local function PlaceRetailStatus(entry, mainAnchor, mainFrame, rect)
    if mainAnchor and (not mainFrame or mainAnchor.relativeTo ~= "UIParent") then return false end
    local indices = Enum and Enum.EditModeStatusTrackingBarSystemIndices
    local secondaryIndex = indices and indices.StatusTrackingBar2
    local secondary = secondaryIndex ~= nil and entry.systemIndex == secondaryIndex
    if indices and indices.StatusTrackingBar1 ~= nil and entry.systemIndex ~= indices.StatusTrackingBar1
        and not secondary then return false end
    local target = secondary and _G.SecondaryStatusTrackingBarContainer or _G.MainStatusTrackingBarContainer
    if secondary and (not _G.SecondaryStatusTrackingBarContainer or not _G.MainStatusTrackingBarContainer) then return false end
    if not target then return false end
    local ts = ParentScale(target)
    local width, height = FrameSize(target, 571, 17)
    local _, primaryHeight = FrameSize(_G.MainStatusTrackingBarContainer, 571, 17)
    local primaryScale = ParentScale(_G.MainStatusTrackingBarContainer)
    local center, bottom = (rect.left + rect.right) / 2, rect.bottom + 8
    if mainAnchor then
        local mw, mh = FrameSize(mainFrame, 570, 40)
        local ms = ParentScale(mainFrame)
        local mx, my = PointFractions(mainAnchor.point)
        local screen = {left=0, bottom=0, right=UIParent:GetWidth(), top=UIParent:GetHeight()}
        local bx, by = PointBase(mainAnchor.relativePoint or mainAnchor.point, screen)
        local ax = bx + (tonumber(mainAnchor.offsetX) or 0) * ms
        local ay = by + (tonumber(mainAnchor.offsetY) or 0) * ms
        center = ax + (0.5 - mx) * mw * ms
        bottom = ay + (1 - my) * mh * ms + 3
    end
    if secondary then bottom = bottom + primaryHeight * primaryScale + 4 end
    local half = width * ts / 2
    -- Never shrink native frames to fit. Unsupported/oversized source sizes
    -- retain their existing serialized anchor for explicit user adjustment.
    if half * 2 > rect.width - 16 or bottom < rect.bottom or bottom + height * ts > rect.top then return false end
    center = math.max(rect.left + half + 8, math.min(rect.right - half - 8, center))
    local point = FramePoint(target, entry.anchorInfo and entry.anchorInfo.point)
    local px, py = PointFractions(point)
    entry.anchorInfo = {point=point, relativeTo="UIParent", relativePoint="BOTTOMLEFT",
        offsetX=(center + (px - 0.5) * width * ts) / ts,
        offsetY=(bottom + py * height * ts) / ts}
    entry.isInDefaultPosition = false
    if mainAnchor then return true end
    return true, {center = center, bottom = bottom, width = width * ts, height = height * ts}
end

local function StackRetailStatusChainBars(main, bars, actions, rect, status, transformed)
    local mainFrame = _G.MainActionBar
    if not mainFrame or main.anchorInfo2 then return 0 end
    local anchor = main.anchorInfo
    local mainWidth, mainHeight = FrameSize(mainFrame, nil, nil)
    if not mainWidth or not mainHeight then return 0 end
    local scale = ParentScale(mainFrame)
    local px, py = PointFractions(anchor.point)
    local rx, ry = PointFractions(anchor.relativePoint or anchor.point)
    local x = status.center + (rx - 0.5) * status.width + (tonumber(anchor.offsetX) or 0)
        + (0.5 - px) * mainWidth * scale
    local top = status.bottom + ry * status.height + (tonumber(anchor.offsetY) or 0)
        + (1 - py) * mainHeight * scale

    -- Blizzard stacks default bottom bars independently of a custom main bar.
    -- Link only default rows so they follow the recovered chain.
    local moved, relativeTo = 0, "MainActionBar"
    for _, row in ipairs({
        {index = actions.Bar2, frame = _G.MultiBarBottomLeft, name = "MultiBarBottomLeft"},
        {index = actions.Bar3, frame = _G.MultiBarBottomRight, name = "MultiBarBottomRight"},
    }) do
        local bar = bars[row.index]
        if not bar or not row.frame then break end
        local barWidth, barHeight = FrameSize(row.frame, nil, nil)
        if not barWidth or not barHeight then break end
        local barScale = ParentScale(row.frame)
        local halfWidth = barWidth * barScale / 2
        local nextTop = top + 4 + barHeight * barScale
        if top + 4 < rect.bottom or nextTop > rect.top or x - halfWidth < rect.left
            or x + halfWidth > rect.right then break end

        local desired = {point = "BOTTOM", relativeTo = relativeTo,
            relativePoint = "TOP", offsetX = 0, offsetY = 4}
        if not MatchesSavedAnchor(bar.entry.anchorInfo, desired) or bar.entry.isInDefaultPosition ~= false then
            if not bar.canMove then break end
            bar.entry.anchorInfo, bar.entry.isInDefaultPosition = desired, false
            if not transformed[bar.index] then moved = moved + 1 end
        end
        top, relativeTo = nextTop, row.name
    end
    return moved
end

local function RetailStatusBounds(entry, rootIndex, statuses)
    local anchor = entry and entry.anchorInfo
    if not anchor or entry.anchorInfo2 or anchor.relativeTo ~= "UIParent"
        or not PublicLayoutNumber(anchor.offsetX) or not PublicLayoutNumber(anchor.offsetY) then return end
    local frame = rootIndex == statuses.StatusTrackingBar1 and _G.MainStatusTrackingBarContainer
        or rootIndex == statuses.StatusTrackingBar2 and _G.SecondaryStatusTrackingBarContainer
    local width, height = FrameSize(frame, nil, nil)
    if not width or not height then return end
    local scale = ParentScale(frame)
    width, height = width * scale, height * scale
    local screen = {left = 0, bottom = 0, right = UIParent:GetWidth(), top = UIParent:GetHeight()}
    local x, y = PointBase(anchor.relativePoint or anchor.point, screen)
    local px, py = PointFractions(anchor.point)
    return {center = x + anchor.offsetX * scale + (0.5 - px) * width,
        bottom = y + anchor.offsetY * scale - py * height, width = width, height = height}
end

-- A custom Action Bar 1 can follow a default status container into the void
-- below Mainhand. Move the serialized status roots and preserve the link.
local function RebaseRetailStatusChain(layout, rect, sourceDefaults, transformed, priorSource)
    local systems = Enum and Enum.EditModeSystem
    local actions = Enum and Enum.EditModeActionBarSystemIndices
    local statuses = Enum and Enum.EditModeStatusTrackingBarSystemIndices
    if not systems or not actions or not statuses or not systems.ActionBar
        or not systems.StatusTrackingBar or not actions.MainBar then return 0 end

    local priorRows = {}
    if priorSource then
        -- Beta 32 translated default rows into Mainhand before serializing
        -- them as custom. Compare with that placement to detect player edits.
        local projected = DeepCopy(priorSource)
        TransformLayout(projected, rect, ExternallyOwnedSystem)
        for index, entry in ipairs(priorSource.systems or {}) do
            if entry.system == systems.ActionBar and entry.systemIndex ~= nil
                and (entry.systemIndex == actions.Bar2 or entry.systemIndex == actions.Bar3)
                and entry.isInDefaultPosition ~= false and not entry.anchorInfo2 then
                priorRows[entry.systemIndex] = projected.systems[index]
            end
        end
    end

    local main, rootIndex
    local defaultStatus, savedStatus, defaultBars = {}, {}, {}
    for index, entry in ipairs(layout.systems or {}) do
        local anchor = entry.anchorInfo
        if type(anchor) == "table" then
            if entry.system == systems.ActionBar then
                if entry.systemIndex == actions.MainBar and not sourceDefaults[index]
                    and not ExternallyOwnedSystem(entry) then
                    main = entry
                    if anchor.relativeTo == "MainStatusTrackingBarContainer" then
                        rootIndex = statuses.StatusTrackingBar1
                    elseif anchor.relativeTo == "SecondaryStatusTrackingBarContainer" then
                        rootIndex = statuses.StatusTrackingBar2
                    end
                elseif not entry.anchorInfo2 and not ExternallyOwnedSystem(entry)
                    and entry.systemIndex ~= nil and (entry.systemIndex == actions.Bar2 or entry.systemIndex == actions.Bar3) then
                    local prior = priorRows[entry.systemIndex]
                    if prior then
                        local canMove = (entry.isInDefaultPosition == false) == (prior.isInDefaultPosition == false)
                            and MatchesSavedAnchor(anchor, prior.anchorInfo)
                        defaultBars[entry.systemIndex] = {entry = entry, index = index, canMove = canMove}
                    elseif not priorSource and sourceDefaults[index] then
                        defaultBars[entry.systemIndex] = {entry = entry, index = index, canMove = true}
                    end
                end
            elseif entry.system == systems.StatusTrackingBar and not entry.anchorInfo2
                and not ExternallyOwnedSystem(entry) and entry.systemIndex ~= nil then
                savedStatus[entry.systemIndex] = entry
                if sourceDefaults[index] and anchor.relativeTo == "StatusTrackingBarManager" then
                    defaultStatus[entry.systemIndex] = entry
                end
            end
        end
    end

    if priorSource then
        local status = RetailStatusBounds(rootIndex and savedStatus[rootIndex], rootIndex, statuses)
        if not status then return 0 end
        return StackRetailStatusChainBars(main, defaultBars, actions, rect, status, transformed)
    end
    local root = rootIndex and defaultStatus[rootIndex]
    if not root then return 0 end
    local placed, status = PlaceRetailStatus(root, nil, nil, rect)
    if not placed then return 0 end
    local companionIndex = rootIndex == statuses.StatusTrackingBar1
        and statuses.StatusTrackingBar2 or statuses.StatusTrackingBar1
    local companion = defaultStatus[companionIndex]
    local moved = companion and companion ~= root and PlaceRetailStatus(companion, nil, nil, rect) and 2 or 1
    return moved + StackRetailStatusChainBars(main, defaultBars, actions, rect, status, transformed)
end

local function MainAnchorOrigin(layout, mainAnchor)
    local screen = {left=0, bottom=0, right=UIParent:GetWidth(), top=UIParent:GetHeight()}
    local relative = screen
    if mainAnchor.relativeTo ~= nil and mainAnchor.relativeTo ~= "UIParent" then
        -- Forever's default main bar follows MicroMenuContainer. Resolve that
        -- one known serialized relationship, never its stale live screen edges.
        if mainAnchor.relativeTo ~= "MicroMenuContainer" then return end
        local menuSystem = Enum.EditModeSystem.MicroMenu
        local menuAnchor
        for _, entry in ipairs(layout.systems or {}) do
            if menuSystem ~= nil and entry.system == menuSystem then menuAnchor = entry.anchorInfo; break end
        end
        if type(menuAnchor) ~= "table" or (menuAnchor.relativeTo ~= nil and menuAnchor.relativeTo ~= "UIParent")
            or type(menuAnchor.offsetX) ~= "number" or type(menuAnchor.offsetY) ~= "number" then return end
        local menuFrame = _G.MicroMenuContainer
        local width, height = FrameSize(menuFrame, 0, 0)
        if width <= 0 or height <= 0 then return end
        local scale = ParentScale(menuFrame)
        width, height = width * scale, height * scale
        local x, y = PointBase(menuAnchor.relativePoint or menuAnchor.point, screen)
        local px, py = PointFractions(menuAnchor.point)
        local left, bottom = x + menuAnchor.offsetX - px*width, y + menuAnchor.offsetY - py*height
        relative = {left=left, bottom=bottom, right=left+width, top=bottom+height}
    end
    if type(mainAnchor.offsetX) ~= "number" or type(mainAnchor.offsetY) ~= "number" then return end
    local bx, by = PointBase(mainAnchor.relativePoint or mainAnchor.point, relative)
    return bx + mainAnchor.offsetX, by + mainAnchor.offsetY
end

local function ForeverStatusFrame(entry)
    local indices = Enum and Enum.EditModeStatusTrackingBarSystemIndices
    if indices and indices.StatusTrackingBar1 ~= nil and entry.systemIndex == indices.StatusTrackingBar1 then
        return _G.MainStatusTrackingBarContainer
    end
    if indices and indices.StatusTrackingBar2 ~= nil and entry.systemIndex == indices.StatusTrackingBar2 then
        return _G.SecondaryStatusTrackingBarContainer
    end
end

local function PlaceForeverStatus(entry, layout, rect, sourceDefaults, mainAnchor, mainFrame, attachToMain)
    local target = ForeverStatusFrame(entry)
    if not target then return false end
    local ax, ay = MainAnchorOrigin(layout, mainAnchor)
    if not ax then return false end
    local mainWidth, mainHeight = FrameSize(mainFrame, 570, 40)
    local mx, my = PointFractions(mainAnchor.point)
    local mainScale = ParentScale(mainFrame)
    local mainTop = ay + (1 - my) * mainHeight * mainScale
    local gap = 3
    local indices = Enum.EditModeStatusTrackingBarSystemIndices
    if entry.systemIndex == indices.StatusTrackingBar2 then
        for index, primary in ipairs(layout.systems or {}) do
            if sourceDefaults[index] and primary.system == entry.system
                and primary.systemIndex == indices.StatusTrackingBar1 then
                local _, height = FrameSize(_G.MainStatusTrackingBarContainer, 571, 14)
                gap = gap + height * ParentScale(_G.MainStatusTrackingBarContainer) + 4
                break
            end
        end
    end
    local width, height = FrameSize(target, 571, 14)
    local scale = ParentScale(target)
    width, height = width * scale, height * scale
    local bottom = mainTop + gap
    if width > rect.width - 16 or bottom < rect.bottom or bottom + height > rect.top then return false end
    if attachToMain then
        -- The fitter can move MicroMenuContainer and the native main bar with it.
        -- Keep the vertical spacing in Blizzard's saved anchor chain.
        local center = ax + (0.5 - mx) * mainWidth * mainScale
        local x = math.max(rect.left + width / 2 + 8, math.min(rect.right - width / 2 - 8, center))
        entry.anchorInfo = {point = "BOTTOM", relativeTo = "MainActionBar", relativePoint = "TOP",
            offsetX = x - center, offsetY = gap}
    else
        entry.anchorInfo = {point = "BOTTOM", relativeTo = "UIParent", relativePoint = "BOTTOMLEFT",
            offsetX = (rect.left + rect.right) / 2, offsetY = bottom}
    end
    entry.anchorInfo2, entry.isInDefaultPosition = nil, false
    return true
end

local function CenterForeverStatus(layout, rect, placements)
    if not next(placements) then return end
    local systems, actions = Enum.EditModeSystem, Enum.EditModeActionBarSystemIndices
    local main = _G.MainActionBar
    for _, entry in ipairs(layout.systems or {}) do
        local anchor = entry.anchorInfo
        if entry.system == systems.ActionBar and entry.systemIndex == actions.MainBar
            and anchor and anchor.relativeTo == "MicroMenuContainer"
            and not entry.anchorInfo2 and not ExternallyOwnedSystem(entry) then
            local x = MainAnchorOrigin(layout, anchor)
            if not x then return end
            local width = FrameSize(main, 570, 40)
            local px = PointFractions(anchor.point)
            local center = x + (0.5 - px) * width * ParentScale(main)
            -- Fit can move the menu and action bar as a group. Center only
            -- the status anchors we generated, retaining their vertical chain.
            for _, statusAnchor in ipairs(placements) do
                statusAnchor.offsetX = (rect.left + rect.right) / 2 - center
            end
            return
        end
    end
end

local function RefineForeverSecondaryBars(layout, rect, sourceDefaults, mainAnchor, mainFrame, statusHeight, attachToMain)
    local indices = Enum and Enum.EditModeActionBarSystemIndices
    local actionSystem = Enum and Enum.EditModeSystem and Enum.EditModeSystem.ActionBar
    if not Offhand.isForever or not indices or not actionSystem then return 0 end
    -- Serialize distinct rows above the main bar and its status containers.
    local ax, ay = MainAnchorOrigin(layout, mainAnchor)
    if not ax then return 0 end
    local mw, mh = FrameSize(mainFrame, 570, 40)
    local ms = ParentScale(mainFrame)
    local mx, my = PointFractions(mainAnchor.point)
    local mainLeft = ax - mx * mw * ms
    local center = mainLeft + mw * ms / 2
    local mainTop = ay + (1 - my) * mh * ms
    local bottom = mainTop + statusHeight + 8
    local refined, firstRowRight, firstRowBottom = 0
    for _, spec in ipairs({
        {systemIndex=indices.Bar2, frame=_G.MultiBarBottomLeft},
        {systemIndex=indices.Bar3, frame=_G.MultiBarBottomRight},
    }) do
        for index, entry in ipairs(layout.systems or {}) do
            if spec.systemIndex ~= nil and sourceDefaults[index]
                and entry.system == actionSystem and entry.systemIndex == spec.systemIndex then
                local width, height = FrameSize(spec.frame, 454, 35)
                local scale = ParentScale(spec.frame)
                width, height = width * scale, height * scale
                if width <= rect.width - 24 then
                    local x = math.max(rect.left + width/2 + 12,
                        math.min(rect.right - width/2 - 12, center))
                    local y = bottom
                    local anchor = entry.anchorInfo
                    local stockOffset = anchor and anchor.bottomBarOffsetX
                    if type(stockOffset) == "number" then
                        local left = mainLeft + stockOffset
                        if left >= rect.left + 12 and left + width <= rect.right - 12 then
                            x = left + width / 2
                            -- Forever places Bar 3 alongside Bar 2 when the
                            -- preset excludes it from the bottom stack height.
                            if anchor.bottomBarExcludeFromStackIncrement and firstRowRight
                                and left >= firstRowRight + 4 then y = firstRowBottom end
                        end
                    end
                    if y + height <= rect.top - 12 then
                        -- ApplySystemAnchor divides serialized offsets by the bar's
                        -- local scale. Store offsets in UIParent units once.
                        if attachToMain then
                            entry.anchorInfo = {point="BOTTOM", relativeTo="MainActionBar", relativePoint="TOP",
                                offsetX=x - center, offsetY=y - mainTop}
                        else
                            entry.anchorInfo = {point="BOTTOM", relativeTo="UIParent", relativePoint="BOTTOMLEFT",
                                offsetX=x, offsetY=y}
                        end
                        entry.anchorInfo2 = nil
                        entry.isInDefaultPosition = false
                        firstRowRight, firstRowBottom = x + width / 2, y
                        bottom = math.max(bottom, y + height + 8)
                        refined = refined + 1
                    end
                end
                break
            end
        end
    end
    return refined, refined > 0 and (bottom - ay) or nil
end

local function RefineForeverRightBars(layout, rect, sourceDefaults, targetSizes)
    local indices = Enum and Enum.EditModeActionBarSystemIndices
    local system = Enum and Enum.EditModeSystem and Enum.EditModeSystem.ActionBar
    if not Offhand.isForever or not indices or system == nil then return 0 end
    local stockX, stockY = _G.RIGHT_ACTION_BAR_DEFAULT_OFFSET_X, _G.RIGHT_ACTION_BAR_DEFAULT_OFFSET_Y
    local padding = tonumber(_G.RIGHT_ACTION_BAR_DEFAULT_PADDING_X) or 0
    local right, refined = rect.right + (tonumber(stockX) or -12), 0
    local gap = type(stockX) == "number" and math.max(0, 5 - padding) or 8
    local screen = {left = 0, bottom = 0, right = UIParent:GetWidth(), top = UIParent:GetHeight()}
    for _, spec in ipairs({
        {index = indices.RightBar1, frame = _G.MultiBarRight},
        {index = indices.RightBar2, frame = _G.MultiBarLeft},
    }) do
        for index, entry in ipairs(layout.systems or {}) do
            if spec.index ~= nil and sourceDefaults[index] and entry.system == system
                and entry.systemIndex == spec.index and type(entry.anchorInfo) == "table" then
                local width, height = FrameSize(spec.frame, 40, 480)
                local scale = ParentScale(spec.frame)
                width, height = width * scale, height * scale
                local size = targetSizes and targetSizes[spec.index]
                if size then width, height = size.width, size.height end
                if right - width >= rect.left + 12 and height <= rect.height - 24 then
                    local _, y = PointBase(entry.anchorInfo.relativePoint or entry.anchorInfo.point, screen)
                    y = y + (tonumber(entry.anchorInfo.offsetY) or 0)
                    if type(stockY) == "number" then y = (rect.bottom + rect.top) / 2 + stockY end
                    y = math.max(rect.bottom + height / 2 + 12, math.min(y, rect.top - height / 2 - 12))
                    entry.anchorInfo = {point = "RIGHT", relativeTo = "UIParent", relativePoint = "BOTTOMLEFT",
                        offsetX = right, offsetY = y}
                    entry.anchorInfo2, entry.isInDefaultPosition = nil, false
                    right, refined = right - width - gap, refined + 1
                end
                break
            end
        end
    end
    return refined
end

local function RefineStandardHUDLayout(layout, rect, sourceDefaults, controllerLayout, foreverStatus)
    -- The native Gamepad preset has GamepadMainActionBar instead of keyboard
    -- ActionBar MainBar. Its manager-relative status bars must be handled
    -- before any keyboard-action-bar prerequisites or early returns.
    if controllerLayout then return RefineGamepadStatusBars(layout, rect, sourceDefaults) end
    local refined = RefineForeverRightBars(layout, rect, sourceDefaults)
    local systems = Enum and Enum.EditModeSystem
    local indices = Enum and Enum.EditModeActionBarSystemIndices
    if type(systems) ~= "table" or type(indices) ~= "table" then return refined end
    local actionSystem = systems.ActionBar
    local statusSystem = systems.StatusTrackingBar
    local statusIndices = Enum.EditModeStatusTrackingBarSystemIndices
    local foreverContainers = Offhand.isForever and _G.MainStatusTrackingBarContainer
        and statusIndices and statusIndices.StatusTrackingBar1 ~= nil
    local extraSystem = systems.ExtraAbilities or systems.ExtraAbility
    local vehicleSystem = systems.VehicleLeaveButton or systems.VehicleExitButton
    local encounterSystem = systems.EncounterBar
    local castSystem = systems.CastBar
    local lossOfControlSystem = systems.LossOfControl or systems.LossOfControlFrame
    local minimapSystem = systems.Minimap
    local buffSystem = FirstEnumValue(systems,
        { "BuffFrame", "BuffsAndDebuffs", "AuraFrame" })
    local damageMeterSystem = FirstEnumValue(systems,
        { "DamageMeter", "DamageMeterFrame" })
    local mainIndex = indices.MainBar
    -- ClassBar is not a safe stance fallback on Forever: it can identify the
    -- empty MultiCast/Totem preview, whose native tooltip rejects a nil spell.
    local stanceIndex = indices.StanceBar or indices.Stance
    local petIndex = indices.PetActionBar or indices.PetBar
    local possessIndex = indices.PossessActionBar or indices.PossessBar
    if actionSystem == nil or mainIndex == nil then return refined end

    local nativeForeverStatus = false
    if foreverContainers then
        for index, entry in ipairs(layout.systems or {}) do
            if sourceDefaults[index] and entry.system == statusSystem and ForeverStatusFrame(entry) then
                nativeForeverStatus = true
                break
            end
        end
    end
    local mainAnchor, lossOfControlAnchor, attachToMain
    for index, entry in ipairs(layout.systems or {}) do
        if (sourceDefaults[index] or nativeForeverStatus) and entry.system == actionSystem
            and entry.systemIndex == mainIndex and type(entry.anchorInfo) == "table" then
            mainAnchor = entry.anchorInfo
            attachToMain = nativeForeverStatus and _G.MainActionBar and not ExternallyOwnedSystem(entry)
        elseif sourceDefaults[index] and lossOfControlSystem ~= nil
            and entry.system == lossOfControlSystem and type(entry.anchorInfo) == "table" then
            lossOfControlAnchor = entry.anchorInfo
        end
    end
    if not mainAnchor then return refined end

    local mainFrame = _G.MainActionBar or _G.MainMenuBar
    local mainWidth, mainHeight = FrameSize(mainFrame, 1390, 50)
    local mainPX, mainPY = PointFractions(FramePoint(mainFrame, mainAnchor.point))
    local mainLeft = -(mainWidth * mainPX)
    local mainBottom = -(mainHeight * mainPY)
    local mainRight, mainTop = mainLeft + mainWidth, mainBottom + mainHeight
    local mainScreenLeft = FrameEdge(mainFrame, "GetLeft")
    local mainReferenceX = mainScreenLeft and (mainScreenLeft + mainWidth * mainPX) or nil
    local actionLeft = FrameEdge(_G.ActionButton1, "GetLeft") or mainScreenLeft
    local bagRight
    for _, name in ipairs({
        "MainMenuBarBackpackButton", "BagsBar", "MicroButtonAndBagsBar", "MainMenuBar",
    }) do
        bagRight = FrameEdge(_G[name], "GetRight")
        if bagRight then break end
    end
    local hudLeft = mainReferenceX and actionLeft and (actionLeft - mainReferenceX) or mainLeft
    local hudRight = mainReferenceX and bagRight and (bagRight - mainReferenceX) or mainRight
    if Offhand.isRetail then
        -- Retail's bags are a separate corner system. Use serialized main-bar
        -- geometry for default siblings, not stale live button or bag edges.
        hudLeft, hudRight = mainLeft, mainRight
    end
    local statusFrame = _G.StatusTrackingBarManager or _G.MainMenuExpBar
    local statusWidth, statusHeight = FrameSize(statusFrame, mainWidth, 14)
    if foreverContainers then
        statusHeight = 0
        for index, entry in ipairs(layout.systems or {}) do
            local target = entry.system == statusSystem and sourceDefaults[index] and ForeverStatusFrame(entry)
            if target then
                local _, height = FrameSize(target, 571, 14)
                statusHeight = statusHeight + height * ParentScale(target) + 4
            end
        end
    end
    local stanceFrame = _G.StanceBar or _G.ShapeshiftBarFrame
    local _, stanceHeight = FrameSize(stanceFrame, 252, 36)
    local petFrame = _G.PetActionBar or _G.PetActionBarFrame
    local vehicleFrame = _G.MainMenuBarVehicleLeaveButton or _G.VehicleExitButton
    local extraFrame = _G.ExtraAbilityContainer or _G.ExtraAbilityBar
    local possessFrame = _G.PossessActionBar or _G.PossessBarFrame
    local lossOfControlFrame = _G.LossOfControlFrame
    local encounterFrame = _G.EncounterBar or _G.UIWidgetPowerBarContainerFrame
    local castFrame = _G.PlayerCastingBarFrame or _G.CastingBarFrame
    local stanceBottom = mainTop + statusHeight + 8
    local secondaryLift = 0
    local secondaryRefined, nextRow = RefineForeverSecondaryBars(
        layout, rect, sourceDefaults, mainAnchor, mainFrame, statusHeight, attachToMain)
    refined = refined + secondaryRefined
    if nextRow then
        secondaryLift = math.max(0, nextRow - stanceBottom)
        stanceBottom = stanceBottom + secondaryLift
    end

    for index, entry in ipairs(layout.systems or {}) do
        if sourceDefaults[index] then
            if statusSystem ~= nil and entry.system == statusSystem then
                -- Classic default bars move together with the native artwork
                -- root. Preserve the source XP-to-manager relationship instead
                -- of deriving a child offset from the action-bar/manager sizes.
                local nativeClassic = not Offhand.isRetail and not Offhand.isForever
                    and mainAnchor.relativeTo == "MainMenuBarArtFrame"
                -- Keyboard layouts align the complete XP/reputation bar
                -- with the main/bag bar, not merely Action Button 1.
                if Offhand.isRetail then
                    if PlaceRetailStatus(entry, mainAnchor, mainFrame, rect) then refined = refined + 1 end
                elseif foreverContainers then
                    if PlaceForeverStatus(entry, layout, rect, sourceDefaults, mainAnchor, mainFrame, attachToMain) then
                        refined = refined + 1
                        if attachToMain then foreverStatus[#foreverStatus + 1] = entry.anchorInfo end
                    end
                elseif not nativeClassic and PlaceFromMainAnchor(entry, mainAnchor, statusFrame,
                    mainWidth, 14, hudRight - statusWidth, mainTop + 3) then
                    refined = refined + 1
                end
            elseif stanceIndex ~= nil and entry.system == actionSystem
                and entry.systemIndex == stanceIndex then
                if PlaceFromMainAnchor(entry, mainAnchor, stanceFrame,
                    252, 36, hudLeft, stanceBottom) then
                    refined = refined + 1
                end
            elseif petIndex ~= nil and entry.system == actionSystem
                and entry.systemIndex == petIndex then
                if PlaceFromMainAnchor(entry, mainAnchor, petFrame,
                    400, 36, hudLeft, stanceBottom) then
                    refined = refined + 1
                end
            elseif extraSystem ~= nil and entry.system == extraSystem then
                local extraWidth = FrameSize(extraFrame, 256, 80)
                if PlaceFromMainAnchor(entry, mainAnchor, extraFrame,
                    256, 80, (mainLeft + mainRight - extraWidth) / 2,
                    mainTop + statusHeight + 18 + secondaryLift) then
                    refined = refined + 1
                end
            elseif vehicleSystem ~= nil and entry.system == vehicleSystem then
                if PlaceFromMainAnchor(entry, mainAnchor, vehicleFrame,
                    52, 52, hudLeft, stanceBottom + stanceHeight + 8) then
                    refined = refined + 1
                end
            elseif castSystem ~= nil and entry.system == castSystem then
                local castWidth = FrameSize(castFrame, 208, 11)
                if PlaceFromMainAnchor(entry, mainAnchor, castFrame,
                    208, 11, (mainLeft + mainRight - castWidth) / 2,
                    stanceBottom + stanceHeight + 16) then
                    refined = refined + 1
                end
            elseif possessIndex ~= nil and entry.system == actionSystem
                and entry.systemIndex == possessIndex then
                if PlaceFromMainAnchor(entry, mainAnchor, possessFrame,
                    400, 36, hudLeft, mainTop + statusHeight + 8 + secondaryLift) then
                    refined = refined + 1
                end
            elseif encounterSystem ~= nil and entry.system == encounterSystem
                and lossOfControlAnchor then
                local locWidth, locHeight = FrameSize(lossOfControlFrame, 300, 90)
                local locPX, locPY = PointFractions(FramePoint(lossOfControlFrame,
                    lossOfControlAnchor.point))
                local locLeft, locBottom = -(locWidth * locPX), -(locHeight * locPY)
                local encounterWidth = FrameSize(encounterFrame, 280, 40)
                if PlaceFromMainAnchor(entry, lossOfControlAnchor, encounterFrame,
                    280, 40, locLeft + (locWidth - encounterWidth) / 2,
                    locBottom + locHeight + 8) then
                    refined = refined + 1
                end
            elseif not Offhand.isForever
                and ((buffSystem ~= nil and entry.system == buffSystem)
                    or (damageMeterSystem ~= nil and entry.system == damageMeterSystem))
                and type(entry.anchorInfo) == "table"
                and type(entry.anchorInfo.offsetY) == "number" then
                -- Retain the existing inset on other clients. Forever's
                -- translated preset keeps these systems at its stock edges.
                entry.anchorInfo.offsetY = entry.anchorInfo.offsetY - 96
                entry.isInDefaultPosition = false
                refined = refined + 1
            elseif not Offhand.isForever and minimapSystem ~= nil and entry.system == minimapSystem
                and type(entry.anchorInfo) == "table"
                and entry.anchorInfo.relativeTo == "UIParent"
                and type(entry.anchorInfo.offsetY) == "number" then
                -- BuffFrame is often system-relative
                -- to MinimapCluster, so one inset lowers both without breaking
                -- their native relationship or rewriting a customized source.
                entry.anchorInfo.offsetY = entry.anchorInfo.offsetY - 64
                entry.isInDefaultPosition = false
                refined = refined + 1
            end
        end
    end
    return refined
end

-- Match by system ID, since the saved row need not use preset order. Never
-- infer a missing partner, or treat one edited anchor as a stock pair.
local Bottom = {}
function Bottom.Pair(layout, default)
    local unit = Enum and Enum.EditModeSystem and Enum.EditModeSystem.UnitFrame
    local indices = Enum and Enum.EditModeUnitFrameSystemIndices
    if not unit or not indices or not indices.Player or not indices.Target then return end
    local pair = {}
    for _, entry in ipairs(layout.systems or {}) do
        local id = entry.systemIndex
        if entry.system == unit and (id == indices.Player or id == indices.Target) then
            local slot = id == indices.Player and 1 or 2
            local a = entry.anchorInfo
            if pair[slot] or entry.anchorInfo2 or entry.isInDefaultPosition ~= default
                or type(a) ~= "table" or a.relativeTo ~= "UIParent" or a.relativePoint ~= "BOTTOM"
                or a.point ~= (slot == 1 and "BOTTOMRIGHT" or "BOTTOMLEFT")
                or not PublicLayoutNumber(a.offsetX) or not PublicLayoutNumber(a.offsetY) then return end
            pair[slot] = entry
        end
    end
    if pair[1] and pair[2] then return pair end
end

function Bottom.Matches(pair, expected)
    return pair and expected and MatchesSavedAnchor(pair[1].anchorInfo, expected[1].anchorInfo)
        and MatchesSavedAnchor(pair[2].anchorInfo, expected[2].anchorInfo)
end

-- The replacement HUD owns the live frames. Its hidden Blizzard fallback
-- still needs the same translation as the bottom action bar in our copy.
function Bottom.Project(layout, source, rect)
    if math.abs((rect.left + rect.right - UIParent:GetWidth()) / 2) < .01
        and math.abs(rect.bottom) < .01 then return end
    local defaults = Bottom.Pair(source, true)
    if not defaults then return end
    local pair = Bottom.Pair(layout, true)
    if Bottom.Matches(pair, defaults) then
        TransformLayout({systems=pair}, rect)
        return pair
    end
end

-- Blizzard reuses the same saved offsets when the addon is disabled. Only
-- convert the distance between the two bottom centers, never Modern's own
-- spacing. Ignore a stale observed scale if another owner changed UIParent.
local function NativeBottomShift(rect)
    local viewport = Offhand.Viewport
    local original, applied = viewport and viewport.originalScale, viewport and viewport.appliedScale
    if not PublicLayoutNumber(original) or original <= 0 or not PublicLayoutNumber(applied)
        or applied <= 0 or not UIParent.GetScale then return end
    local current = UIParent:GetScale()
    if not PublicLayoutNumber(current) or math.abs(current - applied) >= .00001
        or math.abs(current - original) < .00001 then return end
    local ratio = current / original
    return {x = (rect.left + rect.right - UIParent:GetWidth()) / 2 * ratio, y = rect.bottom * ratio}
end

local function BottomAnchor(entry, shift)
    local a = DeepCopy(entry.anchorInfo)
    a.offsetX, a.offsetY = a.offsetX + shift.x, a.offsetY + shift.y
    return a
end

-- Only the Modern micro menu drives the snapped action bar. A detached
-- bar, a custom menu or a menu managed by another addon stays untouched.
local function MenuRoot(layout)
    local systems, bars = Enum.EditModeSystem, Enum.EditModeActionBarSystemIndices
    if not systems.MicroMenu or not bars or bars.MainBar == nil then return end
    local menu, snapped
    for _, entry in ipairs(layout.systems or {}) do
        local a = entry.anchorInfo
        if entry.system == systems.MicroMenu then
            if menu or entry.anchorInfo2 or not a or a.relativeTo ~= "UIParent"
                or a.relativePoint ~= "BOTTOM" or a.point ~= "BOTTOM"
                or not PublicLayoutNumber(a.offsetX) or not PublicLayoutNumber(a.offsetY)
                or ExternallyOwnedSystem(entry) then return end
            menu = entry
        elseif entry.system == systems.ActionBar and entry.systemIndex == bars.MainBar then
            if snapped or not a or a.relativeTo ~= "MicroMenuContainer" or entry.anchorInfo2
                or ExternallyOwnedSystem(entry) then return end
            snapped = a
        end
    end
    if snapped then return menu, snapped end
end

function Bottom.Save(layout, source, rect, alternate, previous)
    local shift = NativeBottomShift(rect)
    if not shift then return end
    local pair, defaults = Bottom.Pair(layout, false), Bottom.Pair(source, true)
    if not pair or not defaults then return end
    local live = {x = (rect.left + rect.right - UIParent:GetWidth()) / 2, y = rect.bottom}
    for i = 1, 2 do
        if not MatchesSavedAnchor(pair[i].anchorInfo, BottomAnchor(defaults[i], live)) then return end
    end
    for i = 1, 2 do pair[i].anchorInfo = BottomAnchor(defaults[i], shift) end
    local menu, base = MenuRoot(layout), MenuRoot(source)
    if not alternate and menu and base and menu.isInDefaultPosition == false then
        if MatchesSavedAnchor(menu.anchorInfo, BottomAnchor(base, live)) then
            menu.anchorInfo = BottomAnchor(base, shift)
            shift.menu = true
        elseif type(previous) == "table" and previous.menu
            and MatchesSavedAnchor(menu.anchorInfo, BottomAnchor(base, shift)) then
            shift.menu = true
        end
    end
    return shift
end

-- The layout identity still describes the live geometry. Only the verified
-- native rows below were serialized at the pre-Offhand scale.
function Bottom.Defaults(layout, source, shift)
    if type(shift) ~= "table" or not PublicLayoutNumber(shift.x) or not PublicLayoutNumber(shift.y) then return end
    local pair, defaults = Bottom.Pair(layout, false), Bottom.Pair(source, true)
    local result = {}
    if pair and defaults and MatchesSavedAnchor(pair[1].anchorInfo, BottomAnchor(defaults[1], shift))
        and MatchesSavedAnchor(pair[2].anchorInfo, BottomAnchor(defaults[2], shift)) then
        for i = 1, 2 do result[pair[i]] = defaults[i].anchorInfo end
    end
    if shift.menu then
        local menu, base = MenuRoot(layout), MenuRoot(source)
        if menu and base and menu.isInDefaultPosition == false
            and MatchesSavedAnchor(menu.anchorInfo, BottomAnchor(base, shift)) then
            result[menu] = base.anchorInfo
        end
    end
    return result
end

function Bottom.IsProjected(layout, source, rect)
    local defaults = Bottom.Pair(source, true)
    if not defaults then return false end
    local projected = DeepCopy(defaults)
    TransformLayout({systems=projected}, rect)
    local shift = NativeBottomShift(rect)
    if shift then
        for i = 1, 2 do projected[i].anchorInfo = BottomAnchor(defaults[i], shift) end
    end
    return Bottom.Matches(Bottom.Pair(layout, false), projected)
end

local function RepairGeneratedForeverStatus(layout, source, rect, foreverStatus)
    local systems = Enum and Enum.EditModeSystem
    local actions = Enum and Enum.EditModeActionBarSystemIndices
    local indices = Enum and Enum.EditModeStatusTrackingBarSystemIndices
    local main = _G.MainActionBar
    if not main or not systems or not systems.StatusTrackingBar or not actions or actions.MainBar == nil
        or not indices or indices.StatusTrackingBar1 == nil then return 0 end

    local mainAnchor
    for _, entry in ipairs(layout.systems or {}) do
        if entry.system == systems.ActionBar and entry.systemIndex == actions.MainBar
            and not entry.anchorInfo2 and not ExternallyOwnedSystem(entry) then mainAnchor = entry.anchorInfo; break end
    end
    if type(mainAnchor) ~= "table" then return 0 end
    local x, y = MainAnchorOrigin(layout, mainAnchor)
    if not x then return 0 end
    local width, height = FrameSize(main, 570, 40)
    local scale = ParentScale(main)
    width, height = width * scale, height * scale
    local pointX, pointY = PointFractions(mainAnchor.point)
    local left, bottom = x - pointX * width, y - pointY * height

    -- Reproduce the absolute anchors Beta 32 generated before fitting the
    -- main bar. A default source alone cannot identify a saved player edit.
    local projected = DeepCopy(source)
    TransformLayout(projected, rect, ExternallyOwnedSystem)
    local sourceDefaults, priorStatus, priorMain = {}, {}, nil
    for index, entry in ipairs(source.systems or {}) do
        if entry.system == systems.ActionBar and entry.systemIndex == actions.MainBar and not entry.anchorInfo2 then
            priorMain = projected.systems[index].anchorInfo
        elseif entry.system == systems.StatusTrackingBar and entry.systemIndex ~= nil
            and entry.isInDefaultPosition ~= false and not ExternallyOwnedSystem(entry) then
            sourceDefaults[index] = true
        end
    end
    if type(priorMain) ~= "table" then return 0 end
    for index, entry in ipairs(projected.systems or {}) do
        if sourceDefaults[index] and PlaceForeverStatus(entry, projected, rect, sourceDefaults, priorMain, main, false) then
            priorStatus[entry.systemIndex] = entry.anchorInfo
        end
    end

    local absolute, relative, overlap = {}, {}, false
    local priorXP = priorStatus[indices.StatusTrackingBar1]
    local narrowTrack = mainAnchor.relativeTo == "MicroMenuContainer" and priorXP
        and math.abs((rect.left + rect.right) / 2 - (left + width / 2)) > 0.1
    for index, entry in ipairs(layout.systems or {}) do
        local target = entry.system == systems.StatusTrackingBar and ForeverStatusFrame(entry)
        local anchor, prior = entry.anchorInfo, priorStatus[entry.systemIndex]
        if target and entry.isInDefaultPosition == false and not entry.anchorInfo2 and not ExternallyOwnedSystem(entry)
            and prior then
            if MatchesSavedAnchor(anchor, prior) then
                local w, h = FrameSize(target, 571, 14)
                local statusScale = ParentScale(target)
                local halfWidth = w * statusScale / 2
                absolute[entry.systemIndex] = index
                overlap = overlap or (anchor.offsetY < bottom + height - 0.01
                    and anchor.offsetY + h * statusScale > bottom + 0.01
                    and anchor.offsetX - halfWidth < left + width - 0.01
                    and anchor.offsetX + halfWidth > left + 0.01)
            elseif narrowTrack and MatchesSavedAnchor(anchor, {point = "BOTTOM",
                relativeTo = "MainActionBar", relativePoint = "TOP",
                offsetX = 0, offsetY = prior.offsetY - priorXP.offsetY + 3}) then
                -- An earlier generator centered the stock track on only the
                -- Action Bar 1 buttons. Keep its vertical attachment.
                relative[entry.systemIndex] = index
            end
        end
    end
    local primary = indices.StatusTrackingBar1
    local candidates = overlap and absolute[primary] and absolute or relative
    local xp = candidates[primary]
    if not xp then return 0 end
    local defaults = {[xp] = true}
    if not PlaceForeverStatus(layout.systems[xp], layout, rect, defaults, mainAnchor, main, true) then return 0 end
    foreverStatus[#foreverStatus + 1] = layout.systems[xp].anchorInfo
    local secondary = candidates[indices.StatusTrackingBar2]
    if secondary and PlaceForeverStatus(layout.systems[secondary], layout, rect, defaults, mainAnchor, main, true) then
        foreverStatus[#foreverStatus + 1] = layout.systems[secondary].anchorInfo
        return 2
    end
    return 1
end

-- Fit only the generated copy. Resolve serialized dependencies instead of using
-- the live positions of a different active layout or detaching snapped children.
local function FitNativeHUDLayout(layout, rect, sourceDefaults, workspaceChatSystem)
    local manager = _G.EditModeManagerFrame
    if (not Offhand.isForever and not Offhand.isRetail) or not manager
        or type(manager.GetRegisteredSystemFrame) ~= "function" then return 0, 0, "unavailable" end
    local screen = {left = 0, bottom = 0, right = UIParent:GetWidth(), top = UIParent:GetHeight()}
    local uiScale = UIParent:GetEffectiveScale()
    if not PublicLayoutNumber(uiScale) or uiScale <= 0 or not PublicLayoutNumber(screen.right) or screen.right <= 0
        or not PublicLayoutNumber(screen.top) or screen.top <= 0 then return 0, 0, "unavailable" end
    local records, names = {}, {}
    local systems, actions = Enum and Enum.EditModeSystem, Enum and Enum.EditModeActionBarSystemIndices
    for index, entry in ipairs(layout.systems or {}) do
        local record = {entry = entry, index = index, blocked = ExternallyOwnedSystem(entry)
            or (workspaceChatSystem ~= nil and entry.system == workspaceChatSystem)}
        records[index] = record
        if Offhand.isForever and systems and actions and actions.ClassBar ~= nil
            and entry.system == systems.ActionBar and entry.systemIndex == actions.ClassBar then record.blocked = true end
        local ok, frame = pcall(manager.GetRegisteredSystemFrame, manager, entry.system, entry.systemIndex)
        if ok and frame and not (frame.IsForbidden and frame:IsForbidden()) then
            local read, width, height, scale, name = pcall(function()
                return frame:GetWidth(), frame:GetHeight(), frame:GetEffectiveScale(), frame:GetName()
            end)
            if read and PublicLayoutNumber(width) and PublicLayoutNumber(height) and PublicLayoutNumber(scale)
                and width > 0 and height > 0 and scale > 0 then
                record.width, record.height = width * scale / uiScale, height * scale / uiScale
            end
            if read and type(name) == "string" and not (issecretvalue and issecretvalue(name)) then
                record.name = name
                if names[name] ~= nil then
                    if names[name] then names[name].blocked = true end
                    names[name], record.blocked = false, true
                else names[name] = record end
            end
        end
    end
    local function Resolve(record, visiting)
        if record.bounds then return record.bounds end
        if not record.width or visiting[record] then return end
        visiting[record] = true
        local function Anchor(info)
            if type(info) ~= "table" or not PublicLayoutNumber(info.offsetX) or not PublicLayoutNumber(info.offsetY) then return end
            for _, key in ipairs({"point", "relativePoint", "relativeTo"}) do
                local value = info[key]
                if value ~= nil and ((issecretvalue and issecretvalue(value)) or type(value) ~= "string") then return end
            end
            local relative, parent = screen, nil
            if info.relativeTo ~= nil and info.relativeTo ~= "UIParent" then
                parent = names[info.relativeTo]
                relative = parent and Resolve(parent, visiting)
                if not relative then return end
            end
            local x, y = PointBase(info.relativePoint or info.point, relative)
            return {x = x + info.offsetX, y = y + info.offsetY, parent = parent,
                px = select(1, PointFractions(info.point)), py = select(2, PointFractions(info.point))}
        end
        local first, second = Anchor(record.entry.anchorInfo), nil
        if record.entry.anchorInfo2 then second = Anchor(record.entry.anchorInfo2) end
        visiting[record] = nil
        if not first or (record.entry.anchorInfo2 and not second) or (second and second.parent ~= first.parent) then return end
        local width, height = record.width, record.height
        if second then
            if second.px ~= first.px then width = (second.x - first.x) / (second.px - first.px) end
            if second.py ~= first.py then height = (second.y - first.y) / (second.py - first.py) end
        end
        if not PublicLayoutNumber(width) or not PublicLayoutNumber(height) or width <= 0 or height <= 0 then return end
        local left, bottom = first.x - first.px * width, first.y - first.py * height
        record.root = first.parent and first.parent.root or record
        record.bounds = {left = left, bottom = bottom, right = left + width, top = bottom + height}
        return record.bounds
    end
    local groups, skipped = {}, 0
    for _, record in ipairs(records) do
        local bounds = Resolve(record, {})
        if bounds then
            local group = groups[record.root]
            if not group then group = {left = bounds.left, bottom = bounds.bottom, right = bounds.right, top = bounds.top, records = {}}; groups[record.root] = group end
            group.records[#group.records + 1] = record
            group.blocked = group.blocked or record.blocked
            group.left, group.bottom = math.min(group.left, bounds.left), math.min(group.bottom, bounds.bottom)
            group.right, group.top = math.max(group.right, bounds.right), math.max(group.top, bounds.top)
        elseif not record.blocked then skipped = skipped + 1 end
    end
    -- An unresolved snapped child must not be moved indirectly with its parent.
    for _, record in ipairs(records) do
        if not record.bounds then
            for _, key in ipairs({"anchorInfo", "anchorInfo2"}) do
                local info = record.entry[key]
                local relative = type(info) == "table" and info.relativeTo
                local parent = type(relative) == "string" and not (issecretvalue and issecretvalue(relative)) and names[relative]
                local group = parent and parent.root and groups[parent.root]
                if group then group.blocked = true end
            end
        end
    end
    local fitted = 0
    for root, group in pairs(groups) do
        if not group.blocked then
            local width, height = group.right - group.left, group.top - group.bottom
            local first, second = root.entry.anchorInfo, root.entry.anchorInfo2
            -- A standalone stretched system (for example XP) can fit by moving
            -- its two anchors. Never resize bars or a snapped group by guessing.
            local stretchX, stretchY = false, false
            if #group.records == 1 and second then
                local ax, ay = PointFractions(first.point)
                local bx, by = PointFractions(second.point)
                stretchX, stretchY = width > rect.width + 0.01 and ax ~= bx, height > rect.height + 0.01 and ay ~= by
                if stretchX then width = rect.width end
                if stretchY then height = rect.height end
            end
            if width <= rect.width + 0.01 and height <= rect.height + 0.01 then
                local desiredLeft, desiredBottom = group.left, group.bottom
                if not (sourceDefaults and sourceDefaults[root.index]) then
                    -- Keep in-Mainhand edits exactly. Project outlying custom
                    -- groups proportionally before clamping, so several bars
                    -- do not all collapse onto the same screen edge.
                    -- Persisted native anchors and physical-to-UI conversion
                    -- differ by tiny rounding errors at a display boundary.
                    -- Use the same epsilon as the eventual write threshold.
                    if group.left < rect.left - 0.01 or group.right > rect.right + 0.01 then
                        desiredLeft = rect.left + group.left / screen.right * rect.width
                    end
                    if group.bottom < rect.bottom - 0.01 or group.top > rect.top + 0.01 then
                        desiredBottom = rect.bottom + group.bottom / screen.top * rect.height
                    end
                end
                local left = math.max(rect.left, math.min(desiredLeft, rect.right - width))
                local bottom = math.max(rect.bottom, math.min(desiredBottom, rect.top - height))
                local dx, dy = left - group.left, bottom - group.bottom
                if math.abs(dx) > 0.01 or math.abs(dy) > 0.01 or stretchX or stretchY then
                    for _, info in ipairs({first, second}) do
                        local sx, sy = PointBase(info.relativePoint or info.point, screen)
                        local px, py = PointFractions(info.point)
                        info.offsetX = stretchX and (left + px * width - sx) or (info.offsetX + dx)
                        info.offsetY = stretchY and (bottom + py * height - sy) or (info.offsetY + dy)
                    end
                    root.entry.isInDefaultPosition = false
                    fitted = fitted + 1
                end
            else skipped = skipped + #group.records end
        elseif group.left < rect.left - 0.01 or group.right > rect.right + 0.01
            or group.bottom < rect.bottom - 0.01 or group.top > rect.top + 0.01 then
            for _, record in ipairs(group.records) do if not record.blocked then skipped = skipped + 1 end end
        end
    end
    return fitted, skipped, skipped > 0 and "partial" or "complete"
end

local function AnchorInfoMatches(actual, expected)
    if type(actual) ~= "table" or type(expected) ~= "table" then return actual == expected end
    if actual.point ~= expected.point or actual.relativePoint ~= expected.relativePoint
        or (actual.relativeTo or "UIParent") ~= (expected.relativeTo or "UIParent") then
        return false
    end
    if not PublicLayoutNumber(actual.offsetX) or not PublicLayoutNumber(expected.offsetX)
        or not PublicLayoutNumber(actual.offsetY) or not PublicLayoutNumber(expected.offsetY) then
        return false
    end
    local function Close(a, b)
        if math.abs(a - b) <= 0.01 then return true end
        local persisted = tonumber(("%.1f"):format(b))
        return persisted ~= nil and math.abs(a - persisted) <= 0.001
    end
    return Close(actual.offsetX, expected.offsetX) and Close(actual.offsetY, expected.offsetY)
end

local function EntryAnchorsMatch(entry, candidate)
    if type(entry) ~= "table" or type(candidate) ~= "table" then return false end
    if not AnchorInfoMatches(entry.anchorInfo, candidate.anchorInfo) then return false end
    if entry.anchorInfo2 or candidate.anchorInfo2 then
        return AnchorInfoMatches(entry.anchorInfo2, candidate.anchorInfo2)
    end
    return true
end

-- Forever's keyboard preset owns the bottom stack. Blizzard recalculates it
-- from MainActionBar as rows appear and disappear. Persisting the temporary
-- offsets drops the preset's second-column and no-increment stack hints.
local function UsesModernStack(source)
    if not Offhand.isForever or not _G.ACTION_BARS_RELATIVE_TO_BASE_POSITIONING then return false end
    local s, bars = Enum.EditModeSystem, Enum.EditModeActionBarSystemIndices
    if not s or not bars or not s.MicroMenu then return false end
    local base, menu
    for _, entry in ipairs(source.systems or {}) do
        local a = entry.anchorInfo
        if a and entry.system == s.ActionBar and entry.systemIndex == bars.MainBar then
            base = a.relativeTo == "MicroMenuContainer" and a.relativePoint == "BOTTOMLEFT"
        elseif a and entry.system == s.MicroMenu then
            menu = a.relativeTo == "UIParent" and a.relativePoint == "BOTTOM"
        end
    end
    return base and menu
end

local function ModernSpan(source, rect)
    return source and UsesModernStack(source) and rect.isSpanned
        and rect.right > rect.left and rect.top > rect.bottom
        and rect.left >= -.1 and rect.bottom >= -.1
        and rect.right <= UIParent:GetWidth() + .1 and rect.top <= UIParent:GetHeight() + .1
end

local function NativeModernAnchor(entry, rect)
    local s, bars = Enum.EditModeSystem, Enum.EditModeActionBarSystemIndices
    local kind, id, a = entry.system, entry.systemIndex, entry.anchorInfo
    if kind == s.ActionBar then
        if id == bars.Bar2 or id == bars.Bar3 or id == bars.StanceBar or id == bars.PetActionBar
            or id == bars.PossessActionBar or id == bars.ClassBar then return true end
    elseif kind == s.UnitFrame then
        local units = Enum.EditModeUnitFrameSystemIndices
        if units and (id == units.Pet or id == units.Boss or id == units.Arena) then return true end
    elseif kind == s.ObjectiveTracker or kind == s.DurabilityFrame or kind == s.VehicleSeatIndicator then
        -- Like the boss frames, these are stacked by RightManagedFrameContainer.
        -- Their saved RIGHT anchors are placeholders, not separate positions.
        return true
    elseif kind == s.CooldownViewer then
        local viewers = Enum.EditModeCooldownViewerSystemIndices
        if viewers and id ~= viewers.BuffBar then return true end
    elseif kind == s.StatusTrackingBar or kind == s.VehicleLeaveButton or kind == s.CastBar
        or kind == s.SwingTimer or kind == s.EncounterBar or kind == s.ExtraAbilities
        or kind == s.TalkingHeadFrame or kind == s.ArchaeologyBar or kind == s.TotemActionBar then
        return true
    end
    -- Keep Blizzard in control wherever the native and game edges coincide.
    if a and not entry.anchorInfo2 and a.relativeTo == "UIParent" then
        local x, y = PointBase(a.relativePoint, rect)
        local sx, sy = PointBase(a.relativePoint, {left=0, bottom=0, right=UIParent:GetWidth(), top=UIParent:GetHeight()})
        return math.abs(x-sx) < .01 and math.abs(y-sy) < .01
    end
    return false
end

-- Only recognize the old fitter's known signatures on an owned, pre-revision
-- row. An independently dragged bar or frame must survive a refresh.
local function WasFittedModernAnchor(entry, original, rect)
    local s, bars = Enum.EditModeSystem, Enum.EditModeActionBarSystemIndices
    local kind, id, a = entry.system, entry.systemIndex, entry.anchorInfo
    if not a or entry.anchorInfo2 then return false end
    local function was(p, owner, q, x, y)
        return AnchorInfoMatches(a, {point=p, relativeTo=owner, relativePoint=q, offsetX=x, offsetY=y})
    end
    local cx, cy = (rect.left+rect.right)/2, (rect.top+rect.bottom)/2
    local dx = cx - UIParent:GetWidth()/2
    if kind == s.MicroMenu then
        return was("BOTTOM","UIParent","BOTTOM",dx+original.anchorInfo.offsetX,rect.bottom+24)
    elseif kind == s.ActionBar then
        if id == bars.Bar2 or id == bars.Bar3 then
            return was("BOTTOM","MainActionBar","TOP",0,id == bars.Bar2 and 50 or 103)
        elseif id == bars.RightBar1 or id == bars.RightBar2 then
            return was("RIGHT","UIParent","BOTTOMLEFT",rect.right-(id == bars.RightBar1 and 5 or 55),cy-77)
        elseif id == bars.StanceBar or id == bars.PetActionBar or id == bars.PossessActionBar then
            local stance = id == bars.StanceBar
            return was(stance and "BOTTOMLEFT" or "TOPLEFT","MicroMenuContainer","BOTTOMLEFT",-566.5,stance and 197 or 227)
        end
    elseif kind == s.StatusTrackingBar then
        local status = Enum.EditModeStatusTrackingBarSystemIndices
        return status and was("BOTTOM","MainActionBar","TOP",320,id == status.StatusTrackingBar1 and 3 or 24)
    elseif kind == s.DamageMeter then
        return was("TOPLEFT","UIParent","TOPLEFT",cx,rect.top-UIParent:GetHeight())
    end
    if NativeModernAnchor(original, rect) and original.anchorInfo.relativeTo == "UIParent" then
        local translated = DeepCopy(original)
        TransformLayout({systems={translated}}, rect)
        if EntryAnchorsMatch(entry, translated) then return true end
        if translated.anchorInfo.offsetY < 0 and translated.anchorInfo.relativePoint == "BOTTOM" then
            translated.anchorInfo.offsetY = 0
            return EntryAnchorsMatch(entry, translated)
        end
    end
    return false
end

local function ProjectModern(layout, source, rect, prior)
    local bySystem = {}
    for _, entry in ipairs(source.systems) do
        bySystem[entry.system] = bySystem[entry.system] or {}
        bySystem[entry.system][entry.systemIndex or 0] = entry
    end
    local pending, defaults = {}, {}
    for _, entry in ipairs(layout.systems) do
        local rows = bySystem[entry.system]
        local original = rows and rows[entry.systemIndex or 0]
        if original and original.anchorInfo and not ExternallyOwnedSystem(entry) and
            (entry.isInDefaultPosition ~= false or (prior and not prior.modernProjection and
                (EntryAnchorsMatch(entry, original) or WasFittedModernAnchor(entry, original, rect)))) then
            if entry.isInDefaultPosition == false then
                entry.anchorInfo, entry.anchorInfo2 = DeepCopy(original.anchorInfo), DeepCopy(original.anchorInfo2)
                entry.isInDefaultPosition = true
            end
            if not NativeModernAnchor(original, rect) then
                pending[#pending+1] = entry
                defaults[#pending] = true
            end
        end
    end
    local translated = {systems=pending}
    local moved = TransformLayout(translated, rect)
    -- Both saved RIGHT points are identical. Once detached from the native
    -- right edge, materialize the two columns using the actual bar widths.
    RefineForeverRightBars(translated, rect, defaults)
    return moved
end

local function GeneratedLayoutBaseName(controllerLayout)
    return controllerLayout and "Offhand - Gamepad" or "Offhand"
end

local function LayoutNameMatches(name, base)
    if type(name) ~= "string" or type(base) ~= "string" then return false end
    local actual = name:lower()
    base = base:lower()
    return actual == base or (actual:sub(1, #base) == base
        and actual:sub(#base + 1):match("^ %(%d+%)$") ~= nil)
end

local function IsSharedLayoutName(name, controllerLayout)
    return LayoutNameMatches(name, GeneratedLayoutBaseName(controllerLayout))
end

local function CharacterLayoutBaseName(player, controllerLayout, manual)
    if manual then
        return player and ((controllerLayout and "Offhand Manual Pad - " or "Offhand Manual - ") .. player)
    end
    return player and ((controllerLayout and "Offhand Pad - " or "Offhand Main - ") .. player)
end

local function LegacyCharacterLayoutName(player, controllerLayout)
    return "Offhand - Mainhand" .. (controllerLayout and " - Gamepad" or "") .. (player and (" - " .. player) or "")
end

local function IsCharacterLayoutName(name)
    if type(name) ~= "string" then return false end
    local lower = name:lower()
    return lower:match("^offhand %- mainhand %- ")
        or lower:match("^offhand main %- ") or lower:match("^offhand pad %- ")
        or lower:match("^offhand manual %- ") or lower:match("^offhand manual pad %- ")
end

local function IsManualLayoutName(name)
    if type(name) ~= "string" then return false end
    local lower = name:lower()
    return lower:match("^offhand manual %- ") ~= nil or lower:match("^offhand manual pad %- ") ~= nil
end

local function IsNamedForPlayer(name, player, controllerLayout)
    return LayoutNameMatches(name, CharacterLayoutBaseName(player, controllerLayout, false))
        or LayoutNameMatches(name, CharacterLayoutBaseName(player, controllerLayout, true))
        or LayoutNameMatches(name, LegacyCharacterLayoutName(player, controllerLayout))
end

local function IsManualSpannedGeometry()
    local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
    return metrics ~= nil and metrics.isSpanned == true
        and not metrics.companionTopology and metrics.manualCanvas == true
end

function Mainhand:IsCharacterEditModeLayoutAllowed(name)
    if not IsCharacterLayoutName(name) then return true end
    local player = UnitName and UnitName("player")
    return player and (IsNamedForPlayer(name, player, false) or IsNamedForPlayer(name, player, true)) or false
end

local function SharedLayoutClient()
    return Offhand.isForever and "forever" or Offhand.isRetail and "retail"
        or tostring(WOW_PROJECT_ID or Offhand.tocVersion or "classic")
end

-- The saved signature joins the present owners of the hud.layoutSignature role
-- in role order; the stored strings depend on that order.
local function LayoutOwnershipSignature()
    local policy = Offhand.HUDCompatibility
    if not policy or not policy.IsAddonPresent or not Offhand.Bridges then return "" end
    local owners, entries = Offhand.Bridges:GetRoleOwners("hud.layoutSignature")
    local statusOwner = false
    for _, entry in ipairs(entries) do
        if entry.statusOwner then statusOwner = true end
    end
    -- Old signatures already represent replacement status bars by default.
    -- Mark the case where a status owner is loaded but Blizzard owns XP/Rep.
    if statusOwner and policy.HasCustomStatusBarAddon
        and not policy.HasCustomStatusBarAddon() then owners[#owners + 1] = "native-status" end
    return table.concat(owners, ":")
end

-- True when the only change is a suite (an owner matching a suitePattern of
-- the signature entries) gaining ownership, with status bar ownership kept.
local function OnlySuiteGainedOwnership(previous, current)
    if type(previous) ~= "string" or previous == current then return false end
    local statusOwners, suitePatterns = {}, {}
    for _, entry in ipairs(Offhand.Bridges and Offhand.Bridges:GetRoleEntries("hud.layoutSignature") or {}) do
        if entry.statusOwner then statusOwners[#statusOwners + 1] = entry.name end
        if type(entry.suitePattern) == "string" then suitePatterns[#suitePatterns + 1] = entry.suitePattern end
    end
    local function NativeStatus(set)
        if set["native-status"] then return true end
        for _, name in ipairs(statusOwners) do
            if set[name] then return false end
        end
        return true
    end
    local function SuiteOwner(owner)
        for _, pattern in ipairs(suitePatterns) do
            if owner:match(pattern) then return true end
        end
        return false
    end
    local before, after = {}, {}
    for owner in previous:gmatch("[^:]+") do before[owner] = true end
    for owner in current:gmatch("[^:]+") do after[owner] = true end
    local hadNativeStatus = NativeStatus(before)
    local hasNativeStatus = NativeStatus(after)
    if hasNativeStatus and not hadNativeStatus then return false end
    for owner in pairs(before) do
        if owner ~= "native-status" and not after[owner] then return false end
    end
    for owner in pairs(after) do
        if owner ~= "native-status" and not before[owner] and not SuiteOwner(owner) then return false end
    end
    return true
end

local function RegisteredSharedLayout(name, controllerLayout)
    -- Old targeted repairs incorrectly registered character-named rows here.
    -- Metadata alone must never make another character's layout shareable.
    if not IsSharedLayoutName(name, controllerLayout) then return nil end
    local registry = type(OffhandDB) == "table" and OffhandDB.sharedMainhandLayouts
    local record = type(registry) == "table" and registry[name]
    if type(record) == "table" and record.version == 1
        and record.client == SharedLayoutClient()
        and (record.controllerLayout == true) == (controllerLayout == true) then return record end
end

local function SharedLayoutRecord(name, controllerLayout, geometrySignature)
    local record = RegisteredSharedLayout(name, controllerLayout)
    if record and record.ownershipSignature == LayoutOwnershipSignature()
        and GeometrySignaturesMatch(record.geometrySignature, geometrySignature or Mainhand:GetGeometrySignature()) then return record end
end

local function IsCurrentCharacterLayoutName(name, controllerLayout, geometrySignature)
    if type(name) ~= "string" then return false end
    if SharedLayoutRecord(name, controllerLayout, geometrySignature) then return true end
    local player = UnitName and UnitName("player") or nil
    return IsNamedForPlayer(name, player, controllerLayout)
end

local function UniqueLayoutName(data, base)
    local names = {}
    for _, layout in ipairs(data.layouts) do names[string.lower(LayoutName(layout, ""))] = true end
    if not names[string.lower(base)] then return base end
    for number = 2, 99 do
        local candidate = base .. " (" .. number .. ")"
        if not names[string.lower(candidate)] then return candidate end
    end
    return base .. " - " .. tostring(time and time() or Geometry.GetRevision())
end

local function ForeverCharacterLayoutType()
    local types = Enum and Enum.EditModeLayoutType
    return Offhand.isForever and types and types.Character or nil
end

local function LayoutModeKey(controllerLayout, manual)
    local base = controllerLayout and "gamepad" or "standard"
    return manual and (base .. "_manual") or base
end

local function RecordManualMode(record)
    if type(record) == "table" and IsManualLayoutName(record.generatedName) then return true end
    if type(record) == "table" and type(record.generatedName) == "string"
        and IsCharacterLayoutName(record.generatedName) then
        return false
    end
    return IsManualSpannedGeometry()
end

local function DifferentLayoutSuite(previous, current)
    local registry = Offhand.Bridges
    if previous == current or not registry or not registry.LayoutSuite then return false end
    local before, after = registry:LayoutSuite(previous), registry:LayoutSuite(current)
    return before ~= nil and after ~= nil and before ~= after
end

local function CharacterModeRecord(controllerLayout)
    local character = type(OffhandCharDB) == "table" and OffhandCharDB
    if not character then return end
    local manual = IsManualSpannedGeometry()
    local records = character.mainhandLayoutsByMode
    local exact = ForeverCharacterLayoutType() and type(records) == "table"
        and records[LayoutModeKey(controllerLayout, manual)] or nil
    if type(exact) == "table" and (exact.controllerLayout == true) == controllerLayout then
        return exact
    end
    local fallback = ForeverCharacterLayoutType() and type(records) == "table"
        and records[LayoutModeKey(controllerLayout, false)] or character.mainhandLayout
    if type(fallback) ~= "table" or (fallback.controllerLayout == true) ~= controllerLayout then return nil end
    if manual then
        local current = Mainhand.GetGeometrySignature and Mainhand:GetGeometrySignature()
        if not current or not GeometrySignaturesMatch(fallback.geometrySignature, current) then return nil end
    end
    return fallback
end

local function LayoutInsertIndex(layouts, layoutType, precedingType, maximum)
    local lastOfType, lastPreceding, count = nil, 0, 0
    for index, row in ipairs(layouts) do
        if row.layoutType == layoutType then
            lastOfType, count = index, count + 1
        elseif precedingType ~= nil and row.layoutType == precedingType then
            lastPreceding = index
        end
    end
    if type(maximum) ~= "number" or count < maximum then return (lastOfType or lastPreceding) + 1 end
end

local function InsertNativeLayout(data, index, id, layout)
    table.insert(data.layouts, index, layout)
    local active = tonumber(data.activeLayout)
    if active and active >= id then data.activeLayout = active + 1 end
end

local function RememberCharacterLayout(controllerLayout, record, manual)
    local records = OffhandCharDB.mainhandLayoutsByMode
    if type(records) ~= "table" then records = {}; OffhandCharDB.mainhandLayoutsByMode = records end
    if manual == nil then manual = RecordManualMode(record) end
    local mode = LayoutModeKey(controllerLayout, manual)
    local prior = records[mode]
    if not manual and type(prior) == "table" and type(prior.generatedName) == "string"
        and prior.generatedName ~= record.generatedName and prior.geometrySignature and record.geometrySignature
        and (not GeometrySignaturesMatch(prior.geometrySignature, record.geometrySignature)
            or DifferentLayoutSuite(prior.ownershipSignature, record.ownershipSignature)) then
        -- Setup can offer this native row again when its span and suite return.
        records[mode .. ":" .. prior.generatedName] = prior
    end
    if type(record.generatedName) == "string" then records[mode .. ":" .. record.generatedName] = nil end
    records[mode] = record
end


-- A return from Modern can outlive the addon that created the last span.
-- Only a verified character row for this suite and geometry may replace it.
-- User-managed rows and older records with no ownership data stay independent.
function Mainhand:MatchRecoverySuite(name, data)
    local records = OffhandCharDB and OffhandCharDB.mainhandLayoutsByMode
    if type(records) ~= "table" or type(name) ~= "string" then return true end
    local prior = records.standard
    if type(prior) ~= "table" or prior.generatedName ~= name then prior = records["standard:" .. name] end
    if type(prior) ~= "table" or prior.generatedName ~= name or prior.controllerLayout then return true end
    local ownership = LayoutOwnershipSignature()
    if not DifferentLayoutSuite(prior.ownershipSignature, ownership) then return true end
    if not data then return false end
    local guid = UnitGUID and UnitGUID("player")
    local kind = ForeverCharacterLayoutType()
    if not guid or not kind or prior.ownerGUID ~= guid then return false end
    local geometry = self:GetGeometrySignature()
    for key, other in pairs(records) do
        if type(key) == "string" and (key == "standard" or key:match("^standard:"))
            and type(other) == "table" and other.ownerGUID == guid and not other.activationPending
            and not other.controllerLayout and other.ownershipSignature == ownership
            and IsNamedForPlayer(other.generatedName, UnitName("player"), false)
            and GeometrySignaturesMatch(other.geometrySignature, geometry) then
            local row, id = FindNamedLayout(data, Presets(), other.generatedName)
            if row and row.layoutType == kind then return false, other, id end
        end
    end
    return false
end

function Mainhand:RememberRecoverySuite(record, id)
    record.generatedID = id
    RememberCharacterLayout(false, record, false)
    OffhandCharDB.mainhandLayout = record
end

local function EnsureEditModeLoaded()
    if C_EditMode and type(C_EditMode.GetLayouts) == "function"
        and type(C_EditMode.SaveLayouts) == "function" then return end
    local load = C_AddOns and C_AddOns.LoadAddOn or _G.LoadAddOn
    if type(load) == "function" then pcall(load, "Blizzard_EditMode") end
end

-- Keep the entire active layout, including nested system settings. Only
-- reselect native layouts on disable. Never submit a stale list to SaveLayouts.
local function OriginalLayout(data, presets, name, preset)
    if not name or IsCharacterLayoutName(name) then return end
    local found, id
    for index, layout in ipairs(preset and presets or data.layouts) do
        if LayoutName(layout) == name then
            if found then return end
            found, id = layout, index + (preset and 0 or (Offhand.isForever and 3 or #presets))
        end
    end
    return found, id
end

local function ActiveRecord(name, guid)
    local function Matches(r)
        return type(r) == "table" and r.generatedName == name
            and (not r.ownerGUID or r.ownerGUID == guid)
            and (not r.ownerName or r.ownerName == UnitName("player"))
    end
    if Matches(OffhandCharDB.mainhandLayout) then return OffhandCharDB.mainhandLayout end
    if type(OffhandCharDB.mainhandLayoutsByMode) == "table" then
        for _, r in pairs(OffhandCharDB.mainhandLayoutsByMode) do
            if Matches(r) then return r end
        end
    end
end

function Mainhand:CaptureOriginalLayout()
    if Offhand.isLegacyWrath or not C_EditMode or not C_EditMode.GetLayouts then return "unsupported" end
    local guid = UnitGUID and UnitGUID("player")
    if not guid or type(OffhandCharDB) ~= "table" then return "pending" end
    local saved = OffhandCharDB.originalLayout
    if saved then
        if type(saved) == "table" and saved.ownerGUID == guid and saved.name
            and (type(saved.layout) == "table" or type(saved.export) == "string") then return "saved" end
        return "pending"
    end
    if Geometry.IsPlayerCombatRestricted() then return "pending" end
    if not _G.EditModePresetLayoutManager and C_AddOns and C_AddOns.LoadAddOn then
        pcall(C_AddOns.LoadAddOn, "Blizzard_EditMode")
    end
    local data, presets = EditModeData(), Presets()
    if not data or #presets == 0 then return "pending" end
    local layout, id, _, preset = ResolveActiveLayout(data, presets)
    local name = LayoutName(layout)
    if not name then return "pending" end
    -- Upgrades may already have a generated layout active.
    local record = ActiveRecord(name, guid)
    if record then
        preset = record.sourcePreset == true
        layout, id = OriginalLayout(data, presets, record.sourceName, preset)
        name = LayoutName(layout)
    end
    if not name or IsCharacterLayoutName(name) or type(layout.systems) ~= "table" then return "pending" end
    local backup = {ownerGUID=guid, name=name, preset=preset, id=id, interfaceStyle=layout.interfaceStyle,
        capturedAt=time and time() or nil}
    -- Blizzard's import format is small enough for the Forever reload bridge.
    -- Fall back to a detached system tree on clients without a converter.
    if C_EditMode.ConvertLayoutInfoToString then
        local ok, text = pcall(C_EditMode.ConvertLayoutInfoToString, layout)
        if ok and type(text) == "string" and text:match("%S") then backup.export = text end
    end
    if not backup.export then backup.layout = DeepCopy(layout) end
    OffhandCharDB.originalLayout = backup
    return "saved"
end

function Mainhand:GetOriginalLayoutBackup()
    local saved = type(OffhandCharDB) == "table" and OffhandCharDB.originalLayout
    local guid = UnitGUID and UnitGUID("player")
    if guid and type(saved) == "table" and saved.ownerGUID == guid and saved.name
        and (type(saved.layout) == "table" or type(saved.export) == "string") then return saved end
end

-- Explicit restore selects only the named original. Never use the automatic
-- disable fallback, overwrite edits, or create a new native layout here.
local function BackupSelection(self)
    local saved = self:GetOriginalLayoutBackup()
    if not saved or Geometry.IsPlayerCombatRestricted() or HasExternalController()
        or Offhand._displayGeometryTransitionActive or Offhand._loggingOut
        or (EditModeManagerFrame and (EditModeManagerFrame.editModeActive
            or (EditModeManagerFrame.IsShown and EditModeManagerFrame:IsShown())))
        or not C_EditMode or not C_EditMode.SetActiveLayout then return end
    local data, presets = EditModeData(), Presets()
    if not data or #presets == 0 then return end
    local active = ResolveActiveLayout(data, presets)
    local target, id = OriginalLayout(data, presets, saved.name, saved.preset)
    if not active or not target or target.interfaceStyle ~= active.interfaceStyle
        or saved.interfaceStyle ~= target.interfaceStyle then return end
    return saved, id, data.activeLayout, LayoutName(active)
end

function Mainhand:RequestOriginalHUD()
    local saved, id, active, name = BackupSelection(self)
    if not saved or not name then return Offhand:ShowHUDBackupHelp(true) end
    if active == id then return Offhand:ShowHUDBackupHelp(false, true) end
    StaticPopupDialogs["OFFHAND_CONFIRM_BACKUP"] = {
        text=Offhand.L.HUD_BACKUP_CONFIRM, button1=Offhand.L.HUD_BACKUP_RESTORE, button2=CANCEL,
        offhandSetupPopup=true, offhandAcceptBeforeHide=true, hideOnEscape=true, timeout=0,
        OnAccept=function()
            local current, target, before, from = BackupSelection(self)
            if current == saved and target == id and before == active and from == name then
                local ok, result = self:ActivateNativeLayout(id)
                local confirmed = ok and result ~= false and EditModeData()
                if confirmed and confirmed.activeLayout == id
                    and LayoutName(ResolveActiveLayout(confirmed, Presets())) == saved.name then
                    OffhandCharDB.temporaryHUD = nil
                    return
                end
            end
            Offhand:ShowHUDBackupHelp(true)
        end,
    }
    Offhand:ShowPopup("OFFHAND_CONFIRM_BACKUP", name, saved.name)
end

function Mainhand:GetOriginalLayoutExport()
    local backup = self:GetOriginalLayoutBackup()
    if not backup then return end
    if backup.export then return backup.export, backup.name end
    if backup.layout and C_EditMode and C_EditMode.ConvertLayoutInfoToString then
        local ok, text = pcall(C_EditMode.ConvertLayoutInfoToString, backup.layout)
        if ok and type(text) == "string" and text ~= "" then return text, backup.name end
    end
end

function Mainhand:RestoreOriginalLayout(preview)
    local guid = UnitGUID and UnitGUID("player")
    if not guid or type(OffhandCharDB) ~= "table" or not C_EditMode
        or not C_EditMode.SetActiveLayout or HasExternalController() then return end
    local data = EditModeData()
    if not data then return end
    local presets = Presets()
    if #presets == 0 then return end
    local active, _, _, preset = ResolveActiveLayout(data, presets)
    local name = LayoutName(active)
    if not name or preset then return end
    local record = ActiveRecord(name, guid)
    if not record then return end -- respect a manual switch
    local manager = _G.EditModeManagerFrame
    if Geometry.IsPlayerCombatRestricted() or (manager and (manager.editModeActive
        or (manager.IsShown and manager:IsShown()))) then return false end
    local saved = OffhandCharDB.originalLayout
    local target, id
    if type(saved) == "table" and saved.ownerGUID == guid and saved.interfaceStyle == active.interfaceStyle then
        target, id = OriginalLayout(data, presets, saved.name, saved.preset)
    end
    if not target then
        target, id = OriginalLayout(data, presets, record.sourceName, record.sourcePreset)
    end
    -- A deleted custom source must not strand a generated HUD off screen.
    -- Only use a built-in preset for the same input style.
    if not target and Offhand.isForever then
        for index, candidate in ipairs(presets) do
            if candidate.interfaceStyle == active.interfaceStyle then
                target, id = candidate, index
                break
            end
        end
    end
    if not target or target == active or target.interfaceStyle ~= active.interfaceStyle then return false end
    if preview then return LayoutName(target), id, record end
    local ok, result = self:ActivateNativeLayout(id)
    local confirmed = ok and result ~= false and EditModeData()
    if not confirmed or tonumber(confirmed.activeLayout) ~= id then return false end
    local selected = ResolveActiveLayout(confirmed, presets)
    if LayoutName(selected) ~= LayoutName(target) then return false end
    if Offhand.isForever then
        -- SaveAddOns and the in-game toggle both pass here. Only a confirmed
        -- switch away from our own span should cause an offer on re-enable.
        if not record.activationPending and record.ownerGUID == guid and IsCharacterLayoutName(name)
            and type(record.geometrySignature) == "string" and record.geometrySignature:match(":1$") then
            OffhandCharDB.temporaryHUD = {ownerGUID=guid, owners=LayoutOwnershipSignature(),
                original=LayoutName(selected), preset=id <= #presets, span=name, geometry=record.geometrySignature}
        end
    else
        OffhandCharDB.mainhandWindowedLayout = {generatedName=name,
            windowedName=LayoutName(target), windowedPreset=id <= #presets}
    end
    return true
end

-- Edit Mode uses UI units, so a uniform UI scale change resizes every
-- coordinate. Compare the whole canvas and game rectangle at one scale.
-- This is only for reselecting a layout, never for editing saved offsets.
local function SameHUDSpan(saved, current)
    if GeometrySignaturesMatch(saved, current) then return true end
    if not Geometry.ParseSignature then return false end
    local l,b,r,t,w,h,span = Geometry.ParseSignature(saved)
    local x,y,u,v,width,height,active = Geometry.ParseSignature(current)
    if not span or not active or not h or h <= 0 or not height or height <= 0 then return false end
    local scale = height/h
    return math.abs(w*scale-width) <= 2 and math.abs(l*scale-x) <= 2
        and math.abs(b*scale-y) <= 2 and math.abs(r*scale-u) <= 2 and math.abs(t*scale-v) <= 2
end

-- Only a character-owned generated HUD can open this round trip.
-- Re-resolve both names at click time, since Edit Mode can reorder rows.
function Mainhand:TemporaryHUDChoice(metrics)
    local db = OffhandCharDB
    local guid = UnitGUID and UnitGUID("player")
    if not Offhand.isForever or not guid or not db or not metrics or not Offhand.db or not Offhand.db.enabled
        or Offhand._displayGeometryTransitionActive or Offhand._loggingOut or Geometry.IsPlayerCombatRestricted()
        or HasExternalController() or (NativeGamepadInterface and NativeGamepadInterface())
        or (EditModeManagerFrame and EditModeManagerFrame:IsShown()) then return end
    local data, presets = EditModeData(), Presets()
    if not data or #presets == 0 then return end
    local active, id, _, preset = ResolveActiveLayout(data, presets)
    local name = LayoutName(active)
    if not name then return end
    local ticket = db.temporaryHUD
    if ticket then
        if type(ticket) ~= "table" or not ticket.owners or ticket.ownerGUID ~= guid or ticket.original ~= name
            or ticket.preset ~= (preset == true) then
            db.temporaryHUD = nil
            return -- the player selected another HUD
        end
        local record = ActiveRecord(ticket.span, guid)
        if not record or record.geometrySignature ~= ticket.geometry then db.temporaryHUD = nil; return end
        if not metrics.isSpanned or metrics.topologyStatus ~= "READY" or not metrics.companionTopology
            or not SameHUDSpan(ticket.geometry, self:GetGeometrySignature())
            or ticket.owners ~= LayoutOwnershipSignature() then return false end
        local target, targetID = FindNamedLayout(data, presets, ticket.span)
        if not target or LayoutName(target) ~= ticket.span or target.interfaceStyle ~= active.interfaceStyle then return false end
        return {temporary=true, kind="restore", from=name, to=ticket.span, id=targetID, ticket=ticket}
    end
    if preset or (metrics.topologyStatus ~= "MISMATCH" and metrics.topologyStatus ~= "RESTORED"
        and metrics.topologyStatus ~= "READY") then return end
    local record = ActiveRecord(name, guid)
    if not record or record.controllerLayout or record.activationPending or record.ownerGUID ~= guid
        or not IsCharacterLayoutName(name) or type(record.geometrySignature) ~= "string"
        or not record.geometrySignature:match(":1$") then return end
    if metrics.isSpanned and (not metrics.companionTopology
        or SameHUDSpan(record.geometrySignature, self:GetGeometrySignature())) then return end
    local original, target = self:RestoreOriginalLayout(true)
    if not original then return end
    return {temporary=true, kind="fallback", from=name, to=original, id=target,
        ticket={ownerGUID=guid, owners=LayoutOwnershipSignature(), original=original, preset=target <= #presets, span=name, geometry=record.geometrySignature}}
end

function Mainhand:ApplyTemporaryHUD(offer, metrics)
    local choice = self:TemporaryHUDChoice(metrics)
    if not choice or choice.from ~= offer.from or choice.to ~= offer.to or choice.kind ~= offer.kind
        or choice.ticket.geometry ~= offer.ticket.geometry or choice.ticket.owners ~= offer.ticket.owners then return false end
    local ok, result = self:ActivateNativeLayout(choice.id)
    local data = ok and result ~= false and EditModeData()
    if not data or tonumber(data.activeLayout) ~= choice.id
        or LayoutName(ResolveActiveLayout(data, Presets())) ~= choice.to then return false end
    local fallback = choice.kind == "fallback"
    OffhandCharDB.temporaryHUD = fallback and choice.ticket or nil
    if Offhand.UpdateProviderChatPosition then Offhand.UpdateProviderChatPosition(fallback) end
    return true
end

function Offhand:RestoreLayoutBeforeDisable()
    if self.UpdateProviderChatPosition then self.UpdateProviderChatPosition(true) end
    if Mainhand:RestoreOriginalLayout() == false then self:Print(self.L["LAYOUT_RESTORE_FAILED"]) end
end

-- Blizzard's AddonList saves on OK before ReloadUI, and resets on Cancel.
-- A logout callback is too late for Forever's click-bound selection.
function Mainhand:InitializeLayoutBackup()
    self:CaptureOriginalLayout()
    if self.disableHook or not hooksecurefunc or not C_AddOns
        or not C_AddOns.SaveAddOns or not C_AddOns.GetAddOnEnableState then return end
    self.disableHook = true
    hooksecurefunc(C_AddOns, "SaveAddOns", function()
        if Offhand._loggingOut or not Offhand.db or not Offhand.db.enabled then return end
        local guid = UnitGUID("player")
        if guid and C_AddOns.GetAddOnEnableState("Offhand", guid) == 0 then
            Offhand:RestoreLayoutBeforeDisable()
        end
    end)
end

function Mainhand:RestoreForeverGamepadPreset()
    -- Forever's Gamepad preset feeds Blizzard's protected Edit Mode and compact
    -- unit-frame refresh paths. Even an out-of-combat manager refresh can taint
    -- secret values later. Keep this compatibility stub so older callers fail
    -- closed without touching the preset table or EditModeManagerFrame.
    return false, "gamepad"
end

function Mainhand:IsNativeGamepadInterface()
    return NativeGamepadInterface()
end

function Mainhand:IsControllerLayout()
    if HasExternalController() or NativeGamepadInterface() then return true end
    -- Without the Gamepad enum, ControllerMode always returns false. Avoid
    -- copying every preset/system tree for a result the copies cannot change.
    if not (Enum and Enum.InputDeviceInterfaceType
        and Enum.InputDeviceInterfaceType.Gamepad ~= nil) then return false end
    EnsureEditModeLoaded()
    -- Periodic recovery needs only the input-style scalar, not full copies of
    -- every system/settings tree. The client adapter preserves Forever's stricter
    -- ownership boundary and reports nil where the existing fallback is needed.
    local controllerMode = Compatibility.ReadControllerPresetMode()
    if controllerMode ~= nil then return controllerMode end
    return ControllerMode(Presets())
end

function Mainhand:CanCreateControllerLayout()
    if HasExternalController() or not Offhand.isForever or not NativeGamepadInterface() then
        return false
    end
    EnsureEditModeLoaded()
    return C_EditMode ~= nil
        and type(C_EditMode.GetLayouts) == "function"
        and type(C_EditMode.SaveLayouts) == "function"
        and (type(C_EditMode.OnLayoutAdded) == "function"
            or type(C_EditMode.SetActiveLayout) == "function")
        and #Presets() > 0
end

-- Switch existing layouts, never regenerate or edit them during a window-mode
-- transition. The return ticket is character-scoped and survives /reload.
local selectingWindowLayout = false
function Mainhand:UpdateWindowModeLayout(metrics)
    -- Give a verified Retail link first refusal before the legacy selector
    -- changes the source HUD. Forever arbitrates this in HUDRecovery.
    local library = Offhand.isRetail and not Offhand.isForever and Offhand.EditModeLibrary
    if metrics and library and library.ObserveDisplay and library:HasLinks()
        and Offhand.db and Offhand.db.enabled then
        if Offhand._displayGeometryTransitionActive or Geometry.IsPlayerCombatRestricted()
            or library:ObserveDisplay(metrics) then return true, "library" end
    end
    if Offhand.isForever or Offhand.isLegacyWrath or HasExternalController() or NativeGamepadInterface()
        or type(OffhandCharDB) ~= "table" then return false, "unsupported" end
    local record = OffhandCharDB.mainhandLayout
    if type(record) ~= "table" or record.controllerLayout or record.activationPending
        or not IsCurrentCharacterLayoutName(record.generatedName, false, record.geometrySignature)
        or (record.ownerName and UnitName and record.ownerName ~= UnitName("player"))
        or (record.ownerGUID and UnitGUID and UnitGUID("player") and record.ownerGUID ~= UnitGUID("player")) then return false, "unmanaged" end
    if not metrics or type(metrics.isSpanned) ~= "boolean" then return true, "metrics" end
    if selectingWindowLayout or Geometry.IsPlayerCombatRestricted() then return true, "combat" end
    if Offhand.IsCinematicOrMovieActive and Offhand:IsCinematicOrMovieActive() then return true, "cinematic" end
    local manager = _G.EditModeManagerFrame
    if manager and manager.IsShown and manager:IsShown() then return true, "edit-mode" end
    local data, presets = EditModeData(), Presets()
    if not data or #presets == 0 or not C_EditMode or not C_EditMode.SetActiveLayout then return true, "api" end
    if ControllerMode(presets) then return false, "gamepad" end
    local active, activeID, _, activePreset = ResolveActiveLayout(data, presets)
    if not active then return true, "active" end
    local activeName = LayoutName(active)
    local windowed = not Offhand.db or not Offhand.db.enabled or not metrics.isSpanned
    local ticket = OffhandCharDB.mainhandWindowedLayout
    if type(ticket) ~= "table" or ticket.generatedName ~= record.generatedName then ticket = nil end
    local target, targetID, _, targetPreset
    if windowed then
        if activeName ~= record.generatedName or activePreset then
            if ticket and (activeName ~= ticket.windowedName or activePreset ~= ticket.windowedPreset) then
                OffhandCharDB.mainhandWindowedLayout = nil
            end
            return true, "windowed"
        end
        if OffhandCharDB.mainhandWindowedManualLayout == activeName then return true, "manual" end
        target, targetID, _, targetPreset = FindNamedLayout(data, presets, record.sourceName)
        if not target or targetID == activeID or targetPreset ~= (record.sourcePreset == true)
            or LayoutName(target):find("Offhand - Mainhand", 1, true) == 1 then return true, "source-missing" end
    else
        OffhandCharDB.mainhandWindowedManualLayout = nil
        if not ticket then return false, "spanned" end
        if activeName == record.generatedName and not activePreset then
            OffhandCharDB.mainhandWindowedLayout = nil
            return true, "spanned"
        end
        if activeName ~= ticket.windowedName or activePreset ~= ticket.windowedPreset then
            OffhandCharDB.mainhandWindowedLayout = nil
            return true, "manual"
        end
        if not GeometrySignaturesMatch(record.geometrySignature, self:GetGeometrySignature()) then return true, "stale" end
        target, targetID, _, targetPreset = FindNamedLayout(data, presets, record.generatedName)
        if not target or targetPreset then return true, "generated-missing" end
    end
    selectingWindowLayout = true
    local ok, result = Mainhand:ActivateNativeLayout(targetID)
    selectingWindowLayout = false
    local confirmed = EditModeData()
    if not ok or result == false or not confirmed or tonumber(confirmed.activeLayout) ~= targetID then
        return true, "select-failed"
    end
    if windowed then
        OffhandCharDB.mainhandWindowedLayout = {generatedName=record.generatedName,
            windowedName=LayoutName(target),windowedPreset=targetPreset == true}
    else
        OffhandCharDB.mainhandWindowedLayout = nil
    end
    OffhandCharDB.editModeLayoutName = LayoutName(target)
    return true, windowed and "restored" or "resumed"
end

function Mainhand:RememberWindowModeLayoutSelection(name)
    if type(OffhandCharDB) ~= "table" or type(name) ~= "string" then return end
    OffhandCharDB.mainhandWindowedLayout = nil
    local metrics = Offhand.Viewport and Offhand.Viewport:GetMetrics()
    OffhandCharDB.mainhandWindowedManualLayout = metrics and not metrics.isSpanned and name or nil
end

-- Profiles completed before generated Mainhand layouts were introduced can be
-- fully spanned while Blizzard's protected HUD still uses the complete
-- UIParent. The ordinary wizard no longer reopens for those users, so expose a
-- narrow migration check that can offer the same player-initiated transaction.
-- Forever has its own protected-layout recovery flow and is excluded here.
function Mainhand:NeedsEditModeLayoutAttention()
    if Offhand.isForever then return false, "forever" end
    if InCombatLockdown and InCombatLockdown() then return false, "combat" end
    if not Offhand.db or not Offhand.db.enabled then return false, "disabled" end
    local rect = self:GetRect()
    if not rect.isSpanned then return false, "span" end
    if type(OffhandCharDB) == "table" and OffhandCharDB.mainhandLayoutDeferred then
        return false, "deferred"
    end
    if type(Offhand.HasBlizzardEditMode) ~= "function"
        or not Offhand:HasBlizzardEditMode() then return false, "unsupported" end

    EnsureEditModeLoaded()
    if not C_EditMode or type(C_EditMode.GetLayouts) ~= "function"
        or type(C_EditMode.SaveLayouts) ~= "function" then
        return false, "api"
    end
    local data = EditModeData()
    if not data then return false, "unavailable" end
    local presets = Presets()
    if #presets == 0 then return false, "presets" end
    if ControllerMode(presets) then return false, "gamepad" end

    local status = self:GetLayoutStatus()
    if not status.configured then return true, "missing" end
    if not status.currentGeometry then return true, "stale" end
    return false, "ready"
end

function Mainhand:GetEditModeDiagnostics(compact)
    local needsAttention, reason = self:NeedsEditModeLayoutAttention()
    local status = self:GetLayoutStatus()
    local data = EditModeData()
    local active = data and data.activeLayout or "unavailable"
    local fit = string.format(" | NativeFit=%s/%s/%s | Source=%s", tostring(status.fitStatus or "not-recorded"),
        tostring(status.fitMoved or 0), tostring(status.fitSkipped or 0), tostring(status.sourceName or "unknown"))
    if compact then
        return string.format("Active=%s | Generated=%s | Geometry=%s | Attention=%s/%s | Gamepad=%s | LastFailure=%s",
            tostring(active),
            status.configured and tostring(status.generatedName or "recorded") or "none",
            status.configured and (status.currentGeometry and "current" or "stale") or "none",
            needsAttention and "yes" or "no", tostring(reason or "unknown"),
            NativeGamepadInterface() and "yes" or "no", tostring(self.lastLayoutFailure or "none")) .. fit
    end
    return string.format(
        "Supported=%s | API=%s/%s | Active=%s | Generated=%s | Geometry=%s | Attention=%s/%s | Repair=%s/%s | GamepadMenu=%s | GamepadPanels=%s | GamepadReticle=%s | GamepadBack=%s | LastFailure=%s | GamepadLoot=%s",
        type(Offhand.HasBlizzardEditMode) == "function"
            and Offhand:HasBlizzardEditMode() and "yes" or "no",
        C_EditMode and type(C_EditMode.GetLayouts) == "function" and "read" or "none",
        C_EditMode and type(C_EditMode.SaveLayouts) == "function" and "write" or "none",
        tostring(active),
        status.configured and tostring(status.generatedName or "recorded") or "none",
        status.configured and (status.currentGeometry and "current" or "stale") or "none",
        needsAttention and "yes" or "no", tostring(reason or "unknown"),
        tostring(status.protectedRepairCandidate or "none"),
        tostring(status.protectedRepairSystems or 0),
        tostring(self:GetForeverGamepadMainMenuDiagnostics()),
        self:GetForeverGamepadDestinationPanelDiagnostics(), tostring(self:GetForeverGamepadReticleDiagnostics()),
        Offhand.WorkspaceBehavior and Offhand.WorkspaceBehavior.GetGamepadWorkspaceBackDiagnostics
            and Offhand.WorkspaceBehavior:GetGamepadWorkspaceBackDiagnostics() or "unavailable",
        tostring(self.lastLayoutFailure or "none"),
        self:GetForeverGamepadLootDiagnostics()) .. fit
end

-- Forever can download an older character list while retaining the new
-- account fallback. Keep one pair of native exports per character. Never
-- restore on login, select by a stale ID or treat a fallback as a personal HUD.
local function LayoutExport(layout)
    local encode = C_EditMode.ConvertLayoutInfoToString
    if type(encode) ~= "function" then return end
    local ok, text = pcall(encode, layout)
    if ok and type(text) == "string" and #text > 0 and #text <= 32768 then return text end
end

-- The library has its own ownership records. Share only the native codec,
-- layout lookup and slot arithmetic, never the setup or transfer tickets.
if Offhand.isForever or Offhand.isRetail then
    Mainhand.LibraryNative = {
        read = EditModeData, presets = Presets, active = ResolveActiveLayout,
        encode = LayoutExport, copy = DeepCopy, owners = LayoutOwnershipSignature,
        insertIndex = LayoutInsertIndex, insert = InsertNativeLayout,
    }
end

local function RememberTransferSource(source, fallback)
    if type(OffhandCharDB) ~= "table" then return end
    OffhandCharDB.hudTransferBackup = nil
    local record = CharacterModeRecord(false)
    local guid = UnitGUID and UnitGUID("player")
    if not guid or not record or record.ownerGUID ~= guid or record.generatedName ~= source.layoutName
        or not ForeverCharacterLayoutType() or source.layoutType ~= ForeverCharacterLayoutType()
        or not fallback or fallback.layoutType ~= Enum.EditModeLayoutType.Account
        or type(C_EditMode.ConvertStringToLayoutInfo) ~= "function" then return end
    local original, copy = LayoutExport(source), LayoutExport(fallback)
    if original and copy then
        OffhandCharDB.hudTransferBackup = {
            version = 1, ownerGUID = guid, generatedName = source.layoutName,
            geometrySignature = record.geometrySignature, ownershipSignature = record.ownershipSignature,
            fallbackName = fallback.layoutName, fallback = copy, original = original,
        }
    end
end

-- Only an explicit setup retry with the exact saved fallback active may
-- recreate the missing row. The usual free-slot and readback checks still run.
local function RecoverTransferSource(record, active, geometry, guid)
    local backup = OffhandCharDB.hudTransferBackup
    if type(backup) ~= "table" or backup.version ~= 1 or not guid or backup.ownerGUID ~= guid
        or record.ownerGUID ~= guid or backup.generatedName ~= record.generatedName
        or backup.geometrySignature ~= record.geometrySignature or not GeometrySignaturesMatch(record.geometrySignature, geometry)
        or record.ownershipSignature ~= backup.ownershipSignature or record.ownershipSignature ~= LayoutOwnershipSignature()
        or active.layoutType ~= Enum.EditModeLayoutType.Account or active.layoutName ~= backup.fallbackName
        or type(backup.original) ~= "string" or #backup.original > 32768
        or type(backup.fallback) ~= "string" or LayoutExport(active) ~= backup.fallback
        or type(C_EditMode.ConvertStringToLayoutInfo) ~= "function" then return end
    local ok, row = pcall(C_EditMode.ConvertStringToLayoutInfo, backup.original)
    if not ok or type(row) ~= "table" or type(row.systems) ~= "table" or #row.systems == 0 then return end
    row.layoutName, row.layoutType = record.generatedName, ForeverCharacterLayoutType()
    if LayoutExport(row) == backup.original then return row end
end

-- Snapshot before the native write, including saves that error or whose
-- updated row only becomes readable on a later UI turn.
local function BackupGeneratedLayout(layout, record, guid)
    if type(OffhandCharDB.mainhandLayoutBackups) ~= "table" then OffhandCharDB.mainhandLayoutBackups = {} end
    local backups = OffhandCharDB.mainhandLayoutBackups
    local key = layout.layoutName
    local prior = backups[key]
    local priorOwner = type(prior) == "table" and type(prior.record) == "table" and prior.record.ownerGUID
    if prior and guid and priorOwner ~= guid then key = key .. "@" .. guid end
    if not backups[key] then backups[key] = {layout = DeepCopy(layout), record = DeepCopy(record)} end
end

local function OwnsModernCopy(record, id, guid)
    return record.version == 1 and record.sourcePreset and record.sourceID == 1
        and record.generatedID == id and not record.controllerLayout and not record.activationPending
        and guid and record.ownerGUID == guid
end

-- Setup guidance is about the HUD in use, even if another copy is
-- preferred. A matching name alone is insufficient after a slot reorder.
function Mainhand:HasActiveMainhandHUD(data)
    local id = data and tonumber(data.activeLayout)
    local row = id and data.layouts and data.layouts[id - 3]
    local guid = UnitGUID and UnitGUID("player")
    if not Offhand.isForever or not guid or type(OffhandCharDB) ~= "table"
        or not row or not row.layoutType or row.layoutType ~= ForeverCharacterLayoutType()
        or not IsNamedForPlayer(row.layoutName, UnitName("player"), false) then return false end
    local record = ActiveRecord(row.layoutName, guid)
    return record and OwnsModernCopy(record, id, guid) and record.modernProjection == 1
        and type(record.geometrySignature) == "string" and record.geometrySignature:match(":1$")
        and SameHUDSpan(record.geometrySignature, self:GetGeometrySignature()) or false
end

-- A scale notification can remain pending throughout login. Accept the
-- existing span only when the physical client, UIParent, saved Companion
-- plan and current game rect all agree. READY alone can be a stale reading.
function Bottom.ExactSpan(rect)
    local plan = _G.OffhandCompanionTopology
    if type(plan) ~= "table" or not GetPhysicalScreenSize then return false end
    local w, h = GetPhysicalScreenSize()
    if not w or not h or h <= 0 or w <= 0 or plan.physicalWidth ~= w or plan.physicalHeight ~= h
        or math.abs(UIParent:GetWidth()/UIParent:GetHeight() - w/h) > .001 then return false end
    local current, metrics = Geometry.GetCurrentRect()
    return current.isSpanned and metrics.companionTopology and metrics.topologyStatus == "READY"
        and not metrics.companionFallbackFromManual and current.left == rect.left and current.right == rect.right
        and current.bottom == rect.bottom and current.top == rect.top
end

-- FinishDisplay clears its timer before applying the final layout and
-- clears the transition flag afterwards. Recheck an unconfirmed span on
-- the next frame, but never carry a correction into another generation.
function Bottom.Ready(rect)
    if not Offhand._displayGeometryTransitionActive or Bottom.ExactSpan(rect) then return true end
    local generation = Offhand._displayGeometryGeneration
    if generation and not Offhand._displayDebounceTimer and Bottom.pending ~= generation
        and C_Timer and C_Timer.After then
        Bottom.pending = generation
        C_Timer.After(0, function()
            if Bottom.pending ~= generation then return end
            Bottom.pending = nil
            if not Offhand._loggingOut and not Offhand._displayGeometryTransitionActive
                and Offhand._displayGeometryGeneration == generation then
                Mainhand:RefreshModernRoots()
            end
        end)
    end
    return false
end

-- A profile restore can leave a generated character row without its
-- scale record. Recognize only the complete native-scale Modern group.
-- This is evidence for live positioning, never for ownership or saving.
function Bottom.Recover(layout, modern, rect, id, shift)
    local manager = _G.EditModeManagerFrame
    local player, guid = UnitName and UnitName("player"), UnitGUID and UnitGUID("player")
    local gamepad = Enum.InputDeviceInterfaceType and Enum.InputDeviceInterfaceType.Gamepad
    if not shift or not rect.isSpanned or not player or not guid or not modern or not layout
        or rect.left < -.1 or rect.bottom < -.1 or rect.left >= rect.right or rect.bottom >= rect.top
        or rect.right > UIParent:GetWidth()+.1 or rect.top > UIParent:GetHeight()+.1
        or not manager or not manager.GetRegisteredSystemFrame or manager.editModeActive
        or (manager.IsShown and manager:IsShown())
        or (Offhand.GetHUDLayoutProvider and Offhand.GetHUDLayoutProvider())
        or not ForeverCharacterLayoutType() or layout.layoutType ~= ForeverCharacterLayoutType()
        or (gamepad and layout.interfaceStyle == gamepad)
        or not IsNamedForPlayer(layout.layoutName, player, false)
        or IsManualLayoutName(layout.layoutName) ~= IsManualSpannedGeometry() then return end
    local function conflicts(row)
        return type(row) == "table" and row.generatedName == layout.layoutName
            and (row.nativeBottomShift ~= nil or not OwnsModernCopy(row, id, guid)
                or (row.ownerName and row.ownerName ~= player))
    end
    if type(OffhandCharDB) == "table" then
        if conflicts(OffhandCharDB.mainhandLayout) then return end
        local modes = OffhandCharDB.mainhandLayoutsByMode
        if type(modes) == "table" then
            for _, row in pairs(modes) do if conflicts(row) then return end end
        end
    end
    local menu, bar = MenuRoot(layout)
    local _, baseBar = MenuRoot(modern)
    -- The preset can contain stack hints absent from Blizzard's saved row.
    if not menu or not bar or not baseBar or not AnchorInfoMatches(bar, baseBar) then return end
    shift.menu = true
    local anchors = Bottom.Defaults(layout, modern, shift)
    local pair = Bottom.Pair(layout, false)
    if pair and anchors and anchors[menu] and anchors[pair[1]] and anchors[pair[2]]
        and not ExternallyOwnedSystem(pair[1]) and not ExternallyOwnedSystem(pair[2]) and Bottom.Ready(rect) then
        return anchors
    end
end

-- A different character copy is preferred. Only repair the two proven
-- defaults in the active row. Do not run a full refit or change preferences.
local function RefreshAlternateUnitPair(data, index, record, source, rect)
    local writeData = DeepCopy(data)
    local layout = writeData.layouts[index]
    local pair = Bottom.Project(layout, source, rect)
    if not pair then
        if Bottom.IsProjected(layout, source, rect) then return true, record.generatedName, 0, "applied" end
        return false, "stale"
    end
    local native = Bottom.Save(layout, source, rect, true)
    BackupGeneratedLayout(data.layouts[index], record, record.ownerGUID)
    local ok, result = pcall(C_EditMode.SaveLayouts, writeData)
    if not ok or result == false then return false, "save" end
    local current = EditModeData()
    local saved = current and current.layouts[index]
    if not saved or current.activeLayout ~= data.activeLayout or saved.layoutName ~= record.generatedName
        or saved.layoutType ~= layout.layoutType or not Bottom.Matches(Bottom.Pair(saved, false), pair) then
        return false, "save"
    end
    record.nativeBottomShift = native
    return true, record.generatedName, 2, "active"
end

function Mainhand:CreateOrUpdateEditModeLayout(options)
    options = type(options) == "table" and options or nil
    local repairFrameName = options and options.repairFrameName or nil
    local repairSystems = options and options.repairSystems
    -- The loss-of-control preview has no selective rebuild. In particular,
    -- never regenerate an inactive character copy from an unrelated preset.
    if Offhand.isForever and repairFrameName == "LossOfControlFrame" then
        return false, "repair-system"
    end
    if InCombatLockdown and InCombatLockdown() then return false, "combat" end
    if not Offhand.db or not Offhand.db.enabled then return false, "disabled" end
    if Offhand._displayGeometryTransitionActive then return false, "span" end
    local rect = self:GetRect()
    if not rect.isSpanned then return false, "span" end
    -- An external controller addon remains the owner of its protected HUD.
    -- Forever's native Gamepad interface can use a custom Edit Mode layout on
    -- current beta builds, but the built-in preset itself remains read-only.
    if HasExternalController() then return false, "gamepad" end
    local provider = Offhand.GetHUDLayoutProvider and Offhand.GetHUDLayoutProvider()
    if provider then
        if repairSystems or repairFrameName then return false, "repair-system" end
        return provider:Generate(rect)
    end
    local nativeGamepadLayout = Offhand.isForever and NativeGamepadInterface()
    EnsureEditModeLoaded()
    if not C_EditMode or type(C_EditMode.GetLayouts) ~= "function" then
        return false, "read-api"
    end
    if type(C_EditMode.SaveLayouts) ~= "function" then return false, "save-api" end
    local manager = _G.EditModeManagerFrame
    if manager and ((manager.IsShown and manager:IsShown()) or manager.editModeActive) then
        return false, "open"
    end

    local data = EditModeData()
    if not data then return false, "unavailable" end
    local presets = Presets()
    if #presets == 0 then return false, "presets" end
    local controllerLayout = ControllerMode(presets)
    if controllerLayout and not nativeGamepadLayout then return false, "gamepad" end
    if type(OffhandCharDB) ~= "table" then return false, "state" end

    local record = OffhandCharDB.mainhandLayout
    local modeRecord = CharacterModeRecord(controllerLayout)
    local characterType = ForeverCharacterLayoutType()
    local playerName = UnitName and UnitName("player") or nil
    if characterType and not playerName then return false, "state" end
    if modeRecord and modeRecord.ownerName and playerName and modeRecord.ownerName ~= playerName then
        modeRecord = nil
    end
    local playerGUID = UnitGUID and UnitGUID("player")
    if modeRecord and modeRecord.ownerGUID and playerGUID and modeRecord.ownerGUID ~= playerGUID then
        modeRecord = nil
    end
    local matchingRecord = modeRecord
        and IsCurrentCharacterLayoutName(modeRecord.generatedName, controllerLayout)
        and modeRecord or nil
    local source, sourceID, sourceIndex, sourcePreset
    local activeSource, activeSourceID, activeSourceIndex, activeSourcePreset = ResolveActiveLayout(data, presets)
    local activeName = activeSource and LayoutName(activeSource, "")
    -- The active character copy can differ from the preferred copy. Never
    -- rebuild the preferred row from an alternate layout's live frames.
    if characterType and matchingRecord and activeName and activeName ~= matchingRecord.generatedName
        and activeSource.layoutType == characterType and IsCurrentCharacterLayoutName(activeName, controllerLayout) then
        local records = OffhandCharDB.mainhandLayoutsByMode
        local key = LayoutModeKey(controllerLayout, IsManualSpannedGeometry()) .. ":" .. activeName
        local alternate = type(records) == "table" and records[key]
        if type(alternate) == "table" then
            if not (options and options.refreshModern) and not controllerLayout and not repairFrameName and not repairSystems
                and alternate.generatedName == activeName and OwnsModernCopy(alternate, activeSourceID, playerGUID)
                and (not alternate.ownerName or alternate.ownerName == playerName)
                and alternate.geometrySignature == self:GetGeometrySignature()
                and IsNamedForPlayer(activeName, playerName, false) then
                return RefreshAlternateUnitPair(data, activeSourceIndex, alternate, presets[1], rect)
            end
            return false, "stale"
        end
    end
    local refresh = options and options.refreshModern
    if refresh then
        if type(refresh) ~= "table" or not matchingRecord or matchingRecord.generatedName ~= refresh.name
            or refresh.id ~= matchingRecord.generatedID or not activeSourcePreset or activeSourceID ~= 1
            or repairSystems or repairFrameName then return false, "stale" end
        local valid, action = self:CanRefreshRestoredLayout(refresh.name, true, refresh.session)
        if not valid or action ~= "project" then return false, "stale" end
    end
    local explicitSource = not nativeGamepadLayout and not repairFrameName and not repairSystems and activeSource
        and not (IsCharacterLayoutName(activeName) or IsSharedLayoutName(activeName, false)
            or IsSharedLayoutName(activeName, true) or IsTransferFallbackName(activeName))
    if nativeGamepadLayout then
        -- Old beta builds could leave a controller record pointing at Classic
        -- after rejecting custom-layout activation. Always rebuild a Gamepad
        -- layout from the live Gamepad preset, never from that stale record or
        -- from an already translated custom layout.
        source, sourceID = FindGamepadPreset(presets)
        if source then sourceIndex, sourcePreset = sourceID, true end
        if not source then
            local activeSource, activeID, activeIndex, activePreset =
                ResolveActiveLayout(data, presets)
            if activePreset then
                source, sourceID, sourceIndex, sourcePreset =
                    activeSource, activeID, activeIndex, true
            end
        end
    elseif explicitSource then
        -- A deliberate Create after selecting Modern or another user layout
        -- must use that choice, not silently revive the previous source.
        source, sourceID, sourceIndex, sourcePreset = activeSource, activeSourceID, activeSourceIndex, activeSourcePreset
    elseif modeRecord and modeRecord.sourcePreset and tonumber(modeRecord.sourceID) then
        -- Source provenance is safe to reuse even when an older account-global
        -- fallback attached another character's generated target to this DB.
        -- This rebuilds the current character from Modern/Classic rather than
        -- copying the other character's custom layout.
        local wanted = tonumber(modeRecord.sourceID)
        local named, namedID, namedIndex, namedPreset =
            FindNamedLayout(data, presets, modeRecord.sourceName)
        if named and namedPreset then
            source, sourceID, sourceIndex, sourcePreset = named, namedID, namedIndex, true
        end
        for index, layout in ipairs(presets) do
            if not source and index == wanted then
                source, sourceID, sourceIndex, sourcePreset = layout, wanted, index, true
                break
            end
        end
    elseif modeRecord and type(modeRecord.sourceName) == "string" then
        source, sourceID, sourceIndex, sourcePreset =
            FindNamedLayout(data, presets, modeRecord.sourceName)
    end
    local sourceFromActive = not source
    if sourceFromActive then source, sourceID, sourceIndex, sourcePreset = ResolveActiveLayout(data, presets) end
    if not source then return false, "source" end
    -- A fresh character may start on an account layout made for another span.
    -- Rebuild from its original source, never translate an already moved HUD.
    if not modeRecord or (characterType and sourceFromActive) then
        local registry = type(OffhandDB) == "table" and OffhandDB.sharedMainhandLayouts
        local prior = type(registry) == "table" and registry[LayoutName(source, "")]
        if type(prior) == "table" and prior.version == 1 and prior.client == SharedLayoutClient() then
            local original, originalID, originalIndex, originalPreset = FindNamedLayout(data, presets, prior.sourceName)
            if not original or original == source then return false, "source" end
            source, sourceID, sourceIndex, sourcePreset = original, originalID, originalIndex, originalPreset
        elseif IsCharacterLayoutName(LayoutName(source))
            or IsTransferFallbackName(LayoutName(source, "")) then
            -- A legacy account row may have no provenance at all. Never use
            -- another incarnation/character's already-translated HUD as source.
            source, sourceID, sourceIndex, sourcePreset = presets[1], 1, 1, true
        end
    end
    -- Fitting Modern with another HUD suite must not overwrite the previous
    -- suite's Blizzard systems. Reuse its own verified row on a return trip.
    if characterType and matchingRecord and explicitSource and activeSourcePreset and activeSourceID == 1
        and not controllerLayout and not refresh and not IsManualSpannedGeometry() then
        local ownership = LayoutOwnershipSignature()
        if DifferentLayoutSuite(matchingRecord.ownershipSignature, ownership) then
            matchingRecord = nil
            for _, other in pairs(OffhandCharDB.mainhandLayoutsByMode or {}) do
                if type(other) == "table" and playerGUID and other.ownerGUID == playerGUID
                    and not other.controllerLayout and other.ownershipSignature == ownership
                    and IsCurrentCharacterLayoutName(other.generatedName, false)
                    and GeometrySignaturesMatch(other.geometrySignature, self:GetGeometrySignature()) then
                    local row = FindNamedLayout(data, presets, other.generatedName)
                    if row and row.layoutType == characterType then matchingRecord = other; break end
                end
            end
        end
    end
    local generatedName = matchingRecord and matchingRecord.generatedName or nil
    local generated, _, generatedIndex = FindNamedLayout(data, presets, generatedName)
    local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
    local separateSpan = characterType and generated and generated.layoutType == characterType
        and metrics and metrics.companionTopology and metrics.isSpanned
        and matchingRecord.geometrySignature and not GeometrySignaturesMatch(matchingRecord.geometrySignature, self:GetGeometrySignature())
    if separateSpan then
        if repairFrameName or repairSystems then return false, "stale" end
        -- Use the original source for a new fit. Never translate or overwrite
        -- the full-height HUD to accommodate a shorter Companion workspace.
        if not explicitSource then
            local available = self:GetCharacterSetupLayoutStatus()
            if available.available and not available.transferReview then
                local used, name, moved = self:UseExistingEditModeLayout(available.name, true)
                if not used then return false, name end
                return true, name, moved, "active"
            end
        end
        generatedName, generated, generatedIndex = nil, nil, nil
    end
    local legacyLayout, previousAccountLayout
    if characterType and (not generated or generated.layoutType ~= characterType) then
        if generated and GeometrySignaturesMatch(matchingRecord.geometrySignature, self:GetGeometrySignature()) then
            previousAccountLayout = generated
            if not repairFrameName and not repairSystems
                and SharedLayoutRecord(generatedName, controllerLayout) then
                legacyLayout = generated
            end
        end
        generatedName, generated, generatedIndex = nil, nil, nil
    end
    -- Explicit full setup can promote this character's already-positioned legacy
    -- layout. Preserve its actual anchors instead of rebuilding from Modern and
    -- losing the adjustments that made the individual layout accurate.
    if Offhand.isRetail and not Offhand.isForever and generated and matchingRecord
        and matchingRecord.geometrySignature == self:GetGeometrySignature()
        and not IsSharedLayoutName(generatedName, controllerLayout)
        and not repairFrameName and not repairSystems then
        legacyLayout = generated
        generatedName, generated, generatedIndex = nil, nil, nil
        for index, candidate in ipairs(data.layouts) do
            if SharedLayoutRecord(LayoutName(candidate), controllerLayout) then
                generatedName, generated, generatedIndex = LayoutName(candidate), candidate, index
                break
            end
        end
    end
    -- SaveLayouts can succeed before a later activation step fails. Recover
    -- that exact Offhand-owned row on retry so an interrupted transaction does
    -- not create a suffixed duplicate or consume another custom-layout slot.
    if not characterType and not generated and not matchingRecord and (not Offhand.isRetail or Offhand.isForever) then
        local player = UnitName and UnitName("player") or nil
        local expectedName = LegacyCharacterLayoutName(player, controllerLayout)
        local orphan, _, orphanIndex = FindNamedLayout(data, presets, expectedName)
        if orphan and orphanIndex then
            generatedName = expectedName
            generated = orphan
            generatedIndex = orphanIndex
        end
    end
    -- Forever already persisted the selected protected-frame layout before the
    -- generated-layout provenance record was introduced. Reuse that exact
    -- Offhand-owned layout when the newer record is absent or stale. Without
    -- this bridge, a character at Blizzard's custom-layout cap is told to make
    -- a sixth layout even though its existing Mainhand layout is available.
    if not characterType and not generated and Offhand.isForever and not controllerLayout
        and not (type(record) == "table" and record.controllerLayout == true) then
        local preferredName = OffhandCharDB.foreverEditModeLayoutName
        if IsCurrentCharacterLayoutName(preferredName, false) and not SharedLayoutRecord(preferredName, false) then
            local preferred, _, preferredIndex = FindNamedLayout(data, presets, preferredName)
            if preferred and preferredIndex then
                generatedName = preferredName
                generated = preferred
                generatedIndex = preferredIndex
            end
        end
    end
    -- Setup is an explicit player action. Adopt an existing compatible account
    -- layout without rewriting it, preserving edits made by another character.
    -- A name alone is not proof of ownership or compatible monitor geometry.
    if not characterType and not generated and not legacyLayout and not repairFrameName and not repairSystems then
        for index, candidate in ipairs(data.layouts) do
            local name = LayoutName(candidate, "")
            local shared = SharedLayoutRecord(name, controllerLayout)
            if shared then
                local targetID = (Offhand.isForever and 3 or #presets) + index
                local active = tonumber(data.activeLayout) == targetID
                if not active and type(C_EditMode.SetActiveLayout) == "function" then
                    local called, result = Mainhand:ActivateNativeLayout(targetID)
                    local current = EditModeData()
                    active = called and result ~= false and current
                        and tonumber(current.activeLayout) == targetID or false
                end
                if not active and not Offhand.isForever then return false, "activate-api" end
                OffhandCharDB.mainhandLayout = {
                    version = 1, generatedName = name, generatedID = targetID,
                    sourceName = source == candidate and shared.sourceName or LayoutName(source),
                    sourceID = source == candidate and shared.sourceID or sourceID,
                    sourcePreset = source == candidate and shared.sourcePreset or sourcePreset == true,
                    geometrySignature = self:GetGeometrySignature(),
                    movedSystems = shared.movedSystems, controllerLayout = controllerLayout and true or nil,
                    ownerName = UnitName and UnitName("player") or nil,
                    ownerGUID = playerGUID,
                    activationPending = not active and true or nil,
                }
                OffhandCharDB.mainhandLayoutDeferred = nil
                OffhandCharDB.hudSetupReminder = nil
                OffhandCharDB.hudSetupReminderDeclined = nil
                OffhandCharDB.mainhandWindowedLayout = nil
                OffhandCharDB.mainhandWindowedManualLayout = nil
                if Offhand.isForever then
                    if active then
                        local nameKey, idKey = Offhand:GetForeverLayoutKeys(controllerLayout)
                        OffhandCharDB[nameKey], OffhandCharDB[idKey] = name, targetID
                        OffhandCharDB.foreverEditModeLegacyRecovery = nil
                        OffhandCharDB.foreverEditModeRecovery = nil
                    end
                    if Offhand.ForeverPersistence and Offhand.ForeverPersistence.SaveProfileSnapshot then
                        Offhand.ForeverPersistence:SaveProfileSnapshot(true)
                    end
                else
                    OffhandCharDB.editModeLayoutName = name
                end
                return true, name, shared.movedSystems or 0, active and "active" or "select"
            end
        end
    end
    local recoveredSource
    if characterType and matchingRecord and not generated and not legacyLayout and not separateSpan
        and not controllerLayout and not repairFrameName and not repairSystems and activeName
        and IsTransferFallbackName(activeName) and IsNamedForPlayer(matchingRecord.generatedName, playerName, false)
        and IsManualLayoutName(matchingRecord.generatedName) == IsManualSpannedGeometry()
        and not FindNamedLayout(data, presets, matchingRecord.generatedName) then
        recoveredSource = RecoverTransferSource(matchingRecord, activeSource, self:GetGeometrySignature(), playerGUID)
        if recoveredSource then legacyLayout, generatedName = recoveredSource, matchingRecord.generatedName end
    end
    if not generatedName then
        local manual = IsManualSpannedGeometry()
        local base = characterType and CharacterLayoutBaseName(playerName, controllerLayout, manual)
            or GeneratedLayoutBaseName(controllerLayout)
        generatedName = UniqueLayoutName(data, base)
    end

    local repairExtra = IsExtraAbilityRecovery(repairFrameName)
    local repairEncounter = IsEncounterRecovery(repairFrameName)
    local repairCastBar = IsCastBarRecovery(repairFrameName)
    local targeted = repairExtra or repairEncounter or repairCastBar
    local selective = type(repairSystems) == "table" and #repairSystems > 0
    -- Targeted recovery preserves the other systems in the existing generated
    -- layout, including edits made since it was first created.
    local selectiveSource = selective and ResolveActiveLayout(data, presets) or nil
    local encounterSource = (repairEncounter or repairCastBar) and ResolveActiveLayout(data, presets) or nil
    local preserveGenerated = (Offhand.isForever or Offhand.isRetail) and manager
        and type(manager.GetRegisteredSystemFrame) == "function"
        and not controllerLayout and not targeted and not selective and generated and matchingRecord
        and matchingRecord.geometrySignature == self:GetGeometrySignature()
        and (refresh or (not explicitSource and generated == activeSource))
    if refresh and (not preserveGenerated or legacyLayout or generated.layoutName ~= refresh.name) then
        return false, "stale"
    end
    local layout = DeepCopy(legacyLayout or selectiveSource or encounterSource or (preserveGenerated and generated)
        or (targeted and (generated or previousAccountLayout or source) or source))
    -- Prepare the native fallback before taking external ownership snapshots.
    -- Both rows are now non-default, so normal projection cannot move them twice.
    local projectedPair
    if characterType and not controllerLayout and not repairFrameName and not repairSystems
        and not recoveredSource and not legacyLayout and sourcePreset and sourceID == 1
        and (not preserveGenerated or (generated.layoutType == characterType
            and OwnsModernCopy(matchingRecord, refresh and refresh.id or activeSourceID, playerGUID))) then
        projectedPair = Bottom.Project(layout, source, rect)
    end
    local sourceDefaults = {}
    local externallyOwned = {}
    for index, entry in ipairs(layout.systems or {}) do
        sourceDefaults[index] = entry.isInDefaultPosition ~= false and not ExternallyOwnedSystem(entry)
        if ExternallyOwnedSystem(entry) then externallyOwned[index] = DeepCopy(entry) end
    end
    local editModeSystems = Enum and Enum.EditModeSystem
    local actionIndices = Enum and Enum.EditModeActionBarSystemIndices
    local foreverActionSystem = editModeSystems and editModeSystems.ActionBar
    local foreverClassBar = actionIndices and actionIndices.ClassBar
    -- A restored suite layout can still have Blizzard's default chat anchor
    -- on the workspace. Translating or fitting it onto the game monitor puts
    -- the edit box over Bar 2. Respect the visible dock on repeat fits too.
    local workspaceChatSystem
    if preserveGenerated and Offhand.isForever and editModeSystems and editModeSystems.ChatFrame
        and _G.ChatFrame1 and Offhand.API and Offhand.API.IsFrameOnWorkspace
        and Offhand.API.IsFrameOnWorkspace(_G.ChatFrame1) then
        workspaceChatSystem = editModeSystems.ChatFrame
    end
    local moved, transformed, foreverStatus = 0, {}, {}
    local modern = not legacyLayout and not targeted and not selective and not recoveredSource
        and not controllerLayout and sourcePreset and sourceID == 1 and ModernSpan(source, rect)
    if legacyLayout then moved = matchingRecord.movedSystems or #(layout.systems or {}) end
    if preserveGenerated then moved = matchingRecord.movedSystems or #(layout.systems or {}) end
    if modern then
        moved = math.max(moved, (ProjectModern(layout, source, rect, preserveGenerated and matchingRecord)))
    elseif preserveGenerated and not repairFrameName then
        if Offhand.isForever then
            moved = moved + RepairGeneratedForeverStatus(layout, source, rect, foreverStatus)
        elseif Offhand.isRetail then
            moved = moved + RebaseRetailStatusChain(layout, rect, sourceDefaults, transformed, source)
        end
    end
    -- A suite can leave Blizzard defaults untouched in an otherwise fitted
    -- character layout. When those systems return to Blizzard, refresh only
    -- defaults on the preserved copy. Translating the original preset instead
    -- would discard edits. Clamping the two unit frames independently would
    -- lose the player/target spacing around Mainhand's center.
    local refreshDefaults = preserveGenerated and Offhand.isForever and not repairFrameName
        and matchingRecord.ownershipSignature and matchingRecord.ownershipSignature ~= LayoutOwnershipSignature()
    local fitDefaults = not modern and not legacyLayout and (not preserveGenerated or refreshDefaults)
        and not targeted and not selective
    if fitDefaults then
        local translated
        translated, transformed = TransformLayout(layout, rect, function(entry)
            if workspaceChatSystem ~= nil and entry.system == workspaceChatSystem then return true end
            -- Forever's empty MultiCast/Totem Edit Mode preview can call
            -- C_TooltipInfo.GetSpellByID(nil) after an addon-generated relocation.
            -- Leave this ambiguous ClassBar entry exactly where the source layout
            -- put it; stance, pet and possess have their own unambiguous indices.
            return ExternallyOwnedSystem(entry) or (Offhand.isForever and foreverActionSystem ~= nil and foreverClassBar ~= nil
                and entry.system == foreverActionSystem and entry.systemIndex == foreverClassBar)
        end)
        moved = moved + translated
        RefineStandardHUDLayout(layout, rect, sourceDefaults, controllerLayout, foreverStatus)
        if Offhand.isRetail and not controllerLayout then
            moved = moved + RebaseRetailStatusChain(layout, rect, sourceDefaults, transformed)
        end
    end
    local groupMoved, groupRepaired = 0, 0
    if fitDefaults then
        groupMoved, groupRepaired = RefineGroupHUDLayout(layout, rect, sourceDefaults,
            transformed, repairFrameName)
    end
    moved = moved + groupMoved
    local extraMoved, extraRepaired = RefineExtraAbilityRecovery(layout, rect, transformed, repairFrameName)
    moved = moved + extraMoved
    local encounterRepaired = RefineEncounterRecovery(layout, rect, repairFrameName)
    moved = moved + encounterRepaired
    local castBarRepaired = RefineCastBarRecovery(layout, rect, repairFrameName)
    moved = moved + castBarRepaired
    if selective then
        for _, request in ipairs(repairSystems) do
            local found
            for _, entry in ipairs(layout.systems or {}) do
                if entry.system == request.system
                    and (request.systemIndex == nil or entry.systemIndex == request.systemIndex) then
                    if ExternallyOwnedSystem(entry) then return false, "external" end
                    entry.anchorInfo = DeepCopy(request.anchorInfo)
                    entry.isInDefaultPosition = false
                    moved, found = moved + 1, true
                    break
                end
            end
            if not found then return false, "repair-system", LayoutName(source, "layout"), 0 end
        end
    end
    if repairExtra and extraRepaired == 0 then
        return false, "repair-system", LayoutName(source, "layout"), moved
    end
    if repairEncounter and encounterRepaired == 0 then
        return false, "repair-system", LayoutName(source, "layout"), moved
    end
    if repairCastBar and castBarRepaired == 0 then
        return false, "repair-system", LayoutName(source, "layout"), moved
    end
    if IsGroupRecoveryFrame(repairFrameName) and groupRepaired == 0 then
        return false, "repair-system", LayoutName(source, "layout"), moved
    end
    -- Refinement can inspect neighbouring native systems. Restore external
    -- entries byte-for-byte even if a requested repair traversed that group.
    for index, entry in pairs(externallyOwned) do layout.systems[index] = entry end
    if projectedPair then moved = moved + 2 end
    local fitMoved, fitSkipped, fitStatus = 0, 0, "not-requested"
    -- The verified transfer export already contains the user's edits for
    -- this geometry. Fitting against the active fallback can shift them.
    if not modern and not recoveredSource and not targeted and not selective and not controllerLayout then
        fitMoved, fitSkipped, fitStatus = FitNativeHUDLayout(layout, rect, sourceDefaults, workspaceChatSystem)
        moved = moved + fitMoved
    end
    CenterForeverStatus(layout, rect, foreverStatus)
    local nativeBottomShift = generated and generated == activeSource and matchingRecord
        and matchingRecord.nativeBottomShift or nil
    if projectedPair then
        nativeBottomShift = Bottom.Save(layout, source, rect, false, nativeBottomShift)
        projectedPair = Bottom.Pair(layout, false)
    end
    -- A reported preview can outlive a layout that already contains the same
    -- repair. Saving that active layout again cannot justify another reload.
    if repairFrameName and generated and generated == activeSource
        and generated.interfaceStyle == layout.interfaceStyle
        and SameLayoutData(generated.systems, layout.systems) then
        return false, "repair-system", generatedName, 0
    end
    if moved == 0 and not characterType then return false, "already", LayoutName(source, "layout"), 0 end

    layout.layoutName = generatedName
    layout.layoutIndex = nil
    local layoutTypes = Enum and Enum.EditModeLayoutType
    local targetType = characterType or (layoutTypes and layoutTypes.Account)
    local typedSlots = targetType ~= nil and layoutTypes.Character ~= nil
    if targetType ~= nil then layout.layoutType = targetType end

    local targetIndex = generatedIndex
    if not generated then
        local maximum = Constants and Constants.EditModeConsts
            and Constants.EditModeConsts.EditModeMaxLayoutsPerType
        if typedSlots then
            local precedingType = characterType and layoutTypes.Account or nil
            targetIndex = LayoutInsertIndex(data.layouts, targetType, precedingType, maximum)
            if not targetIndex then return false, "maximum" end
        else
            if type(maximum) == "number" and #data.layouts >= maximum then return false, "maximum" end
            targetIndex = #data.layouts + 1
        end
    end

    local generatedRecord = {
        version = 1,
        nativeBottomShift = nativeBottomShift,
        modernProjection = modern and 1 or ((targeted or selective) and generated == activeSource
            and matchingRecord and matchingRecord.modernProjection or nil),
        sourceName = LayoutName(source, sourcePreset and ("Preset " .. tostring(sourceID)) or "Layout"),
        sourceID = sourceID,
        sourcePreset = sourcePreset and true or false,
        generatedName = generatedName,
        geometrySignature = self:GetGeometrySignature(),
        movedSystems = moved,
        fitMoved = fitMoved, fitSkipped = fitSkipped, fitStatus = fitStatus,
        protectedRepairCandidate = repairFrameName,
        protectedRepairSystems = groupRepaired + extraRepaired > 0 and groupRepaired + extraRepaired or nil,
        controllerLayout = controllerLayout and true or nil,
        ownerName = playerName,
        ownerGUID = playerGUID,
        ownershipSignature = characterType and LayoutOwnershipSignature() or nil,
    }
    local targetID = (Offhand.isForever and 3 or #presets) + targetIndex
    local called, result
    if not (characterType and generated and SameLayoutData(generated.systems, layout.systems)
        and generated.interfaceStyle == layout.interfaceStyle) then
        if generated then BackupGeneratedLayout(generated, matchingRecord, playerGUID) end
        local writeData = DeepCopy(data)
        if generated then
            writeData.layouts[targetIndex] = layout
        elseif typedSlots then
            InsertNativeLayout(writeData, targetIndex, targetID, layout)
        else
            writeData.layouts[targetIndex] = layout
        end
        called, result = pcall(C_EditMode.SaveLayouts, writeData)
        if not called or result == false then return false, "save" end
    end
    if characterType then
        local current = EditModeData()
        local saved, id
        if current then saved, id = FindNamedLayout(current, presets, generatedName) end
        if not saved or saved.layoutType ~= characterType
            or (projectedPair and not Bottom.Matches(Bottom.Pair(saved, false), projectedPair)) then
            -- The native save was accepted but the row may arrive later.
            -- Remember the requested name for the next attempt without
            -- claiming it as the active layout.
            if separateSpan then RememberCharacterLayout(controllerLayout, matchingRecord, false) end
            if not generated then RememberCharacterLayout(controllerLayout, generatedRecord) end
            return false, "save"
        end
        targetID = id
    end
    local function IsTargetActive()
        local current = EditModeData()
        return current and tonumber(current.activeLayout) == targetID or false
    end
    -- An account row inserted at the active character layout's former index
    -- can appear active in GetLayouts before Blizzard has applied its systems.
    local insertedAtPreviousActiveIndex = not generated and tonumber(data.activeLayout) == targetID
    local active = not insertedAtPreviousActiveIndex and IsTargetActive()
    -- Match Blizzard's native MakeNewLayout transaction: save the custom
    -- payload once, then register and activate a newly added layout. Calling
    -- SetActiveLayout first and submitting SaveLayouts a second time can make
    -- Forever restore the prior active ID from its internal layout manager.
    -- GetLayouts().layouts contains only custom rows, but OnLayoutAdded follows
    -- the manager's combined index space after its three preset rows.
    if not active and not generated and type(C_EditMode.OnLayoutAdded) == "function" then
        called, result = pcall(C_EditMode.OnLayoutAdded, targetID, true, false)
        active = called and result ~= false and IsTargetActive()
    end
    if not active and type(C_EditMode.SetActiveLayout) == "function" then
        called, result = Mainhand:ActivateNativeLayout(targetID)
        active = called and result ~= false and IsTargetActive()
    end
    -- Forever currently accepts the saved custom payload but can decline both
    -- addon-driven activation paths without raising a Lua error. The generated
    -- layout remains valid; Blizzard Edit Mode must own the final selection.
    -- Other clients continue to treat failed activation as an API failure.
    local activationPending = not active
    -- Keep ownership metadata even if native activation fails after SaveLayouts.
    -- The next setup attempt can adopt this exact row without consuming a slot.
    if type(OffhandDB) ~= "table" then OffhandDB = {} end
    if type(OffhandDB.sharedMainhandLayouts) ~= "table" then OffhandDB.sharedMainhandLayouts = {} end
    if legacyLayout and generated then
        OffhandDB.sharedMainhandLayoutBackups = OffhandDB.sharedMainhandLayoutBackups or {}
        OffhandDB.sharedMainhandLayoutBackups[generatedName] = DeepCopy(generated)
    end
    if IsSharedLayoutName(generatedName, controllerLayout) then
        OffhandDB.sharedMainhandLayouts[generatedName] = {
            version = 1, client = SharedLayoutClient(), geometrySignature = self:GetGeometrySignature(),
            ownershipSignature = LayoutOwnershipSignature(),
            controllerLayout = controllerLayout and true or nil, movedSystems = moved,
            sourceName = LayoutName(source), sourceID = sourceID, sourcePreset = sourcePreset == true,
        }
    end
    if activationPending and not Offhand.isForever then return false, "activate-api" end

    generatedRecord.generatedID = targetID
    generatedRecord.activationPending = activationPending and true or nil
    if separateSpan then RememberCharacterLayout(controllerLayout, matchingRecord, false) end
    OffhandCharDB.mainhandLayout = generatedRecord
    self:RefreshModernRoots()
    if characterType then RememberCharacterLayout(controllerLayout, generatedRecord, IsManualLayoutName(generatedName)) end
    OffhandCharDB.mainhandLayoutDeferred = nil
    OffhandCharDB.hudSetupReminder = nil
    OffhandCharDB.hudSetupReminderDeclined = nil
    OffhandCharDB.mainhandWindowedLayout = nil
    OffhandCharDB.mainhandWindowedManualLayout = nil
    if Offhand.isForever then
        if active then
            local nameKey, idKey = Offhand:GetForeverLayoutKeys(controllerLayout)
            OffhandCharDB[nameKey], OffhandCharDB[idKey] = generatedName, targetID
            OffhandCharDB.foreverEditModeLegacyRecovery = nil
            OffhandCharDB.foreverEditModeRecovery = nil
        end
        if active and Offhand.HideForeverLayoutRecoveryPrompt then
            Offhand:HideForeverLayoutRecoveryPrompt("fallback")
            Offhand:HideForeverLayoutRecoveryPrompt("restore")
            if Offhand.HUD then Offhand.HUD.foreverRecoveryPromptShown = nil end
        end
        if Offhand.ForeverPersistence and Offhand.ForeverPersistence.SaveProfileSnapshot then
            Offhand.ForeverPersistence:SaveProfileSnapshot(true)
        end
    else
        -- Retail and Anniversary restore the active layout per character by
        -- stable name during login. Without updating that preference here, a
        -- successful Repair HUD is immediately undone on /reload when the old
        -- remembered layout is auto-selected again.
        OffhandCharDB.editModeLayoutName = generatedName
    end
    if Offhand.HUD and Offhand.HUD.CompleteProtectedHUDLayoutRecovery then
        Offhand.HUD:CompleteProtectedHUDLayoutRecovery()
    end
    return true, generatedName, moved, activationPending and "select" or "active"
end

local returningPoints = setmetatable({}, {__mode="k"})
local watchedBars, barReview = setmetatable({}, {__mode="k"})

-- Opening a panel can replay both native side-bar points after the last
-- display refresh. Wait for the pair, then validate the active row again.
local function WatchReturningBar(frame)
    if watchedBars[frame] or not hooksecurefunc or not C_Timer or not C_Timer.After then return end
    watchedBars[frame] = pcall(hooksecurefunc, frame, "SetPoint", function()
        local previous = returningPoints[frame]
        if not previous or barReview or Geometry.IsPlayerCombatRestricted() or Offhand._loggingOut then return end
        if frame:IsForbidden() then return end
        local p, r, q, x, y = frame:GetPoint(1)
        if r ~= UIParent or p ~= previous.point or q ~= previous.corner
            or not PublicLayoutNumber(x) or not PublicLayoutNumber(y)
            or math.abs(x-previous.originalX) >= .1 or math.abs(y-previous.originalY) >= .1 then return end
        barReview = true
        C_Timer.After(0, function()
            barReview = nil
            if not Offhand.db or Offhand._loggingOut or Geometry.IsPlayerCombatRestricted()
                or (EditModeManagerFrame and EditModeManagerFrame.editModeActive) then return end
            if returningPoints[frame] == previous then Mainhand:RefreshModernRoots() end
        end)
    end)
end

-- Replacing the same point preserves the native UIParent relationship.
-- Only undo a translation while the anchor still matches the one we wrote.
local function UpdateReturningPoint(frame, anchor, rect, screen, layoutID)
    if frame:IsForbidden() or (frame:IsProtected() and not frame:CanChangeProtectedState()) then return end
    local previous = returningPoints[frame]
    returningPoints[frame] = nil
    if frame:GetParent() ~= UIParent or frame:GetNumPoints() ~= 1 or frame:IsUserPlaced() then return end
    local point, relative, corner, x, y = frame:GetPoint(1)
    if relative ~= UIParent or not PublicLayoutNumber(x) or not PublicLayoutNumber(y) then return end
    local originalX, originalY = x, y
    if previous and (not layoutID or previous.layoutID == layoutID)
        and previous.point == point and previous.corner == corner
        and math.abs(x-previous.x) < .1 and math.abs(y-previous.y) < .1 then
        originalX, originalY = previous.originalX, previous.originalY
    end
    local nx, ny = originalX, originalY
    if anchor and point == anchor.point and corner == anchor.relativePoint then
        local factor = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
        local offsetX = anchor.offsetX
        -- Both saved RIGHT anchors coincide. Blizzard stacks the inner bar
        -- using the width of the outer one at runtime.
        if not anchor.saved and frame == _G.MultiBarLeft and _G.MultiBarRight and originalX < offsetX * factor - .1 then
            offsetX = offsetX - _G.MultiBarRight:GetWidth() * ParentScale(_G.MultiBarRight) - 5
        end
        local expected = anchor.saved
        if math.abs(originalX-(expected and expected.offsetX or offsetX)*factor) < .1
            and math.abs(originalY-(expected or anchor).offsetY*factor) < .1 then
            local sx, sy = PointBase(corner, screen)
            local gx, gy = PointBase(corner, rect)
            nx = (expected and offsetX*factor or originalX) + (gx-sx)*factor
            ny = (expected and anchor.offsetY*factor or originalY) + (gy-sy)*factor
        end
    end
    if math.abs(x-nx) > .01 or math.abs(y-ny) > .01 then
        frame:SetPoint(point, UIParent, corner, nx, ny)
    end
    if nx ~= originalX or ny ~= originalY then
        returningPoints[frame] = {point=point, corner=corner, x=nx, y=ny,
            originalX=originalX, originalY=originalY, layoutID=layoutID}
        if frame == _G.MultiBarLeft or frame == _G.MultiBarRight then WatchReturningBar(frame) end
    end
end

-- A generated anchor is safe to translate only while both the serialized
-- row and the live point match. A default on an unchanged edge (e.g. the
-- right-hand buffs) has a zero translation in the original geometry.
local function ProjectedDefault(entry, anchor, prior, canvas, name, reservePlayer)
    local a = entry.anchorInfo
    if not a or a.relativeTo ~= "UIParent" or a.point ~= anchor.point or a.relativePoint ~= anchor.relativePoint
        or not PublicLayoutNumber(a.offsetX) or not PublicLayoutNumber(a.offsetY)
        or not PublicLayoutNumber(anchor.offsetX) or not PublicLayoutNumber(anchor.offsetY) then return end
    local x,y = PointBase(anchor.relativePoint, prior)
    local sx,sy = PointBase(anchor.relativePoint, canvas)
    -- Both the geometry and the persisted anchor round to tenths.
    if entry.isInDefaultPosition == false then
        if math.abs(a.offsetX-anchor.offsetX-x+sx) >= .13
            or math.abs(a.offsetY-anchor.offsetY-y+sy) >= .13 then return end
    elseif not entry.isInDefaultPosition or math.abs(x-sx) > .1 or math.abs(y-sy) > .1
        or not AnchorInfoMatches(a, anchor) then return
    elseif name == "MultiBarRight" or name == "MultiBarLeft" then
        -- Preserve the runtime gap between the two native RIGHT anchors.
        return anchor
    end
    local dy = anchor.offsetY
    if reservePlayer and name == "PersonalResourceDisplayFrame" and anchor.point == "BOTTOM"
        and anchor.offsetX == -410 and dy == 380 then
        -- Keep the native 34-unit pair below the linked unit and its cast strip.
        dy = 300
    end
    return {point=a.point, relativePoint=a.relativePoint, offsetX=anchor.offsetX, offsetY=dy, saved=a}
end

-- When a HUD suite goes away the active copy may still have native
-- single-screen defaults for the systems it used to own. Until Refresh,
-- constrain only verified Modern defaults. Never rewrite the saved copy.
local function ReturningModernDefaults(active, modern, rect, preset, signature, reservePlayer, nativeShift)
    local manager = _G.EditModeManagerFrame
    if not manager or not manager.GetRegisteredSystemFrame then return end
    local prior, canvas
    if signature then
        -- A generated character row remains selected on Restore Window and
        -- across different monitor pairs. Reconstruct its old translation
        -- only to authenticate the saved point. Never accumulate deltas.
        if not modern or not UsesModernStack(modern) or manager.editModeActive or not Geometry.ParseSignature
            or (rect.isSpanned and not ModernSpan(modern, rect)) then return end
        local l,b,r,t,w,h,span = Geometry.ParseSignature(signature)
        if not span or not l or not b or not r or not t or not w or not h
            or l < 0 or b < 0 or l >= r or b >= t or r > w or t > h then return end
        prior = {left=l,bottom=b,right=r,top=t}
        canvas = {left=0,bottom=0,right=w,top=h}
    elseif not ModernSpan(modern, rect) or (Offhand.GetHUDLayoutProvider and Offhand.GetHUDLayoutProvider()) then
        return
    end
    local supported = {
        PlayerFrame=true, TargetFrame=true, FocusFrame=true, MinimapCluster=true,
        BuffFrame=true, DebuffFrame=true, GameTooltipDefaultContainer=true,
        MultiBarRight=true, MultiBarLeft=true, MicroMenuContainer=true,
        BuffBarCooldownViewer=true, DamageMeter=true, RaidWarningFrame=true,
        LossOfControlFrame=true,
    }
    local db = Offhand.db
    -- CanvasChat handles the actual preset outside the editor. Also cover
    -- its native preview, while respecting deliberate workspace docks.
    if prior then
        supported.PersonalResourceDisplayFrame, supported.ExternalDefensivesFrame = true, true
    elseif db.chatPosition == "GAME" and db.dockChat ~= false
        and not (db.savedWorkspacePositions or {}).ChatFrame1 then supported.ChatFrame1 = true end
    local native = nativeShift and Bottom.Defaults(active, modern, nativeShift)
    local stock, defaults = {}, {}
    for _, entry in ipairs(modern.systems) do
        local group = stock[entry.system] or {}
        stock[entry.system] = group
        group[entry.systemIndex or 0] = entry
    end
    for _, entry in ipairs(active.systems or {}) do
        local group = stock[entry.system]
        local source = group and group[entry.systemIndex or 0]
        local anchor = source and source.anchorInfo
        if anchor and anchor.relativeTo == "UIParent" and not entry.anchorInfo2 and not source.anchorInfo2
            and (prior or ((preset or entry.isInDefaultPosition == true) and EntryAnchorsMatch(entry, source)
                and not NativeModernAnchor(source, rect))) and not ExternallyOwnedSystem(entry) then
            local ok, frame = pcall(manager.GetRegisteredSystemFrame, manager, entry.system, entry.systemIndex)
            if ok and frame and frame.GetName and not (frame.IsForbidden and frame:IsForbidden()) then
                local name = frame:GetName()
                if supported[name] and frame == _G[name] then
                    if native and native[entry] then
                        local adjusted = DeepCopy(native[entry])
                        adjusted.saved = entry.anchorInfo
                        defaults[frame] = adjusted
                    elseif prior then
                        defaults[frame] = ProjectedDefault(entry, anchor, prior, canvas, name, reservePlayer)
                    else defaults[frame] = anchor end
                end
            end
        end
    end
    return defaults
end

local modernResources = {"PersonalResourceDisplayFrame", "ExternalDefensivesFrame"}

-- Forever's stock Gamepad row is independent of Modern. Only translate
-- registered defaults while that preset is active. A saved Gamepad copy
-- has its own anchors, even if its name or coordinates match the preset.
local function GamepadPresetDefaults()
    local manager = _G.EditModeManagerFrame
    local preset = Enum and Enum.EditModePresetLayouts and Enum.EditModePresetLayouts.Gamepad
    if not preset or not manager or manager.editModeActive or not manager.GetRegisteredSystemFrame
        or not manager.IsActiveLayoutPreset or not manager:IsActiveLayoutPreset()
        or not manager.GetActiveLayoutInfo or (manager.IsShown and manager:IsShown()) then return end
    local active = manager:GetActiveLayoutInfo()
    if not active or active.layoutIndex ~= preset
        or active.interfaceStyle ~= Enum.InputDeviceInterfaceType.Gamepad then return end
    local rect, m = Geometry.GetCurrentRect()
    if not rect.isSpanned or not m.companionTopology or m.topologyStatus ~= "READY"
        or rect.left < -.1 or rect.bottom < -.1 or rect.right > rect.screenWidth+.1
        or rect.top > rect.screenHeight+.1 then return end
    local source, id = FindGamepadPreset(Presets())
    if not source or source.layoutIndex ~= preset or source.interfaceStyle ~= active.interfaceStyle then return end
    local db = Offhand.db
    local native = {
        GamepadMainActionBarFrame=true, PlayerFrame=true, TargetFrame=true, FocusFrame=true,
        MinimapCluster=true, BuffFrame=true, DebuffFrame=true, BuffBarCooldownViewer=true,
        MicroMenuContainer=true, RaidWarningFrame=true,
        ChatFrame1=db.chatPosition == "GAME" and db.dockChat ~= false
            and not (db.savedWorkspacePositions or {}).ChatFrame1,
    }
    local defaults = {}
    for _, entry in ipairs(source.systems or {}) do
        local a = entry.anchorInfo
        if a and entry.isInDefaultPosition == true and not entry.anchorInfo2
            and (a.relativeTo == "UIParent" or a.relativeTo == "StatusTrackingBarManager")
            and not ExternallyOwnedSystem(entry) then
            local ok, frame = pcall(manager.GetRegisteredSystemFrame, manager, entry.system, entry.systemIndex)
            if ok and frame and not frame:IsForbidden() then
                local name = frame:GetName()
                if a.relativeTo == "UIParent" and native[name] and frame == _G[name] then
                    defaults[frame] = a
                elseif frame == _G.MainStatusTrackingBarContainer and a.relativeTo == "StatusTrackingBarManager"
                    and a.point == "BOTTOM" and a.relativePoint == "BOTTOM" and a.offsetX == 0 and a.offsetY == 0
                    and _G.StatusTrackingBarManager and frame:GetParent() == _G.StatusTrackingBarManager then
                    -- Both XP and reputation follow this one root. Leave
                    -- the children and their native stacking untouched.
                    defaults[_G.StatusTrackingBarManager] = a
                end
            end
        end
    end
    return rect, defaults, id
end

-- On a fresh login WoW can load a previous suite's generated layout
-- before the preferred layout is selected. Fit the actual active copy
-- without selecting it, saving it, or replacing the character's preference.
local function ActiveModernRecord(preferred, active, id)
    if not active or active.layoutName == preferred.generatedName then return preferred end
    local records = OffhandCharDB.mainhandLayoutsByMode
    local name = active.layoutName
    if type(records) ~= "table" or type(name) ~= "string" or name == ""
        or active.layoutType ~= ForeverCharacterLayoutType() then return preferred end
    local row = records["standard:" .. name]
    if type(row) == "table" and row.generatedName == name and row.generatedID == id
        and row.modernProjection == 1 and row.sourcePreset and row.sourceID == 1
        and not row.controllerLayout and not row.activationPending
        and row.ownerGUID and row.ownerGUID == UnitGUID("player")
        and IsNamedForPlayer(name, UnitName("player"), false) then return row end
    return preferred
end

function Mainhand:RefreshModernRoots()
    if not Offhand.isForever or not self.UpdateModernRoots or (InCombatLockdown and InCombatLockdown()) then return end
    local record = type(OffhandCharDB) == "table" and OffhandCharDB.mainhandLayout
    local rect, defaults, layoutID, ownedRoots, data, presets
    if Offhand.db and Offhand.db.enabled and record and record.modernProjection == 1
        and not record.controllerLayout and not NativeGamepadInterface() and not HasExternalController() then
        local signature = self:GetGeometrySignature()
        data, presets = EditModeData(), Presets()
        layoutID = data and data.activeLayout
        local active = data and ResolveActiveLayout(data, presets)
        record = ActiveModernRecord(record, active, layoutID)
        if active and active.layoutName == record.generatedName and data.activeLayout == record.generatedID then
            local current = GeometrySignaturesMatch(record.geometrySignature, signature)
            local owned = record.sourcePreset and record.sourceID == 1
                and not record.activationPending and record.ownerGUID and record.ownerGUID == UnitGUID("player")
            -- Both managed columns are independent of the saved Edit Mode
            -- points. On a monitor swap the right column can leave Mainhand
            -- even when the suite supplies its own quest tracker.
            ownedRoots = owned
            if current or owned then rect = self:GetRect() end
            local reserve = owned and Offhand.Bridges and Offhand.Bridges.HasRole
                and Offhand.Bridges:HasRole("hud.classicPlayerOverlap")
            if owned and record.geometrySignature and (reserve or record.nativeBottomShift or record.geometrySignature ~= signature) then
                defaults = ReturningModernDefaults(active, presets[1], rect, false, record.geometrySignature, reserve,
                    record.nativeBottomShift)
            end
            -- Systems handed back by a disabled suite still use the stock
            -- preset, independent of the scale or side of the saved span.
            -- Authenticate those defaults separately from projected rows.
            if owned and rect and rect.isSpanned
                and record.ownershipSignature and record.ownershipSignature ~= LayoutOwnershipSignature() then
                local status = self:GetLayoutStatus(nil, record)
                if status.configured and not status.currentOwnership and not status.suiteGainedOwnership then
                    local returning = ReturningModernDefaults(active, presets[1], rect)
                    if returning then
                        defaults = defaults or {}
                        for frame, point in pairs(returning) do defaults[frame] = point end
                    end
                end
            end
        end
    end
    -- A provider can own the active Edit Mode row while leaving native
    -- bar stacks under Blizzard's control. Only fit those on its own span.
    local provider = Offhand.db and Offhand.db.enabled and Offhand.Bridges and Offhand.Bridges.HasRole
        and Offhand.Bridges:HasRole("hud.modernRoots") and not NativeGamepadInterface() and not HasExternalController()
    -- During recovery the single-screen copy still centers the lower
    -- stack on the entire window. Only stock Modern also gets temporary
    -- offsets on the independent native frames.
    local pending, stock
    if not rect and not provider and Offhand.db and Offhand.db.enabled
        and not NativeGamepadInterface() and not HasExternalController() then
        local manager, bridges = _G.EditModeManagerFrame, Offhand.Bridges
        if bridges and bridges.HasRole and bridges:HasRole("hud.singleResource") then
            pending = true
        elseif manager and manager.IsActiveLayoutPreset and manager:IsActiveLayoutPreset()
            and Offhand.HUDCompatibility and Offhand.HUDCompatibility.HasCustomActionBarAddon
            -- An opted-in provider replaces the bars but leaves Blizzard's
            -- other systems on the preset. ReturningModernDefaults still
            -- checks each system's ownership and original point.
            and (not Offhand.HUDCompatibility.HasCustomActionBarAddon()
                or (bridges and bridges.HasRole and bridges:HasRole("hud.modernPreset"))) then
            local layout = manager:GetActiveLayoutInfo()
            pending = layout and layout.layoutIndex == Enum.EditModePresetLayouts.Modern
            stock = pending
        end
    end
    if not rect and (provider or pending) then
        local metrics = Offhand.Viewport and Offhand.Viewport:GetMetrics()
        if metrics and metrics.isSpanned and (provider or metrics.topologyStatus == "READY") then
            rect = self:GetRect()
        end
    end
    if rect and stock then
        layoutID = 1
        local modern = Presets()[1]
        defaults = ReturningModernDefaults(modern, modern, rect, true)
        -- A refresh while looting must not release a fit established by LOOT_OPENED.
        if defaults and _G.LootFrame and returningPoints[_G.LootFrame] then
            local ok, anchor = pcall(self.ModernLootAnchor, self)
            if ok and anchor then defaults[_G.LootFrame] = anchor end
        end
    elseif not rect and Offhand.db and Offhand.db.enabled and NativeGamepadInterface()
        and not HasExternalController() and not Geometry.IsPlayerCombatRestricted() and not Offhand._loggingOut then
        rect, defaults, layoutID = GamepadPresetDefaults()
    end
    self:UpdateModernRoots(rect, (provider and not ownedRoots) or (pending and not stock))
    if Geometry.IsPlayerCombatRestricted() or Offhand._loggingOut then return end
    -- Missing metadata must not confer ownership of the managed columns
    -- or grant permission to project the rest of the active layout.
    if not stock and not provider and Offhand.db and Offhand.db.enabled and self.rect and self.rect.isSpanned
        and not NativeGamepadInterface() and not HasExternalController() then
        local shift = NativeBottomShift(self.rect)
        if shift then
            data = data or EditModeData()
            layoutID = data and data.activeLayout
            local active = layoutID and data.layouts[layoutID-3]
            if active and not (record and record.generatedName == active.layoutName and record.nativeBottomShift) then
                local anchors = Bottom.Recover(active, (presets or Presets())[1], self.rect, layoutID, shift)
                if anchors then
                    rect, defaults = self.rect, defaults or {}
                    local manager = _G.EditModeManagerFrame
                    for entry, base in pairs(anchors) do
                        local name = entry.system == Enum.EditModeSystem.MicroMenu and "MicroMenuContainer"
                            or entry.systemIndex == Enum.EditModeUnitFrameSystemIndices.Player and "PlayerFrame" or "TargetFrame"
                        local ok, frame = pcall(manager.GetRegisteredSystemFrame, manager, entry.system, entry.systemIndex)
                        if ok and frame and frame == _G[name] then
                            local anchor = DeepCopy(base)
                            anchor.saved = entry.anchorInfo
                            defaults[frame] = anchor
                        end
                    end
                end
            end
        end
    end
    -- Selecting the preset resets these independent points even when the
    -- monitor geometry is unchanged. Keep one owner for their restoration.
    if stock and defaults and Offhand.HUD and Offhand.HUD.PositionForeverCenteredRoots then
        Offhand.HUD:PositionForeverCenteredRoots(nil, modernResources, true)
    end
    if not layoutID and next(returningPoints) then
        local data = EditModeData()
        layoutID = data and data.activeLayout
    end
    for frame in pairs(returningPoints) do
        if not (defaults and defaults[frame]) then pcall(UpdateReturningPoint, frame, nil, nil, nil, layoutID) end
    end
    if defaults then
        local screen = {left=0, bottom=0, right=UIParent:GetWidth(), top=UIParent:GetHeight()}
        for frame, anchor in pairs(defaults) do
            pcall(UpdateReturningPoint, frame, anchor, rect, screen, layoutID)
        end
    end
end

-- Forever reapplies the native loot point every time a keyboard loot
-- window opens. Its Edit Mode preview can instead be centred or user-placed.
-- Only translate Blizzard's untouched Modern point on an actual open.
function Mainhand:FitModernLoot()
    local anchor, rect = self:ModernLootAnchor()
    if anchor then
        local screen = {left=0, bottom=0, right=UIParent:GetWidth(), top=UIParent:GetHeight()}
        UpdateReturningPoint(_G.LootFrame, anchor, rect, screen, 1)
    end
end

function Mainhand:ModernLootAnchor()
    local read = C_CVar and C_CVar.GetCVarBool or GetCVarBool
    local frame, native, manager = _G.LootFrame, _G.LootFrameMixin, _G.EditModeManagerFrame
    if not Offhand.isForever or not Offhand.db or not Offhand.db.enabled or Offhand._loggingOut
        or Geometry.IsPlayerCombatRestricted() or NativeGamepadInterface() or HasExternalController()
        or Offhand._displayGeometryTransitionActive or not frame or frame:IsForbidden() or frame:IsProtected()
        or not frame:IsShown() or frame.isOpen ~= true or not native or not native.Open or frame.Open ~= native.Open
        or not read or read("lootUnderMouse") ~= false or not manager or manager.editModeActive
        or not manager.IsActiveLayoutPreset or not manager:IsActiveLayoutPreset()
        or not manager.GetRegisteredSystemFrame or not manager.GetActiveLayoutInfo
        or (Offhand.GetHUDLayoutProvider and Offhand.GetHUDLayoutProvider()) then return end
    local active = manager:GetActiveLayoutInfo()
    if not active or active.layoutIndex ~= Enum.EditModePresetLayouts.Modern then return end
    local rect, metrics = Geometry.GetCurrentRect()
    if not metrics or metrics.topologyStatus ~= "READY" or not ModernSpan(active, rect) then return end
    for _, entry in ipairs(active.systems) do
        if entry.system == Enum.EditModeSystem.LootFrame and entry.isInDefaultPosition == true
            and not entry.anchorInfo2 and not ExternallyOwnedSystem(entry)
            and manager:GetRegisteredSystemFrame(entry.system, entry.systemIndex) == frame then
            local a = entry.anchorInfo
            if a and a.relativeTo == "UIParent" and a.point == "TOPLEFT" and a.relativePoint == "TOPLEFT"
                and a.offsetX == 16 and a.offsetY == -116 then
                return a, rect
            end
            return
        end
    end
end

-- Changing the native selection can leave the screen geometry unchanged.
-- Wait until Blizzard has applied that row before reconciling the column.
if Offhand.isForever and EventRegistry and EventRegistry.RegisterCallback and C_Timer and C_Timer.After then
    local function afterEdit()
        C_Timer.After(0, function()
            if Offhand.db and not Offhand._loggingOut then Mainhand:RefreshModernRoots() end
        end)
    end
    for _, event in ipairs({"EditMode.Enter", "EditMode.Exit", "EditMode.SavedLayouts"}) do
        EventRegistry:RegisterCallback(event, afterEdit, Mainhand)
    end
    -- The manager reapplies untouched defaults while closing. Waiting for
    -- the timer alone exposes those anchors for one rendered update. Recheck
    -- ownership after the native hide script, retaining the settled pass.
    local manager = _G.EditModeManagerFrame
    if manager and manager.HookScript then
        local function reapply()
            if Offhand.db and not Offhand._loggingOut and (next(returningPoints)
                or (manager.IsActiveLayoutPreset and manager:IsActiveLayoutPreset())) then
                Mainhand:RefreshModernRoots()
            end
        end
        manager:HookScript("OnShow", reapply)
        manager:HookScript("OnHide", reapply)
    end
end

function Mainhand:GetLayoutStatus(geometrySignature, layoutRecord)
    local provider = Offhand.GetHUDLayoutProvider and Offhand.GetHUDLayoutProvider()
    if provider then return provider:GetStatus() end
    local record = layoutRecord or (type(OffhandCharDB) == "table" and OffhandCharDB.mainhandLayout)
    local deferred = type(OffhandCharDB) == "table"
        and OffhandCharDB.mainhandLayoutDeferred == true or false
    local guid = UnitGUID and UnitGUID("player")
    if type(record) ~= "table" or not self:IsCharacterEditModeLayoutAllowed(record.generatedName)
        or (record.ownerName and UnitName and record.ownerName ~= UnitName("player"))
        or (record.ownerGUID and guid and record.ownerGUID ~= guid) then
        return { configured = false, deferred = deferred }
    end
    local shared = RegisteredSharedLayout(record.generatedName, record.controllerLayout)
    local ownership = record.ownershipSignature or (shared and shared.ownershipSignature)
    local currentOwnership = LayoutOwnershipSignature()
    return {
        configured = true,
        deferred = deferred,
        sourceName = record.sourceName,
        generatedName = record.generatedName,
        generatedID = record.generatedID,
        movedSystems = record.movedSystems,
        fitMoved = record.fitMoved, fitSkipped = record.fitSkipped, fitStatus = record.fitStatus,
        protectedRepairCandidate = record.protectedRepairCandidate,
        protectedRepairSystems = record.protectedRepairSystems,
        controllerLayout = record.controllerLayout == true,
        activationPending = record.activationPending == true,
        presetApplied = record.presetApplied == true,
        currentGeometry = GeometrySignaturesMatch(record.geometrySignature, geometrySignature or self:GetGeometrySignature()),
        currentOwnership = ownership == nil or ownership == currentOwnership,
        suiteGainedOwnership = OnlySuiteGainedOwnership(ownership, currentOwnership),
    }
end

-- Preflight the exact remembered row while the fallback is active. The
-- write path always repeats the check without preflight after selection.
function Mainhand:CanRefreshRestoredLayout(name, preflight, sessionCandidate)
    if not Offhand.isForever or type(name) ~= "string" or not Offhand.db or not Offhand.db.enabled
        or Offhand._displayGeometryTransitionActive or Geometry.IsPlayerCombatRestricted()
        or not self:GetRect().isSpanned or HasExternalController() or NativeGamepadInterface()
        or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved())
        or (Offhand.GetHUDLayoutProvider and Offhand.GetHUDLayoutProvider()) then return false end
    -- A different suite can take over the same character without supplying
    -- a replacement Edit Mode provider. Leave that suite's setup in charge.
    local transfer = Offhand.HUDTransfer
    if transfer and transfer.IsAvailable and transfer:IsAvailable() then return false end
    if Offhand.Bridges and Offhand.Bridges.GetHUDLayoutActions
        and #Offhand.Bridges:GetHUDLayoutActions() > 0 then return false end
    local manager = _G.EditModeManagerFrame
    if not manager or not manager.GetRegisteredSystemFrame or manager.editModeActive
        or (manager.IsShown and manager:IsShown()) then return false end
    local record = CharacterModeRecord(false)
    local guid = UnitGUID and UnitGUID("player")
    if not record or not guid or record.ownerGUID ~= guid or record.generatedName ~= name
        or record.activationPending or record.geometrySignature ~= self:GetGeometrySignature()
        or not IsNamedForPlayer(name, UnitName and UnitName("player"), false) then return false end
    local status = self:GetLayoutStatus(nil, record)
    if not status.configured or status.suiteGainedOwnership then return false end
    local data, presets = EditModeData(), Presets()
    local characterType = ForeverCharacterLayoutType()
    if not data or not characterType or #presets == 0 or ControllerMode(presets) then return false end
    local modern = record.sourcePreset and record.sourceID == 1 and ModernSpan(presets[1], self:GetRect())
    local migrate = modern and not record.modernProjection
    if status.currentOwnership and not migrate and not sessionCandidate then return false end
    local row, id = FindNamedLayout(data, presets, name)
    if not row or row.layoutType ~= characterType then return false end
    if sessionCandidate then
        local metrics = Offhand.Viewport and Offhand.Viewport.GetMetrics and Offhand.Viewport:GetMetrics()
        if not preflight or not modern or not metrics or not metrics.companionTopology or not metrics.isSpanned
            or type(sessionCandidate) ~= "table" or tonumber(sessionCandidate.fallbackLayoutID) ~= 1
            or tonumber(record.generatedID) ~= id or OffhandCharDB.foreverEditModeRecovery
            or status.deferred or OffhandCharDB.hudSetupReminderDeclined
            or OffhandCharDB.mainhandWindowedManualLayout or Offhand._mainhandLayoutAttentionDismissed then return false end
    end
    if preflight then
        local recovery = sessionCandidate or (type(OffhandCharDB) == "table" and OffhandCharDB.foreverEditModeRecovery)
        if type(recovery) ~= "table" or recovery.restoreLayoutName ~= name
            or tonumber(recovery.restoreLayoutID) ~= id or tonumber(data.activeLayout) == id
            or not tonumber(recovery.fallbackLayoutID)
            or tonumber(data.activeLayout) ~= tonumber(recovery.fallbackLayoutID) then return false end
    elseif id ~= tonumber(data.activeLayout) then return false end
    if sessionCandidate and status.currentOwnership and record.modernProjection == 1 then return true, "restore" end
    if migrate then return true, "project" end
    local systems = Enum.EditModeSystem
    for _, entry in ipairs(row.systems or {}) do
        if entry.isInDefaultPosition and systems and (entry.system == systems.UnitFrame
            or entry.system == systems.ActionBar or entry.system == systems.StatusTrackingBar)
            and not ExternallyOwnedSystem(entry) then return true, modern and "project" or nil end
    end
    return false
end

local function HUDTransferLayout(source, generated, rect, controller, targetSizes)
    if not source or not generated then return end
    local projected = DeepCopy(source)
    local defaults = {}
    for index, entry in ipairs(projected.systems or {}) do
        defaults[index] = entry.isInDefaultPosition ~= false
    end
    TransformLayout(projected, rect, function(entry)
        local systems, indices = Enum.EditModeSystem, Enum.EditModeActionBarSystemIndices
        return systems and indices and indices.ClassBar ~= nil
            and entry.system == systems.ActionBar and entry.systemIndex == indices.ClassBar
    end)
    local foreverStatus = {}
    RefineStandardHUDLayout(projected, rect, defaults, controller, foreverStatus)
    CenterForeverStatus(projected, rect, foreverStatus)
    RefineGroupHUDLayout(projected, rect, defaults, {}, nil, true)
    local nativeProjection = DeepCopy(projected)
    if not controller then RefineForeverRightBars(projected, rect, defaults, targetSizes) end
    local systems = Enum and Enum.EditModeSystem
    local actions = Enum and Enum.EditModeActionBarSystemIndices
    local result, defaultRows = DeepCopy(generated), {}
    for rowIndex, entry in ipairs(result.systems or {}) do
        for index, original in ipairs(source.systems or {}) do
            if original.system == entry.system and original.systemIndex == entry.systemIndex
                and defaults[index] then
                local secondaryFromMain = not controller and systems and actions
                    and entry.system == systems.ActionBar
                    and (entry.systemIndex == actions.Bar2 or entry.systemIndex == actions.Bar3)
                    and not entry.anchorInfo2 and type(entry.anchorInfo) == "table"
                    and entry.anchorInfo.relativeTo == "MainActionBar"
                if entry.isInDefaultPosition == true
                    or (entry.isInDefaultPosition ~= false and EntryAnchorsMatch(entry, original))
                    or EntryAnchorsMatch(entry, nativeProjection.systems[index])
                    or secondaryFromMain then
                    result.systems[rowIndex] = DeepCopy(projected.systems[index])
                    defaultRows[result.systems[rowIndex]] = true
                    break
                end
            end
        end
    end
    return result, defaultRows
end

-- Read-only source selection for the HUD layout transfer (Offhand.HUDTransfer).
-- A generated row can still contain the native anchor for a system owned by
-- another addon.
function Mainhand:GetHUDTransferSource(geometryOnly, targetSizes)
    local rect = Geometry.GetCurrentRect()
    if not Offhand.isForever or not rect.isSpanned then return nil end
    local controller = NativeGamepadInterface() == true
    if geometryOnly then return {rect = rect, controller = controller} end
    local data, presets = EditModeData(), Presets()
    if not data then return nil end
    local active, activeID = ResolveActiveLayout(data, presets)
    local geometry = Geometry.Signature(rect)
    local status = self:GetLayoutStatus(geometry, CharacterModeRecord(controller))
    local characterType = ForeverCharacterLayoutType()
    local source, generated, transferReview
    if status.configured and status.controllerLayout == controller then
        source = FindNamedLayout(data, presets, status.sourceName)
        if status.currentGeometry then
            local saved = FindNamedLayout(data, presets, status.generatedName)
            -- This takeover only removes work from Blizzard. The active
            -- character row still has the anchors the preview can copy.
            transferReview = status.suiteGainedOwnership and saved and saved == active
                and characterType and saved.layoutType == characterType
            if status.currentOwnership or transferReview then
                generated = saved
            end
        end
    end
    local name = LayoutName(active, "")
    if not source and not generated then
        local character = type(OffhandCharDB) == "table" and OffhandCharDB
        local nameKey, idKey = Offhand:GetForeverLayoutKeys(controller)
        local setup = character and character.characterSetup
        local record = RegisteredSharedLayout(name, controller)
        if record then
            source = FindNamedLayout(data, presets, record.sourceName)
            if SharedLayoutRecord(name, controller, geometry) then generated = active end
        elseif character and IsSharedLayoutName(name, controller) and character[nameKey] == name
            and tonumber(character[idKey]) == activeID
            and type(setup) == "table" and setup.geometrySignature == geometry
            and (setup.gamepad == true) == controller then
            -- Older Forever recovery recorded the active layout identity
            -- separately from the generated-layout ticket. Treat its anchors
            -- as already projected when setup confirms this exact span.
            generated = active
        elseif not controller and not (IsSharedLayoutName(name, false) or IsSharedLayoutName(name, true)
            or IsTransferFallbackName(name) or IsCharacterLayoutName(name)) then
            source = active
        end
    end
    if controller and not source and not generated then source = FindGamepadPreset(presets) end
    if not (source or generated) then return nil end
    local context = {source = source, generated = generated, generatedActive = generated ~= nil and generated == active,
        rect = rect, controller = controller, transferReview = transferReview}
    context.transferLayout, context.transferDefaults = HUDTransferLayout(source, generated, rect, controller, targetSizes)
    if generated and characterType then context.characterOwned = generated.layoutType == characterType end
    return context
end

-- A fallback is a separate, inactive native layout. Leave the active layout,
-- shared Mainhand registry and character recovery ticket with their current owners.
function Mainhand:SaveHUDTransferFallback(context, rows)
    if not Offhand.isForever or InCombatLockdown() or not context.generated then return false, "unavailable" end
    local data, presets = EditModeData(), Presets()
    if not data or type(C_EditMode.SaveLayouts) ~= "function" then return false, "save-api" end
    local source = FindNamedLayout(data, presets, context.generated.layoutName)
    if not source then return false, "source" end

    local layout = DeepCopy(source)
    local changed = false
    for _, entry in ipairs(layout.systems or {}) do
        for _, row in ipairs(rows) do
            if row.anchor and row.system == entry.system and row.systemIndex == entry.systemIndex
                and not entry.anchorInfo2 then
                entry.anchorInfo = DeepCopy(row.anchor)
                entry.isInDefaultPosition = false
                changed = true
                break
            end
        end
    end
    if not changed then return false, "already" end

    for _, existing in ipairs(data.layouts) do
        local name = LayoutName(existing, "")
        if IsTransferFallbackName(name) and existing.interfaceStyle == layout.interfaceStyle
            and SameLayoutData(existing.systems, layout.systems) then
            RememberTransferSource(source, existing)
            return true, name
        end
    end

    local maximum = Constants and Constants.EditModeConsts and Constants.EditModeConsts.EditModeMaxLayoutsPerType
    local accountType = Enum.EditModeLayoutType and Enum.EditModeLayoutType.Account
    local index = #data.layouts + 1
    if accountType and ForeverCharacterLayoutType() then
        index = LayoutInsertIndex(data.layouts, accountType, nil, maximum)
        if not index then return false, "maximum" end
    elseif type(maximum) == "number" and #data.layouts >= maximum then
        return false, "maximum"
    end

    local name, suffix = fallbackBase, 1
    while FindNamedLayout(data, presets, name) do
        suffix = suffix + 1
        name = string.format("%s (%d)", fallbackBase, suffix)
    end
    layout.layoutName, layout.layoutIndex = name, nil
    if accountType then layout.layoutType = accountType end
    -- Forever tracks the active ID separately. Match Edit Mode's insert,
    -- save, notify sequence so it advances character IDs exactly once.
    if type(C_EditMode.OnLayoutAdded) ~= "function" then return false, "save-api" end
    local id = 3 + index
    local expected = tonumber(data.activeLayout)
    if not expected then return false, "save" end
    if expected >= id then expected = expected + 1 end
    local save = DeepCopy(data)
    table.insert(save.layouts, index, layout)
    local called, result = pcall(C_EditMode.SaveLayouts, save)
    if not called or result == false then return false, "save" end
    local saved = EditModeData()
    if not saved or LayoutName(saved.layouts[index]) ~= name then return false, "save" end
    called, result = pcall(C_EditMode.OnLayoutAdded, id, false, false)
    if not called or result == false then return false, "save" end
    local current = EditModeData()
    if not current or current.activeLayout ~= expected or LayoutName(current.layouts[index]) ~= name then
        return false, "save"
    end
    RememberTransferSource(source, current.layouts[index])
    return true, name
end

function Mainhand:SetEditModeLayoutDeferred(deferred)
    if type(OffhandCharDB) ~= "table" then return false end
    local wanted = deferred and true or false
    if not wanted then
        OffhandCharDB.hudSetupReminder = nil
        OffhandCharDB.hudSetupReminderDeclined = nil
    end
    if (OffhandCharDB.mainhandLayoutDeferred == true) == wanted then return true end
    OffhandCharDB.mainhandLayoutDeferred = wanted and true or nil
    if Offhand.isForever and Offhand.ForeverPersistence
        and Offhand.ForeverPersistence.SaveProfileSnapshot then
        Offhand.ForeverPersistence:SaveProfileSnapshot(true)
    end
    return true
end

function Mainhand:PromptReload(reviewHUD)
    if not StaticPopupDialogs or not Offhand.ShowPopup then return false end
    local dialog = StaticPopupDialogs.OFFHAND_MAINHAND_LAYOUT_RELOAD or {
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
    StaticPopupDialogs.OFFHAND_MAINHAND_LAYOUT_RELOAD = dialog
    dialog.offhandAcceptBeforeHide = true
    if NativeGamepadInterface() or (InCombatLockdown and InCombatLockdown())
        or not Offhand:GetReloadUIFunction() then
        -- Preserve the created layout while combat, controller ownership or a
        -- missing reload API requires the player to use the native chat command.
        dialog.text = Offhand.L["MAINHAND_LAYOUT_RELOAD_MANUAL"]
        dialog.button1 = OKAY or "OK"
        dialog.button2 = nil
        dialog.OnAccept = nil
    else
        local record = type(OffhandCharDB) == "table" and OffhandCharDB.mainhandLayout or nil
        dialog.text = NativeGamepadInterface() and type(record) == "table"
            and record.presetApplied == true
            and Offhand.L["MAINHAND_GAMEPAD_PRESET_RELOAD_TEXT"]
            or Offhand.L["MAINHAND_LAYOUT_RELOAD_TEXT"]
        dialog.button1 = RELOADUI or "Reload UI"
        dialog.button2 = LATER or "Later"
        dialog.OnAccept = function()
            if NativeGamepadInterface() or (InCombatLockdown and InCombatLockdown()) then
                Mainhand:PromptReload(reviewHUD)
                return
            end
            local reload = Offhand:GetReloadUIFunction()
            if reload then reload() else Mainhand:PromptReload(reviewHUD) end
        end
    end
    if reviewHUD then dialog.text = dialog.text .. "\n\n" .. Offhand.L["SETUP_REVIEW_HUD"] end
    Offhand:ShowPopup("OFFHAND_MAINHAND_LAYOUT_RELOAD")
    return true
end

function Mainhand:PromptManualLayoutSelection(layoutName, resumeWizard)
    if not StaticPopupDialogs or not Offhand.ShowPopup then return false end
    local dialog = StaticPopupDialogs.OFFHAND_MAINHAND_LAYOUT_SELECT or {
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
    StaticPopupDialogs.OFFHAND_MAINHAND_LAYOUT_SELECT = dialog
    -- Resuming the wizard means its HUD transfer step follows: the provider names that text.
    local transfer = Offhand.HUDTransfer
    local resumeKey = resumeWizard and transfer and type(transfer.text) == "table" and transfer.text.wizardSelectManual
    dialog.text = Offhand.L[resumeKey or "MAINHAND_LAYOUT_SELECT_MANUAL"]
    dialog.button1 = OKAY or "OK"
    dialog.button2 = nil
    dialog.OnAccept = nil
    Offhand:ShowPopup("OFFHAND_MAINHAND_LAYOUT_SELECT", tostring(layoutName or "Offhand"))
    return true
end

-- Read-only discovery for character onboarding. Reuse must never fall through
-- to layout generation, legacy promotion, transformation or SaveLayouts.
local function CharacterSetupLayoutContext(mainhand, expectedName, choices)
    if InCombatLockdown and InCombatLockdown() then return nil, "combat" end
    if not Offhand.db or not Offhand.db.enabled then return nil, "disabled" end
    if not mainhand:GetRect().isSpanned then return nil, "span" end
    if HasExternalController() then return nil, "gamepad" end
    if Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved() then return nil, "input" end
    local manager = _G.EditModeManagerFrame
    if manager and ((manager.IsShown and manager:IsShown()) or manager.editModeActive) then return nil, "open" end
    EnsureEditModeLoaded()
    local data, presets = EditModeData(), Presets()
    if not data or #presets == 0 then return nil, "unavailable" end
    local controller = ControllerMode(presets) and true or false
    if controller and not (Offhand.isForever and NativeGamepadInterface()) then return nil, "gamepad" end
    if type(OffhandCharDB) ~= "table" then return nil, "state" end
    local offset = Offhand.isForever and 3 or #presets
    local preferred, selected, needsRefresh
    local accountType = Enum and Enum.EditModeLayoutType and Enum.EditModeLayoutType.Account
    local seen = {}
    local function Add(row, index, record, shared, review)
        local name = LayoutName(row)
        if seen[name] then return end
        seen[name] = true
        local id = offset + index
        local context = {
            data = data, presets = presets, candidate = row, id = id,
            controller = controller, ownRecord = record, shared = shared,
            transferReview = review, active = tonumber(data.activeLayout) == id,
        }
        preferred = preferred or context
        if expectedName == name then selected = context end
        if choices and not review then
            choices[#choices + 1] = {name = name, shared = shared ~= nil, active = context.active}
        end
    end
    local function AddRecord(record)
        if type(record) ~= "table" or (record.controllerLayout == true) ~= controller then return end
        local status = mainhand:GetLayoutStatus(nil, record)
        if not status.configured or not status.currentGeometry then return end
        local name = record.generatedName
        local row, id, index, preset = FindNamedLayout(data, presets, name)
        if not row or preset then return end
        local characterType = ForeverCharacterLayoutType()
        local review = status.suiteGainedOwnership and characterType and row.layoutType == characterType
            and tonumber(data.activeLayout) == id
        if not status.currentOwnership and not review then needsRefresh = true; return end
        local shared = SharedLayoutRecord(name, controller, record.geometrySignature)
        if shared and accountType and row.layoutType ~= accountType then return end
        if review or shared or IsNamedForPlayer(name, UnitName and UnitName("player"), controller) then
            Add(row, index, record, shared, review)
        end
    end
    -- The selected shared HUD and the personal HUDs (Companion / Manual) can coexist.
    AddRecord(OffhandCharDB.mainhandLayout)
    local records = OffhandCharDB.mainhandLayoutsByMode
    if type(records) == "table" then
        local manual = IsManualSpannedGeometry()
        local personal = records[LayoutModeKey(controller, manual)]
        if personal and personal ~= OffhandCharDB.mainhandLayout then AddRecord(personal) end
        for _, entry in pairs(records) do
            if entry ~= OffhandCharDB.mainhandLayout and entry ~= personal then AddRecord(entry) end
        end
    end
    for index, row in ipairs(data.layouts) do
        if not accountType or row.layoutType == accountType then
            local shared = SharedLayoutRecord(LayoutName(row, ""), controller)
            if shared then Add(row, index, nil, shared) end
        end
    end
    if selected then return selected end
    if expectedName then return nil, "missing" end
    if preferred then return preferred end
    return nil, needsRefresh and "ownership" or "missing"
end

function Mainhand:GetCharacterSetupLayoutStatus(includeChoices)
    local choices = includeChoices and {} or nil
    local context, reason = CharacterSetupLayoutContext(self, nil, choices)
    if not context then return {ready = false, available = false, reason = reason} end
    return {
        ready = context.ownRecord ~= nil and context.active and not context.transferReview,
        available = true, name = LayoutName(context.candidate), transferReview = context.transferReview,
        choices = choices,
    }
end

function Mainhand:UseExistingEditModeLayout(expectedName, requireCurrentOwnership)
    local context, reason = CharacterSetupLayoutContext(self, expectedName)
    if not context then return false, reason end
    local name = LayoutName(context.candidate)
    if context.transferReview and (not expectedName or requireCurrentOwnership) then return false, "review" end
    -- Capture rollback provenance before SetActiveLayout can change live data.
    local source, sourceID, _, preset = ResolveActiveLayout(context.data, context.presets)
    local active = context.active
    if not active then
        if not C_EditMode or type(C_EditMode.SetActiveLayout) ~= "function" then return false, "activate-api" end
        local called, result = Mainhand:ActivateNativeLayout(context.id)
        local current = EditModeData()
        if not called or result == false or not current
            or tonumber(current.activeLayout) ~= context.id then return false, "activate-api" end
    end
    local record = context.ownRecord and DeepCopy(context.ownRecord)
    if not record then
        local registry = type(OffhandDB) == "table" and OffhandDB.sharedMainhandLayouts
        local prior = source and type(registry) == "table" and registry[LayoutName(source)]
        if source ~= context.candidate and type(prior) == "table" and prior.version == 1
            and prior.client == SharedLayoutClient() then
            local original, id, _, isPreset = FindNamedLayout(context.data, context.presets, prior.sourceName)
            if original and original ~= source then source, sourceID, preset = original, id, isPreset
            else source, sourceID, preset = context.presets[1], 1, true end
        end
        if source and not self:IsCharacterEditModeLayoutAllowed(LayoutName(source)) then
            source, sourceID, preset = context.presets[1], 1, true
        end
        local shared = context.shared
        record = {
            version = 1, generatedName = name, generatedID = context.id,
            sourceName = source == context.candidate and shared.sourceName or LayoutName(source),
            sourceID = source == context.candidate and shared.sourceID or sourceID,
            sourcePreset = source == context.candidate and shared.sourcePreset or preset == true,
            geometrySignature = self:GetGeometrySignature(), movedSystems = shared.movedSystems,
            controllerLayout = context.controller and true or nil,
            ownerName = UnitName and UnitName("player") or nil,
            ownerGUID = UnitGUID and UnitGUID("player") or nil,
            ownershipSignature = shared.ownershipSignature,
        }
    end
    record.generatedID, record.activationPending = context.id, nil
    if context.transferReview then record.ownershipSignature = LayoutOwnershipSignature() end
    local previous = OffhandCharDB.mainhandLayout
    if context.shared and type(previous) == "table" and
        IsNamedForPlayer(previous.generatedName, UnitName and UnitName("player"), previous.controllerLayout) then
        RememberCharacterLayout(previous.controllerLayout, previous)
    end
    OffhandCharDB.mainhandLayout = record
    self:RefreshModernRoots()
    if context.ownRecord and not context.shared then RememberCharacterLayout(context.controller, record) end
    OffhandCharDB.mainhandLayoutDeferred = nil
    OffhandCharDB.hudSetupReminder, OffhandCharDB.hudSetupReminderDeclined = nil, nil
    OffhandCharDB.mainhandWindowedLayout, OffhandCharDB.mainhandWindowedManualLayout = nil, nil
    if Offhand.isForever then
        local nameKey, idKey = Offhand:GetForeverLayoutKeys(context.controller)
        OffhandCharDB[nameKey], OffhandCharDB[idKey] = name, context.id
        OffhandCharDB.foreverEditModeLegacyRecovery, OffhandCharDB.foreverEditModeRecovery = nil, nil
        if Offhand.ForeverPersistence and Offhand.ForeverPersistence.SaveProfileSnapshot then
            Offhand.ForeverPersistence:SaveProfileSnapshot(true)
        end
    else
        OffhandCharDB.editModeLayoutName = name
    end
    return true, name, record.movedSystems or 0, not active
end

