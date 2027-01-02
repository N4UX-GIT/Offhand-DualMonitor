-- Bridges/Gargul/Bridge.lua: inert loads, frames placed by UI:restorePosition() moved at once (and
-- placed again after setFrameScale() applies a saved scale), a window pinned by its first layout left
-- alone, the reopen button following the game, the master loot warning and the roll toast refitted
-- as Gargul re-anchors them, the item data progress bar, saved spots, dragged frames, unspanned and
-- the right half.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/Gargul/Bridge.lua"
local ID = "Gargul"
local FOLDER = "Gargul"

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

-- UI/UI.lua: restorePosition puts a frame at its saved UI.<identifier>.Position or CENTER, UIParent,
-- CENTER, 0, 0; pinTopLeft re-anchors it TOPLEFT -> UIParent BOTTOMLEFT at its left and top.
-- UI/Themes/Obsidian.lua: MasterLoot.warningTop = 135.
local function DefineGargul()
    local saved = {}
    local UI = {}
    function UI:restorePosition(Frame, identifier)
        local s = saved[identifier]
        Frame:ClearAllPoints()
        if s then
            Frame:SetPoint(s[1], UIParent, s[2], s[3], s[4])
        else
            Frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        end
    end
    function UI:pinTopLeft(Frame)
        local left, top = Frame:GetLeft(), Frame:GetTop()
        Frame:ClearAllPoints()
        Frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    end
    function UI:theme()
        return { MasterLoot = { warningTop = 135 } }
    end
    Gargul = { UI = UI, RollerUI = {} }
    return UI, saved
end

-- UI/Widgets/Window.lua UI.Window(): setFrameScale keeps the game's SetScale, Window:SetScale goes
-- on top of it; restorePosition at creation. A caller then runs Window:scaleSetting(key), which
-- applies the saved scale through Window:SetScale.
local function NewWindow(UI, identifier, globalName, scale)
    local w = Client.Frame(globalName, UIParent, { shown = false })
    w.setFrameScale = w.SetScale
    function w:SetScale(s) self:setFrameScale(s) end
    UI:restorePosition(w, identifier)
    if scale then w:SetScale(scale) end
    return w
end

-- Window:fitToBody on the first layout: UI:pinTopLeft.
local function Layout(UI, w, left, top)
    w.left, w.top = left, top
    UI:pinTopLeft(w)
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Gargul is not loaded
Inert({}, "Gargul not loaded")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "retail client")

-- 4. Active, game on the left half of 5120x1440: CENTER delta -1280,0.
Gargul = nil
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local UI, saved = DefineGargul()
Client.Load(PATH)
assert(Listed(), "the bridge must register when Gargul is loaded on Forever")
Diag("GargulWindows=0/0", "diagnostics must show the hook installed")
Diag("GargulAnchors=0/3", "diagnostics must list the three spots")

-- 4a. A window is moved inside restorePosition(), at creation.
local roller = NewWindow(UI, "RollerUI", "GargulUI_RollerUI_Window")
Expect(roller, "CENTER>CENTER -1280.0,0.0", "a window placed by restorePosition must move at once")
Diag("GargulWindows=1/1", "diagnostics must count the placed window")

-- 4b. Window:scaleSetting() with a saved scale of 0.8 places it again in its own units (k = 1.25).
local bidder = NewWindow(UI, "Bidder", "GargulUI_Bidder_Window", 0.8)
Expect(bidder, "CENTER>CENTER -1600.0,0.0", "a rescaled window must be placed in its own units")

-- 4c. A saved scale of 1 changes nothing.
local trade = NewWindow(UI, "TradeWindow", "GargulUI_TradeWindow_Window", 1)
Expect(trade, "CENTER>CENTER -1280.0,0.0", "a window at scale 1 must stay where it was placed")

-- 4d. A window restored from a saved spot is left alone.
saved["Locale"] = { "CENTER", "CENTER", 300, 40 }
local locale = NewWindow(UI, "Locale", "GargulUI_Locale_Window", 0.8)
Expect(locale, "CENTER>CENTER 300.0,40.0", "a window at its saved spot must be left alone")

-- 4e. Classes/MasterLooterUI.lua: the reopen button goes through restorePosition too.
local reopen = Client.Frame("GargulUI_MasterLooterUI_Reopen", UIParent, { kind = "Button" })
UI:restorePosition(reopen, "MasterLooterUI.Reopen")
Expect(reopen, "CENTER>CENTER -1280.0,0.0", "the reopen button must move")

-- 4f. The first layout pins the roll window TOPLEFT: the bridge stops following it.
Layout(UI, roller, 1080, 870)
Client.Tick()
Expect(roller, "TOPLEFT>BOTTOMLEFT 1080.0,870.0", "a pinned window must be left alone")
Diag("GargulWindows=3/5", "the bidder, trade window and reopen button are still held")

-- 5. Interface/ItemPicker.lua updateProgress(): the progress bar is re-anchored on every update,
-- TOP 0,-20 without an open picker, BOTTOMLEFT above it otherwise.
local function UpdateProgress(bar, left, top)
    bar:ClearAllPoints()
    if left and top then
        bar:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, top + 4)
    else
        bar:SetPoint("TOP", UIParent, "TOP", 0, -20)
    end
end
local progress = Client.Frame("GargulItemDataProgressBar", UIParent)
UpdateProgress(progress)
Client.Tick()
Expect(progress, "TOP>TOP -1280.0,-20.0", "the progress bar must move to the game rectangle's top")
UpdateProgress(progress, 700, 900)
Expect(progress, "BOTTOMLEFT>BOTTOMLEFT 700.0,904.0", "the progress bar above an open picker must be left alone")
UpdateProgress(progress)
Expect(progress, "TOP>TOP -1280.0,-20.0", "the next progress update must be refitted at once")

-- 6. Interface/GargulMasterLoot/ViolationPopup.lua: a UI.Dialog built on first use; show() runs
-- Dialog:open() (restorePosition, Show, a layout that pins it) and then, while no spot is saved,
-- puts it at TOP 0,-warningTop, all before any tick.
local violation
local function ShowViolation()
    if not violation then
        violation = NewWindow(UI, "GargulMasterLootViolation", "GargulUI_GargulMasterLootViolation_Window")
    end
    UI:restorePosition(violation, "GargulMasterLootViolation")
    violation:Show()
    Layout(UI, violation, 2200, 1250)
    if not saved["GargulMasterLootViolation"] then
        violation:ClearAllPoints()
        violation:SetPoint("TOP", UIParent, "TOP", 0, -UI:theme().MasterLoot.warningTop)
    end
end
ShowViolation()
Expect(violation, "TOP>TOP -1280.0,-135.0", "the master loot warning must go to the game rectangle's top at once")
violation:Hide()
ShowViolation()
Expect(violation, "TOP>TOP -1280.0,-135.0", "the master loot warning must be refitted as it opens again")

-- 7. UI/Widgets/Toast.lua Toast:show(): above an anchor frame, or CENTER 0,120 on UIParent.
-- Classes/RollerUI.lua makes the roll toast on first use.
local function ShowToast(anchor)
    local toast = Gargul.RollerUI.Toast
    if not toast then
        toast = Client.Frame(nil, UIParent, { shown = false })
        Gargul.RollerUI.Toast = toast
    end
    toast:ClearAllPoints()
    toast:SetScale(1)
    if anchor then
        toast:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 8, 6)
    else
        toast:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    end
    toast:Show()
    return toast
end
local toast = ShowToast()
Client.Tick()
Expect(toast, "CENTER>CENTER -1280.0,120.0", "the roll toast must move to the game rectangle")
ShowToast(roller)
Expect(toast, "BOTTOMLEFT>TOPLEFT@GargulUI_RollerUI_Window 8.0,6.0", "a toast above a window must be left alone")
ShowToast()
Expect(toast, "CENTER>CENTER -1280.0,120.0", "the next roll toast must be refitted at once")

-- 8. Dragged frames are left alone; unspanned puts moved frames back.
reopen:ClearAllPoints()
reopen:SetPoint("CENTER", UIParent, "CENTER", 500, 200)
Client.Tick()
Expect(reopen, "CENTER>CENTER 500.0,200.0", "a dragged reopen button must be left alone")
Client.spanned = false
Client.Tick()
Expect(bidder, "CENTER>CENTER 0.0,0.0", "unspanned must put the placed window back")
Expect(progress, "TOP>TOP 0.0,-20.0", "unspanned must put the progress bar back")
Expect(toast, "CENTER>CENTER 0.0,120.0", "unspanned must put the roll toast back")
Expect(reopen, "CENTER>CENTER 500.0,200.0", "unspanned must leave the dragged reopen button alone")
Diag("GargulWindows=0/", "unspanned windows are no longer held")

-- 9. The game on the right half: CENTER delta 1280,0. A frame placed while unspanned is not held,
-- so a new restorePosition() is what moves it.
Client.spanned = true
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(progress, "TOP>TOP 1280.0,-20.0", "the progress bar must follow the game to the right half")
Expect(toast, "CENTER>CENTER 1280.0,120.0", "the roll toast must follow the game to the right half")
local onboarding = NewWindow(UI, "Onboarding", "GargulUI_Onboarding_Window")
Expect(onboarding, "CENTER>CENTER 1280.0,0.0", "a window placed on the right half must move there")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()
Expect(onboarding, "CENTER>CENTER -1280.0,0.0", "a held window must follow a geometry change")

-- 10. The hook goes in once Gargul's UI exists.
Gargul = nil
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
Client.Load(PATH)
Diag("GargulWindows=-", "diagnostics must show the hook as absent")
local lateUI = DefineGargul()
Client.Tick()
local late = NewWindow(lateUI, "PopupMessage", "GargulUI_PopupMessage_Window", 0.8)
Expect(late, "CENTER>CENTER -1600.0,0.0", "a late hook must still move and rescale windows")

-- 11. Diagnostics and errors
Diag("GargulAnchors=0/3", "diagnostics must show the anchor token")
Diag("GargulWindows=1/2", "diagnostics must show the window token")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: Gargul bridge (inert load, restorePosition and setFrameScale hooks, pinned windows, reopen button, master loot warning, roll toast, progress bar refit, saved spots, dragged, unspanned, right half)")
