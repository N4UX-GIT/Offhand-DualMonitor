-- ForeverAuras bridge (built into Offhand).
-- ForeverAuras (a WeakAuras fork) parents and anchors every display set to
-- "Screen" to one full-screen frame, WeakAurasFrame, which it fills UIParent
-- with (ForeverAuras.lua). With Offhand spanning UIParent across monitors, a
-- display placed at the screen centre lands on the seam between them and one
-- placed at a screen corner lands on a far monitor. While Offhand is spanned
-- this file anchors WeakAurasFrame to the game rectangle instead, so every
-- such display keeps its offsets but measures them from the game monitor; when
-- not spanned it gets ForeverAuras' own SetAllPoints(UIParent) back. The
-- client-saving notice (ClientSaveWarning.lua) fills UIParent the same way and
-- is handled the same way, so its centred panel shows on the game monitor.
-- Neither is touched while something else has re-anchored it, nor in combat
-- while a protected frame hangs off it.
--
-- The options window opens at a spot ForeverAuras works out from the screen
-- width (TOP at half of GetScreenWidth(), OptionsFrame.lua), the seam. While it
-- is still exactly there (or where this file put it) it is moved to the top
-- centre of the game rectangle. The profiling window and report
-- (Profiling.xml, Profiling.lua) default to UIParent's centre and are fitted
-- the usual way. Displays anchored to UIParent itself ("UIParent" anchor), the
-- mouse and personal resource anchors, the minimap tooltip side and the
-- mover's centre lines are left alone. Dragged windows are left alone.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("ForeverAuras") then return end

-- frame name -> { point, relativePoint, x, y }: ForeverAuras' own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    WeakAurasProfilingFrame = { "CENTER", "CENTER", 0, 0 },    -- Profiling.xml (and its title bar's OnShow)
    WeakAurasProfilingReport = { "CENTER", "CENTER", 0, 0 },   -- Profiling.lua, while the profiling window is closed
})
local bridge = {}

-- ---------------------------------------------------------------------
-- Full-screen frames: the display parent and the client-saving notice
-- ---------------------------------------------------------------------

local FILLERS = { Region = "WeakAurasFrame", Notice = "ForeverAurasClientSaveNotice" }   -- ForeverAuras.lua, ClientSaveWarning.lua
local given = setmetatable({}, { __mode = "k" })   -- frame -> { left, bottom, right, top } this file gave it
local states = {}
local filled = 0

local function pointIs(frame, i, spot)
    local point, rel, relPoint, x, y = frame:GetPoint(i)
    return point == spot[1] and relPoint == spot[2] and (rel == nil or rel == UIParent)
        and Shared.Near(x, spot[3]) and Shared.Near(y, spot[4])
end

local function hasPoints(frame, a, b)
    if frame:GetNumPoints() ~= 2 then return false end
    return (pointIs(frame, 1, a) and pointIs(frame, 2, b)) or (pointIs(frame, 1, b) and pointIs(frame, 2, a))
end

local OWN_TOPLEFT = { "TOPLEFT", "TOPLEFT", 0, 0 }
local OWN_BOTTOMRIGHT = { "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0 }

-- Returns the frame's state: "game", "screen", "other" (re-anchored by
-- someone else), "wait" (protected in combat) or "-" (not there).
local function fill(name)
    local frame = _G[name]
    if type(frame) ~= "table" or type(frame.GetPoint) ~= "function" then return "-" end
    if frame.IsForbidden and frame:IsForbidden() then return "-" end
    local last = given[frame]
    local own = hasPoints(frame, OWN_TOPLEFT, OWN_BOTTOMRIGHT)
    local ours = last ~= nil and hasPoints(frame, { "BOTTOMLEFT", "BOTTOMLEFT", last[1], last[2] },
        { "TOPRIGHT", "BOTTOMLEFT", last[3], last[4] })
    if not (own or ours) then
        given[frame] = nil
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
            and Shared.Near(last[3], want[3]) and Shared.Near(last[4], want[4]) then return "game" end
    elseif own then
        return "screen"
    end
    if frame.IsProtected and frame:IsProtected() and InCombatLockdown() then return "wait" end
    frame:ClearAllPoints()
    filled = filled + 1
    if not want then
        frame:SetAllPoints(UIParent)
        given[frame] = nil
        return "screen"
    end
    frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", want[1], want[2])
    frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", want[3], want[4])
    given[frame] = want
    return "game"
end

-- ---------------------------------------------------------------------
-- Options window: TOP -> UIParent BOTTOMLEFT at half the screen width
-- ---------------------------------------------------------------------

local OPTIONS_DROP = 665 / 2   -- OptionsFrame.lua: yOffset = GetScreenHeight() - defaultHeight / 2
local optionsGiven
local optionsHooked = false
local optionsMoves = 0

local function fitOptions()
    local f = _G.ForeverAurasOptions
    if type(f) ~= "table" or type(f.GetPoint) ~= "function" then return false end
    if f.IsForbidden and f:IsForbidden() then return false end
    if not optionsHooked and type(f.HookScript) == "function" then
        optionsHooked = true
        f:HookScript("OnShow", function() pcall(fitOptions) end)
    end
    if f:GetNumPoints() ~= 1 then return false end
    local point, rel, relPoint, x, y = f:GetPoint(1)
    if point ~= "TOP" or relPoint ~= "BOTTOMLEFT" or (rel ~= nil and rel ~= UIParent) then return false end
    local l, _, r, t, sw, sh = Shared.GameRect()
    local x0, y0 = sw / 2, sh - OPTIONS_DROP
    local atDefault = Shared.Near(x, x0) and Shared.Near(y, y0)
    local atOurs = optionsGiven ~= nil and Shared.Near(x, optionsGiven[1]) and Shared.Near(y, optionsGiven[2])
    if not (atDefault or atOurs) then
        optionsGiven = nil
        return false
    end
    local scale, base = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(scale) ~= "number" or scale <= 0 or type(base) ~= "number" or base <= 0 then return false end
    local k = base / scale
    local nx, ny = x0 + ((l + r) / 2 - sw / 2) * k, y0 + (t - sh) * k
    if Shared.Near(x, nx) and Shared.Near(y, ny) then return false end
    f:ClearAllPoints()
    f:SetPoint("TOP", UIParent, "BOTTOMLEFT", nx, ny)
    if Shared.Near(nx, x0) and Shared.Near(ny, y0) then
        optionsGiven = nil
    else
        optionsGiven = { nx, ny }
    end
    optionsMoves = optionsMoves + 1
    return true
end

function bridge:Refresh(reason)
    fitter:Refresh()
    for label, name in pairs(FILLERS) do
        local ok, state = pcall(fill, name)
        states[label] = ok and state or "error"
    end
    pcall(fitOptions)
end

function bridge:GetDiagnostics()
    return Shared.Describe("ForeverAurasAnchors", fitter)
        .. " ForeverAurasRegion=" .. tostring(states.Region or "-")
        .. " ForeverAurasNotice=" .. tostring(states.Notice or "-")
        .. " ForeverAurasFills=" .. tostring(filled)
        .. " ForeverAurasOptions=" .. (optionsGiven and "game" or "-") .. "/" .. tostring(optionsMoves)
end

if Shared.Register("ForeverAuras", bridge, fitter) then bridge:Refresh("load") end
