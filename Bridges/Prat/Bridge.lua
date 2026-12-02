-- Prat 3.0 bridge (built into Offhand).
-- Prat itself lives in the chat frames, but two of its modules open windows
-- with one anchor on the screen's centre: the PopupMessage module's
-- Prat_PopupFrame (frames/popup.xml: CENTER 0,84, no parent), which flashes
-- messages that mention the player, and the CopyChat module's PratCCFrame
-- (modules/CopyChat.lua, built from Blizzard's DialogBoxFrame template, which
-- anchors it to the centre). With Offhand spanning UIParent across monitors,
-- that centre is the seam between them, so both open split across two
-- monitors.
-- This file moves each of them to the same spot of the game rectangle while
-- it still sits at Prat's default (or where this file last put it). Prat saves
-- neither position: the copy window can be dragged for the session and a
-- dragged window is left alone. The copy window is built on first use, so the
-- next refresh picks it up.
-- Left alone: Prat's options window (AceConfigDialog, addon/options.lua), the
-- chat frames and their edit boxes, including the Editbox module's FREE and
-- LOCK modes that place the edit box from saved UIParent coordinates
-- (modules/Editbox.lua), and the hover tooltips that follow the cursor.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Prat-3.0") then return end

-- frame name -> { point, relativePoint, x, y }: Prat's own default anchor on the screen.
local fitter = Shared.NewAnchorFitter({
    Prat_PopupFrame = { "CENTER", "CENTER", 0, 84 },   -- frames/popup.xml (PopupMessage module)
    PratCCFrame = { "CENTER", "CENTER", 0, 0 },        -- modules/CopyChat.lua, DialogBoxFrame template anchor
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("PratAnchors", fitter)
end

if Shared.Register("Prat", bridge, fitter, { "Prat-3.0" }) then bridge:Refresh("load") end
