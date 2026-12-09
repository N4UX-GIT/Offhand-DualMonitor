-- Spoken bridge (built into Offhand).
-- Spoken reads quests, gossip, places and books aloud and shows what it reads
-- in subtitles or a small narrator window. Its default subtitles hang from
-- UIParent's bottom-centre (UI/Subtitle.lua Place), its two narrator windows
-- sit at UIParent's bottom-centre (UI/PlayerFrame.lua, UI/MinimalPlayer.lua),
-- and its other windows open at UIParent's centre or top-centre: Azeroth's
-- Compendium (UI/Compendium.lua), the contribute and gathered-lines boxes
-- (UI/ContributeBox.lua), the welcome and narrator-offer windows
-- (UI/Welcome.lua), the profile transfer box (UI/Options.lua), the history
-- window (UI/History.lua) and the layout prompt (UI/Layout.lua). With Offhand spanning UIParent across monitors those
-- spots are the seam between them. Any of these frames still at Spoken's own
-- default spot is moved to the same spot of the game rectangle; one the player
-- dragged is left alone, and Spoken then keeps that place itself.
--
-- Left alone: the drag snapping in UI/Snap.lua (it snaps to the middle and the
-- edges of the whole spanned screen and draws its guide lines across it), the
-- Compendium's size cap (95% of UIParent's width), the minimap menu's
-- click catcher over all of UIParent and the Places panel on
-- the world map. The sound packs create no frames.
-- Contributed by Kintrok (@DCtheGeek).

local ADDON_NAME, shared = ...
local Offhand = type(shared) == "table" and (shared.Offhand or (shared.API and shared)) or _G.Offhand
local API = type(Offhand) == "table" and Offhand.API
if type(API) ~= "table" or type(API.GetBridgeNamespace) ~= "function" then return end
local Shared = API.GetBridgeNamespace("Shared")
if type(Shared) ~= "table" or type(Shared.Available) ~= "function" or not Shared.Available("Spoken") then return end

-- frame name -> { point, relativePoint, x, y }: Spoken's own default anchor on UIParent.
local fitter = Shared.NewAnchorFitter({
    SpokenSubtitleFrame = { "TOP", "BOTTOM", 0, 336 },           -- UI/Subtitle.lua Place (DEFAULT_TOP, Subtitle Size 100%)
    SpokenMinimalPlayerFrame = { "BOTTOM", "BOTTOM", 0, 200 },   -- UI/MinimalPlayer.lua Initialize, Reset
    SpokenPlayerFrame = { "BOTTOM", "BOTTOM", 0, 200 },          -- UI/PlayerFrame.lua InitDisplay
    SpokenCompendiumWindow = { "CENTER", "CENTER", 0, 0 },       -- UI/Compendium.lua BuildWindow
    SpokenContributeBox = { "CENTER", "CENTER", 0, 0 },          -- UI/ContributeBox.lua NewDialog
    SpokenGatheredLines = { "CENTER", "CENTER", 0, 0 },          -- UI/ContributeBox.lua NewDialog
    SpokenWelcomeFrame = { "CENTER", "CENTER", 0, 40 },          -- UI/Welcome.lua Shell
    SpokenNarratorOffer = { "CENTER", "CENTER", 0, 40 },         -- UI/Welcome.lua Shell
    SpokenProfileTransfer = { "CENTER", "CENTER", 0, 0 },        -- UI/Options.lua BuildProfileTransfer
    SpokenHistoryFrame = { "CENTER", "CENTER", 0, 0 },           -- UI/History.lua Build
    SpokenLayoutPrompt = { "TOP", "TOP", 0, -135 },              -- UI/Layout.lua BuildPrompt
})
local bridge = {}

-- Spoken 3.13.2 and 3.14.0 reconstruct their animation endpoints from the full
-- canvas. Supply the real paper bounds to the two geometry queries, leaving its
-- timing, scale, narration, and player-selected resting position to Spoken.
-- Only the versions read against are patched: another one may place it differently.
local DIALOGUE_VERSIONS = { ["3.13.2"] = true, ["3.14.0"] = true }
local attached
local function UpdateDialoguePlayer()
    local env = _G.SpokenEnv
    local skin = env and DIALOGUE_VERSIONS[env.AddonVersion] and env.DialogueUIPlayer
    if not skin or type(skin.DialogPlace) ~= "function" or type(skin.Home) ~= "function"
        or type(skin.PlaceDefault) ~= "function" or not env.Addon or not env.Addon.Layout
        or not hooksecurefunc or (InCombatLockdown and InCombatLockdown()) then return end
    if attached ~= skin then
        local nativePlace, nativeHome = skin.DialogPlace, skin.Home
        function skin:DialogPlace(dialog)
            if dialog and dialog == _G.DUIQuestFrame and not dialog:IsForbidden() and not dialog:IsProtected()
                and API.GetGameRect().isSpanned and dialog:GetNumPoints() == 1 then
                local point, relative, relativePoint, x, y = dialog:GetPoint(1)
                if point == "CENTER" and relativePoint == "CENTER" and relative == API.GetMainhandFrame() then
                    local rect = API.GetGameRect()
                    local k = dialog:GetEffectiveScale() / UIParent:GetEffectiveScale()
                    local w, h = dialog:GetWidth() * k, dialog:GetHeight() * k
                    if w > 0 and h > 0 then
                        return (rect.left + rect.right) / 2 + x*k, (rect.top + rect.bottom + h) / 2 + y*k, w, h, k
                    end
                end
            end
            return nativePlace(self, dialog)
        end
        function skin:Home()
            local x, y = nativeHome(self)
            local rect = API.GetGameRect()
            local saved = env.Addon:Layout().DialogueUI
            if rect.isSpanned and not (type(saved) == "table" and saved.left and saved.top) then
                local scale = UIParent:GetEffectiveScale()
                return x + rect.left * scale, y + (rect.top - rect.screenHeight) * scale
            end
            return x, y
        end
        attached = skin
        hooksecurefunc(skin, "PlaceDefault", UpdateDialoguePlayer)
    end
    local f = skin.frame
    if not f or f:IsForbidden() or f:IsProtected() or f:GetNumPoints() ~= 1 then return end
    local p, rel, rp, x, y = f:GetPoint(1)
    local main = API.GetMainhandFrame()
    -- Spoken saves manual points relative to BOTTOMLEFT. Only its default
    -- TOPLEFT-to-TOPLEFT needs translating once the flight lands.
    if main and p == "TOPLEFT" and rp == "TOPLEFT" and (rel == UIParent or rel == main) then
        local anchor = API.GetGameRect().isSpanned and main or UIParent
        if rel ~= anchor then
            f:ClearAllPoints()
            f:SetPoint(p, anchor, rp, x, y)
        end
    end
end

function bridge:Refresh(reason)
    fitter:Refresh()
    UpdateDialoguePlayer()
end

function bridge:GetDiagnostics()
    return Shared.Describe("SpokenAnchors", fitter)
end

if Shared.Register("Spoken", bridge, fitter) then bridge:Refresh("load") end
