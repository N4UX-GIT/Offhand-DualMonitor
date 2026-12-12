-- Bridges/Spoken/Bridge.lua: inert loads, Spoken's subtitles and windows moved
-- from their default spots onto the game rectangle, and dragged windows.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Spoken/Bridge.lua"
local ID = "Spoken"

local function Expect(frame, want, message)
    local got = Client.Point(frame)
    assert(got == want, string.format("%s: expected %s, got %s", message, want, got))
end

local function Listed()
    for _, id in ipairs(Client.addon.Bridges:List()) do
        if id == ID then return true end
    end
    return false
end

local function Inert(options, message)
    Client.Reset(options)
    Client.LoadOffhand()
    Client.Load(PATH)
    local frames, timers, tickers, slashes = Client.Counts()
    assert(frames == 0 and timers == 0 and tickers == 0 and slashes == 0,
        message .. ": the bridge must create no frame, timer, ticker or slash command")
    assert(not Listed(), message .. ": the bridge must not register")
end

local function Diag(token, message)
    local text = Client.Diagnostics() or ""
    assert(string.find(text, token, 1, true), string.format("%s: expected %s in %s", message, token, text))
end

-- Spoken's frames, anchored as its source does.
local function Subtitle()                            -- UI/Subtitle.lua Build, Place
    local f = Client.Frame("SpokenSubtitleFrame", UIParent)
    f:SetPoint("TOP", UIParent, "BOTTOM", 0, 336)
    return f
end

local function Narrator(name, scale)                 -- UI/PlayerFrame.lua, UI/MinimalPlayer.lua
    local f = Client.Frame(name, UIParent, { scale = scale })
    f:SetPoint("BOTTOM", 0, 200)
    return f
end

local function Window(name, y)                       -- CENTER windows
    local f = Client.Frame(name, UIParent)
    f:SetPoint("CENTER", 0, y)
    return f
end

local function Prompt()                              -- UI/Layout.lua BuildPrompt
    local f = Client.Frame("SpokenLayoutPrompt", UIParent)
    f:SetPoint("TOP", UIParent, "TOP", 0, -135)
    return f
end

local WINDOWS = {
    SpokenCompendiumWindow = 0, SpokenContributeBox = 0, SpokenGatheredLines = 0,
    SpokenWelcomeFrame = 40, SpokenNarratorOffer = 40, SpokenProfileTransfer = 0,
    SpokenHistoryFrame = 0,                          -- UI/History.lua Build
}

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Spoken is not loaded
Inert(nil, "without Spoken")

-- 3. Inert on a non-Forever client
Inert({ loaded = { Spoken = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active: every frame moves from its default spot to the game rectangle (left half)
Client.Reset({ loaded = { Spoken = true } })
Client.LoadOffhand()
local subtitle = Subtitle()
local minimal = Narrator("SpokenMinimalPlayerFrame", 0.7)   -- Window Size 70%, Spoken's default
local player = Narrator("SpokenPlayerFrame", 1)
local prompt = Prompt()
local windows = {}
for name, y in pairs(WINDOWS) do windows[name] = Window(name, y) end
Client.Load(PATH)
assert(Listed(), "the bridge must register when Spoken is loaded on Forever")
Client.Tick()
Expect(subtitle, "TOP>BOTTOM -1280.0,336.0", "the subtitles must move under the game monitor's middle")
Expect(minimal, "BOTTOM>BOTTOM -1828.6,200.0", "the minimal narrator must move, in its own scale")
Expect(player, "BOTTOM>BOTTOM -1280.0,200.0", "the classic narrator must move to the game monitor")
Expect(prompt, "TOP>TOP -1280.0,-135.0", "the layout prompt must move to the game monitor")
for name, y in pairs(WINDOWS) do
    Expect(windows[name], string.format("CENTER>CENTER -1280.0,%.1f", y), name .. " must move to the game monitor")
end
Diag("SpokenAnchors=11/11", "diagnostics must count eleven moved frames")

-- 8. Spoken puts the subtitles back on its default (Subtitle:Reset); the next tick moves them again
subtitle:ClearAllPoints()
subtitle:SetPoint("TOP", UIParent, "BOTTOM", 0, 336)
Client.Tick()
Expect(subtitle, "TOP>BOTTOM -1280.0,336.0", "subtitles put back on Spoken's default must move again")

-- 8. A narrator restored from Spoken's saved layout (Core.lua RestoreLayout) is left alone
local restored = Client.Frame("SpokenPlayerFrame", UIParent)
restored:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 900, 300)
Client.Tick()
Expect(restored, "TOPLEFT>BOTTOMLEFT 900.0,300.0", "a narrator at its saved place must be left alone")

-- 7. The game on the right half: the moved frames follow
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(subtitle, "TOP>BOTTOM 1280.0,336.0", "the subtitles must follow the game to the right half")
Expect(windows.SpokenCompendiumWindow, "CENTER>CENTER 1280.0,0.0", "the Compendium must follow the game to the right half")
Expect(prompt, "TOP>TOP 1280.0,-135.0", "the layout prompt must follow the game to the right half")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 6. A dragged window is left alone; unspanned puts moved frames back
local welcome = windows.SpokenWelcomeFrame
welcome:ClearAllPoints()
welcome:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 200, 1000)
Client.Tick()
Expect(welcome, "TOPLEFT>BOTTOMLEFT 200.0,1000.0", "a dragged window must be left alone")
Client.spanned = false
Client.Tick()
Expect(subtitle, "TOP>BOTTOM 0.0,336.0", "unspanned, the subtitles must go back to Spoken's default")
Expect(minimal, "BOTTOM>BOTTOM 0.0,200.0", "unspanned, the minimal narrator must go back to its default")
Expect(windows.SpokenCompendiumWindow, "CENTER>CENTER 0.0,0.0", "unspanned, the Compendium must go back to its default")
Expect(welcome, "TOPLEFT>BOTTOMLEFT 200.0,1000.0", "unspanned, a dragged window must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 5. A frame created after the bridge loaded is picked up by the next tick
Client.Reset({ loaded = { Spoken = true } })
Client.LoadOffhand()
Client.Load(PATH)
local compendium = Window("SpokenCompendiumWindow", 0)
Client.Tick()
Expect(compendium, "CENTER>CENTER -1280.0,0.0", "a window created later must be moved by the next tick")

-- 7. The game on the right half from the start
Client.Reset({ loaded = { Spoken = true }, rect = { 2560, 0, 5120, 1440 } })
Client.LoadOffhand()
local sub2, narrator2 = Subtitle(), Narrator("SpokenMinimalPlayerFrame", 1)
Client.Load(PATH)
Client.Tick()
Expect(sub2, "TOP>BOTTOM 1280.0,336.0", "right half: the subtitles must move to the game monitor")
Expect(narrator2, "BOTTOM>BOTTOM 1280.0,200.0", "right half: the minimal narrator must move to the game monitor")

-- 9. Diagnostics and errors
Diag("SpokenAnchors=2/11", "diagnostics must count two moved frames")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

Client.Reset({loaded={Spoken=true}, width=3840, height=3600, rect={0,0,3840,2160}})
local addon = Client.LoadOffhand()
local main = Client.Frame("OffhandMainhandFrame", UIParent)
addon.API.GetMainhandFrame = function() return main end
DUIQuestFrame = Client.Frame("DUIQuestFrame", UIParent)
DUIQuestFrame:SetSize(480,600)
DUIQuestFrame:SetPoint("CENTER", main, "CENTER", 300,-40)
local layout = {}
local skin = {
    frame=Client.Frame("SpokenDialogueUIPlayerFrame",UIParent),
    Home=function() return 12,3590 end, DialogPlace=function() return -1 end,
    PlaceDefault=function(self)
        self.frame:ClearAllPoints()
        self.frame:SetPoint("TOPLEFT",UIParent,"TOPLEFT",12,-10)
    end,
}
SpokenEnv = {AddonVersion="3.13.2", DialogueUIPlayer=skin, Addon={Layout=function() return layout end}}
Client.Load(PATH)
skin:PlaceDefault()
local x, top, w, h = skin:DialogPlace(DUIQuestFrame)
assert(x==2220 and top==1340 and w==480 and h==600)
local _, rel = skin.frame:GetPoint(1)
assert(rel==main and select(2,skin:Home())==2150)
layout.DialogueUI = {left=12,top=3590}
assert(select(2,skin:Home())==3590, "preserve the saved narrator destination")
Client.spanned=false
Client.Tick()
assert(skin:DialogPlace(DUIQuestFrame)==-1 and select(2,skin.frame:GetPoint(1))==UIParent)
SpokenEnv = nil

-- The DialogueUI fix runs only on the Spoken versions read against.
local function DialogueCase(version)
    Client.Reset({loaded={Spoken=true}, width=3840, height=3600, rect={0,0,3840,2160}})
    local offhand = Client.LoadOffhand()
    local mainhand = Client.Frame("OffhandMainhandFrame", UIParent)
    offhand.API.GetMainhandFrame = function() return mainhand end
    DUIQuestFrame = Client.Frame("DUIQuestFrame", UIParent)
    DUIQuestFrame:SetSize(480,600)
    DUIQuestFrame:SetPoint("CENTER", mainhand, "CENTER", 300,-40)
    local player = {
        frame=Client.Frame("SpokenDialogueUIPlayerFrame",UIParent),
        Home=function() return 12,3590 end, DialogPlace=function() return -1 end,
        PlaceDefault=function(self)
            self.frame:ClearAllPoints()
            self.frame:SetPoint("TOPLEFT",UIParent,"TOPLEFT",12,-10)
        end,
    }
    SpokenEnv = {AddonVersion=version, DialogueUIPlayer=player, Addon={Layout=function() return {} end}}
    Client.Load(PATH)
    player:PlaceDefault()
    local placed = player:DialogPlace(DUIQuestFrame)
    local _, rel = player.frame:GetPoint(1)
    SpokenEnv, DUIQuestFrame = nil, nil
    return placed, rel, mainhand
end
local placed, rel14, main14 = DialogueCase("3.14.0")
assert(placed==2220 and rel14==main14, "Spoken 3.14.0: the DialogueUI fix must be active")
placed, rel14 = DialogueCase("3.15.0")
assert(placed==-1 and rel14==UIParent, "an unlisted Spoken version: the DialogueUI fix must stay off")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")
print("PASS: Spoken bridge")
