-- Leatrix owns its map geometry by default. On the verified Forever version
-- both /ltm geometry writers can be disabled before entering Offhand's stock
-- compact map path. Its overlay fonts and fade remain Leatrix integrations.
local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.RegisterAddonData) ~= "function"
    or type(API.GetBridgeNamespace) ~= "function" then return end

local LOADED = { loaded = "Leatrix_Maps" }

local choiceBeforeReload, supportedVersion
local function Supported()
    if not API.IsForeverClient() or not GetBuildInfo then return false end
    if supportedVersion ~= nil then return supportedVersion end
    local metadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    local version = metadata and metadata("Leatrix_Maps", "Version")
    if not version then return false end
    local _, build = GetBuildInfo()
    supportedVersion = tostring(build) == "71139" and version == "1.60.38"
    return supportedVersion
end

local function Selected()
    return API.GetBridgeSetting("Leatrix", "useLeatrixWindowControls") == true
end

local function SetChoice(value)
    -- Both addons install their map handlers as the UI loads. Keep that
    -- session's geometry owner until the player's requested reload.
    if choiceBeforeReload == nil then choiceBeforeReload = Selected() end
    API.SetBridgeSetting("Leatrix", "useLeatrixWindowControls", value == true)
end

local function OwnsGeometry()
    local choice = choiceBeforeReload
    if choice == nil then choice = Selected() end
    if not choice or not Supported() then return true end
    local db = _G.LeaMapsDB
    -- Unknown/missing data and the intentional movement lock all yield.
    return type(db) ~= "table" or db.UnlockMap ~= "Off" or db.ScaleWorldMap ~= "Off"
end

local GEOMETRY = {loaded = "Leatrix_Maps", active = OwnsGeometry}

API.RegisterAddonData("Leatrix", {
    settings = { useLeatrixWindowControls = {default = false} },
    ownership = {
        { role = "map.owner", name = "LeatrixMaps", order = 40, detect = GEOMETRY, label = "Leatrix Maps",
            positionsMap = true, escapeProtection = true, scaleHelpKey = "MAP_SCALE_LEATRIX" },
        { role = "map.configurationOwner", name = "LeatrixMaps", order = 10, detect = GEOMETRY },
        { role = "map.coordinateFonts", name = "LeatrixMaps", order = 10, detect = LOADED },
        { role = "map.fade", name = "Leatrix_Maps", order = 40, detect = LOADED },
        { role = "map.integration", name = "Leatrix_Maps", order = 40 },
    },
    diagnostics = {
        { slot = "compact", order = 10, label = "LeatrixMaps", detect = LOADED, absent = "absent" },
        { slot = "compat.map", order = 20, label = "LeatrixMaps", detect = LOADED },
        { slot = "compat.map", order = 30, label = "CoordinateFontRefresh", detect = LOADED,
            value = function(count) return tostring(count or "pending") end },
    },
})

local function IsCoordinateLabelText(text)
    if type(text) ~= "string" or not text:find(":", 1, true) then return false end
    local values = 0
    for _ in text:gmatch("%d+[%.,]?%d*") do
        values = values + 1
        if values >= 2 then return true end
    end
    return false
end

local Provider = { owner = "LeatrixMaps" }

-- Returns the number of labels refreshed.
function Provider:RefreshCoordinateFonts(map)
    local refreshed = 0
    local seen = {}
    local function RefreshLabel(region, requireCoordinateText)
        if not region or seen[region] then return false end
        seen[region] = true
        local okType, objectType = pcall(region.GetObjectType, region)
        local okText, label = pcall(region.GetText, region)
        if not okType or objectType ~= "FontString"
            or (requireCoordinateText and (not okText or not IsCoordinateLabelText(label)))
            or not region.GetFont or not region.SetFont then return false end
        local okFont, file, height, flags = pcall(region.GetFont, region)
        local okObject, fontObject = false, nil
        if region.GetFontObject then
            okObject, fontObject = pcall(region.GetFontObject, region)
        end
        fontObject = okObject and fontObject or nil
        if not okFont or not file or not height then return false end
        local ok = pcall(region.SetFont, region, file, height, flags or "")
        if ok and fontObject and region.SetFontObject then
            pcall(region.SetFontObject, region, fontObject)
        end
        if ok then refreshed = refreshed + 1 end
        return ok
    end

    -- Forever Leatrix Maps 1.60.20 enables Blizzard's coordinate overlay and
    -- reparents these three frames into the map canvas. Refer only to Blizzard's
    -- feature-detected overlay fields; no Leatrix namespace or method is used.
    if type(map.overlayFrames) == "table" then
        for _, overlay in ipairs(map.overlayFrames) do
            for _, key in ipairs({"PlayerCoords", "CursorCoords", "CrosshairCoords"}) do
                local coordinateFrame = type(overlay) == "table" and overlay[key]
                if coordinateFrame then RefreshLabel(coordinateFrame.Label, false) end
            end
        end
    end

    -- Older Leatrix branches used direct, anonymous WorldMapFrame children.
    if refreshed == 0 and map.GetChildren then
        local children = { pcall(map.GetChildren, map) }
        if table.remove(children, 1) then
            for _, child in ipairs(children) do
                local bottomAnchored = false
                local okPoints, points = false, 0
                if child and child.GetNumPoints then
                    okPoints, points = pcall(child.GetNumPoints, child)
                end
                points = okPoints and tonumber(points) or 0
                for index = 1, points do
                    local ok, point = pcall(child.GetPoint, child, index)
                    if ok and type(point) == "string" and point:find("BOTTOM", 1, true) then
                        bottomAnchored = true
                        break
                    end
                end

                if bottomAnchored and child.GetRegions then
                    local regions = { pcall(child.GetRegions, child) }
                    if table.remove(regions, 1) then
                        for _, region in ipairs(regions) do
                            RefreshLabel(region, true)
                        end
                    end
                end
            end
        end
    end
    return refreshed
end

local function GetSettingsContributions(_, slot)
    if slot == "mapDescription" then
        return {
            { id = "leatrix.maps-description", kind = "fallback", addon = "Leatrix_Maps",
                text = API.GetText("COMPAT_LEATRIX") },
            { id = "leatrix.controls-guide", kind = "prefix", addon = "Leatrix_Maps", owner = "LeatrixMaps",
                shown = Supported, text = API.GetText("LEATRIX_MAP_HANDOFF_HELP") },
        }
    elseif slot == "map" and API.IsForeverClient() then
        return {
            { id = "leatrix.controls", kind = "check", addon = "Leatrix_Maps", owners = {LeatrixMaps = true, Blizzard = true},
                shown = Supported, text = API.GetText("LEATRIX_USE_OFFHAND_MAP"), tooltip = API.GetText("LEATRIX_MAP_HANDOFF_HELP"),
                get = Selected, set = SetChoice },
        }
    end
end

API.GetBridgeNamespace("Leatrix").Maps = {
    mapProvider = Provider,
    GetSettingsContributions = GetSettingsContributions,
}
