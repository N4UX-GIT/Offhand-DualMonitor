local _, Offhand = ...
local API = Offhand and Offhand.API
if not API or API.BRIDGE_CONTRACT ~= 1 then return end

-- Forever distinguishes loading from fully loaded. Legacy clients return one flag.
local function IsLoaded()
    local query = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if type(query) ~= "function" then return false end
    local loadedOrLoading, finished = query("SegundaPantalla")
    return loadedOrLoading and finished ~= false or false
end

API.RegisterAddonData("SegundaPantalla", {
    ownership = {
        { role = "viewport.conflict", name = "SegundaPantalla", detect = { active = IsLoaded } },
    },
})
