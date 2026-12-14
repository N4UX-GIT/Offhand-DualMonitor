-- The 1.5.x book is a fixed, nonmovable frame. The vendor opens it directly
-- and clamps it to UIParent, which can include a void between real displays.
local _, Offhand = ...
local API = Offhand.API
local vendor = _G.AnglersJournal
if not (vendor and vendor.UI and type(vendor.UI.Open) == "function"
    and API and API.GetOptionsWindowHelpers and API.GetOptionsMetrics) then return end
local helpers = API.GetOptionsWindowHelpers()
if not helpers then return end

local name = "AnglersJournalFrame"
local state = {}
local hooked = false
local bridge = {contract = API.BRIDGE_CONTRACT, data = {
    windows = {inventory = {AnglersJournal = {name}}},
    frameRules = {preservePopup = {name}},
}}

local function StockPoint(point)
    return point and point[1] == "TOPLEFT" and point[2] == UIParent and point[3] == "TOPLEFT"
        and point[4] == 16 and point[5] == -104
end

local function Restore(frame, owned)
    if owned and not API.PlaceBridgeWindow("AnglersJournal", "restore", frame, state.original) then return end
    state.original, state.applied, state.frame = nil, nil, nil
end

local function Recover()
    if InCombatLockdown and InCombatLockdown() then return end
    local frame = _G[name]
    if not frame or not helpers.CanLayoutAddonOptions(frame) or frame:GetParent() ~= UIParent
        or frame:GetWidth() ~= 670 or frame:GetHeight() ~= 508 or frame:IsMovable() then return end
    local owned = state.frame == frame and state.applied and helpers.OwnsOptionsPoint(frame, state)
    if not owned then
        state.original, state.applied, state.frame = nil, nil, nil
        if not frame:IsShown() or not StockPoint(helpers.ReadWindowPoint(frame)) then return end
    end

    local metrics = API.GetOptionsMetrics()
    if not metrics then
        Restore(frame, owned)
        return
    end
    if not frame:IsShown() then return end
    local left, right, top, bottom, uiScale, frameScale = helpers.FrameBounds(frame)
    if not left then return end
    local width, height = right - left, top - bottom
    if width <= 0 or height <= 0 then return end
    -- Compare the vendor's original placement even after we have rescued
    -- it. A rearranged monitor can make the original corner usable again.
    local originalLeft, originalTop = left, top
    if owned then
        originalLeft = 16 * frameScale / uiScale
        originalTop = UIParent:GetHeight() - 104 * frameScale / uiScale
    end

    local main = {left = metrics.gameLeft, right = metrics.gameRight,
        bottom = metrics.gameBottom, top = metrics.gameTop}
    local screens = API.GetWorkspaceRects()
    table.insert(screens, 1, main)
    local destination, currentVisible
    for _, rect in ipairs(screens) do
        if helpers.Fits(originalLeft, originalLeft + width, originalTop, originalTop - height,
            rect.left, rect.right, rect.top, rect.bottom) then
            Restore(frame, owned)
            return
        end
        if owned and helpers.Fits(left, right, top, bottom, rect.left, rect.right, rect.top, rect.bottom) then
            currentVisible = true
        end
        if width <= rect.right - rect.left and height <= rect.top - rect.bottom
            and (not destination or (rect.isPrimary and destination ~= main)) then
            destination = rect
        end
    end
    if currentVisible then return end
    if not destination then
        Restore(frame, owned)
        return
    end

    -- Use normal popup padding when space permits, including an exact-size
    -- match with no padding. All bounds above use UIParent units.
    local marginX = math.min(4, (destination.right - destination.left - width) / 2)
    local marginY = math.min(4, (destination.top - destination.bottom - height) / 2)
    local x = math.max(destination.left + marginX, math.min(originalLeft, destination.right - width - marginX))
    local y = math.min(destination.top - marginY, math.max(originalTop, destination.bottom + height + marginY))
    local original = state.original or helpers.ReadWindowPoint(frame)
    if not API.PlaceBridgeWindow("AnglersJournal", "book", frame,
        {"TOPLEFT", UIParent, "BOTTOMLEFT", x * uiScale / frameScale, y * uiScale / frameScale}) then return end
    state.original = original
    state.applied, state.frame = helpers.ReadWindowPoint(frame), frame
end

function bridge:Refresh()
    if InCombatLockdown and InCombatLockdown() then return end
    if not hooked and hooksecurefunc then
        hooksecurefunc(vendor.UI, "Open", function() API.CallBridgeFeature("AnglersJournal", "recover", Recover) end)
        hooked = true
    end
    API.CallBridgeFeature("AnglersJournal", "recover", Recover)
end

if API.RegisterBridge("AnglersJournal", bridge) then
    local function Refresh(reason)
        API.RefreshBridge("AnglersJournal", reason)
        return true
    end
    API.RegisterGeometryCallback(bridge, function() return Refresh("geometry") end)
    API.RegisterWorkspaceGeometryCallback(bridge, function() return Refresh("geometry") end)
    -- Classic Era has no Forever panel ticker. Recheck an open or changed
    -- book after combat without installing any hooks on its frame.
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:SetScript("OnEvent", function() Refresh("combat") end)
    Refresh("load")
end
