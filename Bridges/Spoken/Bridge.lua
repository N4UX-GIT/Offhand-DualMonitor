-- Spoken bridge (built into Offhand).
-- Spoken reads quests, gossip, places and books aloud and shows what it reads
-- in subtitles or a small narrator window. Its default subtitles hang from
-- UIParent's bottom-centre (UI/Subtitle.lua Place), its two narrator windows
-- sit at UIParent's bottom-centre (UI/PlayerFrame.lua, UI/MinimalPlayer.lua),
-- and its other windows open at UIParent's centre or top-centre: Azeroth's
-- Compendium (UI/Compendium.lua), the contribute and gathered-lines boxes
-- (UI/ContributeBox.lua), the welcome and narrator-offer windows
-- (UI/Welcome.lua), the profile transfer box (UI/Options.lua) and the layout
-- prompt (UI/Layout.lua). With Offhand spanning UIParent across monitors those
-- spots are the seam between them. Any of these frames still at Spoken's own
-- default spot is moved to the same spot of the game rectangle; one the player
-- dragged is left alone, and Spoken then keeps that place itself.
--
-- Left alone: the drag snapping in UI/Snap.lua (it snaps to the middle and the
-- edges of the whole spanned screen and draws its guide lines across it), the
-- Compendium's size cap (95% of UIParent's width), the minimap menu's
-- click catcher over all of UIParent, the DialogueUI narrator and its
-- transitions (placed from DialogueUI's own window), and the Places panel on
-- the world map. The sound packs create no frames.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Spoken") then return end

-- frame name -> { point, relativePoint, x, y }: Spoken's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    SpokenSubtitleFrame = { "TOP", "BOTTOM", 0, 336 },           -- UI/Subtitle.lua Place (DEFAULT_TOP, Subtitle Size 100%)
    SpokenMinimalPlayerFrame = { "BOTTOM", "BOTTOM", 0, 200 },   -- UI/MinimalPlayer.lua Initialize, Reset
    SpokenPlayerFrame = { "BOTTOM", "BOTTOM", 0, 200 },          -- UI/PlayerFrame.lua InitDisplay
    SpokenCompendiumWindow = { "CENTER", "CENTER", 0, 0 },       -- UI/Compendium.lua BuildWindow
    SpokenContributeBox = { "CENTER", "CENTER", 0, 0 },          -- UI/ContributeBox.lua NewDialog
    SpokenGatheredLines = { "CENTER", "CENTER", 0, 0 },          -- UI/ContributeBox.lua NewDialog
    SpokenWelcomeFrame = { "CENTER", "CENTER", 0, 40 },          -- UI/Welcome.lua Shell
    SpokenNarratorOffer = { "CENTER", "CENTER", 0, 40 },         -- UI/Welcome.lua Shell
    SpokenProfileTransfer = { "CENTER", "CENTER", 0, 0 },        -- UI/Options.lua BuildProfileTransfer
    SpokenLayoutPrompt = { "TOP", "TOP", 0, -135 },              -- UI/Layout.lua BuildPrompt
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("SpokenAnchors", fitter)
end

if Shared.Register("Spoken", bridge, fitter) then bridge:Refresh("load") end
