-- LibWindow-1.1 bridge (built into Offhand).
-- LibWindow-1.1 (LibWindow-1.1.lua, embedded by RCLootCouncil, SilverDragon and
-- many others) keeps a window's spot in the addon's saved data as point, x, y
-- and scale. RestorePosition gives the window ONE anchor on the same point of
-- its parent (CENTER 0,0 while nothing is stored), and SavePosition measures the
-- window against its parent's full width and height and stores the nearest
-- edge. With Offhand, UIParent spans every monitor, so a window at its stored or
-- default spot is placed against the whole span, often across the seam.
--
-- This file finds the library through LibStub and gives every registered window
-- whose parent is UIParent a fitter spot equal to the anchor RestorePosition
-- gives it, re-read from the saved data on every sweep. Only a window lying
-- across an edge of the game rectangle is moved, to the same spot of the game
-- rectangle: one wholly on Mainhand needs nothing, and one wholly on another
-- monitor is taken as put there on purpose (a default that lands wholly on the
-- other monitor is therefore not corrected). Many addons call SavePosition on a
-- click or a hide, not only after a drag (RCLootCouncil UI/Widgets/Frame.lua,
-- SilverDragon targets/popup.lua): when such a save comes while this file holds
-- the window and it has not moved, the values saved before go back into the
-- addon's data and the window back on its fitted spot. A save through functions
-- an addon embedded before this file's hooks is seen on the next sweep as changed
-- data and handled the same way. A window the player dragged is left alone for
-- the session.
--
-- Left alone: windows parented elsewhere, legacy data (x and y but no point),
-- the world map, and windows another bridge keeps in place (preservePopup).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.IsForever) ~= "function" or not Shared.IsForever() then return end

local MAJOR = "LibWindow-1.1"
local KEYS = { "x", "y", "point", "scale" }
local SWEEP_LIMIT = 64               -- more windows than this: sweep on non-tick refreshes only

local fitter = Shared.NewAnchorFitter({})
local bridge = {}

local lib, minor                     -- the library once found, and its minor version
local known = setmetatable({}, { __mode = "k" })     -- frame -> { label, spot, snapshot, held, left, top, pending }
local dragged = setmetatable({}, { __mode = "k" })   -- windows the player dragged this session
local others = setmetatable({}, { __mode = "k" })    -- frame -> true when it is another owner's (see isOthers)
local unnamed, windows, repairs, repairing = 0, 0, 0, false

-- LibWindow's getStorageName: names[key], else names.prefix .. key, else key.
local function storageKey(data, key)
    local names = data.names
    if type(names) == "table" then
        if names[key] then return names[key] end
        if names.prefix then return names.prefix .. key end
    end
    return key
end

-- RegisterConfig can reuse a frame for a different profile or key prefix.
local function sameBinding(entry, data)
    if data.storage ~= entry.storage then return false end
    for _, key in ipairs(KEYS) do
        if storageKey(data, key) ~= entry.keys[key] then return false end
    end
    return true
end

local function forgetPlacement(frame, entry)
    fitter.moved[frame] = nil
    entry.held, entry.pending = false, nil
end

-- The anchor RestorePosition gives the frame from these saved values; nil for
-- legacy data (x and y but no point), which it anchors TOPLEFT -> BOTTOMLEFT.
local function restoreAnchor(frame, saved)
    local x, y, point, s = saved.x, saved.y, saved.point, saved.scale
    if not s then s = frame:GetScale() end
    if not x or not y then x, y, point = 0, 0, "CENTER" end
    if not point and y == 0 then point = "CENTER" end
    if type(point) ~= "string" or type(x) ~= "number" or type(y) ~= "number"
        or type(s) ~= "number" or s <= 0 then return nil end
    return point, x / s, y / s
end

-- True only while spanned for a window across an edge of the game rectangle
-- that is not also an edge of the screen: neither wholly inside nor wholly out.
local function straddles(frame)
    if dragged[frame] or not Shared.IsSpanned() then return false end
    local l, b, r, t = frame:GetLeft(), frame:GetBottom(), frame:GetRight(), frame:GetTop()
    if type(l) ~= "number" or type(b) ~= "number" or type(r) ~= "number" or type(t) ~= "number" then return false end
    local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    l, b, r, t = l * k, b * k, r * k, t * k
    local gl, gb, gr, gt, sw, sh = Shared.GameRect()
    if gl < 0.6 then gl = -math.huge end
    if gb < 0.6 then gb = -math.huge end
    if gr > sw - 0.6 then gr = math.huge end
    if gt > sh - 0.6 then gt = math.huge end
    local inside = l > gl - 0.6 and r < gr + 0.6 and b > gb - 0.6 and t < gt + 0.6
    local outside = r < gl + 0.6 or l > gr - 0.6 or t < gb + 0.6 or b > gt - 0.6
    return not inside and not outside
end

-- Whether the fitter holds the window, and where it is, for the next save.
local function record(frame, entry)
    entry.held = fitter:Holds(entry.label)
    entry.left, entry.top = frame:GetLeft(), frame:GetTop()
    entry.scale = frame:GetScale()
end

-- Windows this file never takes: the world map (Offhand core places it, also
-- when a map addon registers it with LibWindow) and any window a bridge told
-- Offhand to leave where it is (frame rule preservePopup, damage meter windows).
local function isOthers(frame)
    local skip = others[frame]
    if skip == nil then
        skip = frame == _G.WorldMapFrame
            or (type(API.MatchesFrameRule) == "function" and API.MatchesFrameRule("preservePopup", frame))
            or false
        others[frame] = skip
    end
    return skip
end

local function adopt(frame)
    if type(frame) == "table" and isOthers(frame) then return nil end
    local data = type(lib.windowData) == "table" and lib.windowData[frame]
    if type(data) ~= "table" or type(data.storage) ~= "table" or type(frame) ~= "table"
        or type(frame.GetParent) ~= "function" or frame:GetParent() ~= UIParent then return nil end
    local saved = {}
    for _, key in ipairs(KEYS) do saved[key] = data.storage[storageKey(data, key)] end
    local entry = known[frame]
    if entry and not sameBinding(entry, data) then
        forgetPlacement(frame, entry)
        dragged[frame] = nil
    end
    local point, x, y = restoreAnchor(frame, saved)
    if not point then
        if entry then
            forgetPlacement(frame, entry)
            entry.frame = nil
        end
        return nil
    end
    if entry then
        entry.frame = frame
        local spot = entry.spot
        spot[1], spot[2], spot[3], spot[4] = point, point, x, y
    else
        local name = type(frame.GetName) == "function" and frame:GetName()
        if type(name) ~= "string" then
            unnamed = unnamed + 1
            name = tostring(unnamed)
        end
        local label = "LibWindow " .. name
        while fitter.spots[label] do
            unnamed = unnamed + 1
            label = "LibWindow " .. name .. " " .. tostring(unnamed)
        end
        entry = { label = label, frame = frame }
        entry.spot = { point, point, x, y, get = function() return entry.frame end, when = straddles }
        known[frame] = entry
        fitter:Add(label, entry.spot)
    end
    entry.storage = data.storage
    entry.keys = entry.keys or {}
    for _, key in ipairs(KEYS) do entry.keys[key] = storageKey(data, key) end
    entry.snapshot = saved
    return entry
end

local function adoptAndFit(frame)
    local entry = adopt(frame)
    if not entry then return end
    fitter:Fit(entry.label)
    record(frame, entry)
end

-- Back on the restored, fitted spot after a repair; a protected window waits for combat to end.
local function settle(frame, entry)
    if frame.IsProtected and frame:IsProtected() and InCombatLockdown() then
        entry.pending = true
        return
    end
    entry.pending = nil
    pcall(lib.RestorePosition, frame)
    fitter:Fit(entry.label)
    record(frame, entry)
end

-- The values saved before go back (nil for keys that were empty), then the window.
local function repair(frame, entry, data)
    for _, key in ipairs(KEYS) do data.storage[storageKey(data, key)] = entry.snapshot[key] end
    repairs = repairs + 1
    settle(frame, entry)
end

local function unmoved(frame, entry)
    return Shared.Near(frame:GetLeft(), entry.left) and Shared.Near(frame:GetTop(), entry.top)
end

local function same(a, b)
    if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 0.001 end
    return a == b
end

-- SavePosition writes its final anchor into storage and sets that same
-- anchor on the frame. A profile edit in storage alone has no such signature.
local function matchesSavedAnchor(frame, data)
    if frame:GetNumPoints() ~= 1 then return false end
    local point, relative, relativePoint, x, y = frame:GetPoint(1)
    local scale = frame:GetScale()
    local storage = data.storage
    return relative == UIParent and point == relativePoint
        and point == storage[storageKey(data, "point")]
        and same(scale, storage[storageKey(data, "scale")])
        and same(x * scale, storage[storageKey(data, "x")])
        and same(y * scale, storage[storageKey(data, "y")])
end

local function afterSave(frame)
    local entry = type(frame) == "table" and known[frame]
    if not entry or type(entry.left) ~= "number" or type(entry.top) ~= "number" then return end
    local data = type(lib.windowData) == "table" and lib.windowData[frame]
    if type(data) ~= "table" or not sameBinding(entry, data) then return end
    if data.isDragging or not unmoved(frame, entry) then
        dragged[frame] = true        -- the player just put it there
        return
    end
    -- This is the SavePosition post-hook itself. Another library hook may
    -- already have restored the anchor before this one gets called.
    if entry.held and frame:GetScale() == entry.scale then repair(frame, entry, data) end
end

-- A save through a function the addon embedded before the hooks (RCLootCouncil saves
-- with f:SavePosition() on every mouse-up) shows only as changed data; it is checked
-- here before adopt() takes the data as the window's spot. After a hooked save the
-- data equals the snapshot again (repair) or the window is dragged: never counted twice.
local function checkUnhooked(frame)
    local entry = known[frame]
    if not entry or not entry.held or dragged[frame]
        or type(entry.left) ~= "number" or type(entry.top) ~= "number" then return end
    local data = lib.windowData[frame]
    if type(data) ~= "table" or not sameBinding(entry, data) or data.isDragging then return end
    local changed = false
    for _, key in ipairs(KEYS) do
        if not same(data.storage[storageKey(data, key)], entry.snapshot[key]) then changed = true end
    end
    if not changed then return end
    if frame:GetScale() ~= entry.scale or not matchesSavedAnchor(frame, data) then
        forgetPlacement(frame, entry)
    elseif unmoved(frame, entry) then
        repair(frame, entry, data)
    else
        dragged[frame] = true        -- adopt() then takes the player's new data as the spot
    end
end

local function sweep()
    local n = 0
    for frame in pairs(lib.windowData) do
        n = n + 1
        pcall(checkUnhooked, frame)
        pcall(adopt, frame)
    end
    windows = n
end

local HOOKS = {
    RegisterConfig = function(frame) pcall(adoptAndFit, frame) end,
    RestorePosition = function(frame) pcall(adoptAndFit, frame) end,
    SavePosition = function(frame)
        if repairing then return end
        repairing = true
        pcall(afterSave, frame)
        repairing = false
    end,
}

-- A newer copy of the library replaces its functions (and drops these hooks)
-- and raises its minor version, so the hook key carries the minor. Another
-- addon's own hook on the same function changes the value but not the minor,
-- and is not hooked over again.
local function hookLibrary()
    for name, hook in pairs(HOOKS) do
        Shared.HookOnce(lib, name, "LibWindow:" .. tostring(minor), hook)
    end
end

local function lookup(full)
    if lib and not full then return true end
    if type(LibStub) ~= "table" and type(LibStub) ~= "function" then return lib ~= nil end
    local ok, found, version = pcall(LibStub, MAJOR, true)
    if ok and type(found) == "table" then lib, minor = found, version end
    return lib ~= nil
end

function bridge:Refresh(reason)
    local full, first = reason ~= "tick", lib == nil
    if not lookup(full) then return end
    if full or first then pcall(hookLibrary) end
    if (full or windows <= SWEEP_LIMIT) and type(lib.windowData) == "table" then pcall(sweep) end
    for frame, entry in pairs(known) do
        if entry.pending then pcall(settle, frame, entry) end
    end
    fitter:Refresh()
    for frame, entry in pairs(known) do pcall(record, frame, entry) end
end

function bridge:GetDiagnostics()
    local version = type(minor) == "number" and minor == math.floor(minor) and string.format("%d", minor) or "-"
    return Shared.Describe("LibWindowAnchors", fitter) .. " LibWindowRepairs=" .. tostring(repairs)
        .. " LibWindowLib=" .. version
end

if Shared.Register("LibWindow", bridge, fitter) then bridge:Refresh("load") end
