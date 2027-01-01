-- Forever 71619, Formwise 1.7.0. Bars.lua caches the font path and
-- icon size. The client can rescale the labels without changing either key.
-- Let the viewport compare the same labels across a confirmed font resize.
local _, Offhand = ...
local API = Offhand.API
if not API or API.BRIDGE_CONTRACT ~= 1 or not API.IsForeverClient() then return end

local function Safe(frame)
    return frame and not (frame.IsForbidden and frame:IsForbidden())
        and not (frame.IsProtected and frame:IsProtected())
end

local function VisitResizeFonts(_, _, visit)
    local stack, icons = _G.FormwiseFrame, _G.FormwiseIcons
    if not visit or not Safe(stack) or not stack.bars or not C_AddOns or not C_AddOns.GetAddOnMetadata
        or C_AddOns.GetAddOnMetadata("Formwise", "Version") ~= "1.7.0" then return end

    -- Bars.lua applyFont uses 10 for explicit faces. The stock template
    -- uses a false cache key and must continue to inherit its own size.
    local function Value(bar, label)
        if Safe(label) and label.appliedFont == bar.fontPath then
            visit(label, bar.fontPath, 10)
        end
    end
    for _, bar in pairs(stack.bars) do
        if Safe(bar) and type(bar.fontPath) == "string" then
            Value(bar, bar.text)
            Value(bar, bar.percent)
            if bar.number and bar.number.steps then
                for _, step in ipairs(bar.number.steps) do Value(bar, step.text) end
            end
        end
    end

    -- Each shift count has its own clipped layer. Match setNumberSize's
    -- cache key so a change of icon size or font belongs to Formwise.
    if not Safe(icons) or not icons.shifts then return end
    for _, holder in pairs(icons.shifts) do
        local size = holder.size
        if Safe(holder) and type(size) == "number" and size > 0 and holder.layers then
            for _, layer in ipairs(holder.layers) do
                local label = layer.text
                if Safe(label) then
                    local file = label:GetFont()
                    if file and layer.fontKey == file .. size then
                        visit(label, file, math.max(6, math.floor(size * .6)))
                    end
                end
            end
        end
    end
end

API.RegisterBridge("Formwise", {contract = API.BRIDGE_CONTRACT, VisitResizeFonts = VisitResizeFonts})
