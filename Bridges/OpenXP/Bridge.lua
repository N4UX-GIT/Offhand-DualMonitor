-- OpenXP bridge (built into Offhand).
-- OpenXP opens its guide card on UIParent's right edge, which with Offhand is the right edge of
-- the rightmost monitor, and its arrow, flight bar and windows on UIParent's centre or top, the
-- seam between monitors:
-- - the guide card OpenXPCard (UI/Card.lua: RIGHT -40,120 at file load and in
--   Card.ResetPosition; Card.Enable puts settings.cardPos instead when the player dragged it),
-- - the arrow OpenXPArrow (Nav/Arrow.lua: CENTER 0,220 unless settings.arrowPos is set),
-- - the flight bar OpenXPFlightBar (UI/Timers.lua Timers.PlaceBar on every flight: TOP 0,-120
--   while docked and the card is hidden),
-- - the item button OpenXPItemButton and the target list OpenXPTargets (UI/ActionButtons.lua
--   Buttons.Place: CENTER -200,0 and -200,-60 when the card has no rectangle),
-- - the windows OpenXPSettings, OpenXPGuides, OpenXPWelcome, OpenXPFeedback and
--   OpenXPImportNote (UI/Style.lua Style.Window: CENTER 0,40), the yes/no dialog OpenXPConfirm
--   (UI/Style.lua Style.Confirm: CENTER 0,120) and the menu OpenXPMenu (UI/GuidePicker.lua
--   Picker.Show: CENTER when it opens with no anchor yet).
-- This file moves each of them to the same spot of the game rectangle while it still sits at
-- the addon's default (or where this file last put it), and fits the flight bar again at once
-- after the addon re-anchors it.
-- Buttons.Place puts the item button and the target list beside the card in absolute UIParent
-- coordinates (BesideCard: TOPRIGHT or TOPLEFT on UIParent's BOTTOMLEFT, from the card's
-- rectangle), not anchored to it, and runs only at ready, after combat, after a card drag or
-- resize and from Settings. After this file moves (or puts back) the card, it puts the two of
-- them beside the card again the same way, unless the player dragged them (settings.itemButtonPos,
-- settings.targetsPos). Both hold secure buttons, so that waits until combat ends.
-- No saved positions are written: the card, arrow, buttons, list and bar save theirs only after a
-- drag (or the card after a grip resize, which keeps the spot it has then) (UI/Card.lua,
-- Nav/Arrow.lua, UI/ActionButtons.lua, UI/Timers.lua).
-- Left alone: frames the player dragged and spots restored from settings; the flight bar docked
-- under the card; the step list (anchored to the card: UI/StepNavigator.lua); the dropdown list;
-- the menu at the cursor or above its button; window shadows (anchored to their windows); the
-- hidden junk key button; the minimap button and map pins (UI/MinimapButton.lua, Nav/Pins.lua);
-- Blizzard's quest tracker and world map (UI/QuestTracker.lua, Nav/Pins.lua). Two side choices use
-- the whole spanned width and are not changed: the step list's side (UI/StepNavigator.lua
-- Nav.Place) and the cursor menu's flip (UI/GuidePicker.lua).
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("OpenXP") then return end

-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    OpenXPCard = { "RIGHT", "RIGHT", -40, 120 },                -- UI/Card.lua (file load, Card.ResetPosition)
    OpenXPArrow = { "CENTER", "CENTER", 0, 220 },               -- Nav/Arrow.lua (file load, Arrow.ResetPosition)
    OpenXPFlightBar = { "TOP", "TOP", 0, -120, refit = true },  -- UI/Timers.lua Timers.PlaceBar (docked, card hidden)
    OpenXPItemButton = { "CENTER", "CENTER", -200, 0 },         -- UI/ActionButtons.lua Buttons.Place (card without a rectangle)
    OpenXPTargets = { "CENTER", "CENTER", -200, -60 },          -- UI/ActionButtons.lua Buttons.Place (card without a rectangle)
    OpenXPSettings = { "CENTER", "CENTER", 0, 40 },             -- UI/Settings.lua through Style.Window (UI/Style.lua)
    OpenXPGuides = { "CENTER", "CENTER", 0, 40 },               -- UI/GuidePicker.lua through Style.Window
    OpenXPWelcome = { "CENTER", "CENTER", 0, 40 },              -- UI/Welcome.lua through Style.Window
    OpenXPFeedback = { "CENTER", "CENTER", 0, 40 },             -- UI/Feedback.lua through Style.Window
    OpenXPImportNote = { "CENTER", "CENTER", 0, 40 },           -- UI/ImportNote.lua through Style.Window
    OpenXPConfirm = { "CENTER", "CENTER", 0, 120 },             -- UI/Style.lua Style.Confirm
    OpenXPMenu = { "CENTER", "CENTER", 0, 0 },                  -- UI/GuidePicker.lua Picker.Show (no anchor yet)
})
local bridge = {}

-- ---------------------------------------------------------------------
-- The item button and the target list beside the card (UI/ActionButtons.lua Buttons.Place)
-- ---------------------------------------------------------------------

-- ActionButtons.lua Saved: Buttons.Place puts a dragged spot from OpenXPDB.settings
-- (Core/SavedData.lua: OXP.settings) instead.
local function dragged(key)
    local db = _G.OpenXPDB
    local s = type(db) == "table" and db.settings
    local pos = type(s) == "table" and s[key]
    return type(pos) == "table" and type(pos[1]) == "string" and type(pos[3]) == "number"
end

-- ActionButtons.lua BesideCard, for a frame that still holds the one anchor BesideCard gives.
local function besideCard(f, card, dy)
    if type(f) ~= "table" or type(f.GetPoint) ~= "function" or f:GetNumPoints() ~= 1 then return false end
    local point, rel, relPoint = f:GetPoint(1)
    if (point ~= "TOPRIGHT" and point ~= "TOPLEFT") or relPoint ~= "BOTTOMLEFT" or (rel ~= nil and rel ~= UIParent) then
        return false
    end
    if not (card:GetLeft() and card:GetTop()) then return false end   -- Buttons.Place's own test
    local scale = card:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local left, top = card:GetLeft() * scale, card:GetTop() * scale - dy
    local w = (f:GetWidth() or 0) * f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if left - 8 - w >= 0 or not (card.GetRight and card:GetRight()) then
        return API.PlaceBridgeWindow("OpenXP", "beside-card", f, {"TOPRIGHT", UIParent, "BOTTOMLEFT", left - 8, top})
    else
        return API.PlaceBridgeWindow("OpenXP", "beside-card", f,
            {"TOPLEFT", UIParent, "BOTTOMLEFT", card:GetRight() * scale + 8, top})
    end
end

local seen, pending, placed = nil, false, 0

-- After the fitter moved the card (its spot changed, or it went back to the default): the two
-- frames go beside it again. Secure buttons: outside combat only, the next refresh tries again.
local function besideMovedCard()
    local card = _G.OpenXPCard
    if type(card) ~= "table" or type(card.GetLeft) ~= "function" then return end
    local held = fitter.moved[card]
    if held ~= seen then seen, pending = held, true end
    if not pending or InCombatLockdown() then return end
    pending = false
    if not dragged("itemButtonPos") and besideCard(_G.OpenXPItemButton, card, 0) then placed = placed + 1 end
    if not dragged("targetsPos") and besideCard(_G.OpenXPTargets, card, 52) then placed = placed + 1 end
end

-- ---------------------------------------------------------------------
-- Bridge
-- ---------------------------------------------------------------------

function bridge:Refresh(reason)
    fitter:Refresh()
    pcall(besideMovedCard)
end

function bridge:GetDiagnostics()
    return Shared.Describe("OpenXPAnchors", fitter) .. " OpenXPBesideCard=" .. placed
end

Shared.Start("OpenXP", bridge, fitter)
