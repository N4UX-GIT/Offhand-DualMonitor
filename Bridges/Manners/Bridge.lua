-- Manners bridge (built into Offhand).
-- Manners opens its buff prompt, its windows and its move tools on UIParent's centre, top, bottom
-- or left edge, which with Offhand is the seam between monitors or the far monitor:
-- - the buff prompt MannersPrompt (Prompt/Panel.lua Prompt:ApplyStyle: the saved point at the
--   saved offsets divided by the prompt's scale; Core.lua defaults BOTTOM 0,300 and the presets
--   of ns.POSITION_PRESETS, TOPRIGHT -20,-220 and CENTER 0,-140),
-- - the consumables button MannersSupplies of Manners: My Buffs while it is not attached to the
--   prompt (Modules/MyBuffs/Supplies.lua Place; Core.lua defaults BOTTOM -170,300),
-- - the move bar MannersCombatPromptMover and its toast (Prompt/MoveBar.lua Mover.Bar: TOP 0,-14
--   and BOTTOM 0,36; Mover.PlaceBar puts the bar at TOP 0,-14 or BOTTOM 0,14 and the toast back at
--   BOTTOM 0,36 as every move opens, or on the bar when the bar is at the foot),
-- - the favour ledger MannersLedger (Ledger.lua Place: LEFT 40,40), the given box
--   MannersGivenBox (LedgerBox.lua Place: TOP 0,-88), the author's seal MannersAuthorSeal
--   (Clicks.lua ShowSeal: CENTER 0,170), the options window MannersOptions (Options/Window/
--   Window.lua Place: CENTER), the bug report MannersBugReport (Options/BugReport.lua Build: TOP
--   0,-40), the links window MannersLinks (Options/Links.lua: CENTER), the ledger copy window
--   MannersLedgerCopy (LedgerCopy.lua: CENTER) and the first setup MannersFirstSetup
--   (Options/Window/FirstSetup.lua Build: CENTER 0,20; Size puts it at TOP 0,-16 for a step that
--   shows the screen and back).
-- This file moves each of them to the same spot of the game rectangle while it still sits at the
-- addon's default (or where this file last put it). The move bar, its toast and the first setup
-- are re-anchored as they open, so their SetPoint is post-hooked and they are fitted at once. The
-- prompt's three shipped places are three fitters, so each keeps its own record of where it put
-- the prompt (as Bridges/LoreForever does for its move bar). The prompt and the consumables button
-- are secure buttons: the shared fitter never moves them in combat.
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
-- achievement banner and the pinned goals strip of the optional Manners: Achievements module
-- (Modules/Achievements/Banner.lua and Strip.lua, unnamed frames placed by Place.lua); the options
-- choice list catcher (Options/Window/WidgetsChoice.lua); frames on the prompt.
-- Read against Manners 1.17.3.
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

-- Ledger.lua stores a drag in character data. Even a saved position exactly
-- matching the shipped offsets belongs to the player.
local ledgerDefault = scaled(40, 40)
local function ledgerOffsets(frame)
    local api = _G.MannersAPI
    local db = type(api) == "table" and type(api.GetDB) == "function" and api:GetDB()
    local ledger = type(db) == "table" and type(db.char) == "table" and db.char.ledger
    if type(ledger) == "table" and ledger.window ~= nil then return end
    return ledgerDefault(frame)
end

local prompt = secureButton("MannersPrompt")
-- frame name -> { point, relativePoint, x, y }: the addon's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    MannersPrompt = { "BOTTOM", "BOTTOM", default = scaled(0, 300), get = prompt },     -- Prompt/Panel.lua ApplyStyle ("Below my character")
    MannersSupplies = { "BOTTOM", "BOTTOM", -170, 300, get = secureButton("MannersSupplies") },                   -- Modules/MyBuffs/Supplies.lua Place
    MannersCombatPromptMover = { "TOP", "TOP", 0, -14, refit = true,      -- Prompt/MoveBar.lua Mover.Bar, Mover.PlaceBar
        also = { { "BOTTOM", "BOTTOM", 0, 14 } } },                        -- Mover.PlaceBar, at the foot
    ["Manners move toast"] = { "BOTTOM", "BOTTOM", 0, 36, refit = true, get = function() -- Prompt/MoveBar.lua Mover.Bar, Mover.PlaceBar (bar.toast)
        local bar = _G.MannersCombatPromptMover
        local toast = type(bar) == "table" and bar.toast
        return type(toast) == "table" and toast or nil
    end },
    MannersLedger = { "LEFT", "LEFT", default = ledgerOffsets },                            -- Ledger.lua Place
    MannersGivenBox = { "TOP", "TOP", 0, -88 },                            -- LedgerBox.lua Place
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
    MannersBugReport = { "TOP", "TOP", 0, -40 },                           -- Options/BugReport.lua Build
    MannersLinks = { "CENTER", "CENTER", 0, 0 },                           -- Options/Links.lua Build
    MannersLedgerCopy = { "CENTER", "CENTER", 0, 0 },                      -- LedgerCopy.lua Build
    MannersFirstSetup = { "CENTER", "CENTER", 0, 20, refit = true,         -- Options/Window/FirstSetup.lua Build
        also = { { "TOP", "TOP", 0, -16 } } },                             -- FirstSetup.lua Size, a small step
})
-- Core.lua ns.POSITION_PRESETS "Under the minimap" and "Middle of the screen": the same prompt,
-- so a fitter each.
local promptMinimap = Shared.NewOwnedFitter("Manners", {
    MannersPrompt = { "TOPRIGHT", "TOPRIGHT", default = scaled(-20, -220), get = prompt },   -- Prompt/Panel.lua ApplyStyle
})
local promptCentre = Shared.NewOwnedFitter("Manners", {
    MannersPrompt = { "CENTER", "CENTER", default = scaled(0, -140), get = prompt },         -- Prompt/Panel.lua ApplyStyle
})
-- A native clamp changes the displayed rectangle without replacing the prompt's
-- CENTER point. Its drag handle follows via SetAllPoints. Manners reads the
-- displayed centre when the player explicitly places the prompt in Move mode.
local held
local function paddingInsets(f)
    local m = API.GetViewportMetrics()
    if not m or not m.isSpanned or not m.paddedDualDisplay or not m.controllerAimActive
        or m.topologyStatus ~= "READY" or not API.IsEnabled() or API.IsHUDEditing()
        or not Shared.Near(m.screenWidth, UIParent:GetWidth())
        or not Shared.Near(m.gameBottom, 0) or not Shared.Near(m.workspaceBottom, 0)
        or not Shared.Near(m.gameTop, m.screenHeight) or not Shared.Near(m.workspaceTop, m.screenHeight)
        or not (Shared.Near(m.gameRight, m.workspaceLeft) or Shared.Near(m.workspaceRight, m.gameLeft)) then return end
    local api = _G.MannersAPI
    local profile = type(api) == "table" and type(api.GetProfile) == "function" and api:GetProfile()
    local p = type(profile) == "table" and profile.prompt
    if type(p) ~= "table" or p.point ~= "CENTER" or p.relPoint ~= "CENTER"
        or type(p.x) ~= "number" or type(p.y) ~= "number" or f:GetNumPoints() ~= 1
        or f:GetParent() ~= UIParent or not f:IsClampedToScreen() then return end
    local point, parent, relative, x, y = f:GetPoint()
    local scale, width = f:GetScale(), f:GetWidth()
    if point ~= "CENTER" or parent ~= UIParent or relative ~= "CENTER"
        or type(scale) ~= "number" or scale <= 0 or type(width) ~= "number" or width <= 0
        or not Shared.Near(x * scale, p.x) or not Shared.Near(y * scale, p.y) then return end
    -- Derive both centres from the unchanged point. Reading GetCenter after
    -- clamping would release and reacquire the correction every refresh.
    local left = math.min(m.gameLeft, m.workspaceLeft)
    local right = math.max(m.gameRight, m.workspaceRight)
    local raw, half = m.screenWidth / 2 + p.x, width * scale / 2
    local shown = (left + right) / 2 + p.x
    if shown - half < left or shown + half > right then return end
    if raw - half >= right then return 0, (m.screenWidth - shown - half) / scale end
    if raw + half <= left then return -(shown - half) / scale, 0 end
end

local function setInsets(f, l, r)
    f:SetClampRectInsets(l, r, 0, 0)
    if f:IsClampedToScreen() then
        f:SetClampedToScreen(false)
        f:SetClampedToScreen(true)
    end
end

local function refreshPadding()
    if InCombatLockdown() or API.IsGeometryTransitionActive() then return end
    local f = _G.MannersPrompt
    if held then
        local old = held.frame
        if old:IsForbidden() then return end
        local l, r, t, b = old:GetClampRectInsets()
        if not Shared.Near(l, held.l) or not Shared.Near(r, held.r) or t ~= 0 or b ~= 0 then
            held = nil
            return
        end
        local nl, nr
        if old == f then nl, nr = paddingInsets(old) end
        if Shared.Near(nl, l) and Shared.Near(nr, r) then return end
        setInsets(old, 0, 0)
        held = nil
    end
    if not f or f:IsForbidden() or not API.HasBridgeMethods("Manners", "promptClamp", f,
        "GetClampRectInsets", "SetClampRectInsets", "IsClampedToScreen", "SetClampedToScreen",
        "GetScale", "GetWidth", "GetPoint", "GetNumPoints", "GetParent") then return end
    local l, r, t, b = f:GetClampRectInsets()
    if l ~= 0 or r ~= 0 or t ~= 0 or b ~= 0 then return end
    local nl, nr = paddingInsets(f)
    if not nl then return end
    held = { frame = f, l = nl, r = nr }
    setInsets(f, nl, nr)
end

local bridge = {}

-- On the first /manners invocation the windows do not exist yet. Limit
-- discovery to this addon's own command and the unprotected windows it opens.
local function opened()
    fitter:Watch("MannersOptions")
    fitter:Watch("MannersLedger")
    fitter:Watch("MannersFirstSetup")
end

local function discoverCommand()
    local stub = _G.LibStub
    if type(stub) ~= "table" or type(stub.GetLibrary) ~= "function" then return end
    local ace = stub:GetLibrary("AceAddon-3.0", true)
    if type(ace) ~= "table" or type(ace.GetAddon) ~= "function" then return end
    local addon = ace:GetAddon("Manners", true)
    if type(addon) == "table" then
        Shared.HookOnce(addon, "HandleSlash", "Manners:Windows", opened)
    end
end

function bridge:Refresh(reason)
    API.CallBridgeFeature("Manners", "windows", discoverCommand)
    fitter:Refresh()
    promptMinimap:Refresh()
    promptCentre:Refresh()
    API.CallBridgeFeature("Manners", "padding", refreshPadding)
end

function bridge:GetDiagnostics()
    return Shared.Describe("MannersAnchors", fitter) .. " " .. Shared.Describe("MannersPromptMinimap", promptMinimap)
        .. " " .. Shared.Describe("MannersPromptCentre", promptCentre)
end

Shared.Start("Manners", bridge, fitter, { "Manners_MyBuffs" })
