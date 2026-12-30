-- Calculate in physical pixels, then convert into UIParent units.
local _, Offhand = ...
local Viewport = {}
Offhand.Viewport = Viewport

local function Number(value, fallback, low, high)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then value = fallback end
    return math.max(low, math.min(high, value))
end

local function ValidRect(rect, pw, ph)
    if type(rect) ~= "table" then return false end
    local x, y, w, h = tonumber(rect.x), tonumber(rect.y), tonumber(rect.width), tonumber(rect.height)
    return x and y and w and h and w > 0 and h > 0 and x >= 0 and y >= 0
        and x + w <= pw + 2 and y + h <= ph + 2
end

local function Near(value, expected)
    return math.abs((tonumber(value) or -1) - expected) <= 2
end

local function CanvasAspect(width, height)
    width, height = tonumber(width), tonumber(height)
    if not width or not height or width <= 0 or height <= 0
        or width ~= width or height ~= height
        or width == math.huge or height == math.huge then return nil end
    return width / height
end

local function WrathWindowStatus(layout, first, second)
    if GetCVar("gxWindow") ~= "1" then return "windowed mode off" end
    if type(layout) ~= "table" then return "missing layout" end
    local standard = layout.schema == 1 and layout.mode == "DUAL_DISPLAY"
    local regions = (layout.schema == 2 or layout.schema == 3) and layout.mode == "CUSTOM_REGIONS"
    if not (standard or regions) then return "unsupported layout" end
    if first == nil and second == nil then return "both samples missing" end
    if type(first) ~= "table" or type(second) ~= "table" then return "missing or invalid sample" end
    if type(first.token) ~= "string" or first.token == "" or second.token ~= first.token then
        return "window identity mismatch"
    end
    if type(first.layout) ~= "string" or first.layout ~= layout.generatedAt or second.layout ~= first.layout then
        return "layout identity mismatch"
    end
    if second.width ~= first.width or second.height ~= first.height then return "sample sizes differ" end
    if type(first.serial) ~= "number" or type(second.serial) ~= "number" then return "invalid sample serial" end
    if second.serial <= first.serial then return "samples did not advance" end
    if second.displayMode ~= first.displayMode then return "window mode changed" end
    if first.displayMode == "restored" or first.displayMode == "window-restored" then return "restored" end
    if first.width ~= layout.physicalWidth or first.height ~= layout.physicalHeight then return "window size differs from plan" end
    return "matched"
end

function Viewport:GetWrathWindowDiagnostics()
    local function sample(record)
        if type(record) ~= "table" then return "missing" end
        return string.format("#%s (%sx%s)", tostring(record.serial or "?"),
            tostring(record.width or "?"), tostring(record.height or "?"))
    end
    return self.wrathWindowStatus or "not checked", sample(_G.OffhandCoAWindow), sample(_G.OffhandCoAWindowConfirm)
end

function Viewport:CheckWrathWindow()
    if not Offhand.isLegacyWrath or Offhand.clientBuild ~= "12340" then return end
    local layout = _G.OffhandCompanionTopology
    local first = _G.OffhandCoAWindow
    self.wrathWindowStatus = WrathWindowStatus(layout, first, _G.OffhandCoAWindowConfirm)
    if self.wrathWindowStatus == "restored" then
        self.observedWrathRestore = layout
        if first.displayMode == "restored" and Offhand.ApplyCoADisplay then
            Offhand:ApplyCoADisplay("restored")
        end
        return
    end
    if self.wrathWindowStatus ~= "matched" then return end
    self.observedWrathTopology = layout
    if first.displayMode == "spanned" and Offhand.ApplyCoADisplay then
        Offhand:ApplyCoADisplay("spanned", first.width, first.height)
    end
    if Offhand.db and Offhand.db.enabled then
        Offhand:RunOrQueueCombat(function() Offhand:ApplyFullLayout() end)
    end
end

local function ValidateCompanionPlan(topology)
    if type(topology) ~= "table" then return nil, "ABSENT" end
    if tonumber(topology.schema) == 3 then
        topology = Offhand.WorkspaceRegions and Offhand.WorkspaceRegions:ValidateFlexibleTopology(topology)
        if not topology then return nil, "MISMATCH" end
    elseif tonumber(topology.schema) == 2 then
        topology = Offhand.WorkspaceRegions and Offhand.WorkspaceRegions:ValidateTopology(topology)
        if not topology then return nil, "MISMATCH" end
    elseif tonumber(topology.schema) ~= 1 then return nil, "ABSENT" end
    local topologyWidth = tonumber(topology.physicalWidth)
    local topologyHeight = tonumber(topology.physicalHeight)
    if not CanvasAspect(topologyWidth, topologyHeight)
        or not ValidRect(topology.game, topologyWidth, topologyHeight)
        or not ValidRect(topology.workspace, topologyWidth, topologyHeight) then
        return nil, "MISMATCH"
    end
    return topology
end

function Viewport:IsWrathWindowPairMissing()
    local raw = _G.OffhandCompanionTopology
    return self.wrathWindowStatus == "both samples missing"
        and type(raw) == "table" and raw.schema == 1 and raw.mode == "DUAL_DISPLAY"
        and type(raw.generatedAt) == "string" and raw.generatedAt ~= ""
        and ValidateCompanionPlan(raw) ~= nil
end

-- A guide can fit inside this fraction of UIParent even if the actual window
-- still covers one monitor. Never use this preview to accept a span.
function Viewport:GetWrathGuidePreview(metrics)
    local raw = _G.OffhandCompanionTopology
    if not metrics or metrics.isSpanned or metrics.topologyStatus == "RESTORED"
        or type(raw) ~= "table" or self.observedWrathRestore == raw
        or raw.schema ~= 1 or raw.mode ~= "DUAL_DISPLAY" then return end
    local plan = ValidateCompanionPlan(raw)
    if not plan or not CanvasAspect(metrics.screenWidth, metrics.screenHeight)
        or not CanvasAspect(metrics.physicalWidth, metrics.physicalHeight) then return end
    local game = plan.game
    if not Near(game.width, metrics.physicalWidth) or not Near(game.height, metrics.physicalHeight) then return end
    local ux, uy = metrics.screenWidth / plan.physicalWidth, metrics.screenHeight / plan.physicalHeight
    return {isSpanned = true, gameLeft = game.x * ux, gameBottom = game.y * uy,
        gameRight = (game.x + game.width) * ux, gameTop = (game.y + game.height) * uy,
        gameWidth = game.width * ux, gameHeight = game.height * uy}
end

function Viewport:GetCompanionTopology(pw, ph, sw, sh, topology)
    local rawTopology = topology or _G.OffhandCompanionTopology
    local plan, failure = ValidateCompanionPlan(rawTopology)
    if not plan then return nil, failure end
    -- Restore observations refer to the original bridge object before validation.
    if self.observedWrathRestore == rawTopology then return nil, "RESTORED" end
    topology = plan
    local topologyWidth, topologyHeight = tonumber(plan.physicalWidth), tonumber(plan.physicalHeight)
    -- Either native API can lag an external resize. Even an exact physical
    -- report must agree with the current UI canvas before applying the span.
    local canvasAspect = CanvasAspect(sw, sh)
    local topologyAspect = topologyWidth / topologyHeight
    local canvasMatches = canvasAspect and math.abs(canvasAspect - topologyAspect) <= 0.01
    -- Region validation returns a copy. Match the observed bridge by identity
    -- and check the backing canvas aspect, including any Companion padding.
    if (topology.schema == 2 or topology.schema == 3) and self.observedWrathTopology == rawTopology
        and GetCVar("gxWindow") == "1"
        and canvasAspect and math.abs(canvasAspect - topologyAspect) <= 0.01 then
        return topology, "READY"
    end
    -- Build 12340 can stretch its unchanged 4:3 UI over the whole window.
    -- The native window observation distinguishes identical in-game readings.
    if canvasAspect
        and Offhand.isLegacyWrath and Offhand.clientBuild == "12340"
        and topology.schema == 1 and topology.mode == "DUAL_DISPLAY"
        and GetCVar("gxWindow") == "1" and (self.observedWrathTopology == topology
            or (self.confirmedWrathTopology == topology and GetCVar("gxMaximize") == "1")) then
        return topology, "READY"
    end
    -- A resolution set for the span can still match the old layout on disk
    -- after the native window has been restored or its observer has stopped.
    if Offhand.isLegacyWrath and Offhand.clientBuild == "12340"
        and OffhandDB and OffhandDB.coaDisplayResolution and topology.mode == "DUAL_DISPLAY" then
        return nil, "MISMATCH"
    end
    if Near(topologyWidth, pw) and Near(topologyHeight, ph) then
        if canvasMatches then return topology, "READY" end
        return nil, "MISMATCH"
    end

    -- Classic Era, Anniversary and Forever clients can keep reporting the native size
    -- of one monitor after an external borderless window resize. Their UIParent
    -- aspect ratio still reflects the complete spanned canvas. Accept the
    -- Companion rectangle only when both signals agree; after Restore Window,
    -- the canvas aspect returns to the single-monitor ratio and this safely
    -- becomes MISMATCH again.
    local reportedDisplay = (Near(topology.game.width, pw) and Near(topology.game.height, ph))
        or (Near(topology.workspace.width, pw) and Near(topology.workspace.height, ph))
    if topology.schema == 2 or topology.schema == 3 then
        for _,r in ipairs(topology.workspaces) do
            reportedDisplay=reportedDisplay or (Near(r.width,pw) and Near(r.height,ph))
        end
    end
    -- Schema 3 can put several regions on one monitor. Only a full physical
    -- monitor in a multi-monitor plan is evidence for the display-mode hint.
    local monitorSizeReported = reportedDisplay and (topology.mode == "DUAL_DISPLAY" or topology.schema == 2)
    if topology.schema == 3 then
        for _,display in ipairs(topology.displays) do
            if Near(display.width, pw) and Near(display.height, ph) then
                reportedDisplay = true
                monitorSizeReported = #topology.displays > 1
            end
        end
    end
    -- Some offset arrangements share one display's aspect. In that case the
    -- canvas cannot distinguish a span from a restored window; require the
    -- exact physical bounds instead of accepting ambiguous stale dimensions.
    local reportedAspect = CanvasAspect(pw, ph)
    if canvasMatches and reportedDisplay and reportedAspect
        and math.abs(reportedAspect - topologyAspect) > 0.01 then
        return topology, "READY", monitorSizeReported
    end
    return nil, "MISMATCH", monitorSizeReported
end

local function ReadCVarNumber(name, allowZero)
    local function read(getter, setter)
        if type(getter) ~= "function" then return nil end
        local ok, value = pcall(getter, name)
        value = ok and tonumber(value) or nil
        local minimum = allowZero and 0 or 0.0000001
        if value and value == value and value >= minimum and value < math.huge then
            return value, type(setter) == "function" and setter or nil
        end
    end
    local value, setter = read(GetCVar, SetCVar)
    if value ~= nil then return value, setter end
    -- Some hybrid clients retain the legacy global API while exposing a
    -- particular CVar only through C_CVar. Do not let a legacy nil prevent the
    -- namespaced probe.
    return read(C_CVar and C_CVar.GetCVar, C_CVar and C_CVar.SetCVar)
end

local function ReadNumericCVar(name)
    return ReadCVarNumber(name, false)
end

local WORLD_TEXT_SCALE_CVARS = {"WorldTextScale_v2", "WorldTextScale"}

local function ReadWorldTextScale()
    for _, name in ipairs(WORLD_TEXT_SCALE_CVARS) do
        local value = ReadNumericCVar(name)
        if value then return value, name end
    end
end

-- Expose only the selected native control, not the implementation details of
-- reading or writing it. Forever's versioned control also owns native speech-
-- bubble presentation, so ChatBubbles uses this capability signal to avoid
-- applying a second frame scale that changes the engine's screen anchor.
function Viewport:GetWorldTextScaleControl()
    local value, name = ReadWorldTextScale()
    return name, value
end

local function ReadNonNegativeCVar(name)
    return ReadCVarNumber(name, true)
end

local function WriteNumericCVar(name, value)
    local current, setter = ReadCVarNumber(name, false)
    -- An equal-height span normally leaves world text untouched. Avoid
    -- dispatching another CVar change while the window is being restored.
    if current and tonumber(value) and math.abs(current - tonumber(value)) < 0.00001 then return true end
    setter = setter or SetCVar or (C_CVar and C_CVar.SetCVar)
    if not setter or not value then return false end
    return pcall(setter, name, string.format("%.6f", value))
end

local function WriteBooleanCVar(name, value)
    local _, setter = ReadCVarNumber(name, true)
    setter = setter or SetCVar or (C_CVar and C_CVar.SetCVar)
    if not setter or value == nil then return false end
    return pcall(setter, name, tonumber(value) and tonumber(value) >= 0.5 and "1" or "0")
end

local function RestoreLegacyFriendlyPlayerNames(db)
    if not db or db.originalFriendlyPlayerName == nil then return end
    local friendlyNames = ReadNonNegativeCVar("UnitNameFriendlyPlayerName")
    local original = tonumber(db.originalFriendlyPlayerName)
    if original ~= 0 and original ~= 1 then
        db.originalFriendlyPlayerName = nil
        return
    end
    if friendlyNames == nil then return end
    -- Older releases forced this preference on. Restore only that forced value;
    -- an already-off value belongs to the player. Retry a failed restore later.
    if friendlyNames == 1 and original == 0
        and not WriteBooleanCVar("UnitNameFriendlyPlayerName", original) then return end
    db.originalFriendlyPlayerName = nil
end

local function ValidPositive(value)
    value = tonumber(value)
    return value and value == value and value > 0 and value < math.huge
end

local function ReadNamePlateDimensions()
    if not C_NamePlate or type(C_NamePlate.GetNamePlateSize) ~= "function" then return nil end
    local ok, width, height = pcall(C_NamePlate.GetNamePlateSize)
    if not ok or not ValidPositive(width) or not ValidPositive(height) then return nil end
    return width, height
end

local trackedNamePlateFrames = setmetatable({}, { __mode = "k" })

local function ParseReleaseVersion(value)
    if type(value) ~= "string" then return nil end
    local major, minor, patch, label, number = string.lower(value):match(
        "^v?(%d+)%.(%d+)%.(%d+)%-?([%a]*)[%.%-]?(%d*)$")
    if not major then return nil end
    if label ~= "" and label ~= "beta" then return nil end
    if label == "beta" and number == "" then return nil end
    return {
        major = tonumber(major), minor = tonumber(minor), patch = tonumber(patch),
        beta = label == "beta" and tonumber(number) or nil,
        stable = label == "",
    }
end

function Viewport:CompareReleaseVersions(actual, expected)
    local left, right = ParseReleaseVersion(actual), ParseReleaseVersion(expected)
    if not left or not right then return nil end
    for _, field in ipairs({"major", "minor", "patch"}) do
        if left[field] ~= right[field] then return left[field] > right[field] and 1 or -1 end
    end
    if left.stable ~= right.stable then return left.stable and 1 or -1 end
    if left.stable or left.beta == right.beta then return 0 end
    return left.beta > right.beta and 1 or -1
end

local function CompanionVersionStatus(topology)
    local actual = topology and type(topology.companionVersion) == "string"
        and topology.companionVersion or nil
    local expected = type(Offhand.companionMinVersion) == "string"
        and Offhand.companionMinVersion ~= "" and Offhand.companionMinVersion
        or (type(Offhand.companionFullVersion) == "string"
            and Offhand.companionFullVersion or nil)
    if not actual or actual == "" then return "UNKNOWN", nil, expected end
    if not expected or expected == "" then return "UNKNOWN", actual, nil end
    local comparison = Viewport:CompareReleaseVersions(actual, expected)
    if comparison == nil then
        return string.lower(actual) == string.lower(expected) and "MATCH" or "UNKNOWN",
            actual, expected
    end
    return comparison >= 0 and "MATCH" or "MISMATCH", actual, expected
end

-- A stale exact topology is unsafe on every client. An absent topology is
-- different: it is the packaged state for users who deliberately span the WoW
-- window themselves, so the saved percentage geometry remains authoritative.
function Viewport:IsRecoveryTopologyStatus(topologyStatus)
    return topologyStatus == "MISMATCH"
end

function Viewport:IsSingleScreenRecovery(metrics)
    return metrics and not metrics.isSpanned
        and (self:IsRecoveryTopologyStatus(metrics.topologyStatus) or metrics.topologyStatus == "RESTORED"
            or metrics.manualCanvasState == "MISMATCH"
            or metrics.manualCanvasState == "AMBIGUOUS"
            or metrics.manualCanvasState == "UNVERIFIED"
            or metrics.manualCanvasState == "UNREMEMBERED"
            or metrics.manualCanvasState == "EXACT_REQUIRED") or false
end

local function NamePlateScaleFrame(namePlate)
    local unitFrame = namePlate and namePlate.UnitFrame
    if not unitFrame or type(unitFrame.GetScale) ~= "function"
        or type(unitFrame.SetScale) ~= "function"
        or type(unitFrame.ClearAllPoints) ~= "function"
        or type(unitFrame.SetPoint) ~= "function"
        or type(unitFrame.SetSize) ~= "function"
        or type(unitFrame.SetAllPoints) ~= "function" then return nil end
    if type(unitFrame.IsForbidden) == "function" then
        local ok, forbidden = pcall(unitFrame.IsForbidden, unitFrame)
        if not ok or forbidden then return nil end
    end
    return unitFrame
end

local function ReadFrameScale(frame)
    local ok, scale = pcall(frame.GetScale, frame)
    scale = ok and tonumber(scale) or nil
    return ValidPositive(scale) and scale or nil
end

local function ReadFrameEffectiveScale(frame)
    if not frame or type(frame.GetEffectiveScale) ~= "function" then return nil end
    local ok, scale = pcall(frame.GetEffectiveScale, frame)
    scale = ok and tonumber(scale) or nil
    return ValidPositive(scale) and scale or nil
end

local function RestoreTrackedNamePlateFrame(scaleFrame, state)
    local restored = false
    local current = ReadFrameScale(scaleFrame)
    if current and state.applied and state.original
        and math.abs(current - state.applied) < 0.00001
        and pcall(scaleFrame.SetScale, scaleFrame, state.original) then
        restored = true
    end
    if state.detached and state.owner then
        pcall(scaleFrame.ClearAllPoints, scaleFrame)
        pcall(scaleFrame.SetAllPoints, scaleFrame, state.owner)
    end
    return restored
end

local function FrameIsForbidden(frame)
    if not frame or type(frame.IsForbidden) ~= "function" then return false end
    local ok, forbidden = pcall(frame.IsForbidden, frame)
    return not ok or forbidden and true or false
end

function Viewport:CanUseNativeHUDScale()
    local compatibility = Offhand.MainhandCompatibility
    return Offhand.isForever and not (compatibility and compatibility.IsControllerMode
        and compatibility.IsControllerMode())
end

-- Return the one-screen scale before applying any topology compensation.
-- Forever's live root can be 0.64 with a uiScale CVar of 1. Observe the
-- root itself and never feed our own reduced scale back into the next pass.
function Viewport:GetHUDScale()
    local db = Offhand.db
    local configured = Number(db and db.hudScale, 0.70, 0.25, 1.25)
    if not db or db.hudScaleExplicit ~= false or math.abs(configured - 0.70) > 0.00001
        or not self:CanUseNativeHUDScale() then return configured end
    -- Preview never enters SavedVariables or the Forever recovery snapshot.
    if self.previewHUDProfile == db and db.reviewBeta54Scale then return 0.70 end
    local native = UIParent and UIParent.GetScale and UIParent:GetScale()
    if not ValidPositive(native) then return configured end
    if self.appliedScale and self.originalScale and math.abs(native - self.appliedScale) < 0.00001 then
        native = self.originalScale
    end
    return native
end

local function DesiredHUDScale(metrics)
    if type(metrics) ~= "table" then return nil end
    local physicalHeight = math.max(1, tonumber(metrics.physicalHeight) or 1)
    local gameHeight = math.max(0, tonumber(metrics.gamePixelHeight) or 0)
    local gameWidth = math.max(0, tonumber(metrics.gamePixelWidth) or 0)
    local geometryScale = math.min(gameHeight / physicalHeight,
        gameWidth * 768 / (1100 * physicalHeight))
    return math.max(0.05, geometryScale * Viewport:GetHUDScale())
end

function Viewport:GetTargetHUDScale(metrics)
    return DesiredHUDScale(metrics)
end

local function WorldTextFineTune()
    return Number(Offhand.db and Offhand.db.worldTextScale, 1, 0.25, 1.50)
end

local function WorldTextCompensationRatio(metrics)
    if type(metrics) ~= "table" then return 1 end
    local physicalHeight = math.max(1, tonumber(metrics.physicalHeight) or 1)
    local gameHeight = math.max(0, tonumber(metrics.gamePixelHeight) or 0)
    local heightRatio = gameHeight / physicalHeight
    local db = Offhand.db
    if not db or db.worldTextCompensation == false then return 1 end
    local fineTune = WorldTextFineTune()
    -- Equal-height spans need no automatic topology correction, but the
    -- explicit fine-tuning control must still remain effective. Returning a
    -- hard-coded 1 here made every slider value a no-op on the most common
    -- side-by-side layout.
    if math.abs(heightRatio - 1) <= 0.01 then return fineTune end
    return math.max(0.05, DesiredHUDScale(metrics) * fineTune)
end

function Viewport:RestoreNamePlateVisualScale()
    local restored = 0
    for scaleFrame, state in pairs(trackedNamePlateFrames) do
        if RestoreTrackedNamePlateFrame(scaleFrame, state) then restored = restored + 1 end
        trackedNamePlateFrames[scaleFrame] = nil
    end
    self.namePlateCompensationRatio = nil
    self.namePlateVisualFrameCount = 0
    return restored
end

function Viewport:RestoreNamePlateUnit(unitToken)
    if not unitToken then return false end
    for scaleFrame, state in pairs(trackedNamePlateFrames) do
        if state.unitToken == unitToken then
            RestoreTrackedNamePlateFrame(scaleFrame, state)
            trackedNamePlateFrames[scaleFrame] = nil
            return true
        end
    end
    return false
end

function Viewport:ApplyNamePlateFrame(namePlate, targetEffectiveScale)
    local scaleFrame = NamePlateScaleFrame(namePlate)
    if not scaleFrame then return false end
    local current = ReadFrameScale(scaleFrame)
    local parentEffectiveScale = ReadFrameEffectiveScale(namePlate)
    if not current or not parentEffectiveScale then return false end

    local state = trackedNamePlateFrames[scaleFrame]
    -- Blizzard or another addon can legitimately replace the local scale. If
    -- that happens, adopt the new value as the baseline instead of multiplying
    -- our previous correction again.
    if not state or not state.applied
        or math.abs(current - state.applied) >= 0.00001 then
        state = {
            original = current,
            owner = namePlate,
            unitToken = namePlate.unitToken or scaleFrame.unit,
        }
        trackedNamePlateFrames[scaleFrame] = state
    end
    -- Enemy, friendly, selected and distance-scaled nameplates can have
    -- different C++-owned base scales. A single multiplier therefore makes
    -- one class too large or too small. Normalize each UnitFrame against its
    -- own parent so its final effective scale matches Blizzard's HUD preview.
    local desired = state.original * targetEffectiveScale / parentEffectiveScale
    -- Friendly base frames can expose smaller current bounds than the native
    -- Size preset even though they share the same Blizzard setup options.
    -- Use the read-only native dimensions for the explicit UnitFrame bounds;
    -- never feed these values back through SetNamePlateSize.
    local width, height = ReadNamePlateDimensions()
    if not width or not height then
        local widthOK, fallbackWidth = pcall(namePlate.GetWidth, namePlate)
        local heightOK, fallbackHeight = pcall(namePlate.GetHeight, namePlate)
        if not widthOK or not heightOK or not ValidPositive(fallbackWidth)
            or not ValidPositive(fallbackHeight) then return false end
        width, height = fallbackWidth, fallbackHeight
    end
    -- SetAllPoints resolves the child's local width inversely to its scale,
    -- cancelling horizontal compensation while fixed-height regions grow.
    -- Give the child explicit native bounds before scaling so both axes use
    -- the same factor. RestoreTrackedNamePlateFrame returns Blizzard's anchor
    -- contract before the pooled frame can be reused by the options preview.
    local boundsOK = pcall(function()
        scaleFrame:ClearAllPoints()
        scaleFrame:SetPoint("CENTER", namePlate, "CENTER", 0, 0)
        scaleFrame:SetSize(width, height)
    end)
    if not boundsOK then return false end
    state.detached = true
    if math.abs(current - desired) >= 0.00001 then
        if not pcall(scaleFrame.SetScale, scaleFrame, desired) then return false end
    end
    state.applied = desired
    return true
end

function Viewport:ApplyNamePlateVisualScale(metrics)
    if Offhand._loggingOut then return end
    if not Offhand.db or not Offhand.db.enabled or not metrics or not metrics.isSpanned then
        self:RestoreNamePlateVisualScale()
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        if not self.namePlateVisualPending and type(Offhand.RunOrQueueCombat) == "function" then
            self.namePlateVisualPending = true
            Offhand:RunOrQueueCombat(function()
                Viewport.namePlateVisualPending = nil
                local live = Offhand.db and Offhand.db.enabled and Viewport:GetMetrics() or nil
                Viewport:ApplyNamePlateVisualScale(live)
            end)
        end
        return
    end
    self.namePlateVisualPending = nil
    if not C_NamePlate or type(C_NamePlate.GetNamePlates) ~= "function" then return end
    local ok, namePlates = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(namePlates) ~= "table" then return end

    -- The C++ nameplate frame owns both its dimensions and its base scale.
    -- Changing either produces stretching or is overwritten by the client.
    -- Compensate only the Lua UnitFrame contents, using the same scale as the
    -- HUD preview so the selected Blizzard Size remains visually consistent.
    local targetEffectiveScale = DesiredHUDScale(metrics)
    if not targetEffectiveScale then return end
    local count = 0
    for _, namePlate in pairs(namePlates) do
        if self:ApplyNamePlateFrame(namePlate, targetEffectiveScale) then count = count + 1 end
    end
    self.namePlateCompensationRatio = targetEffectiveScale
    self.namePlateVisualFrameCount = count
end

function Viewport:ScheduleNamePlateVisualScale()
    if Offhand._loggingOut or self.namePlateVisualScheduled then return end
    self.namePlateVisualScheduled = true
    local function apply()
        Viewport.namePlateVisualScheduled = nil
        -- ApplyGlobalScale handles every plate once with the settled geometry.
        -- Still release removed units immediately before the pool reuses them.
        if Offhand._loggingOut or Offhand._displayGeometryTransitionActive then return end
        local metrics = Offhand.db and Offhand.db.enabled and Viewport:GetMetrics() or nil
        Viewport:ApplyNamePlateVisualScale(metrics)
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, apply) else apply() end
end

-- SetPoint offsets belong to the receiving frame, not its relative frame.
function Viewport:SetPoint(frame, point, relativePoint, x, y)
    local factor = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
    frame:SetPoint(point, UIParent, relativePoint, x * factor, y * factor)
end

local function SafeSingleScreenMetrics(sw, sh, pw, ph, preset, topologyStatus, manualState)
    return {
        screenWidth = sw, screenHeight = sh, physicalWidth = pw, physicalHeight = ph,
        deckWidth = 0, workspaceWidth = 0, workspaceHeight = 0,
        workspaceLeft = 0, workspaceBottom = 0, workspaceRight = 0, workspaceTop = 0,
        workspacePixelLeft = 0, workspacePixelBottom = 0,
        workspacePixelWidth = 0, workspacePixelHeight = 0,
        gameWidth = sw, gameHeight = sh, gameLeft = 0, gameBottom = 0,
        gameRight = sw, gameTop = sh, gamePixelLeft = 0, gamePixelBottom = 0,
        gamePixelWidth = pw, gamePixelHeight = ph, hudScale = 1, bezel = 0,
        preset = preset, actualAR = pw / ph, arMode = "NATIVE", isSpanned = false,
        companionTopology = false, topologyStatus = topologyStatus,
        manualCanvasState = manualState,
    }
end

-- Bordered Windows titlebars and taskbars trim a manual mixed-height span vertically while
-- shifting the client bottom above the shorter monitor's physical bottom. Cap manual aspect/seed
-- heights to the remaining visible height on that shorter monitor so WorldFrame and generated HUD
-- top edges stay below the physical top bezel instead of extending into the void.
local function BorderedMixedHeightMaxHeight(self, pw, ph, width)
    if type(self.GetSetupDisplaySizes) ~= "function" then return nil end
    local _, _, displays = self:GetSetupDisplaySizes()
    if type(displays) ~= "table" or #displays ~= 2 then return nil end
    local a, b = displays[1], displays[2]
    if not a or not b or a.height == b.height then return nil end
    local planWidth = a.width + b.width
    local planHeight = math.max(a.height, b.height)
    local shorter = a.height < b.height and a or b
    local chromeY = planHeight - ph
    if math.abs(pw - planWidth) > planWidth * 0.05 then return nil end
    if chromeY < 16 or chromeY > math.floor(planHeight * 0.12) then return nil end
    if math.abs(width - shorter.width) > shorter.width * 0.10 then return nil end
    local bottomChrome = math.floor(chromeY * 0.625 + 0.5)
    return math.max(1, shorter.height - bottomChrome)
end

local function BuildCompanionMetrics(self, topology, sw, sh, preset)
    local companionVersionStatus, companionVersion, expectedCompanionVersion = CompanionVersionStatus(topology)
    local pw, ph = tonumber(topology.physicalWidth), tonumber(topology.physicalHeight)
    local ux, uy = sw / pw, sh / ph
    local gameUx = (self.confirmedWrathTopology == topology or self.observedWrathTopology == topology) and ux or uy
    local game, workspace = topology.game, topology.workspace
    local width = math.floor(tonumber(game.width) + 0.5)
    local height = math.floor(tonumber(game.height) + 0.5)
    local left = math.floor(tonumber(game.x) + 0.5)
    local bottom = math.floor(tonumber(game.y) + 0.5)
    local workspaceLeft = math.floor(tonumber(workspace.x) + 0.5)
    local workspaceBottom = math.floor(tonumber(workspace.y) + 0.5)
    local workspaceWidth = math.floor(tonumber(workspace.width) + 0.5)
    local workspaceHeight = math.floor(tonumber(workspace.height) + 0.5)
    local metrics = {
        screenWidth = sw, screenHeight = sh, physicalWidth = pw, physicalHeight = ph,
        deckWidth = workspaceWidth * ux,
        workspaceWidth = workspaceWidth * ux, workspaceHeight = workspaceHeight * uy,
        workspaceLeft = workspaceLeft * ux, workspaceBottom = workspaceBottom * uy,
        workspaceRight = (workspaceLeft + workspaceWidth) * ux,
        workspaceTop = (workspaceBottom + workspaceHeight) * uy,
        workspacePixelLeft = workspaceLeft, workspacePixelBottom = workspaceBottom,
        workspacePixelWidth = workspaceWidth, workspacePixelHeight = workspaceHeight,
        gameWidth = width * gameUx, gameHeight = height * uy,
        gameLeft = left * gameUx, gameBottom = bottom * uy,
        gameRight = (left + width) * gameUx, gameTop = (bottom + height) * uy,
        gamePixelLeft = left, gamePixelBottom = bottom,
        gamePixelWidth = width, gamePixelHeight = height,
        hudScale = 1, bezel = 0, preset = preset,
        actualAR = width / height, arMode = "NATIVE", isSpanned = true,
        companionTopology = true, topologySchema = tonumber(topology.schema),
        topologyMode = topology.mode, topologyStatus = "READY",
        controllerAimActive = topology.controllerAimActive,
        paddedDualDisplay = Offhand.isForever and topology.mode == "DUAL_DISPLAY" and
            (math.max(left + width, workspaceLeft + workspaceWidth) - math.min(left, workspaceLeft) < pw
            or math.max(bottom + height, workspaceBottom + workspaceHeight) - math.min(bottom, workspaceBottom) < ph),
        companionVersionStatus = companionVersionStatus,
        companionVersion = companionVersion,
        expectedCompanionVersion = expectedCompanionVersion,
    }
    if Offhand.WorkspaceRegions then metrics=Offhand.WorkspaceRegions:ApplyMetrics(metrics,topology) end
    if Offhand.WorkspaceScale then metrics=Offhand.WorkspaceScale:ApplyTopologyMetrics(metrics,topology) end
    return metrics
end

local function CalculateMetrics(self, allowUnconfirmedManual, sw, sh, pw, ph, check, seed)
    if not pw or pw <= 0 or not ph or ph <= 0 then pw, ph = sw, sh end
    local db = seed or Offhand.db
    if not db then return SafeSingleScreenMetrics(sw, sh, pw, ph) end
    local preset = db.layoutPreset or "PORTRAIT_LEFT_LANDSCAPE_RIGHT"
    local topology, topologyStatus, monitorSizeReported = self:GetCompanionTopology(pw, ph, sw, sh)
    if check then check.monitorSizeReported = monitorSizeReported == true end
    local manual = Offhand.ManualCanvas
    local readOnly = check ~= nil
    local geometryPreference = manual and manual:GetGeometryPreference(readOnly) or "AUTO"
    if topologyStatus == "RESTORED" and geometryPreference ~= "MANUAL" and not allowUnconfirmedManual then
        return SafeSingleScreenMetrics(sw, sh, pw, ph, preset, topologyStatus)
    end
    local readyCompanion = topologyStatus == "READY" and topology or nil
    if geometryPreference == "MANUAL" then topology = nil end
    if topology then
        return BuildCompanionMetrics(self, topology, sw, sh, preset)
    end

    -- Explicit Companion setup still owns the layout when an addon update
    -- replaces the generated bridge. A saved manual canvas with the same
    -- window size can describe a different Mainhand rectangle.
    local needsExact = geometryPreference == "EXACT" or (geometryPreference == "AUTO"
        and Offhand.GetOnboardingSetupMethod and Offhand:GetOnboardingSetupMethod(readOnly) == "COMPANION")
    local raw = _G.OffhandCompanionTopology
    local rejectedRegions = geometryPreference ~= "MANUAL" and type(raw) == "table"
        and (tonumber(raw.schema) or 0) >= 2
    if rejectedRegions or (needsExact and not allowUnconfirmedManual) then
        -- Preserve the existing mismatch recovery when Restore Window leaves
        -- a schema 1 bridge loaded for a window that no longer matches it.
        local state
        if rejectedRegions or geometryPreference == "EXACT" or topologyStatus ~= "MISMATCH" then
            state = "EXACT_REQUIRED"
        end
        return SafeSingleScreenMetrics(sw, sh, pw, ph, preset, topologyStatus, state)
    end

    local manualMatch, acceptedManual
    if manual and not needsExact then
        manualMatch = manual:Match(pw, ph, sw / math.max(sh, 1), db, readOnly)
        if not check then manual.lastMatch = manualMatch end
        if manualMatch.state == "MATCH" or manualMatch.state == "CLOSE" then
            acceptedManual = manualMatch
        end
    end
    if not acceptedManual and not allowUnconfirmedManual then
        if geometryPreference == "MANUAL" and readyCompanion then
            local fallback = BuildCompanionMetrics(self, readyCompanion, sw, sh, preset)
            fallback.companionFallbackFromManual = true
            return fallback
        end
        local state = manualMatch and manualMatch.state or "UNREMEMBERED"
        return SafeSingleScreenMetrics(sw, sh, pw, ph, preset, topologyStatus, state)
    end

    local ux, uy = sw / pw, sh / ph
    
    local isVertical = (db.primaryPosition == "TOP" or db.primaryPosition == "BOTTOM")
    
    local ratio = Number(db.deckWidthRatio, preset == "LANDSCAPE_DUAL" and 0.5 or 0.36, 0.10, 0.90)
    local deck = isVertical and math.floor(ph * ratio + 0.5) or math.floor(pw * ratio + 0.5)
    local bezel = isVertical and math.floor(Number(db.bezelGap, 0, 0, ph - deck - 1) + 0.5) or math.floor(Number(db.bezelGap, 0, 0, pw - deck - 1) + 0.5)
    
    local width = isVertical and pw or (pw - deck - bezel)
    local height = isVertical and (ph - deck - bezel) or ph
    -- The manual dual-landscape preset describes two equal halves. Before
    -- the player chooses an aspect, use the height WoW actually rendered.
    local equalLandscape = not isVertical and preset == "LANDSCAPE_DUAL" and ratio == 0.5
    local mode = db.aspectRatioMode or (equalLandscape and "FILL" or "16_9")
    
    local bottom = 0
    if isVertical then
        bottom = db.primaryPosition == "TOP" and (deck + bezel) or 0
    else
        bottom = math.floor(Number(db.gameBottomPixels, 0, 0, ph - 1) + 0.5)
        if mode == "FILL" then
            if db.aspectRatioMode then
                height = ph * Number(db.gameHeightRatio, 0.5625, 0.05, 1)
            end
        else
            local ar = mode == "16_9" and 16 / 9 or mode == "21_9" and 21 / 9 or mode == "32_9" and 32 / 9
                or Number(db.customAspectRatio, 16 / 9, 0.25, 8)
            height = width / ar
        end
        local cappedManualHeight = (mode ~= "FILL" or (db.aspectRatioMode and Number(db.gameHeightRatio, 0.5625, 0.05, 1) < 0.999))
            and BorderedMixedHeightMaxHeight(self, pw, ph, width) or nil
        if cappedManualHeight then
            height = math.min(height, math.max(1, cappedManualHeight - bottom))
        end
        height = math.max(1, math.min(math.floor(height + 0.5), ph - bottom))
    end
    
    local left = 0
    if not isVertical then
        left = db.primaryPosition == "LEFT" and 0 or deck + bezel
    else
        left = math.floor(Number(db.gameLeftPixels, 0, 0, pw - 1) + 0.5)
        width = pw - left
    end
    
    local gameHeight = height * uy
    local workspaceLeft, workspaceBottom, workspaceWidth, workspaceHeight
    local swappedStart, swappedExtent
    if acceptedManual and manual.GetEstimatedWorkspacePixels then
        swappedStart, swappedExtent = manual:GetEstimatedWorkspacePixels(acceptedManual.id, isVertical and pw or ph)
    end
    if isVertical then
        workspaceLeft, workspaceWidth = 0, pw
        if seed then
            workspaceWidth = math.floor(pw * seed.workspaceFraction + 0.5)
            workspaceLeft = pw - workspaceWidth
        elseif swappedStart then
            workspaceLeft, workspaceWidth = swappedStart, swappedExtent
        elseif acceptedManual and acceptedManual.record.estimatedStackedWidths then
            local record = acceptedManual.record
            local rect = record.primaryPosition == db.primaryPosition and record.workspace or record.game
            workspaceWidth = math.floor(pw * rect.width + 0.5)
            workspaceLeft = math.floor(pw * rect.x + 0.5)
        end
        workspaceBottom = db.primaryPosition == "TOP" and 0 or (bottom + height + bezel)
        workspaceHeight = deck
    else
        workspaceLeft = db.primaryPosition == "LEFT" and (left + width + bezel) or 0
        workspaceBottom, workspaceWidth, workspaceHeight = 0, deck, ph
        if seed then
            workspaceHeight = math.floor(ph * seed.workspaceFraction + 0.5)
        elseif swappedStart then
            workspaceBottom, workspaceHeight = swappedStart, swappedExtent
        elseif acceptedManual then
            workspaceBottom, workspaceHeight = manual:WorkspaceVerticalPixels(
                acceptedManual.record, db.primaryPosition, ph)
        end
    end
    local hudScale = 1
    return {
        screenWidth = sw, screenHeight = sh, physicalWidth = pw, physicalHeight = ph,
        deckWidth = isVertical and (deck * uy) or (deck * ux), gameWidth = width * uy, gameHeight = gameHeight,
        workspaceWidth = workspaceWidth * ux, workspaceHeight = workspaceHeight * uy,
        workspaceLeft = workspaceLeft * ux, workspaceBottom = workspaceBottom * uy,
        workspaceRight = (workspaceLeft + workspaceWidth) * ux,
        workspaceTop = (workspaceBottom + workspaceHeight) * uy,
        workspacePixelLeft = workspaceLeft, workspacePixelBottom = workspaceBottom,
        workspacePixelWidth = workspaceWidth, workspacePixelHeight = workspaceHeight,
        gameLeft = left * uy, gameBottom = bottom * uy,
        gameRight = (left + width) * uy, gameTop = (bottom + height) * uy,
        gamePixelLeft = left, gamePixelBottom = bottom,
        gamePixelWidth = width, gamePixelHeight = height,
        hudScale = hudScale, bezel = isVertical and (bezel * uy) or (bezel * ux), preset = preset,
        actualAR = width / height, arMode = mode, isSpanned = true,
        companionTopology = false, topologyStatus = topologyStatus,
        manualCanvas = acceptedManual ~= nil,
        manualCanvasState = acceptedManual and acceptedManual.state or "UNCONFIRMED",
        manualCanvasID = acceptedManual and acceptedManual.id or nil,
        manualCanvasArrangement = acceptedManual and acceptedManual.record.arrangement or nil,
        manualCanvasSize = acceptedManual and string.format("%dx%d",
            acceptedManual.record.referenceWidth, acceptedManual.record.referenceHeight) or nil,
        manualCanvasName = acceptedManual and acceptedManual.record.name or nil,
        manualCanvasSource = acceptedManual and acceptedManual.record.source or nil,
        manualWindowLayout = seed,
    }
end

function Viewport:GetMetrics(allowUnconfirmedManual)
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local pw, ph = GetPhysicalScreenSize()
    return CalculateMetrics(self, allowUnconfirmedManual, sw, sh, pw, ph)
end

-- Only shorten the resize wait for an exact single-to-dual transition.
-- GetMetrics can accept stale physical readings on some clients. During a
-- burst require both sources to agree and use the read-only geometry path.
function Viewport:ReadSpanCandidate()
    -- Mainhand:Update runs on each event and may have already seen the
    -- larger canvas. Only the last completed layout describes the origin.
    local plan = _G.OffhandCompanionTopology
    if not Offhand.isForever or not Offhand.db or not Offhand.db.enabled
        or Offhand._settledDisplaySpanned ~= false or InCombatLockdown()
        or type(plan) ~= "table" or plan.schema ~= 1 or plan.mode ~= "DUAL_DISPLAY" then return end
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local scale = UIParent:GetEffectiveScale()
    local pw, ph = GetPhysicalScreenSize()
    if not (pw and ph and sw and sh and scale and pw > 0 and ph > 0 and sw > 0 and sh > 0 and scale > 0)
        or pw ~= plan.physicalWidth or ph ~= plan.physicalHeight
        or math.abs(sw / sh - pw / ph) > .001 then return end
    if Offhand.ManualCanvas and Offhand.ManualCanvas:GetGeometryPreference(true) == "MANUAL" then return end
    local m = CalculateMetrics(self, false, sw, sh, pw, ph, {})
    if m.isSpanned and m.companionTopology and m.topologyStatus == "READY"
        and not m.companionFallbackFromManual then
        return table.concat({sw, sh, scale, pw, ph, m.gameLeft, m.gameBottom, m.gameRight, m.gameTop}, ":")
    end
end

function Viewport:GetManualPreviewMetrics(useWindowEstimate)
    local preview = self:GetMetrics(true)
    local manual = Offhand.ManualCanvas
    if useWindowEstimate and preview.isSpanned and not preview.companionTopology and not preview.manualCanvas
        and manual and manual.GetWindowLayoutSeed then
        local seed = manual:GetWindowLayoutSeed(preview.physicalWidth, preview.physicalHeight)
        if seed then
            return CalculateMetrics(self, true, preview.screenWidth, preview.screenHeight,
                preview.physicalWidth, preview.physicalHeight, nil, seed)
        end
    end
    return preview
end

-- Forever 71542 can change accessibility font heights during a window resize
-- without changing the player's text size or the underlying GameFont family.
-- Refresh through Blizzard only when both dialog styles drift together.
local function AccessibilityFontRatio(manager, name, parent, scale)
    local font = _G[name]
    if not font or not font.GetFont or not parent or not parent.GetFont then return end
    local file, height, flags = font:GetFont()
    local family, size, style = parent:GetFont()
    local base = manager:GetFontBaseHeight(name)
    if issecretvalue and (issecretvalue(file) or issecretvalue(height) or issecretvalue(flags)
        or issecretvalue(family) or issecretvalue(size) or issecretvalue(style) or issecretvalue(base)) then return end
    if not file or file ~= family or flags ~= style or not ValidPositive(height)
        or not ValidPositive(base) or not ValidPositive(size) or math.abs(base - size) > .01 then return end
    return height / (base * scale)
end

-- Forever's stock NavButtonTemplate inherits GameFontNormal. Already-created
-- labels can lose that binding on resize, even while the map is closed.
-- NavBar_Reset pools the buttons and AddButton reuses the stale text width.
local mapStyles = setmetatable({}, {__mode = "k"})
local function RefreshMapLabel(bar, button, ratio)
    if button:IsForbidden() or button:IsProtected() or button:GetParent() ~= bar then return end
    local label = button.text
    if not label or label:IsForbidden() or label:GetFontObject() then return end
    local file, height, flags = label:GetFont()
    local family, size, style = GameFontNormal:GetFont()
    if issecretvalue and (issecretvalue(file) or issecretvalue(height) or issecretvalue(flags)
        or issecretvalue(family) or issecretvalue(size) or issecretvalue(style)) then return end
    if not file or not ValidPositive(height) then return end
    if not ratio then
        mapStyles[label] = {file, height, flags}
    elseif file == family and flags == style and ValidPositive(size) and math.abs(height / size - ratio) < .001 then
        label:SetFontObject(GameFontNormal)
    else
        -- A skin may assign a file directly. Require the very same label,
        -- file, flags and measured resize ratio. Keep the skin's own face.
        local old = mapStyles[label]
        if old and old[1] == file and old[3] == flags and math.abs(height / old[2] - ratio) < .001 then
            label:SetFontHeight(old[2])
        end
    end
end

local function RefreshMapLabels(ratio)
    local map = _G.WorldMapFrame
    if not map or map:IsForbidden() or map:IsProtected() then return end
    local bar = map.NavBar
    if not bar or bar:IsForbidden() or bar:IsProtected() or bar.template ~= "NavButtonTemplate" then return end
    for _, button in ipairs(bar.navList or {}) do pcall(RefreshMapLabel, bar, button, ratio) end
    for _, button in ipairs(bar.freeButtons or {}) do pcall(RefreshMapLabel, bar, button, ratio) end
end

if Offhand.isForever and EventRegistry and EventRegistry.RegisterCallback then
    local function RememberMapLabels()
        if Offhand.db and Offhand.db.enabled and not Offhand._displayGeometryTransitionActive
            and not Offhand._loggingOut and not InCombatLockdown() then
            pcall(RefreshMapLabels)
        end
    end
    EventRegistry:RegisterCallback("WorldMapOnShow", RememberMapLabels, Viewport)
    EventRegistry:RegisterCallback("WorldMapOnHide", RememberMapLabels, Viewport)
end

-- Suite buttons frequently inherit a font object but override the height.
-- Record the actual binding, including overlays. Never infer the player's
-- preferred size by dividing an arbitrary label by the resize factor.
local beforeResize, guildStyle
local function ReadStyle(label, parent, size)
    if not label or not label.GetFont or (label.IsForbidden and label:IsForbidden()) then return end
    local file, height, flags = label:GetFont()
    if issecretvalue and (issecretvalue(file) or issecretvalue(height) or issecretvalue(flags)
        or issecretvalue(size)) then return end
    if not file or not ValidPositive(height) then return end
    return {file = file, height = height, flags = flags, parent = parent, size = size,
        object = label.GetFontObject and label:GetFontObject()}
end

local function StyleRatio(old, current)
    if old and current and old.file == current.file and old.flags == current.flags
        and old.object == current.object and old.parent == current.parent
        and old.size == current.size and old.accessibility == current.accessibility
        and (not old.size or math.abs(old.height - old.size) < .01
            or (old.accessibility and math.abs(old.height - old.accessibility) < .01)) then
        return current.height / old.height
    end
end

local function SuiteStyles(scale, trackerOnly)
    local styles = {scale = scale}
    local bridges = Offhand.Bridges
    if not bridges or not bridges.VisitResizeFonts then return styles end
    local function Label(b, label, size)
        if trackerOnly then return end
        if not label or not label.SetFontHeight or label:IsForbidden() or (issecretvalue and issecretvalue(size))
            or type(size) ~= "number" or not ValidPositive(size) then return end
        local p = label:GetParent()
        if p == b or (p and p == b.TextOverlayContainer and not p:IsForbidden() and p:GetParent() == b) then
            styles[label] = ReadStyle(label, p, size)
        end
    end
    bridges:VisitResizeFonts(function(b, key, macro, count)
        Label(b, b.HotKey, key)
        Label(b, b.Name, macro)
        Label(b, b.Count, count)
    end, function(font, file, size)
        if not font then return end
        if trackerOnly and font ~= ObjectiveTrackerLineFont and font ~= ObjectiveTrackerHeaderFont
            and font ~= UserScaledFontGameNormal and font ~= UserScaledFontGameHighlight then return end
        if font == UserScaledFontGameNormal then styles.custom = true end
        local style = ReadStyle(font, nil, size)
        if style and style.file == file then styles[font] = style end
    end)
    if styles.custom then
        if GetPhysicalScreenSize then styles.w, styles.h = GetPhysicalScreenSize() end
        -- On a cold login the two accessibility copies can still have
        -- Blizzard's measured height even though their parents are skinned.
        for _, name in ipairs({"UserScaledFontGameNormal", "UserScaledFontGameHighlight"}) do
            local style = styles[_G[name]]
            if style and TextSizeManager.GetFontBaseHeight then
                local base = TextSizeManager:GetFontBaseHeight(name)
                if not (issecretvalue and issecretvalue(base)) and ValidPositive(base) then
                    style.accessibility = base * scale
                end
            end
        end
    end
    return styles
end

-- Forever measures quest blocks before the display debounce. A late font
-- repair alone leaves stale line heights until the next quest event. Let
-- Blizzard do its own layout with the original, provider-confirmed sizes.
local function PrepareTrackerFonts()
    local old = beforeResize
    local manager = _G.TextSizeManager
    if not old or not old.custom or not manager or not manager.GetScale
        or not old[ObjectiveTrackerLineFont] or not old[ObjectiveTrackerHeaderFont] then return end
    local scale = manager:GetScale()
    if (issecretvalue and issecretvalue(scale)) or old.scale ~= scale then return end
    local now = SuiteStyles(scale, true)
    if not now.custom then return end
    local a = StyleRatio(old[UserScaledFontGameNormal], now[UserScaledFontGameNormal])
    local b = StyleRatio(old[UserScaledFontGameHighlight], now[UserScaledFontGameHighlight])
    if not a or not b or math.abs(a - b) >= .001 then return end
    for _, font in ipairs({ObjectiveTrackerLineFont, ObjectiveTrackerHeaderFont}) do
        local style = old[font]
        local change = StyleRatio(style, now[font])
        -- The reference fonts still reflect the full resize. After an
        -- intermediate correction the tracker only reflects the last step.
        if change and math.abs(change - 1) > .01
            and (old.w ~= now.w or old.h ~= now.h or style.correctedRatio)
            and math.abs(change * (style.correctedRatio or 1) - a) < .001 then
            if font:SetFont(style.file, style.height, style.flags) ~= false then
                style.correctedRatio = a
            end
        end
    end
end

function Viewport:PrepareForeverTrackerFonts()
    if not Offhand.isForever or not Offhand.db or not Offhand.db.enabled
        or Offhand._loggingOut or InCombatLockdown() then return end
    pcall(PrepareTrackerFonts)
end

local function SuiteRatio(now)
    local old = beforeResize
    if not old or not old.custom or old.scale ~= now.scale or (old.w == now.w and old.h == now.h) then return end
    local a = StyleRatio(old[UserScaledFontGameNormal], now[UserScaledFontGameNormal])
    local b = StyleRatio(old[UserScaledFontGameHighlight], now[UserScaledFontGameHighlight])
    if not a or not b or math.abs(a - 1) <= .01 or math.abs(a - b) >= .001 then return end
    local normal, highlight = old[UserScaledFontGameNormal], old[UserScaledFontGameHighlight]
    if math.abs(normal.height - normal.size) < .01 and math.abs(highlight.height - highlight.size) < .01 then
        return a
    end
    -- Never infer a resize from accessibility copies alone when they
    -- differed from the suite. Require an independent configured target.
    for label, style in pairs(now) do
        if type(style) == "table" and not style.accessibility then
            local change = StyleRatio(old[label], style)
            if change and math.abs(change - a) < .001 then return a end
        end
    end
end

local function RestoreSuiteStyles(now, ratio)
    if not beforeResize or beforeResize.scale ~= now.scale then return end
    for label, style in pairs(now) do
        if type(style) == "table" then
            local old = beforeResize[label]
            local change = StyleRatio(old, style)
            if change and math.abs(change - ratio) < .001 then
                if style.parent then
                    pcall(label.SetFontHeight, label, old.height)
                else
                    pcall(label.SetFont, label, old.file, old.height, old.flags)
                end
            end
        end
    end
end

-- CommunitiesChatFrame copies the chat font at load, before the General
-- tab necessarily has its saved size. On 71542 its private copy was 14
-- after reload while General was 12. Never write the chat preference.
local function RefreshCommunityMessages(ratio)
    local chat = _G.CommunitiesFrame and CommunitiesFrame.Chat
    local messages = chat and chat.MessageFrame
    if not messages or messages:IsForbidden() or messages:IsProtected()
        or messages.hasOwnFontObject ~= true or not messages.SetFont then return end
    local style = ReadStyle(messages, messages)
    if not ratio then guildStyle = style; return end
    if not style then return end
    local file, height, flags = style.file, style.height, style.flags
    -- A suite may reskin both chat references after Guild made its copy.
    local change = StyleRatio(guildStyle, style)
    if change and math.abs(change - ratio) < .001 then
        messages:SetFont(file, guildStyle.height, flags)
        return
    end
    for _, source in ipairs({_G.ChatFontNormal, _G.DEFAULT_CHAT_FRAME}) do
        local family, size, style = source:GetFont()
        if issecretvalue and (issecretvalue(family) or issecretvalue(size) or issecretvalue(style)) then return end
        if file == family and flags == style and ValidPositive(size) and math.abs(height / size - ratio) < .001 then
            messages:SetFont(file, size, flags)
            return
        end
    end
end

function Viewport:RememberForeverFonts(guildOnly)
    if not Offhand.isForever or not Offhand.db or not Offhand.db.enabled or Offhand._loggingOut
        or Offhand._displayGeometryTransitionActive or InCombatLockdown() then return end
    pcall(RefreshCommunityMessages)
    local manager = _G.TextSizeManager
    if guildOnly or not manager or not manager.GetScale then return end
    local ok, result = pcall(function()
        local scale = manager:GetScale()
        if not (issecretvalue and issecretvalue(scale)) and ValidPositive(scale) then return SuiteStyles(scale) end
    end)
    beforeResize = ok and result or nil
end

function Viewport:RefreshForeverTextSize()
    local manager = _G.TextSizeManager
    if not Offhand.isForever or not Offhand.db or not Offhand.db.enabled or Offhand._loggingOut
        or InCombatLockdown() or not manager or not manager.GetScale
        or not manager.GetFontBaseHeight or not manager.UpdateFonts then return end
    local ok, ratio, styles = pcall(function()
        local scale = manager:GetScale()
        if (issecretvalue and issecretvalue(scale)) or not ValidPositive(scale) then return end
        local now = SuiteStyles(scale)
        if now.custom then return SuiteRatio(now), now end
        local normal = AccessibilityFontRatio(manager, "UserScaledFontGameNormal", GameFontNormal, scale)
        local highlight = AccessibilityFontRatio(manager, "UserScaledFontGameHighlight", GameFontHighlight, scale)
        if normal and highlight and math.abs(normal - 1) > .01 and math.abs(normal - highlight) < .001 then
            manager:UpdateFonts()
            return normal, now
        end
    end)
    if ok and ratio then
        pcall(RestoreSuiteStyles, styles, ratio)
        pcall(RefreshMapLabels, ratio)
        pcall(RefreshCommunityMessages, ratio)
        return ratio
    end
end

-- This is the sole scale owner. Never call it from HUD/frame-position hooks.
function Viewport:ApplyGlobalScale()
    if Offhand._loggingOut or InCombatLockdown() or self.scaling then return end
    local db=Offhand.db
    if not db then return end
    local metrics = db.enabled and self:GetMetrics() or nil
    -- Scaling does not own name/nameplate visibility. Clean up the old forced-on
    -- preference once, then leave subsequent choices entirely to the player.
    RestoreLegacyFriendlyPlayerNames(db)
    if not db.enabled or (metrics and not metrics.isSpanned) then
        if Offhand.isForever and Offhand.Mainhand and Offhand.Mainhand.UpdateModernRoots then
            Offhand.Mainhand:UpdateModernRoots(nil)
        end
        if self.originalScale or self.originalWorldScale or db.originalUiScale
            or db.originalWorldTextScale or db.originalNameplateSize then
            self.scaling=true
            local restoredRoot = false
            pcall(function() 
                local previousRoot = UIParent:GetScale()
                local ownsRoot = self.appliedScale
                    and math.abs(UIParent:GetScale() - self.appliedScale) < 0.00001
                if db.originalUiScale then
                    if SetCVar then SetCVar("uiScale", db.originalUiScale) end
                    if ownsRoot or not self.appliedScale then
                        UIParent:SetScale(tonumber(db.originalUiScale) or 1)
                    end
                elseif self.originalScale and ownsRoot then
                    UIParent:SetScale(self.originalScale)
                end
                restoredRoot = math.abs(UIParent:GetScale() - previousRoot) > 0.00001
                
                if db.originalUseUiScale then
                    if SetCVar then SetCVar("useUiScale", db.originalUseUiScale) end
                end
                if db.originalWorldTextScale then
                    local _, availableName = ReadWorldTextScale()
                    WriteNumericCVar(db.originalWorldTextScaleCVar or availableName
                        or "WorldTextScale", db.originalWorldTextScale)
                end
                if db.originalNameplateSize then
                    WriteNumericCVar("nameplateSize", db.originalNameplateSize)
                end
                if WorldFrame and WorldFrame.SetScale and self.originalWorldScale then
                    WorldFrame:SetScale(self.originalWorldScale)
                end
            end)
            -- SetScale does not notify Forever's native panel manager. An open
            -- NPC panel can retain spanned coordinates outside the restored
            -- canvas. Reflow existing native slots without ending or reopening
            -- their interactions, only after releasing a root we changed.
            if restoredRoot and Offhand.isForever and type(UpdateUIPanelPositions) == "function" then
                pcall(UpdateUIPanelPositions)
            end
            self.originalScale = nil
            self.appliedScale = nil
            self.originalWorldScale = nil
            db.originalUiScale = nil
            db.originalUseUiScale = nil
            db.originalWorldTextScale = nil
            db.originalWorldTextScaleCVar = nil
            db.originalNameplateSize = nil
            self.scaling=false
        end
        self:RestoreNamePlateVisualScale()
        return
    end
    local m=metrics or self:GetMetrics()
    local desired=DesiredHUDScale(m)
    
    -- Forever does not scale WorldFrame. Do not enqueue a redundant SetScale
    -- on restore or overwrite a native scale change made during the span.
    if not Offhand.isForever and WorldFrame and WorldFrame.GetScale and not self.originalWorldScale then
        self.originalWorldScale = WorldFrame:GetScale()
    end
    local currentWorldTextScale, worldTextScaleCVar = ReadWorldTextScale()
    if currentWorldTextScale then
        if not db.originalWorldTextScale then
            db.originalWorldTextScale = currentWorldTextScale
        end
        if not db.originalWorldTextScaleCVar then
            db.originalWorldTextScaleCVar = worldTextScaleCVar
        end
    end
    -- Migrate the previous beta's discrete-preset workaround back to the
    -- player's exact setting. Per-frame visual scaling below provides
    -- continuous compensation without changing the Size selection or native
    -- stacking bounds.
    if db.originalNameplateSize then
        WriteNumericCVar("nameplateSize", db.originalNameplateSize)
        db.originalNameplateSize = nil
    end

    -- Keep WorldFrame native. Retail hides protected friendly nameplates from
    -- addon enumeration inside instances, so shrinking this shared root makes
    -- them smaller than accessible enemy plates. Forever 1.60 also proved that
    -- its engine-rendered damage/XP text ignores WorldFrame scale, so mutating
    -- the root there adds risk without correcting the reported text.
    local currentScale = UIParent:GetScale()
    local uiNeedsWrite = math.abs(currentScale - desired) >= 0.00001
    -- Damage numbers and other engine-owned world text are rendered against
    -- the complete spanned window rather than the bounded WorldFrame. Live
    -- comparison shows equal-height spans already render at the native size;
    -- only mixed-height layouts use the Mainhand visual baseline. Preserve the
    -- player's native value as the multiplier and apply explicit fine tuning.
    local worldTextRatio = WorldTextCompensationRatio(m)
    local desiredWorldTextScale = db.originalWorldTextScale
        and db.originalWorldTextScale * worldTextRatio or nil
    local worldTextNeedsWrite = currentWorldTextScale and desiredWorldTextScale
        and math.abs(currentWorldTextScale - desiredWorldTextScale) >= 0.00001
    if not uiNeedsWrite and not worldTextNeedsWrite then
        self:ApplyNamePlateVisualScale(m)
        return
    end
    self.scaling=true
    local ok,err=pcall(function() 
        -- Keep the native CVar separate: client clamping can otherwise cause
        -- every display notification to write it again.
        if uiNeedsWrite then
            UIParent:SetScale(desired)
            -- Keep the value we actually replaced. WoW can resize the root
            -- after a span pass that already matched the requested scale.
            if not self.appliedScale or math.abs(currentScale - self.appliedScale) >= 0.00001 then
                self.originalScale = currentScale
            end
            self.appliedScale = desired
        end
        if worldTextNeedsWrite then
            WriteNumericCVar(worldTextScaleCVar, desiredWorldTextScale)
        end
    end)
    self.scaling=false
    if not ok then error(err) end
    -- Parent effective scales are authoritative only after both roots have
    -- reached their new values; normalizing before this point uses stale
    -- enemy/friendly scales on the first application.
    self:ApplyNamePlateVisualScale(m)
end

function Viewport:IsDualActive()
    return Offhand.db and Offhand.db.enabled
end

-- Keep the raw Companion handoff separate from the applied metrics. When the
-- generated topology is valid but WoW still reports its old bordered-window
-- dimensions, GetMetrics deliberately enters safe single-screen recovery and
-- therefore cannot describe why the exact topology was rejected.
function Viewport:GetTopologyDiagnostics()
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local pw, ph = GetPhysicalScreenSize()
    local physicalSizeKnown = pw and pw > 0 and ph and ph > 0
    if not physicalSizeKnown then pw, ph = sw, sh end
    local topology, status, monitorSizeReported = self:GetCompanionTopology(pw, ph, sw, sh)
    local raw = _G.OffhandCompanionTopology
    local loaded = type(raw) == "table"
    return {
        status = status,
        loaded = loaded,
        schema = loaded and tonumber(raw.schema) or nil,
        generatedAt = loaded and raw.generatedAt or nil,
        companionVersion = loaded and raw.companionVersion or nil,
        expectedWidth = loaded and tonumber(raw.physicalWidth) or nil,
        expectedHeight = loaded and tonumber(raw.physicalHeight) or nil,
        liveWidth = tonumber(pw) or 0,
        liveHeight = tonumber(ph) or 0,
        canvasWidth = tonumber(sw) or 0,
        canvasHeight = tonumber(sh) or 0,
        accepted = topology ~= nil,
        monitorSizeReported = physicalSizeKnown and monitorSizeReported == true or false,
    }
end

local function DiagnosticCVar(name)
    local function read(getter)
        if type(getter) ~= "function" then return nil end
        local ok, value = pcall(getter, name)
        if not ok or (issecretvalue and issecretvalue(value)) then return nil end
        if type(value) == "string" and value ~= "" then return value end
        if type(value) == "number" then return tostring(value) end
    end
    return read(GetCVar) or read(C_CVar and C_CVar.GetCVar) or "unavailable"
end

local function DiagnosticCVarFallback(primary, fallback)
    local value = DiagnosticCVar(primary)
    if value == "unavailable" and fallback then
        value = DiagnosticCVar(fallback)
    end
    return value
end

local function ReadDisplayDimensions(getter, ...)
    if type(getter) ~= "function" then return end
    local ok, w, h = pcall(getter, ...)
    if not ok or (issecretvalue and (issecretvalue(w) or issecretvalue(h))) then return end
    if type(w) == "number" and type(h) == "number"
        and w > 0 and w < math.huge and h > 0 and h < math.huge then return w, h end
end

local function VideoDimensions(getter, ...)
    if type(getter) ~= "function" then return end
    local window = getter(...)
    if (issecretvalue and issecretvalue(window)) or not window then return end
    return window.x, window.y
end

local function GameWindowDimensions()
    return VideoDimensions(C_VideoOptions and C_VideoOptions.GetCurrentGameWindowSize)
end

function Viewport:GetGameWindowSize()
    return ReadDisplayDimensions(GameWindowDimensions)
end

function Viewport:GetSetupDisplaySizes()
    local w, h = self:GetGameWindowSize()
    local displays = {}
    local displayCount
    if C_VideoOptions and C_VideoOptions.GetDefaultGameWindowSize and type(GetMonitorCount) == "function" then
        local ok, count = pcall(GetMonitorCount)
        if ok and not (issecretvalue and issecretvalue(count)) and type(count) == "number"
            and count >= 2 and count <= 65 then
            -- Blizzard Graphics reserves the first entry for "use primary".
            displayCount = count - 1
            for index = 1, displayCount do
                local width, height = ReadDisplayDimensions(VideoDimensions, C_VideoOptions.GetDefaultGameWindowSize, index)
                if width then displays[#displays + 1] = {index = index, width = width, height = height} end
            end
        end
    end
    return w, h, displays, displayCount
end

local function CanvasDimensions()
    return UIParent:GetWidth(), UIParent:GetHeight()
end

function Viewport:GraphicsSettingsOpen()
    for _, panel in ipairs({SettingsPanel or false, VideoOptionsFrame or false}) do
        if panel and panel.IsShown and panel:IsShown() then return true end
    end
    return false
end

local function PixelHeightForCanvas(aspect, width, height)
    if aspect and width and math.abs(width / height - aspect) <= 0.01 then return height end
end

local function PositionDisplayCheck(check, width, height, x, y, gameWidth, gameHeight)
    local ux, uy = check.canvasWidth / width, check.canvasHeight / height
    check.mainWidth, check.mainHeight = gameWidth * ux, gameHeight * uy
    check.mainCenterX = x * ux + check.mainWidth / 2
    check.mainCenterY = y * uy + check.mainHeight / 2
end

local function ManualPlacementChanged(guide, pw, ph, aspect)
    if (guide.placementPhase or 1) > 1 then return true end
    local w, h, startAspect = guide.placementWindowWidth, guide.placementWindowHeight, guide.placementWindowAspect
    if issecretvalue and (issecretvalue(w) or issecretvalue(h) or issecretvalue(startAspect)) then return false end
    if type(w) ~= "number" or type(h) ~= "number" then return false end
    -- A client can retain both physical dimensions across a real span.
    return pw > w or ph > h or (pw == w and ph == h and aspect and type(startAspect) == "number"
        and math.abs(startAspect - aspect) > 0.01)
end

-- All positions and lengths are in UIParent units. The target uses the same
-- unit on both axes so an anisotropic presentation stays visible to the player.
function Viewport:GetDisplayCheckMeasurements(guide)
    local sw, sh = ReadDisplayDimensions(CanvasDimensions)
    local pw, ph = ReadDisplayDimensions(GetPhysicalScreenSize)
    local ww, wh = ReadDisplayDimensions(GameWindowDimensions)
    local check = {
        layout = "SINGLE", windowModeRisk = false,
        canvasWidth = sw, canvasHeight = sh, windowWidth = ww, windowHeight = wh,
        mainWidth = sw, mainHeight = sh,
        mainCenterX = sw and sw / 2, mainCenterY = sh and sh / 2,
    }
    -- The Wrath shim can synthesize a size from saved CVars or UI units.
    -- Keep it out of the native readout, even when layout uses it.
    if not Offhand.legacyPhysicalSizeSource then
        check.reportedWidth, check.reportedHeight = pw, ph
    end
    local aspect = CanvasAspect(sw, sh)
    local reportedPixelHeight = PixelHeightForCanvas(aspect, check.reportedWidth, check.reportedHeight)
    local pixelHeight = PixelHeightForCanvas(aspect, ww, wh) or reportedPixelHeight
    local guidePage = guide and guide.page
    local inGuide = guidePage == 3 or guidePage == 4
    local method = inGuide and Offhand.GetOnboardingSetupMethod and Offhand:GetOnboardingSetupMethod(true)
    if method == "COMPANION" then check.companionSetup = true end
    if sw and pw and Offhand.db and (Offhand.db.enabled or inGuide) then
        local manual = method == "MANUAL" or method == "FANCYZONES"
        -- A first-time manual split can position this dialog before the player
        -- confirms placement. Growth or acknowledgement gives us a reason to
        -- use the proposal; looking at it does not establish a physical span.
        local proposeManual = guidePage == 4 and manual and ManualPlacementChanged(guide, pw, ph, aspect)
        local m = CalculateMetrics(self, proposeManual, sw, sh, pw, ph, check)
        if m.isSpanned then
            if m.companionTopology then
                check.layout = "COMPANION"
                check.planWidth, check.planHeight = m.physicalWidth, m.physicalHeight
            elseif m.manualCanvas then
                check.layout = "MANUAL"
            end
            PositionDisplayCheck(check, m.physicalWidth, m.physicalHeight, m.gamePixelLeft,
                m.gamePixelBottom, m.gamePixelWidth, m.gamePixelHeight)
            -- An accepted plan agrees with the live canvas aspect even when
            -- native getters still describe one monitor. Preserve the intended
            -- line spacing so a low-resolution surface remains detectable.
            pixelHeight = check.planHeight or reportedPixelHeight or pixelHeight
        end
        if check.reportedWidth and Offhand.HasCompanionWindowModeRisk then
            check.windowModeRisk = Offhand:HasCompanionWindowModeRisk(m, check, true)
        end
        if check.windowModeRisk and not m.isSpanned and m.topologyStatus == "MISMATCH" then
            -- Fullscreen can stretch one monitor's game image into a clipped
            -- multi-monitor window. Position only the check inside the plan's
            -- Mainhand fraction; retain single-window metrics and pixel pitch.
            local plan = ValidateCompanionPlan(_G.OffhandCompanionTopology)
            if plan then
                local game = plan.game
                PositionDisplayCheck(check, plan.physicalWidth, plan.physicalHeight,
                    game.x, game.y, game.width, game.height)
            end
        end
    end
    if sh and pixelHeight then check.unitPerPixel = sh / pixelHeight end
    return check
end

function Viewport:GetRenderScale()
    local scale = tonumber(DiagnosticCVar("RenderScale"))
    if scale and scale > 0 and scale < math.huge then return scale end
end

function Viewport:GetFramerate()
    if type(GetFramerate) == "function" then
        local ok, value = pcall(GetFramerate)
        if ok and not (issecretvalue and issecretvalue(value)) then
            local sample = tonumber(value)
            if sample and sample >= 0 and sample < math.huge then return sample end
        end
    end
end

-- Sample graphics settings without enumerating frames or measuring a render buffer.
function Viewport:GetGraphicsDiagnostics()
    local ww, wh = ReadDisplayDimensions(GameWindowDimensions)
    return {
        fps = Viewport:GetFramerate(),
        gameWindow = ww and string.format("%.0fx%.0f", ww, wh) or "unavailable",
        gxMaximize = DiagnosticCVar("gxMaximize"),
        gxWindow = DiagnosticCVar("gxWindow"),
        gxApi = DiagnosticCVar("gxApi"),
        gxVSync = DiagnosticCVarFallback("vsync", "gxVSync"),
        maxFPS = DiagnosticCVar("maxFPS"),
        useMaxFPS = DiagnosticCVar("useMaxFPS"),
        maxFPSBk = DiagnosticCVar("maxFPSBk"),
        useMaxFPSBk = DiagnosticCVar("useMaxFPSBk"),
        renderScale = DiagnosticCVar("RenderScale"),
        dynamicRenderScale = DiagnosticCVar("DynamicRenderScale"),
        resampleQuality = DiagnosticCVar("ResampleQuality"),
        resampleAlwaysSharpen = DiagnosticCVar("ResampleAlwaysSharpen"),
        resampleSharpness = DiagnosticCVar("ResampleSharpness"),
        antiAliasingMode = DiagnosticCVar("ffxAntiAliasingMode"),
        cmaa2Quality = DiagnosticCVar("CMAA2Quality"),
        msaaQuality = DiagnosticCVar("MSAAQuality"),
        msaaAlphaTest = DiagnosticCVar("MSAAAlphaTest"),
    }
end

function Viewport:GetWorldTextDiagnostics(metrics)
    local m = metrics or self:GetMetrics()
    local scale, cvar = ReadWorldTextScale()
    return {
        worldTextScale = scale and tostring(scale) or "unavailable",
        originalWorldTextScale = Offhand.db and Offhand.db.originalWorldTextScale or nil,
        worldTextScaleCVar = cvar or "unavailable",
        worldTextMethod = scale and "CVAR" or "UNMANAGED",
        worldTextCompensationEnabled = Offhand.db and Offhand.db.worldTextCompensation ~= false or false,
        worldTextFineTune = WorldTextFineTune(),
        worldTextHeightRatio = math.max(0, tonumber(m.gamePixelHeight) or 0)
            / math.max(1, tonumber(m.physicalHeight) or 1),
        worldTextCompensationRatio = WorldTextCompensationRatio(m),
    }
end

-- Read-only renderer evidence for performance reports. The physical dimensions
-- describe the bounding surface Windows gives the one spanned WoW window; they
-- do not claim that every pixel receives the same 3D workload. In particular,
-- gxWindowedResolution can remain the saved pre-span window size after an
-- external SetWindowPos and must not be presented as a live backbuffer size.
function Viewport:GetPerformanceDiagnostics(metrics)
    local m = metrics or self:GetMetrics()
    local worldTextScale, worldTextScaleCVar = ReadWorldTextScale()
    local namePlateWidth, namePlateHeight = ReadNamePlateDimensions()
    local namePlateCount, namePlateForbiddenCount = 0, 0
    local namePlateSample
    if C_NamePlate and type(C_NamePlate.GetNamePlates) == "function" then
        local ok, namePlates = pcall(C_NamePlate.GetNamePlates)
        if ok and type(namePlates) == "table" then
            for _, namePlate in pairs(namePlates) do
                namePlateCount = namePlateCount + 1
                local forbidden = FrameIsForbidden(namePlate)
                if forbidden then namePlateForbiddenCount = namePlateForbiddenCount + 1 end
                if not namePlateSample then
                    local unitFrame = namePlate and namePlate.UnitFrame
                    local state = unitFrame and trackedNamePlateFrames[unitFrame] or nil
                    namePlateSample = {
                        forbidden = forbidden,
                        localScale = ReadFrameScale(namePlate),
                        effectiveScale = ReadFrameEffectiveScale(namePlate),
                        originalScale = state and state.original or nil,
                        appliedScale = state and state.applied or nil,
                        unitLocalScale = ReadFrameScale(unitFrame),
                        unitEffectiveScale = ReadFrameEffectiveScale(unitFrame),
                    }
                end
            end
        end
    end
    local spanPixels = math.max(0, tonumber(m.physicalWidth) or 0)
        * math.max(0, tonumber(m.physicalHeight) or 0)
    local mainhandPixels = math.max(0, tonumber(m.gamePixelWidth) or 0)
        * math.max(0, tonumber(m.gamePixelHeight) or 0)
    local diagnostics = self:GetGraphicsDiagnostics()
    local details = {
        spanPixels = spanPixels,
        mainhandPixels = mainhandPixels,
        boundsToMainhandRatio = mainhandPixels > 0 and spanPixels / mainhandPixels or 0,
        gxWindowedResolution = DiagnosticCVar("gxWindowedResolution"),
        lowLatencyMode = DiagnosticCVar("LowLatencyMode"),
        textureFilteringMode = DiagnosticCVar("textureFilteringMode"),
        worldTextScale = worldTextScale and tostring(worldTextScale) or "unavailable",
        worldTextScaleCVar = worldTextScaleCVar or "unavailable",
        originalWorldTextScale = Offhand.db and Offhand.db.originalWorldTextScale or nil,
        worldTextMethod = worldTextScale and "CVAR" or "UNMANAGED",
        worldFrameLocalScale = ReadFrameScale(WorldFrame),
        worldFrameEffectiveScale = ReadFrameEffectiveScale(WorldFrame),
        worldTextHeightRatio = math.max(0, tonumber(m.gamePixelHeight) or 0)
            / math.max(1, tonumber(m.physicalHeight) or 1),
        worldTextCompensationEnabled = Offhand.db
            and Offhand.db.worldTextCompensation ~= false or false,
        worldTextFineTune = WorldTextFineTune(),
        worldTextCompensationRatio = WorldTextCompensationRatio(m),
        nameplateGlobalScale = DiagnosticCVar("nameplateGlobalScale"),
        nameplateSize = DiagnosticCVar("nameplateSize"),
        originalNameplateSize = Offhand.db and Offhand.db.originalNameplateSize or nil,
        nameplateWidth = namePlateWidth,
        nameplateHeight = namePlateHeight,
        nameplateCompensationRatio = self.namePlateCompensationRatio,
        nameplateVisualFrameCount = self.namePlateVisualFrameCount or 0,
        nameplateCount = namePlateCount,
        nameplateForbiddenCount = namePlateForbiddenCount,
        nameplateSample = namePlateSample,
        nameplateHorizontalScale = DiagnosticCVar("NamePlateHorizontalScale"),
        nameplateVerticalScale = DiagnosticCVar("NamePlateVerticalScale"),
        nameplateLargerScale = DiagnosticCVar("nameplateLargerScale"),
        nameplateSelectedScale = DiagnosticCVar("nameplateSelectedScale"),
        nameplateShowFriends = DiagnosticCVar("nameplateShowFriends"),
        nameplateShowOnlyNames = DiagnosticCVar("nameplateShowOnlyNames"),
        unitNameFriendlyPlayerName = DiagnosticCVar("UnitNameFriendlyPlayerName"),
        unitNameEnemyPlayerName = DiagnosticCVar("UnitNameEnemyPlayerName"),
    }
    for key, value in pairs(details) do diagnostics[key] = value end
    return diagnostics
end

function Viewport:CaptureDiagnostics(remember, includeCanvas)
    local m = self:GetMetrics()
    local snapshot = { metrics = m, frames = {} }
    local function ReadPhysicalBounds(frame, onlyShown)
        if not frame or FrameIsForbidden(frame) then return end
        if onlyShown then
            local shown = frame:IsShown()
            if issecretvalue and issecretvalue(shown) then return end
            if not shown then return nil, "hidden" end
        end
        local x, y, w, h = frame:GetRect()
        local scale = frame:GetEffectiveScale()
        local values = {x, y, w, h, scale}
        for i = 1, 5 do
            local value = values[i]
            if (issecretvalue and issecretvalue(value)) or type(value) ~= "number"
                or not (value > -math.huge and value < math.huge) then return end
        end
        if scale <= 0 then return end
        local factorY = scale * m.physicalHeight / 768
        local factorX = factorY
        if (self.confirmedWrathTopology or self.observedWrathTopology) and m.companionTopology then
            local factor = scale / UIParent:GetEffectiveScale()
            factorX = factor * m.physicalWidth / m.screenWidth
            factorY = factor * m.physicalHeight / m.screenHeight
        end
        return {x=x*factorX, y=y*factorY, width=w*factorX, height=h*factorY, scale=scale}
    end
    local ok, world = pcall(ReadPhysicalBounds, _G.WorldFrame)
    if not ok then world = nil end
    snapshot.frames.WorldFrame = world
    if includeCanvas then
        local readable, bounds, status = pcall(ReadPhysicalBounds, Offhand.canvas, true)
        if readable then
            snapshot.frames.OffhandCanvasFrame = bounds
            snapshot.canvasStatus = status
        end
    end
    snapshot.viewportMatches = world and math.abs(world.x - m.gamePixelLeft) < 1
        and math.abs(world.y - m.gamePixelBottom) < 1
        and math.abs(world.width - m.gamePixelWidth) < 1
        and math.abs(world.height - m.gamePixelHeight) < 1 or false
    if remember ~= false and Offhand.db then Offhand.db.lastGeometryCheck = snapshot end
    return snapshot
end

function Viewport:Apply()
    if Offhand._loggingOut then return end
    if InCombatLockdown() then
        Offhand:RunOrQueueCombat(function() Viewport:Apply() end)
        return
    end
    if not Offhand.db.enabled then self:Reset(); return end
    local m = self:GetMetrics()
    if not m.isSpanned then self:Reset(); return end
    WorldFrame:ClearAllPoints()
    self:SetPoint(WorldFrame, "BOTTOMLEFT", "BOTTOMLEFT", m.gameLeft, m.gameBottom)
    self:SetPoint(WorldFrame, "TOPRIGHT", "BOTTOMLEFT", m.gameRight, m.gameTop)
    if Offhand.HUD and Offhand.HUD.PositionWrathBuffAnchor then Offhand.HUD:PositionWrathBuffAnchor(true) end
    if Offhand.WrathActionBars then Offhand.WrathActionBars:Update(m) end
    if Offhand.isForever and Offhand.HUD and Offhand.HUD.SetForeverCombatTextSpan then
        Offhand.HUD:SetForeverCombatTextSpan(m.gameBottom > 0)
    end
    if Offhand.CenterGuide then Offhand.CenterGuide:Refresh(m) end
    if Offhand.CinematicPresentation then Offhand.CinematicPresentation:Apply(m) end
    if Offhand.HUD and Offhand.HUD.PositionRetailOverrideBar then Offhand.HUD:PositionRetailOverrideBar(m) end
    if Offhand.HUD and Offhand.HUD.PositionRetailNotifications then
        Offhand.HUD:PositionRetailNotifications(m)
        Offhand.HUD:PositionPremadeGroupDialogs(m)
    end
    Offhand:Debug("Viewport: %dx%d pixels at (%d, %d).", m.gamePixelWidth,
        m.gamePixelHeight, m.gamePixelLeft, m.gamePixelBottom)
end

function Viewport:Reset()
    if InCombatLockdown() then
        Offhand:RunOrQueueCombat(function() Viewport:Reset() end)
        return
    end
    WorldFrame:ClearAllPoints()
    WorldFrame:SetAllPoints(UIParent)
    -- Restore native viewport bounds without reflowing the outgoing UI.
    if Offhand._loggingOut then return end
    if Offhand.HUD and Offhand.HUD.PositionWrathBuffAnchor then Offhand.HUD:PositionWrathBuffAnchor(false) end
    if Offhand.WrathActionBars then Offhand.WrathActionBars:Update() end
    if Offhand.HUD and Offhand.HUD.SetForeverCombatTextSpan then Offhand.HUD:SetForeverCombatTextSpan(false) end
    if Offhand.CenterGuide then Offhand.CenterGuide:Refresh() end
    if Offhand.CinematicPresentation then Offhand.CinematicPresentation:Apply() end
    if Offhand.HUD and Offhand.HUD.PositionRetailOverrideBar then Offhand.HUD:PositionRetailOverrideBar() end
    if Offhand.HUD and Offhand.HUD.PositionRetailNotifications then
        Offhand.HUD:PositionRetailNotifications()
        Offhand.HUD:PositionPremadeGroupDialogs()
    end
end

function Viewport:ScheduleSettledCompanionRefresh(canvasOnly)
    if not Offhand.isForever or not Offhand.db or not Offhand.db.enabled
        or not C_Timer or not C_Timer.After then return end
    local generation = (self.companionRefreshGeneration or 0) + 1
    self.companionRefreshGeneration = generation
    local displayGeneration = Offhand._displayGeometryGeneration
    self.settledCompanionRefresh = nil

    local function Refresh()
        if self.companionRefreshGeneration ~= generation
            or Offhand._displayGeometryGeneration ~= displayGeneration
            or Offhand._displayGeometryTransitionActive or self.loggingOut or Offhand._loggingOut
            or not Offhand.db or not Offhand.db.enabled
            or (Offhand.IsBlizzardInputReserved and Offhand:IsBlizzardInputReserved()) then return end
        local metrics = self:GetMetrics()
        if not metrics.isSpanned or not metrics.companionTopology
            or metrics.companionVersionStatus == "MISMATCH" then return end
        if InCombatLockdown() then
            Offhand:RunOrQueueCombat(Refresh)
            return
        end

        if Offhand.Canvas and Offhand.Canvas.RepairWorkspaceBounds then
            Offhand.Canvas:RepairWorkspaceBounds(metrics)
        end
        if canvasOnly or metrics.gamePixelHeight >= metrics.physicalHeight then return end
        -- Repeat the viewport part of calibration after the display and
        -- world-entry updates settle. The native renderer may still be
        -- catching up even when the first WorldFrame rectangle already fits.
        self:Apply()
        self.settledCompanionRefresh = true
    end

    C_Timer.After(1.5, Refresh)
end

function Offhand:InitializeViewport()
    if not Viewport.namePlateEventFrame and CreateFrame then
        local eventFrame = CreateFrame("Frame")
        Viewport.namePlateEventFrame = eventFrame
        for _, event in ipairs({"NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
            "PLAYER_TARGET_CHANGED", "DISPLAY_SIZE_CHANGED", "CVAR_UPDATE"}) do
            pcall(eventFrame.RegisterEvent, eventFrame, event)
        end
        eventFrame:SetScript("OnEvent", function(_, event, value)
            if event == "NAME_PLATE_UNIT_REMOVED" then
                Viewport:RestoreNamePlateUnit(value)
                return
            end
            local cvar = type(value) == "string" and string.lower(value) or ""
            if event ~= "CVAR_UPDATE" or string.find(cvar, "nameplate", 1, true) then
                Viewport:ScheduleNamePlateVisualScale()
            end
        end)
    end
    Viewport:ScheduleNamePlateVisualScale()
end
function Offhand:UpdateViewport() Viewport:Apply() end
