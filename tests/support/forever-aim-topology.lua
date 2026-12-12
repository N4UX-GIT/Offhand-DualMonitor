local addon = {db = {enabled = true}, isForever = true}
assert(loadfile(arg[1]))("Offhand", addon)
assert(loadfile(arg[2]))()
for _, scale in ipairs({1, 0.75, 0.5}) do
    UIParent = {GetWidth = function() return 4720*scale end, GetHeight = function() return 1977*scale end}
    GetPhysicalScreenSize = function() return 4720,1977 end
    local m = addon.Viewport:GetMetrics()
    assert(m.companionTopology and m.topologyStatus == "READY", tostring(m.topologyStatus))
    assert(m.gamePixelLeft == 1080 and m.gamePixelBottom == 322 and m.gamePixelWidth == 2560 and m.gamePixelHeight == 1440)
    assert(m.workspaceLeft == 3640*scale and m.workspaceBottom == 0 and m.workspaceWidth == 1080*scale and m.workspaceHeight == 1920*scale)
end
print("PASS: reporter's padded topology loaded at three UI scales: " .. arg[1])
