"""Run local, pinned Forever suite code with synthetic in-memory profiles only."""
import argparse
import hashlib
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
REVIEWED = {
    "DefaultUIPlusPlus/Pure/ProfileText.lua": "11878a185ec26f5c9ca2c83aeb67a633f33d6859540d9ed9793f1953381f2a48",
    "DefaultUIPlusPlus/Pure/Schema.lua": "d6324a469ab5193bcd0c668b9b591d28a2b1b9ae13c209b6c4d7da2538e4d307",
    "DefaultUIPlusPlus/Core/Transfer.lua": "6fb1d3696cb7b606ccd292fa5e8d02660a18b01e38e2c1478d00c513b41d8080",
    "ElvUI/Game/Shared/General/Distributor.lua": "3a39a7c5fb95ead76d25cdaa9ca97b0cf289d45518cfcce3c12ceed0df817eac",
    "ElvUI/Game/Shared/General/Core.lua": "7ee0402e6f62c1b6dce6ec8e7a1291930ec18a9554978f83a018f7ed45cab7cb",
    "ElvUI/Game/Shared/General/Movers.lua": "3f131ccb3282025ffd9b9d80987a5d901ced07c94b0120f5edcd76a22fdc6cbb",
}

DAYLIGHT_BASE = {
    "DaylightUI/EditMode.lua": "f486dbd7ff3f4b5290e6655d7b3cdc05f0ad2473e4d68791d38e24e84b0f856c",
    "DaylightUI/EditModeBase.lua": "e7e37d62790289c4218d3e301bcfa6863fce133c1865279f90a9c4bd33abdaec",
}
# Match complete reviewed sets. Mixing Profiles and Bars from different
# versions could otherwise pass a per-file allowlist.
DAYLIGHT_302_303 = (
    "5260471f1f2b44988c212940a0942391335e043bb4634690dbc8ceac312bfc9b",
    "b3bc71ea5afa37ac4764227371a9c3a0b37f9a4c9632309415aca33369ab9f5a",
)
DAYLIGHT = {
    "2.8.6": ("065bdc9949e3d8e3bd6eef654109c62ff3ebdffc39e74b7f8480fb7270082ca6",
              "837a62f9895dd635f60d2445c8d2cde8379a2d2370d7881b162694fdf3d98ce2"),
    "3.0.1": ("5260471f1f2b44988c212940a0942391335e043bb4634690dbc8ceac312bfc9b",
              "907d147c4d421fdf3a7b342035ddb0d7424d4a171fce61cad73a63a191ff2e6b"),
    "3.0.2": DAYLIGHT_302_303,
    "3.0.3": DAYLIGHT_302_303,
}


def reviewed_sources(folder, digests):
    sources = {}
    for path, digest in digests.items():
        data = (folder / path).read_bytes()
        if hashlib.sha256(data).hexdigest() != digest:
            raise SystemExit(f"Unreviewed {path}. Review before updating the replay.")
        sources[Path(path).stem] = data.decode("utf-8-sig").replace("\r\n", "\n")
    return sources


def replay_daylight(folder, offhand):
    toc = (folder / "DaylightUI/DaylightUI.toc").read_text(encoding="utf-8-sig")
    version = re.findall(r"^## Version:\s*(\S+)", toc, re.M)
    if len(version) != 1 or version[0] not in DAYLIGHT:
        raise SystemExit("Unreviewed DaylightUI version. Review before updating the replay.")
    profiles_hash, bars_hash = DAYLIGHT[version[0]]
    sources = reviewed_sources(folder, {
        **DAYLIGHT_BASE,
        "DaylightUI/Profiles.lua": profiles_hash,
        "DaylightUI_ActionBars/Bars.lua": bars_hash,
    })
    # Only load the Extra Abilities layout part. Bars.Build needs live frames.
    bars = sources.pop("Bars")
    extra = bars[bars.index("local function extraEntry("):bars.index("function Bars.Enable(")]
    modules = [f"local function load{name}(...)\n{source}\nend" for name, source in sources.items()]
    modules.append("local function loadExtra(DUI, ns, Bars)\n" + extra + "\nend")
    fixture = (ROOT / "tests/support/daylight-profile-replay.lua").read_text(encoding="utf-8")
    subprocess.run(["lua", "-", str(ROOT), version[0]], input="\n".join([*modules, fixture]).encode("utf-8"),
                   cwd=offhand, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("addons", type=Path, help="Forever Interface/AddOns folder")
    parser.add_argument("--offhand", type=Path, default=ROOT,
                        help="Offhand folder to exercise (defaults to the checkout)")
    parser.add_argument("--daylight-addons", type=Path,
                        help="Also replay a reviewed DaylightUI release (" + ", ".join(DAYLIGHT) + ")")
    args = parser.parse_args()
    sources = reviewed_sources(args.addons, REVIEWED)

    # Isolate the reviewed ElvUI methods from the rest of the game initialization.
    def method(file, name):
        return re.search(r"^(?:local )?function " + name + r"\(.*?^end$",
                         sources[file], re.M | re.S)[0]

    dist = sources["Distributor"]
    methods = [
        dist[dist.index("D.blacklistedKeys ="):dist.index("function D:Initialize")],
        method("Core", "E:RemoveEmptySubTables"),
        method("Core", "E:RemoveTableDuplicates"),
        method("Core", "E:FilterTableFromBlacklist"),
        method("Distributor", "D:GetProfileData"),
        method("Distributor", "D:SetImportedProfile"),
        method("Movers", "GetSettingPoints"),
        method("Movers", "E:GetMoverLayout"),
        method("Movers", "E:SetMoverPoints"),
    ]
    fixture = (ROOT / "tests/support/hud-profile-replay.lua").read_text(encoding="utf-8")
    for key in ("Schema", "ProfileText", "Transfer"):
        fixture = fixture.replace("-- LOAD " + key, "do (function(...)\n" + sources[key] +
                                  '\nend)("DefaultUIPlusPlus", ns) end')
    fixture = fixture.replace("-- LOAD ElvUI", "\n".join(methods))
    subprocess.run(["lua", "-", str(ROOT)], input=fixture.encode("utf-8"),
                   cwd=args.offhand, check=True)
    if args.daylight_addons:
        replay_daylight(args.daylight_addons, args.offhand)


if __name__ == "__main__":
    main()
