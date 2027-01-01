"""Local Forever QA only. Replay by default. No vendor sources in Offhand packages."""
import argparse
import hashlib
from pathlib import Path
import os
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
BASE = "Layout/Presets/Base.lua"
PICTURES = "Style/Pictures.lua"
EDIT = {
    PICTURES: "f64c6b9c1d0411557ce206b298f9f20a5264aeb1c5773e119c51869032173507",
    BASE: "ecefd95fdb8b763a1c1d1ef6f03d1ddfa250e5554ca3b46c77a5a5d2451d89e5",
    "Layout/Zones.lua": "97af786cdcff3d172ea236faed89cdba6253185a9631ade3e8b77bc694697dc0",
    "Layout/Layout.lua": "f262a4a2b771047e7fa208e9f9312204d47d806bdb8c62e5d9d77df7338cffa7",
    "Layout/Cooldowns.lua": "f0811fcb0beef7cb7ee8cb9713ef8b7197033217e1b1ce1bd7b350a40936433f",
    "Core/Bridge.lua": "3d558775554ec9d9512170e5405c8d32be9a3f64349cea7e7a754d16745ca479",
}
INPUT = {
    "Style/Screens.lua": "97066add2e15d9af84775a0cdad7b95261e1079571707081ed822c7c041e281b",
    "DefaultUIPlusPlus.toc": "1f0b1acd146244ed64510cf21ecfd183e4ffd41a211f97455384f2d53a220db6",
    "Pure/LayoutMath.lua": "ce8855aec2fa03593adc88b46a842c9a3e5d677b988747036e2a5ccae61e4839",
    "Pure/MoverMath.lua": "4374905c8148b961bafb572a6216d7a7c4294799bca7c3310398234a5ca99119",
}
PRESETS = "38553ca5ef4058633fc7441ab9d18e057524466bd0c4e64480d031471ce70541"


def patch(original):
    files = {n: b.decode() for n, b in original.items()}

    def replace(path, old, new):
        if files[path].count(old) != 1:
            raise ValueError(f"Unexpected source in {path} at {old}")
        files[path] = files[path].replace(old, new)

    z = "Layout/Zones.lua"
    replace(z, "local current\n", "local current\n" + (HERE / "Viewport.lua").read_text(encoding="utf8"))
    replace(z, "    local moved = ns.Layout:MovedRects(preset.MOVED)", "")
    replace(z, "    local function fit(list)", """    local canvas = LayoutMath.View(width, height, physicalHeight)
    local r = self:Mainhand()
    local view = canvas
    if r then
        width, height = r.width, r.height
        view = LayoutMath.View(width, height, physicalHeight and physicalHeight * height / canvas.height)
        blizzard = localBoxes(blizzard, r)
    end
    local movedKeys = preset.MOVED
    if r and preset == ns.Layout.Presets.base and (arrangements.layout or "centered") == "centered" then
        movedKeys = { "bar.bottomleft", unpack(preset.MOVED) }
    end
    local moved = ns.Layout:MovedRects(movedKeys)
    local obstacles = localBoxes(moved, r)
    local function fit(list)""")
    replace(z, "    solved.moved = moved", "    solved.moved, solved.movedKeys = moved, movedKeys")
    replace(z, "blizzard, arrangements, moved)", "blizzard, arrangements, obstacles)")
    replace(z, "LayoutMath.Solve(preset, LayoutMath.View(width, height, physicalHeight))",
            "LayoutMath.Solve(preset, view)")
    # RoomyScale returns a global interface scale. Preserve the game's scale convention.
    replace(z, "local roomy = LayoutMath.RoomyScale(preset, physicalWidth, physicalHeight, solved.view.scale, base)",
            """local ratio = height / canvas.height
            local roomy = LayoutMath.RoomyScale(preset, physicalWidth * width / canvas.width,
                view.physicalHeight, view.scale, base and base / ratio)
            if roomy then roomy = roomy * ratio end""")
    replace(z, "    local changed = current == nil", """    if r then
        solved.mainhand, solved.localZones = r, solved.zones
        solved.mainhandLayout = arrangements.layout or "centered"
        solved.zones = LayoutMath.Zones(canvas, preset.band)
    end
    local changed = current == nil or (r ~= nil) ~= (current.mainhand ~= nil)
        or (r and not sameRect(r, current.mainhand)) or false""")

    # Feed the measured row into DPP's existing floor for small bars, grid and cast.
    # Ignore detached bars higher up or to one side. Never edit a profile.
    replace(BASE, "    Preset.moved = {}",
            """    templateGrid.savedRow = type(moved) == "table" and moved["bar.bottomleft"] or nil
    Preset.moved = {}""")
    replace(BASE, "        return band.bottom + at.firstRow + bottomRows(zones) * at.bottomRow - ROW_GAP",
            """        local top = band.bottom + at.firstRow + bottomRows(zones) * at.bottomRow - ROW_GAP
        local row = templateGrid.savedRow
        local center = (band.left + band.right) / 2
        if row and rules.name == "centered" and row.left < center and row.right > center
            and row.bottom < top + GAP and row.top > top and row.top <= top + at.bottomRow then
            return row.top
        end
        return top""")

    layout = "Layout/Layout.lua"
    replace(layout, "local keys = solved and solved.preset and solved.preset.MOVED",
            "local keys = solved and solved.movedKeys")
    # StatusBars queries status.xp even when Compact omits the band.
    replace(layout, "        Size = function(_, key)", """        Size = function(_, key)
            local result = ns.Layout.Zones:Get()
            if key == "status.xp" and result and result.mainhand and not result.placements[key]
                and result.placements["status.loose"] then
                key = "status.loose"
            end""")
    replace(layout, "return hang and placement.bare or placement",
            "return ns.Layout.Zones:OnCanvas(hang and placement.bare or placement)")
    replace(layout, "    return own\nend\n\n--- Where the element goes now",
            """    -- These defaults can already be live canvas coordinates. The tooltip
    -- copies tooltip.corner, and chat and bags can occupy Offhand's workspace.
    if key == "chat.general" or key == "notice" or key == "bags.window"
        or (key == "tooltip" and anchors["tooltip.corner"]) then return own end
    return ns.Layout.Zones:OnCanvas(own)
end

--- Where the element goes now""")
    replace(layout, "rects[#rects + 1] = rect\n        end\n    end\n    return { stack",
            "rects[#rects + 1] = ns.Layout.Zones:LocalBoxes({rect})[1]\n        end\n    end\n    return { stack")
    replace(layout, "    tooltipCorner:ClearAllPoints()",
            '    corner = ns.Layout.Zones:OnCanvas(corner, "Screen")\n    tooltipCorner:ClearAllPoints()')
    replace("Layout/Cooldowns.lua", "    local y = slot.y",
            '    slot = ns.Layout.Zones:OnCanvas(slot, "Screen")\n    local y = slot.y')
    replace("Core/Bridge.lua", "function api:Screen()\n    local width, height = GetPhysicalScreenSize()",
            """function api:Screen()
    local width, height = GetPhysicalScreenSize()
    local r = ns.Layout.Zones:Mainhand()
    if r and type(width) == "number" and type(height) == "number" then
        width = math.floor(width * r.width / r.screenWidth + 0.5)
        height = math.floor(height * r.height / r.screenHeight + 0.5)
    end""")
    replace(PICTURES, "local Zones = { JOIN = 16 }", "local Zones = { JOIN = 16 }\n" +
            (HERE / "Preview.lua").read_text(encoding="utf8"))
    replace(PICTURES, "    made[picture] = parts", """    made[picture] = parts
    local key = fit and not opts.sketch and name:match("^pack%.screen%.(%a+)$")
    if Zones.mainhandLayouts[key] and parts.places and parts.pieces then
        parts.mainhandName, parts.units = key, {}
    end""")
    replace(PICTURES, "            Zones.Layer(parts, canvas, spec.size, frame, layer, opts.grow)",
            """            local nextZone = #parts.zones + 1
            Zones.Layer(parts, canvas, spec.size, frame, layer, opts.grow)
            if parts.units then Zones.TrackUnit(parts, layer, frame, parts.zones[nextZone]) end""")
    replace(PICTURES, "    self:RefreshPicture(picture)\n    return picture",
            """    if parts.units then Zones.WatchPicture(picture) end
    self:RefreshPicture(picture)
    return picture""")
    return {n: s.encode() for n, s in files.items()}


def require(ok, message):
    if not ok:
        raise SystemExit(message)


def read(root, path, digest=None):
    f = root / path
    require(f.resolve() == f and f.is_file(), f"Unexpected path {f}")
    data = f.read_bytes()
    require(not digest or hashlib.sha256(data).hexdigest() == digest, f"Unreviewed file {f}")
    return data


def replay(root, patched, *, stock=False, hashes=INPUT):
    presets = sorted((root / "Layout/Presets").glob("*.lua"))
    inputs = {n: read(root, n, h) for n, h in hashes.items()}
    definitions = {p.relative_to(root).as_posix(): read(root, p.relative_to(root)) for p in presets}
    # Base is separately pinned in EDIT. Validate the remaining definitions even
    # when verifying a patched install, where Base no longer has its stock bytes.
    require(BASE in definitions and hashlib.sha256(b"".join(data for name, data in definitions.items()
            if name != BASE)).hexdigest() == PRESETS, "Presets changed")
    with tempfile.TemporaryDirectory() as stage:
        for n, data in {**inputs, **definitions, **patched}.items():
            path = Path(stage) / n
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            if n.endswith(".lua"):
                subprocess.run(["luac", "-p", str(path)], check=True)
        if stock:
            subprocess.run(["lua", "tests/hud-profile-transfer.lua", "--stock", stage, stock],
                           cwd=HERE.parents[1], check=True)
            if stock in ("0.8.7", "0.8.8"):
                subprocess.run(["lua", "tests/addon-options-bounds.lua", "--stock-chat", stage],
                               cwd=HERE.parents[1], check=True)
        else:
            subprocess.run(["lua", str(HERE / "replay.lua")], cwd=stage, check=True)


def update(root, before, after):
    def swap(n, old, new):
        with tempfile.NamedTemporaryFile(dir=root, delete=False) as f:
            f.write(new)
        tmp = Path(f.name)
        try:
            require(read(root, n) == old, f"Concurrent change to {n}")
            os.replace(tmp, root / n)
        finally:
            tmp.unlink(missing_ok=True)

    done = []
    try:
        for n in EDIT:
            if before[n] == after[n]:
                continue
            swap(n, before[n], after[n])
            done.append(n)
        require(all(read(root, n) == after[n] for n in EDIT), "Readback failed")
    except BaseException:
        for n in reversed(done):
            swap(n, after[n], before[n])
        raise
    print("Verified", len(done), "files in", root)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("addon", type=Path)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--install", type=Path, metavar="NEW_BACKUP")
    mode.add_argument("--restore", type=Path, metavar="BACKUP")
    mode.add_argument("--verify", type=Path, metavar="BACKUP")
    args = parser.parse_args()
    root = args.addon.resolve()
    require(root.name == "DefaultUIPlusPlus" and root.parents[2].name == "_forever_", "Expected Forever DPP")
    source = (args.restore or args.verify or root).resolve()
    original = {n: read(source, n, h) for n, h in EDIT.items()}
    patched = patch(original)
    installed = {n: read(root, n) for n in EDIT}
    require(installed == (original if source == root else patched), "Install differs, leaving it untouched")
    if args.restore:
        update(root, installed, original)
        return
    replay(root, patched)
    if args.install:
        backup = args.install.resolve()
        require(root not in backup.parents and not backup.exists(), "Choose a new external backup folder")
        backup.mkdir(parents=True)
        for n, data in original.items():
            (backup / n).parent.mkdir(parents=True, exist_ok=True)
            (backup / n).write_bytes(data)
            read(backup, n, EDIT[n])
        for tool in ("patch.py", "Viewport.lua", "Preview.lua", "replay.lua"):
            data = read(HERE, tool)
            (backup / tool).write_bytes(data)
            require(read(backup, tool) == data, f"Backup failed for {tool}")
        print("Verified originals in", backup)
        update(root, installed, patched)


if __name__ == "__main__":
    main()
