--[[
    Offhand: Multi-Monitor Workspace Addon
    Core/UserMedia.lua: Optional Background Studio media-package integration
--]]

local _, Offhand = ...

local UserMedia = {}
Offhand.UserMedia = UserMedia

local ADDON_NAME = "Offhand_UserMedia"
local SUPPORTED_SCHEMA = 2
local LIBRARY_SCHEMA = 3
local SECOND_TEXTURE = "Interface\\AddOns\\Offhand_UserMedia\\Textures\\Background2.tga"
local EXPECTED_TEXTURE = "Interface\\AddOns\\Offhand_UserMedia\\Textures\\Background.tga"
local VALID_FITS = { FILL = true, FIT = true, STRETCH = true }

local function BoundedNumber(value, minimum, maximum)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then
        return nil
    end
    if value < minimum or value > maximum then return nil end
    return value
end

local function PositiveInteger(value, maximum)
    value = tonumber(value)
    if not value or value ~= math.floor(value) or value < 1 or value > maximum then return nil end
    return value
end

local function IsPowerOfTwo(value)
    if not value or value < 1 then return false end
    while value > 1 and value % 2 == 0 do value = value / 2 end
    return value == 1
end

local function GetMetadata(field)
    local getter = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    if not getter then return nil end
    local ok, value = pcall(getter, ADDON_NAME, field)
    if not ok or value == nil or value == "" then return nil end
    return value
end

local function ReadAsset(schema, prefix, texture)
    local function Get(suffix) return GetMetadata(prefix .. suffix) end
    return {
        schema = schema, generatorVersion = GetMetadata("X-Offhand-Generator-Version"), texture = texture,
        id = Get("ID"), name = Get("Name"),
        imageWidth = Get("Image-Width"), imageHeight = Get("Image-Height"),
        textureWidth = Get("Texture-Width"), textureHeight = Get("Texture-Height"),
        suggestedFit = Get("Suggested-Fit"), zoom = Get("Zoom"),
        focalX = Get("Focal-X"), focalY = Get("Focal-Y"),
        opacity = Get("Opacity"), dim = Get("Dim"), matte = Get("Matte"),
    }
end

local function ReadPackageMetadata()
    local schema = GetMetadata("X-Offhand-Media-Schema")
    if schema == nil then return nil, "METADATA_NOT_FOUND" end
    schema = tonumber(schema)
    if schema ~= SUPPORTED_SCHEMA and schema ~= LIBRARY_SCHEMA then return nil, "LEGACY_OR_UNSUPPORTED_SCHEMA" end
    if schema == SUPPORTED_SCHEMA then return {ReadAsset(schema, "X-Offhand-", EXPECTED_TEXTURE)} end
    local count = PositiveInteger(GetMetadata("X-Offhand-Asset-Count"), 2)
    if not count then return {}, "ASSET_COUNT" end
    local assets = {}
    for index = 1, count do
        assets[index] = ReadAsset(schema, "X-Offhand-Asset-" .. index .. "-",
            index == 1 and EXPECTED_TEXTURE or SECOND_TEXTURE)
    end
    return assets
end

local function ValidatePackage(source)
    if type(source) ~= "table" then return nil, "NO_METADATA" end
    if tonumber(source.schema) ~= SUPPORTED_SCHEMA and tonumber(source.schema) ~= LIBRARY_SCHEMA then return nil, "SCHEMA" end
    if source.texture ~= EXPECTED_TEXTURE and source.texture ~= SECOND_TEXTURE then return nil, "TEXTURE_PATH" end
    if source.schema == LIBRARY_SCHEMA and (type(source.id) ~= "string" or #source.id < 1 or #source.id > 40
        or not source.id:match("^[%w_-]+$") or type(source.name) ~= "string" or #source.name < 1
        or #source.name > 192 or source.name:find("[%c|]") or not source.name:find("%S")) then return nil,"ASSET_IDENTITY" end

    local imageWidth = PositiveInteger(source.imageWidth, 4096)
    local imageHeight = PositiveInteger(source.imageHeight, 4096)
    local textureWidth = PositiveInteger(source.textureWidth, 4096)
    local textureHeight = PositiveInteger(source.textureHeight, 4096)
    if not imageWidth or not imageHeight or not textureWidth or not textureHeight
        or imageWidth > textureWidth or imageHeight > textureHeight
        or not IsPowerOfTwo(textureWidth) or not IsPowerOfTwo(textureHeight) then
        return nil, "DIMENSIONS"
    end

    local suggestedFit = tostring(source.suggestedFit or ""):upper()
    if not VALID_FITS[suggestedFit] then return nil, "FIT" end
    local matte = tostring(source.matte or ""):upper()
    if not matte:match("^#%x%x%x%x%x%x$") then return nil, "MATTE" end
    local generatorVersion = PositiveInteger(source.generatorVersion, 100000)
    local zoom = BoundedNumber(source.zoom, 1, 2)
    local focalX = BoundedNumber(source.focalX, 0, 1)
    local focalY = BoundedNumber(source.focalY, 0, 1)
    local opacity = BoundedNumber(source.opacity, 0.1, 1)
    local dim = BoundedNumber(source.dim, 0, 0.8)
    if not generatorVersion or not zoom or not focalX or not focalY or not opacity or not dim then
        return nil, "PRESENTATION"
    end

    return {
        schema = tonumber(source.schema),
        id = source.schema == LIBRARY_SCHEMA and source.id or "shared",
        name = source.schema == LIBRARY_SCHEMA and source.name or "Shared background",
        generatorVersion = generatorVersion,
        texture = source.texture,
        imageWidth = imageWidth,
        imageHeight = imageHeight,
        textureWidth = textureWidth,
        textureHeight = textureHeight,
        suggestedFit = suggestedFit,
        zoom = zoom,
        focalX = focalX,
        focalY = focalY,
        opacity = opacity,
        dim = dim,
        matte = matte,
    }
end

local function SetSolidColor(texture, r, g, b, a)
    if not texture then return end
    if texture.SetColorTexture then
        texture:SetColorTexture(r, g, b, a)
    elseif texture.SetTexture and texture.SetVertexColor then
        texture:SetTexture("Interface\\Buttons\\WHITE8X8")
        texture:SetVertexColor(r, g, b, a)
    end
end

local function HexColor(value)
    local hex = tostring(value or "#161922"):match("^#(%x%x%x%x%x%x)$") or "161922"
    return tonumber(hex:sub(1, 2), 16) / 255,
        tonumber(hex:sub(3, 4), 16) / 255,
        tonumber(hex:sub(5, 6), 16) / 255
end

function UserMedia:Refresh()
    local sources, readReason = ReadPackageMetadata()
    self.installed = sources ~= nil or readReason == "LEGACY_OR_UNSUPPORTED_SCHEMA"
    self.metadata, self.assets, self.assetList = nil, {}, {}
    local reason = readReason
    local pixels = 0
    if sources and #sources == 0 then reason = reason or "ASSET_COUNT" end
    for _, source in ipairs(sources or {}) do
        local media, invalid = ValidatePackage(source)
        if not media then reason = invalid; break end
        if self.assets[media.id] then reason = "DUPLICATE_ID"; break end
        pixels = pixels + media.textureWidth * media.textureHeight
        if media.schema == LIBRARY_SCHEMA and pixels > 2048 * 1024 then reason = "PIXEL_BUDGET"; break end
        self.assets[media.id] = media
        self.assetList[#self.assetList + 1] = media
    end
    if not reason then self.metadata = self.assetList[1] end
    if not self.metadata then self.assets, self.assetList = {}, {} end
    self.reason = reason
    self.status = self.metadata and "AVAILABLE" or self.installed and "INVALID" or "MISSING"
    return self.metadata ~= nil, self.status
end

function UserMedia:GetAssets()
    local result = {}
    for _, asset in ipairs(self.assetList or {}) do result[#result+1] = {id=asset.id, name=asset.name} end
    return result
end

function UserMedia:GetAsset(settings)
    local id = type(settings) == "table" and settings.userMediaAssetID
    if id ~= nil then return type(id) == "string" and self.assets and self.assets[id] or nil end
    return self.metadata
end

function UserMedia:IsAvailable()
    return self.status == "AVAILABLE" and type(self.metadata) == "table"
end

function UserMedia:GetStatus()
    return self.status or "MISSING", self.reason, self.metadata
end

function UserMedia:GetFitMode(settings)
    settings=type(settings)=="table" and settings or Offhand.db
    local configured = settings and tostring(settings.userMediaFitMode or "PACKAGE"):upper() or "PACKAGE"
    if configured ~= "PACKAGE" and VALID_FITS[configured] then return configured end
    local media = self:GetAsset(settings)
    return media and media.suggestedFit or "FILL"
end

function UserMedia:SetFitMode(mode)
    mode = tostring(mode or "PACKAGE"):upper()
    if mode ~= "PACKAGE" and not VALID_FITS[mode] then return false end
    if Offhand.db then Offhand.db.userMediaFitMode = mode end
    if Offhand.UpdateTheme then Offhand:UpdateTheme() end
    return true
end

function UserMedia:SetEnabled(enabled)
    if not Offhand.db then return false end
    if enabled and not self:IsAvailable() then self:Refresh() end
    if enabled and not self:IsAvailable() then
        Offhand.db.userMediaEnabled = false
        return false, self.status
    end
    Offhand.db.userMediaEnabled = enabled == true
    if Offhand.UpdateTheme then Offhand:UpdateTheme() end
    return Offhand.db.userMediaEnabled
end

-- On Forever a restored map can report a visible scroll area before the first
-- tiles paint. Back just the scroll area, above the tabs but below the tiles.
-- Use independent coordinates so neither frame acquires a new anchor.
local function MapInterior(map, canvas)
    local scroll = map.ScrollContainer
    if not scroll or scroll:IsForbidden() or map:IsMaximized()
        or not map:IsVisible() or not scroll:IsVisible()
        or map:GetEffectiveAlpha() ~= 1 or scroll:GetEffectiveAlpha() ~= 1
        or map:GetFrameStrata() ~= "MEDIUM" or map:GetFrameLevel() < 1
        or scroll:GetFrameStrata() ~= "MEDIUM" or scroll:GetFrameLevel() < 2
        or canvas:GetEffectiveScale() ~= UIParent:GetEffectiveScale() then return end
    local regions = Offhand.WorkspaceRegions
    local x, y, w, h = regions:FrameRect(scroll)
    local left, top, width, height = regions:FrameRect(canvas)
    if x and left and w > 0 and h > 0 and x >= left and x+w <= left+width
        and y <= top and y-h >= top-height then
        return {x-left, y-top, w, h}
    end
end

local function ClearMapBacking(canvas)
    local backing = canvas.mapRestoreBacking
    if backing then
        backing:Hide()
        backing:SetScript("OnUpdate", nil)
    end
end

local function BackRestoringMap(canvas, hold)
    if not Offhand.isForever then return end
    local db, map = Offhand.db, WorldMapFrame
    if not map or not db or not db.userMediaEnabled then return end
    local media, compatibility = UserMedia:GetAsset(db), Offhand.CanvasCompatibility
    local owner = compatibility and compatibility.GetWorldMapExternalOwner()
    local facts = owner and compatibility.GetWorldMapOwnerFacts(owner)
    if not media or not facts or facts.restoreTileBackdrop ~= true then return end
    local function interior(frame) return MapInterior(frame, canvas) end
    local function geometry()
        if canvas.mapRestoreHold ~= hold or Offhand.db ~= db or Offhand._loggingOut
            or not db.userMediaEnabled or InCombatLockdown() then return end
        return Offhand.CanvasFrameState.ReadForTransition(map, interior)
    end
    local rect = geometry()
    if not rect then return end
    local backing = canvas.mapRestoreBacking
    if not backing then
        backing = CreateFrame("Frame", nil, canvas)
        backing:Hide()
        backing:EnableMouse(false)
        backing:SetFrameStrata("MEDIUM")
        -- Detached tabs use MEDIUM 1 even when chat text uses LOW.
        backing:SetFrameLevel(1)
        backing.fill = backing:CreateTexture(nil, "OVERLAY", nil, 7)
        backing.fill:SetAllPoints(backing)
        canvas.mapRestoreBacking = backing
    end
    if backing:GetFrameStrata() ~= "MEDIUM" or backing:GetFrameLevel() ~= 1 then return end
    local r, g, b = HexColor(media.matte)
    -- Canvas opacity dims the matte. The map above it is fully opaque.
    local opacity = BoundedNumber(db.canvasAlpha, 0, 1) or 1
    SetSolidColor(backing.fill, r * opacity, g * opacity, b * opacity, 1)
    backing:ClearAllPoints()
    backing:SetPoint("TOPLEFT", canvas, "TOPLEFT", rect[1], rect[2])
    backing:SetSize(rect[3], rect[4])
    backing:SetScript("OnUpdate", function()
        local now = geometry()
        if not now or now[1] ~= rect[1] or now[2] ~= rect[2]
            or now[3] ~= rect[3] or now[4] ~= rect[4] then ClearMapBacking(canvas) end
    end)
    backing:Show()
end

function UserMedia:HideOnCanvas(canvas)
    if not canvas then return end
    ClearMapBacking(canvas)
    canvas.mapRestoreHold = nil
    if canvas.userMediaTexture and canvas.userMediaTexture.Hide then canvas.userMediaTexture:Hide() end
    if canvas.userMediaDimTexture and canvas.userMediaDimTexture.Hide then canvas.userMediaDimTexture:Hide() end
end

-- The first rendered restore can have text and item counts but no panel
-- textures. Keep the package matte visible underneath for two UI updates.
-- Neither native frames nor any of their input handlers are touched.
function UserMedia:HoldForMapRestore(canvas)
    local texture = canvas.userMediaTexture
    if not texture or not texture:IsShown() or not (C_Timer and C_Timer.After) then return end
    self:HideOnCanvas(canvas)
    local hold = {}
    canvas.mapRestoreHold = hold
    C_Timer.After(0, function()
        C_Timer.After(0, function()
            if canvas.mapRestoreHold ~= hold then return end
            ClearMapBacking(canvas)
            canvas.mapRestoreHold = nil
            if Offhand._loggingOut then return end
            texture:Show()
            canvas.userMediaDimTexture:Show()
        end)
    end)
    BackRestoringMap(canvas, hold)
end

function UserMedia:ApplyToCanvas(canvas,settings)
    settings=type(settings)=="table" and settings or Offhand.db
    local media = self:GetAsset(settings)
    if not canvas or not settings or settings.userMediaEnabled ~= true or not self:IsAvailable() or not media then
        self:HideOnCanvas(canvas)
        return false
    end

    if not canvas.userMediaTexture and canvas.CreateTexture then
        canvas.userMediaTexture = canvas:CreateTexture(nil, "BACKGROUND", nil, -7)
    end
    if not canvas.userMediaDimTexture and canvas.CreateTexture then
        canvas.userMediaDimTexture = canvas:CreateTexture(nil, "BACKGROUND", nil, -6)
    end
    local texture = canvas.userMediaTexture
    local dimTexture = canvas.userMediaDimTexture
    if not texture or not dimTexture then return false end

    local matteR, matteG, matteB = HexColor(media.matte)
    local opacity = BoundedNumber(settings.canvasAlpha, 0, 1) or 1
    SetSolidColor(canvas.bgTexture, matteR, matteG, matteB, opacity)
    if texture.SetTexture then texture:SetTexture(media.texture) end
    if texture.SetVertexColor then texture:SetVertexColor(1, 1, 1, 1) end
    if texture.SetAlpha then texture:SetAlpha(media.opacity * opacity) end

    local contentU = media.imageWidth / media.textureWidth
    local contentV = media.imageHeight / media.textureHeight
    local fit = self:GetFitMode(settings)
    local canvasWidth = canvas.GetWidth and tonumber(canvas:GetWidth()) or 0
    local canvasHeight = canvas.GetHeight and tonumber(canvas:GetHeight()) or 0

    if texture.ClearAllPoints then texture:ClearAllPoints() end
    if fit == "FIT" and canvasWidth > 0 and canvasHeight > 0 then
        local scale = math.min(canvasWidth / media.imageWidth, canvasHeight / media.imageHeight)
        if texture.SetPoint then texture:SetPoint("CENTER", canvas, "CENTER", 0, 0) end
        if texture.SetSize then texture:SetSize(media.imageWidth * scale, media.imageHeight * scale) end
        if texture.SetTexCoord then texture:SetTexCoord(0, contentU, 0, contentV) end
    elseif fit == "FILL" and canvasWidth > 0 and canvasHeight > 0 then
        if texture.SetAllPoints then texture:SetAllPoints(canvas) end
        local sourceAspect = media.imageWidth / media.imageHeight
        local targetAspect = canvasWidth / canvasHeight
        local cropWidth, cropHeight = media.imageWidth, media.imageHeight
        if sourceAspect > targetAspect then cropWidth = media.imageHeight * targetAspect
        elseif sourceAspect < targetAspect then cropHeight = media.imageWidth / targetAspect end
        cropWidth = cropWidth / media.zoom
        cropHeight = cropHeight / media.zoom
        local left = (media.imageWidth - cropWidth) * media.focalX
        local top = (media.imageHeight - cropHeight) * media.focalY
        if texture.SetTexCoord then
            texture:SetTexCoord(left / media.textureWidth, (left + cropWidth) / media.textureWidth,
                top / media.textureHeight, (top + cropHeight) / media.textureHeight)
        end
    else
        if texture.SetAllPoints then texture:SetAllPoints(canvas) end
        if texture.SetTexCoord then texture:SetTexCoord(0, contentU, 0, contentV) end
    end

    if dimTexture.ClearAllPoints then dimTexture:ClearAllPoints() end
    if dimTexture.SetAllPoints then dimTexture:SetAllPoints(canvas) end
    SetSolidColor(dimTexture, 0, 0, 0, media.dim * opacity)
    if not canvas.mapRestoreHold then
        if texture.Show then texture:Show() end
        if dimTexture.Show then dimTexture:Show() end
    end
    return true
end

function UserMedia:GetDiagnostics()
    local media = self.metadata
    return {
        status = self.status or "MISSING",
        reason = self.reason,
        installed = self.installed == true,
        enabled = Offhand.db and Offhand.db.userMediaEnabled == true or false,
        schema = media and media.schema,
        assetCount = #(self.assetList or {}),
        generatorVersion = media and media.generatorVersion,
        fit = media and self:GetFitMode() or nil,
        imageWidth = media and media.imageWidth,
        imageHeight = media and media.imageHeight,
        textureWidth = media and media.textureWidth,
        textureHeight = media and media.textureHeight,
    }
end

function Offhand:InitializeUserMedia()
    UserMedia:Refresh()
end
