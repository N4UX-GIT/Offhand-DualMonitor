-- Load only in a local QA addon. Call once per checkpoint, out of combat.
-- Return geometry and reason codes without retaining frames or profiles.
local _, qa = ...

function qa.CaptureElvUICopy(api)
    if InCombatLockdown() then return nil, "combat" end
    local hud = api.GetBridgeNamespace("HUD")
    local adapter = api.GetBridgeNamespace("ElvUI").Transfer
    if not adapter then return nil, "unavailable" end
    local rows, reason, context = adapter:Preview("copy")
    if not rows then return nil, reason end
    if context.block then return nil, context.block end

    local rect = context.rect
    local snapshot = {scale = hud.Scale(UIParent), left = rect.left, bottom = rect.bottom,
        right = rect.right, top = rect.top, screenWidth = rect.screenWidth, screenHeight = rect.screenHeight}
    local menu = MicroMenuContainer
    local scale = hud.Scale(menu)
    if scale and snapshot.scale then
        snapshot.menuWidth = menu:GetWidth() * scale / snapshot.scale
        snapshot.menuHeight = menu:GetHeight() * scale / snapshot.scale
    end
    for _, row in ipairs(rows) do
        local key = row.map.key
        if key == "ElvAB_1" or key == "ElvUF_PlayerMover" then
            local position = row.position
            local sample = {reason = row.reason, mover = row.current, group = row.groupCurrent,
                origin = row.origin, point = row.point, relativePoint = row.relativePoint,
                ratio = row.ratio, x = position and position.x, y = position and position.y}
            snapshot[key] = sample
            if row.current and row.frame and row.ratio then
                local _, _, _, currentX, currentY = row.frame:GetPoint()
                sample.currentX, sample.currentY = currentX, currentY
                local anchor, x, y = hud.Position(context, row.map, row.frame)
                if anchor then
                    local dx, dy = hud.PointOrigin(anchor.point, 0, 0, row.current.width, row.current.height)
                    sample.nativePoint, sample.nativeX, sample.nativeY = anchor.point, x, y
                    sample.unclampedLeft, sample.unclampedBottom = x - dx, y - dy
                end
            end
        end
    end
    return snapshot
end
