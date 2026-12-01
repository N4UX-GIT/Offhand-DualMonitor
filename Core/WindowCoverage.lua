-- Read-only observation of the drawable WoW window at the last UI load.
local _, Offhand = ...
local Coverage = {}
Offhand.WindowCoverage = Coverage

local function Integer(value)
    return type(value) == "number" and value > -math.huge and value < math.huge
        and value == math.floor(value)
end

local function ReadObservation()
    local raw = _G.OffhandCompanionWindowCoverage
    if raw == nil then return nil, "ABSENT" end
    local now = time and time() or GetServerTime and GetServerTime()
    if type(raw) ~= "table" or raw.schema ~= 1 or not Integer(now)
        or not Integer(raw.observedAt) or raw.observedAt < now - 45 or raw.observedAt > now + 5
        or not Integer(raw.width) or raw.width < 1 or not Integer(raw.height) or raw.height < 1
        or type(raw.displays) ~= "table" or #raw.displays < 1 or #raw.displays > 64 then
        return nil, "UNAVAILABLE"
    end
    for _, r in ipairs(raw.displays) do
        if type(r) ~= "table" or not Integer(r.x) or not Integer(r.y)
            or not Integer(r.width) or r.width < 1 or not Integer(r.height) or r.height < 1 then
            return nil, "UNAVAILABLE"
        end
    end
    return raw
end

-- WoW reads generated addon files only at UI load. A same-size move after
-- that cannot be observed by Lua until the next reload.
local observation, missing = ReadObservation()

-- Sweep across the displays, merging covered intervals within each strip.
-- Side-by-side displays can leave a corner under the shorter monitor; the
-- vertical sweep measures its depth from the bottom just on that monitor.
-- A stacked arrangement has the same problem on its left/right edges.
local function Measure(x, y, width, height, stacked)
    local start, stop, low, high = x, x + width, y, y + height
    if stacked then start, stop, low, high = low, high, start, stop end
    local cuts, rects = {start, stop}, {}
    for _, r in ipairs(observation.displays) do
        local x1, x2, y1, y2 = r.x, r.x + r.width, r.y, r.y + r.height
        if stacked then x1, x2, y1, y2 = y1, y2, x1, x2 end
        x1, x2 = math.max(start, x1), math.min(stop, x2)
        y1, y2 = math.max(low, y1), math.min(high, y2)
        if x1 < x2 and y1 < y2 then
            rects[#rects + 1] = {x1 = x1, x2 = x2, y1 = y1, y2 = y2}
            cuts[#cuts + 1] = x1
            cuts[#cuts + 1] = x2
        end
    end
    if #rects == 0 then return {outside = true} end
    table.sort(cuts)
    table.sort(rects, function(a, b) return a.y1 < b.y1 end)
    local first, last, lowClip, highClip, gap = nil, nil, 0, 0, false
    for i = 1, #cuts - 1 do
        local a, b = cuts[i], cuts[i + 1]
        if a < b then
            local bottom, top
            for _, rect in ipairs(rects) do
                if rect.x1 <= a and rect.x2 >= b then
                    if top and rect.y1 > top then gap = true end
                    bottom = bottom or rect.y1
                    top = math.max(top or rect.y2, rect.y2)
                end
            end
            if bottom then
                if last and last < a then gap = true end
                first, last = first or a, b
                lowClip = math.max(lowClip, bottom - low)
                highClip = math.max(highClip, high - top)
            end
        end
    end
    if stacked then
        return {bottom = first - start, top = stop - last, left = lowClip, right = highClip, gap = gap}
    end
    return {left = first - start, right = stop - last, bottom = lowClip, top = highClip, gap = gap}
end

local function StackedDisplays()
    local xmin, xmax, ymin, ymax
    for _, r in ipairs(observation.displays) do
        local x, y = r.x + r.width / 2, r.y + r.height / 2
        xmin, xmax = math.min(xmin or x, x), math.max(xmax or x, x)
        ymin, ymax = math.min(ymin or y, y), math.max(ymax or y, y)
    end
    return ymax - ymin > xmax - xmin
end

local edges = {{"left", "ALIGN_LEFT"}, {"right", "ALIGN_RIGHT"},
    {"bottom", "WINDOW_COVERAGE_BOTTOM"}, {"top", "WINDOW_COVERAGE_TOP"}}

local function Describe(label, result, lines)
    local L = Offhand.L
    if result.outside then
        lines[#lines + 1] = string.format(L.WINDOW_COVERAGE_OUTSIDE, label)
        return
    end
    local clipped = {}
    for _, edge in ipairs(edges) do
        local pixels = result[edge[1]]
        if pixels > 0 then
            clipped[#clipped + 1] = string.format(L.WINDOW_COVERAGE_EDGE, L[edge[2]], pixels)
        end
    end
    if #clipped > 0 then
        lines[#lines + 1] = string.format(L.WINDOW_COVERAGE_CLIPPED, label, table.concat(clipped, ", "))
    end
    if result.gap then lines[#lines + 1] = string.format(L.WINDOW_COVERAGE_GAP, label) end
end

function Coverage:GetMessage(metrics, diagnostics)
    if not observation and missing == "ABSENT" and not diagnostics then return end
    if not metrics then return end
    local exact = metrics.companionTopology
    local manual = Offhand.ManualCanvas
    local preference = manual and manual:GetGeometryPreference()
    local method = Offhand.GetOnboardingSetupMethod and Offhand:GetOnboardingSetupMethod()
    local expectsCompanion = preference == "EXACT" or (preference ~= "MANUAL" and method == "COMPANION")
    if expectsCompanion and not exact then return end
    local L = Offhand.L
    if not observation then
        if exact then return end
        if missing ~= "ABSENT" then return L.WINDOW_COVERAGE_RELOAD end
        if metrics.manualCanvas or preference == "MANUAL" or method == "MANUAL" or method == "FANCYZONES" then
            return L.WINDOW_COVERAGE_UNAVAILABLE
        end
        return
    end
    local width, height = metrics.physicalWidth, metrics.physicalHeight
    if GetPhysicalScreenSize then width, height = GetPhysicalScreenSize() end
    if width ~= observation.width or height ~= observation.height
        or metrics.physicalWidth ~= observation.width or metrics.physicalHeight ~= observation.height then
        if not exact then return L.WINDOW_COVERAGE_RELOAD end
        return
    end
    local split = metrics.isSpanned and (metrics.manualCanvas or exact)
    local stacked = StackedDisplays()
    local lines = {}
    if split then
        Describe(L.WORKSPACE_ROUTE_MAINHAND, Measure(metrics.gamePixelLeft, metrics.gamePixelBottom,
            metrics.gamePixelWidth, metrics.gamePixelHeight, stacked), lines)
        if metrics.workspaceRegions then
            for index, region in ipairs(metrics.workspaceRegions) do
                Describe(string.format(L.WORKSPACE_REGION_NUMBER, index), Measure(region.pixelX, region.pixelY,
                    region.pixelWidth, region.pixelHeight, stacked), lines)
            end
        else
            Describe(L.WINDOW_COVERAGE_WORKSPACE, Measure(metrics.workspacePixelLeft, metrics.workspacePixelBottom,
                metrics.workspacePixelWidth, metrics.workspacePixelHeight, stacked), lines)
        end
        -- A matching window size can survive a manual move. Warn on physical
        -- clipping of a claimed exact region, while leaving intentional voids quiet.
        if #lines == 0 and exact then return end
        if #lines == 0 then lines[1] = L.WINDOW_COVERAGE_FITS end
    end
    if exact and not split then return end
    -- The unoccupied part of a correctly calibrated manual layout can still
    -- extend outside the desktop. Distinguish that from clipping actual content.
    if not split or diagnostics or lines[1] == L.WINDOW_COVERAGE_FITS then
        Describe(L.WINDOW_COVERAGE_WINDOW, Measure(0, 0, observation.width, observation.height, stacked), lines)
    end
    if #lines == 0 then lines[1] = L.WINDOW_COVERAGE_FITS end
    return string.format(L.WINDOW_COVERAGE_LAST, table.concat(lines, " "))
end
