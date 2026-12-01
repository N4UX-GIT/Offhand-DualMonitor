-- Decursive bridge (built into Offhand).
-- With Offhand, UIParent spans every monitor. Decursive works its first-run
-- spots out from the whole UIParent and saves them in its profile:
-- - D:PlaceLL (Decursive.lua) puts the live-list bar DecursiveMainBar with its
--   left edge at half the screen width (MainBarX), so the bar lands just past
--   the seam, on the far monitor,
-- - MicroUnitF:Place (Dcr_DebuffsFrame.lua) puts the micro-unit frames
--   DcrMUFsContainer at three quarters of the screen width (and the screen
--   height minus a fifth of its width), on the far monitor.
-- While a saved spot is still exactly that first-run spot of the spanned screen,
-- this file saves the default within a single game display and lets
-- Decursive place the frame again. Only the live anchor gets the monitor offset. It never repairs in combat or
-- while not spanned.
-- The list windows (Dcr_lists.xml), the memorial window (Dcr_opt.lua) and the
-- "/dcrreset" spots of the bar, micro-unit frames and lists (D:ResetWindow) are
-- centred on UIParent; each is moved to the centre of the game rectangle while
-- it is still there (or where this file last put it). The micro-unit frames
-- hold secure buttons, so they are only looked at out of combat.
-- Left alone on purpose: dragged frames, custom positions after the game
-- rectangle moves, the on-screen checks against the whole spanned screen in
-- MicroUnitF:Place and D:PlaceLL, DecursiveAnchor (hangs off UIErrorsFrame), the
-- help tooltip (LibQTip, UIParent's bottom-right), AceConfigDialog, LibDBIcon.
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
local bridge = {}

-- ---------------------------------------------------------------------
-- First-run spots saved from the whole spanned screen
-- ---------------------------------------------------------------------

local repairs = 0

-- Decursive.lua D:PlaceLL, first run: x = W * S / 2, y = -(H * S) / 8 (TOPLEFT from UIParent's top).
local function barSpot(width, height, scale)
    return width * scale / 2, -height * scale / 8
end

-- Dcr_DebuffsFrame.lua MicroUnitF:Place, first run: x = W * S - W * S / 4, y = H * S - W * S / 5
-- (BOTTOMLEFT from UIParent's bottom-left).
local function mufSpot(width, height, scale)
    return width * scale * 3 / 4, (height - width / 5) * scale
end

-- Rewrites a saved spot that equals the spanned screen's first-run spot; true when it did.
local function repair(profile, keyX, keyY, spot)
    local x, y = profile[keyX], profile[keyY]
    if type(x) ~= "number" or type(y) ~= "number" then return false end
    local s = UIParent:GetEffectiveScale()
    if type(s) ~= "number" or s <= 0 then return false end
    local l, b, r, t, sw, sh = Shared.GameRect()
    local seamX, seamY = spot(sw, sh, s)
    if not Shared.Near(x, seamX) or not Shared.Near(y, seamY) then return false end
    local w, h = r - l, t - b
    local nx, ny = spot(w, h, s)
    if Shared.Near(x, nx) and Shared.Near(y, ny) then return false end
    profile[keyX], profile[keyY] = nx, ny
    repairs = repairs + 1
    return true
end

-- Decursive stores pixels and anchors in frame units. Translate the two
-- vendor defaults from Mainhand-local coordinates only while they match.
local function localDefault(keyX, keyY, spot)
    return function(frame)
        local d = dcr()
        local profile = d and d.profile
        if type(profile) ~= "table" then return end
        local x, y = profile[keyX], profile[keyY]
        if type(x) ~= "number" or type(y) ~= "number" then return end
        local l, b, r, t, sw, sh = Shared.GameRect()
        if l > 0 or b > 0 or r < sw or t < sh then
            local nx, ny = spot(r - l, t - b, UIParent:GetEffectiveScale())
            if not Shared.Near(x, nx) or not Shared.Near(y, ny) then return end
        end
        local scale = frame:GetEffectiveScale()
        return x / scale, y / scale
    end
end

local firstRun = Shared.NewAnchorFitter({
    DecursiveMainBar = { "TOPLEFT", "TOPLEFT", get = outOfCombat("DecursiveMainBar"),
        default = localDefault("MainBarX", "MainBarY", barSpot) },
    DcrMUFsContainer = { "BOTTOMLEFT", "BOTTOMLEFT", get = outOfCombat("DcrMUFsContainer"),
        default = localDefault("DebuffsFrameContainer_x", "DebuffsFrameContainer_y", mufSpot) },
})

local function repairFirstRun()
    if InCombatLockdown() or not Shared.IsSpanned() then return end
    local d = dcr()
    local profile = d and d.profile
    if type(profile) ~= "table" then return end
    if repair(profile, "MainBarX", "MainBarY", barSpot) and type(d.PlaceLL) == "function" then
        pcall(d.PlaceLL, d)
    end
    local muf = d.MicroUnitF
    if repair(profile, "DebuffsFrameContainer_x", "DebuffsFrameContainer_y", mufSpot)
        and type(muf) == "table" and type(muf.Place) == "function" then
        pcall(muf.Place, muf)
    end
end

-- ---------------------------------------------------------------------
-- Bridge
-- ---------------------------------------------------------------------

function bridge:Refresh(reason)
    pcall(repairFirstRun)
    firstRun:Refresh()
    fitter:Refresh()
    resetFitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("DecursiveAnchors", fitter) .. " " .. Shared.Describe("DecursiveResets", resetFitter)
        .. " DecursiveRepairs=" .. tostring(repairs)
end

if Shared.Register("Decursive", bridge, fitter) then bridge:Refresh("load") end
