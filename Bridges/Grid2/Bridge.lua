-- Grid2 bridge (built into Offhand).
-- Grid2 keeps its raid frame container Grid2LayoutFrame (GridLayout.lua) on UIParent at a spot
-- saved in the current theme's profile (Grid2Layout.db.profile: anchor, PosX, PosY, in root
-- units). Grid2Layout:RestorePosition puts it there on every layout load (PlaceHeaders), after a
-- drag and from the options; a fresh install is TOPLEFT 500,-200 (Grid2Layout.defaultDB) over the
-- frame's effective scale (GetFramePosition). With Offhand, UIParent spans every monitor, so with
-- a monitor left of Mainhand the raid frames open on that monitor.
-- This file moves the container to the same spot of the game rectangle only while it sits at that
-- fresh-install spot (or where this file last put it), and never in combat (it holds secure group
-- headers). A post-hook on Grid2Layout:RestorePosition fits it right after Grid2's own re-anchor.
-- Grid2Layout:SavePosition also runs without a drag (the position sliders and the Layout Anchor
-- choice in Options/modules/themes/GridGeneral.lua, GridLayout.lua ResetPosition) and measures the
-- frame where it stands, so after a fit it would store the moved spot. A post-hook on it writes
-- the fresh-install spot back, in the units of the anchor Grid2 just saved under, whenever the
-- saved values are that measure of the container still where this file put it. That write
-- touches only PosX and PosY, no frame, so it also runs in combat.
-- Left alone: a container the player dragged, set with the sliders, re-anchored or reset (Reset
-- Position saves the middle of the whole span); a layout with detached headers, whose spots
-- GetFramePosition and SavePosition keep in profile.Positions; the detached headers themselves;
-- the options window and first-run dialog (AceGUI, Bridges/Ace3); the Grid2LDB menu.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Grid2") then return end

local LAYOUT = "Grid2LayoutFrame"

-- The current theme's layout settings (GridLayout.lua OnModuleInitialize, UpdateTheme). Read on
-- every call: a theme switch replaces the table.
local function profile()
    local layout = _G.Grid2Layout
    local db = type(layout) == "table" and layout.db
    local p = type(db) == "table" and db.profile
    return type(p) == "table" and p or nil
end

-- What SavePosition (GridLayout.lua) stores for anchor a when the container's top-left corner is
-- at left, top (its GetLeft, GetTop): the same formula, with GetRight = left + width and
-- GetBottom = top - height.
local function measure(f, a, left, top)
    local s, t = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local w, h = f:GetWidth(), f:GetHeight()
    if type(a) ~= "string" or type(left) ~= "number" or type(top) ~= "number" or type(w) ~= "number"
        or type(h) ~= "number" or type(s) ~= "number" or type(t) ~= "number" then return nil end
    local x = (a:find("LEFT") and left * s)
        or (a:find("RIGHT") and (left + w) * s - UIParent:GetWidth() * t)
        or (left + w / 2) * s - UIParent:GetWidth() / 2 * t
    local y = (a:find("BOTTOM") and (top - h) * s)
        or (a:find("TOP") and top * s - UIParent:GetHeight() * t)
        or (top - h / 2) * s - UIParent:GetHeight() / 2 * t
    return x, y
end

-- True while the SavePosition post-hook puts a save of the moved spot back.
local saving = false

local fitter = Shared.NewAnchorFitter({
    -- GridLayout.lua RestorePosition: SetPoint(anchor, PosX / s, PosY / s) on UIParent
    [LAYOUT] = { "TOPLEFT", "TOPLEFT",
        get = function()
            -- Secure group headers inside: in combat only the save post-hook sees the container.
            if InCombatLockdown() and not saving then return nil end
            local f = _G[LAYOUT]
            -- headerPosKey: a layout with detached headers (GridLayout.lua SetupMainFrame)
            if type(f) ~= "table" or f.headerPosKey ~= nil then return nil end
            return f
        end,
        default = function(f)                                       -- defaultDB PosX = 500, PosY = -200 (GridLayout.lua)
            local s = f:GetEffectiveScale()
            if type(s) == "number" and s > 0 then return 500 / s, -200 / s end
        end,
        saved = {
            -- While PosX, PosY are what SavePosition measures of the container as it stands (also
            -- when the screen clamp moved it off its anchor): the anchor's offsets.
            read = function(f)
                local p = profile()
                if not p or type(p.PosX) ~= "number" or type(p.PosY) ~= "number" or f:GetNumPoints() ~= 1 then
                    return nil
                end
                local x, y = measure(f, p.anchor, f:GetLeft(), f:GetTop())
                if not (Shared.Near(p.PosX, x) and Shared.Near(p.PosY, y)) then return nil end
                local _, _, _, ox, oy = f:GetPoint(1)
                return ox, oy
            end,
            -- What SavePosition would store, under the anchor it just saved, for the container
            -- at TOPLEFT offsets x, y of UIParent.
            write = function(x, y, f)
                local p, s = profile(), f:GetEffectiveScale()
                if not p or type(s) ~= "number" or s <= 0 then return end
                local px, py = measure(f, p.anchor, x, UIParent:GetHeight() * UIParent:GetEffectiveScale() / s + y)
                if px then p.PosX, p.PosY = px, py end
            end,
        } },
})
local bridge = {}

local function hook()
    local layout = _G.Grid2Layout
    if type(layout) ~= "table" then return end
    -- The container is protected, so the fitter has no OnShow or SetPoint hook on it.
    Shared.HookOnce(layout, "RestorePosition", "Grid2", function() fitter:Fit(LAYOUT) end)
    -- SavePosition(header) saves a detached header in profile.Positions: not this spot. Also in
    -- combat (the position sliders work there): the write touches no frame.
    Shared.HookOnce(layout, "SavePosition", "Grid2", function(_, header)
        if header ~= nil then return end
        saving = true
        fitter:KeepSaved(LAYOUT)
        saving = false
    end)
end

function bridge:Refresh(reason)
    hook()
    fitter:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("Grid2Anchors", fitter) .. " Grid2Saves=" .. tostring(fitter.saves)
end

if Shared.Register("Grid2", bridge, fitter) then bridge:Refresh("load") end
