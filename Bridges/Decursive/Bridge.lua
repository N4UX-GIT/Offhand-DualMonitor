-- Decursive bridge (built into Offhand).
-- With Offhand, UIParent spans every monitor. Decursive works its first-run
-- spots out from the whole UIParent and saves them in its profile:
-- - D:PlaceLL (Decursive.lua) puts the live-list bar DecursiveMainBar with its
--   left edge at half the screen width (MainBarX), so the bar lands just past
--   the seam, on the far monitor,
-- - MicroUnitF:Place (Dcr_DebuffsFrame.lua) puts the micro-unit frames
--   DcrMUFsContainer at three quarters of the screen width (and the screen
--   height minus a fifth of its width), on the far monitor.
-- Decursive anchors each frame from those saved values and writes them again
-- from the frame's rectangle (D:SaveLLPos on every mouse-up on the bar and on a
-- scale change, MicroUnitF:SavePos after a drag and on two layout options), and
-- MicroUnitF:Place adds its own on-screen and stick-to-right offsets, so the
-- frames are not moved behind Decursive's back: the saved values are rewritten.
-- While a saved spot is still exactly that first-run spot of the spanned screen,
-- this file rewrites it as the same spot of the game rectangle ("repairs") and
-- remembers, in Offhand's profile, what it wrote. While the saved spot still
-- equals that write, each refresh keeps it the first-run spot of the current
-- geometry: of the game rectangle while spanned (it follows a moved game), of
-- the whole screen while not (Decursive's own first-run spot, so the end of the
-- span or a smaller UIParent leaves the frame on screen). After a write
-- Decursive places the frame again, unless "/dcrreset" centred it. A saved spot
-- that no longer equals the last write (a drag) is left alone. Never in combat.
-- The list windows (Dcr_lists.xml), the memorial window (Dcr_opt.lua) and the
-- "/dcrreset" spots of the bar, micro-unit frames and lists (D:ResetWindow) are
-- centred on UIParent; each is moved to the centre of the game rectangle while
-- it is still there (or where this file last put it). The micro-unit frames
-- hold secure buttons, so they are only looked at out of combat.
-- Left alone on purpose: dragged frames, the on-screen checks against the
-- whole spanned screen in MicroUnitF:Place and D:PlaceLL, DecursiveAnchor (hangs
-- off UIErrorsFrame), the help tooltip (LibQTip, UIParent's bottom-right),
-- AceConfigDialog, LibDBIcon.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Decursive") then return end

-- Decursive's AceAddon object: DecursiveRootTable.Dcr (Dcr_DIAG.lua, DCR_init.lua).
local function dcr()
    local root = _G.DecursiveRootTable
    local d = type(root) == "table" and root.Dcr
    if type(d) == "table" then return d end
    return nil
end

local function outOfCombat(name)
    return function()
        if InCombatLockdown() then return nil end   -- secure micro-unit buttons inside
        return _G[name]
    end
end

local function global(name)
    return function() return _G[name] end
end

local fitter = Shared.NewAnchorFitter({
    DecursivePriorityListFrame = { "CENTER", "CENTER", -85, 0 },        -- Dcr_lists.xml
    DecursiveSkipListFrame = { "CENTER", "CENTER", 85, 0 },             -- Dcr_lists.xml
    DecursivePopulateListFrame = { "CENTER", "CENTER", 0, 305 },        -- Dcr_lists.xml
    DecursiveMainBar = { "CENTER", "CENTER", 0, 0 },                    -- Decursive.lua ResetWindow
    DcrMUFsContainer = { "CENTER", "CENTER", 0, 0, get = outOfCombat("DcrMUFsContainer") },   -- Decursive.lua ResetWindow
    ["Decursive memorial"] = { "CENTER", "CENTER", 0, 0, get = function()   -- Dcr_opt.lua
        local d = dcr()
        return d and d.MemoriumFrame or nil
    end },
})

-- D:ResetWindow (Decursive.lua) centres the list windows at 0,0 instead of their XML spots. A
-- second fitter, so each fitter remembers its own spot for the same window.
local resetFitter = Shared.NewAnchorFitter({
    ["DecursivePriorityListFrame reset"] = { "CENTER", "CENTER", 0, 0, get = global("DecursivePriorityListFrame") },
    ["DecursiveSkipListFrame reset"] = { "CENTER", "CENTER", 0, 0, get = global("DecursiveSkipListFrame") },
    ["DecursivePopulateListFrame reset"] = { "CENTER", "CENTER", 0, 0, get = global("DecursivePopulateListFrame") },
})
-- { [x key] = { x, y } }: the saved spots this file last wrote, by Decursive's profile key.
local setting = "decursiveFirstRunWrites"
local bridge = { data = { settings = { [setting] = { store = "profile" } } } }

-- ---------------------------------------------------------------------
-- First-run spots saved from the whole spanned screen
-- ---------------------------------------------------------------------

local repairs = 0

-- Decursive.lua D:PlaceLL, first run: x = W * S / 2, y = -(H * S) / 8 (TOPLEFT from UIParent's top).
local function barSpot(l, b, r, t, h, s)
    return (l + r) / 2 * s, (t - h) * s - (t - b) * s / 8
end

-- Dcr_DebuffsFrame.lua MicroUnitF:Place, first run: x = W * S - W * S / 4, y = H * S - W * S / 5
-- (BOTTOMLEFT from UIParent's bottom-left).
local function mufSpot(l, b, r, t, h, s)
    return (l + (r - l) * 3 / 4) * s, t * s - (r - l) * s / 5
end

-- Keeps a saved spot this file wrote (or the spanned screen's first-run spot) the first-run
-- spot of the current geometry; true when it wrote. The write is only made once it is recorded.
local function repair(profile, writes, keyX, keyY, spot)
    local x, y = profile[keyX], profile[keyY]
    if type(x) ~= "number" or type(y) ~= "number" then return false end
    local s = UIParent:GetEffectiveScale()
    if type(s) ~= "number" or s <= 0 then return false end
    local l, b, r, t, sw, sh = Shared.GameRect()
    local spanned = Shared.IsSpanned()
    local last = writes[keyX]
    local ours = type(last) == "table" and Shared.Near(x, last[1]) and Shared.Near(y, last[2])
    if not ours then
        local seamX, seamY = spot(0, 0, sw, sh, sh, s)
        if not (spanned and Shared.Near(x, seamX) and Shared.Near(y, seamY)) then return false end
    end
    local wantX, wantY = spot(l, b, r, t, sh, s)   -- the whole screen while not spanned
    if Shared.Near(x, wantX) and Shared.Near(y, wantY) then return false end
    writes[keyX] = { wantX, wantY }
    if not API.SetBridgeSetting("Decursive", setting, writes) then return false end
    profile[keyX], profile[keyY] = wantX, wantY
    repairs = repairs + 1
    return true
end

-- True while the frame holds the one anchor Decursive's placement gives it (not "/dcrreset"'s
-- centre, not a drag's).
local function placed(f, point)
    if type(f) ~= "table" or type(f.GetPoint) ~= "function" or f:GetNumPoints() ~= 1 then return false end
    local p, rel, relPoint = f:GetPoint(1)
    return p == point and relPoint == point and (rel == nil or rel == UIParent)
end

local function repairFirstRun()
    if InCombatLockdown() then return end
    local d = dcr()
    local profile = d and d.profile
    if type(profile) ~= "table" then return end
    local writes = API.GetBridgeSetting("Decursive", setting)
    if type(writes) ~= "table" then writes = {} end
    if repair(profile, writes, "MainBarX", "MainBarY", barSpot) and type(d.PlaceLL) == "function"
        and placed(_G.DecursiveMainBar, "TOPLEFT") then
        pcall(d.PlaceLL, d)
    end
    local muf = d.MicroUnitF
    if repair(profile, writes, "DebuffsFrameContainer_x", "DebuffsFrameContainer_y", mufSpot)
        and type(muf) == "table" and type(muf.Place) == "function" and placed(muf.Frame, "BOTTOMLEFT") then
        pcall(muf.Place, muf)
    end
end

-- ---------------------------------------------------------------------
-- Bridge
-- ---------------------------------------------------------------------

function bridge:Refresh(reason)
    pcall(repairFirstRun)
    fitter:Refresh()
    resetFitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("DecursiveAnchors", fitter) .. " " .. Shared.Describe("DecursiveResets", resetFitter)
        .. " DecursiveRepairs=" .. tostring(repairs)
end

if Shared.Register("Decursive", bridge, fitter) then bridge:Refresh("load") end
