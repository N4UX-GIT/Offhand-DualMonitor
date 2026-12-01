-- Shortest Path Forever bridge (built into Offhand).
-- With Offhand, UIParent spans every monitor, and Shortest Path Forever places three frames by
-- UIParent's centre, which is then the seam between monitors:
-- - the farming tour window ShortestPathForeverFarming (UI/Farming.lua: SetPoint("CENTER")),
-- - the journey stops editor ShortestPathForeverJourneyStops (UI/JourneyStops.lua: SetPoint("CENTER")),
-- - the destination pin ShortestPathForeverDestinationPin (UI/DestinationPin.lua), which marks the
--   heading to the goal on a ring round the character: SPF sets it at CENTER -> UIParent CENTER plus
--   the ring offset every time the heading or distance changes.
-- This file moves both windows to the same spot of the game rectangle while they still sit at SPF's
-- default (or where this file last put them); SPF saves no spot for them. It hooks the pin's
-- SetPoint: each CENTER offset SPF sets is shifted by the distance from UIParent's centre to the game
-- rectangle's centre, so the ring stays round the character. SPF's own offsets are kept, and a
-- geometry change re-places the pin from them.
-- Left alone on purpose: the travel arrow and the compass, whose stock place is worked out from
-- UIParent:GetWidth() and the quest tracker in a function of SPF's private namespace (UI/Mover.lua
-- Mover.Stock), the secure cast button that copies a prompt's spot (UI/CastButton.lua), the hidden
-- binding buttons, the options (Blizzard Settings), and windows the player dragged.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("ShortestPathForever") then return end

local fitter = Shared.NewAnchorFitter({
    ShortestPathForeverFarming = { "CENTER", "CENTER", 0, 0 },          -- UI/Farming.lua
    ShortestPathForeverJourneyStops = { "CENTER", "CENTER", 0, 0 },     -- UI/JourneyStops.lua
})
local bridge = {}

-- ---------------------------------------------------------------------
-- The destination pin: SPF's ring offset from UIParent's centre, shifted
-- to the game rectangle's centre.
-- ---------------------------------------------------------------------

local PIN = "ShortestPathForeverDestinationPin"
local hookedPin, raw, busy = nil, nil, false
local shifts = 0

-- Puts the pin at SPF's offsets x, y from the game rectangle's centre, unless it is there already.
local function place(pin, x, y)
    local scale, base = pin:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(scale) ~= "number" or scale <= 0 or type(base) ~= "number" or base <= 0 then return end
    local dx, dy = Shared.PointDelta("CENTER")
    local k = base / scale
    local nx, ny = x + dx * k, y + dy * k
    if pin:GetNumPoints() == 1 then
        local point, rel, relPoint, cx, cy = pin:GetPoint(1)
        if point == "CENTER" and relPoint == "CENTER" and (rel == nil or rel == UIParent)
            and Shared.Near(cx, nx) and Shared.Near(cy, ny) then return end
    end
    busy = true
    local ok = pcall(pin.SetPoint, pin, "CENTER", UIParent, "CENTER", nx, ny)
    busy = false
    if ok and not (Shared.Near(nx, x) and Shared.Near(ny, y)) then shifts = shifts + 1 end
end

local function onSetPoint(pin, point, rel, relPoint, x, y)
    if busy then return end
    if point ~= "CENTER" or rel ~= UIParent or relPoint ~= "CENTER" or type(x) ~= "number" or type(y) ~= "number" then
        raw = nil
        return
    end
    raw = { x, y }
    place(pin, x, y)
end

local function hookPin()
    local pin = _G[PIN]
    if type(pin) ~= "table" or pin == hookedPin or type(pin.SetPoint) ~= "function" then return end
    if pin.IsForbidden and pin:IsForbidden() then return end
    hooksecurefunc(pin, "SetPoint", function(...) pcall(onSetPoint, ...) end)
    hookedPin = pin
    if pin:GetNumPoints() == 1 then                  -- the spot SPF set before the hook
        local point, rel, relPoint, x, y = pin:GetPoint(1)
        onSetPoint(pin, point, rel or UIParent, relPoint, x, y)
    end
end

-- ---------------------------------------------------------------------

function bridge:Refresh(reason)
    fitter:Refresh()
    pcall(hookPin)
    if reason ~= "tick" and hookedPin and raw then pcall(place, hookedPin, raw[1], raw[2]) end
end

function bridge:GetDiagnostics()
    return Shared.Describe("ShortestPathForeverAnchors", fitter) .. " ShortestPathForeverPin=" .. tostring(shifts)
end

if Shared.Register("ShortestPathForever", bridge, fitter) then bridge:Refresh("load") end
