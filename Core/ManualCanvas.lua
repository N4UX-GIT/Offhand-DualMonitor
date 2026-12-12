--[[
    Offhand: Multi-Monitor Workspace Addon
    Core/ManualCanvas.lua: remembered addon-only window geometry
--]]

local _, Offhand = ...

local ManualCanvas = {}
Offhand.ManualCanvas = ManualCanvas

function ManualCanvas:UseFullHeight()
    Offhand.db.aspectRatioMode = "FILL"
    Offhand.db.gameHeightRatio = 1
end

function ManualCanvas:SelectLayout(preset, mainhand)
    local db = Offhand.db
    local metrics = Offhand.Viewport:GetMetrics()
    if metrics.companionTopology then return end
    local canvasSize = metrics.manualCanvasSize
        or string.format("%dx%d", metrics.physicalWidth, metrics.physicalHeight)
    if db.manualEstimatedSplit and db.manualLayoutSize == canvasSize and db.layoutPreset == preset
        and metrics.manualCanvasID then
        if db.primaryPosition ~= mainhand then self:SwapEstimatedScreens(metrics, mainhand) end
        return
    end
    db.manualEstimatedSplit = nil
    db.manualEstimatedWorkspace = nil
    if preset == "LANDSCAPE_DUAL" then
        if db.manualLayoutSize ~= canvasSize or db.layoutPreset ~= preset or db.deckWidthRatio ~= 0.5 then
            self:UseFullHeight()
        end
        db.deckWidthRatio = 0.5
    elseif preset == "STACKED_VERTICAL" and db.layoutPreset ~= preset then
        db.deckWidthRatio = 0.5
    elseif preset == "PORTRAIT_LEFT_LANDSCAPE_RIGHT" and db.layoutPreset ~= preset then
        db.deckWidthRatio = 0.36
        db.aspectRatioMode = "16_9"
    end
    db.layoutPreset, db.primaryPosition = preset, mainhand
    db.manualLayoutSize = canvasSize
end

local SCHEMA = 1
local MAX_CANVASES = 8
local MATCH_DIMENSION_RATIO = 0.01
local MATCH_PIXEL_CAP = 48
local MATCH_ASPECT_RATIO = 0.0075
local CLOSE_DIMENSION_RATIO = 0.03
local CLOSE_ASPECT_RATIO = 0.015
local AMBIGUITY_SCORE_GAP = 0.0025

local function Finite(value)
    value = tonumber(value)
    return value and value == value and value > -math.huge and value < math.huge
        and value or nil
end

local function Positive(value)
    value = Finite(value)
    return value and value > 0 and value or nil
end

local function Unit(value)
    value = Finite(value)
    return value and value >= 0 and value <= 1 and value or nil
end

local function ValidNormalizedRect(rect)
    if type(rect) ~= "table" then return false end
    local x, y = Unit(rect.x), Unit(rect.y)
    local width, height = Positive(rect.width), Positive(rect.height)
    return x and y and width and height and width <= 1 and height <= 1
        and x + width <= 1.0001 and y + height <= 1.0001
end

local function Arrangement(db)
    if db and (db.layoutPreset == "STACKED_VERTICAL"
        or db.primaryPosition == "TOP" or db.primaryPosition == "BOTTOM") then
        return "STACKED"
    end
    return "SIDE_BY_SIDE"
end

local function CopyRect(rect)
    return { x = tonumber(rect.x), y = tonumber(rect.y),
        width = tonumber(rect.width), height = tonumber(rect.height) }
end

local function StoredWorkspaceSide(record)
    if record.arrangement ~= "SIDE_BY_SIDE" then return nil end
    -- An exact layout remembered before switching to manual positioning can
    -- place Mainhand on the opposite side from the profile's manual preset.
    if tonumber(record.workspace.x) < tonumber(record.game.x) then return "LEFT" end
    if tonumber(record.workspace.x) > tonumber(record.game.x) then return "RIGHT" end
end

-- Side-by-side canvases can have a different visible height on each display.
-- Keep the calibration with the physical side when profiles swap Mainhand.
local function WorkspaceEdges(record, side)
    local bySide = record.workspaceVerticalBounds
    local edges = type(bySide) == "table" and bySide[side]
    if type(edges) == "table" then
        local bottom, top = Unit(edges.bottom), Unit(edges.top)
        if bottom and top and bottom < top then return bottom, top end
    end
    if StoredWorkspaceSide(record) == side then
        local rect = record.workspace
        return rect.y, math.min(1, rect.y + rect.height)
    end
    return 0, 1
end

function ManualCanvas:WorkspaceVerticalPixels(record, primaryPosition, height)
    local bottom, top = WorkspaceEdges(record, primaryPosition == "LEFT" and "RIGHT" or "LEFT")
    local first = math.min(height - 1, math.floor(bottom * height + 0.5))
    local last = math.max(first + 1, math.floor(top * height + 0.5))
    return first, last - first
end

function ManualCanvas:Validate(record)
    if type(record) ~= "table" or tonumber(record.schema) ~= SCHEMA then return nil end
    local width, height = Positive(record.referenceWidth), Positive(record.referenceHeight)
    local aspect, uiAspect = Positive(record.referenceAspect), Positive(record.uiCanvasAspect)
    local mode = record.measurementMode
    local arrangement = record.arrangement
    local position = record.primaryPosition
    if not width or not height or not aspect or not uiAspect
        or math.abs(aspect - width / height) > 0.0001
        or (mode ~= "PHYSICAL_CANVAS" and mode ~= "ASPECT_FALLBACK" and mode ~= "UNVERIFIED")
        or (arrangement ~= "SIDE_BY_SIDE" and arrangement ~= "STACKED")
        or (position ~= "LEFT" and position ~= "RIGHT"
            and position ~= "TOP" and position ~= "BOTTOM")
        or not ValidNormalizedRect(record.game)
        or not ValidNormalizedRect(record.workspace)
        or record.confirmed ~= true then
        return nil
    end
    return {
        schema = SCHEMA,
        name = type(record.name) == "string" and record.name or "Remembered canvas",
        source = record.source == "FANCYZONES" and "FANCYZONES" or "MANUAL",
        referenceWidth = width,
        referenceHeight = height,
        referenceAspect = aspect,
        uiCanvasAspect = uiAspect,
        measurementMode = mode,
        arrangement = arrangement,
        primaryPosition = position,
        game = CopyRect(record.game),
        workspace = CopyRect(record.workspace),
        workspaceVerticalBounds = record.workspaceVerticalBounds,
        estimatedStackedWidths = record.estimatedStackedWidths == true,
        confirmed = true,
        lastConfirmedBuild = record.lastConfirmedBuild,
    }
end
function ManualCanvas:EnsureStorage(readOnly)
    if readOnly then
        if type(OffhandDB) == "table" and tonumber(OffhandDB.manualCanvasSchema) == SCHEMA
            and type(OffhandDB.manualCanvases) == "table" then return OffhandDB.manualCanvases end
        return {}
    end
    if type(OffhandDB) ~= "table" then OffhandDB = {} end
    local storedSchema = tonumber(OffhandDB.manualCanvasSchema)
    if storedSchema and storedSchema > SCHEMA then
        self.storageStatus = "FUTURE_SCHEMA"
        return {}
    end
    self.storageStatus = "READY"
    if storedSchema ~= SCHEMA then
        OffhandDB.manualCanvasSchema = SCHEMA
        OffhandDB.manualCanvases = {}
    elseif type(OffhandDB.manualCanvases) ~= "table" then
        OffhandDB.manualCanvases = {}
    end
    local preference = OffhandDB.preferredGeometrySource
    if preference ~= "AUTO" and preference ~= "MANUAL" and preference ~= "EXACT" then
        OffhandDB.preferredGeometrySource = "AUTO"
    end
    return OffhandDB.manualCanvases
end

function ManualCanvas:GetGeometryPreference(readOnly)
    if readOnly then
        local preference = type(OffhandDB) == "table" and OffhandDB.preferredGeometrySource
        return (preference == "EXACT" or preference == "MANUAL") and preference or "AUTO"
    end
    self:EnsureStorage()
    return OffhandDB.preferredGeometrySource
end

function ManualCanvas:SetGeometryPreference(value)
    if value ~= "AUTO" and value ~= "MANUAL" and value ~= "EXACT" then return false end
    self:EnsureStorage()
    if self.storageStatus == "FUTURE_SCHEMA" then return false end
    OffhandDB.preferredGeometrySource = value
    return true
end

-- Read-only window/display estimate for manual drag setup. WoW can report
-- individual display sizes, while desktop coordinates come from player drag.
function ManualCanvas:GetWindowEstimate(arrangement, mainIndex, offIndex)
    if arrangement ~= "STACKED" and arrangement ~= "SIDE_BY_SIDE" then arrangement = Arrangement(Offhand.db) end
    local width, height, displays, count = Offhand.Viewport:GetSetupDisplaySizes()
    local state = {
        width = width,
        height = height,
        arrangement = arrangement,
        displays = displays,
        count = count,
        canSeedLayout = self.CanSeedWindowLayout and self:CanSeedWindowLayout() or false,
    }
    if not mainIndex and not offIndex and count == 2 and #displays == 2 then
        mainIndex, offIndex = displays[1].index, displays[2].index
        if width and height and width ~= height then
            local d1, d2 = displays[1], displays[2]
            local wLand, d1Land, d2Land = width > height, d1.width > d1.height, d2.width > d2.height
            if d1Land ~= d2Land and wLand == d2Land then
                mainIndex, offIndex = d2.index, d1.index
            end
        end
    end
    local main, off
    for _, display in ipairs(displays) do
        if display.index == mainIndex then main = display end
        if display.index == offIndex and offIndex ~= mainIndex then off = display end
    end
    if main then state.mainIndex, state.mainWidth, state.mainHeight = main.index, main.width, main.height end
    if off then state.offIndex = off.index end
    if main and off then
        if arrangement == "STACKED" then
            state.guessWidth, state.guessHeight = math.max(main.width, off.width), main.height + off.height
        else
            state.guessWidth, state.guessHeight = main.width + off.width, math.max(main.height, off.height)
        end
    end
    return state
end

local function Errors(record, width, height, uiAspect)
    local widthPixels = math.abs(width - record.referenceWidth)
    local heightPixels = math.abs(height - record.referenceHeight)
    local widthError = widthPixels / record.referenceWidth
    local heightError = heightPixels / record.referenceHeight
    local aspectError = math.abs((width / height) - record.referenceAspect)
        / record.referenceAspect
    local uiAspectError = math.abs(uiAspect - record.uiCanvasAspect) / record.uiCanvasAspect
    return widthPixels, heightPixels, widthError, heightError, aspectError, uiAspectError
end

function ManualCanvas:Score(record, width, height, uiAspect, db)
    record = self:Validate(record)
    width, height, uiAspect = Positive(width), Positive(height), Positive(uiAspect)
    if not record or not width or not height or not uiAspect then return nil end
    local wp, hp, we, he, ae, ue = Errors(record, width, height, uiAspect)
    local state = "MISMATCH"
    if record.measurementMode == "UNVERIFIED" then
        state = "UNVERIFIED"
    elseif we <= MATCH_DIMENSION_RATIO and he <= MATCH_DIMENSION_RATIO
        and wp <= MATCH_PIXEL_CAP and hp <= MATCH_PIXEL_CAP
        and ae <= MATCH_ASPECT_RATIO and ue <= MATCH_ASPECT_RATIO then
        state = "MATCH"
    elseif we <= CLOSE_DIMENSION_RATIO and he <= CLOSE_DIMENSION_RATIO
        and ae <= CLOSE_ASPECT_RATIO and ue <= CLOSE_ASPECT_RATIO then
        state = "CLOSE"
    end
    return {
        record = record,
        state = state,
        score = we + he + ae + ue,
        widthError = we,
        heightError = he,
        aspectError = ae,
        uiAspectError = ue,
    }
end

function ManualCanvas:Match(width, height, uiAspect, db, readOnly)
    local candidates = {}
    for id, raw in pairs(self:EnsureStorage(readOnly)) do
        local candidate = self:Score(raw, width, height, uiAspect, db)
        if candidate and candidate.state ~= "MISMATCH" then
            candidate.id = id
            candidates[#candidates + 1] = candidate
        end
    end
    table.sort(candidates, function(a, b) return a.score < b.score end)
    if #candidates == 0 then
        return { state = "MISMATCH", candidateCount = 0 }
    end
    if #candidates > 1
        and math.abs(candidates[2].score - candidates[1].score) <= AMBIGUITY_SCORE_GAP then
        return { state = "AMBIGUOUS", candidateCount = #candidates,
            first = candidates[1], second = candidates[2] }
    end
    local winner = candidates[1]
    winner.candidateCount = #candidates
    return winner
end

local function NextID(canvases)
    for index = 1, MAX_CANVASES do
        local id = "manual-" .. index
        if canvases[id] == nil then return id end
    end
end

function ManualCanvas:RememberFromMetrics(metrics, name, source)
    if type(metrics) ~= "table" then return false, "unavailable" end
    local width, height = Positive(metrics.physicalWidth), Positive(metrics.physicalHeight)
    local sw, sh = Positive(metrics.screenWidth), Positive(metrics.screenHeight)
    if not width or not height or not sw or not sh then return false, "unavailable" end
    local canvases = self:EnsureStorage()
    if self.storageStatus == "FUTURE_SCHEMA" then return false, "future-schema" end
    local current = self:Match(width, height, sw / sh, Offhand.db)
    if current.state == "AMBIGUOUS" then return false, "ambiguous" end
    local seed = metrics.manualWindowLayout
    if seed then
        local liveSeed = self:GetWindowLayoutSeed(width, height)
        if not liveSeed or liveSeed.draft ~= seed.draft or current.id or metrics.companionTopology then
            return false, "unavailable"
        end
    end
    local profile = seed or Offhand.db
    local id = (current.state == "MATCH" or current.state == "CLOSE") and current.id
        or NextID(canvases)
    if not id then return false, "limit" end
    local function normalize(x, y, w, h)
        return { x = x / width, y = y / height, width = w / width, height = h / height }
    end
    local build
    if GetBuildInfo then
        local ok, version, number, _, interfaceVersion = pcall(GetBuildInfo)
        if ok then build = table.concat({tostring(version or ""), tostring(number or ""),
            tostring(interfaceVersion or "")}, ":") end
    end
    local record = {
        schema = SCHEMA,
        name = type(name) == "string" and name ~= "" and name
            or (canvases[id] and canvases[id].name)
            or string.format("%dx%d %s", width, height, Arrangement(profile)),
        source = source == "FANCYZONES" and "FANCYZONES" or "MANUAL",
        referenceWidth = width,
        referenceHeight = height,
        referenceAspect = width / height,
        uiCanvasAspect = sw / sh,
        measurementMode = "PHYSICAL_CANVAS",
        arrangement = Arrangement(profile),
        primaryPosition = profile and profile.primaryPosition or "RIGHT",
        game = normalize(metrics.gamePixelLeft, metrics.gamePixelBottom,
            metrics.gamePixelWidth, metrics.gamePixelHeight),
        workspace = normalize(metrics.workspacePixelLeft, metrics.workspacePixelBottom,
            metrics.workspacePixelWidth, metrics.workspacePixelHeight),
        confirmed = true,
        estimatedStackedWidths = (seed and seed.vertical) or (current.record and current.record.estimatedStackedWidths) or nil,
        lastConfirmedBuild = build,
    }
    if not self:Validate(record) then return false, "invalid" end
    if current.id and current.record then
        -- Preserve the other side across a profile switch and re-remember.
        -- The active side always takes its bounds from this fresh measurement.
        local bySide = {}
        local storedSide = StoredWorkspaceSide(record)
        for _, side in ipairs({"LEFT", "RIGHT"}) do
            if side ~= storedSide then
                local bottom, top = WorkspaceEdges(current.record, side)
                if bottom > 0 or top < 1 then
                    bySide[side] = {bottom = bottom, top = top}
                end
            end
        end
        if next(bySide) then record.workspaceVerticalBounds = bySide end
    end
    if seed then self:CommitWindowLayout(seed, width, height) end
    canvases[id] = record
    -- Remembering the current window explicitly hands geometry ownership from
    -- any loaded Companion bridge to the confirmed manual canvas. Keep that
    -- choice active so stale exact topology cannot retake priority on the next
    -- metrics read. Selecting Companion changes the preference back to AUTO.
    OffhandDB.preferredGeometrySource = "MANUAL"
    self.lastMatch = nil
    return true, id, record
end

function ManualCanvas:SetWorkspaceVerticalBounds(metrics, bottomUI, topUI)
    if not metrics or not metrics.manualCanvasID then return false end
    local live = Offhand.Viewport:GetMetrics()
    if not live.manualCanvas or live.manualCanvasID ~= metrics.manualCanvasID
        or live.manualCanvasArrangement ~= "SIDE_BY_SIDE" or Arrangement(Offhand.db) ~= "SIDE_BY_SIDE"
        or live.physicalWidth ~= metrics.physicalWidth or live.physicalHeight ~= metrics.physicalHeight
        or live.screenWidth ~= metrics.screenWidth or live.screenHeight ~= metrics.screenHeight
        or live.workspaceLeft ~= metrics.workspaceLeft or live.workspaceRight ~= metrics.workspaceRight
        or live.workspaceBottom ~= metrics.workspaceBottom or live.workspaceTop ~= metrics.workspaceTop then
        return false
    end
    bottomUI, topUI = Finite(bottomUI), Finite(topUI)
    if not bottomUI or not topUI or bottomUI < 0 or topUI > live.screenHeight
        or (topUI - bottomUI) * live.physicalHeight < live.screenHeight then return false end
    local record = self:EnsureStorage()[live.manualCanvasID]
    if not record then return false end
    local side = Offhand.db.primaryPosition == "LEFT" and "RIGHT" or "LEFT"
    local bottom, top = bottomUI / live.screenHeight, topUI / live.screenHeight
    if StoredWorkspaceSide(record) == side then
        record.workspace.y, record.workspace.height = bottom, top - bottom
        if type(record.workspaceVerticalBounds) == "table" then record.workspaceVerticalBounds[side] = nil end
    else
        if type(record.workspaceVerticalBounds) ~= "table" then record.workspaceVerticalBounds = {} end
        record.workspaceVerticalBounds[side] = {bottom = bottom, top = top}
    end
    local edges = self.GetEstimatedWorkspace and self:GetEstimatedWorkspace(live.manualCanvasID)
    if edges then
        edges.start, edges.extent = bottom, top - bottom
        edges.aspectMode = nil
    end
    return true
end

function ManualCanvas:Forget(id)
    local canvases = self:EnsureStorage()
    if self.storageStatus == "FUTURE_SCHEMA" then return false end
    if type(id) ~= "string" or canvases[id] == nil then return false end
    canvases[id] = nil
    self.lastMatch = nil
    return true
end

function ManualCanvas:GetDiagnostics()
    local count = 0
    for _ in pairs(self:EnsureStorage()) do count = count + 1 end
    local match = self.lastMatch or {}
    return {
        schema = SCHEMA,
        preference = self:GetGeometryPreference(),
        count = count,
        state = self.storageStatus == "FUTURE_SCHEMA" and "FUTURE_SCHEMA"
            or match.state or "UNEVALUATED",
        id = match.id,
        name = match.record and match.record.name or nil,
        source = match.record and match.record.source or nil,
        candidateCount = match.candidateCount or 0,
    }
end

