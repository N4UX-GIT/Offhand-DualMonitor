-- Mapster registers the native World Map with LibWindow and restores both its
-- scale and anchor on SynchronizeDisplayState. Leave its drag scripts intact.
local _, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.RegisterAddonData) ~= "function" then return end

local loaded = {loaded = "Mapster"}
API.RegisterAddonData("Mapster", {
    ownership = {
        {role = "map.owner", name = "Mapster", order = 35, detect = loaded,
            positionsMap = true, escapeProtection = "forever", scaleHelpKey = "MAP_SCALE_MAPSTER"},
        {role = "map.configurationOwner", name = "Mapster", order = 20, detect = loaded},
        {role = "map.integration", name = "Mapster", order = 45},
    },
})
