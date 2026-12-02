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
-- the window and it has not moved, the position saved before (point, x, y) goes
-- back into the addon's data and the window back on its fitted spot. The stored
-- scale goes back only when the save changed it to the frame's current scale; a
-- stored scale the frame does not have yet is a pending edit and is never touched.
-- A save through functions an addon embedded before this file's hooks is seen on
-- the next sweep as changed data, and repaired only when the stored point, x and
-- y are what SavePosition would store for the window where it sits now. Any other
-- change (a scale edit, an options slider) is the addon's or the player's: taken
-- as the window's data, not undone. A window re-registered with another storage
-- table (a profile switch) starts over from that table's data: nothing read from
-- one table is ever written into another. A window the player dragged is left
-- alone for the session.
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
local POSITION = { "x", "y", "point" }
local SWEEP_LIMIT = 64               -- more windows than this: sweep on non-tick refreshes only
local SAVE_TOLERANCE = 0.05          -- stored offsets this close to SavePosition's own are its result

local fitter = Shared.NewAnchorFitter({})
local bridge = {}

local lib, minor                     -- the library once found, and its minor version
-- frame -> { label, spot, snapshot, storage, keys, held, left, top, pending }
local known = setmetatable({}, { __mode = "k" })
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

local function keysOf(data)
    local keys = {}
    for _, key in ipairs(KEYS) do keys[key] = storageKey(data, key) end
    return keys
end

-- Whether the window still keeps its data where the snapshot was read from: the
-- same table under the same key names (an addon may pass a new names table each time).
local function sameStorage(entry, data)
    if entry.storage ~= data.storage or type(entry.keys) ~= "table" then return false end
    for _, key in ipairs(KEYS) do
        if entry.keys[key] ~= storageKey(data, key) then return false end
    end
    return true
end

local function same(a, b)
    if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 0.001 end
    return a == b
end

-- The point, x and y SavePosition would store for the frame where it sits now,
-- with the library's own arithmetic (LibWindow-1.1 lib.SavePosition).
local function savedSpot(frame)
    local parent, s = frame:GetParent(), frame:GetScale()
    local left, top, right, bottom = frame:GetLeft(), frame:GetTop(), frame:GetRight(), frame:GetBottom()
    if type(s) ~= "number" or type(left) ~= "number" or type(top) ~= "number"
        or type(right) ~= "number" or type(bottom) ~= "number" then return nil end
    left, top, right, bottom = left * s, top * s, right * s, bottom * s
    local pwidth, pheight = parent:GetWidth(), parent:GetHeight()
    local x, y, point
    if left < (pwidth - right) and left < math.abs((left + right) / 2 - pwidth / 2) then
        x, point = left, "LEFT"
    elseif (pwidth - right) < math.abs((left + right) / 2 - pwidth / 2) then
        x, point = right - pwidth, "RIGHT"
    else
        x, point = (left + right) / 2 - pwidth / 2, ""
    end
    if bottom < (pheight - top) and bottom < math.abs((bottom + top) / 2 - pheight / 2) then
        y, point = bottom, "BOTTOM" .. point
    elseif (pheight - top) < math.abs((bottom + top) / 2 - pheight / 2) then
        y, point = top - pheight, "TOP" .. point
    else
        y = (bottom + top) / 2 - pheight / 2
    end
    if point == "" then point = "CENTER" end
    return point, x, y
end

-- True when the stored position is what SavePosition stores for the window as it sits.
local function incidental(frame, data)
    local point, x, y = savedSpot(frame)
    local storage = data.storage
    local sx, sy = storage[storageKey(data, "x")], storage[storageKey(data, "y")]
    return point ~= nil and storage[storageKey(data, "point")] == point
        and type(sx) == "number" and math.abs(sx - x) < SAVE_TOLERANCE
        and type(sy) == "number" and math.abs(sy - y) < SAVE_TOLERANCE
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
    local entry = known[frame]
    if entry and not sameStorage(entry, data) then
        -- A profile switch: the fit and the snapshot belong to the old table. The
        -- window is fitted again once it sits at the new data's spot.
        fitter.moved[frame] = nil
        entry.held, entry.snapshot = false, nil
        entry.storage, entry.keys = data.storage, keysOf(data)
    end
    local saved = {}
    for _, key in ipairs(KEYS) do saved[key] = data.storage[storageKey(data, key)] end
    local point, x, y = restoreAnchor(frame, saved)
    if not point then return nil end
    if entry then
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
        entry = { label = label, spot = { point, point, x, y, get = function() return frame end, when = straddles } }
        known[frame] = entry
        fitter:Add(label, entry.spot)
    end
    entry.snapshot, entry.storage, entry.keys = saved, data.storage, keysOf(data)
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

-- The position saved before goes back (nil for keys that were empty), then the window.
-- The scale goes back only when the save wrote the frame's current scale over another
-- value; a stored scale the frame does not have yet is a pending edit and stays.
local function repair(frame, entry, data)
    local storage, snapshot = data.storage, entry.snapshot
    for _, key in ipairs(POSITION) do storage[storageKey(data, key)] = snapshot[key] end
    local scaleKey = storageKey(data, "scale")
    local stored = storage[scaleKey]
    if same(stored, frame:GetScale()) and not same(stored, snapshot.scale) then storage[scaleKey] = snapshot.scale end
    repairs = repairs + 1
    settle(frame, entry)
end

local function unmoved(frame, entry)
    return Shared.Near(frame:GetLeft(), entry.left) and Shared.Near(frame:GetTop(), entry.top)
end

local function afterSave(frame)
    local entry = type(frame) == "table" and known[frame]
    if not entry or type(entry.left) ~= "number" or type(entry.top) ~= "number" then return end
    local data = type(lib.windowData) == "table" and lib.windowData[frame]
    if type(data) ~= "table" or type(data.storage) ~= "table" then return end
    if not sameStorage(entry, data) then return end   -- a profile switch: adopt() starts over
    if data.isDragging or not unmoved(frame, entry) then
        dragged[frame] = true        -- the player just put it there
        return
    end
    if entry.held and entry.snapshot then repair(frame, entry, data) end
end

-- A save through a function the addon embedded before the hooks (RCLootCouncil saves
-- with f:SavePosition() on every mouse-up) shows only as changed data; it is checked
-- here before adopt() takes the data as the window's spot. After a hooked save the
-- data equals the snapshot again (repair) or the window is dragged: never counted twice.
local function checkUnhooked(frame)
    local entry = known[frame]
    if not entry or not entry.held or not entry.snapshot or dragged[frame]
        or type(entry.left) ~= "number" or type(entry.top) ~= "number" then return end
    local data = lib.windowData[frame]
    if type(data) ~= "table" or type(data.storage) ~= "table" or data.isDragging
        or not sameStorage(entry, data) then return end
    local changed = false
    for _, key in ipairs(KEYS) do
        if not same(data.storage[storageKey(data, key)], entry.snapshot[key]) then changed = true end
    end
    if not changed then return end
    if not unmoved(frame, entry) then
        dragged[frame] = true        -- adopt() then takes the player's new data as the spot
    elseif incidental(frame, data) then
        repair(frame, entry, data)
    end                              -- else an edit of the data itself, which adopt() takes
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
