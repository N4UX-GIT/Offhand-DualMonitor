local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local ns = shared
if type(shared) == "table" and shared.API and shared.API.GetBridgeNamespace then
    ns = shared.API.GetBridgeNamespace("DaylightUI")
end
if type(ns) ~= "table" or not ns.active or not ns.layout then return end

local DUI = ns.DUI
local Movers, EditMode = DUI.Movers, DUI.EditMode
local area, AREA = ns.area, ns.AREA
local Refresh, Print, signature, gameRect, pointDelta = ns.Refresh, ns.Print, ns.signature, ns.gameRect, ns.pointDelta

local PREFIX = "DaylightUI"          -- every frame DaylightUI names starts so
local SETTLE = { 3, 2 }              -- seconds in the world before, then between, the layout checks

-- ---------------------------------------------------------------------
-- Movers: a default hung from the screen hangs from the area instead.
-- ---------------------------------------------------------------------

-- Defaults kept as centre offsets from the screen's centre: { x, y } for the
-- frame's centre, or (DaylightUI 2.6) { at = point, ax = x, ay = y } for that
-- point of the frame. Any other shape is handed back as it is.
if type(Movers.DEFAULTS) == "table" then
    local centreDefaults = Movers.DEFAULTS
    Movers.DEFAULTS = setmetatable({}, { __index = function(_, key)
        local d = centreDefaults[key]
        if type(d) ~= "table" then return d end
        local dx, dy = pointDelta("CENTER")
        if dx == 0 and dy == 0 then return d end
        if type(d.ax) == "number" and type(d.ay) == "number" then
            return { at = d.at, ax = d.ax + dx, ay = d.ay + dy }
        end
        if type(d[1]) == "number" and type(d[2]) == "number" then
            return { d[1] + dx, d[2] + dy }
        end
        return d
    end })
end

local placed = setmetatable({}, { __mode = "k" }) -- frames owned by DaylightUI movers

-- A default against the screen ({ point, nil or "UIParent", relPoint, x, y })
-- against the area instead; one against another frame is left as it is.
local function onArea(d)
    if type(d) ~= "table" then return d end
    local rel = d[2]
    if rel == nil or rel == "UIParent" or rel == UIParent then
        return { d[1], AREA, d[3], d[4], d[5] }
    end
    return d
end

-- Both the size-specific raid handles and the free raid pet group
-- derive their CENTER offsets from the live raid holder (DUI 3.0.2).
local followsRaid = {
    ["unitframes.raid20"] = true, ["unitframes.raid40"] = true, ["unitframes.raidPets"] = true,
}

local function areaDefault(default, key)
    -- 3.0's DefaultSpot and AreaX need the original UIParent-relative
    -- definition to compute size and play-area insets on a single screen.
    if type(Movers.DefaultSpot) == "function" and default ~= nil then
        -- UnitFrames/Units.lua writes pm.default[5] before Blizzard.Apply
        -- parks the replaced frames. Keep the table writable on both
        -- displays, and select only its relative frame at lookup time.
        if type(default) == "table" then
            if default[2] and default[2] ~= "UIParent" and default[2] ~= UIParent then return default end
            local d = {}
            for i, value in pairs(default) do if i ~= 2 then d[i] = value end end
            return setmetatable(d, {__index = function(_, index)
                if index == 2 then
                    local l, b, r, t, sw, sh = gameRect()
                    if l ~= 0 or b ~= 0 or r ~= sw or t ~= sh then return AREA end
                    return default[2]
                end
            end})
        end
        if type(default) ~= "function" then return default end
        return function()
            local d = default()
            local l, b, r, t, sw, sh = gameRect()
            if l == 0 and b == 0 and r == sw and t == sh then return d end
            -- Only the TOPLEFT fallback still needs translation.
            if followsRaid[key]
                and type(d) == "table" and d[1] == "CENTER" and d[3] == "CENTER" then return d end
            return onArea(d)
        end
    end
    if type(default) == "function" then
        return function() return onArea(default()) end
    end
    return onArea(default)
end

-- DaylightUI stores unit positions from the full screen's centre. A spot
-- saved on a single display can land on the workspace when the span opens.
-- Only adjust the live anchor, never the profile or the mover's drag state.
local function frameScale(frame)
    return frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
end

local function fits(x, y, w, h, l, b, r, t)
    return x - w / 2 >= l - .5 and x + w / 2 <= r + .5
        and y - h / 2 >= b - .5 and y + h / 2 <= t + .5
end

local function fitCentre(pos, half, low, high)
    if high - low < 2 * half then return (low + high) / 2 end
    return math.max(low + half, math.min(high - half, pos))
end

local function standardProfile()
    local db = DUI.DB
    if not db or type(db.ActiveName) ~= "function" or type(db.DEFAULT) ~= "string" then return end
    local name = db.ActiveName()
    local positions = DUI.Profiles and DUI.Profiles.PRESET_POSITIONS
    local healer = positions and type(positions.Healer) == "table"
    if name == db.DEFAULT or (healer and name == "Healer") then return name, name end
    local copies = ns.DB().profiles
    if name and type(copies) == "table" then
        for _, names in pairs(copies) do
            if type(names) == "table" then
                if names[db.DEFAULT] == name then return name, db.DEFAULT end
                if healer and names.Healer == name then return name, "Healer" end
            end
        end
    end
end
ns.standardProfile = standardProfile

local function isSpanned(l, b, r, t, sw, sh)
    return l > .5 or b > .5 or sw - r > .5 or sh - t > .5
end
ns.isSpanned = isSpanned

-- A reset DPS/Tank profile in 3.0.2 can still carry older, oversized
-- centre offsets. The client clamps them into the bottom corners on one
-- monitor. Reproduce that clamp on Mainhand only when BOTH axes overrun
-- the single-monitor bounds. Keep in-range placements and the saves intact.
local function fitCorner(frame, key)
    if frame.moving or frame.glide or (frame.IsForbidden and frame:IsForbidden())
        or frame:GetNumPoints() ~= 1 then return end
    local l, b, r, t, sw, sh = gameRect()
    if not isSpanned(l, b, r, t, sw, sh) then return end
    local at, rel, on, x, y = frame:GetPoint(1)
    if rel ~= UIParent or on ~= "CENTER" or not standardProfile() then return end
    local k = frameScale(frame)
    local corner
    if key == "chat" and at == "CENTER" and (x - frame:GetWidth() / 2) * k < -(r - l) / 2
        and (y - frame:GetHeight() / 2) * k < -(t - b) / 2 then
        corner = "BOTTOMLEFT"
    elseif key == "tooltip" and at == "BOTTOMRIGHT" and x * k > (r - l) / 2 and y * k < -(t - b) / 2 then
        corner = "BOTTOMRIGHT"
    end
    if corner then
        Offhand.API.PlaceBridgeWindow("DaylightUI", "mover." .. key, frame, { corner, area, corner, 0, 0 })
    end
end

-- Profiles.ReadyData stores Healer's six defaults as saved CENTER offsets,
-- bypassing Movers.DEFAULTS. Both halves have to move together, even when
-- one is already wholly on Mainhand. Match the provider's fitToScreen
-- sizing with Mainhand bounds, preserving the saved values and user edits.
local function healerSpot(key, x, y, width, height, sw, sh)
    local profiles = DUI.Profiles
    local spots = profiles and profiles.PRESET_POSITIONS and profiles.PRESET_POSITIONS.Healer
    local spot = spots and spots[key]
    if not spot or select(2, standardProfile()) ~= "Healer" then return end
    local ref = profiles.PRESET_SCREEN
    local over = profiles.PRESET_OVER and profiles.PRESET_OVER.Healer
    if not ref or not over then return end
    local function fitted(w, h)
        local px, py = spot[1], spot[2] + math.max(0, ref[2] - h) / 2
        if w < ref[1] - 1 then
            px = px * w / ref[1]
            for _, rowKey in ipairs(over.keys) do
                if rowKey == key then
                    py = py + math.max(0, spots[over.under][2] + over.rise - spots[over.keys[1]][2])
                    break
                end
            end
        end
        return px, py
    end
    local function matches(px, py)
        return math.abs(px - x) < .05 and math.abs(py - y) < .05
    end
    local tx, ty = fitted(width, height)
    if matches(spot[1], spot[2]) or matches(tx, ty) or matches(fitted(sw, sh)) then return tx, ty end
end

local function fitMover(frame, key, edge, allowWorkspace)
    if InCombatLockdown() or not frame or not frame.GetCenter or not frame.GetEffectiveScale
        or (frame.IsForbidden and frame:IsForbidden()) or frame.moving or frame.glide then return end
    local l, b, r, t, sw, sh = gameRect()
    if l == 0 and b == 0 and r == sw and t == sh then return end
    local point, rel, on, x, y = frame:GetPoint(1)
    if rel ~= UIParent or frame:GetNumPoints() ~= 1 then return end
    local cx, cy = frame:GetCenter()
    local k = frameScale(frame)
    if not cx or not cy or k <= 0 then return end
    cx, cy = cx * k, cy * k
    local w, h = frame:GetWidth() * k, frame:GetHeight() * k
    if w <= 0 or h <= 0 then return end
    if point == "CENTER" and on == "CENTER" then
        local px, py = healerSpot(key, x * k, y * k, r - l, t - b, sw, sh)
        if px then
            Offhand.API.UpdateBridgePoint("DaylightUI", "mover." .. key, frame,
                {point, area, on, px / k, py / k})
            return
        end
    end
    if fits(cx, cy, w, h, l, b, r, t) then return end
    if allowWorkspace and Offhand.API.GetWorkspaceRects then
        for _, ws in ipairs(Offhand.API.GetWorkspaceRects()) do
            if fits(cx, cy, w, h, ws.left, ws.bottom, ws.right, ws.top) then return end
        end
    end
    local dx, dy = pointDelta(edge)
    -- DEFAULTS already includes the monitor delta. On a smaller Mainhand
    -- the focus frame or buff bar may still need a clamp, never a second
    -- translation towards the opposite edge.
    local default = Movers.DEFAULTS and Movers.DEFAULTS[key]
    if point == "CENTER" and on == "CENTER" and type(default) == "table"
        and type(default[1]) == "number" and type(default[2]) == "number"
        and math.abs(x * k - default[1]) < .05 and math.abs(y * k - default[2]) < .05 then
        dx, dy = 0, 0
    elseif key == "buffs.buff" then
        return
    end
    -- The wider raid-size spot straddles the edge by a few units when
    -- it follows Raid 10. Its centre is already on Mainhand.
    if followsRaid[key]
        and cx >= l and cx <= r and cy >= b and cy <= t then dx, dy = 0, 0 end
    local tx = fitCentre(cx + dx, w / 2, l, r)
    local ty = fitCentre(cy + dy, h / 2, b, t)
    -- A hidden proxy can report a clamped centre even though the anchor
    -- is still at (0, 0). Use the target centre itself for these anchors.
    if point == "CENTER" and (on == "BOTTOMLEFT" or on == "CENTER") then
        x = (tx - (on == "CENTER" and sw / 2 or 0)) / k
        y = (ty - (on == "CENTER" and sh / 2 or 0)) / k
    else
        x, y = x + (tx - cx) / k, y + (ty - cy) / k
    end
    Offhand.API.UpdateBridgePoint("DaylightUI", "mover." .. key, frame,
        { point, UIParent, on, x, y })
end

-- Keep auto-opening leader tools facing into the same monitor as their
-- tab. Explicit left/right choices remain DaylightUI's.
local function installLeaderSide()
    local mod = DUI.GetModule and DUI:GetModule("UnitFrames")
    local leader = mod and mod.ns and mod.ns.Leader
    if not leader or type(leader.Side) ~= "function" then return end
    local side = leader.Side
    function leader.Side(tab)
        local direction, down = side(tab)
        if tab ~= leader.tab or not tab then return direction, down end
        local l, b, r, t, sw, sh = gameRect()
        if l == 0 and b == 0 and r == sw and t == sh then return direction, down end
        local x, y = tab:GetCenter()
        if not x or not y then return direction, down end
        local k = frameScale(tab)
        local pick = leader.db and leader.db.leader and leader.db.leader.opens
        if pick ~= "left" and pick ~= "right" then
            direction = x * k <= (l + r) / 2 and "right" or "left"
        end
        return direction, y * k >= (b + t) / 2
    end
end

local bagWindows = { ["bags.bag"] = true, ["bags.bank"] = true, ["bags.viewer"] = true }
local proxyEdges = { ["game.MirrorTimerContainer"] = "TOP", ["game.TicketStatusFrame"] = "BOTTOMLEFT" }

-- DaylightUI 3.0.2 Movers.Apply reads a saved centre offset before
-- consulting the mover default. A saved copy of the stock point can
-- therefore leave the flare or combat text streams at the span centre.
-- Use the same anchor as a fresh profile only for matching offsets.
local function fitOverlay(frame, key, d)
    if type(d) ~= "table" or d[1] ~= "CENTER" or d[3] ~= "CENTER" or d[2] ~= AREA
        or type(d[4]) ~= "number" or type(d[5]) ~= "number" or frame.moving or frame.glide
        or frame:GetNumPoints() ~= 1 then return end
    local at, rel, on, x, y = frame:GetPoint(1)
    if at ~= "CENTER" or rel ~= UIParent or on ~= "CENTER" then return end
    local k = frameScale(frame)
    if k > 0 and math.abs(x * k - d[4]) < .05 and math.abs(y * k - d[5]) < .05 then
        Offhand.API.UpdateBridgePoint("DaylightUI", "mover." .. key, frame, {at, area, on, x, y})
    end
end

if type(DUI.On) == "function" and type(Movers.Get) == "function" then
    DUI.On("MoverApplied", function(key)
        if InCombatLockdown() or type(key) ~= "string" then return end
        local corner = key == "chat" or key == "tooltip"
        local overlay = key == "procs.anchor" or key:find("^combattext%.")
            or key == "buffs.reminders" or key == "qol.bgcount" or key == "welcome"
        if not corner and not overlay and key ~= "buffs.buff" and not key:find("^unitframes%.") then return end
        local e = Movers.Get(key)
        if e and not e.proxy and not e.suspended and e.frame and e.frame.GetPoint
            and not (e.frame.IsForbidden and e.frame:IsForbidden())
            and select(3, e.frame:GetPoint(1)) == "CENTER" then
            if overlay then
                Offhand.API.CallBridgeFeature("DaylightUI", "overlay", fitOverlay, e.frame, key, e.default)
            elseif corner then
                Offhand.API.CallBridgeFeature("DaylightUI", "corner", fitCorner, e.frame, key)
            else
                Offhand.API.CallBridgeFeature("DaylightUI", "unitMover", fitMover, e.frame, key, "CENTER")
            end
        end
    end)
end

-- Window.Place stores absolute UIParent coordinates. A saved TOPLEFT
-- made on one display has the same numbers as a parked workspace window.
-- Only a position actually saved while spanned identifies the latter.
local watchedBags = setmetatable({}, { __mode = "k" })
local function recordBagSpot(frame, value)
    local name = standardProfile()
    if not name then return end
    local l, b, r, t, sw, sh = gameRect()
    local db = ns.DB()
    local pins = db.windowPins or {}
    local spots = pins[name] or {}
    if isSpanned(l, b, r, t, sw, sh) and type(value) == "table"
        and type(value[1]) == "number" and type(value[2]) == "number" then
        spots[frame.kind] = {value[1], value[2], at = value.at, sig = signature()}
    elseif spots[frame.kind] then
        spots[frame.kind] = nil
    else
        return
    end
    pins[name] = spots
    db.windowPins = pins
    ns.FlushDB()
end

local function placeBag(frame, key, handle)
    local target = handle or frame
    if InCombatLockdown() or not target or target.moving or target.glide
        or (target.IsForbidden and target:IsForbidden()) then return end
    local l, b, r, t, sw, sh = gameRect()
    local name = standardProfile()
    if frame and (key == "bags.bank" or key == "bags.bag") and type(frame.Setting) == "function"
        and name and isSpanned(l, b, r, t, sw, sh) and not frame.moving and not frame.glide then
        local pos = frame.Setting("position")
        local at, rel, on = frame:GetPoint(1)
        local k = frameScale(frame)
        if pos == nil and frame.defaultPoint and rel == UIParent and at == frame.defaultPoint[1]
            and on == frame.defaultPoint[2] then
            local d = frame.defaultPoint
            Offhand.API.UpdateBridgePoint("DaylightUI", "mover." .. key, frame,
                {at, area, on, d[3], d[4]})
        elseif type(pos) == "table" and (pos.at or "TOPLEFT") == "TOPLEFT"
            and type(pos[1]) == "number" and type(pos[2]) == "number"
            and at == "TOPLEFT" and rel == UIParent and on == "BOTTOMLEFT" then
            local db = ns.DB()
            local pins = db.windowPins and db.windowPins[name]
            local pin = pins and pins[frame.kind]
            if pin and pin[1] == pos[1] and pin[2] == pos[2] and pin.at == pos.at
                and (not pin.sig or pin.sig == signature()) then return end
            local w, h = frame:GetWidth() * k, frame:GetHeight() * k
            local x = fitCentre(l + pos[1] + w / 2, w / 2, l, r)
            local y = fitCentre(b + pos[2] - h / 2, h / 2, b, t)
            Offhand.API.UpdateBridgePoint("DaylightUI", "mover." .. key, frame,
                {at, UIParent, on, (x - w / 2) / k, (y + h / 2) / k})
        end
        if handle and select(3, handle:GetPoint(1)) == "BOTTOMLEFT" then
            local x, y = frame:GetCenter()
            if x and y then
                local ratio = k / frameScale(handle)
                Offhand.API.UpdateBridgePoint("DaylightUI", "proxy." .. key, handle,
                    {"CENTER", UIParent, "BOTTOMLEFT", x * ratio, y * ratio})
            end
        end
        return
    end
    if key ~= "bags.bag" then fitMover(target, key, "CENTER", true) end
end

local hookedWindow
local function installBagWindows(frame)
    if frame and type(frame.Set) == "function" and not watchedBags[frame]
        and (frame.kind == "bank" or frame.kind == "bag") then
        hooksecurefunc(frame, "Set", function(key, value)
            if key == "position" then Offhand.API.CallBridgeFeature("DaylightUI", "bagSpot", recordBagSpot, frame, value) end
        end)
        watchedBags[frame] = true
    end
    local mod = DUI.GetModule and DUI:GetModule("Bags")
    local window = mod and mod.ns and mod.ns.Window
    if window and window ~= hookedWindow and type(window.Place) == "function" then
        hooksecurefunc(window, "Place", function(frame)
            if frame and bagWindows["bags." .. tostring(frame.kind)] then
                Offhand.API.CallBridgeFeature("DaylightUI", "bagWindow", placeBag, frame, "bags." .. frame.kind)
            end
        end)
        hookedWindow = window
    end
end

-- The optional modules may load later than the main DaylightUI addon.
local function registerModuleHooks(key, frame)
    if key == "unitframes.leader" then
        Offhand.API.CallBridgeFeature("DaylightUI", "leaderSide", installLeaderSide)
    elseif bagWindows[key] and type(hooksecurefunc) == "function" then
        Offhand.API.CallBridgeFeature("DaylightUI", "bagWindows", installBagWindows, frame)
    end
end

-- Forever 71619 can report a visible timer with no rectangle and parks
-- the hidden Talking Head at TOPLEFT. DaylightUI 3.4 uses those frames as
-- proxies. Project only the untouched handle, never a live or saved spot.
local function fitGameHandle(e, handle)
    local game = DUI.GameMovers
    local frame = e.frame
    if not standardProfile() or not game or type(game.Spot) ~= "function"
        or game.Spot(e.key:sub(6)) or not frame or not frame.IsVisible
        or (frame.IsForbidden and frame:IsForbidden()) or not handle or not handle.GetPoint
        or handle.moving or handle.glide or InCombatLockdown() then return end
    local l, b, r, t, sw, sh = gameRect()
    if not isSpanned(l,b,r,t,sw,sh) then return end
    local p, rel, on, x, y = handle:GetPoint(1)
    if p ~= "CENTER" or rel ~= UIParent or on ~= "CENTER" or handle:GetNumPoints() ~= 1 then return end
    local k = frameScale(handle)
    if k <= 0 then return end
    local w, h = handle:GetWidth() * k, handle:GetHeight() * k
    if e.key == "game.MirrorTimerContainer" then
        if frame:IsVisible() and (not frame.GetRect or frame:GetRect()) then return end
        if math.abs(x*k) < .1 and math.abs(y*k - (sh/2 - 100 - h/2)) < .1 then
            fitMover(handle, e.key, "TOP")
        end
    elseif not frame:IsVisible() and frame.GetPoint and frame:GetNumPoints() == 1 then
        local at, parent, edge, ox, oy = frame:GetPoint(1)
        if at == "TOPLEFT" and parent == UIParent and edge == at and ox == 0 and oy == 0
            and math.abs(x*k + (sw-w)/2) < .1 and math.abs(y*k - (sh-h)/2) < .1 then
            -- Use GameMovers' unplaced fallback, 96 units above the bottom.
            Offhand.API.UpdateBridgePoint("DaylightUI", "mover." .. e.key, handle,
                {"CENTER", UIParent, "CENTER", ((l+r-sw)/2)/k, (b+96+h/2-sh/2)/k})
        end
    end
end

-- For the game's hidden timer and ticket frames only the handle belongs to DUI.
if type(hooksecurefunc) == "function" and type(Movers.PlaceHandle) == "function" then
    hooksecurefunc(Movers, "PlaceHandle", function(e, handle)
        if not e or not e.proxy or not Movers.unlocked then return end
        if (e.key == "game.TalkingHeadFrame" or e.key == "game.MirrorTimerContainer")
            and Offhand.API.IsForeverClient() and e.home then
            Offhand.API.CallBridgeFeature("DaylightUI", "proxy", fitGameHandle, e, handle)
            return
        end
        local bag, edge = bagWindows[e.key], proxyEdges[e.key]
        -- The login toast hangs left of chat. The 260-unit loot handle
        -- extends 20 units beyond its native 220-unit frame. Clamp only
        -- the unsaved unlock handles at the same edge as on one screen.
        if (e.key == "game.ChatAlertFrame" or e.key == "game.LootFrame") and standardProfile() then
            local l, b, r, t, sw, sh = gameRect()
            if isSpanned(l, b, r, t, sw, sh) and type(DUI.GameMovers) == "table"
                and type(DUI.GameMovers.Spot) == "function" and not DUI.GameMovers.Spot(e.key:sub(6)) then
                -- The underlying frame has moved already. Clamp the wider
                -- handle to that edge without translating either axis twice.
                Offhand.API.CallBridgeFeature("DaylightUI", "proxy", fitMover, handle, e.key)
            end
            return
        end
        if not bag and not edge then return end
        if not bag and e.frame and e.frame.IsVisible and e.frame:IsVisible() then return end
        if bag then
            Offhand.API.CallBridgeFeature("DaylightUI", "bagProxy", placeBag, e.frame, e.key, handle)
        else
            Offhand.API.CallBridgeFeature("DaylightUI", "proxy", fitMover, handle, e.key, edge)
        end
    end)
end

-- ActionBars can register its holders while its files load, before the
-- bridge. DaylightUI saves custom positions in UIParent coordinates and
-- reapplies them when a drag or numeric edit ends. Mark every already-
-- registered mover frame owned by DaylightUI so Sweep/redirect never shifts
-- it, and map non-proxy defaults onto the game area.
if type(Movers.Keys) == "function" and type(Movers.Get) == "function" then
    for _, key in ipairs(Movers.Keys()) do
        local entry = Movers.Get(key)
        if type(entry) == "table" and type(entry.frame) == "table" then
            registerModuleHooks(key, entry.frame)
            placed[entry.frame] = true
            if not entry.proxy then
                entry.default = areaDefault(entry.default, key)
            end
        end
    end
end

if type(Movers.Register) == "function" then
    local register = Movers.Register
    function Movers.Register(frame, key, label, default, opts)
        Refresh()
        registerModuleHooks(key, frame)
        if type(frame) == "table" then
            placed[frame] = true
        end
        if type(opts) == "table" and opts.proxy then
            -- An action bar's default spot, for its handle: worked out from the
            -- screen's bottom edge.
            local home = opts.home
            if home and type(key) == "string" and string.sub(key, 1, 11) == "actionbars." then
                opts.home = function()
                    local x, y = home()
                    if not x then return nil end
                    local dx, dy = pointDelta("BOTTOM")
                    return x + dx, y + dy
                end
            end
        end
        return register(frame, key, label, areaDefault(default, key), opts)
    end
end

-- ---------------------------------------------------------------------
-- DaylightUI's other frames (its windows and pop-ups): one set against a
-- point of the screen ("CENTER" to "CENTER") goes against the area's. A
-- place given in plain screen offsets isn't touched. The top banners (zone
-- title, level-up, reputation) hang "CENTER" from the screen's "TOP" every
-- animation frame, so they go against the area's whatever the points.
-- ---------------------------------------------------------------------

-- The banners' names, and the frames found by them (keyed by frame).
local BANNERS = { DaylightUIZoneTitle = true, DaylightUILevelUp = true, DaylightUIRepBanner = true }
local banners = {}
-- Frames that persist their own position as UIParent-center offsets and replay
-- SetPoint("CENTER", UIParent, "CENTER", ...). Redirecting them onto the game
-- area adds the monitor center delta on every save/layout pass, making them climb.
local SCREEN_SAVED = { DaylightUIChatDrawer = true }

local redirecting = false

local function redirect(self)
    if redirecting or placed[self] then return end
    if InCombatLockdown() and self:IsProtected() then return end
    redirecting = true
    Offhand.API.CallBridgeFeature("DaylightUI", "redirect", function()
        for i = 1, self:GetNumPoints() do
            local point, rel, relPoint, x, y = self:GetPoint(i)
            if rel == UIParent and (point == relPoint or banners[self]) then
                self:SetPoint(point, area, relPoint, x, y)
            end
        end
    end)
    redirecting = false
end

local watched = {}

local function watch(frame)
    if type(frame) ~= "table" or not frame.SetPoint or placed[frame] or watched[frame] or frame == area then return end
    watched[frame] = true
    hooksecurefunc(frame, "SetPoint", redirect)
end

-- Full-screen overlays that cover UIParent with SetAllPoints (which the
-- SetPoint redirect never sees) so their TOP/BOTTOM/CENTER children belong on
-- the game rectangle instead of spanning into Offhand or L/T-shaped voids.
local COVERS = { DaylightUIAfkScreen = true, DaylightUICdmEditor = true }
local covering = false
local covered = {}

local function applyCover(frame)
    if covering or type(frame) ~= "table" or not frame.SetAllPoints then return end
    if InCombatLockdown() and frame.IsProtected and frame:IsProtected() then return end
    local _, rel = frame.GetPoint and frame:GetPoint(1)
    if rel == area then return end
    covering = true
    pcall(function()
        frame:ClearAllPoints()
        frame:SetAllPoints(area)
    end)
    covering = false
end

local function cover(frame)
    if type(frame) ~= "table" or not frame.SetAllPoints then return end
    if not covered[frame] then
        covered[frame] = true
        if type(hooksecurefunc) == "function" then
            hooksecurefunc(frame, "SetAllPoints", function(self, target)
                if covering or target == area then return end
                if InCombatLockdown() and self.IsProtected and self:IsProtected() then return end
                covering = true
                pcall(function()
                    self:ClearAllPoints()
                    self:SetAllPoints(area)
                end)
                covering = false
            end)
        end
    end
end

function ns.CoverFrame(frame)
    cover(frame)
    applyCover(frame)
end

-- A DaylightUI frame by its name: watched from now on (and full-screen overlays
-- covered onto the game area).
local function adopt(name, frame)
    if SCREEN_SAVED[name] and type(frame) == "table" then
        placed[frame] = true
        return
    end
    if BANNERS[name] and type(frame) == "table" then banners[frame] = true end
    watch(frame)
    if COVERS[name] and type(frame) == "table" and frame.SetAllPoints then cover(frame) end
    -- The Last Light scene sets its OnUpdate after CreateFrame returns, which
    -- would drop a hook made now: Scenes.lua fits it on the next frame.
    if name == "DaylightUILastLight" and C_Timer and C_Timer.After then
        C_Timer.After(0, function() if ns.LightRefresh then ns.LightRefresh() end end)
    end
end

if type(hooksecurefunc) == "function" then
    hooksecurefunc("CreateFrame", function(_, name)
        if type(name) == "string" and string.sub(name, 1, #PREFIX) == PREFIX then
            adopt(name, _G[name])
        end
    end)
end

-- Offhand loads after DaylightUI's modules, so frames they make as their files
-- load were made before the hook above. One pass over the frames finds them,
-- and a place one was given already goes onto the area. A protected frame
-- can't be moved in combat: ns.sweepPending asks for the pass again once
-- combat ends.
function ns.Sweep()
    if type(EnumerateFrames) ~= "function" then return end
    local skipped = false
    local combat = InCombatLockdown()
    local frame = EnumerateFrames()
    while frame do
        local current = frame
        pcall(function()
            if current.IsForbidden and current:IsForbidden() then return end
            local name = current.GetName and current:GetName()
            if type(issecretvalue) == "function" and issecretvalue(name) then return end
            if type(name) ~= "string" or string.sub(name, 1, #PREFIX) ~= PREFIX then return end
            adopt(name, current)
            if combat and current:IsProtected() then skipped = true end
            if COVERS[name] then
                if current.GetNumPoints and current:GetNumPoints() > 0 then applyCover(current) end
            else
                redirect(current)
            end
        end)
        frame = EnumerateFrames(frame)
    end
    ns.sweepPending = skipped or nil
end

-- The "Welcome back" text at login: an unnamed frame, made on the first
-- call and moved "CENTER" to "CENTER" by a tween.
local Fade = DUI.Fade
if type(Fade) == "table" and type(Fade.Welcome) == "function" then
    local welcome = Fade.Welcome
    Fade.Welcome = function(...)
        welcome(...)
        local f = Fade.welcome
        if type(f) == "table" and f.SetPoint then
            pcall(watch, f)
            pcall(redirect, f)
        end
    end
end

-- Unlock mode's Lock bar: DaylightUI 2.2.3+ wraps the buttons in lockButton.bar
-- (a draggable pill) and adds lockButton.tab (the folded Show tab). Keep the
-- Lock button attached inside b.bar, place b.bar on the game area when using
-- its default spot (or if a saved spot lands inside an L/T-shaped dead void),
-- preserve user-dragged spots on visible monitors, and keep b.tab on the area.
-- Falls back to moving b directly on older DaylightUI (2.2.1) without b.bar.
local function savedUnlockBarSpot()
    local db = DUI.DB
    if type(db) ~= "table" or type(db.Root) ~= "function" then return end
    local ok, root = pcall(db.Root)
    local spot = ok and type(root) == "table" and root.unlockBarSpot
    if type(spot) == "table" and type(spot[1]) == "number" and type(spot[2]) == "number" then return spot end
end

local function isPointVisible(x, y)
    local fn = Offhand and Offhand.API and Offhand.API.IsPointVisible
    if type(fn) == "function" then
        local ok, visible = pcall(fn, x, y)
        if ok then return visible == true end
    end
    local l, b, r, t = gameRect()
    return x >= l and x <= r and y >= b and y <= t
end

local unlockBarHooked = {}
local unlockBarRedirecting = false

-- The unlock toolbar stores a TOP offset from the *whole* client. A
-- position saved on one screen is still visible on the span, but appears
-- half a monitor too far left. Remember the area where that offset was
-- first observed. A later drag on either monitor takes precedence.
local function singleUnlockSpot(spot)
    local db = ns.DB()
    local last = db.unlockSpot
    if not spot then db.unlockSpot = nil; return false end
    if type(last) ~= "table" or last.x ~= spot[1] or last.y ~= spot[2] then
        local l, b, r, t, sw, sh = gameRect()
        last = {x = spot[1], y = spot[2], single = l == 0 and b == 0 and r == sw and t == sh}
        db.unlockSpot = last
    end
    return last.single == true
end

-- The two checkbox panels hang below the saved lock bar. Fit the whole
-- stack on its monitor, including in a restored window. Recalculate from
-- the original spot when the panels close, without saving the adjustment.
local function fitUnlockStack(bar, spot)
    local boxes = DUI.TestBox
    if not Movers.unlocked or Movers.barHidden or bar.dragging or bar.slideY
        or not boxes or not bar.GetEffectiveScale then return end
    local l, b, r, t, sw, sh = gameRect()
    local k = frameScale(bar)
    local x, y = sw / 2 + spot[1] * k, sh + spot[2] * k
    if singleUnlockSpot(spot) and isSpanned(l, b, r, t, sw, sh) then
        x, y = (l + r) / 2 + spot[1] * k, t + spot[2] * k
    elseif not fits(x, y, 0, 0, l, b, r, t) and Offhand.API.GetWorkspaceRects then
        for _, ws in ipairs(Offhand.API.GetWorkspaceRects()) do
            if fits(x, y, 0, 0, ws.left, ws.bottom, ws.right, ws.top) then
                l, b, r, t = ws.left, ws.bottom, ws.right, ws.top
                break
            end
        end
    end
    local w, h = bar:GetWidth() * k, bar:GetHeight() * k
    local function include(frame)
        local s = frameScale(frame)
        w = math.max(w, frame:GetWidth() * s)
        h = h + (frame:GetHeight() + 6) * s
    end
    local lock = Movers.LockButton()
    local setup = lock and lock.setup and lock.setup.bar
    if setup and setup:IsShown() then include(setup) end
    local filters = boxes.Unlock and boxes.Unlock.frame
    local test = boxes.frame
    local testing = test and DUI.testMode and not boxes.closed and not DUI.testSolo
    if filters and (testing or filters:IsShown() or (boxes.Unlock.Wanted and boxes.Unlock.Wanted())) then
        include(filters)
        if testing then include(test) end
    end
    x = fitCentre(x, w / 2, l, r)
    y = math.min(t, math.max(b + h, y))
    return (x - sw / 2) / k, (y - sh) / k
end

local function redirectUnlockBar(bar)
    if unlockBarRedirecting or InCombatLockdown() then return end
    local point, rel, relPoint, x, y = bar:GetPoint(1)
    if point ~= "TOP" or rel ~= UIParent or relPoint ~= "TOP" then return end
    local spot = savedUnlockBarSpot()
    local target = area
    if spot then
        local _, _, _, _, sw, sh = gameRect()
        if isPointVisible(sw / 2 + (x or 0), sh + (y or 0))
            or (DUI.TestBox and singleUnlockSpot(spot) and isSpanned(gameRect())) then
            local ok, tx, ty = Offhand.API.CallBridgeFeature("DaylightUI", "unlockStack", fitUnlockStack, bar, spot)
            if not ok or not tx or (math.abs(x - tx) < .5 and math.abs(y - ty) < .5) then return end
            target, x, y = UIParent, tx, ty
        else
            x, y = 0, -16
        end
    end
    unlockBarRedirecting = true
    Offhand.API.PlaceBridgeWindow("DaylightUI", "unlock", bar, {"TOP", target, "TOP", x or 0, y or -16})
    unlockBarRedirecting = false
end

if type(DUI.On) == "function" and type(Movers.LockButton) == "function" then
    if DUI.TestBox and type(DUI.TestBox.Place) == "function" and type(hooksecurefunc) == "function" then
        local function refit()
            if not Movers.unlocked or InCombatLockdown() then return end
            local lock = Movers.LockButton()
            if lock and lock.bar then redirectUnlockBar(lock.bar) end
        end
        hooksecurefunc(DUI.TestBox, "Place", refit)
        DUI.On("TestModeChanged", refit)
    end
    DUI.On("UnlockChanged", function(unlocked)
        if not unlocked or InCombatLockdown() then return end
        local b = Movers.LockButton()
        if not b then return end
        if type(b.bar) == "table" and b.bar.SetPoint then
            if not unlockBarHooked[b.bar] and type(hooksecurefunc) == "function" then
                unlockBarHooked[b.bar] = true
                hooksecurefunc(b.bar, "SetPoint", redirectUnlockBar)
            end
            redirectUnlockBar(b.bar)
            if type(b.tab) == "table" and b.tab.SetPoint then
                watch(b.tab)
                redirect(b.tab)
            end
            return
        end
        local _, _, _, x, y = b:GetPoint(1)
        Offhand.API.PlaceBridgeWindow("DaylightUI", "lockButton", b, {"TOP", area, "TOP", x or 0, y or -16})
    end)
end

-- ---------------------------------------------------------------------
-- The Edit Mode layout.
-- ---------------------------------------------------------------------

-- GameMovers.FillEdit writes a dragged top-anchored handle in UIParent
-- coordinates, including half its scaled minimum height. Identify that
-- exact write so stock anchors of the same Edit Mode system still move.
local function savedTopBounds(entry, point, relPoint, x, y)
    local gm = DUI.GameMovers
    local systems = Enum and Enum.EditModeSystem
    if point ~= "TOP" or relPoint ~= "TOP" or type(entry) ~= "table" or not systems
        or type(gm) ~= "table" or type(gm.EDIT_FRAMES) ~= "table"
        or type(gm.Spot) ~= "function" or type(gm.Key) ~= "function"
        or type(Movers.Scale) ~= "function" or type(Movers.SizeOf) ~= "function" then return end
    for _, spec in ipairs(gm.EDIT_FRAMES) do
        if spec.top and entry.system ~= nil and entry.system == systems[spec.system] and entry.systemIndex == nil then
            local savedX, savedY = gm.Spot(spec.name)
            if savedX ~= x or type(savedY) ~= "number" then return end
            local key = gm.Key(spec.name)
            local screenHeight = UIParent:GetHeight()
            local scale = Movers.Scale(key)
            if type(scale) ~= "number" or scale <= 0 then return end
            local savedTop = savedY - screenHeight / 2 + (spec.minH or 0) * scale / 2
            if math.abs(savedTop - y) > 0.001 then return end
            local ok, width, height = pcall(Movers.SizeOf, key)
            if ok and type(width) == "number" and type(height) == "number" then
                return {left = UIParent:GetWidth() / 2 + x - width / 2,
                    bottom = screenHeight + y - height, width = width, height = height}
            end
        end
    end
end

-- A part's default spot (the action bars': given against a screen edge,
-- with no frame named). A spot dragged to in unlock mode comes as a centre
-- offset, and the quest tracker's names UIParent: both are plain screen
-- terms already.
if type(EditMode.Anchor) == "function" then
    local anchor = EditMode.Anchor
    function EditMode.Anchor(entry, point, relPoint, x, y, relativeTo)
        if relativeTo == nil and type(x) == "number" and type(y) == "number" and type(relPoint) == "string"
            and not (point == "CENTER" and relPoint == "CENTER") then
            local dx, dy = pointDelta(relPoint, savedTopBounds(entry, point, relPoint, x, y))
            x, y = x + dx, y + dy
        end
        return anchor(entry, point, relPoint, x, y, relativeTo)
    end
end

-- Daylight's bundled layout contains the author's fixed loot position.
-- Until the user picks one, match the reset profile's native loot anchor.
-- Only the newly decoded copy is changed. FillEdit still owns a saved spot.
local function usePresetLoot(entry, systems)
    local a = entry.anchorInfo
    if not systems.LootFrame or entry.system ~= systems.LootFrame or type(a) ~= "table"
        or a.point ~= "BOTTOM" or a.relativePoint ~= "BOTTOM" or a.relativeTo ~= "UIParent"
        or a.offsetX ~= 340 or a.offsetY ~= 502 or type(EditMode.PresetSystem) ~= "function" then return end
    local gm = DUI.GameMovers
    if gm and type(gm.Spot) == "function" and gm.Spot("LootFrame") then return end
    local preset = EditMode.PresetSystem(systems.LootFrame, entry.systemIndex)
    local anchor = preset and preset.anchorInfo
    if type(anchor) ~= "table" or anchor.relativeTo ~= "UIParent" or preset.anchorInfo2 then return end
    local copy = {}
    for key, value in pairs(anchor) do copy[key] = value end
    entry.anchorInfo, entry.isInDefaultPosition = copy, true
end

-- The other native systems keep Blizzard's relative links. In particular
-- CastBar, SwingTimer and Utility are children of the managed bottom root.
local function nativeScreenAnchor(entry, systems)
    local kind = entry.system
    if kind == nil then return false end
    if kind == systems.UnitFrame then
        local units = Enum.EditModeUnitFrameSystemIndices
        return units and (entry.systemIndex == units.Player or entry.systemIndex == units.Target
            or entry.systemIndex == units.Focus)
    elseif kind == systems.CooldownViewer then
        local viewers = Enum.EditModeCooldownViewerSystemIndices
        return viewers and entry.systemIndex == viewers.BuffBar
    end
    return kind == systems.AuraFrame or kind == systems.PersonalResourceDisplay
        or kind == systems.LossOfControl or kind == systems.LootFrame or kind == systems.TimerBars
        or kind == systems.RaidWarning or kind == systems.EncounterEvents or kind == systems.MicroMenu
end

-- The bundled layout, built on a single screen: everything it places
-- against the screen moves onto the game rectangle.
if type(EditMode.Base) == "function" then
    local base = EditMode.Base
    function EditMode.Base()
        local layout, bundled = base()
        if bundled and type(layout) == "table" then
            local systems = Enum and Enum.EditModeSystem
            local standard = systems and standardProfile() and type(Movers.DefaultSpot) == "function"
                and not (DUI.DB.PadUI and DUI.DB.PadUI())
            local project = standard and isSpanned(gameRect())
            for _, entry in ipairs(layout.systems or {}) do
                if standard then usePresetLoot(entry, systems) end
                local a = entry.anchorInfo
                local native = project and not entry.anchorInfo2 and nativeScreenAnchor(entry, systems)
                if (entry.isInDefaultPosition == false or native) and type(a) == "table" and a.relativeTo == "UIParent"
                    and type(a.relativePoint) == "string"
                    and type(a.offsetX) == "number" and type(a.offsetY) == "number" then
                    local dx, dy = pointDelta(a.relativePoint)
                    a.offsetX, a.offsetY = a.offsetX + dx, a.offsetY + dy
                    if dx ~= 0 or dy ~= 0 then entry.isInDefaultPosition = false end
                end
            end
        end
        return layout, bundled
    end
end

-- This role belongs only to the selected, assigned copy for this span.
-- Restoring a single display or activating another layout releases it.
function ns.UsesModernRoots()
    local name, role = standardProfile()
    if not name or not isSpanned(gameRect()) or type(EditMode.IsActive) ~= "function" then return false end
    local db, sig = ns.DB(), signature()
    local copies = type(db.profiles) == "table" and db.profiles[sig]
    return db.rect == sig and type(copies) == "table" and copies[role] == name
        and EditMode.IsActive(name) == true
end

-- A full UIParent stays the same anchor space when a single window is
-- maximized or restored. Never treat a smaller game region as a full one.
local function singleScreen(sig)
    if type(sig) ~= "string" then return false end
    local w, h, sw, sh = sig:match("^0%.0:0%.0:(%d+%.%d):(%d+%.%d):(%d+%.%d):(%d+%.%d)$")
    return w ~= nil and w == sw and h == sh and tonumber(w) > 0 and tonumber(h) > 0
end

local function sameArea(first, second)
    return first == second or (singleScreen(first) and singleScreen(second))
end
ns.sameArea = sameArea

-- Until Apply and reload, Daylight can still have the single-screen
-- copy selected. Only vouch for a recorded, active copy of a stock role.
function ns.UsesSingleResource()
    local db = ns.DB()
    if not singleScreen(db.rect) or type(EditMode.IsActive) ~= "function"
        or (DUI.DB and DUI.DB.PadUI and DUI.DB.PadUI()) then return false end
    local name, role = standardProfile()
    local copies = type(db.profiles) == "table" and db.profiles[db.rect]
    return name and name ~= role and type(copies) == "table" and copies[role] == name
        and EditMode.IsActive(name) == true
end

local function mainBar(layout)
    local AB = Enum and Enum.EditModeSystem and Enum.EditModeSystem.ActionBar
    local idx = Enum and Enum.EditModeActionBarSystemIndices and Enum.EditModeActionBarSystemIndices.MainBar
    local entry = layout and AB ~= nil and idx ~= nil and type(EditMode.FindSystem) == "function"
        and EditMode.FindSystem(layout, AB, idx)
    return entry and entry.anchorInfo
end

-- Forever can return to Modern (global ID 1) between suites. Offer a
-- recorded Daylight copy its native layout, leaving custom rows alone.
local function onModernPreset()
    local api = Offhand.API
    if type(api.IsForeverClient) ~= "function" or not api.IsForeverClient() then return false end
    if not C_EditMode or type(C_EditMode.GetLayouts) ~= "function" then return false end
    if api.IsGamepadUIEnabled and api.IsGamepadUIEnabled() then return false end
    if DUI.DB and type(DUI.DB.PadUI) == "function" and DUI.DB.PadUI() then return false end
    local ok, info = pcall(C_EditMode.GetLayouts)
    return ok and type(info) == "table" and info.activeLayout == 1
end

-- Whether the layout in use was written for another rectangle: the one we
-- last rebuilt it for isn't this one, or action bar 1, while in its default
-- spot (the bottom middle), isn't at this one's. Never rebuilt by this
-- bridge: on the whole screen nothing needs moving; on a game rectangle
-- action bar 1 decides (a layout the older DaylightOffhand addon already
-- moved over is kept, and remembered), and stale when it can't be read.
local function layoutStale()
    if type(EditMode.IsActive) ~= "function" or type(EditMode.Ours) ~= "function" then return false end
    local ok, active = pcall(EditMode.IsActive)
    if not ok then return false end
    if not active then
        -- A prior add can leave the right profile assigned but its previous
        -- Daylight layout selected. Leave unrelated user layouts alone.
        local db = ns.DB()
        if not DUI.Profiles or type(DUI.Profiles.Current) ~= "function" then return false end
        local modern = onModernPreset()
        if not modern and not (type(EditMode.AnyActive) == "function" and EditMode.AnyActive()) then return false end
        local current = DUI.Profiles.Current()
        -- A fresh Offhand installation has no recorded copies. Daylight
        -- can finish its guide on Modern without installing a native row.
        -- Offer a copy for a span only after the guide has been accepted.
        if modern and type(current) == "string" and DUI.DB
            and (current == DUI.DB.DEFAULT or (current == "Healer" and standardProfile() == current))
            and DUI.Plugins and type(DUI.Plugins.KeepsProfiles) == "function"
            and DUI.Installer and type(DUI.Installer.State) == "function"
            and DUI.Installer.State() == "installed" and not singleScreen(signature()) then return true end
        if type(db.profiles) == "table" then
            for _, names in pairs(db.profiles) do
                if type(names) == "table" then
                    for _, name in pairs(names) do
                        if name == current and EditMode.Ours(name) then return true end
                    end
                end
            end
        end
        return false
    end
    local ours = EditMode.Ours()
    if not ours then return false end
    local db = ns.DB()
    local rect = db.rect
    local unproven = false
    if rect then
        if not sameArea(rect, signature()) then return true end
    else
        local l, b, r, t, sw, sh = gameRect()
        if l ~= 0 or b ~= 0 or r ~= sw or t ~= sh then unproven = true end
    end
    local a = mainBar(ours)
    if type(a) == "table" and a.point == "BOTTOM" and a.relativePoint == "BOTTOM" and type(a.offsetX) == "number" then
        local dx, dy = pointDelta("BOTTOM")
        -- When Mainhand sits on the bottom of a vertical stack (dx == 0, dy == 0,
        -- t < sh), BOTTOM-anchored MainBar doesn't move and cannot prove TOP/CENTER
        -- Edit Mode systems were already shifted onto Mainhand.
        if unproven and math.abs(dx) <= 1 and math.abs(dy) <= 1 then
            return true
        end
        local stale = math.abs(a.offsetX - dx) > 1
        if not stale and math.abs(dy) > 1 then
            if type(a.offsetY) ~= "number" or a.offsetY < dy - 1 then
                stale = true
            end
        end
        if unproven and not stale then db.rect = signature() end
        return stale
    end
    return unproven
end
ns.layoutStale = layoutStale

-- DaylightUI 2.8.6+ (Plugins.KeepsProfiles) refuses to let another addon
-- replace or delete a saved profile: a plugin may only add one.
local function guardsProfiles()
    return type(DUI.Plugins) == "table" and type(DUI.Plugins.KeepsProfiles) == "function"
end

-- Only a recorded copy identifies the original. A user can choose the
-- suffix themselves, and truncating a long name loses part of its stem.
local function profileBase(copies, current)
    for _, names in pairs(copies) do
        if type(names) == "table" then
            for base, copy in pairs(names) do
                if copy == current and type(base) == "string" then return base end
            end
        end
    end
    return current
end

local function hasProfile(Profiles, name)
    for _, saved in ipairs(Profiles.Names()) do
        if saved == name then return true end
    end
    return false
end

local function otherSingleCopy(copies, base, current)
    if type(EditMode.Ours) ~= "function" then return end
    local candidate
    for sig, names in pairs(copies) do
        local name = singleScreen(sig) and type(names) == "table" and names[base]
        if type(name) == "string" and hasProfile(DUI.Profiles, name) then
            local a = mainBar(EditMode.Ours(name))
            if a and a.point == "BOTTOM" and a.relativePoint == "BOTTOM" and a.relativeTo == "UIParent"
                and type(a.offsetX) == "number" and math.abs(a.offsetX) <= 1 then
                if name == current then return name end
                if candidate == nil then candidate = name elseif candidate ~= name then candidate = false end
            end
        end
    end
    return candidate or nil
end

-- DB.Pick gives an explicitly selected controller profile priority over
-- CurrentSlot. Never silently fall back to assigning the whole character.
local function profileSlot(Profiles, current)
    local slot = Profiles.CurrentSlot()
    if DUI.DB and DUI.DB.PadUI and DUI.DB.PadUI() and current ~= Profiles.NONE and Profiles.Chosen("pad") == current then
        return "pad"
    end
    if (slot == "character" or slot == 1 or slot == 2) and Profiles.Chosen(slot) == current then
        return slot
    end
end

-- Whether the game already holds as many account layouts as it allows (a
-- new profile needs one more). Unknown counts as room.
local function layoutsFull()
    local types = Enum and Enum.EditModeLayoutType
    if type(EditMode.MaxLayouts) ~= "function" or type(C_EditMode) ~= "table"
        or type(C_EditMode.GetLayouts) ~= "function" or type(types) ~= "table" then return false end
    local okMax, max = pcall(EditMode.MaxLayouts)
    if not okMax or type(max) ~= "number" then return false end
    local ok, info = pcall(C_EditMode.GetLayouts)
    if not ok or type(info) ~= "table" or type(info.layouts) ~= "table" then return false end
    local count = 0
    for _, saved in ipairs(info.layouts) do
        if type(saved) == "table" and saved.layoutType == types.Account then count = count + 1 end
    end
    return count >= max
end

-- The two stock profiles and three monitor copies can fill Forever's
-- account slots. A recorded span copy may return to its own original
-- on a full window. Compare against the unprojected provider bundle:
-- a bottom-centred bar alone cannot distinguish a bottom stacked span.
local function originalSingleProfile(copies, base, current)
    if not Offhand.API.IsForeverClient() or Offhand.API.IsGamepadUIEnabled()
        or (DUI.DB and DUI.DB.PadUI and DUI.DB.PadUI())
        or (base ~= "DPS/Tank" and base ~= "Healer") or select(2, standardProfile()) ~= base
        or not hasProfile(DUI.Profiles, base) or type(EditMode.Ours) ~= "function"
        or type(EditMode.FromText) ~= "function" or type(EditMode.Name) ~= "function" then return end
    local linked = false
    for sig, names in pairs(copies) do
        local copy = type(names) == "table" and names[base]
        if type(copy) == "string" and copy ~= base and not singleScreen(sig)
            and (copy == current or current == base) then
            linked = true
            break
        end
    end
    if not linked then return end
    local row = EditMode.Ours(base)
    if not row or row.layoutName ~= EditMode.Name(base) or row.layoutType ~= Enum.EditModeLayoutType.Account
        or not mainBar(row) then return end
    local reference = EditMode.FromText(EditMode.BASE)
    if not reference or not mainBar(reference) then return end
    local systems, top = Enum.EditModeSystem, false
    for _, entry in ipairs(reference.systems) do
        local a = entry.anchorInfo
        if a and a.relativeTo == "UIParent" and (entry.system == systems.ActionBar or nativeScreenAnchor(entry, systems)) then
            local found = EditMode.FindSystem(row, entry.system, entry.systemIndex)
            local b = found and found.anchorInfo
            if not b or found.anchorInfo2 or b.relativeTo ~= a.relativeTo or b.point ~= a.point
                or b.relativePoint ~= a.relativePoint or type(b.offsetX) ~= "number" or type(b.offsetY) ~= "number"
                or math.abs(b.offsetX - a.offsetX) > .1 or math.abs(b.offsetY - a.offsetY) > .1 then return end
            if a.relativePoint == "TOP" then top = true end
        end
    end
    if top then return base end
end

-- "<base> Offhand", then "<base> Offhand 2" to 9, the first DaylightUI
-- takes: base cut short so the whole name fits.
local function freeProfileName(Profiles, base)
    local maxLen = type(Profiles.MAX_NAME) == "number" and Profiles.MAX_NAME or 32
    for i = 1, 9 do
        local suffix = i == 1 and " Offhand" or (" Offhand " .. i)
        local cut = math.max(0, maxLen - #suffix)
        while cut > 0 and cut < #base and base:byte(cut + 1) >= 128 and base:byte(cut + 1) < 192 do
            cut = cut - 1
        end
        local candidate = Profiles.CheckName(base:sub(1, cut):gsub("%s+$", "") .. suffix)
        -- Install activates an existing layout without applying the supplied
        -- base, including when the name matches its plain-text alias.
        if type(candidate) == "string" and EditMode.Exists(candidate) == false then return candidate end
    end
end

local function profileCall(fn, ...)
    return Offhand.API.CallBridgeFeature("DaylightUI", "profile." .. fn, DUI.Profiles[fn], ...)
end

local function activateProfile(name)
    return Offhand.API.CallBridgeFeature("DaylightUI", "profile.activate", EditMode.UseProfile, name)
end

-- Assign normally returns nil. Check the selected slot before reporting a
-- switch. Install and UseProfile may already have changed active Edit Mode.
local function selectProfile(slot, current, name, wasActive)
    local ok, result = profileCall("Assign", slot, name)
    local read, chosen = profileCall("Chosen", slot)
    if ok and result ~= false and read and chosen == name then
        if not (DUI.DB and DUI.DB.Pick) then return true end
        local picked, nextName = Offhand.API.CallBridgeFeature("DaylightUI", "profile.pick", DUI.DB.Pick)
        if picked and nextName == name then return true end
    end
    if read and chosen == name then profileCall("Assign", slot, current) end
    if wasActive and EditMode.Exists(current) then activateProfile(current) end
    Print("couldn't switch to " .. name .. ". Check your DaylightUI profile and Edit Mode layout before retrying.")
    return false
end

-- Write rewrites all registered parts of the current profile. A failed
-- attempt to add a copy must never fall through to the legacy write path.
local function ApplyAsProfile()
    local Profiles = DUI.Profiles
    if type(Profiles) ~= "table" or type(Profiles.Assign) ~= "function"
        or type(Profiles.Chosen) ~= "function" or type(Profiles.CurrentSlot) ~= "function"
        or type(EditMode.Install) ~= "function" or type(EditMode.UseProfile) ~= "function"
        or type(EditMode.Exists) ~= "function" or type(EditMode.Base) ~= "function" then
        Print("this DaylightUI version cannot switch profiles safely.")
        return
    end
    local current = Profiles.Current()
    local slot = type(current) == "string" and current ~= "" and profileSlot(Profiles, current)
    if not slot then
        Print("couldn't identify the active DaylightUI profile slot. Check your selection and try again.")
        return
    end

    local db, sig = ns.DB(), signature()
    local copies = type(db.profiles) == "table" and db.profiles or {}
    local base = profileBase(copies, current)
    local made = type(copies[sig]) == "table" and copies[sig] or {}
    local earlier, full = made[base], nil
    if not earlier and singleScreen(sig) then
        earlier = otherSingleCopy(copies, base, current)
        if not earlier then
            full = layoutsFull()
            if full then earlier = originalSingleProfile(copies, base, current) end
        end
    end
    local wasActive = EditMode.IsActive(current)
    if type(earlier) == "string" and hasProfile(Profiles, earlier) and EditMode.Exists(earlier) then
        if earlier ~= current or not wasActive then
            local ok, used, why = activateProfile(earlier)
            if not ok or used ~= true then
                Print("couldn't activate the saved layout for " .. earlier .. " (" .. tostring(why or used) .. ").")
                return
            end
            if not selectProfile(slot, current, earlier, wasActive) then return end
            return {slot = slot, name = earlier, previous = current, wasActive = wasActive, sig = sig}
        elseif earlier == base and full then
            -- The user already returned via Daylight's own selector.
            db.rect, db.dismissedRect = sig, nil
            if ns.FlushDB then ns.FlushDB() end
            return {name = current, unchanged = true}
        elseif not layoutStale() then
            return {name = current, unchanged = true}
        end
    end

    if full or (full == nil and layoutsFull()) then
        Print("the game has no room for another Edit Mode layout. Free a slot in Edit Mode and try /ohdaylight apply again.")
        return
    end
    local layout, bundled = EditMode.Base()
    if not bundled or type(layout) ~= "table" then
        Print("DaylightUI's bundled layout is unavailable.")
        return
    end
    local candidate = freeProfileName(Profiles, base)
    if not candidate then
        Print("couldn't find a free name for a new DaylightUI profile.")
        return
    end
    local okCall, name, why = profileCall("Create", candidate)
    if not okCall or name ~= candidate then
        Print("couldn't add a DaylightUI profile (" .. tostring(why or name) .. ").")
        return
    end
    local okInstall, done, whyNot = Offhand.API.CallBridgeFeature("DaylightUI", "profile.install", EditMode.Install, layout, name)
    if not okInstall or done ~= true then
        Print("added " .. name .. " but couldn't install the moved layout (" .. tostring(whyNot or done)
            .. "). You can delete the unused copy in DaylightUI's options.")
        return
    end
    -- Retain an installed copy for a retry, even if selection fails.
    made[base] = name
    copies[sig] = made
    db.profiles = copies
    -- Profiles.Create copies window offsets verbatim. Carry their provenance
    -- with the copy so the first reload does not claim a parked bag.
    local pins = db.windowPins
    if type(pins) == "table" and type(pins[current]) == "table" then
        pins[name] = {}
        for kind, spot in pairs(pins[current]) do
            if type(spot) == "table" then pins[name][kind] = {spot[1], spot[2], at = spot.at, sig = spot.sig} end
        end
    end
    if not selectProfile(slot, current, name, wasActive) then return end
    return {slot = slot, name = name, previous = current, wasActive = wasActive, sig = sig, added = true}
end

-- Current() is cached until reload. The newly selected slot and the
-- native row are the authority while the reload confirmation is open.
local pendingWizardReload
local function waitingForReload()
    local change = pendingWizardReload
    if not change then return false end
    local read, chosen = profileCall("Chosen", change.slot)
    local ok, active = pcall(EditMode.IsActive, change.name)
    if read and chosen == change.name and ok and active and sameArea(change.sig, signature()) then return true end
    pendingWizardReload = nil
    return false
end

-- Completing the wizard or deferring activation past the Apply click
-- ends the permission to reload on Forever. Ask for a fresh click.
local function promptWizardReload(change)
    local api = Offhand.API
    pendingWizardReload = change
    StaticPopupDialogs.OFFHAND_DAYLIGHTUI_HUD_RELOAD = {
        text = "DaylightUI selected %s. Reload the UI to apply this profile, or type /reload later.",
        button1 = api.GetText("ONBOARD_RELOAD_UI") or "Reload UI",
        button2 = LATER or "Later",
        offhandSetupPopup = true, offhandAcceptBeforeHide = true,
        OnAccept = function()
            if pendingWizardReload ~= change or not waitingForReload() then return end
            local reload = api.GetReloadFunction()
            if reload and not InCombatLockdown() and not api.IsNativeGamepadInterface() then
                reload()
            else
                Print("leave combat if needed, then type /reload to apply the DaylightUI profile.")
            end
        end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
    if not api.ShowPopup("OFFHAND_DAYLIGHTUI_HUD_RELOAD", change.name) then
        Print("use /reload to finish applying the DaylightUI profile.")
    end
end

local function recordAndReload(wizardReuse)
    local db = ns.DB()
    db.rect = signature()
    db.dismissedRect = nil
    if ns.FlushDB then ns.FlushDB() end
    if wizardReuse then return promptWizardReload(wizardReuse) end
    local getter = Offhand.API.GetReloadFunction
    local reload = type(getter) == "function" and getter()
    if not getter then reload = ReloadUI end
    if type(reload) == "function" then
        reload()
    else
        Print("use /reload to finish applying the DaylightUI profile.")
    end
end

-- OnLayoutAdded can return before the new row becomes active. UseProfile
-- selects it explicitly after assignment, and marks Daylight's login
-- check complete. Never call it on a missing row (it would create one).
local pendingActivation
local function confirmActivation(change, onReady)
    local asynchronous = C_EditMode and type(C_EditMode.OnLayoutAdded) == "function"
        and C_Timer and type(C_Timer.After) == "function"
    pendingActivation = change
    local function check(attempt)
        if pendingActivation ~= change then return end
        local name = change.name
        local read, chosen = profileCall("Chosen", change.slot)
        local valid = read and chosen == name and not InCombatLockdown() and sameArea(change.sig, signature())
        local ok, found = pcall(EditMode.Exists, name)
        local checked, active = pcall(EditMode.IsActive, name)
        local ready = valid and ok and found == true
        if ready and (not checked or not active or (change.added and asynchronous and attempt == 0)) and attempt < 2 then
            local called, used = activateProfile(name)
            checked, active = pcall(EditMode.IsActive, name)
            ready = called and used == true
        end
        ready = ready and checked and active == true
        -- Existing rows have no pending add event. Keep a verified switch
        -- and its reload together in the user's Apply click.
        if valid and asynchronous and attempt < 2 and (not ready or (change.added and attempt == 0)) then
            C_Timer.After(.25, function() check(attempt + 1) end)
            return true
        end
        pendingActivation = nil
        if ready then
            if onReady and onReady(name, true) ~= true then return false end
            if change.added then
                Print("added the DaylightUI profile " .. name .. " and switched this character to it. Your profile " .. change.previous .. " is unchanged.")
            else
                Print("switched this character to the existing DaylightUI profile " .. name .. ".")
            end
            local deferred = attempt > 0 and Offhand.API.IsForeverClient()
            recordAndReload((deferred or (onReady and not change.added)) and change)
            return true
        end
        if read and chosen == name and change.previous ~= name then
            profileCall("Assign", change.slot, change.previous)
            if change.wasActive and not InCombatLockdown() and EditMode.Exists(change.previous) then
                activateProfile(change.previous)
            end
        end
        Print("couldn't confirm the native Edit Mode layout for " .. name .. ". Check the selected profile and retry /ohdaylight apply.")
        return false
    end
    return check(0)
end

local function applyProfile(onReady)
    local ok, change = Offhand.API.CallBridgeFeature("DaylightUI", "profile.apply", ApplyAsProfile)
    if not ok then
        Print("couldn't complete the DaylightUI profile change. Check /offhand diag addons DaylightUI.")
    elseif change then
        if not change.unchanged then return confirmActivation(change, onReady) end
        if onReady then return onReady(change.name, false) == true end
        Print("already on the DaylightUI profile " .. change.name .. " made for this monitor setup. There is nothing to move.")
    end
    return false
end

local function installerShown()
    local guide = DUI.InstallerUI
    return guide and type(guide.IsShown) == "function" and guide.IsShown()
end

-- The wizard button is the confirmation. Use Daylight's account layout and
-- profile assignment together, never the legacy in-place Write path.
if guardsProfiles() then
    local L = Offhand.L or {}
    ns.wizard = {
        title = L["DAYLIGHT_WIZARD_TITLE"] or "DaylightUI HUD",
        help = L["DAYLIGHT_WIZARD_HELP"] or "Use a separate DaylightUI profile for Mainhand. Your original profile stays unchanged.",
        finish = L["DAYLIGHT_WIZARD_FINISH"] or "Apply and reload",
        apply = function(onReady)
            if type(onReady) ~= "function" or not guardsProfiles() or not Offhand.API.IsForeverClient()
                or _G.DaylightUI ~= DUI then return false end
            if pendingActivation then
                Print("waiting for DaylightUI to activate the layout.")
                return false
            end
            if InCombatLockdown() or installerShown() or Movers.unlocked then
                Print("finish DaylightUI setup, lock the frames and leave combat before applying the layout.")
                return false
            end
            if Offhand.API.IsGamepadUIEnabled() or (DUI.DB and DUI.DB.PadUI and DUI.DB.PadUI()) then
                Print("the DaylightUI setup wizard leaves controller profiles unchanged.")
                return false
            end
            Refresh()
            return applyProfile(onReady)
        end,
    }
end

-- Rebuilds DaylightUI's layout for the rectangle: the bundled layout
-- (moved over, above) put in place as ours, then every part written into
-- it, and the reload a layout write needs.
-- Supports DaylightUI 2.8.6+ (a new profile, above), 2.2.3+ (EditMode.Replace)
-- and 2.2.1 (EditMode.ImportLayout).
local function Apply()
    if pendingActivation then return end
    if InCombatLockdown() then
        Print("can't change the layout in combat.")
        return
    end
    if guardsProfiles() then
        applyProfile()
        return
    end
    local layout, bundled
    if type(EditMode.Base) == "function" then
        layout, bundled = EditMode.Base()
    end
    local toText = C_EditMode and C_EditMode.ConvertLayoutInfoToString
    local replaceLayout = type(EditMode.Replace) == "function" and EditMode.Replace
        or (type(EditMode.ImportLayout) == "function" and EditMode.ImportLayout)
    if bundled and layout and type(toText) == "function" and replaceLayout then
        if layout.layoutName == nil and type(EditMode.Name) == "function" then
            layout.layoutName = EditMode.Name()
        end
        if layout.layoutType == nil and Enum and Enum.EditModeLayoutType then
            layout.layoutType = Enum.EditModeLayoutType.Account
        end
        local ok, text = pcall(toText, layout)
        local done, why = false, "the game couldn't share it"
        if ok and type(text) == "string" then
            local callOk, res, err = pcall(replaceLayout, text)
            if callOk then
                done, why = res, err
            else
                done, why = false, tostring(res)
            end
        end
        if not done then
            Print("couldn't rebuild the whole layout (" .. tostring(why) .. "); moving the action bars only.")
        end
    end
    if type(EditMode.Write) ~= "function" then
        Print("couldn't write the layout: DaylightUI EditMode.Write is unavailable.")
        return
    end
    local callOk, ok, why = pcall(EditMode.Write)
    if not callOk or not ok then
        Print("couldn't write the layout: " .. tostring(callOk and why or ok) .. ".")
        return
    end
    recordAndReload()
end

local function DismissForCurrentArea()
    local db = ns.DB()
    db.dismissedRect = signature()
    if ns.FlushDB then ns.FlushDB() end
    Print("kept your current DaylightUI layout for this monitor setup. You can still align it anytime in Offhand Settings or with /ohdaylight apply.")
end

local function Ask()
    local dialog = StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY or {}
    dialog.text = "DaylightUI's action bars and game frames are laid out for a different screen area than Offhand's game monitor. Move them onto it? "
        .. (guardsProfiles()
            and "(Creates or reuses a DaylightUI profile for this monitor setup and switches this character to it. Your original profile stays unchanged.)"
            or "(Rebuilds the DaylightUI Edit Mode layout and reloads.)")
    dialog.button1 = "Apply and reload"
    dialog.button2 = LATER or "Later"
    dialog.button3 = "Keep current"
    dialog.OnAccept = Apply
    dialog.OnAlt = DismissForCurrentArea
    dialog.offhandPlaceOnShow = true
    dialog.timeout = 0
    dialog.whileDead = true
    dialog.hideOnEscape = true
    dialog.preferredIndex = 3
    StaticPopupDialogs.OFFHAND_DAYLIGHTUI_APPLY = dialog
    StaticPopup_Show("OFFHAND_DAYLIGHTUI_APPLY")
end
ns.Ask = Ask

local function ResetMoversNow()
    if InCombatLockdown() then
        Print("can't reset DaylightUI frame positions in combat.")
        return
    end
    Refresh()
    if type(Movers) == "table" and type(Movers.ResetAll) == "function" then
        local ok, err = pcall(Movers.ResetAll)
        if not ok then
            Print("couldn't reset DaylightUI frame positions: " .. tostring(err) .. ".")
            return
        end
        if ns.FlushDB then ns.FlushDB() end
        Print("DaylightUI frame positions reset to Mainhand defaults.")
    end
end

local function AskResetMovers()
    StaticPopupDialogs.OFFHAND_DAYLIGHTUI_RESET_MOVERS = StaticPopupDialogs.OFFHAND_DAYLIGHTUI_RESET_MOVERS or {
        text = "Reset all manually dragged DaylightUI frame positions back to their Mainhand defaults? (Equivalent to /dui reset.)",
        button1 = RESET or "Reset", button2 = CANCEL or "Cancel",
        OnAccept = ResetMoversNow,
        offhandPlaceOnShow = true,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
    StaticPopup_Show("OFFHAND_DAYLIGHTUI_RESET_MOVERS")
end
ns.ResetMovers = AskResetMovers

-- Check again after each settled geometry change, including a return
-- to an area used earlier in this session.
local checkedArea, checkToken

-- A standalone offer may already be open or waiting for stable geometry
-- when the wizard starts. Leave the area eligible for a check after cancel.
local function setupOpen()
    if not (Offhand.API.IsHUDSetupOpen and Offhand.API.IsHUDSetupOpen()) then return false end
    checkedArea, checkToken = nil, nil
    if StaticPopup_Visible and StaticPopup_Hide and StaticPopup_Visible("OFFHAND_DAYLIGHTUI_APPLY") then
        StaticPopup_Hide("OFFHAND_DAYLIGHTUI_APPLY")
    end
    return true
end

function ns.Check()
    if setupOpen() then return end
    local sig = signature()
    if checkedArea == sig then return end
    checkedArea, checkToken = sig, {}
    local token = checkToken
    C_Timer.After(SETTLE[1], function()
        if token ~= checkToken then return end
        local before = signature()
        C_Timer.After(SETTLE[2], function()
            if token ~= checkToken or setupOpen() then return end
            Refresh()
            if token ~= checkToken then return end
            if signature() ~= before then ns.Check(); return end
            if pendingActivation or InCombatLockdown() then checkedArea = nil; return end
            if waitingForReload() then return end
            if DUI.TestBox then singleUnlockSpot(savedUnlockBarSpot()) end
            if sameArea(ns.DB().dismissedRect, before) then return end
            if installerShown() then
                checkedArea = nil
                return
            end
            if layoutStale() then Ask() end
        end)
    end)
end

ns.Sweep()
