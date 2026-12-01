-- Glowing Bars bridge (built into Offhand).
-- Glowing Bars lights up action buttons and draws nothing else on the bars, but
-- its reminder messages and its windows are placed from UIParent. The messages
-- go into one shared notice frame of its wowkit library (@wowkit/wow
-- notice.service.ts, kept in the global WowkitNotices), anchored 180 below
-- UIParent's top-centre; its windows open at UIParent's centre: the settings,
-- added-spells and profiles windows (@wowkit/ui options-window.ts), the
-- reminder table (style-window.service.ts) and the message editor
-- (message-window.ts). With Offhand spanning UIParent across monitors those
-- spots are the seam between them. Any of them still at Glowing Bars' own
-- default spot is moved to the same spot of the game rectangle; a window the
-- player dragged is left alone. Glowing Bars puts the notice frame back on its
-- default each time a message comes, also while it is shown, so this file
-- hooks that frame's SetPoint to move it again at once.
--
-- Left alone: the faded line over the messages (low-health warnings), an
-- unnamed frame the library keeps to itself; a notice moved off its default
-- by the Message Position or Message Size settings; and the reminder table's
-- shrink-to-fit, which measures UIParent's whole spanned width.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("GlowingBars") then return end

local NOTICE = "WowkitNotices.frame"

local function noticeFrame()
    local notices = _G.WowkitNotices
    return type(notices) == "table" and type(notices.frame) == "table" and notices.frame or nil
end

-- frame name -> { point, relativePoint, x, y }: Glowing Bars' own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    GlowingBarsOptions = { "CENTER", "CENTER", 0, 0 },        -- @wowkit/ui options-window.ts (addon.ts)
    GlowingBarsAddedSpells = { "CENTER", "CENTER", 0, 0 },    -- options-window.ts (added-spells-window.service.ts)
    GlowingBarsProfiles = { "CENTER", "CENTER", 0, 0 },       -- options-window.ts (profiles-window.service.ts)
    GlowingBarsLooks = { "CENTER", "CENTER", 0, 0 },          -- style-window.service.ts createWindow
    GlowingBarsMessage = { "CENTER", "CENTER", 0, 0 },        -- message-window.ts createParts
    [NOTICE] = { "TOP", "TOP", 0, -180, get = noticeFrame },  -- @wowkit/wow notice.service.ts (Message Position 180, Size 100)
})
local bridge = {}

-- ---------------------------------------------------------------------
-- Notice frame: re-anchored by Glowing Bars on every message
-- ---------------------------------------------------------------------

local hooked
local busy = false
local refits = 0

local function onNoticeSetPoint()
    if busy then return end              -- the fitter's own SetPoint
    busy = true
    if fitter:Fit(NOTICE) then refits = refits + 1 end
    busy = false
end

local function watchNotice()
    local f = noticeFrame()
    if f == nil or f == hooked or type(f.SetPoint) ~= "function" then return end
    if f.IsForbidden and f:IsForbidden() then return end
    hooked = f
    hooksecurefunc(f, "SetPoint", onNoticeSetPoint)
end

function bridge:Refresh(reason)
    fitter:Refresh()
    if hooked == nil or hooked ~= noticeFrame() then pcall(watchNotice) end
end

function bridge:GetDiagnostics()
    return Shared.Describe("GlowingBarsAnchors", fitter) .. " GlowingBarsNotice=" .. (hooked and tostring(refits) or "-")
end

if Shared.Register("GlowingBars", bridge, fitter) then bridge:Refresh("load") end
