--[[
    EllesmereUI DataBars bars are vendor HUD (Bridges/EllesmereUI/Bridge.lua,
    frame rule externalHUD).

    EllesmereUIDataBars 9.4 creates each bar as CreateFrame("Frame",
    "EllesmereUIDataBarsBar" .. id, UIParent) with SetMovable(true) and places it
    with SetPoint only (never StartMoving, so IsUserPlaced stays false); a bar
    without a saved position sits at CENTER of UIParent, offset 0,0. The generic
    popup rescue of Core/SeamRedirect.lua skips a root only when
    IsExternallyOwnedHUDFrame or ShouldPreservePopupPosition says so; otherwise
    it moves a root at CENTER 0,0, or one reaching above the game rectangle, onto
    the centre of Mainhand (tests/party-editmode-and-void-rescue.lua proves that
    externalHUD roots are skipped there).
--]]

UIParent = {}
local addon = {}
assert(loadfile("Core/HUDCompatibility.lua"))("Offhand", addon)
dofile("tests/support/core-bridges.lua").Load(addon, { "Bridges/EllesmereUI/Bridge.lua" })
local hud = addon.HUDCompatibility

local function Frame(name)
    return {
        GetName = function() return name end,
        GetNumPoints = function() return 1 end,
        IsUserPlaced = function() return false end,
    }
end

for _, name in ipairs({ "EllesmereUIDataBarsBar1", "EllesmereUIDataBarsBar27" }) do
    local bar = Frame(name)
    assert(hud.IsExternallyOwnedHUDFrame(bar, name) == true, name .. " must be externally owned HUD")
    assert(hud.IsExternallyOwnedHUDFrame(bar) == true, name .. " must be recognised from its own name")
end
for _, name in ipairs({ "EllesmereUIDataBarsTip", "EllesmereUIDataBarsTipActions", "EllesmereUIDataBarsBar",
    "EllesmereUIDataBarsBarX", "MyEllesmereUIDataBarsBar1" }) do
    assert(hud.IsExternallyOwnedHUDFrame(Frame(name), name) == false, name .. " must not be externally owned HUD")
end
assert(hud.IsExternallyOwnedHUDFrame({}, "EllesmereUIPlayerAuraBars_Buffs") == true,
    "the aura bar roots must stay externally owned HUD")

print("PASS: EllesmereUI DataBars bars are vendor HUD the generic popup rescue leaves alone")
