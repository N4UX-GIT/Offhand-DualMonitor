-- Match the Viewport's physical to UIParent conversion, including its narrow
-- display correction. Side names identify Mainhand; scale is spanned
-- UIParent scale. The fifth argument converts physical pixels to UI units.
-- Use from the checkout root via
-- dofile("tests/support/display-matrix.lua")(function(rect, scale, label, side, pixel) ... end)
return function(callback)
    for _, size in ipairs({
        {1920,1080,1920,1080}, {2560,1440,2560,1440}, {3840,2160,3840,2160},
        {3440,1440,2560,1440}, {2560,1440,1920,1080}, {1920,1080,3840,2160},
        {1920,1080,1080,1920}, {2560,1440,1440,2560}, {3840,2160,2160,3840},
        {1080,1920,1920,1080}, {1440,2560,1440,2560},
        -- Low resolution and asymmetric laptop/desktop pairings.
        {1280,720,1280,720}, {1366,768,1920,1080}, {1600,900,1600,900},
        -- Rotate each 16:10 pair in both directions, including portrait Mainhand.
        {1920,1200,1200,1920}, {1200,1920,1920,1200},
        {2560,1600,1600,2560}, {1600,2560,2560,1600},
        -- Ultrawide Mainhand with landscape and portrait Offhand.
        {2560,1080,1920,1080}, {3440,1440,1440,2560}, {5120,1440,2560,1440},
        -- 4:3, 5:4, 3:2, and taller laptops with a desktop display.
        {1024,768,1920,1080}, {1280,1024,1920,1080}, {1600,1200,2560,1440},
        {2256,1504,1920,1080}, {1920,1200,3840,2160}, {2880,1800,2560,1440},
        -- Portrait Mainhand, including 4K, and a matching portrait pair.
        {768,1366,1920,1080}, {1080,1920,1080,1920}, {1440,2560,2560,1440},
        {2160,3840,3840,2160}, {2160,3840,1920,1080},
        -- Wide mixed-density displays with a smaller secondary screen.
        {3840,2160,1080,1920}, {2560,1440,1080,1920}, {3840,1600,1920,1080},
        {5120,2160,1440,2560}, {5120,1440,1080,1920},
    }) do
        local gw,gh,ww,wh = unpack(size)
        for _, side in ipairs({"LEFT","RIGHT","TOP","BOTTOM"}) do
            local stacked = side=="TOP" or side=="BOTTOM"
            local pw,ph = stacked and math.max(gw,ww) or gw+ww, stacked and gh+wh or math.max(gh,wh)
            local alignments = (stacked and gw~=ww or not stacked and gh~=wh) and {0,.5,1} or {0}
            for _, align in ipairs(alignments) do
                local x = stacked and (pw-gw)*align or (side=="RIGHT" and ww or 0)
                local y = stacked and (side=="TOP" and wh or 0) or (ph-gh)*align
                for _, nativeScale in ipairs({.64,.8,1}) do
                    local scale = nativeScale * math.min(gh/ph, gw*768/(1100*ph))
                    local factor = 768/(ph*scale)
                    local rect = {isSpanned=true, left=x*factor, right=(x+gw)*factor,
                        bottom=y*factor, top=(y+gh)*factor, width=gw*factor, height=gh*factor,
                        screenWidth=pw*factor, screenHeight=ph*factor}
                    local label = ("%dx%d + %dx%d %s %.1f @%.2f"):format(gw,gh,ww,wh,side,align,nativeScale)
                    callback(rect,scale,label,side,factor)
                end
            end
        end
    end
end
