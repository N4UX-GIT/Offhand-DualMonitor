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


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("addons", type=Path, help="Forever Interface/AddOns folder")
    parser.add_argument("--offhand", type=Path, default=ROOT,
                        help="Offhand folder to exercise (defaults to the checkout)")
    args = parser.parse_args()
    sources = {}
    for path, digest in REVIEWED.items():
        data = (args.addons / path).read_bytes()
        if hashlib.sha256(data).hexdigest() != digest:
            raise SystemExit(f"Unreviewed {path}. Review before updating the replay.")
        sources[Path(path).stem] = data.decode("utf-8-sig").replace("\r\n", "\n")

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


if __name__ == "__main__":
    main()
