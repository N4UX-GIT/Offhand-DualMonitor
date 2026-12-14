-- DPP's templates are cached before the hover trial starts. Only adjust the
-- picture that matches the current solve, never a live unit frame or profile.
Zones.mainhandVisible = {}
Zones.mainhandLayouts = { classic=true, centered=true, bottom=true, side=true, focused=true, compact=true }

function Zones.TrackUnit(parts, layer, frame, zone)
    local name = parts.mainhandName
    if not name or not zone or layer.at or layer.inset then return end
    local piece
    if layer.kit == "unit.player" then piece = "player"
    elseif layer.kit == "unit.target" then piece = "target"
    elseif name == "compact" and layer.zone == "castbars" then piece = "cast"
    elseif name == "side" and layer.zone == "groupframes" then piece = "grid" end
    local rect = piece and parts.places[piece]
    if not rect then return end
    local group = parts.units[piece]
    if not group then
        group = { left=rect.left, bottom=rect.bottom, width=rect.width, height=rect.height }
        parts.units[piece] = group
        for _, box in ipairs(parts.pieces) do
            if box.left == rect.left and box.bottom == rect.bottom and box.width == rect.width
                and box.height == rect.height then group.box = box break end
        end
    end
    group[#group+1] = { frame=frame, zone=zone, scale=layer.grow or 1,
        left=zone.left, bottom=zone.bottom, right=zone.right, top=zone.top }
end

-- Use the same placement precedence as Layout:Placement. The generated frame
-- is already Mainhand-local. A saved position uses the full canvas zones.
function Zones.UnitRect(parts, solved, key)
    local p = solved.placements[key]
    if not (p and p.owner == "dui" and p.frame and p.width > 0 and p.height > 0) then return end
    local r, box = solved.mainhand, p.frame
    local x, y = box.left, box.bottom
    if ns.Layout:Stored(key, true) then
        local saved = ns.Layout:Placement(key)
        local zone = solved.zones[saved.zone]
        if not (zone and LayoutMath.POINTS[saved.point] and LayoutMath.POINTS[saved.relPoint]
            and type(saved.x) == "number" and type(saved.y) == "number") then return end
        box = LayoutMath.Resolve(zone, saved.point, saved.relPoint, saved.x, saved.y, p.width, p.height)
        x, y = box.left - r.left, box.bottom - r.bottom
    end
    local sx, sy = parts.size[1] / r.width, parts.size[2] / r.height
    if x >= 0 and y >= 0 and x+p.width <= r.width and y+p.height <= r.height then
        return {left=x*sx, bottom=y*sy, width=p.width*sx, height=p.height*sy}
    end
end

function Zones.ProjectUnits(picture)
    local parts = made[picture]
    local layout = ns.Layout
    local s = layout and layout.Zones and layout.Zones:Get()
    local live = s and s.mainhand and s.mainhandLayout == parts.mainhandName
        and (layout:Arrangements().layout or "centered") == parts.mainhandName
    if not live and not parts.projected then return end
    parts.projected = live or nil
    local player = live and Zones.UnitRect(parts,s,"unit.player")
    local target = live and Zones.UnitRect(parts,s,"unit.target")
    for key, group in pairs(parts.units) do
        local rect = key == "player" and player or key == "target" and target or group
        local left, bottom = rect.left, rect.bottom
        -- Keep the two pieces attached to the player in Style/Screens.lua.
        if key == "cast" and player then
            local top = player.bottom + player.height
            if target then top = math.max(top, target.bottom + target.height) end
            bottom = top + 4
        elseif key == "grid" and player then
            left = math.max(0, player.left + player.width - group.width)
        end
        local ratio = rect.width / group.width
        for _, item in ipairs(group) do
            local frame, z, scale = item.frame, item.zone, item.scale * ratio
            z.left, z.bottom = left + (item.left-group.left)*ratio, bottom + (item.bottom-group.bottom)*ratio
            z.right, z.top = z.left + (item.right-item.left)*ratio, z.bottom + (item.top-item.bottom)*ratio
            frame:SetScale(scale)
            frame:ClearAllPoints()
            frame:SetPoint("BOTTOMLEFT", parts.canvas, "BOTTOMLEFT", z.left/scale, z.bottom/scale)
        end
        for _, box in ipairs({parts.places[key], group.box}) do
            box.left, box.bottom, box.width, box.height = left, bottom, rect.width, rect.height
        end
    end
end

function Zones.SyncPictures()
    for picture in pairs(Zones.mainhandVisible) do Zones.ProjectUnits(picture) end
end
ns.Events:On("style.mainhand", "LAYOUT_CHANGED", Zones.SyncPictures)
ns.Events:On("style.mainhand", "LAYOUT_STORED", Zones.SyncPictures)

function Zones.WatchPicture(picture)
    local function show()
        Zones.mainhandVisible[picture] = true
        Zones.ProjectUnits(picture)
    end
    picture:HookScript("OnShow", show)
    picture:HookScript("OnHide", function() Zones.mainhandVisible[picture] = nil end)
    if picture:IsVisible() then show() end
end
