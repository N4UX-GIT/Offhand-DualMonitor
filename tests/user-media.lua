local addon = {
    db = {
        userMediaEnabled = true,
        userMediaFitMode = "PACKAGE",
    },
}

local packageMetadata = {
    ["X-Offhand-Media-Schema"] = "2",
    ["X-Offhand-Generator-Version"] = "3",
    ["X-Offhand-Image-Width"] = "200",
    ["X-Offhand-Image-Height"] = "100",
    ["X-Offhand-Texture-Width"] = "256",
    ["X-Offhand-Texture-Height"] = "128",
    ["X-Offhand-Suggested-Fit"] = "FILL",
    ["X-Offhand-Zoom"] = "1.0000",
    ["X-Offhand-Focal-X"] = "0.5000",
    ["X-Offhand-Focal-Y"] = "0.5000",
    ["X-Offhand-Opacity"] = "0.8000",
    ["X-Offhand-Dim"] = "0.2000",
    ["X-Offhand-Matte"] = "#161922",
}
C_AddOns = {
    GetAddOnMetadata = function(name, field)
        assert(name == "Offhand_UserMedia")
        return packageMetadata[field]
    end,
    LoadAddOn = function() error("code-free media packages must never be loaded as executable addons") end,
}

local function Texture()
    local texture = { shown = false }
    function texture:SetTexture(value) self.texture = value end
    function texture:SetVertexColor(r, g, b, a) self.vertex = { r, g, b, a } end
    function texture:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
    function texture:SetAlpha(value) self.alpha = value end
    function texture:SetTexCoord(left, right, top, bottom) self.coords = { left, right, top, bottom } end
    function texture:ClearAllPoints() self.point = nil; self.allPoints = nil end
    function texture:SetAllPoints(frame) self.allPoints = frame end
    function texture:SetPoint(...) self.point = { ... } end
    function texture:SetSize(width, height) self.width = width; self.height = height end
    function texture:Show() self.shown = true end
    function texture:Hide() self.shown = false end
    return texture
end

local canvas = {
    width = 100,
    height = 100,
    bgTexture = Texture(),
}
function canvas:GetWidth() return self.width end
function canvas:GetHeight() return self.height end
function canvas:SetBackdrop()end
function canvas:SetBackdropColor(...)self.backdropColor={...}end
function canvas:CreateTexture()
    local texture = Texture()
    self.created = self.created or {}
    self.created[#self.created + 1] = texture
    return texture
end

assert(loadfile("Core/UserMedia.lua"))("Offhand", addon)
addon:InitializeUserMedia()
assert(addon.UserMedia:IsAvailable(), "generated TOC metadata should be discovered and validate")

assert(addon.UserMedia:ApplyToCanvas(canvas), "enabled media should apply")
local fill = canvas.userMediaTexture.coords
assert(math.abs(fill[1] - (50 / 256)) < 0.0001, "Fill must crop horizontally around the focal point")
assert(math.abs(fill[2] - (150 / 256)) < 0.0001, "Fill crop must end at the focused content edge")
assert(fill[3] == 0 and math.abs(fill[4] - (100 / 128)) < 0.0001, "Fill must exclude padded TGA pixels")
assert(canvas.userMediaTexture.alpha == 0.8, "Package opacity must apply")
assert(canvas.userMediaDimTexture.color[4] == 0.2, "Package darkening must apply")
do
    local queue = {}
    C_Timer = {After=function(delay,fn) assert(delay == 0); queue[#queue+1]=fn end}
    function canvas.userMediaTexture:IsShown() return self.shown end
    local function tick() table.remove(queue,1)() end
    addon.UserMedia:HoldForMapRestore(canvas)
    assert(not canvas.userMediaTexture.shown and not canvas.userMediaDimTexture.shown)
    tick()
    addon.UserMedia:ApplyToCanvas(canvas)
    assert(not canvas.userMediaTexture.shown, "a layout refresh must not flash the image during restore")
    tick()
    assert(canvas.userMediaTexture.shown and canvas.userMediaDimTexture.shown and #queue==0)
    addon.UserMedia:HoldForMapRestore(canvas)
    addon.UserMedia:HideOnCanvas(canvas)
    while #queue>0 do tick() end
    assert(not canvas.userMediaTexture.shown, "a stale reveal must not undo a theme change")
    addon.UserMedia:ApplyToCanvas(canvas)

    -- A restored windowed map can be visible one draw before its tiles.
    -- No change to chat or the map is required, even at 40% canvas opacity.
    local owner, combat, made = "OpenMap", false, 0
    local function panel(level)
        return {
            IsForbidden=function(self) return self.forbidden end,
            IsVisible=function(self) return not self.closed end,
            IsMaximized=function(self) return self.full end,
            GetFrameLevel=function() return level end,
            GetFrameStrata=function() return "MEDIUM" end,
            GetEffectiveAlpha=function(self) return self.alpha or 1 end,
        }
    end
    local map, scroll = panel(1), panel(2)
    WorldMapFrame, map.ScrollContainer = map, scroll
    InCombatLockdown = function() return combat end
    UIParent = {GetEffectiveScale=function() return .7 end}
    canvas.GetEffectiveScale = UIParent.GetEffectiveScale
    addon.isForever, addon.db.canvasAlpha = true, .4
    addon.CanvasCompatibility = {
        GetWorldMapExternalOwner=function() return owner end,
        GetWorldMapOwnerFacts=function(id) return {restoreTileBackdrop=id == "OpenMap"} end,
    }
    assert(loadfile("Core/CanvasFrameState.lua"))("Offhand", addon)
    addon.WorkspaceRegions = {FrameRect=function(_, f)
        if f == canvas then return 100, 220, 100, 100 end
        assert(f == scroll)
        return scroll.left or 110, 200, 65, 50
    end}
    CreateFrame = function(kind, name, parent)
        assert(kind == "Frame" and name == nil and parent == canvas)
        made = made + 1
        local f = Texture()
        function f:EnableMouse(enabled) self.mouse = enabled end
        function f:SetFrameStrata(s) self.strata = s end
        function f:SetFrameLevel(n) self.level = n end
        function f:GetFrameStrata() return self.strata end
        function f:GetFrameLevel() return self.level end
        function f:SetScript(k, fn) assert(k == "OnUpdate"); self.update = fn end
        function f:CreateTexture(_, layer, _, sublevel)
            assert(layer == "OVERLAY" and sublevel == 7)
            return Texture()
        end
        return f
    end
    local function hold()
        addon.UserMedia:HoldForMapRestore(canvas)
        return canvas.mapRestoreBacking
    end
    local function finish() while #queue > 0 do tick() end end
    local f = hold()
    assert(f.shown and f.mouse == false and f.level == 1 and f.strata == "MEDIUM")
    assert(f.point[2] == canvas and f.point[4] == 10 and f.point[5] == -20)
    assert(f.width == 65 and f.height == 50 and f.fill.color[4] == 1)
    f.update()
    tick()
    assert(f.shown and not canvas.userMediaTexture.shown)
    tick()
    assert(not f.shown and not f.update and canvas.userMediaTexture.shown)
    for _, change in ipairs({
        {map, "closed", true}, {map, "full", true}, {map, "forbidden", true},
        {scroll, "left", 112}, {scroll, "alpha", .75}, {scroll, "closed", true},
    }) do
        assert(hold().shown)
        change[1][change[2]] = change[3]
        f.update()
        assert(not f.shown and not f.update, "stale map backing survived an ownership change")
        change[1][change[2]] = nil
        finish()
    end
    scroll.left = 99
    assert(not hold().shown, "a map crossing onto Mainhand must not get a backing")
    finish()
    scroll.left = nil
    map.ScrollContainer = panel(1)
    assert(not hold().shown, "ambiguous tile stacking must not hide the map")
    finish()
    map.ScrollContainer, owner = scroll, "other"
    assert(not hold().shown)
    finish()
    owner, combat = "OpenMap", true
    assert(not hold().shown)
    finish()
    combat = false
    hold()
    addon.UserMedia:HideOnCanvas(canvas)
    addon.UserMedia:ApplyToCanvas(canvas)
    hold()
    tick(); tick(); tick()
    assert(f.shown and made == 1, "an older release must not remove a newer hold")
    addon.UserMedia:HideOnCanvas(canvas)
    finish()
    assert(not f.shown and not f.update and not canvas.userMediaTexture.shown)
    addon.isForever, addon.db.canvasAlpha, CreateFrame, UIParent, WorldMapFrame, InCombatLockdown = nil
    C_Timer = nil
end
local opacitySettings = {userMediaEnabled = true, canvasAlpha = .5}
assert(addon.UserMedia:ApplyToCanvas(canvas, opacitySettings))
assert(canvas.bgTexture.color[4] == .5 and canvas.userMediaTexture.alpha == .4
    and canvas.userMediaDimTexture.color[4] == .1, "Canvas opacity must affect all Studio background layers")
opacitySettings.canvasAlpha = 0
assert(addon.UserMedia:ApplyToCanvas(canvas, opacitySettings))
assert(canvas.bgTexture.color[4] == 0 and canvas.userMediaTexture.alpha == 0
    and canvas.userMediaDimTexture.color[4] == 0, "Canvas opacity zero must make Studio media transparent")

addon.UserMedia:SetFitMode("FIT")
addon.UserMedia:ApplyToCanvas(canvas)
assert(canvas.userMediaTexture.width == 100 and canvas.userMediaTexture.height == 50,
    "Fit must preserve image aspect ratio within the canvas")
assert(canvas.userMediaTexture.coords[2] == 200 / 256
    and canvas.userMediaTexture.coords[4] == 100 / 128,
    "Fit must exclude power-of-two padding")

addon.UserMedia:SetFitMode("STRETCH")
addon.UserMedia:ApplyToCanvas(canvas)
assert(canvas.userMediaTexture.allPoints == canvas, "Stretch must cover the canvas")
assert(canvas.userMediaTexture.coords[2] == 200 / 256, "Stretch must use only image content")

-- Exercise the real theme dispatcher with two independent region geometries.
local other={width=400,height=100,bgTexture=Texture()}
other.GetWidth,other.GetHeight,other.CreateTexture=canvas.GetWidth,canvas.GetHeight,canvas.CreateTexture
other.SetBackdrop,other.SetBackdropColor=canvas.SetBackdrop,canvas.SetBackdropColor
addon.canvases={portrait=canvas,wide=other}
addon.WorkspaceRegions={IsCanvas=function(_,f)return f==canvas or f==other end}
assert(loadfile('UI/Themes.lua'))('Offhand',addon)
addon.db.userMediaEnabled=false
assert(addon.Themes:SetRegionMediaMode('portrait','IMAGE'))
assert(addon.Themes:SetRegionMediaMode('wide','IMAGE'))
assert(addon.Themes:SetRegionMediaFit('portrait','FILL'))
assert(addon.Themes:SetRegionMediaFit('wide','FIT'))
assert(canvas.userMediaTexture~=other.userMediaTexture,'Regions shared mutable texture state')
assert(math.abs(canvas.userMediaTexture.coords[1]-50/256)<.0001)
assert(other.userMediaTexture.width==200 and other.userMediaTexture.height==100)
assert(other.userMediaTexture.alpha==.8 and other.userMediaDimTexture.color[4]==.2)
assert(canvas.backdropColor[4]==0 and other.backdropColor[4]==0,'Theme backdrop obscured the installed image')
assert(addon.db.userMediaEnabled==false and addon.db.userMediaFitMode=='STRETCH','Region image choice changed globals')
assert(addon.Themes:SetRegionMediaMode('portrait','THEME'))
assert(not canvas.userMediaTexture.shown and other.userMediaTexture.shown,'Theme-only region hid another region image')
assert(canvas.backdropColor[4]>.9 and other.backdropColor[4]==0,'Theme-only fallback did not restore its background fill')
assert(addon.Themes:SetRegionMediaMode('portrait','IMAGE'))
other.width=100;other.height=400;addon.Themes:ApplyCanvasTheme()
assert(other.userMediaTexture.width==100 and other.userMediaTexture.height==50,'Resizing did not recompute region fit')
assert(addon.Themes:SetRegionMediaFit('wide','STRETCH'))
assert(other.userMediaTexture.allPoints==other and other.userMediaTexture.coords[2]==200/256)
addon.UserMedia.status='MISSING';addon.UserMedia.metadata=nil;addon.Themes:ApplyCanvasTheme()
assert(not canvas.userMediaTexture.shown and not other.userMediaTexture.shown,'Missing package did not restore all themes')
addon.UserMedia:Refresh();addon.Themes:ApplyCanvasTheme()
assert(canvas.userMediaTexture.shown and other.userMediaTexture.shown,'Package recovery lost saved region intent')
addon.db.userMediaEnabled=true

addon.UserMedia.metadata = nil
addon.UserMedia.status = "INVALID"
assert(not addon.UserMedia:ApplyToCanvas(canvas), "invalid media must fall back safely")
assert(canvas.userMediaTexture.shown == false and canvas.userMediaDimTexture.shown == false,
    "invalid media must hide custom regions")

packageMetadata["X-Offhand-Media-Schema"] = "1"
local available, legacyStatus = addon.UserMedia:Refresh()
assert(not available and legacyStatus == "INVALID"
    and addon.UserMedia.reason == "LEGACY_OR_UNSUPPORTED_SCHEMA",
    "legacy executable packages must require safe regeneration")

packageMetadata["X-Offhand-Media-Schema"] = "2"
C_AddOns = nil
GetAddOnMetadata = function(name, field)
    assert(name == "Offhand_UserMedia")
    return packageMetadata[field]
end
local legacyApiAddon = { db = { userMediaEnabled = true, userMediaFitMode = "PACKAGE" } }
assert(loadfile("Core/UserMedia.lua"))("Offhand", legacyApiAddon)
legacyApiAddon:InitializeUserMedia()
assert(legacyApiAddon.UserMedia:IsAvailable(),
    "legacy clients should read code-free package metadata without loading addon code")

packageMetadata["X-Offhand-Opacity"] = "5"
local tamperedAvailable, tamperedStatus = legacyApiAddon.UserMedia:Refresh()
assert(not tamperedAvailable and tamperedStatus == "INVALID"
    and legacyApiAddon.UserMedia.reason == "PRESENTATION",
    "out-of-range declarative metadata must fail closed")

print("PASS: code-free Background Studio metadata, validation, fit modes, padding crop, and fallback verified!")
