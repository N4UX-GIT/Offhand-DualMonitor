--[[
    Offhand: Multi-Monitor Setup Addon
    Bridges/Shared/DefaultAnchors.lua: helpers shared by the default-anchor bridges

    Many addons place a frame with one anchor on UIParent's centre, top, bottom
    or a corner. With Offhand that spot lands on the seam between monitors or on
    the far monitor. The helpers here move such a frame to the same spot of the
    game rectangle instead, but only while it is still at the addon's own
    default spot (or where this helper last put it): a frame the player dragged
    somewhere else is always left alone.

    This file creates nothing by itself: no frame, timer, hook or global. It
    only fills the "Shared" bridge namespace, and each bridge file that finds
    its addon loaded uses these helpers to build its own fitter.

    Default-anchor bridges contributed by Kintrok (@DCtheGeek).
--]]

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.GetBridgeNamespace) ~= "function"
    or type(API.RegisterBridge) ~= "function" or type(API.GetGameRect) ~= "function" then return end

local Shared = API.GetBridgeNamespace("Shared")

-- A local feature can fail inside a successfully dispatched Refresh.
-- Preserve the name of that feature rather than hiding the inner error.
local function Try(id, feature, callback, ...)
    if id and API.CallBridgeFeature then return API.CallBridgeFeature(id, feature, callback, ...) end
    return pcall(callback, ...)
end

local function WeakKeys()
    return setmetatable({}, { __mode = "k" })
end

function Shared.IsLoaded(name)
    local query = C_AddOns and C_AddOns.IsAddOnLoaded or _G.IsAddOnLoaded
    if type(query) ~= "function" then return false end
    local ok, loaded = pcall(query, name)
    return ok and loaded and true or false
end

-- The Forever client reports an interface number from 16000 to 16999.
local function IsForever()
    if type(GetBuildInfo) ~= "function" then return false end
    local ok, _, _, _, toc = pcall(GetBuildInfo)
    toc = tonumber(toc)
    return ok and toc ~= nil and toc >= 16000 and toc < 17000
end

Shared.IsForever = IsForever

function Shared.Available(name, companionAddon)
    if type(name) ~= "string" or name == "" or not IsForever() then return false end
    -- Track the built-in provider even when its target is disabled.
    Shared.defaultBridgeOwners = Shared.defaultBridgeOwners or {}
    Shared.defaultBridgeOwners[name] = name
    if companionAddon then Shared.defaultBridgeOwners[companionAddon] = name end
    return Shared.IsLoaded(name)
end

-- left, bottom, right, top of the game rectangle, then the screen size, in
-- UIParent units from its bottom-left corner. The whole screen when not spanned.
function Shared.GameRect()
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local ok, rect = pcall(API.GetGameRect)
    if ok and type(rect) == "table" and rect.isSpanned
        and type(rect.left) == "number" and type(rect.right) == "number"
        and type(rect.bottom) == "number" and type(rect.top) == "number"
        and rect.right > rect.left and rect.top > rect.bottom then
        return rect.left, rect.bottom, rect.right, rect.top, sw, sh
    end
    return 0, 0, sw, sh, sw, sh
end

function Shared.IsSpanned()
    local l, b, r, t, sw, sh = Shared.GameRect()
    return l > 0 or b > 0 or r < sw or t < sh
end

-- How far a point of the game rectangle is from the same point of the screen.
function Shared.PointDelta(point)
    local l, b, r, t, sw, sh = Shared.GameRect()
    local dx, dy
    if string.find(point, "LEFT", 1, true) then dx = l
    elseif string.find(point, "RIGHT", 1, true) then dx = r - sw
    else dx = (l + r) / 2 - sw / 2 end
    if string.find(point, "BOTTOM", 1, true) then dy = b
    elseif string.find(point, "TOP", 1, true) then dy = t - sh
    else dy = (b + t) / 2 - sh / 2 end
    return dx, dy
end

function Shared.Near(a, b)
    return type(a) == "number" and type(b) == "number" and math.abs(a - b) < 0.6
end

-- ---------------------------------------------------------------------
-- Anchor fitter: spots = { [frameGlobalName] = { point, relativePoint, x, y } },
-- the other addon's own default single anchor on UIParent.
-- ---------------------------------------------------------------------

-- A spot may carry get = function() return frame end for a frame that has no
-- global name (the addon keeps it in one of its own tables). The spot's key is
-- then only a label; get runs inside pcall and may return nil.
local function frameOf(self, name)
    local spot = self.spots[name]
    if type(spot) == "table" and type(spot.get) == "function" then
        local ok, frame = Try(self.bridgeId, "resolve." .. name, spot.get)
        return ok and frame or nil
    end
    return _G[name]
end

-- The addon's own default offsets: spot.default(frame) for an addon that works
-- them out (from the screen size, say), else spot[3], spot[4]. Runs inside the
-- caller's pcall; nil unless they are two numbers.
local function offsetsOf(spot, f)
    local x, y
    if type(spot.default) == "function" then
        x, y = spot.default(f)
    else
        x, y = spot[3], spot[4]
    end
    if type(x) ~= "number" or type(y) ~= "number" then return nil end
    return x, y
end

-- A spot may carry also = { { point, relativePoint, x, y [, default = fn, delta = "TOP"] }, ... }:
-- further default anchors the addon gives the same frame (a reset that centres
-- it, presets). The frame is matched against the spot, then each of those in
-- order. moved[f] = { x, y, candidate } records the one it was fitted from; no
-- third field means the spot itself.
local function candidateOf(spot, last)
    return last[3] or spot
end

-- The candidate's default offsets and whether the frame is at the offsets this
-- fitter last wrote from it; nil unless the anchor is at one of the two.
local function atCandidate(candidate, f, ours, last, point, relPoint, x, y)
    if point ~= candidate[1] or relPoint ~= candidate[2] then return nil end
    local x0, y0 = offsetsOf(candidate, f)
    if x0 == nil then return nil end
    local atDefault = Shared.Near(x, x0) and Shared.Near(y, y0)
    local atOurs = ours and Shared.Near(x, last[1]) and Shared.Near(y, last[2])
    if not (atDefault or atOurs) then return nil end
    return x0, y0, atOurs
end

local function fit(self, name)
    local f, spot = frameOf(self, name), self.spots[name]
    if type(spot) ~= "table" or type(f) ~= "table" then return false end
    if f.IsForbidden and f:IsForbidden() then return false end
    if self.bridgeId and API.HasBridgeMethods then
        if not API.HasBridgeMethods(self.bridgeId, "anchor." .. name, f, "GetPoint", "GetNumPoints",
            "ClearAllPoints", "SetPoint") then return false end
    elseif type(f.GetPoint) ~= "function" then return false end
    if f:GetNumPoints() ~= 1 then return false end
    local point, rel, relPoint, x, y = f:GetPoint(1)
    if rel ~= nil and rel ~= UIParent then return false end
    local last = self.moved[f]
    local held = last ~= nil and candidateOf(spot, last)
    local candidate, x0, y0, atOurs = spot, atCandidate(spot, f, held == spot, last, point, relPoint, x, y)
    if x0 == nil and type(spot.also) == "table" then
        for _, alt in ipairs(spot.also) do
            if type(alt) == "table" and type(alt[1]) == "string" and type(alt[2]) == "string" then
                candidate, x0, y0, atOurs = alt, atCandidate(alt, f, held == alt, last, point, relPoint, x, y)
                if x0 ~= nil then break end
            end
        end
    end
    if x0 == nil then return false end
    -- A spot may carry when = function(frame): a frame still at the addon's own
    -- spot is only moved while it returns true (it runs inside this pcall). A
    -- frame this fitter already holds is always kept up to date.
    if not atOurs and type(spot.when) == "function" and spot.when(f) ~= true then return false end
    local scale, base = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(scale) ~= "number" or not (scale > 0) or type(base) ~= "number" or not (base > 0) then return false end
    -- A spot may carry delta = "TOP" and so on: the point whose shift applies
    -- when the anchor's relative point is not the spot it stands for (TOP on
    -- UIParent's BOTTOMLEFT at half the screen width is the top centre).
    local dx, dy = 0, 0
    if not self.enabled or self.enabled() then
        dx, dy = Shared.PointDelta(type(candidate.delta) == "string" and candidate.delta or candidate[2])
    end
    local k = base / scale                           -- SetPoint offsets are in the frame's own units
    local nx, ny = x0 + dx * k, y0 + dy * k
    if Shared.Near(x, nx) and Shared.Near(y, ny) then return false end   -- already there, or nothing to shift
    if f.IsProtected and f:IsProtected() and InCombatLockdown() then return false end   -- the next Refresh tries again
    if Shared.ApplyAnchor then
        if not Shared.ApplyAnchor(self.bridgeId, name, f, {candidate[1], UIParent, candidate[2], nx, ny},
            {point, rel, relPoint, x, y}) then return false end
    else
        f:ClearAllPoints()
        f:SetPoint(candidate[1], UIParent, candidate[2], nx, ny)
    end
    if Shared.Near(nx, x0) and Shared.Near(ny, y0) then
        self.moved[f] = nil                          -- back at the addon's own default
    else
        self.moved[f] = { nx, ny, candidate ~= spot and candidate or nil }
    end
    self.moves = self.moves + 1
    return true
end

-- Hooks OnShow once so a frame the addon re-anchors as it opens is fitted at
-- once and again on the next frame. Protected frames get no hook. A spot with
-- refit = true is for a frame the addon re-anchors on every update: its own
-- SetPoint is post-hooked too, so the fitter fits it again at once.
local function watch(self, name)
    local f, spot = frameOf(self, name), self.spots[name]
    if type(f) ~= "table" or type(f.HookScript) ~= "function" or self.watched[f] then return end
    self.watched[f] = true
    if f.IsProtected and f:IsProtected() then return end
    f:HookScript("OnShow", function()
        self:Fit(name)
        if type(spot) == "table" and spot.onShow then Try(self.bridgeId, "show." .. name, spot.onShow, f) end
        if C_Timer and C_Timer.After then C_Timer.After(0, function() self:Fit(name) end) end
    end)
    if type(spot) == "table" and spot.refit == true and type(hooksecurefunc) == "function" then
        hooksecurefunc(f, "SetPoint", function()
            if self.fitting then return end   -- the fitter's own SetPoint
            if self:Fit(name) then self.refits = self.refits + 1 end
        end)
    end
end

-- True while the frame still sits where this fitter last put it. Only
-- answers; the frame is returned second.
local function stillHeld(self, name)
    local f, spot = frameOf(self, name), self.spots[name]
    local last = type(f) == "table" and self.moved[f]
    if not last or type(spot) ~= "table" then return false, f end
    local held = candidateOf(spot, last)
    local ok, still = pcall(function()
        if f:GetNumPoints() ~= 1 then return false end
        local point, rel, relPoint, x, y = f:GetPoint(1)
        return point == held[1] and relPoint == held[2] and (rel == nil or rel == UIParent)
            and Shared.Near(x, last[1]) and Shared.Near(y, last[2])
    end)
    return (ok and still == true) or false, f
end

-- stillHeld, and a frame the player (or its addon) has moved since is forgotten.
local function holds(self, name)
    local held, f = stillHeld(self, name)
    if held then return true end
    if type(f) == "table" then self.moved[f] = nil end
    return false
end

function Shared.NewAnchorFitter(spots, enabled)
    local fitter = { spots = spots, enabled = enabled, moves = 0, refits = 0, saves = 0,
        moved = WeakKeys(), watched = WeakKeys() }

    function fitter:Fit(name)
        local outer = self.fitting
        self.fitting = true
        local ok, did = Try(self.bridgeId, "fit." .. tostring(name), fit, self, name)
        self.fitting = outer
        return ok and did == true
    end

    -- Hooks the spot's frame (once) and fits it.
    function fitter:Watch(name)
        Try(self.bridgeId, "watch." .. tostring(name), watch, self, name)
        return self:Fit(name)
    end

    -- For a bridge that learns a spot at run time. False when the name is
    -- already there or the spot is not { point, relativePoint, ... }.
    function fitter:Add(name, spot)
        if name == nil or self.spots[name] ~= nil or type(spot) ~= "table"
            or type(spot[1]) ~= "string" or type(spot[2]) ~= "string" then return false end
        self.spots[name] = spot
        self:Watch(name)
        return true
    end

    -- A spot may carry saved = { read = function(frame), write = function(x, y, frame) }
    -- for an addon that saves the window's current anchor (on mouse-up, hide or
    -- logout): after the fitter moved it, that would record the moved offsets as
    -- the player's choice. While the fitter holds the frame and read gives the
    -- offsets the fitter last wrote, write puts the addon's own default back.
    -- Refresh runs this; a bridge may also call it from a post-hook of the
    -- addon's save function (an addon that saves at logout).
    -- An addon that saves something other than the anchor offsets (GetLeft and
    -- GetTop, GetCenter) gives matches = function(frame) instead of read: true
    -- while the save is what the addon would save of the frame as it stands.
    -- matches wins over read. The default written back is the one of the
    -- candidate (spot or also entry) the frame was fitted from.
    function fitter:KeepSaved(name)
        local spot = self.spots[name]
        local saved = type(spot) == "table" and spot.saved
        local matches = type(saved) == "table" and type(saved.matches) == "function" and saved.matches
        if type(saved) ~= "table" or (not matches and type(saved.read) ~= "function")
            or type(saved.write) ~= "function" then
            return false
        end
        local held, f = stillHeld(self, name)
        if not held then return false end
        local last = self.moved[f]
        if matches then
            local ok, same = Try(self.bridgeId, "matches." .. name, matches, f)
            if not ok or same ~= true then return false end
        else
            local ok, x, y = Try(self.bridgeId, "read." .. name, saved.read, f)
            if not ok or not (Shared.Near(x, last[1]) and Shared.Near(y, last[2])) then return false end
        end
        local found, x0, y0 = pcall(offsetsOf, candidateOf(spot, last), f)
        if not found or x0 == nil then return false end
        if not Try(self.bridgeId, "write." .. name, saved.write, x0, y0, f) then return false end
        self.saves = self.saves + 1
        return true
    end

    function fitter:Refresh()
        for name, spot in pairs(self.spots) do
            self:Watch(name)
            if type(spot) == "table" and spot.saved ~= nil then self:KeepSaved(name) end
        end
    end

    -- True while this fitter holds the frame moved off the addon's default.
    function fitter:Holds(name)
        return holds(self, name)
    end

    -- For diagnostics: forgets nothing.
    function fitter:Count()
        local moved, seen, total = 0, 0, 0
        for name in pairs(self.spots) do
            total = total + 1
            local f = frameOf(self, name)
            if type(f) == "table" then
                seen = seen + 1
                if stillHeld(self, name) then moved = moved + 1 end
            end
        end
        return moved, seen, total
    end

    return fitter
end

-- ---------------------------------------------------------------------
-- Popup stack: an addon's own pooled dialogs <Prefix>1, <Prefix>2, ... whose
-- head sits at one spot on UIParent (TOP 0,-135 like StaticPopup1), the rest
-- under it. nameOf is the prefix or function(i) returning the name.
-- ---------------------------------------------------------------------

function Shared.NewPopupStack(nameOf, spot, max)
    if type(spot) ~= "table" then spot = { "TOP", "TOP", 0, -135 } end
    if type(max) ~= "number" then max = 16 end
    local enabled = type(API.IsPopupRedirectEnabled) == "function" and API.IsPopupRedirectEnabled or nil
    local stack = Shared.NewAnchorFitter({}, enabled)

    local function nameAt(i)
        if type(nameOf) == "string" then return nameOf .. i end
        if type(nameOf) ~= "function" then return nil end
        local ok, name = pcall(nameOf, i)
        return ok and type(name) == "string" and name or nil
    end

    -- Adds every dialog made so far, up to the first gap. Only the one anchored
    -- to UIParent at the spot moves: the rest hang off the one above them.
    function stack:Learn()
        for i = 1, max do
            local name = nameAt(i)
            if name == nil or _G[name] == nil then return end
            if self.spots[name] == nil then
                local copy = {}
                for k, v in pairs(spot) do copy[k] = v end
                copy.refit = true
                self:Add(name, copy)
            end
        end
    end

    local refresh = stack.Refresh
    function stack:Refresh()
        self:Learn()
        refresh(self)
    end

    return stack
end

-- ---------------------------------------------------------------------
-- Rect fitter: frames the addon fills UIParent with (SetAllPoints).
-- frames = { [label] = "GlobalName" or { name = "GlobalName" or get = function,
-- regions = { "key", ... } } }. While spanned such a frame is anchored to the
-- game rectangle instead; when not spanned it gets SetAllPoints(UIParent) back.
-- ---------------------------------------------------------------------

local OWN_TOPLEFT = { "TOPLEFT", "TOPLEFT", 0, 0 }
local OWN_BOTTOMRIGHT = { "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0 }

local function pointIs(frame, i, spot)
    local point, rel, relPoint, x, y = frame:GetPoint(i)
    return point == spot[1] and relPoint == spot[2] and (rel == nil or rel == UIParent)
        and Shared.Near(x, spot[3]) and Shared.Near(y, spot[4])
end

local function hasPoints(frame, a, b)
    if frame:GetNumPoints() ~= 2 then return false end
    return (pointIs(frame, 1, a) and pointIs(frame, 2, b)) or (pointIs(frame, 1, b) and pointIs(frame, 2, a))
end

-- True while the region holds exactly the two anchors of SetAllPoints(target).
local function fills(region, target)
    if region:GetNumPoints() ~= 2 then return false end
    for i = 1, 2 do
        local point, rel, relPoint, x, y = region:GetPoint(i)
        if (point ~= "TOPLEFT" and point ~= "BOTTOMRIGHT") or relPoint ~= point or rel ~= target
            or not Shared.Near(x, 0) or not Shared.Near(y, 0) then return false end
    end
    return true
end

local function rectFrameOf(entry, self, label)
    if type(entry) == "string" then return _G[entry] end
    if type(entry) ~= "table" then return nil end
    if type(entry.get) == "function" then
        local ok, frame = Try(self.bridgeId, "resolve." .. label, entry.get)
        return ok and frame or nil
    end
    return type(entry.name) == "string" and _G[entry.name] or nil
end

local function eachRegion(frame, entry, fn)
    local keys = type(entry) == "table" and entry.regions
    if type(keys) ~= "table" then return end
    for _, key in ipairs(keys) do
        local region = frame[key]
        if type(region) == "table" and type(region.GetPoint) == "function"
            and type(region.SetAllPoints) == "function" then fn(region) end
    end
end

-- A region (the frame's texture) that fills UIParent itself would still cover
-- every monitor: it fills the frame instead while the frame is on the game.
local function regionsToGame(self, frame, entry)
    eachRegion(frame, entry, function(region)
        if fills(region, UIParent) then
            region:ClearAllPoints()
            region:SetAllPoints(frame)
            self.regionsMoved[region] = true
        end
    end)
end

local function regionsToScreen(self, frame, entry)
    eachRegion(frame, entry, function(region)
        if not self.regionsMoved[region] then return end
        self.regionsMoved[region] = nil
        if fills(region, frame) then
            region:ClearAllPoints()
            region:SetAllPoints(UIParent)
        end
    end)
end

-- Returns the frame's state: "game", "screen", "other" (re-anchored by
-- someone else, so forgotten and left alone), "wait" (protected in combat) or
-- "-" (not there).
local function fitRect(self, label)
    local entry = self.entries[label]
    local frame = rectFrameOf(entry, self, label)
    if type(frame) ~= "table" or (frame.IsForbidden and frame:IsForbidden()) then return "-" end
    if self.bridgeId and API.HasBridgeMethods and not API.HasBridgeMethods(self.bridgeId, "rect." .. label,
        frame, "GetPoint", "GetNumPoints", "ClearAllPoints", "SetPoint") then return "-" end
    if type(frame.GetPoint) ~= "function" then return "-" end
    -- A frame made late and fitted as it shows is right on its first frame.
    if not self.watched[frame] and type(frame.HookScript) == "function" then
        self.watched[frame] = true
        if not (frame.IsProtected and frame:IsProtected()) then
            frame:HookScript("OnShow", function() self:Fit(label) end)
        end
    end
    local last = self.given[frame]
    local own = hasPoints(frame, OWN_TOPLEFT, OWN_BOTTOMRIGHT)
    local ours = last ~= nil and hasPoints(frame, { "BOTTOMLEFT", "BOTTOMLEFT", last[1], last[2] },
        { "TOPRIGHT", "BOTTOMLEFT", last[3], last[4] })
    if not (own or ours) then
        self.given[frame] = nil
        return "other"
    end
    local want
    if Shared.IsSpanned() then
        local scale, base = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()
        if type(scale) ~= "number" or scale <= 0 or type(base) ~= "number" or base <= 0 then return "-" end
        local l, b, r, t = Shared.GameRect()
        local k = base / scale
        want = { l * k, b * k, r * k, t * k }
        if ours and Shared.Near(last[1], want[1]) and Shared.Near(last[2], want[2])
            and Shared.Near(last[3], want[3]) and Shared.Near(last[4], want[4]) then
            regionsToGame(self, frame, entry)
            return "game"
        end
    elseif own then
        regionsToScreen(self, frame, entry)
        return "screen"
    end
    if frame.IsProtected and frame:IsProtected() and InCombatLockdown() then return "wait" end
    if not want then
        if Shared.ApplyAnchor then
            if not Shared.ApplyAnchor(self.bridgeId, label, frame,
                {"TOPLEFT", UIParent, "TOPLEFT", 0, 0}, {frame:GetPoint(1)},
                {"BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, 0}, {frame:GetPoint(2)}) then return "error" end
        else
            frame:ClearAllPoints()
            frame:SetAllPoints(UIParent)
        end
        self.fits = self.fits + 1
        self.given[frame] = nil
        regionsToScreen(self, frame, entry)
        return "screen"
    end
    if Shared.ApplyAnchor then
        if not Shared.ApplyAnchor(self.bridgeId, label, frame,
            {"BOTTOMLEFT", UIParent, "BOTTOMLEFT", want[1], want[2]}, {frame:GetPoint(1)},
            {"TOPRIGHT", UIParent, "BOTTOMLEFT", want[3], want[4]}, {frame:GetPoint(2)}) then return "error" end
    else
        frame:ClearAllPoints()
        frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", want[1], want[2])
        frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", want[3], want[4])
    end
    self.fits = self.fits + 1
    self.given[frame] = want
    regionsToGame(self, frame, entry)
    return "game"
end

function Shared.NewRectFitter(frames, bridgeId)
    local rect = { bridgeId = bridgeId, entries = type(frames) == "table" and frames or {}, fits = 0, states = {},
        given = WeakKeys(), regionsMoved = WeakKeys(), watched = WeakKeys() }

    -- Returns the state, "error" when the fit threw.
    function rect:Fit(label)
        if label == nil then return "-" end
        local ok, state = Try(self.bridgeId, "rect." .. label, fitRect, self, label)
        state = ok and state or "error"
        self.states[label] = state
        return state
    end

    function rect:Refresh()
        for label in pairs(self.entries) do self:Fit(label) end
    end

    -- The state from the last fit, "-" before any.
    function rect:State(label)
        return self.states[label] or "-"
    end

    -- "<prefix>Label=game ... <prefix>Fills=<fits>", labels sorted.
    function rect:Describe(prefix)
        prefix = tostring(prefix or "")
        local labels, parts = {}, {}
        for label in pairs(self.entries) do labels[#labels + 1] = label end
        table.sort(labels, function(a, b) return tostring(a) < tostring(b) end)
        for _, label in ipairs(labels) do parts[#parts + 1] = prefix .. tostring(label) .. "=" .. self:State(label) end
        parts[#parts + 1] = prefix .. "Fills=" .. tostring(self.fits)
        return table.concat(parts, " ")
    end

    return rect
end

-- ---------------------------------------------------------------------
-- Pair fitter: spots = { [frameGlobalName] = { { point, relativePoint, x, y },
-- { point, relativePoint, x, y } } }, a frame the addon anchors with exactly
-- two points on UIParent (TOP and BOTTOM for a full-height strip, TOPLEFT and
-- BOTTOMRIGHT with insets). get and refit as on an anchor fitter's spot.
-- ---------------------------------------------------------------------

local function pairSpotOk(s)
    return type(s) == "table" and type(s[1]) == "string" and type(s[2]) == "string"
        and type(s[3]) == "number" and type(s[4]) == "number"
end

local function fitPair(self, name)
    local f, spot = frameOf(self, name), self.spots[name]
    if type(spot) ~= "table" or type(f) ~= "table" or type(f.GetPoint) ~= "function" then return false end
    if not (pairSpotOk(spot[1]) and pairSpotOk(spot[2])) then return false end
    if f.IsForbidden and f:IsForbidden() then return false end
    if self.bridgeId and API.HasBridgeMethods and not API.HasBridgeMethods(self.bridgeId, "pair." .. name,
        f, "GetPoint", "GetNumPoints", "ClearAllPoints", "SetPoint") then return false end
    if f:GetNumPoints() ~= 2 then return false end   -- also the addon's first of its two SetPoints
    -- cur[j]: the frame's offsets for spot[j]. Each anchor must be at its
    -- default or where this fitter last put it (last[j]).
    local last, cur = self.moved[f], {}
    for i = 1, 2 do
        local point, rel, relPoint, x, y = f:GetPoint(i)
        if rel ~= nil and rel ~= UIParent then return false end
        local j
        if point == spot[1][1] and relPoint == spot[1][2] then j = 1
        elseif point == spot[2][1] and relPoint == spot[2][2] then j = 2 end
        if j == nil or cur[j] then return false end
        local atDefault = Shared.Near(x, spot[j][3]) and Shared.Near(y, spot[j][4])
        local atOurs = last ~= nil and Shared.Near(x, last[j][1]) and Shared.Near(y, last[j][2])
        if not (atDefault or atOurs) then return false end
        cur[j] = { x, y }
    end
    local scale, base = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(scale) ~= "number" or not (scale > 0) or type(base) ~= "number" or not (base > 0) then return false end
    local k = base / scale
    local want, there, home = {}, true, true
    for j = 1, 2 do
        local s, dx, dy = spot[j], 0, 0
        if not self.enabled or self.enabled() then dx, dy = Shared.PointDelta(s[2]) end
        want[j] = { s[3] + dx * k, s[4] + dy * k }
        there = there and Shared.Near(cur[j][1], want[j][1]) and Shared.Near(cur[j][2], want[j][2])
        home = home and Shared.Near(want[j][1], s[3]) and Shared.Near(want[j][2], s[4])
    end
    if there then return false end
    if f.IsProtected and f:IsProtected() and InCombatLockdown() then return false end   -- the next Refresh tries again
    if Shared.ApplyAnchor then
        if not Shared.ApplyAnchor(self.bridgeId, name, f,
            {spot[1][1], UIParent, spot[1][2], want[1][1], want[1][2]}, {f:GetPoint(1)},
            {spot[2][1], UIParent, spot[2][2], want[2][1], want[2][2]}, {f:GetPoint(2)}) then return false end
    else
        f:ClearAllPoints()
        f:SetPoint(spot[1][1], UIParent, spot[1][2], want[1][1], want[1][2])
        f:SetPoint(spot[2][1], UIParent, spot[2][2], want[2][1], want[2][2])
    end
    self.moved[f] = not home and want or nil         -- forgotten back at the addon's own default
    self.moves = self.moves + 1
    return true
end

local function pairHeld(self, name)
    local f, spot = frameOf(self, name), self.spots[name]
    local last = type(f) == "table" and self.moved[f]
    if not last or type(spot) ~= "table" or not (pairSpotOk(spot[1]) and pairSpotOk(spot[2])) then
        return false, f
    end
    local ok, still = pcall(hasPoints, f, { spot[1][1], spot[1][2], last[1][1], last[1][2] },
        { spot[2][1], spot[2][2], last[2][1], last[2][2] })
    return (ok and still == true) or false, f
end

function Shared.NewPairFitter(spots, enabled)
    local pair = { spots = type(spots) == "table" and spots or {}, enabled = enabled, moves = 0, refits = 0,
        moved = WeakKeys(), watched = WeakKeys() }

    function pair:Fit(name)
        local outer = self.fitting
        self.fitting = true
        local ok, did = Try(self.bridgeId, "pair." .. tostring(name), fitPair, self, name)
        self.fitting = outer
        return ok and did == true
    end

    -- One OnShow hook, and with refit = true a SetPoint post-hook, as on an
    -- anchor fitter; a half-written pair (one point) is not fitted.
    function pair:Watch(name)
        Try(self.bridgeId, "watch." .. tostring(name), watch, self, name)
        return self:Fit(name)
    end

    function pair:Refresh()
        for name in pairs(self.spots) do self:Watch(name) end
    end

    function pair:Holds(name)
        local held, f = pairHeld(self, name)
        if held then return true end
        if type(f) == "table" then self.moved[f] = nil end
        return false
    end

    function pair:Count()
        local moved, seen, total = 0, 0, 0
        for name in pairs(self.spots) do
            total = total + 1
            local f = frameOf(self, name)
            if type(f) == "table" then
                seen = seen + 1
                if pairHeld(self, name) then moved = moved + 1 end
            end
        end
        return moved, seen, total
    end

    return pair
end

-- ---------------------------------------------------------------------
-- Parent holder: keeps adopted frames off UIParent itself.
-- ---------------------------------------------------------------------

function Shared.NewParentHolder(name)
    local frame = CreateFrame("Frame", name, UIParent)
    frame:SetSize(1, 1)
    frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
    local adopted = WeakKeys()
    local holder = { frame = frame, taken = 0 }

    function holder:Adopt(icon)
        if type(icon) ~= "table" or adopted[icon] then return false end
        if type(icon.SetParent) ~= "function" or type(icon.GetParent) ~= "function" then return false end
        adopted[icon] = true
        self.taken = self.taken + 1
        hooksecurefunc(icon, "SetParent", function(frame, parent)
            if parent == UIParent then frame:SetParent(holder.frame) end
        end)
        if icon:GetParent() == UIParent then icon:SetParent(holder.frame) end
        return true
    end

    return holder
end

-- ---------------------------------------------------------------------
-- Hooks
-- ---------------------------------------------------------------------

-- owner -> { [method .. "\0" .. key] = true }; _G stands for global functions.
local hooked = WeakKeys()

-- Post-hooks owner[method] (a global function when owner is nil) at most once
-- per owner, method and key. key names the caller; one that must hook again
-- after a library upgrade puts the library's version in it ("LibWindow:" .. minor).
-- It never compares owner[method] with a remembered function: two bridges doing
-- that on the same function re-hook each other forever, since each hook
-- replaces the function the other remembered. fn gets the hooked function's
-- arguments and runs inside pcall. False while owner or method is not there yet.
function Shared.HookOnce(owner, method, key, fn)
    if type(method) ~= "string" or method == "" or type(key) ~= "string" or key == ""
        or type(fn) ~= "function" or type(hooksecurefunc) ~= "function" then return false end
    local target = owner == nil and _G or owner
    if type(target) ~= "table" or type(target[method]) ~= "function" then return false end
    local done = hooked[target]
    if not done then
        done = {}
        hooked[target] = done
    end
    local slot = method .. "\0" .. key
    if done[slot] then return true end
    local id = key:match("^Offhand:([^:]+)") or key:match("^[^:]+")
    local operation = "hook." .. method
    local hook = function(...) Try(id, operation, fn, ...) end
    local ok
    if owner == nil then
        ok = Try(id, "install." .. method, hooksecurefunc, method, hook)
    else
        ok = Try(id, "install." .. method, hooksecurefunc, target, method, hook)
    end
    if not ok then return false end
    done[slot] = true
    return true
end

-- ---------------------------------------------------------------------
-- Registration and diagnostics
-- ---------------------------------------------------------------------

-- addons: the addon folders the bridge covers besides its id (bridge.addons),
-- so Find Addon Windows lists its default anchors under those folders.
function Shared.Register(id, bridge, fitter, addons)
    if type(bridge) ~= "table" then return false, "bridge" end
    if type(addons) == "table" and bridge.addons == nil then bridge.addons = addons end
    bridge.contract = API.BRIDGE_CONTRACT
    if fitter then
        fitter.bridgeId = id
        bridge.defaultAnchors = fitter.spots
        -- Read the current anchor for the browser without changing ownership.
        function bridge:IsDefaultOnMainhand(name)
            local ok, held = Try(id, "held." .. tostring(name), stillHeld, fitter, name)
            return ok and held == true
        end
    end
    local ok, why = API.RegisterBridge(id, bridge)
    if ok and type(API.RegisterGeometryCallback) == "function" and type(bridge.Refresh) == "function" then
        API.RegisterGeometryCallback(bridge, function()
            Shared.Refresh(bridge, "geometry")
            return true
        end)
    end
    return ok, why
end

function Shared.Refresh(bridge, reason)
    if API.RefreshBridge and bridge.id then return API.RefreshBridge(bridge.id, reason) end
    return pcall(bridge.Refresh, bridge, reason)
end

function Shared.Start(id, bridge, fitter, addons)
    local ok, why = Shared.Register(id, bridge, fitter, addons)
    if ok then Shared.Refresh(bridge, "load") end
    return ok, why
end

-- Extra fitters can refresh before registration or outside the main
-- callback. Keep those observations under the owning integration too.
function Shared.NewOwnedFitter(id, spots, enabled)
    local fitter = Shared.NewAnchorFitter(spots, enabled)
    fitter.bridgeId = id
    return fitter
end

function Shared.Describe(label, fitter)
    local moved, _, total = fitter:Count()
    return string.format("%s=%d/%d", tostring(label), moved, total)
end
