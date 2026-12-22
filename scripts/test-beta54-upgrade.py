"""Replay both published builds and this checkout with synthetic accounts and EllesmereUI 10.2.2.
Run with the path to a local AddOns folder. Never loads the game's SavedVariables.
"""
import argparse
import hashlib
import io
import subprocess
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PINS = {
    "53": "85896f15e8e628591520109a3747445aa7f456ac",
    "54": "1114ece1f817bc887b5f9dfa321a28391be49c48",
}
MODULES = ["Core/Config.lua", "Core/Viewport.lua", "Core/MainhandCompatibility.lua", "Core/MainhandGeometry.lua",
           "Core/AddonResilience.lua", "Core/Bridges.lua", "UI/Controls.lua", "Locales/enUS.lua",
           "Bridges/Shared/HUDGeometry.lua", "Bridges/EllesmereUI/Layout.lua",
           "Bridges/EllesmereUI/Windows.lua"]
VENDOR = {
    "EllesmereUI/EllesmereUI_PixelPerfect.lua": "fdf7c4174cb3d4355e69e0b3b5d6751cd697d98fb8f9f151aeda77c61eb3d897",
    "EllesmereUI/EllesmereUI_Startup.lua": "e20517ce6f4743fca710b7e241ffbc09efa2f55fecdeff72377739cff016419d",
    "EllesmereUIRaidFrames/EllesmereUIRaidFrames.lua": "238539a65a6686bbabbd4add708be49e905058a18150cf5309cc1c87e4b07a41",
    "EllesmereUIRaidFrames/EUI_RaidFrames_Reload.lua": "c25d6b5a5e721d3357058e538594be1b6d7faeecf50cd2054fc7a0ac6df6ca32",
    "EllesmereUIRaidFrames/EUI_RaidFrames_Events.lua": "7a000e8593ab95d6d27627624f61e3f8b6c29cb2ab6da21de05e8c7d0a24721e",
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("addons", type=Path)
    args = parser.parse_args()
    helpers = ROOT / "tests/support"
    for folder in ("EllesmereUI", "EllesmereUIActionBars", "EllesmereUIRaidFrames"):
        toc = args.addons / folder / f"{folder}.toc"
        if "## Version: 10.2.2" not in toc.read_text(encoding="utf-8-sig").splitlines():
            raise ValueError(f"Expected {folder} 10.2.2 for this historical replay")
    with tempfile.TemporaryDirectory(prefix="Offhand-beta54-") as tmp:
        base = Path(tmp)
        for file, expected in VENDOR.items():
            data = (args.addons / file).read_bytes()
            if hashlib.sha256(data).hexdigest() != expected:
                raise ValueError(f"Review updated EllesmereUI source before replaying {file}")
            (base / Path(file).name).write_bytes(data)
        for version, revision in PINS.items():
            print("Beta", version, revision, flush=True)
            payload = subprocess.check_output(
                ["git", "archive", "--format=zip", revision, "--", *MODULES], cwd=ROOT)
            with zipfile.ZipFile(io.BytesIO(payload)) as archive:
                for file in MODULES:
                    target = base / version / file
                    target.parent.mkdir(parents=True, exist_ok=True)
                    target.write_bytes(archive.read(file))
        for file in MODULES:
            target = base / "candidate" / file
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes((ROOT / file).read_bytes())
        subprocess.run(["lua", helpers / "beta54-scale.lua"], cwd=base, check=True)
        for version in (*PINS, "candidate"):
            subprocess.run(["lua", helpers / "beta54-raid.lua", version],
                           cwd=base / version, check=True)
        print("Historical controls and candidate simulations passed. Live validation still required.")


if __name__ == "__main__":
    main()
