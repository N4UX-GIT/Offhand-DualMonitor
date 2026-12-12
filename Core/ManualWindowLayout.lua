-- First-run monitor estimates are drafts until the player confirms the
-- visible split. WoW supplies display sizes but no desktop coordinates.
local _, Offhand = ...
local manual = Offhand.ManualCanvas
local staged

function manual:CanSeedWindowLayout()
    if not Offhand.HasDefaultManualCalibration or not Offhand:HasDefaultManualCalibration() then return false end
    local storage = type(OffhandDB) == "table" and OffhandDB or {}
    return not (type(storage.onboarding) == "table" and storage.onboarding.setupComplete)
        and not ((tonumber(storage.manualCanvasSchema) or 0) > 1)
        and self:GetGeometryPreference(true) ~= "EXACT" and not next(self:EnsureStorage(true))
        and Offhand.GetOnboardingSetupMethod and Offhand:GetOnboardingSetupMethod(true) == "MANUAL"
end

local function ValidPixels(value)
    return type(value) == "number" and value >= 1 and value <= 32768 and value == math.floor(value)
end

local function ValidDraft(draft)
    return type(draft) == "table" and ValidPixels(draft.mainWidth) and ValidPixels(draft.mainHeight)
        and ValidPixels(draft.offWidth) and ValidPixels(draft.offHeight)
        and (draft.side == "LEFT" or draft.side == "RIGHT" or draft.side == "TOP" or draft.side == "BOTTOM")
end

function manual:StageWindowLayout(state, side)
    staged = nil
    if type(OffhandCharDB) == "table" then OffhandCharDB.manualWindowLayoutDraft = nil end
    if not state or not state.guessWidth or not self:CanSeedWindowLayout() then return false end
    local vertical = state.arrangement == "STACKED"
    if vertical and side ~= "TOP" and side ~= "BOTTOM" then return false end
    if not vertical and side ~= "LEFT" and side ~= "RIGHT" then return false end
    for _, display in ipairs(state.displays) do
        if display.index == state.offIndex then
            local draft = {side = side, mainWidth = state.mainWidth, mainHeight = state.mainHeight,
                offWidth = display.width, offHeight = display.height}
            if not ValidDraft(draft) then return false end
            staged = draft
            return true
        end
    end
    return false
end

local function Fits(actual, estimate)
    return ValidPixels(actual) and math.abs(actual - estimate) <= estimate * 0.03
end

function manual:GetWindowLayoutSeed(width, height)
    if not self:CanSeedWindowLayout() then return end
    local draft = staged
    if not draft and type(OffhandCharDB) == "table" then
        draft = OffhandCharDB.manualWindowLayoutDraft
        if type(draft) ~= "table" or type(draft.checkpoint) ~= "string" or not draft.checkpoint:match("^V1|MANUAL|")
            or draft.checkpoint ~= Offhand:GetPlacementCheckpoint() then return end
    end
    if not ValidDraft(draft) then return end
    local vertical = draft.side == "TOP" or draft.side == "BOTTOM"
    local planWidth = vertical and math.max(draft.mainWidth, draft.offWidth) or draft.mainWidth + draft.offWidth
    local planHeight = vertical and draft.mainHeight + draft.offHeight or math.max(draft.mainHeight, draft.offHeight)
    if not Fits(width, planWidth) or not Fits(height, planHeight) then return end
    local portrait = draft.mainWidth < draft.mainHeight or draft.offWidth < draft.offHeight
    return {
        draft = draft,
        layoutPreset = vertical and "STACKED_VERTICAL" or (portrait and "PORTRAIT_LEFT_LANDSCAPE_RIGHT" or "LANDSCAPE_DUAL"),
        primaryPosition = draft.side,
        deckWidthRatio = vertical and draft.offHeight / planHeight or draft.offWidth / planWidth,
        aspectRatioMode = "FILL", gameHeightRatio = vertical and 1 or draft.mainHeight / planHeight,
        gameLeftPixels = vertical and math.floor(width * (1 - draft.mainWidth / planWidth) + 0.5) or 0,
        gameBottomPixels = 0,
        workspaceFraction = vertical and draft.offWidth / planWidth or draft.offHeight / planHeight,
        vertical = vertical,
    }
end

function manual:SaveWindowLayoutDraft(checkpoint)
    if type(OffhandCharDB) ~= "table" then return end
    local width, height = Offhand.Viewport:GetGameWindowSize()
    local draft = staged or OffhandCharDB.manualWindowLayoutDraft
    if type(checkpoint) == "string" and checkpoint:match("^V1|MANUAL|") and draft
        and self:GetWindowLayoutSeed(width, height) then
        draft.checkpoint = checkpoint
        OffhandCharDB.manualWindowLayoutDraft = draft
    else
        OffhandCharDB.manualWindowLayoutDraft = nil
    end
end

function manual:CommitWindowLayout(seed, width, height)
    local db = Offhand.db
    for _, key in ipairs({"layoutPreset", "primaryPosition", "deckWidthRatio", "aspectRatioMode",
        "gameHeightRatio", "gameLeftPixels", "gameBottomPixels"}) do
        db[key] = seed[key]
    end
    db.manualLayoutSize = string.format("%dx%d", width, height)
    db.manualEstimatedSplit = true
    self:StageWindowLayout(nil)
end

-- The calibration buttons select which physical screen is Mainhand. When
-- both screens were measured, keep the divider and each screen's usable
-- extent in place while exchanging their roles.
function manual:GetEstimatedWorkspace(canvasID)
    local db = Offhand.db
    local edges = db and db.manualEstimatedWorkspace
    if db and db.manualEstimatedSplit and type(edges) == "table" and edges.canvasID == canvasID
        and edges.primaryPosition == db.primaryPosition and edges.preset == db.layoutPreset
        and type(edges.start) == "number" and edges.start >= 0
        and type(edges.extent) == "number" and edges.extent > 0 and edges.start + edges.extent <= 1.0001 then
        return edges
    end
end

function manual:GetEstimatedWorkspacePixels(canvasID, length)
    local edges = self:GetEstimatedWorkspace(canvasID)
    if not edges then return end
    local start = math.min(length - 1, math.floor(length * edges.start + 0.5))
    local finish = math.min(length, math.floor(length * (edges.start + edges.extent) + 0.5))
    return start, math.max(1, finish - start)
end

function manual:SwapEstimatedScreens(metrics, newMainhand)
    local db = Offhand.db
    local stacked = db.layoutPreset == "STACKED_VERTICAL"
    if stacked and newMainhand ~= "TOP" and newMainhand ~= "BOTTOM" then return end
    if not stacked and newMainhand ~= "LEFT" and newMainhand ~= "RIGHT" then return end
    local pw, ph = metrics.physicalWidth, metrics.physicalHeight
    local previous = self:GetEstimatedWorkspace(metrics.manualCanvasID)
    -- Capture the current calibrated game rectangle before changing any role.
    -- Keep this override in the profile so switching screens does not rewrite
    -- other profiles' confirmed canvas or vertical measurements.
    db.manualEstimatedWorkspace = {
        canvasID = metrics.manualCanvasID, primaryPosition = newMainhand, preset = db.layoutPreset,
        start = stacked and metrics.gamePixelLeft / pw or metrics.gamePixelBottom / ph,
        extent = stacked and metrics.gamePixelWidth / pw or metrics.gamePixelHeight / ph,
        aspectMode = db.aspectRatioMode, customAspect = db.customAspectRatio,
    }
    if stacked then
        db.deckWidthRatio = metrics.gamePixelHeight / ph
        db.gameLeftPixels = metrics.workspacePixelLeft
    else
        db.deckWidthRatio = metrics.gamePixelWidth / pw
        db.gameBottomPixels = metrics.workspacePixelBottom
        db.gameHeightRatio = metrics.workspacePixelHeight / ph
        db.aspectRatioMode = previous and previous.aspectMode or "FILL"
        if previous and previous.customAspect then db.customAspectRatio = previous.customAspect end
    end
    db.primaryPosition = newMainhand
end
