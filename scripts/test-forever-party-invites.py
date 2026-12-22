"""Replay reviewed Forever party and battleground dialogs in Lua 5.1, outside the client."""
import hashlib
from pathlib import Path
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[1]
BUILDS = {
    "71427": "28a0b3411eda620d36866662e04400b8d27cdd2f",
    "71542": "d3c9f5a2632e742b0314bd01ac547abf30d4b8f5",
}
# The reviewed files are byte-identical in the two snapshots.
REVIEWED = {
    "Blizzard_StaticPopup/StaticPopup.lua": "f8e628fd9bb4f6ef1c4b5ad7d9e77bab3d93c5b494fba1c5984e8d25b60cbc87",
    "Blizzard_StaticPopup_Game/GameDialogDefs.lua": "f9583ea8e57feb11ce590c2e80aef16325cb15df6c3f58e367532dccd6df3e17",
    "Blizzard_Game/Classic/EventImplementation.lua": "021111ccdc78a8c458d97c33dc1ba8d09c2996ba53c5c9c345d47f7e6ce3e975",
    "Blizzard_LFGUtil/Mainline/PVPHelper.lua": "3581358c811dc8816fd24d14712e4ec101283345dce0f39e79b37050a8630a6c",
    "Blizzard_LFGUtil/Mainline/LFGUtil.lua": "bd58c02567255097f7ad2ceeedc284f44d90aef81217d5606390c3c8e532b4d6",
    "Blizzard_StaticPopup_Game/Mainline/GameDialogDefs.lua": "8e2b5c8f10d4c72d1e0b5d8d95d8cb415723129946c049bd7bb31c3ce8c06929",
}


def replay(build, revision):
    with tempfile.TemporaryDirectory() as tmp:
        command = ["lua", "tests/forever-native-dialogs.lua", "--party-replay"]
        for file, digest in REVIEWED.items():
            url = f"https://raw.githubusercontent.com/Gethe/wow-ui-source/{revision}/Interface/AddOns/{file}"
            source = subprocess.run(
                ["curl", "--disable", "--fail", "--silent", "--show-error", "--location",
                 "--proto", "=https", "--proto-redir", "=https", "--max-time", "25", url],
                stdout=subprocess.PIPE, check=True,
            ).stdout
            if hashlib.sha256(source).hexdigest() != digest:
                raise ValueError(f"{build} {file} differs from the reviewed source")
            path = Path(tmp, file)
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(source)
            command.append(str(path))
        print(f"Forever {build}", flush=True)
        subprocess.run(command, cwd=ROOT, check=True)


if __name__ == "__main__":
    try:
        for build, revision in BUILDS.items():
            replay(build, revision)
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        sys.exit(f"Forever dialog replay failed: {exc}")
