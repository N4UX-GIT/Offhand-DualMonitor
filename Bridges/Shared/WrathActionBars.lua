-- Original Windows Wrath can render a padded window whose lower half is off both monitors.
-- Leave visibility, secure buttons, paging and provider profile data with their owners.
local _, Offhand = ...
if not Offhand.isLegacyWrath or Offhand.clientBuild ~= "12340" or type(C_Realm) == "table" then return end

local Bars = {}
Offhand.WrathActionBars = Bars
local moved = setmetatable({}, {__mode = "k"})

local function VisitBartender(visit)
    local module = Bartender4 and type(Bartender4.GetModule) == "function" and Bartender4:GetModule("ActionBars", true)
    if module and type(module.actionbars) == "table" then
        for id, bar in pairs(module.actionbars) do
            if type(id) == "number" and type(bar) == "table" and bar.GetPoint and bar.module == module then
                visit("Bartender4", id, bar)
            end
        end
    end
end

local function VisitDominos(visit)
    local registry = Dominos and Dominos.Frame
    if registry and type(registry.GetAll) == "function" then
        local iter, state, first = registry:GetAll()
        if type(iter) ~= "function" then return end
        for id, bar in iter, state, first do
            if type(id) == "number" and type(bar) == "table" and bar.GetPoint and bar.id == id then
                visit("Dominos", id, bar)
            end
        end
    end
end

local function VisitBars(visit)
    Offhand.API.CallBridgeFeature("Bartender4", "enumerate", VisitBartender, visit)
    Offhand.API.CallBridgeFeature("Dominos", "enumerate", VisitDominos, visit)
end

local function OurAnchor(bar, rec)
    if bar:GetNumPoints() ~= 1 then return false end
    local point, relative, rp, x, y = bar:GetPoint()
    return point == rec.point and relative == UIParent and rp == rec.rp
        and math.abs(x - rec.appliedX) < 0.01 and math.abs(y - rec.appliedY) < 0.01
end

local function Release(bar, rec)
    if OurAnchor(bar, rec) then
        if not Offhand.API.UpdateBridgePoint(rec.provider, "restore." .. rec.id, bar,
            {rec.point, UIParent, rec.rp, rec.x, rec.y}) then return end
    end
    moved[bar] = nil
end

local function Intersects(l, b, w, h, left, bottom, right, top)
    return l < right and l + w > left and b < top and b + h > bottom
end

local function Fit(bar, m, provider, id)
    local rec = moved[bar]
    if rec and not OurAnchor(bar, rec) then moved[bar], rec = nil, nil end
    if not bar:IsShown() or bar:GetNumPoints() ~= 1 or bar:GetParent() ~= UIParent then return end
    local point, relative, rp, x, y = bar:GetPoint()
    if relative and relative ~= UIParent then return end
    local l, t, w, h = Offhand.WorkspaceRegions:FrameRect(bar)
    if not l or w <= 0 or h <= 0 then return end
    local scale = bar:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if rec then
        l, t = l - (x - rec.x) * scale, t - (y - rec.y) * scale
        x, y = rec.x, rec.y
    end
    local b = t - h
    if Intersects(l, b, w, h, m.gameLeft, m.gameBottom, m.gameRight, m.gameTop)
        or Intersects(l, b, w, h, m.workspaceLeft, m.workspaceBottom, m.workspaceRight, m.workspaceTop) then
        if rec then Release(bar, rec) end
        return
    end
    local dx, dy = Offhand.API.GetGameAnchorDelta(rp)
    -- Preserve the owner's offset within Mainhand, clamping only when an old
    -- custom offset would leave the rescued bar outside the playable rectangle.
    dx = math.max(m.gameLeft - l, math.min(dx, m.gameRight - w - l))
    dy = math.max(m.gameBottom - b, math.min(dy, m.gameTop - h - b))
    local newX, newY = x + dx / scale, y + dy / scale
    if rec and math.abs(newX - rec.appliedX) < 0.01 and math.abs(newY - rec.appliedY) < 0.01 then return end
    if not Offhand.API.UpdateBridgePoint(provider, "position." .. id, bar,
        {point, UIParent, rp, newX, newY}) then return end
    local nextAnchor = {point = point, rp = rp, x = x, y = y, appliedX = newX, appliedY = newY,
        provider = provider, id = id}
    moved[bar] = nextAnchor
end

function Bars:Update(m)
    if InCombatLockdown() then return end
    if not (m and m.companionTopology and m.topologyMode == "DUAL_DISPLAY" and not m.workspaceRegions) then
        for bar, rec in pairs(moved) do
            Offhand.API.CallBridgeFeature(rec.provider, "release." .. rec.id, Release, bar, rec)
        end
        return
    end
    VisitBars(function(provider, id, bar)
        Offhand.API.CallBridgeFeature(provider, "bar." .. id, Fit, bar, m, provider, id)
    end)
end

function Bars:Report()
    for _, name in ipairs({"Dominos", "Bartender4"}) do
        Offhand:Print("%s | loaded=%s | version=%s", name, tostring(IsAddOnLoaded(name) and true or false),
            tostring(GetAddOnMetadata(name, "Version") or "?"))
    end
    local count = 0
    VisitBars(function(provider, id, bar)
        count = count + 1
        local surface = provider == "Dominos" and bar.header or bar
        local x, top, w, h = Offhand.WorkspaceRegions:FrameRect(bar)
        local alpha = surface.GetEffectiveAlpha and surface:GetEffectiveAlpha() or surface:GetAlpha()
        Offhand:Print("%s %d | visible=%s | alpha=%.2f | rect=%s | moved=%s", provider, id,
            tostring(surface:IsVisible() and true or false), alpha,
            x and string.format("%.0f,%.0f %.0fx%.0f", x, top-h, w, h) or "unknown",
            tostring(moved[bar] ~= nil))
    end)
    if count == 0 then Offhand:Print("No active Bartender4 or Dominos action bars found.") end
end
