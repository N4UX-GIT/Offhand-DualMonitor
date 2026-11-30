-- Questie name rules (built into Offhand). Facts only: no frame, hook or timer.
-- Questie saves its tracker root in TrackerLocation after a drag. Older Offhand profiles
-- can also contain a position for that root. Yield to Questie during panel opens, profile
-- restore and Escape handling, including when the vendor restores its centre anchor.
-- Registered on every client through RegisterAddonData, like the check it replaces; the Questie
-- bridge beside it stays limited to Forever with Questie loaded.

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.RegisterAddonData) ~= "function" then return end

API.RegisterAddonData("Questie", {
    frameRules = {
        preservePopup = { "Questie_BaseFrame" },
        vendorGameplay = { "Questie_BaseFrame" },
    },
})
