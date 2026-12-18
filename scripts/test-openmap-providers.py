"""Replay OpenMap window behavior using the reviewed upstream Lua files."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[1]
REPOSITORY = "openmap-world/openmap"
REVIEWED = {
    "v0.8.15": ("0c8c81273e454ae2a0079c9cdbe444fcf054d9c0",
                "26a400cac848dd2e9cfea63e082b4ce6310c36d1c63952e7db314fd1a24dfae0"),
    "v0.8.16": ("fa2df50540b31a25c8b4e5ae632e3edc444b2932",
                "0f0abd682a5cec69f17a9b866a811626a12e8707f515620e08a359fff7f8cd38"),
    "v0.8.17": ("17eda84a171a0a95f8f45e20aaaa919d231396e3",
                "ef9cd60a481d5de6f04662e99a973104988a302f9b849757879341e52af3f99e"),
    "v0.8.18": ("c57b2f83c0ed986cc2c2aefb5cff3a64d1e4faee",
                "9412325fc889b9986a1d0e8f8239e7484cd34a2ea61b25a8d9caa096afd1e8d6"),
    "v0.8.19": ("bd241ab0569f8c37ac732295188cbb5a3e70d43f",
                "eee6c836a7850dcefd8d1d72253af1df9606df28f30cd313d8158eeda94eb2e6"),
    "v0.8.19.1": ("1d70890763aa555546198888dfd4add5400a4cae",
                  "eee6c836a7850dcefd8d1d72253af1df9606df28f30cd313d8158eeda94eb2e6"),
    "v0.8.19.2": ("cb40f458f81d3bf12d868185f23fa854596e1b80",
                  "eee6c836a7850dcefd8d1d72253af1df9606df28f30cd313d8158eeda94eb2e6"),
}


def fetch(url):
    # Windows' system curl uses the same certificate trust as other native clients.
    return subprocess.run(
        ["curl", "--disable", "--fail", "--silent", "--show-error", "--location", "--proto", "=https",
         "--proto-redir", "=https", "--max-time", "25", "--user-agent", "Offhand-release-check", url],
        stdout=subprocess.PIPE, check=True,
    ).stdout


def check_published_release(*, warn_only=False):
    """Read release metadata only. A newly published file needs review before replay."""
    receipt = ROOT / "tests/compatibility/forever-workspace-restart.json"
    tested = json.loads(receipt.read_text(encoding="utf-8"))["openmap_provider"]["version"]
    page = 1
    while True:
        url = f"https://api.github.com/repos/{REPOSITORY}/releases?per_page=10&page={page}"
        releases = json.loads(fetch(url))
        for release in releases:
            tag = release["tag_name"]
            if release["draft"] or release["prerelease"]:
                continue
            if any(asset["name"] == f"OpenMap-{tag}-forever.zip" for asset in release["assets"]):
                if warn_only:
                    if tag not in REVIEWED:
                        print(f"::warning::OpenMap {tag} for Forever needs source review and a pinned replay.")
                    elif tag != tested:
                        print(f"::notice::OpenMap {tag} is reviewed. The last Forever live check used {tested}.")
                    return
                if tag != tested or tag not in REVIEWED:
                    raise ValueError(f"OpenMap has published {tag} for Forever. Last live check: {tested}. "
                                     "Review the window changes and run the OpenMap release checks.")
                print(f"Latest stable Forever release matches the replay and live record: {tag}", flush=True)
                return
        if len(releases) < 10:
            raise ValueError("Could not identify a stable Forever ZIP in OpenMap's published releases")
        page += 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    checks = parser.add_mutually_exclusive_group()
    checks.add_argument("--check-latest", action="store_true",
                        help="Also compare the newest published stable Forever ZIP with the tested version")
    checks.add_argument("--warn-latest", action="store_true",
                        help="Flag new Forever releases in ordinary CI without executing unreviewed code")
    args = parser.parse_args()
    if args.check_latest:
        check_published_release()
    elif args.warn_latest:
        try:
            check_published_release(warn_only=True)
        except (OSError, ValueError, subprocess.CalledProcessError) as exc:
            print(f"::warning::Could not check OpenMap release metadata ({type(exc).__name__}).")
    for tag, (revision, digest) in REVIEWED.items():
        url = f"https://raw.githubusercontent.com/{REPOSITORY}/{revision}/OpenMap/Map/Window.lua"
        source = fetch(url)
        if hashlib.sha256(source).hexdigest() != digest:
            raise ValueError(f"OpenMap {tag}: Window.lua differs from the reviewed SHA-256")
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory, "Map", "Window.lua")
            path.parent.mkdir()
            path.write_bytes(source)
            command = ["lua", "tests/support/openmap-provider-replay.lua", directory, tag]
            subprocess.run(command, cwd=ROOT, check=True)
            if tag in ("v0.8.19", "v0.8.19.1", "v0.8.19.2"):
                subprocess.run([*command, "widenForLog"], cwd=ROOT, check=True)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        sys.exit(f"OpenMap compatibility check failed: {exc}")
