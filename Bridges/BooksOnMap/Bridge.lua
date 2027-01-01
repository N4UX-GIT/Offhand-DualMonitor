-- Books on map (Forever) bridge (built into Offhand).
-- Books on map opens its toast, its route card and its windows on UIParent's top or centre,
-- which with Offhand is the seam between monitors:
-- - the toast BooksOnMapForeverToast (modules/Toast.lua create: TOP 0,-150),
-- - the route tracker card BooksOnMapForeverRoute (modules/Route.lua createTracker: TOP 0,-120
--   unless BooksOnMapForeverDB.routePos holds a dragged spot),
-- - the main window BooksOnMapForeverOptions (modules/Options.lua: CENTER 0,0), the welcome
--   window BooksOnMapForeverWelcome (modules/Welcome.lua: CENTER 0,0) and the what's new window
--   BooksOnMapForeverWhatsNew (modules/WhatsNew.lua: CENTER 0,40),
-- - the exploration guide card BooksOnMapForeverExploreGuide (modules/Exploration.lua
--   createGuide: TOP 0,-230 unless BooksOnMapForeverDB.explorePos holds a dragged spot),
-- - the confirmation window BooksOnMapForeverConfirm (modules/Options.lua confirm: CENTER 0,60),
-- - the first-run intro BooksOnMapForeverIntro (modules/Intro.lua ShowIntro: CENTER 0,0, set again
--   on every open and on each step of the closing tween).
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it).
-- The toast, the guide card and the four windows slide in on every open: S.AnimateOpen
-- (Core/Skin.lua, from an OnShow hook of every S.Window, from modules/Toast.lua play and from
-- modules/Exploration.lua startGuide) keeps the frame's first anchor
-- in frame.home = { point, relativeTo, relativePoint, x, y } and tweens the frame to it, and
-- S.AnimateClose ends there too. Left as it is, frame.home would take each frame back to the
-- addon's default on every open. While the shared fitter holds such a frame (and it is at rest,
-- not mid-tween), this file writes the fitter's offsets into frame.home, in place (a running
-- tween reads that table); when the fitter has put the frame back at the default, it writes
-- the default back. A frame.home with another anchor or other offsets is the player's: the
-- drag handler (Core/Skin.lua S.Draggable) replaces it, and this file then leaves it alone.
-- Left alone: a frame the player dragged, and a route card or guide card restored from its
-- saved spot; the action menu at the cursor and its invisible full-screen click catcher; the side
-- panels (children of the main window: modules/SideTabs.lua); the dropdown menu and its
-- invisible full-screen click catcher (closure locals, Core/Skin.lua); the Settings category
-- panel; map and minimap pins, the world map button and its tooltip.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Books_on_map_Forever") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    BooksOnMapForeverToast = { "TOP", "TOP", 0, -150 },           -- modules/Toast.lua create
    BooksOnMapForeverRoute = { "TOP", "TOP", 0, -120 },           -- modules/Route.lua createTracker (no routePos)
    BooksOnMapForeverOptions = { "CENTER", "CENTER", 0, 0 },      -- modules/Options.lua create
    BooksOnMapForeverWelcome = { "CENTER", "CENTER", 0, 0 },      -- modules/Welcome.lua create
    BooksOnMapForeverWhatsNew = { "CENTER", "CENTER", 0, 40 },    -- modules/WhatsNew.lua create
    BooksOnMapForeverExploreGuide = { "TOP", "TOP", 0, -230 },    -- modules/Exploration.lua createGuide (no explorePos)
    BooksOnMapForeverConfirm = { "CENTER", "CENTER", 0, 60 },     -- modules/Options.lua confirm
})
-- The 3.0 intro is created lazily. Its final tween keeps resetting the anchor
-- to UIParent centre when both windows have the same centre. Refit only that
-- exact anchor, leaving widths, timings, custom destinations and home alone.
local introName = "BooksOnMapForeverIntro"
local intro = Shared.NewOwnedFitter("BooksOnMap", {
    [introName] = { "CENTER", "CENTER", 0, 0, refit = true },
})
local waiting
local function watchIntro()
    intro:Watch(introName)
end

local function discoverIntro()
    watchIntro()
    if _G[introName] then return end
    if type(SlashCmdList) == "table" then
        Shared.HookOnce(SlashCmdList, "BOOKSONMAP", "BooksOnMap:Intro", watchIntro)
    end
    -- First-run launch bypasses the slash handler, and ns.StartIntro (modules/Intro.lua) waits
    -- out combat and a new character's cinematic first. Watch only while a first run is
    -- pending and stop as soon as Books publishes the curtain.
    local db = _G.BooksOnMapForeverDB
    if waiting or type(db) ~= "table" or not db.introPending then return end
    waiting = CreateFrame("Frame")
    waiting:SetScript("OnUpdate", function(self)
        if _G[introName] or not db.introPending then
            self:SetScript("OnUpdate", nil)
            if _G[introName] then watchIntro() end
        end
    end)
end

local bridge = {}

-- ---------------------------------------------------------------------
-- frame.home of the frames that slide in (Core/Skin.lua S.AnimateOpen)
-- ---------------------------------------------------------------------

local ANIMATED = { "BooksOnMapForeverToast", "BooksOnMapForeverOptions", "BooksOnMapForeverWelcome",
    "BooksOnMapForeverWhatsNew", "BooksOnMapForeverExploreGuide", "BooksOnMapForeverConfirm" }
local written = setmetatable({}, { __mode = "k" })   -- frame -> { x, y } this file put in frame.home

local function syncHome(name)
    local f, spot = _G[name], fitter.spots[name]
    if type(f) ~= "table" or type(spot) ~= "table" then return end
    local h = rawget(f, "home")
    if type(h) ~= "table" or h[1] ~= spot[1] or h[3] ~= spot[2] or (h[2] ~= nil and h[2] ~= UIParent)
        or type(h[4]) ~= "number" or type(h[5]) ~= "number" then
        written[f] = nil                              -- no home yet, or a dragged anchor
        return
    end
    local last, mine = fitter.moved[f], written[f]
    local atDefault = Shared.Near(h[4], spot[3]) and Shared.Near(h[5], spot[4])
    local atMine = mine ~= nil and Shared.Near(h[4], mine[1]) and Shared.Near(h[5], mine[2])
    -- AnimateOpen takes the frame's anchor when it first opens: where the fitter holds it
    local atLast = type(last) == "table" and Shared.Near(h[4], last[1]) and Shared.Near(h[5], last[2])
    if not (atDefault or atMine or atLast) then
        written[f] = nil                              -- the player's dragged offsets
        return
    end
    if type(last) == "table" then
        if bridge:IsDefaultOnMainhand(name) then      -- held and at rest, not mid-tween
            h[4], h[5] = last[1], last[2]
            written[f] = { last[1], last[2] }
        end
    elseif mine ~= nil then                           -- the fitter put the frame back at the default
        h[4], h[5] = spot[3], spot[4]
        written[f] = nil
    end
end

-- ---------------------------------------------------------------------
-- Bridge
-- ---------------------------------------------------------------------

-- The first slash open builds the library on demand. AnimateOpen has already
-- captured home, but its tween will not consume those offsets until OnUpdate.
-- Fit the exact stock anchor and update the same home before the first draw.
local function opened()
    for _, name in ipairs(ANIMATED) do
        local f = _G[name]
        if f and f:IsShown() then
            fitter:Watch(name)
            syncHome(name)
        end
    end
end

function bridge:Refresh(reason)
    fitter:Refresh()
    if type(SlashCmdList) == "table" then
        Shared.HookOnce(SlashCmdList, "BOOKSONMAP", "BooksOnMap:Windows", opened)
    end
    API.CallBridgeFeature("BooksOnMap", "intro", discoverIntro)
    if type(self.IsDefaultOnMainhand) ~= "function" then return end
    for _, name in ipairs(ANIMATED) do pcall(syncHome, name) end
end

function bridge:GetDiagnostics()
    local homes = 0
    for _ in pairs(written) do homes = homes + 1 end
    return Shared.Describe("BooksOnMapAnchors", fitter) .. " BooksOnMapHomes=" .. homes
end

Shared.Start("BooksOnMap", bridge, fitter, { "Books_on_map_Forever" })
