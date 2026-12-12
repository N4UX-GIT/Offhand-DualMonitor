-- Bridges/SocialDiary/Bridge.lua: inert loads (the folder social_diary, not the bridge id), the six
-- centred windows, the login parcel's computed spot by state and the reunion card's by scale moved
-- onto the game rectangle on the left and right halves and refitted at once, the Dungeon View table
-- left filling UIParent, a late window, a scale change, dragged and placed spots, unspanned.
local Client = dofile("tests/support/bridge-client.lua")

local PATH = "Bridges/SocialDiary/Bridge.lua"
local ID = "SocialDiary"
local FOLDER = "social_diary"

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

-- UI/Kit/Chrome.lua Chrome.Panel and the hosts that copy it: SetPoint("CENTER").
local function Centred(name, options)
    local f = Client.Frame(name, UIParent, options)
    f:SetPoint("CENTER")
    return f
end

-- UI/Windows/Intro/Parcel.lua host:Place: TOP, SCENE.w / 2 - (SCENE.middle[state] - SCENE.left), SCENE.y.
local MIDDLE = { wrapped = 450, torn = 490 }
local function Parcel()
    local f = Client.Frame("SocialDiaryIntroFrame", UIParent, { shown = false })
    function f.Place(self)
        local state = self.state or "wrapped"
        self:ClearAllPoints()
        self:SetPoint("TOP", UIParent, "TOP", 690 / 2 - ((MIDDLE[state] or 450) - 145), -40)
    end
    f:Place()
    return f
end

-- UI/Windows/Reunion/Toast.lua Anchor: toastAt or 0,-120, divided by the card's scale.
local function Toast(scale)
    local f = Client.Frame("SocialDiaryToastFrame", UIParent, { shown = false, scale = scale })
    function f.Anchor(self, at)
        local x, y = 0, -120
        if at then x, y = at[1], at[2] end
        local s = self:GetScale() or 1
        self:ClearAllPoints()
        self:SetPoint("TOP", UIParent, "TOP", x / s, y / s)
    end
    f:Anchor()
    return f
end

-- 1. Forbidden strings
Client.ForbiddenStrings(PATH)

-- 2. Inert when Social Diary is not loaded, and when only a folder named like the bridge id is
Inert(nil, "without social_diary")
Inert({ loaded = { SocialDiary = true } }, "with only a SocialDiary folder")

-- 3. Inert on a non-Forever client
Inert({ loaded = { [FOLDER] = true }, toc = 120107 }, "on a non-Forever client")

-- 4. Active, game on the left half: CENTER and TOP delta -1280,0
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
local book = Centred("SocialDiaryJournalFrame", { shown = false })
local entry = Centred("SocialDiaryEntryFrame")
local picker = Centred("SocialDiaryPickerFrame")
local note = Centred("SocialDiaryNoteFrame")
local autoAdd = Centred("SocialDiaryAutoAddFrame")
local parcel = Parcel()
local toast = Toast(1.25)
local spread = Client.Frame("SocialDiaryTableSpread", UIParent)
spread:SetAllPoints(UIParent)
Client.Load(PATH)
assert(Listed(), "the bridge must register when social_diary is loaded on Forever")
local covers = Client.addon.Bridges:Get(ID).addons
assert(type(covers) == "table" and #covers == 1 and covers[1] == FOLDER, "the bridge must cover the folder social_diary")
Client.Tick()
Expect(book, "CENTER>CENTER -1280.0,0.0", "the book must move to the game monitor")
Expect(entry, "CENTER>CENTER -1280.0,0.0", "the entry sheet must move to the game monitor")
Expect(picker, "CENTER>CENTER -1280.0,0.0", "the picker must move to the game monitor")
Expect(note, "CENTER>CENTER -1280.0,0.0", "the quick note must move to the game monitor")
Expect(autoAdd, "CENTER>CENTER -1280.0,0.0", "the auto-add sheet must move to the game monitor")
Expect(parcel, "TOP>TOP -1240.0,-40.0", "the wrapped parcel must move to the game monitor")
Expect(toast, "TOP>TOP -1024.0,-96.0", "the reunion card at scale 1.25 must move to the game monitor")
Expect(spread, "TOPLEFT>TOPLEFT 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0",
    "the Dungeon View table must keep filling UIParent")
Diag("SocialDiaryAnchors=7/8", "diagnostics must count seven moved windows")

-- 5. A window made after the bridge loaded is picked up by the next tick
local suggest = Centred("SocialDiarySuggestFrame")
Client.Tick()
Expect(suggest, "CENTER>CENTER -1280.0,0.0", "the suggestion sheet made later must move to the game monitor")

-- 6. The parcel laid again (torn open) and the card anchored again are refitted at once
parcel.state = "torn"
parcel:Place()
Expect(parcel, "TOP>TOP -1280.0,-40.0", "the torn parcel laid again must be refitted at once")
toast:Anchor()
Expect(toast, "TOP>TOP -1024.0,-96.0", "the reunion card anchored again must be refitted at once")
parcel.state = "unknown"
parcel:ClearAllPoints()
parcel:SetPoint("TOP", UIParent, "TOP", 0, -40)
Expect(parcel, "TOP>TOP 0.0,-40.0", "a parcel in a state the bridge does not know must be left alone")
parcel.state = nil
parcel:Place()
Expect(parcel, "TOP>TOP -1240.0,-40.0", "the parcel back to wrapped must be refitted at once")

-- 7. A scale change: UI/Kit/Scale.lua centres the window again at its new scale; the tick fits it
book:SetScale(1.25)
book:ClearAllPoints()
book:SetPoint("CENTER", UIParent, "CENTER")
Client.Tick()
Expect(book, "CENTER>CENTER -1024.0,0.0", "the book centred again at a new scale must move to the game monitor")

-- 8. The game on the right half: CENTER and TOP delta 1280,0
Client.rect = { 2560, 0, 5120, 1440 }
Client.Tick()
Expect(entry, "CENTER>CENTER 1280.0,0.0", "the entry sheet must follow the game to the right half")
Expect(parcel, "TOP>TOP 1320.0,-40.0", "the parcel must follow the game to the right half")
Expect(toast, "TOP>TOP 1024.0,-96.0", "the reunion card must follow the game to the right half")
Expect(book, "CENTER>CENTER 1024.0,0.0", "the scaled book must follow the game to the right half")
Expect(spread, "TOPLEFT>TOPLEFT 0.0,0.0 | BOTTOMRIGHT>BOTTOMRIGHT 0.0,0.0", "the table must still fill UIParent")
Client.rect = { 0, 0, 2560, 1440 }
Client.Tick()

-- 9. A dragged window and a placed card are left alone; Put it back is fitted again; unspanned
picker:ClearAllPoints()
picker:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 400, 900)
toast:Anchor({ 300, -200 })
Client.Tick()
Expect(picker, "TOPLEFT>BOTTOMLEFT 400.0,900.0", "a dragged picker must be left alone")
Expect(toast, "TOP>TOP 240.0,-160.0", "a card the player placed (toastAt) must be left alone")
toast:Anchor()
Expect(toast, "TOP>TOP -1024.0,-96.0", "a card put back to its default must be refitted at once")
Client.spanned = false
Client.Tick()
Expect(note, "CENTER>CENTER 0.0,0.0", "unspanned, the quick note must go back to its default")
Expect(parcel, "TOP>TOP 40.0,-40.0", "unspanned, the parcel must go back to its default")
Expect(toast, "TOP>TOP 0.0,-96.0", "unspanned, the card must go back to its default")
Expect(picker, "TOPLEFT>BOTTOMLEFT 400.0,900.0", "unspanned, a dragged picker must stay where the player put it")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

-- 10. Nothing made yet: no error, nothing counted
Client.Reset({ loaded = { [FOLDER] = true } })
Client.LoadOffhand()
Client.Load(PATH)
Client.Tick()
Diag("SocialDiaryAnchors=0/8", "diagnostics must count no moved windows")
assert(next(Client.Errors()) == nil, "the bridge must raise no error")

print("PASS: SocialDiary bridge (inert loads, windows fit, parcel and card defaults, refit, table left alone, late window, scale change, dragged, placed, unspanned, right half)")
