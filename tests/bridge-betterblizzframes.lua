-- Bridges/BetterBlizzFrames/Bridge.lua: BetterBlizzFrames' intro and option windows, the detached
-- pet cast bar, the kick popup anchor and its BBGPopupLib dialogs follow the game rectangle while
-- they are at its defaults; moved or attached frames are left alone; the bridge is inert when not
-- active.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/BetterBlizzFrames/Bridge.lua"
local ID = "BetterBlizzFrames"

local OPTION_WINDOWS = {
    "IconChangeWindow", "BBF_playerCastBarTimerOptionsFrame", "BBF_targetCastBarTimerOptionsFrame",
    "BBF_focusCastBarTimerOptionsFrame", "BBF_partyCastBarTimerOptionsFrame", "ClassOptionsFrame",
    "BBFCastbarTargetTextOptionsFrame", "BBFSecondResourceClassFrame",
}

local function Registered()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Inert(options, label)
    Client.Reset(options)
    Client.LoadOffhand()
    Client.Load(PATH)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        label .. ": the bridge must create no frame, timer, ticker or slash command")
    assert(not Registered(), label .. ": the bridge must not register")
end

local function Expect(frame, want, message)
    local got = Client.Point(frame)
    assert(got == want, string.format("%s: expected %s, got %s", message, want, got))
end

local function OptionWindow(name)
    local f = Client.Frame(name, UIParent, { shown = false })
    f:SetSize(240, 340)
    f:SetPoint("CENTER")
    return f
end

-- forever/modules/interruptIcon.lua CreateKickPopupFrame: an unnamed 1x1 anchor at TOP 0,-225 and
-- the popup inside it, kept in BBF.kickPopupFrame (popup.anchor = anchor).
local function KickPopup(x, y)
    local anchor = CreateFrame("Frame", nil, UIParent)
    anchor:SetSize(1, 1)
    anchor:SetPoint("TOP", UIParent, "TOP", x or 0, (y or 0) - 225)
    local popup = CreateFrame("Frame", nil, anchor)
    popup:SetSize(300, 32)
    popup:SetPoint("CENTER", anchor, "CENTER", 0, 0)
    popup.anchor = anchor
    BBF.kickPopupFrame = popup
    return anchor, popup
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when BetterBlizzFrames is not loaded
Inert({}, "BetterBlizzFrames not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { BetterBlizzFrames = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half: CENTER and TOP delta -1280,0
Client.Reset({ loaded = { BetterBlizzFrames = true } })
Client.LoadOffhand()
BBF = {}
local intro = Client.Frame("BBFIntro", UIParent)
intro:SetSize(470, 550)
intro:SetPoint("CENTER", UIParent, "CENTER", 0, 45)
local windows = {}
for i = 1, 4 do windows[i] = OptionWindow(OPTION_WINDOWS[i]) end
local petFrame = Client.Frame("PetFrame", UIParent)
local petBar = Client.Frame("PetSpellBar", UIParent, { shown = false })
petBar:SetPoint("CENTER", petFrame, "CENTER", 4, -27)   -- UpdatePetCastbar, not detached
local kickAnchor, kickPopup = KickPopup()
Client.Load(PATH)
assert(Registered(), "the bridge must register when BetterBlizzFrames is loaded on Forever")
Client.Tick()
Expect(intro, "CENTER>CENTER -1280.0,45.0", "the intro window must move to the game rectangle")
for i = 1, 4 do
    Expect(windows[i], "CENTER>CENTER -1280.0,0.0", OPTION_WINDOWS[i] .. " must move to the game rectangle")
end
Expect(petBar, "CENTER>CENTER@PetFrame 4.0,-27.0", "the pet cast bar on the pet frame must be left alone")
Expect(kickAnchor, "TOP>TOP -1280.0,-225.0", "the kick popup anchor must move to the top of the game rectangle")
Expect(kickPopup, "CENTER>CENTER@unnamed 0.0,0.0", "the popup inside its anchor must be left alone")

-- 5. Frames created after the bridge loaded are picked up by the next tick
for i = 5, #OPTION_WINDOWS do windows[i] = OptionWindow(OPTION_WINDOWS[i]) end
Client.Tick()
for i = 5, #OPTION_WINDOWS do
    Expect(windows[i], "CENTER>CENTER -1280.0,0.0", OPTION_WINDOWS[i] .. " created later must move on the next tick")
end

-- 8a. The detached pet cast bar at the factory offsets moves (scale 0.8 ignoring its parent: k = 1.25)
petBar.scale, petBar.ignoreParentScale = 0.8, true
petBar:ClearAllPoints()
petBar:SetPoint("CENTER", UIParent, "CENTER", 0, 0)   -- petDetachCastbar, petCastBarXPos/YPos 0
Client.Tick()
Expect(petBar, "CENTER>CENTER -1600.0,0.0", "the detached pet cast bar must move to the game rectangle")
petBar:ClearAllPoints()
petBar:SetPoint("CENTER", UIParent, "CENTER", 60, -150)   -- the player's own offsets
Client.Tick()
Expect(petBar, "CENTER>CENTER 60.0,-150.0", "a pet cast bar with the player's offsets must be left alone")

-- 8b. The kick popup made again (ToggleKickPopup) is found through BBF.kickPopupFrame; one with the
-- player's offsets, or with no BBF table at all, is left alone without an error.
kickAnchor:Hide()
local newAnchor = KickPopup()
Client.Tick()
Expect(newAnchor, "TOP>TOP -1280.0,-225.0", "a re-made kick popup anchor must move on the next tick")
local movedAnchor = KickPopup(100, 50)
Client.Tick()
Expect(movedAnchor, "TOP>TOP 100.0,-175.0", "a kick popup with the player's offsets must be left alone")
BBF.kickPopupFrame = nil
Client.Tick()
BBF = nil
Client.Tick()
BBF = {}
local kick = KickPopup()

-- 6. Dragged windows are left alone; unspanned puts moved frames back
windows[1]:ClearAllPoints()
windows[1]:SetPoint("CENTER", UIParent, "CENTER", 220, -60)
Client.Tick()
Expect(windows[1], "CENTER>CENTER 220.0,-60.0", "a window the player dragged must be left alone")
Expect(kick, "TOP>TOP -1280.0,-225.0", "the kick popup anchor must move again")
Client.spanned = false
Client.Tick()
Expect(intro, "CENTER>CENTER 0.0,45.0", "unspanned must put the intro back")
Expect(windows[2], "CENTER>CENTER 0.0,0.0", "unspanned must put an option window back")
Expect(kick, "TOP>TOP 0.0,-225.0", "unspanned must put the kick popup anchor back")
Expect(windows[1], "CENTER>CENTER 220.0,-60.0", "unspanned must leave the dragged window alone")

-- 7. The game on the right half: CENTER and TOP delta 1280,0
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(intro, "CENTER>CENTER 1280.0,45.0", "the intro must follow the game to the right half")
Expect(windows[7], "CENTER>CENTER 1280.0,0.0", "an option window must follow the game to the right half")
Expect(kick, "TOP>TOP 1280.0,-225.0", "the kick popup anchor must follow the game to the right half")

-- The intro beside BetterBlizzPlates' intro is left alone.
intro:ClearAllPoints()
intro:SetPoint("CENTER", UIParent, "CENTER", -240, 45)
Client.Tick()
Expect(intro, "CENTER>CENTER -240.0,45.0", "the intro beside BetterBlizzPlates' intro must be left alone")

-- 10. Dialogs (shared/bbgPopup.lua): pooled BBGPopup2_<n> frames, the first at TOP 0,-135 and the
-- rest stacked under it, learned through a post-hook of BBF.BBG.ShowPopup; only while popup
-- redirection is on.
Client.addon.db = { enabled = true, seamRedirect = true }
BBGPopupLib = { version = 2 }
local shownPopups = {}
BBF.BBG = {}
function BBF.BBG.ShowPopup()
    local index = #shownPopups + 1
    local popup = _G["BBGPopup2_" .. index] or Client.Frame("BBGPopup2_" .. index, UIParent, { shown = false })
    shownPopups[index] = popup
    popup:SetSize(400, 120)
    popup:Show()
    popup:ClearAllPoints()   -- RepositionPopups
    if index == 1 then
        popup:SetPoint("TOP", UIParent, "TOP", 0, -135)
    else
        popup:SetPoint("TOP", shownPopups[index - 1], "BOTTOM", 0, -14)
    end
    return popup
end
Client.Tick()
local dialog = BBF.BBG.ShowPopup({ text = "Reload?" })
Expect(dialog, "TOP>TOP 1280.0,-135.0", "a new dialog must move to the top of the game rectangle as it is shown")
local stacked = BBF.BBG.ShowPopup({ text = "Second" })
Expect(stacked, "TOP>BOTTOM@BBGPopup2_1 0.0,-14.0", "a dialog stacked under another dialog must be left alone")
dialog:ClearAllPoints()
dialog:SetPoint("TOP", UIParent, "TOP", 0, -135)   -- RepositionPopups when another dialog shows or hides
Expect(dialog, "TOP>TOP 1280.0,-135.0", "a dialog re-anchored by RepositionPopups must be fitted again at once")
assert(Client.Diagnostics():find("BBGPopups=1/2", 1, true),
    "diagnostics must count the held dialog, got " .. tostring(Client.Diagnostics()))
dialog:ClearAllPoints()
dialog:SetPoint("TOP", UIParent, "TOP", 300, -400)   -- dragged (popup.moved)
Client.Tick()
Expect(dialog, "TOP>TOP 300.0,-400.0", "a dialog the player dragged must be left alone")
Client.addon.db.seamRedirect = false
dialog:Hide()
stacked:Hide()
shownPopups = {}
dialog = BBF.BBG.ShowPopup({ text = "Redirect off" })
Client.Tick()
Expect(dialog, "TOP>TOP 0.0,-135.0", "with popup redirection off a dialog must stay at its default")

-- 9. Diagnostics and errors
local diag = Client.Diagnostics()
assert(type(diag) == "string" and diag:find("BetterBlizzFramesAnchors=8/11", 1, true),
    "diagnostics must show BetterBlizzFramesAnchors=8/11, got " .. tostring(diag))
assert(diag:find("BBGPopups=0/2", 1, true), "diagnostics must show BBGPopups=0/2, got " .. tostring(diag))
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: BetterBlizzFrames bridge (inert load, windows, pet cast bar, kick popup through BBF, dragged, unspanned, right half, dialogs)")
