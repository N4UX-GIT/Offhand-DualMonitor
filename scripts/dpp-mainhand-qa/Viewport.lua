-- Local Forever QA extension inside DPP 0.8.2 Layout/Zones.lua.
-- Offhand supplies geometry only. DPP still owns the solve and all frame writes.
local function mainhand()
    local api = type(_G.Offhand) == "table" and _G.Offhand.API
    if not (api and api.BRIDGE_CONTRACT == 1 and api.IsEnabled() and api.IsForeverClient()) then return end
    -- Read fresh bounds during a DPP size trial, before the next geometry notification.
    local source = api.GetHUDTransferSource(true)
    local r = source and source.rect
    if not (r and r.isSpanned) then return end
    local w, h = UIParent:GetSize()
    if w > 0 and h > 0 and r.screenWidth == w and r.screenHeight == h
        and math.abs(r.right - r.left - r.width) < .01 and math.abs(r.top - r.bottom - r.height) < .01
        and r.left >= 0 and r.bottom >= 0 and r.width > 0 and r.height > 0 and r.left + r.width <= w + 0.01
        and r.bottom + r.height <= h + 0.01 then
        return r
    end
end

function Zones:Mainhand()
    local ok, rect = pcall(mainhand)
    if ok then return rect end
end

local function requestRefit()
    ns.Scheduler:Debounce(ns.CORE, "mainhand.refit", 0, function()
        ns.Layout:Refresh()
    end)
end

ns.Events:RegisterEvent("layout.mainhand", "PLAYER_ENTERING_WORLD", function()
    local api = type(_G.Offhand) == "table" and _G.Offhand.API
    if type(api) == "table" and api.BRIDGE_CONTRACT == 1 and type(api.RegisterGeometryCallback) == "function" then
        if api.RegisterGeometryCallback(Zones, requestRefit) then requestRefit() end
    end
end)

local function copy(t)
    local result = {}
    for k, v in pairs(t) do result[k] = v end
    return result
end

-- The collision solver works entirely in display-local UI units. Keep the
-- original live bounds for DPP's movement comparison on the next frame.
local function localBoxes(list, r)
    if not r then return list end
    local boxes = {}
    for key, box in pairs(list) do
        local b = copy(box)
        b.left, b.bottom = b.left - r.left, b.bottom - r.bottom
        if b.right then b.right, b.top = b.right - r.left, b.top - r.bottom end
        if b.screenWidth then b.screenWidth, b.screenHeight = r.width, r.height end
        if (b.right or b.left + b.width) > 0 and (b.top or b.bottom + b.height) > 0
            and b.left < r.width and b.bottom < r.height then boxes[key] = b end
    end
    return boxes
end

function Zones:LocalBoxes(list)
    return localBoxes(list, current and current.mainhand)
end

-- Map only generated placements. Move Frames and profile imports keep DPP's
-- original canvas zones. An element hanging from another inherits its shift.
function Zones:OnCanvas(placement, zone)
    local r = current and current.mainhand
    if not r or not placement then return placement end
    zone = zone or placement.zone
    local src, dst = current.localZones[zone], current.zones[zone]
    local point = ns.Pure.LayoutMath.POINTS[placement.relPoint]
    if not (src and dst and point) then return placement end
    local p = copy(placement)
    local dx = src.right - src.left - (dst.right - dst.left)
    local dy = src.top - src.bottom - (dst.top - dst.bottom)
    p.x = p.x + r.left + src.left - dst.left + point[1] * dx
    p.y = p.y + r.bottom + src.bottom - dst.bottom + point[2] * dy
    return p
end
