-- Manners bridge (built into Offhand).
-- Manners opens its buff prompt, its windows and its move tools on UIParent's centre, top, bottom
-- or left edge, which with Offhand is the seam between monitors or the far monitor:
-- - the buff prompt MannersPrompt (Prompt/Panel.lua Prompt:ApplyStyle: the saved point at the
--   saved offsets divided by the prompt's scale; Core.lua defaults BOTTOM 0,300 and the presets
--   of ns.POSITION_PRESETS, TOPRIGHT -20,-220 and CENTER 0,-140),
-- - the consumables button MannersSupplies of Manners: My Buffs while it is not attached to the
--   prompt (Modules/MyBuffs/Supplies.lua Place; Core.lua defaults BOTTOM -170,300),
-- - the move bar MannersCombatPromptMover and its toast (Prompt/MoveBar.lua Mover.Bar: TOP 0,-14
--   and BOTTOM 0,36),
-- - the favour ledger MannersLedger (Ledger.lua Place: LEFT 40,40), the given box
--   MannersGivenBox (LedgerBox.lua Place: TOP 0,-120), the author's seal MannersAuthorSeal
--   (Clicks.lua ShowSeal: CENTER 0,170), the options window MannersOptions (Options/Window/
--   Window.lua Place: CENTER), the bug report MannersBugReport (Options/BugReport.lua) and the
--   links window MannersLinks (Options/Links.lua, both CENTER).
-- This file moves each of them to the same spot of the game rectangle while it still sits at the
-- addon's default (or where this file last put it). The prompt's three shipped places are three
-- fitters, so each keeps its own record of where it put the prompt (as Bridges/LoreForever does
-- for its move bar). The prompt and the consumables button are secure buttons: the shared fitter
-- never moves them in combat.
-- The options window stores its current anchor when a drag or a press of its sizing grip ends
-- (Options/Window/Window.lua UI.Dropped). For a window this file moved and that still sits there,
-- those are its offsets, not the player's: while the stored offsets are exactly the ones it gave,
-- this file writes the default 0,0 back (read through MannersAPI:GetDB(), Modules.lua).
-- Left alone: a prompt, button or window the player placed (other offsets or another point pair);
-- MannersPromptSpot (Prompt/Move.lua PromptMove.Anchor and SnapAnchor), the frame the combat
-- cards, the fight buttons and an attached consumables button hang on: Manners puts it on the
-- prompt's centre in absolute coordinates from ApplyStyle and at the end of every fight, which
-- has no fixed default and no public hook, so those stay where the prompt was until the next fight
-- ends; the "Keep the new places?" layer MannersMoveAsk (Prompt/MoveBar.lua), a full-screen dim
-- layer that takes the mouse; the move grid MannersCardGrid and its guide lines, the middle snap,
-- the limits and typed places (Prompt/Move.lua), all worked out from the whole spanned screen; the
-- achievement toast (Modules/Achievements/Achievements.lua), a file-local frame no table reaches;
-- the options choice list catcher (Options/Window/WidgetsChoice.lua); frames on the prompt.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Manners") then return end

-- Prompt/Panel.lua ApplyStyle: the stored offsets are divided by the prompt's own scale.
local function scaled(x, y)
    return function(frame)
        local s = frame:GetScale()
        if type(s) == "number" and s > 0 then return x / s, y / s end
    end
end

-- MannersAPI:GetDB() (Modules.lua) is the AceDB object; global.window is the options window's
-- stored anchor (Options/Window/Window.lua UI.State), when it is the CENTER pair.
local function optionsPlace()
    local api = _G.MannersAPI
    if type(api) ~= "table" or type(api.GetDB) ~= "function" then return nil end
    local db = api:GetDB()
    local global = type(db) == "table" and db.global
    local s = type(global) == "table" and global.window
    if type(s) ~= "table" or s.point ~= "CENTER" or (s.relPoint or s.point) ~= "CENTER" then return nil end
    return s
end

-- Both actionable buttons are secure. A geometry refresh in combat must leave
-- the buttons under Manners' control before reading their anchors.
local function secureButton(name)
    return function()
        if not InCombatLockdown() then return _G[name] end
    end
end

local prompt = secureButton("MannersPrompt")
-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    MannersPrompt = { "BOTTOM", "BOTTOM", default = scaled(0, 300), get = prompt },     -- Prompt/Panel.lua ApplyStyle ("Above the action bars")
    MannersSupplies = { "BOTTOM", "BOTTOM", -170, 300, get = secureButton("MannersSupplies") },                   -- Modules/MyBuffs/Supplies.lua Place
    MannersCombatPromptMover = { "TOP", "TOP", 0, -14 },                   -- Prompt/MoveBar.lua Mover.Bar
    ["Manners move toast"] = { "BOTTOM", "BOTTOM", 0, 36, get = function() -- Prompt/MoveBar.lua Mover.Bar (bar.toast)
        local bar = _G.MannersCombatPromptMover
        local toast = type(bar) == "table" and bar.toast
        return type(toast) == "table" and toast or nil
    end },
    MannersLedger = { "LEFT", "LEFT", 40, 40 },                            -- Ledger.lua Place
    MannersGivenBox = { "TOP", "TOP", 0, -120 },                           -- LedgerBox.lua Place
    MannersAuthorSeal = { "CENTER", "CENTER", 0, 170 },                    -- Clicks.lua ShowSeal
    MannersOptions = { "CENTER", "CENTER", 0, 0,                           -- Options/Window/Window.lua Place
        saved = {
            read = function()
                local s = optionsPlace()
                if s and type(s.x) == "number" and type(s.y) == "number" then return s.x, s.y end
            end,
            write = function(x, y)
                local s = optionsPlace()
                if s then s.x, s.y = x, y end
            end,
        } },
    MannersBugReport = { "CENTER", "CENTER", 0, 0 },                       -- Options/BugReport.lua Build
    MannersLinks = { "CENTER", "CENTER", 0, 0 },                           -- Options/Links.lua Build
})
-- Core.lua ns.POSITION_PRESETS "Under the minimap" and "Middle of the screen": the same prompt,
-- so a fitter each.
local promptMinimap = Shared.NewAnchorFitter({
    MannersPrompt = { "TOPRIGHT", "TOPRIGHT", default = scaled(-20, -220), get = prompt },   -- Prompt/Panel.lua ApplyStyle
})
local promptCentre = Shared.NewAnchorFitter({
    MannersPrompt = { "CENTER", "CENTER", default = scaled(0, -140), get = prompt },         -- Prompt/Panel.lua ApplyStyle
})
local bridge = {}

function bridge:Refresh(reason)
    fitter:Refresh()
    promptMinimap:Refresh()
    promptCentre:Refresh()
end

function bridge:GetDiagnostics()
    return Shared.Describe("MannersAnchors", fitter) .. " " .. Shared.Describe("MannersPromptMinimap", promptMinimap)
        .. " " .. Shared.Describe("MannersPromptCentre", promptCentre)
end

if Shared.Register("Manners", bridge, fitter, { "Manners_MyBuffs" }) then bridge:Refresh("load") end
