-- Titan Panel bridge. The popup exclusion is independent of short-bar recovery.
-- Titan's full-width bars derive their size from two anchors, so automatic popup recovery would
-- collapse that rectangle if it replaced them with one point. A bar is the global frame whose
-- TitanBarData entry names it (frame_name); it keeps its position (frame rule preservePopup).
-- Registered on every client, like the check it replaces; the store is read when asked.

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or API.BRIDGE_CONTRACT ~= 1 or type(API.RegisterAddonData) ~= "function" then return end

API.RegisterAddonData("Titan", {
    frameRules = {
        preservePopup = { { index = { "TitanBarData", "frame_name" } } },
    },
})

-- Titan 9.3.7 calls SetStrata after selecting BarVars, then ShowPlugins checks
-- movable bars against UIParent and saves even an intermediate edge snap.
-- Observe only the first profile load. Never persist a second set of positions.
local Shared = API.GetBridgeNamespace and API.GetBridgeNamespace("Shared")
if not Shared or not Shared.HookOnce or not API.UpdateBridgePoint then return end
local bridge = { contract = API.BRIDGE_CONTRACT }
local pending, started, finished, captured = {}, false, false, false
local restored = 0

local function snapshot()
    if finished or captured then return end
    captured = true
    if InCombatLockdown() or not API.GetGameRect().isSpanned or type(TitanBarDataVars) ~= "table" then return end
    for name, data in pairs(TitanBarData or {}) do
        local v, f = TitanBarDataVars[name], _G[name]
        if data.user_move and data.frame_name == name and f and v and v.show
            and type(v.off_x) == "number" and type(v.off_y) == "number" and type(v.off_w) == "number"
            and v.off_x >= 0 and v.off_y >= 0 and v.off_w > 0 then
            pending[f] = {name=name, entry=v, x=v.off_x, y=v.off_y, w=v.off_w, scale=v.tscale}
        end
    end
end

local function atEdge(before, after, size, limit)
    return before + size > limit and after < before and math.abs(after + size - limit) < 2
end

local function observe(f, reset, x, y, width)
    local p = pending[f]
    if not p then return end
    if reset or not Shared.Near(width, p.w) or TitanBarDataVars[p.name] ~= p.entry
        or p.scale ~= p.entry.tscale or type(x) ~= "number" or type(y) ~= "number" then
        pending[f] = nil
        return
    end
    if p.snapX then
        if x ~= p.snapX or y ~= p.snapY then pending[f] = nil end
        return
    end
    local right, top = UIParent:GetRight(), UIParent:GetTop()
    local clippedX = atEdge(p.x, x, width, right)
    local clippedY = atEdge(p.y, y, f:GetHeight(), top)
    if (not clippedX and math.abs(x-p.x) > 1) or (not clippedY and math.abs(y-p.y) > 1) then
        pending[f] = nil
    elseif clippedX or clippedY then
        p.snapX, p.snapY = x, y
        p.right, p.top = clippedX and right, clippedY and top
    end
end

local function fits(p, f, rect)
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return p.x*k >= rect.left and (p.x+p.w)*k <= rect.right
        and p.y*k >= rect.bottom and (p.y+f:GetHeight())*k <= rect.top
end

local function restore(f, p, game, workspaces)
    local v = p.entry
    local data = TitanBarData and TitanBarData[p.name]
    local vars = Titan_G and Titan_G.vars
    if not p.snapX or not data or data.frame_name ~= p.name or not data.user_move
        or not vars or type(vars.SetBarPos) ~= "function" or not TitanBarDataVars
        or _G[p.name] ~= f or TitanBarDataVars[p.name] ~= v or not v.show
        or v.off_x ~= p.snapX or v.off_y ~= p.snapY
        or not Shared.Near(v.off_w, p.w) or v.tscale ~= p.scale
        or (f.IsForbidden and f:IsForbidden()) or f.isMoving or not f:IsShown()
        or f:GetNumPoints() ~= 1 or not Shared.Near(f:GetWidth(), p.w) then return end
    local point, parent, rel, x, y = f:GetPoint(1)
    if point ~= "BOTTOMLEFT" or parent ~= UIParent or rel ~= point
        or not Shared.Near(x, p.snapX) or not Shared.Near(y, p.snapY) then return end
    local right, top = UIParent:GetRight(), UIParent:GetTop()
    if (p.right and right <= p.right) or (p.top and top <= p.top)
        or p.x+p.w > right or p.y+f:GetHeight() > top then return end
    local visible = fits(p, f, game)
    for _, rect in ipairs(workspaces) do visible = visible or fits(p, f, rect) end
    if not visible then return end

    local target = {point, parent, rel, p.x, p.y}
    if not API.UpdateBridgePoint("Titan", "shortBar", f, target) then return end
    -- Titan owns the saved record. A post-hook may fail after Titan has
    -- committed, so verify the stored position before deciding to roll back.
    API.CallBridgeFeature("Titan", "saveShortBar", vars.SetBarPos, f, false, p.x, p.y, p.w)
    if v.off_x ~= p.x or v.off_y ~= p.y then
        API.UpdateBridgePoint("Titan", "undoShortBar", f, {point, parent, rel, x, y})
        return
    end
    restored = restored + 1
end

local function settle()
    local bars = pending
    pending, finished = {}, true
    if not next(bars) or InCombatLockdown() or API.IsLoggingOut() or API.IsGeometryTransitionActive() then return end
    local game = API.GetGameRect()
    if not game.isSpanned then return end
    local workspaces = API.GetWorkspaceRects()
    for f, p in pairs(bars) do API.CallBridgeFeature("Titan", "restoreShortBar", restore, f, p, game, workspaces) end
end

function bridge:RefreshScale()
    if finished or captured or not Titan_G or not API.GetGameRect().isSpanned then return end
    local vars = Titan_G.vars
    if not vars or not Shared.HookOnce(vars, "SetBarPos", "Titan", observe) then return end
    Shared.HookOnce(vars, "SetStrata", "Titan", snapshot)
end

function bridge:BeginSession()
    if started or not C_Timer then return end
    started = true
    if not Titan_G then finished = true; return end
    self:RefreshScale()
    C_Timer.After(1, function() API.CallBridgeFeature("Titan", "settleShortBars", settle) end)
end

function bridge:GetDiagnostics()
    if captured then return "TitanShortRestores=" .. restored end
end

API.RegisterBridge("Titan", bridge)
