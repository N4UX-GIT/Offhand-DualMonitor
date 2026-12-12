-- DandersMover bridge (built into Offhand). Read from source only, never run in a live client.
-- DandersMover (shipped with DandersFrames and also on its own) draws the chrome of a mover
-- session (/mover, /df unlock) on UIParent's top centre and centre, which with Offhand is the
-- seam between monitors:
-- - the top strip DandersMoverLegend (Proxy.lua buildLegend and legendApply: TOP -> UIParent TOP
--   0, -PAD + t * (height + PAD + 4), PAD = UI.Space.section, t = frame.dodgeT, 0 at rest; set
--   again on every show and on every frame of a dodge) and its collapsed tab
--   DandersMoverLegendTab (Proxy.lua buildStripTab: TOP 0,0),
-- - the settings window DandersMoverSettings (Settings.lua: CENTER 0,0, drag not saved),
-- - the DandersUI popup DFPopupFrame (Libs/DandersUI Popup.lua: CENTER again on every show; the
--   save prompt of Session.lua).
-- This file moves each of them to the same spot of the game rectangle while it still sits at the
-- addon's default (or where this file last put it), and post-hooks Proxy:ShowLegend so the strip
-- is fitted on its first frame.
-- Left alone: the full-screen canvases DandersMoverUnlockFrame, DandersMoverDim and
-- DandersMoverGrid (Proxy.lua, Grid.lua: SetAllPoints(UIParent); the grid lines and the proxies
-- are placed in whole-UIParent coordinates, so fitting them would misalign the grid); proxies,
-- snap zones, the link plate and panels (they follow the measured elements); the undo toast
-- (hangs under the strip); and the screen-centre snapping, clamps and "Center" verb
-- (Session.lua), which keep meaning the whole span. The strip's dodge measures its home at
-- UIParent's top centre (Proxy.lua UpdateLegendDodge), not where this file put it.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("DandersMover") then return end

local function addon()                               -- Core.lua: _G.DandersMover = NS
    local ns = _G.DandersMover
    return type(ns) == "table" and ns or nil
end

-- Proxy.lua legendApply: TOP 0, -PAD + t * (height + PAD + 4).
local function legendDefault(f)
    local ns = addon()
    local ui = ns and ns.UI
    local space = type(ui) == "table" and ui.Space
    local pad = type(space) == "table" and tonumber(space.section) or 10
    local t = tonumber(f.dodgeT) or 0
    local h = f:GetHeight() or 0
    return 0, -pad + t * (h + pad + 4)
end

local spots = {
    DandersMoverSettings = { "CENTER", "CENTER", 0, 0 },                                -- Settings.lua build
    DandersMoverLegend = { "TOP", "TOP", default = legendDefault, refit = true },       -- Proxy.lua buildLegend, legendApply
    DandersMoverLegendTab = { "TOP", "TOP", 0, 0 },                                     -- Proxy.lua buildStripTab
}
-- Both packages embed the same DandersUI library. The Frames bridge owns its popup
-- when both packages load through the Forever manifest's optional dependencies.
if not Shared.IsLoaded("DandersFrames") then
    spots.DFPopupFrame = { "CENTER", "CENTER", 0, 0, refit = true }
end
local fitter = Shared.NewAnchorFitter(spots)
local bridge = {}

local function hookLegend()
    local ns = addon()
    local proxy = ns and ns.Proxy
    if type(proxy) ~= "table" then return end
    Shared.HookOnce(proxy, "ShowLegend", "DandersMover", function() fitter:Refresh() end)
end

function bridge:Refresh(reason)
    pcall(hookLegend)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("DandersMoverAnchors", fitter)
end

if Shared.Register("DandersMover", bridge, fitter) then bridge:Refresh("load") end
