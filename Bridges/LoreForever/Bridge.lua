-- Lore Forever bridge (built into Offhand).
-- Lore Forever opens its panel and pop-ups on UIParent's centre or top, which with Offhand is the
-- seam between monitors, and its floating player at the bottom-left corner of the whole screen:
-- - the panel LoreForeverFrame (UI.lua: CENTER until the player drags or resizes it, then the top
--   left corner saved in LoreForeverDB.window; Reset windows centres it again),
-- - the floating player LoreForeverMiniPlayer (Player.lua placeMini: BOTTOMLEFT 24,260 until it is
--   dragged; placed again on reset and when it comes back from beside the quest window),
-- - the pop-ups made movable through T.Movable (Theme.lua), which T.PlaceMovable anchors again on
--   every show, on a screen or UI scale change and on reset: LoreForeverPageSlip (Slip.lua: TOP
--   0,-120), LoreForeverPinArrive (PinArrive.lua: TOP 0,-190), LoreForeverKeyPrompt (Hooks.lua),
--   LoreForeverLiveAnswers and LoreForeverGetWillo (Companion.lua), LoreForeverMoreVoices
--   (VoiceOffer.lua; these four TOP 0,-140), LoreForeverJourneyRecordBox (JourneyRecord.lua),
--   LoreForeverJourneyMapWindow and LoreForeverPictureViewer (Journey.lua), LoreForeverShare
--   (Capture.lua), LoreForeverClipReport (ClipReport.lua), LoreForeverExport (Core.lua) and
--   LoreForeverReport (UI.lua; these seven CENTER 0,0); a pop-up the player dragged is saved as a
--   share of the screen and restored as TOP on UIParent's BOTTOMLEFT,
-- - the recap toast LoreForeverRecapToast (Journey.lua: TOP 0,-90),
-- - the move-mode bar LoreForeverMoveBar (Move.lua PlaceBar: TOP 0,-40, CENTER 0,60 or BOTTOM 0,220,
--   whichever is clear of what is being moved, anchored again when the choice changes).
-- This file moves each of them to the same spot of the game rectangle while it still sits at the
-- addon's default (or where this file last put it). The move bar's three spots are three fitters,
-- so each spot keeps its own hooks and its own record of where it put the bar.
-- Left alone: a window the player dragged; the subtitles LoreForeverSubtitles (Subtitles.lua
-- Sub.Place: bottom centre of the whole screen at a height worked out from the action bars by a
-- private function, and moved aside for the windows it avoids, so its default cannot be told from
-- outside); the live sky LoreForeverLiveSky (Sky.lua), which follows the minimap on whole physical
-- pixels for Willo to read; frames that hang off the panel, the minimap, a button or the quest
-- window; the Blizzard options panel (Options.lua). Arithmetic on the whole spanned screen is not
-- changed: the subtitles' width and bar test (Subtitles.lua), the journey map and picture viewer
-- sizes (Journey.lua) and the move bar's choice of spot (Move.lua), which tests the whole screen's
-- centre line and so may pick a spot over what is being moved.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("LoreForever") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    LoreForeverFrame = { "CENTER", "CENTER", 0, 0, refit = true },                 -- UI.lua UI.Create, recentre
    LoreForeverMiniPlayer = { "BOTTOMLEFT", "BOTTOMLEFT", 24, 260, refit = true }, -- Player.lua placeMini
    LoreForeverPageSlip = { "TOP", "TOP", 0, -120, refit = true },                 -- Slip.lua (T.Movable)
    LoreForeverPinArrive = { "TOP", "TOP", 0, -190, refit = true },                -- PinArrive.lua (T.Movable)
    LoreForeverKeyPrompt = { "TOP", "TOP", 0, -140, refit = true },                -- Hooks.lua (T.Movable)
    LoreForeverLiveAnswers = { "TOP", "TOP", 0, -140, refit = true },              -- Companion.lua (T.Movable)
    LoreForeverGetWillo = { "TOP", "TOP", 0, -140, refit = true },                 -- Companion.lua (T.Movable)
    LoreForeverMoreVoices = { "TOP", "TOP", 0, -140, refit = true },               -- VoiceOffer.lua (T.Movable)
    LoreForeverJourneyRecordBox = { "CENTER", "CENTER", 0, 0, refit = true },      -- JourneyRecord.lua (T.Movable)
    LoreForeverJourneyMapWindow = { "CENTER", "CENTER", 0, 0, refit = true },      -- Journey.lua (T.Movable)
    LoreForeverPictureViewer = { "CENTER", "CENTER", 0, 0, refit = true },         -- Journey.lua (T.Movable)
    LoreForeverShare = { "CENTER", "CENTER", 0, 0, refit = true },                 -- Capture.lua (T.Movable)
    LoreForeverClipReport = { "CENTER", "CENTER", 0, 0, refit = true },            -- ClipReport.lua (T.Movable)
    LoreForeverExport = { "CENTER", "CENTER", 0, 0, refit = true },                -- Core.lua (T.Movable)
    LoreForeverReport = { "CENTER", "CENTER", 0, 0, refit = true },                -- UI.lua (T.Movable)
    LoreForeverRecapToast = { "TOP", "TOP", 0, -90 },                              -- Journey.lua P2.showRecapToast
    LoreForeverMoveBar = { "TOP", "TOP", 0, -40, refit = true },                   -- Move.lua SPOTS[1]
})
-- Move.lua SPOTS[2] and SPOTS[3]: the same bar, so a fitter each (as Decursive's resetFitter).
local barCentre = Shared.NewAnchorFitter({
    LoreForeverMoveBar = { "CENTER", "CENTER", 0, 60, refit = true },              -- Move.lua SPOTS[2]
})
local barBottom = Shared.NewAnchorFitter({
    LoreForeverMoveBar = { "BOTTOM", "BOTTOM", 0, 220, refit = true },             -- Move.lua SPOTS[3]
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
    barCentre:Refresh()
    barBottom:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("LoreForeverAnchors", fitter) .. " " .. Shared.Describe("LoreForeverMoveBarCentre", barCentre)
        .. " " .. Shared.Describe("LoreForeverMoveBarBottom", barBottom)
end

if Shared.Register("LoreForever", bridge, fitter) then bridge:Refresh("load") end
